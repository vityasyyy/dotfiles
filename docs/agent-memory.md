# Agent memory: setup and recovery

The memory system is four tiers of files plus a local search index and an
incident log. It works on any machine that clones
[this dotfiles repository](../README.md); nothing is stored in the repository
except the [skills](../agents/.agents/skills/) and this guide.

```mermaid
flowchart TD
  R["Tier 0 · global AGENTS.md<br/>invariants · ≤110 lines"]
  P["Tier 1 · repo AGENTS.md<br/>commands and conventions"]
  T["Tier 2 · task state<br/>plan · ledger · next action"]
  H["Handoff<br/>at a task or agent boundary"]
  E["Tier 3 · session index<br/>FTS5 · incidents · evals"]
  R --> P --> T
  T -->|checkpoint| H
  H -->|rehydrate| T
  E -. "mem search" .-> T
```

Tier 0 is always loaded. Tier 1 loads per repository. Tier 2 is the active task
state. Tier 3 is queried, never injected. One canonical
[`agents/.agents/AGENTS.md`](../agents/.agents/AGENTS.md) is linked into
`~/.config/opencode/AGENTS.md`, `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md`,
and `~/.gemini/config/AGENTS.md`, so every harness reads the same text.

## New machine

1. Clone and install:

   ```sh
   git clone <dotfiles-remote> ~/dotfiles
   cd ~/dotfiles
   ./install.sh
   ```

2. Verify the links:

   ```sh
   ls ~/.config/opencode/AGENTS.md
   ls ~/.agents/skills/grilling/SKILL.md
   ls ~/.agents/skills/handoff/scripts/session-handoff
   ls ~/.agents/skills/memory/scripts/mem
   ```

3. Build the index:

   ```sh
   ~/.agents/skills/memory/scripts/mem index
   ~/.agents/skills/memory/scripts/mem stats
   ```

4. Smoke-test recall:

   ```sh
   ~/.agents/skills/memory/scripts/mem search "merge conflict" --limit 5
   ```

5. Confirm automatic compaction is on in
   [`~/.config/opencode/opencode.json`](../opencode/.config/opencode/opencode.json):

   ```json
   "compaction": {
     "auto": true,
     "keep": { "tokens": 24000 }
   }
   ```

   Compaction summarizes older conversation at about 85% of the model window
   and keeps the most recent 24k tokens. It handles within-task overflow;
   write a handoff at a task or agent boundary, or when the 90% fallback warns
   that compaction did not free room. The
   [config file](../opencode/.config/opencode/opencode.json) is linked from the
   repository, so a `git pull` updates it. Config changes reload automatically;
   plugin changes require `opencode service restart`.

## Context rollover

Automatic compaction is on. At about 85% of the model window it summarizes
older conversation and keeps the most recent 24k tokens, so a long single task
continues without a manual break. Compaction is lossy; the task plan is the
contract that survives it.

Write a handoff at a semantic boundary: task done, agent or model switch,
high-stakes checkpoint (merge, migration, review), user request, or when the
90% fallback warns that compaction did not free room:

```sh
path=$(~/.agents/skills/memory/scripts/mem handoff --task "short title")
~/.agents/skills/handoff/scripts/session-handoff start --handoff "$path"
```

Fill the scaffolded handoff before starting the successor.

`start` exports the full transcript, appends session pointers to the handoff,
creates a successor session with the same agent and model, and seeds it with
the handoff path. The old session stays intact.

The [`context-rollover`](../opencode/.config/opencode/plugins/context-rollover.js)
plugin warns against role/lane budgets (up to 600k standard / 800k high-impact
for `build`, capped at 80% of the model window), warns at 80% of the model
window to update the plan, and at 90% as the handoff fallback.
`/handoff` runs the boundary flow on demand. A handoff is also the right move
at the end of a long task or before switching agents. After compaction, re-read
the plan and verify the current diff before continuing.

## Evidence ledger

