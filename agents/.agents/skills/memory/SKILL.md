---
name: memory
description: Use when persisting a durable preference or correction, deciding where a fact belongs, writing a handoff at a task or agent boundary, or recalling past session context.
metadata:
  audience: ai-coding-agent
  workflow: memory
---

# Memory

Four tiers; one fact lives in one tier. Retrieval is a query, never a context
dump. `feature-workflow` owns checkpoints; this skill owns tiers and the
handoff template. Commands use `MEM=~/.agents/skills/memory/scripts/mem`.

| Tier | Where | Budget | Holds |
|---|---|---|---|
| 0 | [`agents/.agents/AGENTS.md`](../../AGENTS.md), linked into every harness | ≤110 lines | invariants loaded every session |
| 1 | `<repo>/AGENTS.md` + `.opencode/memory/` | ≤80 lines | commands, conventions, gotchas |
| 2 | `~/.local/share/agent-memory/{tasks,handoffs}/` | structured | plan, handoff, decisions |
| 3 | `~/.local/share/agent-memory/` | unbounded | session index, digests, incidents, eval runs |

## Routing a fact

- Changes behavior every session → Tier 0. One terse bullet, merged into an
  existing section, never duplicated. An explicit user "remember/always/never"
  is policy, not a task note: propose the owning diff now and keep the incident
  as evidence.
- True for this repo only → Tier 1.
- True for this task only → Tier 2. Use task state for standard and
  high-impact work, or when work crosses a session or a context rollover;
  trivial work stays in chat. A user-requested `docs/plans/` copy is
  gitignored and never committed.
- History, prior decisions, "where did we…" → Tier 3.

Never store secrets or credentials in any tier.

## Tier 0 rules

- The canonical source is `~/dotfiles/agents/.agents/AGENTS.md`; every harness
  entrypoint links to it. Edit the canonical file, never the `~` symlinks.
- Match `## <Topic> (<date> — standing)`.
- Adding a rule requires deleting or merging one. The cap is the point.
- Do not commit Tier 0 edits without the user's approval; the user reviews
  dotfiles changes.

## Tier 2: task state and handoff

Write the handoff at plan time and at every checkpoint. Use it to roll over at
a semantic boundary: task done, agent or model switch, high-stakes checkpoint,
or when compaction did not free room.

```sh
$MEM plan --task "short title"
$MEM handoff --task "short title"
```

`plan` scaffolds a task-state plan; `handoff` scaffolds the template below and
prints its path. Both are idempotent.

```markdown
# Handoff — <task>
Date:
Repo:
Branch:
Goal:
Plan: task-state path or chat
Ledger: tasks/<task>/ledger.jsonl
Acceptance:
Gate:
State: done | in progress | blocked
Decisions: what + why
Files: exact paths
Commands: worked / failed
Next: one next action
Open questions:
```

The handoff points at the plan. Update both at checkpoints; archive the task
directory under `~/.local/share/agent-memory/tasks/archive/` when the task ends.
Standard and high-impact plans live in task state: compaction may summarize the
conversation, but the plan file is the contract. The ledger records execution
evidence: `ledger init` after the plan, `ledger claim --author` for session
claims, and `ledger status` plus `ledger verify --all` for review. It lives at
`~/.local/share/agent-memory/tasks/<task>/ledger.jsonl`.
A stale plan is worse than none. For an OpenCode boundary rollover, `handoff`
writes the handoff, exports the transcript, and continues in a new session;
re-read both first, never trust a summary alone.

## Tier 3: recall

```sh
$MEM stats
$MEM search "query terms" --limit 10
$MEM sessions --limit 20
$MEM metrics --since 30d
$MEM skills --since 30d
$MEM index
```

`metrics` reports tokens, context, and turn latency per agent/model plus the
top sessions; `skills` counts actual `skill` tool calls and flags IDs outside
the local skill directories. Both read the OpenCode database and print
aggregates, never message content. Use them for the baseline and the weekly
routing/token review.

The FTS5 index over OpenCode `session_message` lives at
`~/.local/share/agent-memory/index.db`, rebuilds when the session database
changes, and returns date, title, and snippets. Open the source session only
when the snippet is insufficient. Codex transcripts are not indexed yet.

## Tier 3: incidents

The incident log is evidence, not policy. One JSON line per miss, append-only:
`~/.local/share/agent-memory/incidents/incidents.jsonl`.

Capture when a correction, review must-fix, or debug root cause reveals a
**rule or eval gap**:

```sh
$MEM incident --signal correction --category rule \
  --pattern-key "code-review:missing-negative-case" \
  --root-cause "review missed the empty-input branch" \
  --artifact agents/.agents/skills/code-review/SKILL.md \
  --evidence "PR #123"
```

- `signal`: `correction`, `review`, `debug`, `edge`.
- `category`: `routing`, `rule`, `eval-gap`, `process`, `code`.
- `pattern_key`: `<skill-or-artifact>:<failure-class>`, lowercase. Name the
  class, not the instance; it is the dedupe handle.
- Required: `--signal`, `--category`, `--pattern-key`, `--root-cause`.
- Pass `--artifact` when a file owns the fix; a null artifact forces the retro
  to rediscover the owner.

Do not log one-off task mistakes or code edge cases; those go into the
repository's tests. Log the process lesson.

`$MEM incidents` filters; `$MEM repeats --since 90d` prints keys seen on two or
more distinct dates.

### Retro

Triggered by a repeat on two or more distinct dates, or an explicit
"remember/always/never". Read the evidence, name the process cause, choose the
smallest artifact change, and cap the retro at three proposals.

- Dataset changes (a trigger-matrix row or eval case) are evidence and may be
  appended directly; they do not change a rule.
- Policy changes (Tier 0, skill text, router, check scripts) go on a branch and
  PR; the incident lines stay in the ledger, never in the PR body. The user
  approves.
- Write the eval run to `~/.local/share/agent-memory/evals/YYYY-MM-DD.md` and
  quote the summary in the PR body.
- The `retro` skill owns the proposal format; a single incident never edits a
  rule.

## Session protocol

1. Start: read Tier 0, the repo `AGENTS.md`, and the active plan; the handoff
   or `ls ~/.local/share/agent-memory/tasks/` gives its path.
2. Checkpoint: update the plan and handoff with decisions, files, and next.
3. Boundary rollover: refresh the handoff first; OpenCode runs
   `session-handoff start`, other harnesses start a fresh session from it.
   Re-read it in the new session. Within a task, let compaction handle
   overflow, then re-read the plan.
4. End: write a digest (goal, outcome, decisions, files, open questions) and
   index it; run `$MEM repeats` and hand any repeat to `retro`. Start a new
   session for the next task.
5. Never let a session hit its context limit without a current plan;
   compaction is the safety net, not the contract.

## Exclusions

One-off requests: just do them. Project conventions: repo `AGENTS.md`. Secrets:
never written anywhere. Transcripts: Tier 3 only; never paste them into Tier 0.

Setup and recovery on another machine: `~/dotfiles/docs/agent-memory.md`.
