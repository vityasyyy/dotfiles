# Agent Workflow

Cross-harness workflow shared by OpenCode, Claude Code, Codex, and Antigravity (orchestrated via T3 Code).

## Spine

Every non-trivial change follows [`AGENTS.md`](../agents/.agents/AGENTS.md):

```
inspect → contract → implement → verify → review → report
```

- **Global rules:** [`agents/.agents/AGENTS.md`](../agents/.agents/AGENTS.md)
- **Shared skills:** [`agents/.agents/skills/`](../agents/.agents/skills/)
- **Shell safety hook:** [`agents/.agents/hooks/guard-shell`](../agents/.agents/hooks/guard-shell) (PreToolUse across Claude, Codex, Gemini/Antigravity)
- **Review lane:** in T3 Code, `delegate_task` with `role: review` on OpenCode `opencode-go/deepseek-v4.1-flash` (`low` light/delta, `high` default, `max` high-impact round 1). Outside T3, use the Claude or OpenCode `review` subagent.

## Verification

```sh
./scripts/check-agent-config.sh
./scripts/tests/guard-shell.sh
```
