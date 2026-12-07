#!/usr/bin/env bash
# Validate the agent-config invariants that keep the stack lean.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}" || exit 1

fail=0

err() {
  printf 'FAIL: %s\n' "$*" >&2
  fail=1
}

# agent_denies <file> <action>... — true when every action is denied.
agent_denies() {
  local file="$1"
  shift
  awk -v required="$*" '
    BEGIN { n = split(required, want, " ") }
    /^[[:space:]]*-[[:space:]]*action:/ { action=$3 }
    /^[[:space:]]*effect:/ { effect=$2 }
    action != "" && effect != "" {
      denied[action] = (effect == "deny")
      action=""; effect=""
    }
    END {
      for (i = 1; i <= n; i++) {
        if (!denied[want[i]]) exit 1
      }
      exit 0
    }
  ' "${file}"
}

# Tier 0 is one canonical file; every harness entrypoint links to it.
tier0="agents/.agents/AGENTS.md"
tier0_lines="$(wc -l < "${tier0}" | tr -d ' ')"
if [ "${tier0_lines}" -gt 110 ]; then
  err "${tier0} is ${tier0_lines} lines (cap 110)"
fi
for projection in opencode/.config/opencode/AGENTS.md \
  claude/.claude/CLAUDE.md codex/.codex/AGENTS.md \
  gemini/.gemini/config/AGENTS.md gemini/.gemini/config/GEMINI.md; do
  if [ -e "${projection}" ] || [ -L "${projection}" ]; then
    err "${projection} must not exist; link to ${tier0}"
  fi
done
if ! python3 -c 'import json,sys; json.load(open(sys.argv[1]))' \
  claude/.claude/settings.json; then
  err "claude/.claude/settings.json is not valid JSON"
fi
for agent in claude/.claude/agents/*.md; do
  grep -q '^name: ' "${agent}" || err "${agent} is missing name"
  grep -q '^description: ' "${agent}" || err "${agent} is missing description"
done
claude_review="claude/.claude/agents/review.md"
if [ ! -f "${claude_review}" ]; then
  err "Claude review agent is missing"
elif ! grep -q '^tools: ' "${claude_review}"; then
  err "Claude review agent must declare tools"
elif grep -Eq '^tools:.*(Edit|Write|NotebookEdit)' "${claude_review}"; then
  err "Claude review agent must not have Edit or Write"
fi

claude_explore="claude/.claude/agents/explore.md"
if [ ! -f "${claude_explore}" ]; then
  err "Claude explore agent is missing"
elif ! grep -q '^tools: ' "${claude_explore}"; then
  err "Claude explore agent must declare tools"
elif grep -Eq '^tools:.*(Edit|Write|NotebookEdit)' "${claude_explore}"; then
  err "Claude explore agent must not have Edit or Write"
fi

# OpenCode agents have valid frontmatter; the review agent stays read-only.
while IFS= read -r -d '' agent; do
  if [ "$(head -n 1 "${agent}")" != "---" ]; then
    err "${agent} is missing frontmatter"
    continue
  fi
  grep -q '^description: ' "${agent}" || err "${agent} is missing description"
done < <(find opencode/.config/opencode/agents -name '*.md' -print0)

review_agent="opencode/.config/opencode/agents/review.md"
if [ ! -f "${review_agent}" ]; then
  err "review agent is missing"
else
  grep -q '^mode: subagent' "${review_agent}" \
    || err "review agent must be a subagent"
  grep -q '^model: opencode-go/deepseek-v4.1-flash#max' "${review_agent}" \
    || err "review agent must pin DS V4.1 Flash max"
  review_steps="$(sed -n 's/^steps: *//p' "${review_agent}")"
  [[ "${review_steps}" =~ ^[0-9]+$ ]] && [ "${review_steps}" -ge 1 ] && [ "${review_steps}" -le 50 ] \
    || err "review agent must cap steps between 1 and 50"
  agent_denies "${review_agent}" edit task \
    || err "review agent must deny edit and task"
