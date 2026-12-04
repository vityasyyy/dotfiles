#!/usr/bin/env bash
# Prove agent-index refresh/search/symbols/status across worktrees.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INDEX_BIN="${ROOT}/agents/.agents/skills/codebase-explainer/scripts/agent-index"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'git -C "${TMP}/root/repo" worktree remove --force "${TMP}/repo-alt" 2>/dev/null || true; rm -rf "${TMP}"' EXIT

export AGENT_INDEX_DIR="${TMP}/index"
export AGENT_INDEX_ROOTS="${TMP}/root"
ROOT_DIR="${TMP}/root"
REPO="${ROOT_DIR}/repo"
ALT="${TMP}/repo-alt"

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
expect_ok() { "$@" >/dev/null 2>&1 || fail "expected success: $*"; }

mkdir -p "${ROOT_DIR}" "${REPO}/src" "${REPO}/docs"
git init -q "${REPO}"
git -C "${REPO}" config user.email test@example.com
git -C "${REPO}" config user.name Test

cat > "${REPO}/src/app.py" <<'PY'
def parse_config(path):
    return path

VALUE = 1
PY
printf '# Guide\n\ncontext budget and retrieval\n' > "${REPO}/docs/guide.md"
printf '\0\1\2binary\n' > "${REPO}/blob.bin"
python3 -c 'print("x" * 1100000)' > "${REPO}/big.txt"
printf 'API_KEY=super-secret\n' > "${REPO}/.env"
printf 'TOP_SECRET=abc123\n' > "${TMP}/outside-secret.txt"
ln -s "${TMP}/outside-secret.txt" "${REPO}/notes.txt"
ln -s /dev/zero "${REPO}/zero.txt"
git -C "${REPO}" add -A
git -C "${REPO}" commit -qm "base"

git -C "${REPO}" worktree add -q -b alt "${ALT}" HEAD
cat > "${ALT}/src/app.py" <<'PY'
def parse_config(path):
    return path

def alt_only():
    return "alt"
PY
git -C "${ALT}" add src/app.py
git -C "${ALT}" commit -qm "alt symbol"

expect_ok "${INDEX_BIN}" refresh --all
expect_ok "${INDEX_BIN}" refresh --all --if-stale

search_json="$("${INDEX_BIN}" search "parse_config" --json)"
python3 - "${search_json}" "${REPO}" "${ALT}" <<'PY'
import json, sys
rows = json.loads(sys.argv[1])
repo, alt = sys.argv[2], sys.argv[3]
assert rows, rows
paths = {row["worktree"] for row in rows}
assert repo in paths, paths
assert alt in paths, paths
assert all(row["line"] >= 1 for row in rows), rows
assert all("parse_config" in row["snippet"] for row in rows), rows
PY

alt_json="$("${INDEX_BIN}" search "alt_only" --json)"
python3 - "${alt_json}" "${ALT}" <<'PY'
import json, sys
rows = json.loads(sys.argv[1])
assert rows, rows
assert {row["worktree"] for row in rows} == {sys.argv[2]}, rows
PY

docs_json="$("${INDEX_BIN}" search "context budget" --json)"
python3 - "${docs_json}" <<'PY'
import json, sys
rows = json.loads(sys.argv[1])
assert any(row["path"] == "docs/guide.md" for row in rows), rows
PY

# Secrets, binaries, and large files never enter the index.
for query in API_KEY TOP_SECRET binary xxxxx; do
  out="$("${INDEX_BIN}" search "${query}" --json)"
  python3 - "${out}" "${query}" <<'PY'
import json, sys
rows = json.loads(sys.argv[1])
assert not rows, (sys.argv[2], rows)
PY
done

symbols="$("${INDEX_BIN}" symbols parse_config --json)"
python3 - "${symbols}" "${REPO}" "${ALT}" <<'PY'
import json, sys
rows = json.loads(sys.argv[1])
assert rows, rows
assert {row["worktree"] for row in rows} == {sys.argv[2], sys.argv[3]}, rows
assert all(row["name"] == "parse_config" for row in rows), rows
PY

status="$("${INDEX_BIN}" status --json)"
python3 - "${status}" "${REPO}" "${ALT}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert d["repos"], d
worktrees = {row["worktree"] for row in d["repos"]}
assert sys.argv[2] in worktrees and sys.argv[3] in worktrees, worktrees
assert all(row["stale"] is False for row in d["repos"]), d
assert all(row["files"] >= 1 for row in d["repos"]), d
PY

# A modified worktree is stale; refresh makes the new content searchable.
cat >> "${REPO}/src/app.py" <<'PY'

def new_main():
    return "new"
PY
status="$("${INDEX_BIN}" status --json 2>"${TMP}/stale-status.err")"
python3 - "${status}" "${REPO}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
row = next(row for row in d["repos"] if row["worktree"] == sys.argv[2])
assert row["stale"] is True, row
PY
grep -q 'stale' "${TMP}/stale-status.err" || fail "status missing stale warning"
out="$("${INDEX_BIN}" search new_main --json 2>"${TMP}/stale-search.err")"
[ "${out}" = "[]" ] || fail "stale content was searchable: ${out}"
grep -q 'stale' "${TMP}/stale-search.err" || fail "search missing stale warning"
expect_ok "${INDEX_BIN}" refresh --repo "${REPO}"
out="$("${INDEX_BIN}" search new_main --json)"
python3 - "${out}" "${REPO}" <<'PY'
import json, sys
rows = json.loads(sys.argv[1])
assert rows, rows
assert any(row["worktree"] == sys.argv[2] for row in rows), rows
PY

# Deleted files disappear after refresh.
rm "${REPO}/docs/guide.md"
expect_ok "${INDEX_BIN}" refresh --repo "${REPO}"
out="$("${INDEX_BIN}" search "context budget" --json)"
python3 - "${out}" "${REPO}" <<'PY'
import json, sys
rows = json.loads(sys.argv[1])
repo = sys.argv[2]
assert not any(
    row["worktree"] == repo and row["path"] == "docs/guide.md" for row in rows
), rows
PY

# Removed worktrees disappear from the index.
git -C "${REPO}" worktree remove --force "${ALT}"
expect_ok "${INDEX_BIN}" refresh --repo "${REPO}"
status="$("${INDEX_BIN}" status --json)"
python3 - "${status}" "${ALT}" <<'PY'
import json, sys
d = json.loads(sys.argv[1])
assert sys.argv[2] not in {row["worktree"] for row in d["repos"]}, d
PY
out="$("${INDEX_BIN}" search parse_config --json)"
python3 - "${out}" "${ALT}" <<'PY'
import json, sys
rows = json.loads(sys.argv[1])
assert not any(row["worktree"] == sys.argv[2] for row in rows), rows
PY

# Human output names the index and counts.
"${INDEX_BIN}" status | grep -q 'worktree' || fail "status human output"
"${INDEX_BIN}" search parse_config | grep -q 'src/app.py' || fail "search human output"
"${INDEX_BIN}" --help | grep -q 'refresh' || fail "help missing refresh"
