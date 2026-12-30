#!/bin/sh
# Installs or updates the diary for the current macOS user: the skill and an hourly launchd job.
set -eu
from=$(cd "$(dirname "$0")" && pwd)
to="$HOME/.claude/skills/diary"
job=claude-diary
plist="$HOME/Library/LaunchAgents/$job.plist"

stop() { echo "$1" >&2; exit 1; }
[ "$(uname)" = Darwin ] || stop "The diary needs macOS: it runs as a launchd job."
xcode-select -p >/dev/null 2>&1 || stop "The diary needs Python. Run: xcode-select --install"
command -v claude >/dev/null || stop "Install Claude Code first."
[ ! -e "$to" ] || [ -f "$to/diary.py" ] || stop "You already have another skill in $to."
/usr/bin/python3 "$from/test_diary.py" >/dev/null || stop "The test failed, nothing is installed."

mkdir -p "$to" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
for f in SKILL.md diary.py test_diary.py install.sh; do
  [ "$from" = "$to" ] || cp "$from/$f" "$to/$f"
done

cat > "$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>$job</string>
  <key>ProgramArguments</key><array><string>/usr/bin/python3</string><string>$to/diary.py</string></array>
  <key>RunAtLoad</key><true/>
  <key>StartInterval</key><integer>3600</integer>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/$job.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/$job.log</string>
</dict></plist>
EOF
launchctl bootout "gui/$(id -u)/$job" 2>/dev/null || true
# The old job can take a moment to stop.
for _ in 1 2 3 4 5; do
  launchctl bootstrap "gui/$(id -u)" "$plist" 2>/dev/null && { echo "Installed. The diary appears in ~/claude-diary, the log is $HOME/Library/Logs/$job.log"; exit 0; }
  sleep 1
done
stop "The hourly job did not start. Try: launchctl bootstrap gui/$(id -u) $plist"
