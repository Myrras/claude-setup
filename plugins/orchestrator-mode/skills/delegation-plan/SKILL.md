---
name: delegation-plan
description: Use when the user asks for a delegation plan or plan of attack, or when multi-task work is about to fan out to subagents; it lists the tasks, suggests a model per task, and asks for feedback, go or full go.
---

# Delegation plan

Follow `ORCHESTRATOR.md` (when to delegate, sizing model and effort, subagent types, check once). Do not restate it here.

Loaded only for the parallel-writer rules: read "Parallel writers" and skip the Ask step.

## 1. Interpret

State the goal and the done-criterion in 1-2 lines. Read only enough code to cut the work. Delegate bigger investigations, and the slicing itself to a `Plan` agent on `opus`/`high` when the main session runs a smaller model than the work needs.

## 2. Plan

One table, one row per vertical slice: one working, testable behaviour through every layer it needs (about 1–3 files). Never slice by layer ("all backend", "all UI"). The same small edit across many files is one slice. Do not split below one behaviour.

| # | Task | Files owned | Agent | Model/effort and why | Wave | Depends on | Verify | Status |
|---|------|-------------|-------|--------------|------|------------|--------|--------|

- Agent: `orchestrator-mode:worker`, `orchestrator-mode:worker-lean`, `Explore`, `orchestrator-mode:researcher`, `general-purpose` or `main`.
- Model/effort and why: size each task as in "Size the task" in `ORCHESTRATOR.md` and give the reason in a few words. Always name both, never "inherit". Work the main session should do itself is a row with agent `main`: do it in its wave, after spawning the others, and commit it on the integration branch.
- Status: planned / running / done / failed. Keep it current in every progress report.
- No two tasks own the same file. Fix shared contracts first.

Under the table:
- Waves: wave 1 = all independent tasks; wave N = tasks that need earlier output.
- Final step: merge + tests, plus a reviewer only where `ORCHESTRATOR.md` asks for one.

## 3. Ask

Use AskUserQuestion with three options:
- **Full go**: run everything at max parallelism.
- **Go**: wave by wave, pausing after each wave.
- **Feedback**: the user changes the plan.

Feedback: revise the table, ask again. Spawn nothing before Go or Full go.

## 4. Go

Spawn all tasks of the current wave in one message, in the background, one worktree per writer. Each brief starts with its `Size:` line, as `ORCHESTRATOR.md` says. When they finish, check each once, as `ORCHESTRATOR.md` says. Report a short wave result with the updated table, then ask: next wave / Feedback / Full go for the rest / Stop.

## 5. Full go

Spawn every independent task at once, as many in parallel as the plan allows. Start each next-wave task as soon as its dependencies are checked, without asking. Pause only for a failure a `SendMessage` fix cannot solve, or a decision that belongs to the user. Then merge (see Parallel writers), check as `ORCHESTRATOR.md` says, and report with the final table.

## Parallel writers

For two or more writers at once (the main session counts as one):

- Fix shared contracts (a type, interface, IPC signature, schema) first, in the briefs or in one small spawn, then fan out.
- Writers never share a working tree. The main session works on the integration branch; every other writer gets its own git worktree on its own branch from the same base (`isolation: "worktree"`, the host's worktree tool, or `git worktree add` by the subagent). Read-only tasks need none.
- Dependent tasks go in a next wave, once the previous wave is checked.
- Merge the slice branches into one integration branch yourself and run the tests there.
- A conflict goes back to the slice that owns the file.
- A single writer needs no worktree and no merge, unless another writer is active in the same tree.
