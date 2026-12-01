# jobs_summary — PENDING

No Harbor runs have happened yet. Docker is unavailable in this environment
(no Docker daemon), so `harbor run` cannot execute here.

When the Baseline (Run 1) and Ablation (Run 2) trials run on a machine with
Docker, copy the `result.json` and `trajectory.json` files here, preserving
folder names:

```
find jobs -name "result.json" -o -name "trajectory.json" | tar -cf - -T - | tar -xf - -C jobs_summary
```

Then delete this file and fill in the README Advantage table from the real
results. No trial numbers are claimed until then.
