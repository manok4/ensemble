#!/usr/bin/env bash
# Tests for `suite-failed` and `carry` in ensemble-verification-receipt (D158).
#
# A full suite that ran to the end and failed proves every file that passed. When
# the fix changes only leaf test files, `carry` reruns those files itself and
# records full_suite. Everything here that is not a clean carry must refuse with a
# named reason and leave no receipt. Every fixture is a scratch repo.

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="verification receipt carry"

R="$REPO_ROOT/skills/en-ship/scripts/ensemble-verification-receipt"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# A repo on branch `work`: a.test.sh fails and b.test.sh passes against app.sh.
new_repo() {  # $1=name; leaves the shell inside it
  D="$WORK/$1"; mkdir -p "$D/tests/fixtures" && cd "$D" || exit 1
  {
    git init -q -b main . && git config user.email t@example.com && git config user.name tester
    echo 'echo 1' > app.sh
    echo '[ "$(sh app.sh)" = 2 ]' > a.test.sh
    echo '[ "$(sh app.sh)" = 1 ]' > b.test.sh
    echo 'x' > tests/helper.sh; echo 'x' > tests/fixtures/one.test.sh; echo 'x' > conftest.py
    echo 'v1' > pkg.lock; echo '.env' > .gitignore; echo 'v1' > .env
    git add -A && git commit -qm init && git update-ref refs/remotes/origin/main HEAD && git checkout -qb work
  } >/dev/null 2>&1
}
failed() { "$R" suite-failed --base origin/main --dep pkg.lock --dep .env --test a.test.sh "$@"; }
fix_a() { echo '[ "$(sh app.sh)" = 1 ]' > a.test.sh; }
json() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(json.dumps(eval(sys.argv[2],{"d":d}),sort_keys=True))' "$@"; }
RECEIPT=.git/ensemble/receipt.json
RECORD=.git/ensemble/failed-suite.json

refuses() {  # $1=name  $2=reason  $3...=command after --
  local name=$1 want=$2 out rc; shift 2
  out=$("$R" carry -- "$@" 2>&1); rc=$?
  assert_exit_code 1 "$rc" "$name: carry exits 1"
  assert_contains "$out" "carry refused: $want" "$name: the reason is named"
  assert_file_missing "$RECEIPT" "$name: no receipt is written"
}

# --- a successful carry ------------------------------------------------------
new_repo happy
out=$(failed 2>&1); assert_exit_code 0 $? "suite-failed records the run"
assert_contains "$out" "a.test.sh" "and names the failing file"
assert_file_missing "$RECEIPT" "a failed suite writes no receipt"
suite_tree=$(git rev-parse 'HEAD^{tree}')
assert_eq "\"$suite_tree\"" "$(json "$RECORD" 'd["tree"]')" "the record names the tree the suite ran on"
fix_a
out=$("$R" carry -- sh a.test.sh 2>&1); assert_exit_code 0 $? "a fix to the failing test alone carries"
assert_eq '{"full_suite": "passed"}' "$(json "$RECEIPT" 'd["checks"]')" "only full_suite is carried, never lint or typecheck"
assert_eq "[\"$suite_tree\", [\"a.test.sh\"]]" "$(json "$RECEIPT" '[d["carried"]["suite_tree"], d["carried"]["files"]]')" "the receipt says what the suite ran on and what was rerun"
assert_eq '["sh a.test.sh"]' "$(json "$RECEIPT" 'd["carried"]["commands"]')" "and keeps the command for review"
"$R" verify --requires full_suite,lint >/dev/null 2>&1; assert_exit_code 1 $? "lint still has to run on the final tree"
"$R" write --check lint=passed --base origin/main --by en-build >/dev/null
assert_eq '["a.test.sh"]' "$(json "$RECEIPT" 'd["carried"]["files"]')" "a later write on the same tree keeps the carried block"
git add -A && git commit -qm "test: fix a"
out=$("$R" verify --requires full_suite,lint --json); assert_exit_code 0 $? "verify accepts the carried receipt after the fix is committed"
assert_eq "$suite_tree a.test.sh" "$(printf '%s' "$out" | jq -r '"\(.carried.suite_tree) \(.carried.files[0])"')" "verify --json shows carried"
out=$("$R" show); assert_contains "$out" "carried" "show has a carried line"
assert_contains "$out" "a.test.sh" "show names the rerun file"
echo 'echo 1 # more' > app.sh
"$R" write --check lint=passed --by later >/dev/null
assert_eq '[false, {"lint": "passed"}]' "$(json "$RECEIPT" '["carried" in d, d["checks"]]')" "an edited tree drops the carried result"

