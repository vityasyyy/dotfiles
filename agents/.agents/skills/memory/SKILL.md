---
name: memory
description: Use when persisting a durable preference or correction, deciding where a fact belongs, writing a plan or handoff at a task or agent boundary, or recalling past task state.
metadata:
  audience: ai-coding-agent
  workflow: memory
---

# Memory

Plain Markdown files only — no databases, no indexers, no custom CLIs. One fact lives in one tier.

| Tier | Where | Budget | Holds |
|---|---|---|---|
| 0 | [`agents/.agents/AGENTS.md`](../../AGENTS.md) (symlinked to every harness) | ≤110 lines | global invariants loaded every session |
| 1 | `<repo>/AGENTS.md` | ≤80 lines | repo commands, conventions, gotchas |
| 2 | `~/.local/share/agent-memory/{tasks,handoffs}/` | plain Markdown | task `plan.md`, `handoff.md`, decisions |

## Routing a fact

- **Changes behavior every session → Tier 0.** Merge one terse bullet into an existing section. An explicit "remember/always/never" is policy, not a task note — propose the edit directly and ask before committing dotfiles changes.
- **True for one repo only → Tier 1.** Update `<repo>/AGENTS.md`.
- **True for one task only → Tier 2.** Write `~/.local/share/agent-memory/tasks/YYYY-MM-DD-<slug>/plan.md` for standard/high-impact work or work crossing sessions; trivial work stays in chat. Archive finished task directories under `~/.local/share/agent-memory/tasks/archive/`.

Never store secrets or credentials in any tier.

## Handoff template

Write `~/.local/share/agent-memory/handoffs/YYYY-MM-DD-<slug>.md` at checkpoints and session boundaries:

```markdown
# Handoff — <task>
Date:
Repo:
Branch:
Goal:
Plan: <task plan path or chat>
Acceptance:
Gate:
State: done | in progress | blocked
Decisions: what + why
Files: exact paths
Commands: worked / failed
Next: one next action
Open questions:
```