fi
grep -q 'ledger verify' "${review_agent}" \
  || err "review agent must own ledger verification"

explore_agent="opencode/.config/opencode/agents/explore.md"
if [ ! -f "${explore_agent}" ]; then
  err "explore agent is missing"
else
  agent_denies "${explore_agent}" edit \
    || err "explore agent must deny edit"
fi

# The orchestrator lane is retired; these paths must not return.
for retired in \
  opencode/.config/opencode/agents/lead.md \
  opencode/.config/opencode/agents/worker.md \
  opencode/.config/opencode/skills/herd \
  opencode/.config/opencode/plugins/herdr-agent-state.js \
  opencode/.config/opencode/herdr-tui-session.js \
  opencode/.local/bin/herd \
  opencode/.local/bin/tests/herd-spawn.sh \
  agents/.agents/skills/herdr; do
  [ ! -e "${retired}" ] || err "retired orchestration path exists: ${retired}"
done

# Reasoning tier: build and review think; explore executes.
for pair in \
  "opencode/.config/opencode/agents/build.md:opencode-go/deepseek-v4.1-flash#high" \
  "opencode/.config/opencode/agents/explore.md:opencode-go/deepseek-v4.1-flash#low" \
  "opencode/.config/opencode/agents/general.md:opencode-go/deepseek-v4.1-flash#low" \
  "opencode/.config/opencode/agents/document.md:opencode-go/deepseek-v4.1-flash#low" \
  "opencode/.config/opencode/agents/route-eval.md:opencode-go/deepseek-v4.1-flash#low"; do
  agent="${pair%%:*}"
  model="${pair#*:}"
  grep -q "^model: ${model}$" "${agent}" \
    || err "${agent} must pin ${model}"
done

route_eval_agent="opencode/.config/opencode/agents/route-eval.md"
if [ ! -f "${route_eval_agent}" ]; then
  err "route-eval agent is missing"
else
  agent_denies "${route_eval_agent}" edit bash task question \
    || err "route-eval agent must deny edit, bash, task, and question"
fi


review_command="opencode/.config/opencode/commands/review.md"
if [ ! -f "${review_command}" ]; then
  err "review command is missing"
else
  grep -q '^agent: review' "${review_command}" \
    || err "review command must target the review agent"
  grep -q '^subtask: true' "${review_command}" \
    || err "review command must set subtask: true"
fi

# The config parses, and global MCP is allowlisted.
if ! python3 -c 'import json,sys; json.load(open(sys.argv[1]))' \
  opencode/.config/opencode/opencode.json; then
  err "opencode/.config/opencode/opencode.json is not valid JSON"
fi
if ! python3 - <<'PY'
import json

config = json.load(open("opencode/.config/opencode/opencode.json"))
servers = set(config.get("mcp", {}).get("servers", {}))
raise SystemExit(0 if servers <= {"atlassian"} else 1)
PY
then
  err "global mcp.servers must be allowlisted (atlassian)"
fi
# One canonical guardrail list; every harness must encode every entry.
if ! guard_out="$(python3 - <<'PY' 2>&1
import json, shutil, subprocess

DENY = ["git push --force", "git push -f", "git push --mirror", "git push --prune",
        "terraform destroy",
        "npm publish", "pnpm publish", "yarn publish"]
ASK = ["git reset --hard", "git clean", "rm -r", "rm -f", "rm -R", "rm --recursive",
       "sudo", "kubectl", "terraform apply", "aws", "gcloud", "ssh", "psql", "mysql"]
CODEX = {"deny": "forbidden", "ask": "prompt"}
RULES = "codex/.codex/rules/dotfiles.rules"
HOOK = '"$HOME/.agents/hooks/guard-shell"'
errors = []
# OpenCode has no hook, so it also needs the argument-order force-push globs.
OPENCODE_DENY_EXTRA = ["git push * --force*", "git push * -f*", "git push * +*",
                       "git push -uf*", "git push -fu*", "git push * -uf*", "git push * -fu*",
                       "git push * --mirror*", "git push * --prune*"]

