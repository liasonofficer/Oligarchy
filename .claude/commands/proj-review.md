---
description: Milestone review: runner runs the tests, then the reviewer (Opus) does an adversarial review of the diff.
---
Milestone to review: $ARGUMENTS
1. Use the `runner` subagent to run the full test suite and linters; keep only its summary.
2. Use the `reviewer` subagent. Give it ONLY: the milestone text from PLAN.md, `git diff <base>...HEAD` (state the base), and the runner's summary. Do not give it your own opinion of the code.
3. Report the verdict and every BLOCK finding to me verbatim. Fix BLOCK items via the `implementer`, then re-run step 1 only, not the reviewer, unless a BLOCK item touched design.