Each task's append-only ledger records decisions, findings, claims with
`ref:path:line` evidence, external PR/CI state, and closure. The session
appends claims; `review` runs `ledger status` and `ledger verify --all` before
the gate.
The ledger lives beside the plan at `tasks/<task>/ledger.jsonl`; the handoff
records its path. Commands and schema:
[agent workflow](agent-workflow.md#evidence-ledger).

## Retro gate

`retro` reads `mem repeats` and `mem incidents`, clusters by `pattern_key`, and
proposes a rule or skill diff only when a key repeats on two dates or the user
gave an explicit instruction. The proposal names the owning artifact, the eval
command, and the rollback; Tier 0 must net-shrink. A single incident never edits
a rule.

## Per-repository setup

Each active repository gets a small `AGENTS.md`:

```markdown
# <repo> — agent notes

## Commands
- test:
- lint:
- typecheck/build:

## Docs
- Owner: `documentation`; link repo paths and external URLs.

## Conventions
- ...

## Gotchas
- ...
```

Keep it under ~80 lines. Project-specific rules belong here, not in the
[global file](../agents/.agents/AGENTS.md). Task state for standard and
high-impact work lives in `~/.local/share/agent-memory/tasks/`; the handoff
records the absolute plan path. A user-requested `docs/plans/` copy is
gitignored local scratch and is never committed. Git history and PR
descriptions are the durable decision record.

MCP servers default to project-local (add only what the repository needs in
`.opencode/opencode.json`). Global MCP in
[`opencode.json`](../opencode/.config/opencode/opencode.json) is strictly
allowlisted to `atlassian` and enforced by `check-agent-config.sh`:

```json
{
  "mcp": {
    "servers": {
      "atlassian": {
        "type": "remote",
        "url": "https://mcp.atlassian.com/v2/mcp"
      }
    }
  }
}
```

OAuth credentials stay in the per-profile auth store; never commit them.

## Code index (optional)

`agent-index` builds per-repo SQLite FTS5 indexes across worktrees and returns
`path:line` snippets. Built-in ripgrep/grep is the default; refresh and query
`agent-index` only on large repositories where grep is slow. Details:
[agent workflow](agent-workflow.md#code-index-optional).

## Daily protocol

| Moment | Action |
|---|---|
| Start | Read Tier 0, the repo `AGENTS.md`, and the active task-state plan; list `~/.local/share/agent-memory/tasks/` if the path is unknown. |
| Checkpoint | Update the plan and handoff: decisions, files, commands, next. Read `ledger status` before the full transcript. |
| At ~80% context | Update the plan with decisions, files, commands, and next; persist a chat-only plan with `mem plan`; continue unless at a boundary. |
| At ~90% context | Compaction did not free room: write the handoff and roll over, or run manual compaction now. |
| After compaction | Re-read the plan and current diff; verify constraints before continuing. |
| Before integration | Run `ledger verify --all`, then `pr-sync`; compare the ledger head SHA with the branch head. |
| New session | Re-read the handoff and plan before continuing. |
| Session end | Write a digest and run `mem index`. |
| Task done | Move task state to `~/.local/share/agent-memory/tasks/archive/`; start a new session. |

One session per task. A session that needs more than one handoff is a sign the
task should have been split.

## Skill usage review

The agent announces "Using [skill]" when it loads one. Search the index weekly:

```sh
~/.agents/skills/memory/scripts/mem search "Using "
```

A skill that never appears is mis-described or redundant; a skill that appears
on every task is over-broad. Retune the description or fold the skill. Do not
fix under-triggering by loading everything — that consumes context without
improving routing. After a description or routing change, run
`route-eval --golden ... --dry-run`; `mem skills --since 30d` is the production
telemetry. Target top-1 at least 95% and zero unknown IDs.

## Incidents and evals

A correction, review must-fix, or debug root cause that exposes a missing,
wrong, or ignored rule is one JSON line in
`~/.local/share/agent-memory/incidents/incidents.jsonl`. The log stays on the
machine and is never committed. The capture rules and the retro procedure are
owned by the [`memory` skill](../agents/.agents/skills/memory/SKILL.md).

```sh
~/.agents/skills/memory/scripts/mem incident --signal correction --category rule \
  --pattern-key "code-review:missing-negative-case" \
  --root-cause "review missed the empty-input branch"
~/.agents/skills/memory/scripts/mem incidents --since 30d
~/.agents/skills/memory/scripts/mem repeats --since 90d
```

`incidents` filters the log; `repeats` lists pattern keys seen on two or more
distinct dates and is the trigger for a retro. An eval run is written to
`~/.local/share/agent-memory/evals/YYYY-MM-DD.md`.

## Handoff template

The template is owned by
[`~/.agents/skills/memory/SKILL.md`](../agents/.agents/skills/memory/SKILL.md);
scaffold it with `mem handoff --task "<task>"`. It carries `Plan`, `Acceptance`,
and `Gate` so a successor keeps the review contract.

`mem index`, `mem metrics`, and `mem skills` read both OpenCode's database
(`~/.local/share/opencode/opencode.db`) and T3 Code's unified database
(`~/.t3/userdata/statev2.sqlite`), covering Claude, Codex, Antigravity, and
OpenCode sessions without double-counting OpenCode turns.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `OpenCode database not found` | Set `OPENCODE_DB` or confirm `~/.local/share/opencode/opencode.db` exists. |
| Search returns nothing | Run `mem index` explicitly, then retry. |
| Index is stale | It rebuilds when the database or WAL mtime changes; run `mem index` to force. |
| `no such table: messages` | Delete `~/.local/share/agent-memory/index.db` and re-run `mem index`. |
| FTS5 unavailable | Use a Python build with FTS5 enabled; the macOS system Python normally has it. |

## Privacy

The index contains prompts, responses, and tool output from local sessions. It
lives under `~/.local/share/agent-memory` with mode `0700` and is never
committed. The incident log lives beside it and is equally private. Do not sync
it to a shared drive. Handoffs are ordinary Markdown and should be reviewed
before sharing.