new_repo plain
"$R" write --check full_suite=passed --by en-build >/dev/null
assert_not_contains "$("$R" show; "$R" verify --json)" "carried" "an ordinary receipt never mentions carried"

new_repo inherited
CARRIED='{"files":[]}' WRITTEN_AT=2020-01-01T00:00:00Z "$R" write --check lint=passed --by en-build >/dev/null
assert_eq '[false, false]' "$(json "$RECEIPT" '["carried" in d, d["written_at"].startswith("2020")]')" "write takes neither value from the caller's environment"

# --- the original written_at is kept -----------------------------------------
new_repo clock
failed >/dev/null; fix_a
old=$(python3 -c 'import time; print(time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time()-7200)))')
jq --arg t "$old" '.recorded_at=$t' "$RECORD" > r && mv r "$RECORD"
"$R" write --check lint=passed --by en-build >/dev/null
"$R" carry -- sh a.test.sh >/dev/null 2>&1; assert_exit_code 0 $? "a two-hour-old suite carries"
assert_eq "\"$old\"" "$(json "$RECEIPT" 'd["written_at"]')" "the receipt keeps the suite's time, even beside a newer check"
"$R" write --check typecheck=passed --by en-build >/dev/null
assert_eq "\"$old\"" "$(json "$RECEIPT" 'd["written_at"]')" "a later check does not renew it"
"$R" verify --requires full_suite --ttl 60 >/dev/null; assert_exit_code 1 $? "so it expires with the suite"

# --- more than one changed file, and two runners -------------------------------
new_repo both
failed >/dev/null; fix_a; echo '[ -n "$(sh app.sh)" ]' > b.test.sh; echo 'true' > new.spec.sh
"$R" carry -- env sh -eu a.test.sh b.test.sh new.spec.sh >/dev/null 2>&1; assert_exit_code 0 $? "one command may cover every changed test"
assert_eq '["a.test.sh", "b.test.sh", "new.spec.sh"]' "$(json "$RECEIPT" 'd["carried"]["files"]')" "a passing test that changed and a new one are rerun too"

new_repo runners
failed >/dev/null; fix_a; echo '[ -n "$(sh app.sh)" ]' > b.test.sh
refuses "one of two runners" "files-remaining: b.test.sh" sh a.test.sh
"$R" carry -- bash b.test.sh >/dev/null 2>&1; assert_exit_code 0 $? "the second runner completes the carry"
assert_eq '[["a.test.sh", "b.test.sh"], ["sh a.test.sh", "bash b.test.sh"]]' "$(json "$RECEIPT" '[d["carried"]["files"], d["carried"]["commands"]]')" "both runs are recorded"

new_repo runners-moved
failed >/dev/null; fix_a; echo '[ -n "$(sh app.sh)" ]' > b.test.sh
"$R" carry -- sh a.test.sh >/dev/null 2>&1
echo '[ -n "$(sh app.sh)" ] # again' > b.test.sh
refuses "an edit between runners" "files-remaining: a.test.sh" sh b.test.sh

new_repo runners-flaky
failed >/dev/null; echo '[ "$(sh app.sh)" = 1 ] && [ ! -e .git/broken ]' > a.test.sh; echo '[ -n "$(sh app.sh)" ]' > b.test.sh
"$R" carry -- sh a.test.sh >/dev/null 2>&1
touch .git/broken; "$R" carry -- sh a.test.sh >/dev/null 2>&1; rm .git/broken
refuses "a file that passed, then failed, on one tree" "files-remaining: a.test.sh" sh b.test.sh

