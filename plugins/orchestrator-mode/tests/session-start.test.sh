#!/bin/sh
root="$(cd "$(dirname "$0")" && pwd)/.."
hook="$root/hooks/session-start.sh"
fail=0
unset ORCHESTRATOR_MODE CLAUDE_PLUGIN_ROOT

check() { # name, ok(0/1)
  if [ "$2" -eq 0 ]; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi
}
injects() { # name, mode line, output
  [ "$3" = "$(cat "$root/ORCHESTRATOR.md"; printf '\n%s' "$2")" ]; check "$1" $?
}

on='Mode: on. No hook blocks edits; follow these rules yourself.'
out=$(ORCHESTRATOR_MODE=off sh "$hook"); rc=$?
[ -z "$out" ] && [ $rc -eq 0 ]; check "off is silent" $?
injects "unset is on" "$on" "$(sh "$hook")"
injects "empty is on" "$on" "$(ORCHESTRATOR_MODE= sh "$hook")"
injects "on" "$on" "$(ORCHESTRATOR_MODE=on sh "$hook")"
injects "enforce" 'Mode: enforce. A hook refuses Write and any Edit over 10 lines in the main session.' "$(ORCHESTRATOR_MODE=enforce sh "$hook")"
injects "unknown is on, value not echoed" 'Mode: on. ORCHESTRATOR_MODE has an unknown value (use off, on or enforce); tell the user.' "$(ORCHESTRATOR_MODE=bogus sh "$hook")"

exit $fail
