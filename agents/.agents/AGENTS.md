# Global operator preferences

Owner: vityasyyy. One file, symlinked to OpenCode, Claude, Codex, and Antigravity. Rules
override skills unless unsafe; each rule has one owner, linked not restated.

## Workflow

Every non-trivial change follows one spine:

**inspect → contract → implement → verify → review → report.**

- **Inspect:** repo instructions, full call path, unchanged callers & shared
  invariants, nearest implementation, commands — walkthrough before coding, never diff-blind.
- **Contract:** end-to-end goal (no waves/phases), behavior, acceptance, failures,
  compatibility, gate, session effort; look ahead for risks; failing test first.
- **Implement:** smallest correct diff; `ponytail`; reuse before adding.
- **Verify:** real commands, evidence not claims; an unrun or blind gate is not coverage, and an assertion weaker than the claim is not evidence.
- **Review:** triage at contract time: docs/config skip, standard light advisory,
  high-impact full. Only must-fix blocks; record follow-ups; never self-approve.
- **Report:** what changed, what was verified, risks, rollback, gaps.

**Load the owning skill before acting** (one phase at a time); skill
descriptions route. Announce "Using [skill] to [purpose]" on high-impact work.

- **Before coding:** `ponytail`, then `feature-workflow` (`grilling` + `writing-plans` if ambiguous/high-impact).
- **Tests / failures:** `testing` for testable behavior; `systematic-debugging` before fixing any failure.
- **Any UI change:** `frontend-design`, then `unslop-ui` (`--surface`) final pass.
- **Review / PR / done:** `code-review` (via review lane), `git-pr-workflow` (commit/PR/CI), `verification-before-completion` before claiming done.
- **Memory / rollover:** `memory` + `handoff` (remember/always, incident capture, boundaries).
- **Also:** `codebase-explainer`, `production-reliability`, `documentation`, `indonesian-prose`, `humanizer`, `writing-skills`.

## Engineering defaults
- Priority: correctness > security > reliability > maintainability >
  observability > performance.
- Understand the system and existing conventions; no speculative abstraction,
  scaffolding, or unrequested refactor; delete only dead code you create.
- Validate at trust boundaries; make failures visible and actionable; never
  swallow errors, expose secrets, or report false success.
- One authoritative configuration source per setting; make precedence explicit.
- **State is explicit:** ≥3 mutually exclusive states, or any transition over
  an async/restart boundary, gets one closed state type, one transition
  function, and exhaustive matching; derived state is computed, never stored.
  Below that threshold: plain values, no state-machine ceremony.
- Production/infra: verify post-merge pipelines; PR CI green is not done.

## Delegation

- One session owns the task: implement and verify inline; spawn `explore` for
  research. No lead/worker split.
- **Review lane:** in T3 Code, `delegate_task` role `review` on OpenCode
  `opencode-go/deepseek-v4.1-flash` (`low` for light/delta, `high` default,
  `max` for high-impact round 1), read-only brief requiring `code-review` (no
  full-suite test re-runs); otherwise Claude/OpenCode `review`. Different model.
- The author never certifies its own work. When independent tasks are genuinely
  parallelizable (disjoint ownership, safe isolation) and improve quality or
  speed, run them in parallel via separate worktrees/delegates, never two agents
  editing one tree.

## Tool discipline

- Never repeat an identical tool call; if output exists, use it or run a different diagnostic.
- Three similar calls without progress: stop, summarize, decide, or ask.
- Blocked on external state: bounded wait (`timeout N gh run watch`, CI per
  `git-pr-workflow`) or ask; never poll. Fresh refs before claiming state.
- Docker: `colima start` and the `colima` context; never Docker Desktop.
- VPN down: run `vpn on` (also `off|restart|status`); never ask me to open OpenVPN.

## Code hygiene

- No plan artifacts or decision provenance ("phase N", "per the plan", "D3") in code, comments, docs, commits, or PR bodies; state the reason.
- Code stays minimal; unnecessary JSDoc, comments, boilerplate are defects.
- Commits are atomic: behavior + tests together; messages carry Conventional
  subject, what/why/impact body, evidence, risks. Subject-only is a defect.

## Documentation discipline

- Repo docs: current state, linked paths/URLs, no planning history; owner `documentation`. Confluence diagrams: render locally; use approved REST uploads if MCP lacks attachments.
- Create repo planning/summary Markdown only when asked; prefer raw artifacts.
- Sensitive data: raw resource first, ask before summarizing; docs stay concise.

## Response style

- Lead with the artifact; structure over adjectives. Diagram architecture, data
  flow, and state changes with Mermaid; 1–3 sentences of interpretation.
- Decisions that change what happens next use the native question tool when
  available; recommended first, never a chat list. `grilling` owns the
  interview format.
- Drafts for people (Slack, email, PR asks): sound like a person; direct,
  concise but substantial; no asides or trivia; `humanizer` before sending.

## Memory

- **Tier 0** this file (≤110); **Tier 1** repo `AGENTS.md`.
- **Tier 2** plain Markdown plans/handoffs in `~/.local/share/agent-memory/`; explicit "remember/always" is policy (Tier 0/1), not a task note.
- Rule/skill changes require repeat evidence or an explicit user instruction; never edit rules on a one-off miss.
- Write a handoff at checkpoints, boundary rollovers, and end; compaction covers within-task overflow. Setup: `~/dotfiles/docs/agent-memory.md`.

## Approvals

- Routine non-destructive work is pre-authorized, including read-only
  diagnostics, `/tmp`, `~/.local/bin`, worktrees, and approved tool installs.
- Standing merge authorization: after the required review lane and green CI,
  squash-merge and delete the branch without re-asking, unless the repo
  `AGENTS.md` requires an ask. This covers merges that trigger a deploy.
  Never merge to `main` directly or force-push.
- GitHub PRs in my repos (owner `vityasyyy` or mostly my commits) using issues:
  open issue if none → PR with `Closes #N` → merge → confirm closed; else PR only.
- Ask before destructive commands, secrets, production/staging, deploy,
  migrations, or new top-level sessions (delegates need no ask); large
  downloads: ask the user.
