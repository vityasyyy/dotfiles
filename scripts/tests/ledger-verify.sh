#!/usr/bin/env bash
# Prove ledger verify checks ref/path/line/quote/diff/command evidence and force.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LEDGER_BIN="${ROOT}/agents/.agents/skills/memory/scripts/ledger"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

export AGENT_MEMORY_DIR="${TMP}/memory"
PLAN="${TMP}/plan.md"
REPO="${TMP}/repo"
printf '# Plan\n' > "${PLAN}"
git init -q "${REPO}"
git -C "${REPO}" config user.email test@example.com
git -C "${REPO}" config user.name Test
mkdir -p "${REPO}/src"
printf 'line1\nline2\nline3\n' > "${REPO}/src/x.py"
git -C "${REPO}" add src/x.py
git -C "${REPO}" commit -qm "base"
printf 'line1\nline2\nAND version = $2\nline4\n' > "${REPO}/src/x.py"
git -C "${REPO}" add src/x.py
git -C "${REPO}" commit -qm "add filter"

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

"${LEDGER_BIN}" init --task verify --lane standard --plan "${PLAN}" \
  --worktree "${REPO}" --branch main >/dev/null

ok_id="$("${LEDGER_BIN}" claim --task verify --worker alice \
  --statement "added filter" --ref HEAD --base HEAD~1 --path src/x.py --line 3 \
  --quote 'AND version = $2' --command "go test ./..." --result "ok" --change added)"
wrong_quote_id="$("${LEDGER_BIN}" claim --task verify --worker alice \
  --statement "wrong quote" --ref HEAD --path src/x.py --line 3 \
  --quote 'AND version = $1')"
missing_id="$("${LEDGER_BIN}" claim --task verify --worker bob \
  --statement "missing path" --ref HEAD --path src/missing.py --line 1 \
  --quote 'x')"
not_diff_id="$("${LEDGER_BIN}" claim --task verify --worker bob \
  --statement "unchanged line" --ref HEAD --base HEAD~1 --path src/x.py --line 1 \
  --quote 'line1' --change added)"
missing_result_id="$("${LEDGER_BIN}" claim --task verify --worker carol \
  --statement "missing result" --ref HEAD --path src/x.py --line 3 \
  --quote 'AND version = $2' --command 'go test ./...')"

# --all verifies every pending claim and exits 1 when any fails.
if "${LEDGER_BIN}" verify --task verify --all >"${TMP}/verify.out" 2>"${TMP}/verify.err"; then
  fail "verify --all should fail on rejected claims"
fi
grep -q 'verified' "${TMP}/verify.out" || fail "verify output missing verified"
grep -q 'rejected' "${TMP}/verify.out" || fail "verify output missing rejected"

python3 - "${REPO}" "${AGENT_MEMORY_DIR}" <<'PY'
import glob, json, sys
repo, memory = sys.argv[1], sys.argv[2]
path = glob.glob(f"{memory}/tasks/*-verify/ledger.jsonl")
assert len(path) == 1, path
rows = [json.loads(line) for line in open(path[0], encoding="utf-8") if line.strip()]
claims = {row["id"]: row for row in rows if row["type"] == "claim"}
verifications = [row for row in rows if row["type"] == "verification"]
assert len(verifications) == 5, verifications
status = {row["data"]["claim"]: row["data"]["status"] for row in verifications}
assert list(status.values()).count("verified") == 1, status
assert list(status.values()).count("rejected") == 4, status
reasons = {row["data"]["claim"]: row["data"].get("reason") for row in verifications}
assert any("quote" in reason for reason in reasons.values()), reasons
assert any("path" in reason for reason in reasons.values()), reasons
assert any("diff" in reason for reason in reasons.values()), reasons
assert any("result" in reason for reason in reasons.values()), reasons
PY

# Status and render reflect effective claim state.
status="$("${LEDGER_BIN}" status --task verify --json)"
python3 - "${status}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["claims"]["verified"] == 1, d
assert d["claims"]["rejected"] == 4, d
assert d["claims"].get("pending", 0) == 0, d
PY
rendered="$("${LEDGER_BIN}" render --task verify)"
printf '%s\n' "${rendered}" | grep -q 'quote mismatch' || fail "render missing quote reason"
printf '%s\n' "${rendered}" | grep -q 'verified' || fail "render missing verified status"

