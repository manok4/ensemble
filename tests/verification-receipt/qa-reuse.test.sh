#!/usr/bin/env bash
# Exercise both real receipt CLIs at the boundary between the two skill prompts.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
. "$ROOT/tests/lib/assert.sh"
TEST_NAME="immediate Build to QA"
B="$ROOT/skills/en-build/scripts/ensemble-verification-receipt"
Q="$ROOT/skills/en-qa/scripts/ensemble-verification-receipt"
assert_file_exists "$Q" "QA carries the verifier"
[ -x "$Q" ] || report
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/repo" && cd "$work/repo" || exit 1
git init -q
git config user.name tester
git config user.email tester@example.com
mkdir pkg
echo root > yarn.lock
echo nested > pkg/go.sum
echo 2 > quantity
echo 5 > price
echo 'total() { echo $(($(cat price) * $(cat quantity))); }' > cart.sh
cat > AGENTS.md <<'MAP'
- **Test:** `npm test && npm run test:integration`
- **Lint:** `git diff --check`
- **Typecheck:** `bash -n cart.sh`
MAP
git add .
git commit -qm base
base_sha=$(git rev-parse HEAD)
git update-ref refs/remotes/origin/main "$base_sha"
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
git commit -qm feature --allow-empty
export ENSEMBLE_QA_ENV_ID=pinned
requires=full_suite,unit,integration,lint,typecheck
checks=(--by en-build --base origin/main --check full_suite=passed --check unit=passed
        --check integration=passed --check lint=passed --check typecheck=passed
        --dep yarn.lock --dep pkg/go.sum)
checks_run() {
  echo lint >> "$work/log"
  git diff --check >/dev/null || return 1
  echo typecheck >> "$work/log"
  bash -n cart.sh || return 1
  echo unit >> "$work/log"
  ( . ./cart.sh && test "$(total)" = 10 ) || return 1
  echo integration >> "$work/log"
  test -s pkg/go.sum && test -s yarn.lock
}
build() {
  checks_run && "$B" write "${checks[@]}" >/dev/null || return 1
  git commit -qm trailers --allow-empty || return 1
  [ "${1:-}" = --orchestrated ] || return 0
  "$B" verify --requires "$requires" >/dev/null &&
    "$B" write "${checks[@]}" --qa-run build-1 >/dev/null
}
qa() {
  if [ -z "${1:-}" ] || ! "$Q" verify --qa-run "$1" --base origin/main \
       --requires "$requires" --json > "$work/verdict"; then
    checks_run || return 1
  fi
  # Phase 2 boundary. The live browser comparison uses conductor-ui-runs-qa.
  echo browser >> "$work/log"
}
events() { paste -sd, "$work/log"; }
fresh=lint,typecheck,unit,integration
build && qa
assert_eq "$fresh,$fresh,browser" "$(events)" "unorchestrated control runs checks twice"
: > "$work/log"
build --orchestrated && qa build-1
assert_eq "$fresh,browser" "$(events)" "eligible route runs checks once and reaches Phase 2"
assert_eq true "$(jq -r .valid "$work/verdict")" "the QA verifier hit"
fallback() {
  : > "$work/log"
  qa "${2:-}" || fail "$1 failed during fresh checks"
  assert_eq "$fresh,browser" "$(events)" "$1 reruns the entire phase"
}
fallback "no handoff even with proof"
fallback "different run" build-2
echo edit > extra
fallback "changed source" build-1
rm extra
echo new > pkg/bun.lock
fallback "source change adding a nested lock" build-1
rm pkg/bun.lock
mv pkg/go.sum "$work/saved"
# A deleted lock stops the integration suite, never reaching the browser.
: > "$work/log"
qa build-1
assert_exit_code 1 "$?" "deleted lock fails fresh integration"
assert_eq "$fresh" "$(events)" "deleted lock reruns all checks"
mv "$work/saved" pkg/go.sum
git update-ref refs/remotes/origin/main HEAD
fallback "moved base" build-1
git update-ref refs/remotes/origin/main "$base_sha"
"$Q" verify --qa-run build-1 --base origin/main --requires "$requires" >/dev/null
assert_exit_code 0 "$?" "restoring the original inputs restores the hit"
"$Q" verify --qa-run build-1 --base origin/main --requires full_suite,unit,lint,integration >/dev/null
assert_exit_code 1 "$?" "QA cannot omit a declared typecheck"
"$B" write --by en-review --check lint=passed >/dev/null
fallback "intervening review" build-1
"$B" write "${checks[@]}" --qa-run build-2 >/dev/null
assert_exit_code 0 "$?" "same environment and complete check set qualify"
# Deliberately omit a declared check from an otherwise successful Build write.
"$B" write --by en-build --qa-run build-2 --base origin/main --check full_suite=passed \
  --check unit=passed --check lint=passed --check integration=passed --dep yarn.lock --dep pkg/go.sum >/dev/null 2>&1
assert_exit_code 1 "$?" "Build cannot omit a declared typecheck"
printf '%s\n' '- **Test:** `test && test:integration`' '- **Lint:** `<unset>`' '- **Typecheck:** `<unset>`' > AGENTS.md
"$B" write "${checks[@]}" --qa-run build-2 >/dev/null
assert_exit_code 0 "$?" "valid suite names qualify with unset lint and typecheck"
for bad in test:unit test:lint test:full_suite 'test:integration && test:integration' 'custom test:db'; do
  printf '%s\n' "- **Test:** \`$bad\`" '- **Lint:** `<unset>`' '- **Typecheck:** `<unset>`' > AGENTS.md
  "$B" write "${checks[@]}" --qa-run build-2 >/dev/null 2>&1
  assert_exit_code 1 "$?" "ambiguous or reserved test name $bad"
done
git restore AGENTS.md
echo 'broken ' >> cart.sh
: > "$work/log"
qa build-1
assert_exit_code 1 "$?" "lint fails"
assert_eq lint "$(events)" "stops at lint"
report
