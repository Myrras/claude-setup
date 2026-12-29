#!/bin/sh
# Cost, tokens and duration per model/effort, for main sessions and subagents, from the local Claude Code transcripts.
# Usage: subagent-stats.sh [days, default 7] [path, default ~/.claude/projects]
# shortcut: list prices of 2026-12 are hardcoded and unknown models count as 0 and mark the cost with ">", update $prices when prices change.
command -v jq >/dev/null 2>&1 || { echo "jq is required" >&2; exit 1; }
days="${1:-7}"
case "$days" in ''|*[!0-9]*) echo "usage: $0 [days] [path]" >&2; exit 1 ;; esac
root="${2:-$HOME/.claude/projects}"
[ -e "$root" ] || { echo "not found: $root" >&2; exit 1; }

table=$(find -H "$root" -name '*.jsonl' -mtime "-$days" -exec jq -Rrc '
  fromjson? | select(type == "object" and .type == "assistant" and (.timestamp | type == "string" and test("^[0-9-]+T[0-9:]+(\\.[0-9]+)?Z$")) and .message.usage != null and .message.model != "<synthetic>")
  | {id: .message.id, file: input_filename, ts: .timestamp, model: .message.model, effort: (.effort // "?"), u: (.message.usage | .input_tokens //= 0 | .output_tokens //= 0)}
' {} + | jq -rs --arg days "$days" '
  def median: sort | (.[(length - 1) / 2 | floor] + .[length / 2 | floor]) / 2;
  def secs: sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601;
  # Gaps over 10 minutes are idle time: a subagent that was continued later.
  def active: map(.ts | secs) | sort | [.[1:], .[:-1]] | transpose | map(.[0] - .[1] | select(. <= 600)) | add // 0;
  def r2: . * 100 | round / 100;
  # $/1M: input, output, cache read
  {"claude-fable-5-2": [8, 40, 0.2], "claude-opus-5-6": [4, 20, 0.2], "claude-opus-5-5": [4, 20, 0.2],
   "claude-sonnet-5-6": [2, 10, 0.1], "claude-sonnet-5-5": [2, 10, 0.1], "claude-haiku-5-5": [0.1, 0.5, 0.01]} as $prices
  | def cost: .u as $u | $prices[.model] as $p | if $p == null then null else
      ($u.cache_creation.ephemeral_1h_input_tokens // 0) as $h
      | (($u.cache_creation_input_tokens // 0) - $h) as $m
      | (if .model == "claude-haiku-5-5" and ($u.input_tokens + $h + $m + ($u.cache_read_input_tokens // 0)) > 100000 then 5 elif $u.speed == "fast" then 2 else 1 end) as $tier
      | ($u.input_tokens * $p[0] + $m * $p[0] * 1.25 + $h * $p[0] * 2 + ($u.cache_read_input_tokens // 0) * $p[2] + $u.output_tokens * $p[1]) * $tier / 1000000 end;
  # The file filter goes by last change, so a long session still holds messages from before the period.
  map(select((.ts | secs) >= now - ($days | tonumber) * 86400))
  # One message spans several lines, and resumed sessions copy messages to a new file: count each id once.
  | group_by(.id) | map(max_by(.u.output_tokens) + {file: (min_by(.file).file)})
  # A session that switched model or effort counts as one run in each row, so every row holds only its own cost.
  | group_by([.file, .model, .effort]) | map(
      {where: (if .[0].file | test("(^|[/\\\\])subagents[/\\\\]") then "sub" else "main" end),
       model: .[0].model, effort: .[0].effort,
       out: (map(.u.output_tokens) | add), cost: (map(cost // 0) | add), partial: any($prices[.model] == null),
       min: (active / 60)})
  | group_by([.where, .model, .effort])
  | map({where: .[0].where, model: .[0].model, effort: .[0].effort, n: length, out: (map(.out) | median),
         mark: (if any(.partial) then ">" else "" end), med: (map(.cost) | median), total: (map(.cost) | add), min: (map(.min) | median)})
  | sort_by(.where, -.total)
  | (["where", "model", "effort", "runs", "median_out", "median_$", "total_$", "median_min"],
     (.[] | [.where, .model, .effort, .n, .out, .mark + (.med | r2 | tostring), .mark + (.total | r2 | tostring),
             (if .where == "main" then "-" else (.min | r2) end)])) | @tsv
') || exit 1
printf '%s\n' "$table" | if command -v column >/dev/null 2>&1; then column -t; else cat; fi