# --- a package directory names its files its own way ---------------------------
new_repo monorepo
mkdir -p web && echo 'false' > web/c.test.sh && git add -A && git commit -qm web
"$R" suite-failed --base origin/main --dep pkg.lock --test web/c.test.sh >/dev/null; echo true > web/c.test.sh
(cd web && "$R" carry -- sh ./c.test.sh) >/dev/null 2>&1; assert_exit_code 0 $? "carry runs from a package directory"
"$R" verify --requires full_suite >/dev/null; assert_exit_code 0 $? "and the receipt verifies from the root"

# --- the rerun fails, or changes the tree -----------------------------------------
new_repo still-red
failed >/dev/null; echo '[ "$(sh app.sh)" = 3 ]' > a.test.sh
refuses "a rerun that fails" "rerun-failed" sh a.test.sh
refuses "a command that never ran" "rerun-failed" nosuchcommand-xyz a.test.sh
fix_a; "$R" carry -- sh a.test.sh >/dev/null 2>&1; assert_exit_code 0 $? "a second attempt at the test may still carry"

new_repo writes
failed >/dev/null; echo 'echo 3 > app.sh' > a.test.sh
refuses "a test run that edits the tree" "tree-changed" sh a.test.sh

# --- the record -------------------------------------------------------------------
new_repo no-record
fix_a; refuses "no failed suite" "no-failed-suite" sh a.test.sh

new_repo expired
failed >/dev/null; fix_a
jq '.recorded_at="2020-01-01T00:00:00Z"' "$RECORD" > r && mv r "$RECORD"
refuses "an old record" "expired" sh a.test.sh

new_repo malformed
failed >/dev/null; fix_a; cp "$RECORD" "$WORK/good.json"
while IFS= read -r filter; do
  jq "$filter" "$WORK/good.json" > "$RECORD"
  refuses "record $filter" "malformed" sh a.test.sh
done <<'CASES'
.schema=2
del(.tree)
.tree="0000000000000000000000000000000000000000"
.failing=[]
.failing="a.test.sh"
.recorded_at="soon"
.recorded_at="2999-01-01T00:00:00Z"
del(.base_sha)
.dependency_hashes=null
.reruns=3
[]
CASES
echo '{not json' > "$RECORD"; refuses "a record that does not parse" "malformed" sh a.test.sh

new_repo moved-repo
failed >/dev/null; fix_a; jq '.repo_path="/elsewhere"' "$RECORD" > r && mv r "$RECORD"
refuses "a record from another checkout" "wrong-repo" sh a.test.sh

# --- anything that is not a leaf test file ---------------------------------------------
new_repo nonleaf
mkdir -p tests/__snapshots__ tests/helpers
for f in tests/__snapshots__/c.test.sh tests/helpers/d.test.sh a.test.ts.snap api.spec.json jest.test.config.js \
         test_helpers.py helpers_test.go; do echo one > "$f"; done
ln -s app.sh link.test.sh
git add -A; git commit -qm more; failed >/dev/null; fix_a; git add -A; git commit -qm "fix a"
while IFS= read -r f; do
  echo two >> "$f"
  refuses "a changed $f" "not-a-leaf-test: $f" sh a.test.sh "$f"
  git checkout -q -- "$f"
done <<'CASES'
app.sh
conftest.py
tests/helper.sh
tests/fixtures/one.test.sh
tests/helpers/d.test.sh
tests/__snapshots__/c.test.sh
a.test.ts.snap
api.spec.json
jest.test.config.js
test_helpers.py
helpers_test.go
.gitignore
CASES
ln -sf b.test.sh link.test.sh; refuses "a changed symlink" "not-a-leaf-test: link.test.sh" sh a.test.sh link.test.sh
git checkout -q -- link.test.sh
echo new > app2.sh; refuses "a new source file" "not-a-leaf-test: app2.sh" sh a.test.sh; rm app2.sh
rm app.sh; refuses "a deleted source file" "not-a-leaf-test: app.sh" sh b.test.sh; git checkout -q -- app.sh
"$R" carry -- sh a.test.sh >/dev/null 2>&1; assert_exit_code 0 $? "the same tree without those edits carries"

new_repo names
for f in x.test.ts x.spec.jsx x_test.py test_x.py x_test.rb; do echo one > "$f"; done
git add -A; git commit -qm more; failed >/dev/null; fix_a
for f in x.test.ts x.spec.jsx x_test.py test_x.py x_test.rb; do echo : > "$f"; done
"$R" carry -- sh -eu a.test.sh x.test.ts x.spec.jsx x_test.py test_x.py x_test.rb >/dev/null 2>&1
assert_exit_code 0 $? "every leaf name in the rule is accepted"

