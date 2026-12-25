# RULES.md

How an agent works in this repo, from first message to final report. Facts and
hard rules are in [AGENTS.md](AGENTS.md).

## 1. Before starting

- Write the acceptance criteria: what must be true when you are done.
- List the files you expect to touch. That list is your scope.
- Ask edge-case questions in one batch, and only about the data model, visible
  behaviour or irreversible things. Do not ask about anything you can decide.
- A one-file, obvious change skips this step.

## 2. While working

- Decide, then list your assumptions in the report. Do not stop to ask.
- Stop and ask only for: a schema or migration change, a new dependency,
  deleting anything outside the scope, or any git write.
- Stay in scope. Build nothing that was not requested.
- Reuse first: check `lib/core/design_system/components/`, `lib/shared/` and
  the framework before writing a new widget or helper.

## 3. Done means verified

- Run `bash tool/verify.sh`. Paste its last lines in the report.
- If you could not verify something, write `not verified: <what and why>`.
- The report is under 10 lines: what changed, files, assumptions, checks.

## 4. misses.md

When the maintainer corrects your work, append one line to `misses.md` before
you fix it:

```
YYYY-MM-DD | asked: ... | wrong: ... | cause: ... | agent: <tool, model>
```

Append only. The file is git-ignored and stays on the maintainer's machine.

## 5. Agent coordination

| Work | Model |
| --- | --- |
| Find code, read docs, summarise (scout) | Haiku |
| Scoped edits and tests (builder) | Sonnet |
| Questions, plans, review (lead) | The top model |

- Always set the model explicitly. Never rely on the default.
- A brief contains: the scope, the files, the rules to follow, a word cap, and
  "hand back partial findings before the turn limit".
- Two builders never edit the same files at the same time.
- Do not start a sub-agent for an edit of a few lines.
- The lead reads every diff, re-runs the checks itself, and never trusts a
  "clean" claim. The lead also stops any process a sub-agent left running.
- Sub-agents do not start other agents and do not write to git.

Agent definitions: `.claude/agents/scout.md` and `.claude/agents/builder.md`.

## 6. UI work

- Match the design you were given. Use tokens only. If no token fits, ask.
- Take one screenshot per check.
- After a hot reload, run `get_runtime_errors` and read the result.
- For gestures and timing, say "not verified on device" unless you ran them on
  a device or simulator.
- Inspection workflow: [AGENT-GUARDRAILS](docs/architecture/AGENT-GUARDRAILS.md).
