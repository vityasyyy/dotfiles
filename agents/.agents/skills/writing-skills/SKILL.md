---
name: writing-skills
description: Use when creating new skills, editing existing skills, or verifying skills work before deployment
metadata:
  audience: ai-coding-agent
  workflow: meta
---

# Writing Skills

Skills are reusable Markdown playbooks loaded on demand. Keep each skill focused, terse, and directly actionable.

## Structure

- Path: `agents/.agents/skills/<kebab-name>/SKILL.md`
- Required YAML frontmatter:
  ```yaml
  ---
  name: <kebab-name>
  description: Use when <clear trigger conditions> — <what it produces / excludes>
  ---
  ```
- `name` must match the parent directory name.
- `description` is the routing signal every harness reads at startup: state *when to use* and *when NOT to use* in 1–2 crisp sentences.

## Authoring rules

1. **One owner per rule:** link to `AGENTS.md` or another skill rather than duplicating rules.
2. **Concrete over abstract:** prefer checklists, tables, and exact gates over essays.
3. **Stay lean:** target 40–200 lines; split into `references/` only when a large lookup table would otherwise bloat the core flow.
4. **No dead references:** never mention scripts, paths, or tools that do not exist.
5. **Verify before committing:** run `./scripts/check-agent-config.sh` and confirm the skill loads cleanly across harnesses via `./install.sh --check`.
