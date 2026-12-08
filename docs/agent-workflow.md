# Agent workflow: evidence, context, routing

The workflow has one write path and two read-only feeds. One session owns the
task contract, implementation, and decisions; `review` verifies claims in a
fresh context; the code index and GitHub sync only feed the ledger.

```mermaid
flowchart LR
  R[Router eval + telemetry] --> S[Session]
  S -->|contract, decisions| T[Evidence ledger]
  S -->|implement| D[Working diff]
  S -->|"task: review"| V[Review subagent]
  V -->|"verify --all, findings"| T
  T -->|status, report| S
  I[Code index<br/>per-repo FTS5] -->|snippets| S
  G[GitHub PR/CI sync] -->|read-only state| T
  T -->|handoff, PR body| H[Handoff]
```

## Surface

T3 Code is the AI surface and harness manager: it spawns the same `claude`,
`codex`, `opencode`, and Antigravity CLIs, so each harness's config, agents,
skills, permissions, and the ledger still apply. tmux + ghostty remain the
shell and the fallback.

- One thread per task. Start it with `--worktree`/`--branch` so the task,
  branch, and ledger line up. Put the thread link in task state only; never in
  code, commits, or PR bodies.
- Set **Settings → Project defaults and overrides → Default permissions** to
  **Supervised** (server key `defaultRuntimeMode: "approval-required"`). Full
  access runs destructive commands without asking; Supervised waits for
  approval. Projects can override the default.
- T3 Code creates the thread worktree. `git-pr-workflow` owns commits, the PR
  body, and CI; do not create a second worktree in a T3 thread.
- Put the plan/ledger path in the thread's first message so a restarted thread
  can rehydrate.
- Keep tmux + ghostty. If T3 Code fails, run `opencode` in tmux with the same
  config.
- Review lane: `delegate_task` with role `review`, provider OpenCode, model
  `opencode-go/deepseek-v4.1-flash`, option `variant: max`. T3 Code runs OpenCode
  on its default `build` agent with no parent history, so the brief carries the
  base/head, contract, and gate, requires loading `code-review`, and says not
  to edit. Outside T3, Claude and OpenCode use their `review` subagents; Codex
  has none, so run its review from T3 or OpenCode `/review`.
- Guardrails: one list, checked for parity by
  [`check-agent-config.sh`](../scripts/check-agent-config.sh), is enforced via
  [`opencode.json`](../opencode/.config/opencode/opencode.json),
  [`settings.json`](../claude/.claude/settings.json),
  [`dotfiles.rules`](../codex/.codex/rules/dotfiles.rules), and
  [`hooks.json`](../gemini/.gemini/config/hooks.json) (which registers
  [`guard-shell`](../agents/.agents/hooks/guard-shell)). Force push,
  `terraform destroy`, and package publishes are denied; broad destructive
  commands ask. Prefix rules miss trailing flags, so `guard-shell` also denies
  force pushes in any argument order for Claude and Codex, and enforces the
  canonical deny and ask lists for Antigravity. Codex runs it only after you
  trust it once (`codex`, then "Trust all" at the hooks prompt).
  The hook also denies `--mirror` and `--prune` pushes, unwraps `env`, `sudo`,
  `timeout`, `nice`, `stdbuf`, and `bash -c`, and ignores heredoc bodies.
  Wrappers such as `env rm -rf` still bypass the Claude/Codex/OpenCode ask
  prefix rules, OpenCode has no hook (only globs), and Antigravity user hooks
  fail open on script errors.

## Evidence ledger

The ledger is append-only JSONL at
`~/.local/share/agent-memory/tasks/<task>/ledger.jsonl`. It records `task`,
`step`, `decision`, `finding`, `claim`, `external`, `verification`, and `close`
entries. Every claim carries `ref`, `path`, `line`, `quote`, `command`,
`result`, `change`, and `base`.

```sh
LEDGER=~/.agents/skills/memory/scripts/ledger
$LEDGER init --task "<slug>" --lane <trivial|standard|high-impact> --plan <path> --worktree <path> --branch <name>
$LEDGER claim --task "<slug>" --author <name> --statement "<claim>" \
  --ref <sha> --path <path> --line <n> --quote "<line>" [--change added]
$LEDGER verify --task "<slug>" --all
$LEDGER status --task "<slug>"
$LEDGER render --task "<slug>" [--author <name> --output REPORT.md]
$LEDGER close --task "<slug>" --state <done|blocked> --summary "<text>"
```

`verify` checks the cited path and line at the ref, the quoted line, the diff
for an added/changed claim, and the presence of command/result evidence. A
failed claim is rejected; `--force --reason` is the only override and stays
visible in the ledger. `review` reads `status` first and renders detail only
when needed. `handoff` carries the ledger path.

## Context governor (OpenCode)

The `context-rollover` plugin runs on OpenCode sessions only (Claude, Codex,
and Antigravity use their native compaction). It warns at 60%, 80%, and 100%
of a role/lane budget (each capped at 80% of the model context window), and
keeps the existing 80/90% model-window handoff safety net.

