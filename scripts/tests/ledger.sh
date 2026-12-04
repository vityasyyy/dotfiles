#!/usr/bin/env bash
# Prove ledger init/add/claim/status/render/list/close, concurrency, and validation.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LEDGER_BIN="${ROOT}/agents/.agents/skills/memory/scripts/ledger"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

export AGENT_MEMORY_DIR="${TMP}/memory"
PLAN="${TMP}/plan.md"
WORKTREE="${TMP}/repo"
printf '# Plan\n' > "${PLAN}"
mkdir -p "${WORKTREE}"

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
expect_ok() { "$@" >/dev/null 2>&1 || fail "expected success: $*"; }
expect_fail() {
  local pattern="$1" err code
  shift
  if err="$("$@" 2>&1 >/dev/null)"; then
    fail "expected failure: $*"
  else
    code=$?
  fi
  printf '%s\n' "${err}" | grep -q -e "${pattern}" \
    || fail "wrong failure for $*: ${err}"
  [ "${code}" -ne 0 ] || fail "expected nonzero exit: $*"
}

# Init is idempotent and records the task contract once.
path="$("${LEDGER_BIN}" init --task demo --lane standard --plan "${PLAN}" \
  --worktree "${WORKTREE}" --branch main)"
[ -f "${path}" ] || fail "ledger not created: ${path}"
[ "$(wc -l < "${path}" | tr -d ' ')" -eq 1 ] || fail "init wrote more than one line"
path2="$("${LEDGER_BIN}" init --task demo --lane standard --plan "${PLAN}" \
  --worktree "${WORKTREE}" --branch main)"
[ "${path2}" = "${path}" ] || fail "init path changed"
[ "$(wc -l < "${path}" | tr -d ' ')" -eq 1 ] || fail "init is not idempotent"

python3 - "${path}" <<'PY'
import json, sys
row = json.loads(open(sys.argv[1], encoding="utf-8").readline())
assert row["v"] == 1, row
assert row["type"] == "task", row
assert row["id"].startswith("task-"), row
assert row["data"]["task"] == "demo", row
assert row["data"]["lane"] == "standard", row
assert row["data"]["plan"].endswith("plan.md"), row
assert row["data"]["worktree"].endswith("repo"), row
assert row["data"]["branch"] == "main", row
PY

# Decisions and findings append one valid line each.
decision_id="$("${LEDGER_BIN}" add --task demo --type decision \
  --data '{"statement":"use sqlite","rationale":"stdlib","alternatives":["json"]}')"
[[ "${decision_id}" == decision-* ]] || fail "decision id: ${decision_id}"
finding_id="$("${LEDGER_BIN}" add --task demo --type finding \
  --data '{"statement":"missing test","severity":"P2","status":"open","owner":"alice","evidence":{"ref":"HEAD","path":"src/x.py","line":3,"quote":"x"}}')"
[[ "${finding_id}" == finding-* ]] || fail "finding id: ${finding_id}"
"${LEDGER_BIN}" add --task demo --type step \
  --data '{"name":"build","status":"pending"}' >/dev/null
"${LEDGER_BIN}" add --task demo --type step \
  --data '{"name":"build","status":"done"}' >/dev/null

# Claims carry evidence; concurrent appends stay valid and unique.
claim_a="$("${LEDGER_BIN}" claim --task demo --worker alice \
  --statement "added version filter" --ref HEAD --path src/x.py --line 3 \
  --quote "AND version = \$2" --command "go test ./..." --result "ok" \
  --change added)"
claim_b="$("${LEDGER_BIN}" claim --task demo --worker bob \
  --statement "updated docs" --ref HEAD --path docs/x.md --line 1 \
  --quote "new docs")"
( "${LEDGER_BIN}" claim --task demo --worker carol --statement "race a" \
  --ref HEAD --path a.txt --line 1 --quote "a" >/dev/null ) &
( "${LEDGER_BIN}" claim --task demo --worker dave --statement "race b" \
  --ref HEAD --path b.txt --line 1 --quote "b" >/dev/null ) &
wait
[[ "${claim_a}" == claim-* ]] || fail "claim id: ${claim_a}"
[[ "${claim_b}" == claim-* ]] || fail "claim id: ${claim_b}"

