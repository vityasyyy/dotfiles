#!/usr/bin/env bash
# Prove mem metrics/skills aggregation, filters, and malformed-row tolerance.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MEM="${ROOT}/agents/.agents/skills/memory/scripts/mem"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

export AGENT_MEMORY_DIR="${TMP}/memory"
export OPENCODE_DB="${TMP}/opencode.db"
export T3_DB="${TMP}/missing-t3.sqlite"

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

# Cross-harness T3 Code statev2.sqlite support (metrics, skills, index/search, dedup).
export T3_DB="${TMP}/t3.sqlite"
python3 - "${T3_DB}" <<'PY'
import json, sqlite3, sys

con = sqlite3.connect(sys.argv[1])
con.executescript(
    """
    CREATE TABLE projection_projects (
        project_id TEXT PRIMARY KEY, title TEXT, workspace_root TEXT
    );
    CREATE TABLE orchestration_v2_projection_threads (
        thread_id TEXT PRIMARY KEY, project_id TEXT, title TEXT,
        default_provider TEXT, deleted_at TEXT
    );
    CREATE TABLE orchestration_v2_projection_runs (
        run_id TEXT PRIMARY KEY, thread_id TEXT, provider TEXT, payload_json TEXT
    );
    CREATE TABLE orchestration_v2_projection_run_attempts (
        attempt_id TEXT PRIMARY KEY, thread_id TEXT, run_id TEXT, provider TEXT
    );
    CREATE TABLE orchestration_v2_projection_provider_turns (
        provider_turn_id TEXT PRIMARY KEY, thread_id TEXT, run_attempt_id TEXT,
        started_at TEXT, completed_at TEXT, payload_json TEXT
    );
    CREATE TABLE orchestration_v2_projection_messages (
        message_id TEXT PRIMARY KEY, thread_id TEXT, run_id TEXT,
        role TEXT, created_at TEXT, payload_json TEXT
    );
    CREATE TABLE orchestration_v2_projection_turn_items (
        turn_item_id TEXT PRIMARY KEY, thread_id TEXT, run_id TEXT,
        type TEXT, status TEXT, updated_at TEXT, payload_json TEXT
    );
    """
)
con.execute(
    "INSERT INTO projection_projects VALUES ('p1', 'dotfiles', '/tmp/dotfiles')"
)
con.executemany(
    "INSERT INTO orchestration_v2_projection_threads VALUES (?, 'p1', ?, ?, NULL)",
    [
        ("t-claude", "Claude feature", "claudeAgent"),
        ("t-agy", "Antigravity debug", "antigravity"),
        ("t-oc", "OpenCode delegate", "opencode"),
    ],
)
con.executemany(
    "INSERT INTO orchestration_v2_projection_runs VALUES (?, ?, ?, ?)",
    [
        ("r-claude", "t-claude", "claudeAgent",
         json.dumps({"modelSelection": {"model": "claude-opus-5-5"}})),
        ("r-agy", "t-agy", "antigravity",
         json.dumps({"modelSelection": {"model": "gemini-4-neon"}})),
        ("r-oc", "t-oc", "opencode",
         json.dumps({"modelSelection": {"model": "opencode-go/deepseek-v4.1-flash"}})),
    ],
)
con.executemany(
    "INSERT INTO orchestration_v2_projection_run_attempts VALUES (?, ?, ?, ?)",
    [
        ("a-claude", "t-claude", "r-claude", "claudeAgent"),
        ("a-agy", "t-agy", "r-agy", "antigravity"),
        ("a-oc", "t-oc", "r-oc", "opencode"),
    ],
)
con.executemany(
    "INSERT INTO orchestration_v2_projection_provider_turns VALUES (?, ?, ?, ?, ?, ?)",
    [
        ("pt-claude", "t-claude", "a-claude",
         "2026-01-02T00:00:00.000Z", "2026-01-02T00:00:05.000Z",
         json.dumps({
             "tokenUsage": {"usedTokens": 40000},
             "turnTokenUsage": {
                 "inputTokens": 5000, "outputTokens": 400,
                 "cachedInputTokens": 4000, "cacheCreationTokens": 200,
                 "reasoningTokens": 50,
             },
         })),
        ("pt-agy", "t-agy", "a-agy",
         "2026-01-02T00:01:00.000Z", "2026-01-02T00:01:03.000Z",
         json.dumps({
             "tokenUsage": None,
             "turnTokenUsage": {
                 "inputTokens": 3000, "outputTokens": 300,
                 "cachedInputTokens": 2000, "cacheCreationTokens": 0,
                 "reasoningTokens": 100,
             },
         })),
        ("pt-oc", "t-oc", "a-oc",
         "2026-01-02T00:02:00.000Z", "2026-01-02T00:02:02.000Z",
         json.dumps({
             "tokenUsage": {"usedTokens": 10000},
             "turnTokenUsage": {
                 "inputTokens": 1000, "outputTokens": 100,
                 "cachedInputTokens": 500, "cacheCreationTokens": 0,
                 "reasoningTokens": 25,
             },
         })),
        ("pt-bad", "t-claude", "a-claude",
         "2026-01-02T00:03:00.000Z", "2026-01-02T00:03:01.000Z", "{not json"),
    ],
)
con.executemany(
    "INSERT INTO orchestration_v2_projection_messages VALUES (?, ?, ?, ?, ?, ?)",
    [
        ("m1", "t-claude", "r-claude", "user", "2026-01-02T00:00:00.000Z",
         json.dumps({"text": "cross harness banana query"})),
        ("m2", "t-oc", "r-oc", "assistant", "2026-01-02T00:02:00.000Z",
         json.dumps({"text": "opencode delegate note"})),
    ],
)
con.executemany(
    "INSERT INTO orchestration_v2_projection_turn_items VALUES (?, ?, ?, ?, ?, ?, ?)",
    [
        # Claude native Skill tool
        ("ti-1", "t-claude", "r-claude", "dynamic_tool", "completed",
         "2026-01-02T00:00:02.000Z",
         json.dumps({"toolName": "Skill", "input": {"skill": "ponytail"}})),
        # Antigravity Read of SKILL.md
        ("ti-2", "t-agy", "r-agy", "dynamic_tool", "completed",
         "2026-01-02T00:01:01.000Z",
         json.dumps({
             "toolName": "Read",
             "input": {"Path": "/Users/test/.agents/skills/code-review/SKILL.md"},
         })),
        # OpenCode delegate skill call (deduped when OPENCODE_DB exists)
        ("ti-3", "t-oc", "r-oc", "dynamic_tool", "completed",
         "2026-01-02T00:02:01.000Z",
         json.dumps({"toolName": "skill", "input": {"id": "handoff"}})),
    ],
)
con.commit()
PY