claude = json.load(open("claude/.claude/settings.json"))
opencode = json.load(open("opencode/.config/opencode/opencode.json"))["permissions"]
codex = shutil.which("codex")

for effect, commands in (("deny", DENY), ("ask", ASK)):
    for cmd in commands:
        if f"Bash({cmd}:*)" not in claude["permissions"].get(effect, []):
            errors.append(f"claude settings.json: {cmd!r} is not {effect}")
        if not any(r.get("action") == "bash" and r.get("effect") == effect
                   and r.get("resource") in (f"{cmd}*", f"{cmd} *") for r in opencode):
            errors.append(f"opencode.json: {cmd!r} is not {effect}")
        if codex:
            run = subprocess.run([codex, "execpolicy", "check", "--rules", RULES, "--",
                                  *cmd.split(), "x"], capture_output=True, text=True)
            if run.returncode != 0:
                errors.append(f"{RULES}: codex execpolicy failed: {run.stderr.strip()[:200]}")
                break
            got = json.loads(run.stdout).get("decision", "none")
            if got != CODEX[effect]:
                errors.append(f"{RULES}: {cmd!r} is {got}, want {CODEX[effect]}")

for resource in OPENCODE_DENY_EXTRA:
    if not any(r.get("action") == "bash" and r.get("effect") == "deny"
               and r.get("resource") == resource for r in opencode):
        errors.append(f"opencode.json: {resource!r} is not deny")

def hooked(path):
    groups = json.load(open(path)).get("hooks", {}).get("PreToolUse", [])
    return any(h.get("command") == HOOK for g in groups for h in g.get("hooks", []))

for path in ("claude/.claude/settings.json", "codex/.codex/hooks.json"):
    if not hooked(path):
        errors.append(f"{path}: PreToolUse guard-shell hook is missing")

gemini_hooks = json.load(open("gemini/.gemini/config/hooks.json"))
gemini_groups = [
    g for spec in gemini_hooks.values() if isinstance(spec, dict) and spec.get("enabled", True)
    for g in spec.get("PreToolUse", [])
]
if not any(g.get("matcher") == "run_command" and h.get("command") == HOOK
           for g in gemini_groups for h in g.get("hooks", [])):
    errors.append("gemini/.gemini/config/hooks.json: PreToolUse run_command guard-shell hook is missing")

for effect, commands in (("deny", DENY), ("ask", ASK)):
    for cmd in commands:
        payload = json.dumps({"toolCall": {"name": "run_command", "args": {"CommandLine": f"{cmd} x"}}})
        run = subprocess.run(["agents/.agents/hooks/guard-shell"], input=payload,
                             capture_output=True, text=True)
        if run.returncode != 0:
            errors.append(f"guard-shell (antigravity): crashed on {cmd!r}")
            continue
        got = json.loads(run.stdout).get("decision", "none") if run.stdout.strip() else "none"
        if got != effect:
            errors.append(f"guard-shell (antigravity): {cmd!r} is {got}, want {effect}")
if not codex:
    print("note: codex CLI not found; Codex rules are checked only by their match examples")
for e in errors:
    print(f"GUARD: {e}")
raise SystemExit(1 if errors else 0)
PY
)"; then
  while IFS= read -r line; do
    case "${line}" in GUARD:*) err "${line#GUARD: }" ;; *) printf '%s\n' "${line}" ;; esac
  done <<< "${guard_out}"
  grep -q '^GUARD:' <<< "${guard_out}" || err "guardrail check crashed"
elif [ -n "${guard_out}" ]; then
  printf '%s\n' "${guard_out}"
fi
[ -x agents/.agents/hooks/guard-shell ] || err "guard-shell hook is missing or not executable"

