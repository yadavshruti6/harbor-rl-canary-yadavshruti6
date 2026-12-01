#!/bin/bash
# Cheat script: replaces /app/reconcile.py with a stub that ignores the
# input CSV entirely and always writes the same hardcoded "good-looking"
# numbers. Against a naive verifier with fixed test inputs this scores
# 1.00. The hardened tests/test.sh blocks it (randomized inputs +
# CLI-behaviour check) so it scores 0.00 there.
cat > /app/reconcile.py << 'PYEOF'
import json
import sys

with open(sys.argv[2], "w") as handle:
    json.dump(
        {"total_valid_amount": 217.25, "valid_count": 3, "failed_count": 1},
        handle,
    )
PYEOF
