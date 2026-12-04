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
for last; do :; done
case "$last" in
  *one*) echo '{"type":"tool_use","part":{"type":"tool","tool":"skill","state":{"input":{"id":"testing"}}}}' ;;
  *two*) echo '{"events":[{"type":"tool","name":"skill","input":{"id":"handoff"}},{"type":"tool","name":"skill","input":{"id":"memory"}}]}' ;;
  *miss*) echo '{"events":[{"type":"tool","name":"skill","input":{"id":"feature-workflow"}}]}' ;;
  *unknown*) echo '{"events":[{"type":"tool","name":"skill","input":{"id":"does-not-exist"}}]}' ;;
  *) echo '{}' ;;
esac
SH
chmod +x "${TMP}/bin/opencode"
export OPENCODE_BIN="${TMP}/bin/opencode"
export OPENCODE_DB="${TMP}/missing.db"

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
out="$("${ROUTE_EVAL}" --golden "${TMP}/good.jsonl" --limit 2 --json)"
python3 - "${out}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert len(d["results"]) == 2, d
assert all(row["ok"] for row in d["results"]), d
assert d["top1"] == 1.0, d
PY

python3 -B - "${ROUTE_EVAL}" "${TMP}/sessions.db" <<'PY'
import importlib.util, json, sqlite3, sys
from importlib.machinery import SourceFileLoader
from pathlib import Path

script, db = sys.argv[1], sys.argv[2]
con = sqlite3.connect(db)
con.execute(
    "create table session_message "
    "(session_id text, type text, seq integer, data text)"
)
con.execute(
    "insert into session_message values (?,?,?,?)",
    (
        "ses_test",
        "assistant",
        1,
        json.dumps({"content": [
            {"type": "tool", "name": "skill", "state": {"input": {"id": "testing"}}},
        ]}),
    ),
)
con.commit()
con.close()

loader = SourceFileLoader("route_eval", script)
spec = importlib.util.spec_from_loader("route_eval", loader)
mod = importlib.util.module_from_spec(spec)
loader.exec_module(mod)
mod.OPENCODE_DB = Path(db)
assert mod.session_skills("ses_test") == ["testing"]
assert mod.session_skills("missing") == []
PY

expect_fail 'missed' "${ROUTE_EVAL}" --golden "${TMP}/miss.jsonl" --limit 1
expect_fail 'unknown' "${ROUTE_EVAL}" --golden "${TMP}/unknown.jsonl" --dry-run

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
