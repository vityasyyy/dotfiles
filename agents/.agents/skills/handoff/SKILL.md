---
name: handoff
description: Use when the task is done or switching agents/models, at a high-stakes checkpoint, when context is nearly full, or when the user asks for a handoff. Writes a plain Markdown handoff from session evidence so a fresh session can continue cleanly.
metadata:
  audience: ai-coding-agent
  workflow: memory
---

# Handoff

Write a self-contained Markdown handoff from actual session evidence — never invent or guess state.

## When to write one

- Task finished or paused at a clean checkpoint
- Switching agents, models, or machines
- Context is tight and compaction isn't freeing enough room
- User explicitly asks for a handoff

## Steps

1. Verify current git branch, status, and latest passing/failing commands from real output.
2. Write `~/.local/share/agent-memory/handoffs/YYYY-MM-DD-<slug>.md` using the `memory` skill's template.
3. Point to the task `plan.md` (if one exists) and list exact file paths, decisions + rationale, verification evidence, and one concrete next action.
4. Return the handoff file path to the user so the next session can read it first and resume without re-deriving context.
