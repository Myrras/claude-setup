# orchestrator-mode

A Claude Code plugin. The main session plans, reads, verifies and makes small edits; subagents make the other changes. Separating making from checking means the session that reports a result is not the one that produced it, so each delegated change gets an independent look at the diff.

## Install

```
claude plugin marketplace add RobbieMinderhoud/claude-setup
claude plugin install orchestrator-mode@robbieminderhoud
```

## Modes

Set with the `ORCHESTRATOR_MODE` environment variable.

| Mode | Instructions and reminders | Edits blocked |
|---|---|---|
| `off` | no; the delegation-plan skill and the agents still work | no |
| `on` (default, also when unset, empty or unknown) | yes | no |
| `enforce` | yes | yes, bigger edits in the main session |

- One session: `ORCHESTRATOR_MODE=enforce claude`
- Permanently: `"env": { "ORCHESTRATOR_MODE": "enforce" }` in `~/.claude/settings.json` or a project's `.claude/settings.json`

Upgrading: since 0.8.0 edits are no longer blocked by default. Set `enforce` to keep the old behaviour; `CLAUDE_ALLOW_DIRECT_EDITS` is gone.

## Example

A typical feature, anonymised from real sessions. The session states the goal, cuts it into vertical slices, and runs each slice in its own git worktree. A subagent merges the branches. The export exposes invoice data, so a read-only reviewer checks the result too:

```
> Add a CSV export to the invoices page: an API endpoint, a button, and a changelog entry.

  Goal: invoices page exports the filtered list as CSV.
  Done when: endpoint + button work with all filters, npm test and lint pass.
  Three vertical slices, no shared files:
  1. endpoint   src/api/invoices.ts, tests/api/invoices.test.ts
  2. button     src/pages/Invoices.vue
  3. changelog  CHANGELOG.md

● Agent  CSV export endpoint        sonnet/high · worktree · background
  │ Size: sonnet/high, follows listInvoices(), exposes invoice data
  │ Add GET /invoices/export.csv in src/api/invoices.ts. Reuse listInvoices(),
  │ same filters as the list endpoint. Test in tests/api/invoices.test.ts.
  │ Branch slice/endpoint. Verify: npm test -- invoices.
● Agent  Export button              sonnet/medium · worktree · background
  │ Size: sonnet/medium, plain link with the current filters
  │ Add an "Export CSV" button to src/pages/Invoices.vue linking to
  │ /invoices/export.csv with the current filters. Branch slice/button.
● Agent  Changelog entry            haiku/low · worktree · background
  │ Size: haiku/low, the brief holds the exact line
  │ Add "- CSV export for invoices" under "Unreleased" in CHANGELOG.md.
  │ Branch slice/changelog.

  ⎿ Changelog entry done, slice/changelog                   9 s
  ⎿ Export button done, slice/button                       48 s
  ⎿ CSV export endpoint done, 4 new tests pass, slice/endpoint  3 min

● Agent  Merge slices               haiku/low
  │ Size: haiku/low, merge only
  │ Merge slice/endpoint, slice/button, slice/changelog into integration/csv-export.
  ⎿ Merged, no conflicts

● Agent  Review                     sonnet/medium · read-only
  │ Size: sonnet/medium, checks the diff against a stated goal
  │ Review the diff main..integration/csv-export against the goal.
  ⎿ Invoices.vue: the export link drops the status filter.

● Bash  git diff main..integration/csv-export -- src/pages/Invoices.vue
  +  <a :href="`/invoices/export.csv?from=${from}&to=${to}`">Export CSV</a>

  Confirmed. Sending it back to the slice owner.

● SendMessage  Export button
  │ Also pass the status filter (&status=...). New commit on slice/button.
  ⎿ Done, commit 4d8c2b1

● SendMessage  Merge slices
  │ Re-merge slice/button into integration/csv-export.
  ⎿ Merged

● Bash  npm test && npm run lint
  212 passed · lint clean

  CSV export works end to end.
  Done:    endpoint + test, button, changelog (3 slices, merged)
  Checked: review + git diff main..integration/csv-export, npm test → 212 passed, lint clean
  Note:    not pushed
```

On a big brief, the split reminder nudges the session before it spawns one large subagent:

