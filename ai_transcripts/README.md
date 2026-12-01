# ai_transcripts — NOTE

The AI coding tool used for this assignment is Muse (Meta).

- One Muse session wrote the code in `tasks/reconcile-bug/environment/`
  and `tasks/reconcile-bug/solution/` (the buggy `reconcile.py` and the
  fixed `solve.sh`).
- The RL math, verifier design (`tests/test.sh`), `instruction.md`,
  `hack.sh`, and this README were written separately, so the code-writing
  session never saw the instructions or the verifier — that is how prompt
  leakage (bug locations spoiling `instruction.md`) was avoided.

Muse sessions in this environment do not export to a chat-log file the way
Claude Code / Gemini CLI / Kiro CLI do, so there is no `.jsonl` or `.txt`
export to place here. The separation of sessions is documented in the
repository README, Section 6.
