#!/bin/sh
hook="$(cd "$(dirname "$0")" && pwd)/../hooks/require-size.sh"
fail=0

check() { # name, expected text in the deny reason ('' = passes), tool_input
  out=$(printf '{"tool_name":"Agent","tool_input":%s}' "$3" | sh "$hook"); rc=$?
  if [ -z "$2" ]; then [ -z "$out" ]; else printf '%s' "$out" | grep -q "\"permissionDecision\":\"deny\".*pass $2 explicitly"; fi
  if [ $? -eq 0 ] && [ $rc -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}

check "both set passes" "" '{"subagent_type":"Explore","model":"haiku","effort":"low"}'
check "both missing denied" "model and effort" '{"subagent_type":"general-purpose"}'
check "no type counts as general-purpose" "model and effort" '{"prompt":"x"}'
check "empty type counts as general-purpose" "model and effort" '{"subagent_type":""}'
check "other spelling denied" "model and effort" '{"subagent_type":"General Purpose"}'
check "model missing denied" "model" '{"subagent_type":"Plan","effort":"high"}'
check "effort missing denied" "effort" '{"subagent_type":"Explore","model":"haiku"}'
check "empty model denied" "model" '{"subagent_type":"Explore","model":"","effort":"low"}'
check "fork passes" "" '{"subagent_type":"fork"}'
check "plugin agent passes" "" '{"subagent_type":"orchestrator-mode:worker"}'
check "garbage passes" "" 'garbage'

warn=$(jq -r '.hooks.SessionStart[0].hooks[1].command' "$(dirname "$hook")/hooks.json")
if [ -z "$(sh -c "$warn")" ] && PATH=/nonexistent /bin/sh -c "$warn" | jq -e .systemMessage >/dev/null; then echo "ok   warns only without jq"; else echo "FAIL warns only without jq"; fail=1; fi

exit $fail
