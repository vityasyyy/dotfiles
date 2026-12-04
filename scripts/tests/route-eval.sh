#!/usr/bin/env bash
# Prove route-eval dry-run/unknown/miss reporting and the built-in deny rules.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ROUTE_EVAL="${ROOT}/agents/.agents/skills/writing-skills/scripts/route-eval"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "${TMP}"' EXIT

mkdir -p "${TMP}/bin"
cat > "${TMP}/bin/opencode" <<'SH'
#!/usr/bin/env bash
if [ -n "${ARGV_FILE:-}" ]; then
  { pwd; printf '%s\n' "$@"; } > "${ARGV_FILE}"
fi
for last; do :; done
case "$last" in
  *one*) printf '%s\n' '{"type":"step_start"}' '{"type":"tool_use","part":{"type":"tool","tool":"skill","state":{"input":{"id":"testing"}}}}' ;;
  *two*) echo '{"events":[{"type":"tool","name":"skill","input":{"id":"handoff"}},{"type":"tool","name":"skill","input":{"id":"memory"}}]}' ;;
  *miss*) echo '{"events":[{"type":"tool","name":"skill","input":{"id":"feature-workflow"}}]}' ;;
  *unknown*) echo '{"events":[{"type":"tool","name":"skill","input":{"id":"does-not-exist"}}]}' ;;
  *) echo '{}' ;;
esac
SH
chmod +x "${TMP}/bin/opencode"
cat > "${TMP}/bin/slow-opencode" <<'SH'
#!/usr/bin/env bash
sleep 5
SH
chmod +x "${TMP}/bin/slow-opencode"
export OPENCODE_BIN="${TMP}/bin/opencode"
export OPENCODE_DB="${TMP}/missing.db"
export ARGV_FILE="${TMP}/argv"

cat > "${TMP}/good.jsonl" <<'JSONL'
{"id":"G1","prompt":"prompt one","primary":"testing","required":["testing"]}
{"id":"G2","prompt":"prompt two","primary":"handoff","required":["handoff","memory"]}
JSONL
cat > "${TMP}/miss.jsonl" <<'JSONL'
{"id":"M1","prompt":"miss required","primary":"feature-workflow","required":["feature-workflow","ponytail"]}
JSONL
cat > "${TMP}/unknown.jsonl" <<'JSONL'
{"id":"U1","prompt":"unknown skill","primary":"does-not-exist","required":["does-not-exist"]}
JSONL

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

expect_ok "${ROUTE_EVAL}" --golden "${TMP}/good.jsonl" --dry-run
expect_ok "${ROUTE_EVAL}" --golden "${TMP}/good.jsonl" --limit 2
first="$(head -1 "${TMP}/argv")"
[ "${first}" != "${ROOT}" ] || fail "route-eval ran in the caller repo"
case "${first}" in
  *route-eval-*) ;;
  *) fail "route-eval did not use a temp cwd: ${first}" ;;
esac
grep -q '^--auto$' "${TMP}/argv" && fail "route-eval used --auto"
grep -A1 '^--agent$' "${TMP}/argv" | grep -q '^route-eval$' \
  || fail "route-eval used the wrong agent"
out="$("${ROUTE_EVAL}" --golden "${TMP}/good.jsonl" --limit 2 --json)"
python3 - "${out}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert len(d["results"]) == 2, d
assert all(row["ok"] for row in d["results"]), d
assert d["top1"] == 1.0, d
PY


expect_fail 'missed' "${ROUTE_EVAL}" --golden "${TMP}/miss.jsonl" --limit 1
expect_fail 'unknown' "${ROUTE_EVAL}" --golden "${TMP}/unknown.jsonl" --dry-run
expect_fail 'timeout after 1s' env OPENCODE_BIN="${TMP}/bin/slow-opencode" \
  "${ROUTE_EVAL}" --golden "${TMP}/good.jsonl" --limit 1 --timeout 1
expect_fail 'not found' env OPENCODE_BIN="${TMP}/bin/missing" \
  "${ROUTE_EVAL}" --golden "${TMP}/good.jsonl" --limit 1

python3 - "${ROOT}/opencode/.config/opencode/opencode.json" <<'PY'
import json, sys
rules = json.load(open(sys.argv[1], encoding="utf-8"))["permissions"]
for skill in ("test-driven-development", "parallel-worktrees"):
    assert any(
        rule.get("action") == "skill"
        and rule.get("resource") == skill
        and rule.get("effect") == "deny"
        for rule in rules
    ), skill
PY

python3 "${ROOT}/scripts/check-skill-triggers.py" >/dev/null
"${ROUTE_EVAL}" --help | grep -q 'golden' || fail "help missing golden"
