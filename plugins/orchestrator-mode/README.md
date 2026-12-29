# orchestrator-mode

A Claude Code plugin. The main session does focused work itself and delegates only when that pays: parallel slices, bulky research, or a job a smaller model can do. It picks a model and effort for each subagent.

## Install

```
claude plugin marketplace add RobbieMinderhoud/claude-setup
claude plugin install orchestrator-mode@robbieminderhoud
```

Needs Claude Code 2.1.292 or later (older versions can't pass `effort`, so every built-in agent would be refused) and `jq`.

## What it does

- Injects `ORCHESTRATOR.md` at session start: when to delegate, how to slice, how to size model and effort, and to check once instead of twice.
- Refuses a built-in agent (`general-purpose`, `claude`, `Explore`, `Plan`) that is started without `model` and `effort`, because it can silently inherit the main session's. Other agent types pass, and so does a fork: give your own agents a `model` and `effort` in their file, or they inherit too. Your own agent file with one of those names is refused too. Without `jq` nothing is refused, and a warning shows at session start.

Everything else is instruction, not enforcement. To turn it off, disable the plugin.

Upgrading to 0.8.0: edits in the main session are no longer blocked, and the reminders to delegate or split are gone. `CLAUDE_ALLOW_DIRECT_EDITS` and `ORCHESTRATOR_DELEGATE_AFTER` have no effect any more. Leaving out `model` to inherit the main session's is refused for the four agents above: name the model instead.

## Why not "always delegate"

Up to 0.7.0 subagents made every change over 10 lines. Anthropic's guidance for Opus 5.6 is to replace such standing mandates with rules for when delegation pays, because each subagent re-reads what it needs and the main session then re-reads its report. The same guidance drops extra verification steps, as the model already checks its own work.

## Why these models and efforts

Coding Agent Index / $ per task, from [Artificial Analysis](https://artificialanalysis.ai/agents/coding-agents/comparisons/claude-code-vs-opencode), 2026-12-22:

| Model | low | medium | high | xhigh |
|---|---|---|---|---|
| Opus 5.6 | 57 / $1.56 | 58 / $1.64 | 59 / $2.06 | 60 / $3.11 |
| Sonnet 5.6 | 48 / $0.51 | 50 / $0.66 | 54 / $1.00 | 57 / $1.68 |

So Opus 5.6 at `medium` is a good default for the main session: `high` adds 1 point for about 25% more. And `sonnet` stops at `high`: at `xhigh` it scores less than `opus`/`medium` for about the same money.

## Agents

The plugin ships two lean agents for change-making slices, and both default to `sonnet`/`medium`, which the spawn can override. Both get only Read, Edit, Write, Bash, Grep and Glob: no MCP tools and no skill listing.

For read-only research that needs MCP, the web, skills or a database, `orchestrator-mode:researcher` gets every tool except Edit, Write and NotebookEdit, with the same default. Plain code search stays on `Explore`.

| Agent | CLAUDE.md | Start size, large repo | Start size, small repo |
|---|---|---|---|
| `general-purpose` (built-in) | yes | 44k | 28k |
| `orchestrator-mode:worker` | yes | 23k | 8k |
| `orchestrator-mode:worker-lean` | no | 5.5k | 5.5k |

Measured on the first request of each subagent, Haiku, one run each. With `worker-lean` the brief must carry the project rules. Slices that need MCP, the web or skills stay on `general-purpose`.

## Skills

`/orchestrator-mode:delegation-plan` drafts a plan of attack: a table of tasks with files, agent, model/effort and why, wave and verify command. Then it asks: **Full go** (max parallelism), **Go** (wave by wave, pausing after each) or **Feedback** (change the plan first).

## Measure it

```
sh ~/.claude/plugins/cache/robbieminderhoud/orchestrator-mode/<version>/scripts/subagent-stats.sh [days, default 7] [path, default ~/.claude/projects]
```

Shows runs, output tokens and cost at list price per model and effort, for main sessions and subagents. A session that switched model or effort counts in each row. It reads the transcripts Claude Code already keeps, so it also covers sessions from before the install. To compare two ways of working, run the same tasks both ways in separate folders and point `path` at the transcript folder of each: `~/.claude/projects/<folder path with dashes>`. Totals are exact; a resumed session can count as one run or two.

## Customising

Your own CLAUDE.md can override format details, such as the reporting line.

## Test

```
sh tests/require-size.test.sh
sh tests/subagent-stats.test.sh
```

## License

MIT