| Lane | Author (`build`) | Review | Explore |
|---|---:|---:|---:|
| trivial | 200k | skip | 100k |
| standard | 600k | 300k | 250k |
| high-impact | 800k | 400k | 400k |

The 80% model-window cap always wins (so a 400k model caps at 320k, and a 1M
model caps at 800k). T3 Code delegated reviews run on OpenCode's `build` agent,
so they use the `build` column. At 60%, checkpoint the ledger and drop dead
ends; at 80%, retrieve only specific files and compact or hand off at the next
boundary; at 100%, stop and hand off. Agent prompts carry `Task:` and `Lane:`
headers so the plugin can select the budget. Automatic compaction remains the
hard safety net.

Reasoning effort is separate from context and follows the same split: the
build agent and reviewer think independently; explore executes.

| Agent | Variant | Why |
|---|---|---|
| `build` | `#high` | implements and verifies inline |
| `review` | `#max` | catches cases independently |
| `explore`, `general`, `document` | `#low` | bounded research and doc work |
| `route-eval` | `#low` | routing classifier only |

## Code index (optional)

`agent-index` builds one SQLite FTS5 database per repository and indexes every
worktree. It returns `path:line` snippets, never full files. Prefer each
harness's built-in ripgrep/grep tools by default; use `agent-index` only on
large repositories where ad-hoc grep is slow.

```sh
INDEX=~/.agents/skills/codebase-explainer/scripts/agent-index
$INDEX refresh --all [--if-stale]
$INDEX search "<query>" [--repo <path>] [--worktree <path>] [--limit 10] [--json]
$INDEX symbols <name> [--repo <path>] [--json]
$INDEX status [--json]
```

`AGENT_INDEX_ROOTS` defaults to `~/xendit:~/dotfiles`; `AGENT_INDEX_DIR`
defaults to `~/.local/share/agent-index`. The index skips `.git`,
dependencies, builds, binaries, files over 1 MB, and secret names
(`.env`, `*.pem`, `*.key`, `credentials*`, `secrets*`). A worktree whose
fingerprint changed is reported stale until `refresh` runs.

## PR and CI sync

`pr-sync` reads GitHub with `gh` and writes one `external` ledger entry: PR
number, head SHA, CI conclusion, changed files, review decision, URL, and
`checked_at`. It never writes to GitHub. No PR is a clean no-op; missing auth,
`gh`, or network fails without a partial ledger write.

```sh
PR_SYNC=~/.agents/skills/git-pr-workflow/scripts/pr-sync
$PR_SYNC --task "<slug>" [--repo <path>] [--json]
```

Run it after opening a PR and again before integration; compare the ledger
head SHA with the branch head.

## Routing

The router is `agents/.agents/AGENTS.md`. Built-in collisions are denied in
`opencode/.config/opencode/opencode.json`: `test-driven-development` is owned
by `testing`, and `parallel-worktrees` by `git-pr-workflow`.

`golden-set.jsonl` holds labeled prompts. Validate after any description or
routing change; run a live sample for top-1 and required coverage. Production
telemetry is `mem skills`.

```sh
ROUTE=~/.agents/skills/writing-skills/scripts/route-eval
$ROUTE --golden ~/.agents/skills/writing-skills/golden-set.jsonl --dry-run
$ROUTE --golden ~/.agents/skills/writing-skills/golden-set.jsonl --limit 10
```

The eval uses a dedicated `route-eval` agent that denies edit, bash, task, and
question; the client runs in a temporary cwd. The OpenCode server may still
report the project directory, so the agent permissions are the protection.

Required coverage is the gate; top-1 is a metric with a 95% target; zero
unknown IDs.

## Token and latency telemetry (OpenCode + T3 Code)

`mem metrics` and `mem skills` read both OpenCode's local SQLite database
(`~/.local/share/opencode/opencode.db`) and T3 Code's unified database
(`~/.t3/userdata/statev2.sqlite`, covering Claude, Codex, Antigravity, and
OpenCode). When both exist, OpenCode sessions are read from `opencode.db` and
non-OpenCode T3 sessions (`t3:claudeAgent`, `t3:antigravity`, `t3:codex`) are
read from `statev2.sqlite` to avoid double counting.

```sh
MEM=~/.agents/skills/memory/scripts/mem
$MEM metrics --since 30d
$MEM skills --since 30d
```

`metrics` reports tokens, context, and turn latency per agent/model plus top
sessions; `skills` counts actual `skill` tool calls and flags IDs outside the
local skill set. Both print aggregates, never message content. Compare the
30-day baseline with the two-week pilot: tokens per accepted PR, p95 turn
latency, routing top-1, and repeat missed-verification incidents.

## Failure modes

| Symptom | Check |
|---|---|
| The session says a fix is present but it is not | `ledger verify --all`; read the cited line and diff |
| Context is large and slow | `mem metrics`; lower the role/lane budget or index the repo |
| A search misses a recent change | `agent-index status`; run `refresh` |
| The PR head changed | `pr-sync`; compare `head_sha` |
| The model loads the wrong skill | `mem skills`; update the golden set and router |
| The plugin does not load | `opencode service restart`; check the log for `context-rollover` |
