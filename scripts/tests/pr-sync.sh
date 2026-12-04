#!/usr/bin/env bash
# Prove pr-sync normalizes GitHub PR/CI state into the evidence ledger.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PR_SYNC="${ROOT}/agents/.agents/skills/git-pr-workflow/scripts/pr-sync"
LEDGER="${ROOT}/agents/.agents/skills/memory/scripts/ledger"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "${TMP}"' EXIT

export AGENT_MEMORY_DIR="${TMP}/memory"
export LEDGER
REPO="${TMP}/repo"
PLAN="${TMP}/plan.md"
printf '# Plan\n' > "${PLAN}"
mkdir -p "${REPO}"
git init -q "${REPO}"
git -C "${REPO}" config user.email test@example.com
git -C "${REPO}" config user.name Test
git -C "${REPO}" commit -q --allow-empty -m "base"

"${LEDGER}" init --task demo --lane standard --plan "${PLAN}" \
  --worktree "${REPO}" --branch main >/dev/null

mkdir -p "${TMP}/bin"
cat > "${TMP}/bin/gh" <<'SH'
#!/usr/bin/env bash
if [ "${1:-}" = "repo" ] && [ "${2:-}" = "view" ]; then
  echo "owner/repo"
  exit 0
fi
if [ "${1:-}" = "pr" ] && [ "${2:-}" = "list" ]; then
  cat "${PR_JSON}"
  exit 0
fi
exit 1
SH
chmod +x "${TMP}/bin/gh"
export GH="${TMP}/bin/gh"

cat > "${TMP}/pr.json" <<'JSON'
[{"number":12,"title":"Test PR","headRefOid":"abc123","state":"OPEN","statusCheckRollup":[{"conclusion":"SUCCESS"},{"conclusion":"SKIPPED"}],"changedFiles":3,"reviewDecision":"APPROVED","url":"https://github.com/owner/repo/pull/12","updatedAt":"2026-12-04T00:00:00Z"}]
JSON
cat > "${TMP}/empty.json" <<'JSON'
[]
JSON
export PR_JSON="${TMP}/pr.json"

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
expect_ok() { "$@" >/dev/null 2>&1 || fail "expected success: $*"; }
expect_fail() {
  local pattern="$1" err
  shift
  if err="$("$@" 2>&1 >/dev/null)"; then
    fail "expected failure: $*"
  fi
  printf '%s\n' "${err}" | grep -q -e "${pattern}" \
    || fail "wrong failure for $*: ${err}"
}

# Sync writes one normalized external entry.
expect_ok "${PR_SYNC}" --task demo --repo "${REPO}"
python3 - "${AGENT_MEMORY_DIR}" <<'PY'
import glob, json, sys
path = glob.glob(f"{sys.argv[1]}/tasks/*-demo/ledger.jsonl")[0]
rows = [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]
external = [row for row in rows if row["type"] == "external"]
assert len(external) == 1, external
data = external[0]["data"]
assert data["kind"] == "pr", data
assert data["number"] == 12, data
assert data["head_sha"] == "abc123", data
assert data["state"] == "OPEN", data
assert data["ci"] == "success", data
assert data["changed_files"] == 3, data
assert data["review_decision"] == "APPROVED", data
assert data["repo"] == "owner/repo", data
assert data["branch"] == "main", data
assert data["checked_at"], data
PY

# JSON mode mirrors the ledger entry.
out="$("${PR_SYNC}" --task demo --repo "${REPO}" --json)"
python3 - "${out}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["pr"]["number"] == 12, d
assert d["pr"]["head_sha"] == "abc123", d
assert d["pr"]["ci"] == "success", d
assert d["task"] == "demo", d
PY

# CI normalization handles in-progress, queued, StatusContext, and mixed rollups.
check_ci() {
  local name="$1" rollup="$2" expected="$3"
  python3 - "${TMP}/pr.json" "${rollup}" <<'PY'
import json, sys
path, rollup = sys.argv[1], json.loads(sys.argv[2])
pr = json.load(open(path, encoding="utf-8"))[0]
pr["statusCheckRollup"] = rollup
open(path, "w", encoding="utf-8").write(json.dumps([pr]))
PY
  PR_JSON="${TMP}/pr.json" "${PR_SYNC}" --task demo --repo "${REPO}" >/dev/null
  python3 - "${AGENT_MEMORY_DIR}" "${name}" "${expected}" <<'PY'
import glob, json, sys
path = glob.glob(f"{sys.argv[1]}/tasks/*-demo/ledger.jsonl")[0]
rows = [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]
external = [row for row in rows if row["type"] == "external"]
assert external[-1]["data"]["ci"] == sys.argv[3], (sys.argv[2], external[-1])
PY
}
check_ci in_progress '[{"conclusion":null,"status":"IN_PROGRESS"}]' pending
check_ci queued '[{"conclusion":null,"status":"QUEUED"}]' pending
check_ci failure_state '[{"state":"FAILURE"}]' failure
check_ci pending_state '[{"state":"PENDING"}]' pending
check_ci startup_failure '[{"conclusion":"STARTUP_FAILURE"}]' failure
check_ci mixed '[{"conclusion":"SUCCESS"},{"conclusion":null,"status":"IN_PROGRESS"}]' pending

# No PR is a clean no-op, not an error and not an empty entry.
before="$(wc -l < "${AGENT_MEMORY_DIR}"/tasks/*-demo/ledger.jsonl | tr -d ' ')"
PR_JSON="${TMP}/empty.json" expect_ok "${PR_SYNC}" --task demo --repo "${REPO}"
after="$(wc -l < "${AGENT_MEMORY_DIR}"/tasks/*-demo/ledger.jsonl | tr -d ' ')"
[ "${before}" = "${after}" ] || fail "no-PR wrote a ledger entry"

# Missing gh fails with no partial write.
before="${after}"
expect_fail 'gh' env GH="${TMP}/missing" "${PR_SYNC}" --task demo --repo "${REPO}"
after="$(wc -l < "${AGENT_MEMORY_DIR}"/tasks/*-demo/ledger.jsonl | tr -d ' ')"
[ "${before}" = "${after}" ] || fail "missing gh wrote a ledger entry"

# gh error fails with no partial write.
cat > "${TMP}/bin/gh-error" <<'SH'
#!/usr/bin/env bash
exit 1
SH
chmod +x "${TMP}/bin/gh-error"
expect_fail 'gh' env GH="${TMP}/bin/gh-error" "${PR_SYNC}" --task demo --repo "${REPO}"
after="$(wc -l < "${AGENT_MEMORY_DIR}"/tasks/*-demo/ledger.jsonl | tr -d ' ')"
[ "${before}" = "${after}" ] || fail "gh error wrote a ledger entry"

# Missing task and invalid task repo are actionable.
expect_fail 'task not found' "${PR_SYNC}" --task missing --repo "${REPO}"
expect_fail 'repo' "${PR_SYNC}" --task demo --repo "${TMP}/missing"
expect_fail 'ledger not found' "${PR_SYNC}" --task demo \
  --ledger "${TMP}/missing-ledger.jsonl"

"${PR_SYNC}" --help | grep -q 'task' || fail "help missing task"
