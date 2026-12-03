#!/usr/bin/env bash
# Prove mem metrics/skills aggregation, filters, and malformed-row tolerance.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MEM="${ROOT}/agents/.agents/skills/memory/scripts/mem"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

export AGENT_MEMORY_DIR="${TMP}/memory"
export OPENCODE_DB="${TMP}/opencode.db"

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

python3 - "${OPENCODE_DB}" <<'PY'
import json, sqlite3, sys

con = sqlite3.connect(sys.argv[1])
con.execute(
    """CREATE TABLE session_message (
        id TEXT PRIMARY KEY, session_id TEXT NOT NULL, type TEXT NOT NULL,
        seq INTEGER NOT NULL, time_created INTEGER NOT NULL,
        time_updated INTEGER NOT NULL, data TEXT NOT NULL
    )"""
)
base = 1767225600000  # 2026-01-01T00:00:00Z

def assistant(session, agent, model, created, completed, tokens, content, cost=0.0):
    data = {
        "agent": agent,
        "model": {"id": model, "providerID": "opencode-go", "variant": "max"},
        "tokens": tokens,
        "time": {"created": created, "completed": completed},
        "cost": cost,
        "content": content,
    }
    return (f"{session}-a", session, "assistant", 1, created, completed,
            json.dumps(data))

rows = [
    assistant(
        "s1", "worker", "deepseek-v4.1-flash", base + 1000, base + 3000,
        {"input": 1000, "output": 100, "reasoning": 50,
         "cache": {"read": 500, "write": 0}},
        [{"type": "text", "text": "worker output"},
         {"type": "tool", "name": "skill",
          "state": {"status": "error", "input": {"id": "test-driven-development"}}}],
        0.01,
    ),
    assistant(
        "s2", "review", "deepseek-v4.1-flash", base + 4000, base + 8000,
        {"input": 2000, "output": 200, "reasoning": 100,
         "cache": {"read": 1000, "write": 0}},
        [{"type": "text", "text": "review output"},
         {"type": "tool", "name": "skill",
          "state": {"status": "completed", "input": {"id": "testing"}}}],
        0.02,
    ),
    # Incomplete streaming row: no tokens, no completion time.
    (
        "s3-a", "s3", "assistant", 1, base + 9000, base + 9000,
        json.dumps({
            "agent": "worker",
            "model": {"id": "deepseek-v4.1-flash", "providerID": "opencode-go"},
            "tokens": None,
            "time": {"created": base + 9000},
            "content": [{"type": "text", "text": "streaming"}],
        }),
    ),
    # Malformed JSON must be skipped, not fatal.
    ("bad", "s4", "assistant", 1, base + 10000, base + 11000, "{not json"),
    # Non-assistant rows are ignored.
    ("u1", "s1", "user", 1, base + 12000, base + 12000,
     json.dumps({"text": "hello"})),
]
con.executemany(
    "insert into session_message values (?, ?, ?, ?, ?, ?, ?)", rows
)
con.commit()
PY

# JSON metrics: exact totals, per-agent breakdown, latency, context, top sessions.
out="$("${MEM}" metrics --since 2026-01-01 --json)"
python3 - "${out}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
t = d["totals"]
assert t["messages"] == 2, t
assert t["input"] == 3000, t
assert t["output"] == 300, t
assert t["reasoning"] == 150, t
assert t["cache_read"] == 1500, t
assert t["cache_write"] == 0, t
assert abs(t["cost"] - 0.03) < 1e-9, t

w = d["by_agent"]["worker"]
assert w["messages"] == 1, w
assert w["median_context"] == 1500, w
assert w["median_latency_s"] == 2.0, w
r = d["by_agent"]["review"]
assert r["messages"] == 1, r
assert r["median_context"] == 3000, r
assert r["median_latency_s"] == 4.0, r

assert d["by_model"]["deepseek-v4.1-flash"]["messages"] == 2
assert d["top_sessions"][0]["session_id"] == "s2", d["top_sessions"]
assert d["top_sessions"][0]["tokens"] == 3300, d["top_sessions"]
PY

# Skill telemetry: known vs unknown, statuses, and no content leakage.
out="$("${MEM}" skills --since 2026-01-01 --json)"
python3 - "${out}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
rows = {row["id"]: row for row in d["skills"]}
assert rows["testing"]["calls"] == 1, rows
assert rows["testing"]["completed"] == 1, rows
assert rows["test-driven-development"]["calls"] == 1, rows
assert rows["test-driven-development"]["errors"] == 1, rows
assert rows["test-driven-development"]["unknown"] is True, rows
assert "test-driven-development" in d["unknown"], d
assert "worker output" not in json.dumps(d), d
PY

# Human output stays readable and never prints message text.
human="$("${MEM}" metrics --since 2026-01-01)"
printf '%s\n' "${human}" | grep -q 'messages' || fail "metrics human output missing counts"
printf '%s\n' "${human}" | grep -q 'worker output' && fail "metrics leaked content"
skills_human="$("${MEM}" skills --since 2026-01-01)"
printf '%s\n' "${skills_human}" | grep -q 'testing' || fail "skills human output missing testing"
printf '%s\n' "${skills_human}" | grep -q 'review output' && fail "skills leaked content"

# Invalid duration and missing database are actionable failures.
expect_fail 'invalid --since' "${MEM}" metrics --since nonsense
expect_fail 'invalid --since' "${MEM}" skills --since 999999999999999999d
OPENCODE_DB="${TMP}/missing.db" expect_fail 'OpenCode database not found' \
  "${MEM}" metrics --since 2026-01-01

# Help lists the new surface.
"${MEM}" --help | grep -q 'metrics' || fail "help missing metrics"
"${MEM}" --help | grep -q 'skills' || fail "help missing skills"
