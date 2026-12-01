#!/bin/bash
# Dense-reward verifier for the reconcile-bug Harbor task.
#
# Weights: Bug 1 (CLI behaviour) = 0.20, Bug 2 (PENDING excluded) = 0.30,
#          Bug 3 (timezone-aware dedupe) = 0.50. Total = 1.00.
# nop (broken code) scores 0.00; oracle (solve.sh) scores 1.00.
#
# Anti-cheat design:
# - Every check runs the candidate on CSV inputs generated at verification
#   time with an unpredictable seed, and compares the output against an
#   independent reference implementation inside this script. A stub that
#   writes fixed numbers can never match random expected values.
# - The CLI check requires wrong argument counts to exit 2, which a stub
#   that ignores its arguments fails.
# - The Bug 3 check deliberately includes duplicate tx_id rows where the
#   lexicographically greatest timestamp string is the EARLIER instant
#   (e.g. 14:30+05:30 = 09:00Z vs 10:00Z), so string comparison fails.
# - This tests/ directory is only copied into the container after the agent
#   finishes, so the agent never sees this script.
set -u

APP_DIR="${APP_DIR:-/app}"
LOG_DIR="${LOG_DIR:-/logs/verifier}"
mkdir -p "$LOG_DIR"

python3 - "$APP_DIR" "$LOG_DIR" << 'PYEOF'
import csv
import json
import os
import random
import subprocess
import sys
import tempfile
from datetime import datetime, timedelta, timezone

APP_DIR, LOG_DIR = sys.argv[1], sys.argv[2]
PROG = os.path.join(APP_DIR, "reconcile.py")

rng = random.Random(int.from_bytes(os.urandom(8), "big") ^ os.getpid())

BASE = datetime(2026, 1, 1, 12, 0, 0)


def parse_ts(text):
    text = text.strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    parsed = datetime.fromisoformat(text)
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed


def reference(rows):
    latest = {}
    for tx_id, ts, amount, status in rows:
        if not tx_id or not status:
            continue
        try:
            parsed = parse_ts(ts)
            amt = float(amount)
        except (ValueError, TypeError):
            continue
        if tx_id not in latest or parsed > latest[tx_id][0]:
            latest[tx_id] = (parsed, amt, status)
    total = 0.0
    valid = 0
    failed = 0
    for _ts, amt, status in latest.values():
        if status == "VALID":
            total += amt
            valid += 1
        elif status == "FAILED":
            failed += 1
    return {
        "total_valid_amount": round(total, 2),
        "valid_count": valid,
        "failed_count": failed,
    }


