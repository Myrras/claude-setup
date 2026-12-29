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
msg d claude-new-9 2026-12-01T10:00:00.000Z 1 7 > "$dir/p/t.jsonl"

out=$(sh "$script" 7 "$dir" | tr -s ' ' | sed 's/ $//')
has() { if printf '%s\n' "$out" | grep -qxF -- "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
has "dedupes messages, prices and times a subagent" "sub claude-sonnet-5-6 low 1 100000 3 3 2"
has "haiku long-prompt price" "main claude-haiku-5-5 low 1 0 0.1 0.1 -"
has "unknown model is marked" "main claude-new-9 low 1 7 >0 >0 -"
[ $fail -eq 0 ] || printf '%s\n' "$out"
sh "$script" x >/dev/null 2>&1
if [ $? -eq 1 ]; then echo "ok   bad days refused"; else echo "FAIL bad days refused"; fail=1; fi

exit $fail
