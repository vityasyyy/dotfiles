# Agent Memory

Plain Markdown files only — no databases, indexers, or custom CLI scripts.

## Tiers

| Tier | Location | Scope |
| --- | --- | --- |
| 0 | [`agents/.agents/AGENTS.md`](../agents/.agents/AGENTS.md) | Global rules (≤110 lines), symlinked to OpenCode, Claude, Codex, and Antigravity |
| 1 | `<repo>/AGENTS.md` | Repo-specific commands, conventions, and gotchas (≤80 lines) |
| 2 | `~/.local/share/agent-memory/{tasks,handoffs}/` | Per-task `plan.md` and session `handoff.md` files (local to the machine, never committed) |

## Usage

- **Plans:** write `~/.local/share/agent-memory/tasks/YYYY-MM-DD-<slug>/plan.md` for multi-step or cross-session work. Archive completed tasks under `tasks/archive/`.
- **Handoffs:** write `~/.local/share/agent-memory/handoffs/YYYY-MM-DD-<slug>.md` at checkpoints or when switching sessions/models/machines. See [`memory/SKILL.md`](../agents/.agents/skills/memory/SKILL.md) for the template.
- **Secrets:** never write tokens, keys, or credentials to any tier.