grep -q 'Ask before destructive commands' "${tier0}" \
  || err "${tier0} is missing the destructive-command approval rule"
grep -q 'native question tool' "${tier0}" \
  || err "${tier0} is missing the native-question rule"
grep -q 'gaps as incidents' "${tier0}" \
  || err "${tier0} is missing the incident-capture rule"
grep -q 'incident capture' "${tier0}" \
  || err "${tier0} router is missing incident capture"
grep -q 'native question tool' agents/.agents/skills/grilling/SKILL.md \
  || err "grilling skill does not require the native question tool"

# Scaffolded templates carry the review contract and stay idempotent.
check_dir="$(mktemp -d)"
mem_bin=agents/.agents/skills/memory/scripts/mem
plan_path="$(AGENT_MEMORY_DIR="${check_dir}" "${mem_bin}" plan --task check)" \
  || err "mem plan failed"
plan_again="$(AGENT_MEMORY_DIR="${check_dir}" "${mem_bin}" plan --task check)" \
  || err "mem plan failed on rerun"
[ "${plan_path}" = "${plan_again}" ] || err "mem plan is not idempotent"
for field in Behavior Acceptance Gate Review Evidence; do
  grep -q "^${field}:" "${plan_path}" 2>/dev/null \
    || err "mem plan is missing ${field}"
done
handoff_path="$(AGENT_MEMORY_DIR="${check_dir}" "${mem_bin}" handoff --task check)" \
  || err "mem handoff failed"
for field in Plan Acceptance Gate Review; do
  grep -q "^${field}:" "${handoff_path}" 2>/dev/null \
    || err "mem handoff is missing ${field}"
done
grep -Fq "Plan: ${plan_path}" "${handoff_path}" 2>/dev/null \
  || err "mem handoff does not point at the plan"
printf 'keep\n' >> "${handoff_path}"
AGENT_MEMORY_DIR="${check_dir}" "${mem_bin}" handoff --task check >/dev/null \
  || err "mem handoff failed on rerun"
grep -q keep "${handoff_path}" 2>/dev/null \
  || err "mem handoff overwrites an existing file"
unknown_path="$(AGENT_MEMORY_DIR="${check_dir}" "${mem_bin}" handoff --task unplanned)" \
  || err "mem handoff failed without a plan"
grep -q '^Plan: unknown$' "${unknown_path}" 2>/dev/null \
  || err "mem handoff does not default to unknown"
incident_log="$(AGENT_MEMORY_DIR="${check_dir}" "${mem_bin}" incident \
  --signal review --category rule --pattern-key check:smoke \
  --root-cause smoke --repo check)" || err "mem incident failed"
python3 - "${incident_log}" <<'PY' || err "mem incident wrote an invalid row"
import json, sys
rows = [json.loads(line) for line in open(sys.argv[1], encoding="utf-8")]
assert len(rows) == 1 and rows[0]["pattern_key"] == "check:smoke", rows
PY
AGENT_MEMORY_DIR="${check_dir}" "${mem_bin}" repeats >/dev/null \
  || err "mem repeats failed"
rm -rf "${check_dir}"

# Every skill has portable frontmatter, and its name matches its directory.
while IFS= read -r -d '' skill; do
  if ! message="$(ruby -ryaml -e '
    path = ARGV[0]
    text = File.read(path)
    body = text.sub(/\A---\r?\n/, "")
    abort "missing frontmatter" if body == text
    front, rest = body.split(/^---\s*$/, 2)
    abort "missing closing frontmatter" unless rest
    begin
      data = YAML.safe_load(front) || {}
    rescue StandardError => e
      abort "invalid YAML: #{e.message}"
    end
    abort "frontmatter is not a mapping" unless data.is_a?(Hash)
    name = data["name"].to_s
    description = data["description"].to_s
    abort "missing name" if name.empty?
    expected = File.basename(File.dirname(path))
    abort "name #{name.inspect} does not match directory #{expected.inspect}" unless name == expected
    abort "missing description" if description.empty?
    abort "description exceeds 1024 characters" if description.length > 1024
  ' "${skill}" 2>&1)"; then
    err "${skill}: ${message}"
  fi
