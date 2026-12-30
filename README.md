# robbieminderhoud

Claude Code plugin marketplace.

```
claude plugin marketplace add RobbieMinderhoud/claude-setup
claude plugin install orchestrator-mode@robbieminderhoud
```

Existing installs: run `claude plugin marketplace update robbieminderhoud`, nothing else. The old URL RobbieMinderhoud/claude-orchestrator-mode keeps working via GitHub's redirect.

## Plugins

- [orchestrator-mode](plugins/orchestrator-mode/): Delegates only when it pays, and sizes model and effort for every subagent.

## Skills

- [diary](skills/diary/): Keeps a private diary of your Claude Code sessions and suggests better instructions once a week. macOS only, in testing.
