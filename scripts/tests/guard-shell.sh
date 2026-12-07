#!/usr/bin/env bash
# The PreToolUse guard denies force pushes in any argument order and allows the rest.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
hook=agents/.agents/hooks/guard-shell
fail=0

decide() {
  python3 -c 'import json,sys; print(json.dumps({"tool_input": {"command": sys.argv[1]}}))' "$1" \
    | "${hook}" \
    | python3 -c 'import json,sys; t=sys.stdin.read(); print(json.loads(t)["hookSpecificOutput"]["permissionDecision"] if t else "allow")'
}

expect() {
  local want="$1" cmd="$2" got
  got="$(decide "${cmd}")"
  [ "${got}" = "${want}" ] || { printf 'FAIL: %q -> %s, want %s\n' "${cmd}" "${got}" "${want}" >&2; fail=1; }
}

for cmd in "git push --force" "git push origin main --force" "git push origin +main" \
  "git push -f origin main" "git push -uf origin x" "git push --force-with-lease" \
  "cd repo && git push origin x --force" "command git push origin x -f" \
  "FOO=1 git push origin x --force" "/usr/bin/git push origin x --force-if-includes"; do
  expect deny "${cmd}"
done
for cmd in "git push origin main" "git push -u origin feat/x" "git status --force" \
  "git fetch origin +refs/heads/*:refs/remotes/origin/*" "echo git push --force" "ls -f"; do
  expect allow "${cmd}"
done
printf '{"tool_input": {"command": ["git", "push", "origin", "x", "--force"]}}' | "${hook}" | grep -q deny \
  || { echo "FAIL: list-form command not denied" >&2; fail=1; }
printf 'not json' | "${hook}" >/dev/null || { echo "FAIL: invalid input crashed" >&2; fail=1; }

[ "${fail}" -eq 0 ] && echo "guard-shell tests passed"
exit "${fail}"
