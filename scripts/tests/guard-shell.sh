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
  "FOO=1 git push origin x --force" "/usr/bin/git push origin x --force-if-includes" \
  "git -C repo push --force" "env -i git push --force" "env -u FOO git push --force" \
  "sudo git push --force" "bash -c 'git push origin x --force'" "zsh -lc 'git push -f'" \
  "git push --mirror origin" "git push --prune origin" \
  "cat <<EOF > f
text
EOF
git push --force"; do
  expect deny "${cmd}"
done
for cmd in "git push origin main" "git push -u origin feat/x" "git status --force" \
  "git fetch origin +refs/heads/*:refs/remotes/origin/*" "echo git push --force" "ls -f" \
  "git push origin feature-f" "git push --follow-tags origin x" "git push -o ci.skip origin x" \
  "bash -c 'git status'" "cat <<'EOF' > notes.md
git push origin main --force
EOF"; do
  expect allow "${cmd}"
done
printf '{"tool_input": {"command": ["git", "push", "origin", "x", "--force"]}}' | "${hook}" | grep -q deny \
  || { echo "FAIL: list-form command not denied" >&2; fail=1; }
for input in 'not json' '[]' '{"tool_input": "git push --force"}' '{"toolCall": {"args": {}}}'; do
  printf '%s' "${input}" | "${hook}" >/dev/null || { echo "FAIL: input crashed: ${input}" >&2; fail=1; }
done

decide_agy() {
  python3 -c 'import json,sys; print(json.dumps({"toolCall": {"name": "run_command", "args": {"CommandLine": sys.argv[1]}}}))' "$1" \
    | "${hook}" \
    | python3 -c 'import json,sys; t=sys.stdin.read(); print(json.loads(t)["decision"] if t else "empty")'
}

expect_agy() {
  local want="$1" cmd="$2" got
  got="$(decide_agy "${cmd}")"
  [ "${got}" = "${want}" ] || { printf 'FAIL (antigravity): %q -> %s, want %s\n' "${cmd}" "${got}" "${want}" >&2; fail=1; }
}

for cmd in "git push --force" "git push origin main --force" "git push origin +main" \
  "sudo git push --force" "bash -c 'git push -f'" "git push --mirror origin" \
  "git push --prune origin" "timeout 10 git push --force" "nice git push --force" \
  "stdbuf -oL git push --force" "terraform destroy -auto-approve" \
  "terraform -chdir=prod destroy -auto-approve" "npm publish" \
  "npm --prefix pkg publish" "pnpm -C pkg publish" "pnpm publish --access public" \
  "yarn --cwd pkg publish" "yarn publish"; do
  expect_agy deny "${cmd}"
done

for cmd in "git reset --hard HEAD~1" "git -C repo reset --hard HEAD~1" \
  "git clean -fd" "git -C repo clean -fdx" "rm -rf /tmp/x" "rm -Rf /tmp/x" \
  "rm --recursive /tmp/x" "rm -f foo" "env rm -rf /tmp/x" "sudo ls" \
  "sudo bash script.sh" "sudo sh -s" \
  "kubectl get pods" "terraform apply" "terraform -chdir=prod apply" \
  "aws s3 ls" "gcloud auth list" "ssh prod" "psql mydb" "mysql mydb"; do
  expect_agy ask "${cmd}"
done

for cmd in "git status" "git push origin main" "rm foo.txt" "ls -la" \
  "cat <<'EOF' > notes.md
git push --force
terraform destroy
EOF"; do
  expect_agy allow "${cmd}"
done

[ "${fail}" -eq 0 ] && echo "guard-shell tests passed"
exit "${fail}"
