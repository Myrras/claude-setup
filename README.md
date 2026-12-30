# robbieminderhoud

Claude Code plugin marketplace.

```
claude plugin marketplace add RobbieMinderhoud/claude-setup
claude plugin install orchestrator-mode@robbieminderhoud
claude plugin install session-diary@robbieminderhoud
```

Existing installs: run `claude plugin marketplace update robbieminderhoud`, nothing else. The old URL RobbieMinderhoud/claude-orchestrator-mode keeps working via GitHub's redirect.

## Plugins

- [orchestrator-mode](plugins/orchestrator-mode/): Delegates only when it pays, and sizes model and effort for every subagent.
- [session-diary](plugins/session-diary/): Keeps a private diary of your Claude Code sessions, one page per day, and suggests better instructions once a week.
