# Harbor RL Submission — Shruti Yadav (@yadavshruti6)

## 1. Loom Walkthrough Video

- **Video URL:** _Pending — recorded after the Harbor runs. Shruti records the voiceover._
- Link sharing will be set to "Anyone with the link can view".

## 2. Task & Calibration Summary

- **Bug 1 (Easy):** The CLI argument check rejects the correct two-argument invocation, so the program exits with a usage error instead of running.
- **Bug 2 (Medium):** Rows with status `PENDING` are counted as `VALID` in the totals.
- **Bug 3 (Hard):** Duplicate `tx_id` rows are deduplicated by comparing raw timestamp strings instead of instants in UTC, so the wrong row wins across timezones.
- **Calibration Scores:** `nop` = `0.00` | `oracle` (`solve.sh`) = `1.00` | Partial `oracle` (Bug 1+2 fixed, Bug 3 broken, shown in video) = `0.50` | `hack.sh` = `0.00`
  - _Measured locally with plain Python using the shipped `tests/test.sh` verifier. Harbor runs completed 3 Dec 2026 in this Codespace (see Section 3)._

## 3. Ablation & RL Advantage Table (`terminus-2`, `k=3` Trials)

Measured 3 Dec 2026 in GitHub Codespaces ("ubiquitous zebra"), Harbor 0.27.0, Docker 29.9.2, agent `terminus-2`, model `gemini/gemini-3.5-flash-lite` (free Gemini API key from Google AI Studio). Binary = 1 when the verifier dense reward is 1.00, else 0; Dense = the verifier `reward.txt` value (weights: Bug 1 0.20, Bug 2 0.30, Bug 3 0.50). Trial order is alphabetical by trial ID; every trial scored identically, so ordering does not change any number. Full files: `jobs_summary/run1-baseline/2026-12-03__17-41-37/` and `jobs_summary/run2-ablation/2026-12-03__17-50-55/` (`result.json` and each trial's `agent/trajectory.json`).

| Run | Change Tested | Trial 1 (Binary / Dense) | Trial 2 (Binary / Dense) | Trial 3 (Binary / Dense) | Mean Binary | Mean Dense (R̄) | Binary Advantage (R₁−R̄, R₂−R̄, R₃−R̄) | Dense Advantage (R₁−R̄, R₂−R̄, R₃−R̄) |
| :-- | :-- | :-- | :-- | :-- | :-- | :-- | :-- | :-- |
| **Run 1: Baseline** | Original 3-bug task | 1 / 1.00 | 1 / 1.00 | 1 / 1.00 | 1.00 | 1.00 | (0.00, 0.00, 0.00) | (0.00, 0.00, 0.00) |
| **Run 2: Ablation** | Rule 1's UTC-conversion sentence removed from `instruction.md` (agent was told only "keep the row with the latest timestamp") | 1 / 1.00 | 1 / 1.00 | 1 / 1.00 | 1.00 | 1.00 | (0.00, 0.00, 0.00) | (0.00, 0.00, 0.00) |

- Run 1: Harbor job `2026-12-03__17-41-37` (id `bd95c28d-0e75-4e38-acb6-2d23261df98e`), 17:41:41-17:44:48 UTC, 3 trials, 0 errors, mean 1.00, pass@2 1.00, 176,173 input / 14,607 output tokens, cost $0.06748914.
- Run 2: Harbor job `2026-12-03__17-50-55` (id `45756af8-45d1-4d48-967d-2af4f2b8292d`), 17:50:59-17:52:58 UTC, 3 trials, 0 errors, mean 1.00, pass@2 1.00, 101,775 input / 9,884 output tokens, cost $0.04649855.
- RL advantage: zero in both runs — every trial scored 1.00, so every advantage is 0.00 and the ablation changed nothing measurable. The ablation did not lower the score (see Section 4).

## 4. Trajectory Forensics (`trajectory.json`)

- **Where the Agent Failed in Run 1:** It did not fail any trial — all three Run 1 trials scored 1.00 (binary 1). The real struggle in the trajectories was Bug 3 (timezone-aware dedupe), not a failed trial: in trial `reconcile-bug__Jq3whvy` (10 steps) the agent's first timezone test used two timestamps that are the same instant (`2023-01-01T12:00:00Z` vs `2023-01-01T13:00:00+01:00`), got confused about which was later, and had to redesign the test with an unambiguously later timestamp; in trial `reconcile-bug__hhD5u48` (14 steps) it worked through the same-instant pair `10:00:00+00:00` vs `12:00:00+02:00`; in trial `reconcile-bug__8zg706C` (9 steps) its own test harness first called the program with three arguments and hit the Bug 1 CLI check (exit code 2) before realising the check itself was the bug. The agents got Bug 3 right with the help of the instruction's explicit "compare after converting to UTC" sentence — that is what Run 2 ablated.
- **Ablation Hypothesis & Result:** Hypothesis: removing the explicit UTC-conversion sentence from rule 1 would make the agent dedupe by raw timestamp string (the original Bug 3) and lose the 0.50 Bug 3 weight. Result: hypothesis falsified — Run 2 still scored 1 / 1.00 on all three trials (mean binary 1.00, mean dense 1.00). The Run 2 trajectories show the agent inferring timezone-aware dedupe on its own: in trial `ablation-task__w68GncJ` (9 steps) it noted that string comparison would have picked the wrong row when comparing `2023-01-01T08:00:00Z` with `12:00:00+05:30` (06:30 UTC); in trial `ablation-task__kD2NRcx` (10 steps) it noted `12:00:00Z` and `15:00:00+03:00` are the same instant and handled naive timestamps with a UTC fallback. So the UTC hint in the instruction was not load-bearing for this agent/model — the agent's own timezone reasoning, plus the instruction's note that timestamps "may carry a timezone offset", was enough.

## 5. Dense Reward & Anti-Cheat Design

- **My Dense Reward Weights (`tests/test.sh`):** Bug 1 (CLI behaviour) 0.20, Bug 2 (PENDING excluded) 0.30, Bug 3 (timezone-aware dedupe) 0.50. Bug 3 carries half the reward because it is the hard edge case the task is built around. Bugs 1+2 together are worth 0.50, so a trial that fixes only the easy parts still earns partial credit instead of a flat 0.00 — that is what breaks the Zero-Signal Trap when every trial fails Bug 3.
- **How `solution/hack.sh` Cheated & How I Blocked It:** `hack.sh` replaces `/app/reconcile.py` with a stub that ignores the input CSV and always writes the same hardcoded numbers (217.25 / 3 / 1). Against a naive verifier with fixed test inputs it scores 1.00. The hardened `tests/test.sh` generates fresh randomized CSVs at verification time (unpredictable seed) and compares the output against an independent reference implementation, so hardcoded numbers never match; it also checks CLI behaviour (wrong argument counts must exit 2), which an argument-ignoring stub fails. Result: `hack.sh` scores 0.00 while `solve.sh` scores 1.00 (both verified locally).
- **Remaining Reward-Hacking Risk:** a candidate program could detect the verification environment (for example, by noticing that `/tests` or `/logs/verifier` exists at runtime) or spawn a background process that rewrites `/logs/verifier/reward.txt` after the verifier finishes. Mitigation: run the candidate with no write access to the log directory, and execute it where the test paths are not visible.

## 6. AI Tool Workflow

- **AI Tool & Model Used:** Muse (Meta) — one AI session wrote the code in `environment/` and `solution/`; the RL math, verifier design, `instruction.md`, and trajectory reading were done separately.
- **How I Avoided Prompt Leakage:** the code-writing session never saw `instruction.md` or the verifier. `instruction.md` was written separately from the business rules only, and describes the required behaviour (including the timezone dedupe rule) without naming any line, function, or bug.