python3 - "${path}" <<'PY'
import json, sys
rows = []
for line in open(sys.argv[1], encoding="utf-8"):
    line = line.strip()
    if line:
        rows.append(json.loads(line))
claims = [row for row in rows if row["type"] == "claim"]
assert len(claims) == 4, len(claims)
assert len({row["id"] for row in rows}) == len(rows), "duplicate ids"
alice = next(row for row in claims if row["data"]["worker"] == "alice")
assert alice["data"]["status"] == "pending", alice
assert alice["data"]["evidence"]["quote"] == "AND version = $2", alice
assert alice["data"]["evidence"]["change"] == "added", alice
PY

# Validation is actionable.
expect_fail 'invalid JSON' "${LEDGER_BIN}" add --task demo --type decision --data '{bad'
expect_fail 'required' "${LEDGER_BIN}" add --task demo --type decision --data '{"statement":"x"}'
expect_fail 'invalid --type' "${LEDGER_BIN}" add --task demo --type nope --data '{}'
expect_fail 'secret' "${LEDGER_BIN}" add --task demo --type decision \
  --data '{"statement":"password=hunter2","rationale":"x"}'
expect_fail 'positive' "${LEDGER_BIN}" claim --task demo --worker alice \
  --statement "x" --ref HEAD --path a --line 0 --quote "x"
expect_fail 'task not found' "${LEDGER_BIN}" status --task missing

# Status summarizes the task.
status="$("${LEDGER_BIN}" status --task demo --json)"
python3 - "${status}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["task"] == "demo", d
assert d["lane"] == "standard", d
assert d["state"] == "open", d
assert d["claims"]["pending"] == 4, d
assert d["findings"]["open"] == 1, d
assert d["decisions"] == 1, d
assert d["steps"].get("done") == 1, d
assert d["steps"].get("pending", 0) == 0, d
PY

# Render includes the evidence and filters by worker.
rendered="$("${LEDGER_BIN}" render --task demo)"
printf '%s\n' "${rendered}" | grep -q 'use sqlite' || fail "render missing decision"
printf '%s\n' "${rendered}" | grep -q 'added version filter' || fail "render missing claim"
printf '%s\n' "${rendered}" | grep -q 'AND version = \$2' || fail "render missing quote"
worker_report="$("${LEDGER_BIN}" render --task demo --worker alice)"
printf '%s\n' "${worker_report}" | grep -q 'added version filter' || fail "worker render missing claim"
printf '%s\n' "${worker_report}" | grep -q 'updated docs' && fail "worker render leaked another worker"
"${LEDGER_BIN}" render --task demo --worker alice --output "${TMP}/WORKER-REPORT.md" >/dev/null
[ -f "${TMP}/WORKER-REPORT.md" ] || fail "worker report not written"
grep -q 'added version filter' "${TMP}/WORKER-REPORT.md" || fail "worker report content"

# A blocked close is not done; a later done close wins.
expect_ok "${LEDGER_BIN}" close --task demo --state blocked --summary "blocked"
status="$("${LEDGER_BIN}" status --task demo --json)"
python3 - "${status}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["state"] == "blocked", d
assert d["next"] == "unblock the task", d
PY
expect_ok "${LEDGER_BIN}" close --task demo --state "done" --summary "shipped"
status="$("${LEDGER_BIN}" status --task demo --json)"
python3 - "${status}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["state"] == "done", d
assert d["next"] == "task closed", d
PY

# List sees the task.
listing="$("${LEDGER_BIN}" list)"
printf '%s\n' "${listing}" | grep -q 'demo' || fail "list missing task: ${listing}"

# A title with spaces resolves by slug or by title.
"${LEDGER_BIN}" init --task "space task" --plan "${PLAN}" >/dev/null
expect_ok "${LEDGER_BIN}" status --task "space task"
expect_ok "${LEDGER_BIN}" status --task "space-task"

# A malformed line is skipped by reads, not fatal.
printf 'not json\n' >> "${path}"
expect_ok "${LEDGER_BIN}" status --task demo
expect_ok "${LEDGER_BIN}" render --task demo

# Help lists the surface.
"${LEDGER_BIN}" --help | grep -q 'init' || fail "help missing init"
"${LEDGER_BIN}" --help | grep -q 'claim' || fail "help missing claim"
"${LEDGER_BIN}" --help | grep -q 'render' || fail "help missing render"
