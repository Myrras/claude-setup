# robbieminderhoud

Claude Code plugin marketplace.

```
claude plugin marketplace add RobbieMinderhoud/claude-setup
claude plugin install orchestrator-mode@robbieminderhoud
claude plugin install tldr-checklist@robbieminderhoud
```

Existing installs: run `claude plugin marketplace update robbieminderhoud`, nothing else. The old URL RobbieMinderhoud/claude-orchestrator-mode keeps working via GitHub's redirect.

## Plugins

- [orchestrator-mode](plugins/orchestrator-mode/): Main session orchestrates, verifies and makes small edits; subagents make the other changes. Optionally enforced by a PreToolUse hook.
- [tldr-checklist](plugins/tldr-checklist/): Teaches a TL;DR / → You reply format; side pane with the latest TL;DR, goal, next step, blockers and a persistent → You checklist
