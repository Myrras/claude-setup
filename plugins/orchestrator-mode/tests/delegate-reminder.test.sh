#!/bin/sh
hook="$(cd "$(dirname "$0")" && pwd)/../hooks/delegate-reminder.sh"
export ORCHESTRATOR_STATE_DIR=$(mktemp -d)
trap 'rm -rf "$ORCHESTRATOR_STATE_DIR"' EXIT
fail=0
unset ORCHESTRATOR_DELEGATE_AFTER ORCHESTRATOR_MODE

run() { printf '%s' "$1" | sh "$hook"; }
ev() { # event, session, [extra json fields]
  printf '{"hook_event_name":"%s","session_id":"%s"%s}' "$1" "$2" "$3"
}

check() { # name, expect(none|remind), input
  out=$(run "$3"); rc=$?
  case "$2" in
    remind) [ $rc -eq 0 ] && printf '%s' "$out" | jq -e '.hookSpecificOutput.additionalContext | length > 0' >/dev/null 2>&1 ;;
    none) [ -z "$out" ] && [ $rc -eq 0 ] ;;
  esac
  r=$?
  if [ $r -eq 0 ] && printf '%s' "$out" | grep -qiE 'deny|block'; then r=1; fi
  if [ $r -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}

bash_call() { ev PostToolUse "$1" ',"tool_name":"Bash"'; }

silent() { # label, count, call function, session
  i=1
  while [ $i -le $2 ]; do check "$1 $i silent" none "$($3 $4)"; i=$((i + 1)); done
}

silent "call" 7 bash_call s1
check "call 8 reminds" remind "$(bash_call s1)"
silent "call after 8 +" 7 bash_call s1
out=$(run "$(bash_call s1)")
if printf '%s' "$out" | jq -e '.hookSpecificOutput.additionalContext | test("^Orchestrator mode: 16 ")' >/dev/null 2>&1
then echo "ok   call 16 reminds with count"; else echo "FAIL call 16 reminds with count"; fail=1; fi

mcp() { ev PostToolUse "$1" ',"tool_name":"mcp__gitlab__get-issue"'; }
silent "mcp call" 7 mcp m1
check "mcp call 8 reminds" remind "$(mcp m1)"

sub() { ev PostToolUse "$1" ',"agent_id":"abc","tool_name":"Bash"'; }
silent "subagent call" 8 sub a1
silent "main after subagent call" 7 bash_call a1
check "main call 8 reminds" remind "$(bash_call a1)"

silent "before prompt call" 7 bash_call p1
check "UserPromptSubmit silent" none "$(ev UserPromptSubmit p1)"
silent "after prompt reset call" 7 bash_call p1

silent "before stop call" 7 bash_call t1
check "Stop silent" none "$(ev Stop t1)"
silent "after stop reset call" 7 bash_call t1

export ORCHESTRATOR_DELEGATE_AFTER=2
check "override call 1 silent" none "$(bash_call o1)"
check "override call 2 reminds" remind "$(bash_call o1)"
unset ORCHESTRATOR_DELEGATE_AFTER

export ORCHESTRATOR_MODE=off ORCHESTRATOR_DELEGATE_AFTER=1
check "off mode silent" none "$(bash_call off1)"
unset ORCHESTRATOR_MODE ORCHESTRATOR_DELEGATE_AFTER

check "garbage input silent" none 'garbage'
check "empty input silent" none ''
check "no session_id silent" none '{"hook_event_name":"PostToolUse","tool_name":"Bash"}'

for i in 1 2 3 4 5 6 7; do run "$(bash_call x1)" >/dev/null; done
check "separate session counts separately" none "$(bash_call x2)"
check "first session still reminds" remind "$(bash_call x1)"

exit $fail