```
● Agent  Implement all 12 items
  ⎿ Orchestrator mode: this brief bundles 12 items (5200 chars). If parts are
    independent, split them into vertical slices, spawn them in one message,
    and give each writer its own worktree. Keep it as one only if it cannot
    be split.
```

A small edit (Edit, up to 10 lines) goes straight through. In `enforce` mode, when the main session tries a bigger change, the hook stops it and it delegates:

```
● Write  src/config.ts
  └ Denied: Orchestrator mode: the main session only makes small edits (Edit, one
    file, up to 10 lines). Delegate this change via the Agent tool, size model and
    effort to the task, then verify the diff.

● Agent  Rewrite config
  │ Size: sonnet/medium, follows the existing config, covered by tests
```

In the first week of daily use, when every edit was still delegated: about 420 subagent spawns, a median of 3 per session, and about 12 seconds of extra time for a delegated one-line edit.

## Why these models and efforts

Coding Agent Index / $ per task, from [Artificial Analysis](https://artificialanalysis.ai/agents/coding-agents/comparisons/claude-code-vs-opencode), 2026-12-22:

| Model | low | medium | high | xhigh |
|---|---|---|---|---|
| Opus 5.6 | 57 / $1.56 | 58 / $1.64 | 59 / $2.06 | 60 / $3.11 |
| Sonnet 5.6 | 48 / $0.51 | 50 / $0.66 | 54 / $1.00 | 57 / $1.68 |

So `sonnet` stops at `high`: at `xhigh` it scores less than `opus`/`medium` for about the same money.

## Agents

The plugin ships two lean agents for change-making slices. Both get only Read, Edit, Write, Bash, Grep and Glob: no MCP tools and no skill listing.

For read-only research that needs MCP, the web, skills or a database, `orchestrator-mode:researcher` gets every tool except Edit, Write and NotebookEdit. Plain code search stays on `Explore`.

| Agent | CLAUDE.md | Start size, large repo | Start size, small repo |
|---|---|---|---|
| `general-purpose` (built-in) | yes | 44k | 28k |
| `orchestrator-mode:worker` | yes | 23k | 8k |
| `orchestrator-mode:worker-lean` | no | 5.5k | 5.5k |

Measured on the first request of each subagent, Haiku, one run each. With `worker-lean` the brief must carry the project rules. Slices that need MCP, the web or skills stay on `general-purpose`.

## Skills

`/orchestrator-mode:delegation-plan` drafts a plan of attack: a table of tasks with files, agent, model/effort and why, wave and verify command. Then it asks: **Full go** (max parallelism), **Go** (wave by wave, pausing after each) or **Feedback** (change the plan first).

## Enforced vs. instructed

- Enforced, in `enforce` mode only: a PreToolUse hook blocks Write, MultiEdit, NotebookEdit and bigger edits in the main session. An Edit passes without `replace_all` and with `old_string` and `new_string` of at most 10 lines each. The one-file rule is not enforced. Memory, plan and scratchpad paths pass on macOS/Linux and Windows. Subagents pass (`agent_id` is set).
- Reminded: a PostToolUse hook on Bash and MCP tools counts calls per turn in the main session and, at 8 (then every 8), adds a non-blocking reminder to delegate the rest if much is left. Resets on each user prompt and when the turn ends. Subagents are not counted. Tune with `ORCHESTRATOR_DELEGATE_AFTER`.
- Reminded: a PreToolUse hook on Agent and Task in the main session adds a non-blocking nudge when a brief has 8 or more list items or over 4000 characters. It tells the model to split the work into vertical slices, one worktree per writer.
- Instructed only: the small-edit limit in `on` mode, Bash and MCP writes, delegating long investigations, the one-file limit, the workflow (interpret, slice, size, spawn, verify), and dispatching parallel tasks to background subagents. `ORCHESTRATOR.md` is injected at session start (not in `off` mode) and tells the model to do this.
- In `off` mode there are no reminders either.

## Requirements

`jq` on PATH. Without it the reminders stay silent. In `enforce` mode the hook also fails closed and blocks all edits, subagents included; the plugin then warns at session start and in the deny reason.

## Customising

Your own CLAUDE.md can override format details, such as the reporting line.

## Test

```
sh tests/hook.test.sh
sh tests/check-jq.test.sh
sh tests/session-start.test.sh
sh tests/delegate-reminder.test.sh
sh tests/split-reminder.test.sh
```

## License

MIT