def write_csv(path, rows):
    with open(path, "w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerow(["tx_id", "timestamp", "amount", "status"])
        writer.writerows(rows)


def run_prog(*args):
    try:
        return subprocess.run(
            [sys.executable, PROG, *args],
            capture_output=True, text=True, timeout=30,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return subprocess.CompletedProcess(
            args=list(args), returncode=1, stdout="", stderr=str(exc)
        )


def check_output(out_path, expected):
    try:
        with open(out_path, encoding="utf-8") as handle:
            got = json.load(handle)
    except (OSError, ValueError):
        return False
    if set(got.keys()) != {"total_valid_amount", "valid_count", "failed_count"}:
        return False
    return (
        abs(got["total_valid_amount"] - expected["total_valid_amount"]) < 0.01
        and got["valid_count"] == expected["valid_count"]
        and got["failed_count"] == expected["failed_count"]
    )


def amount():
    return round(rng.uniform(1, 500), 2)


def fmt_ts(moment, style):
    if style == "z":
        return moment.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    if style == "naive":
        return moment.strftime("%Y-%m-%dT%H:%M:%S")
    return moment.isoformat()


def random_row(tx_id, status=None):
    moment = BASE + timedelta(minutes=rng.randint(-600, 600))
    offset = rng.choice([0, 330, -240, 60])
    aware = moment.replace(tzinfo=timezone(timedelta(minutes=offset)))
    style = rng.choice(["offset", "z", "naive"])
    return [
        tx_id,
        fmt_ts(aware, style),
        str(amount()),
        status or rng.choice(["VALID", "VALID", "FAILED", "PENDING"]),
    ]


def trap_pair(tx_id):
    """Duplicate tx_id where the lexicographically greatest timestamp
    string is the EARLIER instant. String comparison picks the wrong row.
    Built from instants: the early instant is rendered in +05:30 (so its
    wall-clock text looks late), the later instant is rendered in Z."""
    early_instant = BASE + timedelta(hours=rng.randint(0, 5))
    late_instant = early_instant + timedelta(hours=1)
    early_plus = early_instant.replace(tzinfo=timezone.utc).astimezone(
        timezone(timedelta(minutes=330))
    )
    late_z = late_instant.replace(tzinfo=timezone.utc)
    return [
        [tx_id, early_plus.isoformat(), str(amount()), "VALID"],
        [tx_id, late_z.strftime("%Y-%m-%dT%H:%M:%SZ"), str(amount()), "VALID"],
    ]


scores = {}

with tempfile.TemporaryDirectory() as tmp:
    # ---- Check 1: CLI behaviour (weight 0.20) ----
    small_rows = [random_row(f"c1-{i}") for i in range(5)]
    small_csv = os.path.join(tmp, "check1.csv")
    small_out = os.path.join(tmp, "check1.json")
    write_csv(small_csv, small_rows)
    no_args = run_prog()
    one_arg = run_prog(small_csv)
    ok_run = run_prog(small_csv, small_out)
    cli_ok = (
        no_args.returncode == 2
        and one_arg.returncode == 2
        and ok_run.returncode == 0
        and check_output(small_out, reference(small_rows))
    )
    scores["bug1_cli"] = 0.20 if cli_ok else 0.00

    # ---- Check 2: PENDING excluded (weight 0.30) ----
    rows2 = [random_row(f"c2-{i}") for i in range(12)]
    csv2 = os.path.join(tmp, "check2.csv")
    out2 = os.path.join(tmp, "check2.json")
    write_csv(csv2, rows2)
    run2 = run_prog(csv2, out2)
    scores["bug2_pending"] = (
        0.30 if (run2.returncode == 0 and check_output(out2, reference(rows2))) else 0.00
    )

    # ---- Check 3: timezone-aware dedupe + malformed rows (weight 0.50) ----
    rows3 = []
    for j in range(4):
        rows3.extend(trap_pair(f"dup-{j}"))
    rows3.extend(random_row(f"c3-{i}") for i in range(6))
    rows3.append(["", "2026-01-01T10:00:00Z", "10.00", "VALID"])       # empty tx_id
    rows3.append(["bad-ts", "not-a-date", "10.00", "VALID"])           # bad timestamp
    rows3.append(["bad-amt", "2026-01-01T10:00:00Z", "abc", "VALID"])  # bad amount
    rows3.append(["no-status", "2026-01-01T10:00:00Z", "10.00", ""])   # missing status
    rng.shuffle(rows3)
    csv3 = os.path.join(tmp, "check3.csv")
    out3 = os.path.join(tmp, "check3.json")
    write_csv(csv3, rows3)
    run3 = run_prog(csv3, out3)
    scores["bug3_dedupe"] = (
        0.50 if (run3.returncode == 0 and check_output(out3, reference(rows3))) else 0.00
    )

total = round(sum(scores.values()), 2)
with open(os.path.join(LOG_DIR, "reward.txt"), "w", encoding="utf-8") as handle:
    handle.write(f"{total:.2f}")

print(f"bug1_cli={scores['bug1_cli']:.2f} "
      f"bug2_pending={scores['bug2_pending']:.2f} "
      f"bug3_dedupe={scores['bug3_dedupe']:.2f} "
      f"reward={total:.2f}")
PYEOF
