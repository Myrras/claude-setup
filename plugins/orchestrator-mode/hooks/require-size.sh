#!/bin/sh
# PreToolUse (Agent|Task): refuse the four general built-in agents without model and effort; it can silently inherit the main session's.
# Other agent types pass: their own file can set defaults. A fork always runs on the parent's model. Fails open without jq.
jq -c '
  ((.tool_input.subagent_type // "") | if . == "" then "general-purpose" else . end) as $type
  | select($type | ascii_downcase | gsub("[ _]"; "-") | IN("general-purpose", "claude", "explore", "plan"))
  | [("model", "effort") as $k | select((.tool_input[$k] // "") == "") | $k]
  | select(length > 0)
  | {hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny",
      permissionDecisionReason: ("Orchestrator mode: pass " + join(" and ") + " explicitly. haiku: nothing left to decide, or search and extraction; sonnet: details; opus: the approach itself. Effort low, medium or high by how a mistake would be caught.")}}
' 2>/dev/null
exit 0