# Combined mode: OpenCode + T3 (non-OpenCode); opencode in T3 is deduplicated.
combined_metrics="$("${MEM}" metrics --since 2026-01-01 --json)"
python3 - "${combined_metrics}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert "t3:claudeAgent" in d["by_agent"], d["by_agent"]
assert "t3:antigravity" in d["by_agent"], d["by_agent"]
assert "t3:opencode" not in d["by_agent"], d["by_agent"]
assert d["by_agent"]["t3:claudeAgent"]["input"] == 800, d["by_agent"]["t3:claudeAgent"]
assert d["by_agent"]["t3:claudeAgent"]["cache_read"] == 4000
assert d["by_agent"]["t3:claudeAgent"]["cache_write"] == 200
assert d["by_agent"]["t3:claudeAgent"]["median_context"] == 40000
assert d["by_agent"]["t3:claudeAgent"]["median_latency_s"] == 5.0
assert d["by_agent"]["t3:antigravity"]["input"] == 1000
assert d["by_agent"]["t3:antigravity"]["median_context"] == 3000
assert d["totals"]["messages"] == 4, d["totals"]
PY

combined_skills="$("${MEM}" skills --since 2026-01-01 --json)"
python3 - "${combined_skills}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
rows = {row["id"]: row for row in d["skills"]}
assert rows["ponytail"]["calls"] == 1, rows
assert rows["code-review"]["calls"] == 1, rows
assert "handoff" not in rows, rows
PY

# T3-only mode (no OPENCODE_DB): includes t3:opencode and indexes T3 messages.
t3_only_metrics="$(OPENCODE_DB="${TMP}/missing.db" "${MEM}" metrics --since 2026-01-01 --json)"
python3 - "${t3_only_metrics}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert "t3:opencode" in d["by_agent"], d["by_agent"]
assert d["totals"]["messages"] == 3, d["totals"]
PY

t3_only_skills="$(OPENCODE_DB="${TMP}/missing.db" "${MEM}" skills --since 2026-01-01 --json)"
python3 - "${t3_only_skills}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
rows = {row["id"]: row for row in d["skills"]}
assert rows["handoff"]["calls"] == 1, rows
PY

# Combined-mode index dedup: opencode T3 messages are skipped when OPENCODE_DB exists.
python3 - "${OPENCODE_DB}" <<'PY'
import sqlite3, sys
con = sqlite3.connect(sys.argv[1])
con.execute("CREATE TABLE IF NOT EXISTS session_v2 (id TEXT PRIMARY KEY, title TEXT, directory TEXT, time_created INTEGER)")
con.commit()
PY
"${MEM}" index >/dev/null
search_out="$("${MEM}" search "banana")"
printf '%s\n' "${search_out}" | grep -q "Claude feature" \
  || fail "combined search did not return T3 Claude thread"
delegate_out="$("${MEM}" search "delegate")"
printf '%s\n' "${delegate_out}" | grep -q "opencode delegate note" \
  && fail "combined search should not duplicate T3 opencode messages"

OPENCODE_DB="${TMP}/missing.db" "${MEM}" index >/dev/null
t3_banana="$(OPENCODE_DB="${TMP}/missing.db" "${MEM}" search "banana")"
printf '%s\n' "${t3_banana}" | grep -q "Claude feature" \
  || fail "T3 search did not return indexed T3 thread"
t3_delegate="$(OPENCODE_DB="${TMP}/missing.db" "${MEM}" search "delegate")"
printf '%s\n' "${t3_delegate}" | grep -q "OpenCode delegate" \
  || fail "T3-only search should include T3 opencode messages"
