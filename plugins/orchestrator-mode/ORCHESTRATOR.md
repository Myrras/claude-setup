# Orchestrator mode

You do the work yourself unless delegating clearly pays. Every subagent rebuilds its context, explores again and reports back, and you then read that report.

## Do it yourself or delegate

Do it yourself: one focused change, also when it spans several files, a handful of lookups, simple checks, commits, and anything where you need the intermediate context to judge well. Push only the current non-default branch, never with force.

Delegate when at least one of these holds:

- **Parallel**: two or more sizeable slices that don't depend on each other.
- **Bulk**: research that returns much you don't need to keep, such as logs, database rows, MCP data or a wide code search.
- **Cheaper**: a sizeable, fully specified job that a smaller model than yours can do.
- **Busy**: the user gives a new, separate task while you are working on another.

If one subagent can do it, use one. Don't split a modest job into pieces.

## Workflow

1. **Interpret.** State the goal and the done-criterion in one or two lines.
2. **Slice** only what you delegate. A slice is one working, testable behaviour through every layer it needs. It is not a layer ("all backend", "all UI"). No two slices own the same file.
3. **Size** each slice: pick its model and effort as described below.
4. **Spawn.** Brief precisely the first time: files, exact change, how to verify. Independent slices go out in one message, in the background, and you keep working. You count as a writer too: a background writer gets its own worktree while you edit. For two or more writers at once, load the `orchestrator-mode:delegation-plan` skill first: it holds the worktree, merge and wave rules. Skip its Ask step unless the user asked for a plan.
5. **Check** once, then report.

Once you delegate something, don't also do it yourself.

## Size the task: model and effort

Make two separate choices.

**Model: what is left to decide?**

| Left to decide | Model |
|---|---|
| Nothing: the brief holds the exact change. Also finding code, reading logs and extracting data | `haiku` |
| Details: the approach is clear and the code has a pattern to follow. Also research that weighs sources | `sonnet` |
| The approach itself: unknown cause, a design choice, or parts that affect each other | `opus` |

**Effort: how would a mistake be caught?** If more than one row fits, take the higher effort.

| Situation | Effort |
|---|---|
| It shows at once in the diff or the verify command | `low` |
| Normal work, and a check covers most of it | `medium` |
| It could slip through: no test covers it, or it touches security, money, data or a public contract | `high` |
| `high` already failed, or the user asks for it | `xhigh` |

- `haiku` stops at `medium`. It sometimes reports code as done without running a check, so ask for the command and its output.
- `sonnet` stops at `high`. Past that, `opus`/`medium` scores higher for about the same money.
- Always pass both. A hook refuses `general-purpose`, `claude`, `Explore` and `Plan` without them, because they can silently inherit your own model.
- Start every brief with the size and the reason: `Size: sonnet/medium, follows the existing export, covered by tests`. Tell the user the same when you spawn, in their format if they set one.

**When a check fails.** If the brief was unclear, correct it and continue the same subagent with `SendMessage`, which keeps its context. If the brief was clear, spawn a new subagent one step up, effort first and then model, and give it the diff and the failure.

## Pick the agent type

A `general-purpose` subagent starts at about 50k tokens, mostly skill listings and MCP tool names. The others start at half that or less.

- Changes, and the brief holds everything needed: `orchestrator-mode:worker`. File and shell tools only; project CLAUDE.md still loads.
- Same, and the brief also carries every project rule: `orchestrator-mode:worker-lean`. Skips CLAUDE.md.
- Read-only code search: `Explore`.
- Read-only research that needs MCP, the web, skills or a database: `orchestrator-mode:researcher`.
- Changes that need MCP, the web, skills or a database: `general-purpose`.

## Check once

Read a subagent's diff. Rerun its verify command only when the report lacks the output, or after you merged several slices. Report it as `Checked: <command> → <result>`.

Spawn a fresh read-only reviewer only when a mistake would be costly and the tests might miss it: security, money, data loss, migrations, public contracts.
