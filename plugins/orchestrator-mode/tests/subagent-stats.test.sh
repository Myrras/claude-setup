#!/bin/sh
script="$(cd "$(dirname "$0")" && pwd)/../scripts/subagent-stats.sh"
fail=0
dir=$(mktemp -d); trap 'rm -rf "$dir"' EXIT
mkdir -p "$dir/p/s/subagents"

msg() { # id, model, timestamp, input tokens, output tokens
  printf '{"type":"assistant","timestamp":"%s","effort":"low","message":{"id":"%s","model":"%s","usage":{"input_tokens":%s,"output_tokens":%s}}}\n' "$3" "$1" "$2" "$4" "$5"
}
# Sonnet: 1M in + 100k out = $3. The first message is logged twice (partial, then final) and copied to a second file.
{ msg a claude-sonnet-5-6 2026-12-01T10:00:00.000Z 1000000 5; msg a claude-sonnet-5-6 2026-12-01T10:00:00.000Z 1000000 100000
  msg b claude-sonnet-5-6 2026-12-01T10:02:00.000Z 0 0; echo 'not json'; } > "$dir/p/s/subagents/agent-1.jsonl"
msg a claude-sonnet-5-6 2026-12-01T10:00:00.000Z 1000000 100000 > "$dir/p/s/subagents/agent-2.jsonl"
# Haiku above 100k prompt tokens costs 5x: 200k in = $0.10
msg c claude-haiku-5-5 2026-12-01T10:00:00.000Z 200000 0 > "$dir/p/s.jsonl"
# Fast mode costs 2x: 1M in = $8
msg g claude-opus-5-5 2026-12-01T10:00:00.000Z 1000000 0 | sed 's/"usage":{/&"speed":"fast",/' > "$dir/p/u.jsonl"
# A session that switches model halfway: each model keeps its own cost
{ msg d claude-new-9 2026-12-01T10:00:00.000Z 1 7; msg e claude-opus-5-6 2026-12-01T10:00:00.000Z 1000000 0; } > "$dir/p/t.jsonl"

out=$(sh "$script" 36500 "$dir" | tr -s ' ' | sed 's/ $//')
has() { if printf '%s\n' "$out" | grep -qxF -- "$2"; then echo "ok   $1"; else echo "FAIL $1"; printf '%s\n' "$out"; fail=1; fi; }
has "dedupes messages, prices and times a subagent" "sub claude-sonnet-5-6 low 1 100000 3 3 2"
has "haiku long-prompt price" "main claude-haiku-5-5 low 1 0 0.1 0.1 -"
has "unknown model is marked" "main claude-new-9 low 1 7 >0 >0 -"
has "fast mode price" "main claude-opus-5-5 low 1 0 8 8 -"
has "switched model gets its own row" "main claude-opus-5-6 low 1 0 4 4 -"
# Two runs of $4 and $12, found through a relative path
mkdir -p "$dir/two/subagents"
msg h claude-opus-5-6 2026-12-01T10:00:00.000Z 1000000 0 > "$dir/two/subagents/1.jsonl"
msg i claude-opus-5-6 2026-12-01T10:00:00.000Z 3000000 0 > "$dir/two/subagents/2.jsonl"
out=$(cd "$dir/two" && sh "$script" 36500 subagents | tr -s ' ' | sed 's/ $//')
has "even count median, relative subagents path" "sub claude-opus-5-6 low 2 0 8 16 0"
# Works 2 minutes, is continued 5 hours later. Lines without a UTC timestamp are skipped, null tokens count as 0. Read through a symlink.
mkdir -p "$dir/idle/subagents"
{ msg j claude-opus-5-6 2026-12-01T10:00:00.000Z 0 0; msg k claude-opus-5-6 2026-12-01T10:02:00.000Z 0 0
  msg l claude-opus-5-6 2026-12-01T15:02:00.000Z 0 0; msg m claude-opus-5-6 "" 9 9 | sed 's/"timestamp":"",//'
  msg n claude-opus-5-6 2026-12-01T10:00:00+00:00 9 9; msg o claude-opus-5-6 2026-12-01T10:01:00.000Z null null; } > "$dir/idle/subagents/1.jsonl"
ln -s idle "$dir/link"
out=$(sh "$script" 36500 "$dir/link" | tr -s ' ' | sed 's/ $//')
has "idle time and odd lines left out, symlinked path" "sub claude-opus-5-6 low 1 0 0 0 2"
# The files are new, the messages are from before the period
msg f claude-opus-5-6 2020-01-01T10:00:00.000Z 1000000 0 > "$dir/old.jsonl"
if sh "$script" 7 "$dir/old.jsonl" | grep -q opus; then echo "FAIL old messages in a new file are left out"; fail=1; else echo "ok   old messages in a new file are left out"; fi
sh "$script" x >/dev/null 2>&1
if [ $? -eq 1 ]; then echo "ok   bad days refused"; else echo "FAIL bad days refused"; fail=1; fi

exit $fail
