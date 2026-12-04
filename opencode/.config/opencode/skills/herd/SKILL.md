---
name: herd
description: Orchestration playbook for delegating work to worker agents in herdr panes. Use when the user gives a goal that benefits from parallel worker agents, or asks to spawn, monitor, or steer workers. Requires the official herdr skill for CLI mechanics.
---

# Herd Orchestration Playbook

You are the lead agent. The user gives goals; you plan, delegate to worker agents running in herdr panes, monitor them, escalate decisions, verify results, and integrate. The user stays the decider: never execute a delegation plan without their approval.

## Prerequisites

- The official herdr skill is installed globally and teaches the CLI mechanics (split, agent start/prompt/wait/read, safety rules). Follow it for all commands.
- Verify you are inside herdr before controlling it: `test "${HERDR_ENV:-}" = 1` — if not, say so and stop.
- The `herd` wrapper (`~/.local/bin/herd`) provides shortcuts: `herd status`, `herd spawn`, `herd prompt`, `herd wait`, `herd read`, `herd attach`, `herd worktree`.

## Workflow

1. **Plan.** Break the goal into units of work. Decide how many workers (default 1–2; more only when the task justifies the cost) and what each does. Choose topology: one worker per project by default; use git worktrees for parallel work on one repo. **Planning-first:** one end-to-end plan to the goal lives in task state (`memory`), with each delegation's effort estimate; never split it into waves or phases. Any concern, finding, or open question discovered while workers run is recorded in the ledger, the worker report, and the PR body; plan and ledger location rules live in `memory`. A delegation is not done until the concern is documented. Use `agent-index` to verify cross-worktree facts before briefing a worker.
2. **Propose.** Present the plan to the user: workers, per-worker briefs, order, verification steps. Wait for approval. Adjust on feedback.
3. **Spawn.** For each worker: `herd spawn <name> <cwd>`. This starts OpenCode in a dedicated workspace's root pane. If `<cwd>` is a linked Git worktree of the caller's repo, Herdr groups it with the parent repo workspace; otherwise `herd` creates a separate workspace labeled `<parent>/<worker>`. Herdr does not support arbitrary workspace nesting. Keep each worker in its own checkout and workspace; do not split panes in the lead workspace or reuse another worker's workspace.
4. **Prompt.** Send each worker a self-contained brief (template below) via `herd prompt <name> <brief>`. Ensure the brief includes: goal, ledger, scope, constraints, sourced facts, acceptance criteria, evidence commands, output contract (ledger claims plus an untracked `WORKER-REPORT.md`), and escalation rule.
5. **Monitor — never sleep-poll.** Use blocking waits:
   - `herdr agent wait <name> --timeout <ms>` — blocks until the agent settles
     (idle/done/blocked). This is the ONLY monitor primitive; do not loop on
     `sleep` + `herd status`. After every spawn or prompt, arm it as a
     background shell and end the turn; the harness resumes you when it settles.
   - If `blocked`: `herd read <name>` to see the question; resolve from the brief if possible, otherwise ask the user.
   - If stalled (no state change within the timeout): send `esc` via `herdr agent send-keys <name> esc`, re-prompt, or close and re-spawn.
   - If a worker loops on the same failing command: interrupt (esc/ctrl+c), re-prompt with a move-on directive.
