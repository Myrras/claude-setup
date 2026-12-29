#!/bin/sh
# SessionStart: inject ORCHESTRATOR.md plus one mode line. ORCHESTRATOR_MODE: off (nothing), on (default), enforce.
case "$ORCHESTRATOR_MODE" in
  off) exit 0 ;;
  ''|on) mode='Mode: on. No hook blocks edits; follow these rules yourself.' ;;
  enforce) mode='Mode: enforce. A hook refuses Write and any Edit over 10 lines in the main session.' ;;
  *) mode='Mode: on. ORCHESTRATOR_MODE has an unknown value (use off, on or enforce); tell the user.' ;;
esac
cat "$(dirname "$0")/../ORCHESTRATOR.md"
printf '\n%s\n' "$mode"
