#!/usr/bin/env bash
# Prove mem incident capture, validation, repeat detection, and tolerance.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MEM="${ROOT}/agents/.agents/skills/memory/scripts/mem"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

export AGENT_MEMORY_DIR="${TMP}"
export OPENCODE_DB="${TMP}/missing.db"
LOG="${TMP}/incidents/incidents.jsonl"

# Reads on a missing log are empty, not fatal.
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

# Reads on a missing log are empty, not fatal.
expect_ok "${MEM}" incidents
expect_ok "${MEM}" repeats
expect_ok "${MEM}" stats

# Append: one valid JSON line, schema exact.
path="$("${MEM}" incident --signal review --category rule \
  --pattern-key review:missing-negative-case \
  --root-cause "review missed the empty-input branch" \
  --repo demo --artifact src/x.py --evidence "PR #1" --date 2026-01-01)"
[ "${path}" = "${LOG}" ] || fail "unexpected log path: ${path}"
[ -f "${LOG}" ] || fail "log not created"
[ "$(wc -l < "${LOG}" | tr -d ' ')" -eq 1 ] || fail "expected one line"

python3 - "${LOG}" <<'PY'
import json, sys
rows = [json.loads(line) for line in open(sys.argv[1], encoding="utf-8")]
assert len(rows) == 1, rows
row = rows[0]
assert row["signal"] == "review", row
assert row["category"] == "rule", row
assert row["pattern_key"] == "review:missing-negative-case", row
assert row["root_cause"] == "review missed the empty-input branch", row
assert row["repo"] == "demo", row
assert row["artifact"] == "src/x.py", row
assert row["evidence"] == "PR #1", row
assert row["date"] == "2026-01-01", row
PY

# JSON survives quotes and newlines.
"${MEM}" incident --signal debug --category process --pattern-key debug:quoting \
  --root-cause 'quote " and newline
here' --date 2026-01-01 >/dev/null
python3 - "${LOG}" <<'PY'
import json, sys
row = [json.loads(line) for line in open(sys.argv[1], encoding="utf-8")][-1]
assert 'quote " and newline\nhere' == row["root_cause"], row
PY

# Enum, key, root-cause, and date validation.
expect_fail 'invalid --signal' "${MEM}" incident --signal nope --category rule --pattern-key a:b --root-cause x
expect_fail 'invalid --category' "${MEM}" incident --signal review --category nope --pattern-key a:b --root-cause x
expect_fail 'invalid --pattern-key' "${MEM}" incident --signal review --category rule --pattern-key "bad key" --root-cause x
expect_fail '--root-cause' "${MEM}" incident --signal review --category rule --pattern-key a:b --root-cause ""
expect_fail 'invalid --date' "${MEM}" incident --signal review --category rule --pattern-key a:b --root-cause x --date 2026-13-01

# Repeat detection counts distinct dates, not rows.
"${MEM}" incident --signal review --category rule --pattern-key review:missing-negative-case \
  --root-cause "second miss" --date 2026-01-02 >/dev/null
"${MEM}" incident --signal review --category rule --pattern-key review:missing-negative-case \
  --root-cause "same day again" --date 2026-01-02 >/dev/null

out="$("${MEM}" repeats)"
printf '%s\n' "${out}" | grep -q 'review:missing-negative-case' || fail "repeat not detected"
printf '%s\n' "${out}" | grep -q 'dates=2' || fail "distinct dates not counted: ${out}"

out="$("${MEM}" repeats --min 3)"
[ -z "${out}" ] || fail "min 3 matched two dates: ${out}"

"${MEM}" incident --signal correction --category rule --pattern-key review:missing-negative-case \
  --root-cause "third miss" --date 2026-01-03 >/dev/null
out="$("${MEM}" repeats --min 3)"
[ -n "${out}" ] || fail "min 3 missed three dates"

# --since uses a fixed cutoff, so the test does not depend on the wall clock.
"${MEM}" incident --signal correction --category process --pattern-key recent:today \
  --root-cause "today" >/dev/null
out="$("${MEM}" incidents --since 2026-01-04)"
printf '%s\n' "${out}" | grep -q 'recent:today' || fail "recent incident excluded"
printf '%s\n' "${out}" | grep -q 'review:missing-negative-case' && fail "old incident not excluded"
out="$("${MEM}" repeats --since 2026-01-04)"
[ -z "${out}" ] || fail "old repeat not excluded: ${out}"
expect_fail 'invalid --since' "${MEM}" repeats --since nonsense
expect_fail 'invalid --since' "${MEM}" repeats --since 999999999999999999d

# Malformed, incomplete, and mistyped lines are skipped, not fatal.
printf 'not json\n' >> "${LOG}"
printf '\n' >> "${LOG}"
printf '%s\n' '{"pattern_key": "incomplete:x"}' >> "${LOG}"
printf '%s\n' '{"pattern_key": "numeric:date", "date": 5}' >> "${LOG}"
expect_ok "${MEM}" incidents --since 2026-01-01
expect_ok "${MEM}" repeats
printf '%s\n' "$("${MEM}" incidents --pattern-key review:missing-negative-case)" | wc -l \
  | tr -d ' ' | grep -qx '4' || fail "pattern filter count wrong"
out="$("${MEM}" incidents --signal correction)"
[ "$(printf '%s\n' "${out}" | wc -l | tr -d ' ')" -eq 2 ] || fail "signal filter count wrong: ${out}"
printf '%s\n' "${out}" | grep -q 'review:missing-negative-case' || fail "signal filter missed the correction"
printf '%s\n' "${out}" | grep -q 'debug:quoting' && fail "signal filter leaked another signal"
[ "$("${MEM}" incidents --limit 1 | wc -l | tr -d ' ')" -eq 1 ] || fail "limit not applied"

# Stats and help list the new surface with exact counts.
stats="$("${MEM}" stats)"
printf '%s\n' "${stats}" | grep -qx 'incidents: 6' || fail "incident count wrong: ${stats}"
printf '%s\n' "${stats}" | grep -Eqx 'repeats: +1' || fail "repeat count wrong: ${stats}"
"${MEM}" --help | grep -q 'incident' || fail "help missing incident"