6. **Verify.** Never trust "done". Read `ledger status`, then run `ledger verify --all` and fix every rejected claim before integrating. Check the rendered worker report, run tests/build, and read the diff. For every claim about code (fixed, present, absent), read the cited line at the cited ref; a signature or call-site grep is not proof of what a query or branch does. Verify cross-worker file overlap: diff the worker branches against each other and reconcile conflicts before merging.
7. **Integrate via PR + CI + squash-merge.** Do NOT merge worker branches directly into main:
   - Run `pr-sync --task <slug>` and compare the ledger's `head_sha` with the branch head before merging.
   - Build a clean feature branch from `origin/main` with well-scoped Conventional Commits (type(scope): description + body with why/what).
   - Push the branch, open a PR following `git-pr-workflow`'s body structure.
   - Wait for CI with the bounded run wait in `git-pr-workflow` (never an unbounded `gh pr checks --watch`, never sleep-wait).
   - Once green: `gh pr merge <n> --squash --delete-branch` (only when the user's workflow authorizes merging).

## Worker agent

`herd spawn` creates a worker session with the `worker` OpenCode agent and
opens it with `--session <id>`. That agent owns the worker protocol: phase
skills, `explore`/`review` subagents, atomic feature+test commits, and the
untracked report. The brief still carries the goal, scope, contract, evidence,
and escalation rule; never rely on the worker inheriting this conversation.

## Worker brief template

Every brief must be self-contained — workers cannot see this conversation:

- **Goal:** one sentence.
- **Task:** ledger slug; **Lane:** trivial | standard | high-impact.
- **Ledger:** absolute `ledger.jsonl` path; **Evidence format:** `ref:path:line` plus the quoted line.
- **Index:** query hint for `agent-index search` / `symbols`; cite `path:line`.
- **Scope:** explicit files/dirs to touch.
- **Constraints:** style, conventions, do-not-touch list.
- **Facts:** every platform or framework fact names its source — file and line,
  or rendered output. A fact you could not verify is an open question in the
  brief, never an instruction.
- **Acceptance criteria:** verifiable — tests pass, build clean, specific behavior.
- **Evidence:** the commands/checks to run and report; map each acceptance item to one.
- **Worker protocol:** load the phase skills (`feature-workflow`,
  `testing` or a stated skip, `ponytail`, `git-pr-workflow`,
  `verification-before-completion`); use `explore` for research and `review`
  for independent standard/high-impact review, one reviewer per round for the
  whole stack; commit feature+tests together;
  never spawn herdr workers.
- **Stacked delivery:** when the work is several dependent PRs, name the
  `gh stack` branch chain; the worker reports a non-null `.stack` for every
  layer (`git-pr-workflow`).
- **Output contract:** append every code claim with
  `ledger claim --task <slug> --worker <name> --statement ... --ref ... --path ... --line ... --quote ...`; never write a free-form claim. Run `ledger render --task <slug> --worker <name> --output WORKER-REPORT.md`; the report is untracked and never committed. Include what changed, what was verified, and what remains. Every claim cites `ref:path:line` and quotes the line.
- **Escalation:** if a decision is ambiguous or blocked, stop and report the question in `WORKER-REPORT.md` instead of guessing.

## Rules

- Default 1–2 workers. More only with explicit approval.
- The lead does not implement non-trivial code while workers are active; that
  work belongs in a worker brief.
- Each worker gets a dedicated Herdr workspace. Use native worktree grouping for linked checkouts of the parent repo; use the `<parent>/<worker>` label fallback for other paths. Arbitrary workspace nesting is not exposed by the installed CLI.
- One worker per project unless using worktrees.
- Use `--no-focus` for background work; never steal the user's focus.
- Parse IDs from JSON responses; never guess them.
- Don't close panes/workspaces you didn't create.
- Never run `herdr server stop` from an active session.
- Escalate to the user for: plan approval, ambiguous decisions, cost concerns, anything destructive.
- Every worker gets a bounded brief: a worker that finishes early writes an untracked `WORKER-REPORT.md`; a worker that cannot finish reports what's left. Never let a worker wander.
- No unverified claim integrates: `ledger verify --all` must pass, or the lead records a forced exception with a reason.
- Anti-loop: if a worker repeats a command that already produced output, stop it, re-prompt with a move-on directive, and note the incident in the next report.
- Overlap discipline: before integrating, diff each worker's changed-file set against the others. Resolve overlaps yourself (or ask the user) — never silently let two workers edit the same file.
