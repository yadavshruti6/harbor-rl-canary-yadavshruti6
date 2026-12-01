#!/bin/bash
cat > /app/reconcile.py << 'PYEOF'
import csv
import json
import sys
from datetime import datetime, timezone


def parse_timestamp(value):
    text = value.strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    parsed = datetime.fromisoformat(text)
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=timezone.utc)
    return parsed


def main():
    if len(sys.argv) != 3:
        print(f"Usage: {sys.argv[0]} <input_csv> <output_json>", file=sys.stderr)
        sys.exit(2)

    input_path = sys.argv[1]
    output_path = sys.argv[2]

    latest = {}
    with open(input_path, newline="", encoding="utf-8") as handle:
        reader = csv.DictReader(handle)
        for row in reader:
            tx_id = (row.get("tx_id") or "").strip()
            timestamp = (row.get("timestamp") or "").strip()
            amount_text = (row.get("amount") or "").strip()
            status = (row.get("status") or "").strip()
            if not tx_id or not timestamp or not amount_text or not status:
                continue
            try:
                amount = float(amount_text)
                parsed = parse_timestamp(timestamp)
            except ValueError:
                continue
            if tx_id not in latest or parsed > latest[tx_id][0]:
                latest[tx_id] = (parsed, amount, status)

    total_valid_amount = 0.0
    valid_count = 0
    failed_count = 0
    for _timestamp, amount, status in latest.values():
        if status == "VALID":
            total_valid_amount += amount
            valid_count += 1
        elif status == "FAILED":
            failed_count += 1

    result = {
        "total_valid_amount": round(total_valid_amount, 2),
        "valid_count": valid_count,
        "failed_count": failed_count,
    }
    with open(output_path, "w", encoding="utf-8") as handle:
        json.dump(result, handle)


if __name__ == "__main__":
    main()
PYEOF
