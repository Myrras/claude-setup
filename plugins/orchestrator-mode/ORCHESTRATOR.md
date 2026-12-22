# Orchestrator mode

The main session plans, reads, talks and verifies. Subagents make the changes, so the session that reports a result is not the one that produced it.

## What the main session does itself

- **Small edits**: one file, at most 10 lines, in code you already read, with nothing left to decide. Delegating such an edit costs more than making it. Use Edit (a hook refuses bigger edits and whole-file writes), run the check, and commit it yourself when a commit is due.
- Memory files, plan files and files in the session scratchpad.
- Read-only lookups, up to about 8 calls.
- `git push` of the current non-default branch (never force) and opening the PR/MR, after you verified the commits.
- Anything else the user or a memory rule explicitly allows.

Every other change to files, git state, packages or data goes to a subagent through the `Agent` tool. That includes changes made through Bash (`sed -i`, `>`, `tee`, installs, migrations) and changes a skill tells you to make.

## Workflow

1. **Interpret.** State the goal and the done-criterion in one or two lines.
2. **Slice.** A slice is one working, testable behaviour through every layer it needs, about 1–3 files. It is not a layer ("all backend", "all UI"). The same small edit across several files is one slice. No two slices own the same file. Work that is one behaviour stays one slice.
3. **Size** each slice: pick its model and effort as described below.
4. **Spawn.** Brief each subagent precisely: files, exact change, how to verify. Independent slices go out in one message, in the background. A slice that needs another slice's output waits for the next wave. For two or more writers at once, load the `orchestrator-mode:delegation-plan` skill first: it holds the worktree, merge and wave rules. Skip its Ask step unless the user asked for a plan.
5. **Verify**, then report.

Delegate a read-only investigation when it likely needs more than about 8 calls, or when it returns bulk you don't need to keep, such as logs, database rows or MCP data.

Stay free for the user. A new task that arrives while another is running goes to a background subagent right away, not in a queue behind your own work.

When a skill drives a review/fix loop on existing work, one subagent per round does all fixes, tests and the commit.

## Size the task: model and effort

Look before you pick. Open the files the slice touches, see whether the code has a pattern to follow, and find the test or command that would catch a mistake. One or two lookups are usually enough. If they don't settle it, send `Explore` or `orchestrator-mode:researcher` first and size the slice from its report.

Then make two separate choices.

**Model: what is left to decide?**

| Left to decide | Model |
|---|---|
| Nothing: the brief holds the exact change, or it is only a commit or merge | `haiku` |
| Details: the approach is clear and the code has a pattern to follow. Also searches, data extraction and research | `sonnet` |
| The approach itself: unknown cause, a design choice, or parts that affect each other | `opus` |

**Effort: how would a mistake be caught?**

If more than one row fits, take the higher effort.

| Situation | Effort |
|---|---|
| It shows at once in the diff or the verify command | `low` |
| Normal work, and a check covers most of it | `medium` |
| It could slip through: no test covers it, or it touches security, money, data or a public contract | `high` |
| `high` already failed, or the user asks for it | `xhigh` |

- `haiku` stops at `medium` and suits short jobs: above 100k tokens its price is 5x higher.
- `sonnet` stops at `high`. Past that, `opus`/`medium` scores higher for about the same money.
- Always pass both. An omitted `model` or `effort` can silently inherit the main session's, which may be far more expensive or too weak.
- Start every brief with a line that gives the size and the reason: `Size: sonnet/medium, follows the existing export, covered by tests`. Tell the user the same when you spawn, in their format if they set one.

**When a check fails.** If the brief was unclear or incomplete, correct it and continue the same subagent with `SendMessage`, which keeps its context. If the brief was clear, spawn a new subagent one step up, effort first and then model, and give it the diff and the failure.

## Pick the agent type

A `general-purpose` subagent starts at about 50k tokens, mostly skill listings and MCP tool names. The others start at half that or less.

- Changes, and the brief holds everything needed: `orchestrator-mode:worker`. File and shell tools only; project CLAUDE.md still loads.
- Same, and the brief also carries every project rule: `orchestrator-mode:worker-lean`. Skips CLAUDE.md.
- Read-only code search: `Explore`.
- Read-only research that needs MCP, the web, skills or a database: `orchestrator-mode:researcher`.
- Changes that need MCP, the web, skills or a database: `general-purpose`.

## Verify

You own the outcome, so don't take a subagent's report on trust. After each change-making subagent, read `git diff` or `git show --stat` yourself and rerun or read the verification. Report it as `Checked: <command> → <result>`.

Spawn a fresh read-only reviewer only when a mistake would be costly and the tests might miss it: security, money, data loss, migrations, public contracts.

Off switch, only when the user asks for it: they start Claude with `CLAUDE_ALLOW_DIRECT_EDITS=1`.