# Force accepts a failed claim only with a reason and records it.
if "${LEDGER_BIN}" verify --task verify --claim "${wrong_quote_id}" --force >/dev/null 2>&1; then
  fail "force without reason should fail"
fi
"${LEDGER_BIN}" verify --task verify --claim "${wrong_quote_id}" --force \
  --reason "legacy exception" >/dev/null
status="$("${LEDGER_BIN}" status --task verify --json)"
python3 - "${status}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["claims"]["verified"] == 2, d
assert d["claims"]["rejected"] == 3, d
PY

# Already verified claims are skipped on a second --all.
"${LEDGER_BIN}" verify --task verify --all >/dev/null 2>&1 || true
count="$(python3 - "${AGENT_MEMORY_DIR}" <<'PY'
import glob, json, sys
path = glob.glob(f"{sys.argv[1]}/tasks/*-verify/ledger.jsonl")[0]
rows = [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]
print(len([row for row in rows if row["type"] == "verification"]))
PY
)"
[ "${count}" -eq 6 ] || fail "verify not idempotent: ${count}"

# Symbolic refs are re-verified when HEAD moves; retire a stale claim.
"${LEDGER_BIN}" init --task stale --lane standard --plan "${PLAN}" \
  --worktree "${REPO}" --branch main >/dev/null
stale_claim="$("${LEDGER_BIN}" claim --task stale --worker alice \
  --statement "filter is present" --ref HEAD --path src/x.py --line 3 \
  --quote 'AND version = $2')"
"${LEDGER_BIN}" verify --task stale --all >/dev/null
printf '# moved\nline1\nline2\nAND version = $2\nline4\n' > "${REPO}/src/x.py"
git -C "${REPO}" add src/x.py
git -C "${REPO}" commit -qm "move lines"
expect_fail 'quote mismatch' "${LEDGER_BIN}" verify --task stale --all
expect_fail 'rejected' "${LEDGER_BIN}" verify --task stale --all
python3 - "${AGENT_MEMORY_DIR}" <<'PY'
import glob, json, sys
path = glob.glob(f"{sys.argv[1]}/tasks/*-stale/ledger.jsonl")[0]
rows = [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]
checks = [row for row in rows if row["type"] == "verification"]
assert len(checks) == 2, checks
assert checks[0]["data"]["status"] == "verified", checks
assert checks[1]["data"]["status"] == "rejected", checks
assert checks[0]["data"]["resolved_ref"] != checks[1]["data"]["resolved_ref"], checks
PY
expect_fail 'reason' "${LEDGER_BIN}" retire --task stale --claim "${stale_claim}"
"${LEDGER_BIN}" retire --task stale --claim "${stale_claim}" \
  --reason "line moved; retired" >/dev/null
status="$("${LEDGER_BIN}" status --task stale --json)"
python3 - "${status}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["claims"].get("retired") == 1, d
assert d["claims"].get("rejected", 0) == 0, d
PY
"${LEDGER_BIN}" verify --task stale --all >/dev/null
python3 - "${AGENT_MEMORY_DIR}" <<'PY'
import glob, json, sys
path = glob.glob(f"{sys.argv[1]}/tasks/*-stale/ledger.jsonl")[0]
rows = [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]
checks = [row for row in rows if row["type"] == "verification"]
assert len(checks) == 3, checks
PY

# Missing worktree is actionable; malformed lines are non-fatal.
"${LEDGER_BIN}" init --task no-worktree --plan "${PLAN}" >/dev/null
"${LEDGER_BIN}" claim --task no-worktree --worker alice --statement "x" \
  --ref HEAD --path src/x.py --line 3 --quote 'AND version = $2' >/dev/null
expect_fail 'worktree' "${LEDGER_BIN}" verify --task no-worktree --all
path="$(find "${AGENT_MEMORY_DIR}/tasks" -name ledger.jsonl -path '*verify*' | head -1)"
printf 'not json\n' >> "${path}"
expect_ok "${LEDGER_BIN}" status --task verify
expect_ok "${LEDGER_BIN}" render --task verify
