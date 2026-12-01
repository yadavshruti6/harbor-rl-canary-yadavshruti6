# Harbor RL Submission — Shruti Yadav (@yadavshruti6)

## 1. Loom Walkthrough Video

- **Video URL:** _Pending — recorded after the Harbor runs. Shruti records the voiceover._
- Link sharing will be set to "Anyone with the link can view".

## 2. Task & Calibration Summary

- **Bug 1 (Easy):** The CLI argument check rejects the correct two-argument invocation, so the program exits with a usage error instead of running.
- **Bug 2 (Medium):** Rows with status `PENDING` are counted as `VALID` in the totals.
- **Bug 3 (Hard):** Duplicate `tx_id` rows are deduplicated by comparing raw timestamp strings instead of instants in UTC, so the wrong row wins across timezones.
- **Calibration Scores:** `nop` = `0.00` | `oracle` (`solve.sh`) = `1.00` | Partial `oracle` (Bug 1+2 fixed, Bug 3 broken, shown in video) = `0.50` | `hack.sh` = `0.00`
  - _Measured locally with plain Python using the shipped `tests/test.sh` verifier. Harbor runs are still pending — Docker is unavailable in this environment, so the `harbor run` scores will be confirmed when the trials run (see Section 3)._

## 3. Ablation & RL Advantage Table (`terminus-2`, `k=3` Trials)

_Pending — no Harbor runs yet. The Baseline (Run 1) and Ablation (Run 2) trials need Docker, which is unavailable in this environment (no Docker daemon). The trials will run on a machine with Docker (GitHub Codespaces free tier, or a local Docker Desktop machine), and this table will be filled from the real `result.json` files. No trial numbers are claimed here._

| Run | Change Tested | Trial 1 (Binary / Dense) | Trial 2 (Binary / Dense) | Trial 3 (Binary / Dense) | Mean Binary | Mean Dense (R̄) | Binary Advantage (R₁−R̄, R₂−R̄, R₃−R̄) | Dense Advantage (R₁−R̄, R₂−R̄, R₃−R̄) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Run 1: Baseline** | Original 3-bug task | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ |
| **Run 2: Ablation** | _TBD — one change chosen from the actual Run 1 failure_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ | _TBD_ |

## 4. Trajectory Forensics (`trajectory.json`)

_Pending — filled after Run 1, from a real failed trial's `trajectory.json`. No failure is described here yet because no trial has run._

- **Where the Agent Failed in Run 1:** _TBD_
- **Ablation Hypothesis & Result:** _TBD_

## 5. Dense Reward & Anti-Cheat Design

- **My Dense Reward Weights (`tests/test.sh`):** Bug 1 (CLI behaviour) 0.20, Bug 2 (PENDING excluded) 0.30, Bug 3 (timezone-aware dedupe) 0.50. Bug 3 carries half the reward because it is the hard edge case the task is built around. Bugs 1+2 together are worth 0.50, so a trial that fixes only the easy parts still earns partial credit instead of a flat 0.00 — that is what breaks the Zero-Signal Trap when every trial fails Bug 3.
- **How `solution/hack.sh` Cheated & How I Blocked It:** `hack.sh` replaces `/app/reconcile.py` with a stub that ignores the input CSV and always writes the same hardcoded numbers (217.25 / 3 / 1). Against a naive verifier with fixed test inputs it scores 1.00. The hardened `tests/test.sh` generates fresh randomized CSVs at verification time (unpredictable seed) and compares the output against an independent reference implementation, so hardcoded numbers never match; it also checks CLI behaviour (wrong argument counts must exit 2), which an argument-ignoring stub fails. Result: `hack.sh` scores 0.00 while `solve.sh` scores 1.00 (both verified locally).
- **Remaining Reward-Hacking Risk:** a candidate program could detect the verification environment (for example, by noticing that `/tests` or `/logs/verifier` exists at runtime) or spawn a background process that rewrites `/logs/verifier/reward.txt` after the verifier finishes. Mitigation: run the candidate with no write access to the log directory, and execute it where the test paths are not visible.

## 6. AI Tool Workflow

- **AI Tool & Model Used:** Muse (Meta) — one AI session wrote the code in `environment/` and `solution/`; the RL math, verifier design, `instruction.md`, and trajectory reading were done separately.
- **How I Avoided Prompt Leakage:** the code-writing session never saw `instruction.md` or the verifier. `instruction.md` was written separately from the business rules only, and describes the required behaviour (including the timezone dedupe rule) without naming any line, function, or bug.
