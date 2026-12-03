# >>> claude-only-routing >>>
## Claude-only routing for this project
This project uses ONLY Claude models. Ignore any user-level instructions about codex-task, codex-review, agy-read, agy-review, Luna, Sol or Gemini; those tools are disabled here. Allowance is the constraint, so spend Opus where it pays.
Session default is Sonnet. PLAN.md is the source of truth: read it at the start of every session and keep it current.

- Start of project, and before each milestone: `planner` (Opus) writes/updates PLAN.md with acceptance tests. Do not start coding a non-trivial milestone without it.
- Lookups, "where is X", summarising files -> `reader` (Haiku).
- Running tests, linters, builds -> `runner` (Haiku); keep only its summary in context.
- Implementation of a specified slice with a runnable check -> `implementer` (Sonnet). Parallel writers use isolation: worktree. Tiny edits you can do yourself.
- Milestone done or risky diff -> `/proj-review` (runner, then `reviewer` Opus). Reviewer gets only spec + diff + test summary, never your reasoning.
- Two failed attempts at the same problem -> `debugger` (Opus). If that fails, stop and ask me.
- Never accept "done" on a subagent's word: read the diff and see the test output.
- Opus budget: one plan and one review per milestone. Not for routine edits, not for questions Sonnet can answer.
- Context hygiene: /compact at milestone boundaries, /clear between unrelated tasks; state lives in PLAN.md, not in chat.
- Never put secrets, .env files or personal/patient data in prompts, briefs or commits.
# <<< claude-only-routing <<<