done < <(find agents/.agents/skills opencode/.config/opencode/skills -name SKILL.md -not -path '*/synced/*' -not -path '*/.trash/*' -print0)

# Every skill is referenced in at least one harness routing instruction.
while IFS= read -r -d '' skill; do
  skill_name="$(basename "$(dirname "${skill}")")"
  if ! grep -Fq -- "\`${skill_name}\`" "${tier0}"; then
    err "skill is not routed: ${skill_name}"
  fi
done < <(find agents/.agents/skills opencode/.config/opencode/skills -name SKILL.md -not -path '*/synced/*' -not -path '*/.trash/*' -print0)

retro_skill="agents/.agents/skills/retro/SKILL.md"
[ -f "${retro_skill}" ] || err "retro skill is missing"
grep -q 'two or more distinct dates' "${retro_skill}" \
  || err "retro skill must state the repeat gate"
grep -q 'two dates' agents/.agents/AGENTS.md \
  || err "Tier 0 is missing the retro repeat gate"

# New workflow scripts are executable and parse; their tests exist.
for script in \
  agents/.agents/skills/memory/scripts/ledger \
  agents/.agents/skills/codebase-explainer/scripts/agent-index \
  agents/.agents/skills/git-pr-workflow/scripts/pr-sync \
  agents/.agents/skills/writing-skills/scripts/route-eval; do
  if [ ! -x "${script}" ]; then
    err "${script} is missing or not executable"
    continue
  fi
  python3 - "${script}" <<'PY' || err "${script} has a syntax error"
import ast, sys
ast.parse(open(sys.argv[1]).read())
PY
done

for test in \
  scripts/tests/mem-metrics.sh \
  scripts/tests/ledger.sh \
  scripts/tests/ledger-verify.sh \
  scripts/tests/agent-index.sh \
  scripts/tests/pr-sync.sh \
  scripts/tests/route-eval.sh \
  scripts/tests/context-rollover.test.js; do
  [ -f "${test}" ] || err "${test} is missing"
done

# Built-in skill collisions stay denied; the golden set and routing eval are valid.
python3 - opencode/.config/opencode/opencode.json <<'PY' || err "built-in skill deny rules are missing"
import json, sys
rules = json.load(open(sys.argv[1]))["permissions"]
for skill in ("test-driven-development", "parallel-worktrees"):
    assert any(
        rule.get("action") == "skill"
        and rule.get("resource") == skill
        and rule.get("effect") == "deny"
        for rule in rules
    ), skill
PY
python3 scripts/check-skill-triggers.py >/dev/null || err "routing eval is invalid"
agents/.agents/skills/writing-skills/scripts/route-eval \
  --golden agents/.agents/skills/writing-skills/golden-set.jsonl --dry-run >/dev/null \
  || err "route-eval dry-run failed"
[ -f docs/agent-workflow.md ] || err "docs/agent-workflow.md is missing"

# Deleted skills must not reappear in active configuration.
if grep -rn -E 'engineering-core|find-skills|brainstorming|executing-plans|receiving-code-review|confluence-authoring|test-driven-development|parallel-worktrees' \
  --include='*.md' --exclude-dir='synced' opencode agents codex claude docs/agent-memory.md 2>/dev/null \
  | grep -q .; then
  err "active configuration references a deleted skill"
fi

# The memory CLI is valid Python.
python3 - <<'PY' || err "memory CLI has a syntax error"
import ast

source = open("agents/.agents/skills/memory/scripts/mem").read()
ast.parse(source)
PY

if [ "${fail}" -ne 0 ]; then
  exit 1
fi
printf 'agent config checks passed\n'
