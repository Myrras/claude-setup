# session-diary

A Claude Code plugin. It keeps a diary of your sessions, one page per day, and once a week suggests lines for your `CLAUDE.md` and skills, based on what went wrong.

## Install

```
claude plugin marketplace add RobbieMinderhoud/claude-setup
claude plugin install session-diary@robbieminderhoud
```

Needs `python3` 3.9 or later. Tested on macOS; Linux should work, Windows is not tested.

## What it does

- **A page per day** in `~/claude-diary`, with per project what was done, decided, left open and went wrong. It is written when you start Claude Code, in the background. Days without Claude are caught up later, up to 30 days back. The first run covers the last 7 days.
- **A review per week** in `~/claude-diary/reviews`, with at most 5 suggested changes to your instructions. A message at session start tells you when one is waiting. Say "go through the diary review"; nothing changes until you choose.
- **Look things up**: ask "what did we decide about X?" or "what did I do last Tuesday?".

Only your own conversations count. Subagents, `claude -p` and SDK runs are left out.

## Privacy and usage

- The text of your conversations is sent to Claude once more, with your own login. The pages stay on your computer, readable only by you, and nothing is uploaded elsewhere.
- The pages can hold confidential information from your work. The prompt leaves out personal data, and known key formats are removed, but that is no guarantee. Keep the folder out of repositories and synced folders.
- It uses one Sonnet call per day with conversations, up to about 70k tokens for a busy day, and one Opus call per week.

## Obsidian

Choose "Open folder as vault" and pick `~/claude-diary`. The project names are links, so the graph shows which days belong to which project.

## Remove

Uninstall the plugin. The diary stays; delete `~/claude-diary` yourself if you don't want it.

## Test

```
python3 plugins/session-diary/tests/test_diary.py
```