# --- removed, renamed and unchanged tests -----------------------------------------------
new_repo deleted
failed >/dev/null; fix_a; rm b.test.sh
refuses "a deleted test" "test-removed: b.test.sh" sh a.test.sh

new_repo renamed
failed >/dev/null; git mv a.test.sh z.test.sh
refuses "a renamed test" "test-removed: a.test.sh" sh z.test.sh

new_repo flaky
failed >/dev/null; echo '[ -n "$(sh app.sh)" ]' > b.test.sh
refuses "a failing test nobody changed" "failing-test-unchanged: a.test.sh" sh a.test.sh b.test.sh
git checkout -q -- b.test.sh; refuses "a plain second try" "failing-test-unchanged: a.test.sh" sh a.test.sh
chmod +x a.test.sh; refuses "a mode change alone" "failing-test-unchanged: a.test.sh" sh a.test.sh

# --- the base, the dependencies and submodules ----------------------------------------------
new_repo base
failed >/dev/null; fix_a
git update-ref refs/remotes/origin/main "$(git commit-tree -m moved 'HEAD^{tree}')"
refuses "a moved base" "base-moved" sh a.test.sh

new_repo dep
failed >/dev/null; fix_a; echo v2 > .env
refuses "a changed ignored dependency" "dependency-changed: .env" sh a.test.sh
rm .env; refuses "a removed dependency" "dependency-changed: .env" sh a.test.sh
echo v1 > .env; echo v2 > pkg.lock; refuses "a changed lockfile" "dependency-changed: pkg.lock" sh a.test.sh

new_repo submodule
git init -q sub && git -C sub -c user.email=t@example.com -c user.name=t commit -q --allow-empty -m sub
git add sub 2>/dev/null; git commit -qm "add sub"; failed >/dev/null; fix_a
refuses "a repo with a submodule" "submodules" sh a.test.sh

# --- the command -------------------------------------------------------------------------------
new_repo commands
failed >/dev/null; fix_a
refuses "a command naming no changed test" "test-not-named" sh b.test.sh
refuses "one test inside the file" "test-not-named" sh a.test.sh::one
for bad in "true a.test.sh" "false a.test.sh" ": a.test.sh" "sh -c true a.test.sh" "env bash -lc true a.test.sh" \
           "echo a.test.sh" "cat a.test.sh" "bash -n a.test.sh"; do
  # shellcheck disable=SC2086
  refuses "'$bad'" "not-a-test-command" $bad
done
for bad in "pytest -k one a.test.sh" "vitest -t one a.test.sh" "playwright -g one a.test.sh" \
           "jest --testNamePattern=one a.test.sh" "mocha --grep one a.test.sh"; do
  # shellcheck disable=SC2086
  refuses "'$bad'" "not-a-test-command" $bad
done
"$R" carry sh a.test.sh >/dev/null 2>&1; assert_exit_code 3 $? "a command without -- is a usage error"
"$R" carry -- >/dev/null 2>&1; assert_exit_code 3 $? "no command is a usage error"

# --- suite-failed usage -----------------------------------------------------------------------------
new_repo usage
for args in "--test a.test.sh" "--base origin/main" "--base nope --test a.test.sh" \
            "--base origin/main --test missing.test.sh" "--base origin/main --test .env" "--base origin/main --bogus"; do
  # shellcheck disable=SC2086
  "$R" suite-failed $args >/dev/null 2>&1; assert_exit_code 3 $? "suite-failed $args is a usage error"
done
assert_file_missing "$RECORD" "a usage error records nothing"
"$R" suite-failed --base origin/main --test ./a.test.sh --test b.test.sh >/dev/null
assert_eq '["a.test.sh", "b.test.sh"]' "$(json "$RECORD" 'd["failing"]')" "paths are stored from the repo root"
"$R" suite-failed --base origin/main --test b.test.sh >/dev/null
assert_eq '["b.test.sh"]' "$(json "$RECORD" 'd["failing"]')" "a later failed suite replaces the record"

cd "$REPO_ROOT" || exit 1
report
