# diary

A skill and an hourly job for macOS. It keeps a private diary of your Claude Code sessions, and once a week suggests changes to your `CLAUDE.md` and skills, based on what went wrong. In testing: details may still change.

## Install or update

```
git clone https://github.com/Myrras/claude-setup
sh claude-setup/skills/diary/install.sh
```

Or ask Claude to do it. To update, run `git pull` and the script again. Needs Claude Code and the Xcode command line tools (for Python).

The script copies this folder to `~/.claude/skills/diary` and starts the launchd job `claude-diary`. The first run covers the days that still have conversations, 30 at most.

## What it does

| Where in `~/claude-diary` | What | Limit |
|---|---|---|
| `2026-12-29.md` | One page per day: done, decided, open, went wrong | 15 items |
| `2026-12.md` | One page per month, after about five weeks. The days move to `archive` | 25 items |
| `reviews/2026-W52.md` | One review per week, announced with a notification | 3 suggestions |

- **Look things up**: ask Claude "what did we decide about X?" or "what did I do last Tuesday?".
- **Weekly review**: say "go through the diary review". Nothing changes until you choose.
- **No overload**: nothing from the diary loads by itself. Claude reads only the pages that match. An instruction file over 8,000 characters only gets suggestions that don't make it longer.

The job runs every hour and catches up on days the computer was off. Only your own conversations count, not subagents, `claude -p` or SDK runs.

## Privacy and usage

- The text of your conversations is sent to Claude once more, with your own login. The pages stay on your computer, readable only by you.
- The pages can hold confidential information from your work. The prompt leaves out personal data, and known key formats are removed, but that is no guarantee. Keep the folder out of repositories and synced folders.
- It uses one Sonnet call per day with conversations, up to about 70k tokens for a busy day, one per month, and one Opus call per week. The first run writes up to 30 days at once.

## Obsidian

Choose "Open folder as vault" and pick `~/claude-diary`. The project names are links, so the graph shows which days belong to which project.

## Remove

```
launchctl bootout gui/$(id -u)/claude-diary
rm ~/Library/LaunchAgents/claude-diary.plist
rm -r ~/.claude/skills/diary
```

The diary itself stays in `~/claude-diary`.
