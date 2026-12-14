#!/usr/bin/env bash
# Validate shared agent configs, skills, hooks, permissions, and model routing.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

FAIL=0
err() {
  printf 'ERROR: %s\n' "$*" >&2
  FAIL=1
}

# 1. Canonical Tier 0 AGENTS.md budget
agents_md="agents/.agents/AGENTS.md"
[ -f "${agents_md}" ] || err "missing ${agents_md}"
line_count="$(wc -l < "${agents_md}")"
if [ "${line_count}" -gt 110 ]; then
  err "${agents_md} is ${line_count} lines (budget <= 110)"
fi

# 2. JSON configs parse cleanly + OpenCode schema invariants
python3 - <<'PY' || FAIL=1
import json, sys

files = [
    "opencode/.config/opencode/opencode.json",
    "opencode/.config/opencode/cli.json",
    "claude/.claude/settings.json",
    "codex/.codex/hooks.json",
    "gemini/.gemini/config/hooks.json",
]
ok = True
data = {}
for jf in files:
    try:
        with open(jf, encoding="utf-8") as f:
            data[jf] = json.load(f)
    except Exception as e:
        print(f"ERROR: invalid or missing JSON {jf}: {e}", file=sys.stderr)
        ok = False

oc = data.get("opencode/.config/opencode/opencode.json", {})
perms = oc.get("permissions", [])
denied_skills = {
    p.get("resource")
    for p in perms
    if p.get("action") == "skill" and p.get("effect") == "deny"
}
for required in ("test-driven-development", "parallel-worktrees"):
    if required not in denied_skills:
        print(f"ERROR: opencode.json must deny built-in skill {required}", file=sys.stderr)
        ok = False

mcp = oc.get("mcp", {})
servers = mcp.get("servers")
if not isinstance(servers, dict) or set(servers.keys()) != {"atlassian"}:
    print("ERROR: opencode.json must define mcp.servers == {'atlassian'}", file=sys.stderr)
    ok = False

sys.exit(0 if ok else 1)
PY

# 3. guard-shell hook exists, is executable, and parses (in-memory, no __pycache__)
guard="agents/.agents/hooks/guard-shell"
[ -x "${guard}" ] || err "${guard} missing or not executable"
python3 -c 'import sys; compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")' "${guard}" 2>/dev/null \
  || err "${guard} syntax check failed"

# 4. Every skill has valid frontmatter with matching name + non-empty description <= 1024 chars
python3 - <<'PY' || FAIL=1
import os, re, sys

root = "agents/.agents/skills"
ok = True

def parse_frontmatter(fm_text):
    fields = {}
    lines = fm_text.splitlines()
    i = 0
    while i < len(lines):
        m = re.match(r"^([A-Za-z0-9_-]+):\s*(.*)$", lines[i])
        if not m:
            i += 1
            continue
        key, val = m.group(1), m.group(2).strip()
        if val in (">", ">-", "|", "|-"):
            block = []
            i += 1
            while i < len(lines) and (lines[i].startswith("  ") or lines[i].strip() == ""):
                block.append(lines[i].strip())
                i += 1
            fields[key] = " ".join(s for s in block if s).strip()
        else:
            fields[key] = val.strip("'\"")
            i += 1
    return fields

for name in sorted(os.listdir(root)):
    p = os.path.join(root, name)
    if not os.path.isdir(p) or name.startswith(".") or name == "synced":
        continue
    sm = os.path.join(p, "SKILL.md")
    if not os.path.isfile(sm):
        print(f"ERROR: {p} missing SKILL.md", file=sys.stderr)
        ok = False
        continue
    text = open(sm, encoding="utf-8").read()
    m = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not m:
        print(f"ERROR: {sm} missing YAML frontmatter", file=sys.stderr)
        ok = False
        continue
    fm = parse_frontmatter(m.group(1))
    if fm.get("name") != name:
        print(f"ERROR: {sm} frontmatter name mismatch (expected {name})", file=sys.stderr)
        ok = False
    desc = fm.get("description", "")
    if not desc:
        print(f"ERROR: {sm} missing frontmatter description", file=sys.stderr)
        ok = False
    elif len(desc) > 1024:
        print(f"ERROR: {sm} description exceeds 1024 chars ({len(desc)})", file=sys.stderr)
        ok = False
sys.exit(0 if ok else 1)
PY

# 5. OpenCode agent models stay aligned on DeepSeek V4.1 Flash
for spec in \
  "opencode/.config/opencode/agents/review.md:opencode-go/deepseek-v4.1-flash#max" \
  "opencode/.config/opencode/agents/build.md:opencode-go/deepseek-v4.1-flash#high" \
  "opencode/.config/opencode/agents/explore.md:opencode-go/deepseek-v4.1-flash#low" \
  "opencode/.config/opencode/agents/general.md:opencode-go/deepseek-v4.1-flash#low" \
  "opencode/.config/opencode/agents/document.md:opencode-go/deepseek-v4.1-flash#low"; do
  file="${spec%%:*}"
  model="${spec#*:}"
  [ -f "${file}" ] || { err "missing ${file}"; continue; }
  grep -q "^model: ${model}$" "${file}" || err "${file} must set model: ${model}"
done

# 6. No stale references to retired tools or checks
if grep -rnE '\b(ledger|pr-sync|agent-index|session-handoff|route-eval|check-doc-links|check-doc-hygiene|check-skill-triggers|trigger-matrix|context-rollover)\b' \
  agents/ opencode/ claude/ docs/ README.md 2>/dev/null; then
  err "found stale reference to retired tool or check"
fi

if [ "${FAIL}" -ne 0 ]; then
  exit 1
fi
echo "agent config checks passed"
