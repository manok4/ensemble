#!/usr/bin/env bash
# tests/lint/ensemble-unit-verify.test.sh
#
# The EN16 build committed three units with a red assertion, and its phase
# boundary missed two content-anchored tests for two hours. Both are the same
# defect: "run the tests covering this unit" was a judgment call, and a judgment
# call under context pressure is a coin flip.
#
# ensemble-test-select resolves the selection mechanically and names the tier
# that produced it; ensemble-unit-verify runs the checks, keeps the output on
# disk, and exits non-zero so the commit can be gated on it. What is guarded
# here is the behaviour a build depends on, not the formatting:
#
#   TIER ORDER          cheap-suite, then graph, then map, then sibling.
#   NEVER SILENTLY EMPTY  a selection that matched nothing exits 3, not 0.
#   THE GATE BITES      a failing check exits 1 and prints the failure.
#   FAIL-SOFT INPUTS    a repo with no AGENTS.md gets a tier that says so.
#
# Negative controls at authoring: making run_check ignore rc turned the gate
# assertion red; returning tier `sibling` for an empty selection turned the
# exit-3 assertion red; dropping the `{files}` guard turned the "skipped when
# nothing changed" assertion red.

set -u
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="ensemble-test-select and ensemble-unit-verify"

SEL="$REPO_ROOT/skills/en-build/scripts/ensemble-test-select"
VER="$REPO_ROOT/skills/en-build/scripts/ensemble-unit-verify"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT INT TERM HUP

# A throwaway project: a source file, its sibling test, a mapped test, and a
# test that anchors on nothing a path heuristic can reach.
P="$WORK/proj"
mkdir -p "$P/src" "$P/lib" "$P/spec"
(cd "$P" && git init -q && git config user.email t@e && git config user.name t)
: > "$P/src/thing.js"; : > "$P/src/thing.test.js"
: > "$P/lib/other.js";  : > "$P/spec/other.spec.js"
sel() { (cd "$P" && bash "$SEL" "$@"); }
val() { printf '%s\n' "$1" | sed -n "s/^$2='\(.*\)'$/\1/p"; }

agents() {  # write AGENTS.md from stdin
  cat > "$P/AGENTS.md"
}

# --- 1. no AGENTS.md at all: fail-soft, and it says which way -----------------
# A selection is only useful if something can run it, so a project that declares
# no test command gets a tier naming that, not a list of paths nobody will run.
out=$(sel --files src/thing.js)
assert_eq "none-declared" "$(val "$out" TEST_SELECT_TIER)" "with no AGENTS.md the tier says nothing is declared"
assert_contains "$(val "$out" TEST_SELECT_REASON)" "no-test-command" "the reason names the missing declaration"

# --- 2. the tier order -------------------------------------------------------
agents <<'MD'
## Project shape

- **Test:** `jest`
- **Lint:** `eslint .`
- **Typecheck:** `<unset>`
MD
out=$(sel --files src/thing.js)
assert_eq "sibling" "$(val "$out" TEST_SELECT_TIER)" "with only a Test command, the sibling heuristic runs"
assert_eq "src/thing.test.js" "$(val "$out" TEST_SELECT_PATHS)" "the sibling is the .test. neighbour"

agents <<'MD'
- **Test:** `jest`

```yaml
test_impact:
  lib/: spec/
```
MD
out=$(sel --files lib/other.js)
assert_eq "impact-map" "$(val "$out" TEST_SELECT_TIER)" "a prefix map beats the sibling heuristic"
assert_eq "spec/" "$(val "$out" TEST_SELECT_PATHS)" "the map's test prefix is the selection"

agents <<'MD'
- **Test:** `jest`

```yaml
test_changed_command: "jest --findRelatedTests"
test_impact:
  lib/: spec/
```
MD
out=$(sel --files lib/other.js)
assert_eq "graph" "$(val "$out" TEST_SELECT_TIER)" "a declared graph command wins over the map"
assert_eq "jest --findRelatedTests" "$(val "$out" TEST_SELECT_COMMAND)" "the graph command is passed through verbatim"

# --- 2b. {base} and {files} in the graph command (D130) ----------------------
# A command that hardcoded origin/main re-tested the whole branch at every unit
# gate. `{base}` is this selection's base: HEAD for a unit's uncommitted work,
# the range's base for a checkpoint or a ship.
agents <<'MD'
- **Test:** `vitest run`

```yaml
test_changed_command: "vitest run --changed {base} -- {files}"
```
MD
(cd "$P" && git add -A && git commit -qm base && git branch -q -f basebr && printf 'x\n' > lib/other.js && git commit -qam second && printf 'y\n' >> lib/other.js) >/dev/null
out=$(sel --working)
assert_eq "vitest run --changed HEAD -- 'lib/other.js'" "$(eval "$out"; printf '%s' "$TEST_SELECT_COMMAND")" "--working: {base} is HEAD and {files} the unit's changes"
assert_eq "HEAD" "$(val "$out" TEST_SELECT_BASE)" "--working reports HEAD as its base"
out=$(sel --range basebr..HEAD)
assert_eq "vitest run --changed basebr -- 'lib/other.js'" "$(eval "$out"; printf '%s' "$TEST_SELECT_COMMAND")" "--range a..b: {base} is a"
mb=$(cd "$P" && git merge-base basebr HEAD)
out=$(sel --range basebr...HEAD)
assert_eq "$mb" "$(val "$out" TEST_SELECT_BASE)" "--range a...b: {base} is their merge base"
out=$(sel --files lib/other.js)
assert_eq "empty" "$(val "$out" TEST_SELECT_TIER)" "--files has no base, so a {base} command reports empty rather than guess"
assert_contains "$(val "$out" TEST_SELECT_REASON)" "base-unresolved" "and says why"
out=$(sel --range 'basebr;rm..HEAD')
assert_eq "empty" "$(val "$out" TEST_SELECT_TIER)" "a base that is not a plain ref is refused, never pasted into a command"
agents <<'MD'
- **Test:** `true`

```yaml
test_changed_command: "sh ./envcheck.sh"
```
MD
printf 'printf "%%s|%%s" "$ENSEMBLE_TEST_BASE" "$ENSEMBLE_CHANGED_FILES" > env.out\n' > "$P/envcheck.sh"
(cd "$P" && git add AGENTS.md envcheck.sh && git commit -qm "env check" AGENTS.md envcheck.sh) >/dev/null
(cd "$P" && bash "$VER" --unit U9 --working --no-lint --no-typecheck --log-dir "$WORK/logs" >/dev/null)
assert_eq "HEAD|lib/other.js" "$(cat "$P/env.out" 2>/dev/null)" "unit-verify exports the selection's base and changed files to the check"
rm -f "$P/env.out"
# A changed path is an argument, never a command, in {files} and {tests}.
agents <<'MD'
- **Test:** `true`

```yaml
test_changed_command: "ls {files}"
lint_changed_command: "ls {files}"
```
MD
(cd "$P" && git add AGENTS.md && git commit -qm "ls check" AGENTS.md) >/dev/null
evil='x;touch PWNED;y.js'
: > "$P/$evil"
(cd "$P" && bash "$VER" --unit U8 --working --no-typecheck --log-dir "$WORK/logs" >/dev/null 2>&1)
[ -e "$P/PWNED" ] && fail "a changed file name is never run as a command" "PWNED was created" || pass "a changed file name is never run as a command"
rm -f "$P/$evil" "$P/PWNED"
(cd "$P" && git checkout -q -- lib/other.js)

# --- 3. the cheap-suite escape hatch, and that it is opt-in ------------------
# THE EN16 DEFECT. A test that greps a file's content is unreachable from the
# path that changed. A suite this cheap should just run.
agents <<'MD'
- **Test:** `jest`

```yaml
test_full_seconds: 90
test_changed_command: "jest --findRelatedTests"
```
MD
out=$(sel --files src/thing.js)
assert_eq "graph" "$(val "$out" TEST_SELECT_TIER)" "without the flag, a cheap suite changes nothing"
out=$(sel --files src/thing.js --prefer-full-when-cheap)
assert_eq "full-suite" "$(val "$out" TEST_SELECT_TIER)" "with the flag, a cheap suite beats every approximation"
assert_eq "jest" "$(val "$out" TEST_SELECT_COMMAND)" "the full-suite tier runs the project's Test command"
assert_contains "$(val "$out" TEST_SELECT_REASON)" "full-suite-cheap" "the reason names the rule that fired"
out=$(sel --files src/thing.js --prefer-full-when-cheap --cheap-seconds 30)
assert_eq "graph" "$(val "$out" TEST_SELECT_TIER)" "a suite over the threshold is not cheap"

# --- 4. an empty selection is reported as empty, never as a pass -------------
agents <<'MD'
- **Test:** `jest`
MD
: > "$P/src/unpaired.js"
out=$(sel --files src/unpaired.js)
assert_eq "empty" "$(val "$out" TEST_SELECT_TIER)" "a change with no matching test reports empty"

# --- 5. a changed test file always selects itself ----------------------------
out=$(sel --files src/thing.test.js)
assert_eq "src/thing.test.js" "$(val "$out" TEST_SELECT_PATHS)" "a changed test selects itself"

# --- 6. the 60% rule ---------------------------------------------------------
agents <<'MD'
- **Test:** `jest`

```yaml
test_impact:
  lib/: spec/
```
MD
(cd "$P" && git add -A >/dev/null 2>&1)
out=$(sel --files lib/other.js --max-fraction 10)
assert_eq "full-suite" "$(val "$out" TEST_SELECT_TIER)" "a selection past the fraction runs the suite instead"
assert_contains "$(val "$out" TEST_SELECT_REASON)" "of-suite" "the reason names the fraction rule"

# --- 7. unit-verify: the gate bites -----------------------------------------
agents <<'MD'
- **Test:** `false`
- **Lint:** `true`
MD
out=$( (cd "$P" && bash "$VER" --unit U9 --files src/thing.js) 2>&1 ); rc=$?
assert_exit_code 1 $rc "a failing check exits 1 so the commit can be gated on it"
assert_contains "$out" "FAIL" "the failing check is named"
assert_contains "$out" "last 40 lines" "the tail of the failure is printed"
assert_contains "$out" "log:" "the whole log stays on disk, not in the window"

agents <<'MD'
- **Test:** `true`
- **Lint:** `true`
MD
out=$( (cd "$P" && bash "$VER" --unit U9 --files src/thing.js) 2>&1 ); rc=$?
assert_exit_code 0 $rc "every check green exits 0"
assert_contains "$out" "lint: pass" "a passing check reports one line"
assert_not_contains "$out" "last 40 lines" "a green run prints no output tail"

# --- 8. an empty selection is exit 3, not a green light ----------------------
out=$( (cd "$P" && bash "$VER" --unit U9 --files src/unpaired.js) 2>&1 ); rc=$?
assert_exit_code 3 $rc "an empty selection exits 3 rather than passing"
assert_contains "$out" "not a pass" "it says why zero tests is not a pass"

# --- 9. nothing declared: exit 4, so the skill knows to verify by hand -------
agents <<'MD'
- **Test:** `<unset>`
- **Lint:** `<unset>`
- **Typecheck:** `<unset>`
MD
out=$( (cd "$P" && bash "$VER" --unit U9 --files src/thing.js) 2>&1 ); rc=$?
assert_exit_code 4 $rc "a project declaring no commands exits 4"
assert_contains "$out" "nothing verifiable" "it says nothing could be verified"

# --- 10. {files} substitution, and its empty guard --------------------------
agents <<'MD'
- **Test:** `true`
- **Lint:** `false`

```yaml
lint_changed_command: "test -f {files}"
```
MD
out=$( (cd "$P" && bash "$VER" --unit U9 --files src/thing.js) 2>&1 ); rc=$?
assert_exit_code 0 $rc "lint_changed_command wins over the whole-tree Lint command"
assert_contains "$out" "lint: pass" "the substituted command ran"

out=$( (cd "$P" && bash "$VER" --unit U9 --range HEAD..HEAD --no-tests) 2>&1 )
assert_contains "$out" "lint: skipped (nothing changed)" "a {files} command is skipped when nothing changed"

# --- 10b. {tests} and test_paths_command, for a runner that takes no paths ---
# ./tests/run.sh in this repo takes -k <pattern>; the default `<test command>
# <paths>` form hands it a flag it rejects, which is how this key was found.
agents <<'MD'
- **Test:** `jest`
- **Lint:** `true`

```yaml
test_paths_command: "test -f {tests}"
```
MD
out=$( (cd "$P" && bash "$VER" --unit U9 --files src/thing.js) 2>&1 ); rc=$?
assert_exit_code 0 $rc "test_paths_command runs in place of <test command> <paths>"
assert_contains "$out" "tests: pass" "the {tests} substitution ran the selected paths"
agents <<'MD'
- **Test:** `jest`
- **Lint:** `true`

```yaml
test_paths_command: "false {tests}"
```
MD
out=$( (cd "$P" && bash "$VER" --unit U9 --files src/thing.js) 2>&1 ); rc=$?
assert_exit_code 1 $rc "a failing test_paths_command still fails the gate"

# --- 11. usage errors are exit 2, and no flag hangs --------------------------
for args in "--unit" "--files" "--range"; do
  ( cd "$P" && timeout 5 bash "$VER" $args >/dev/null 2>&1 ); rc=$?
  assert_exit_code 2 $rc "'$args' with no value is a usage error, not a hang"
done
( cd "$P" && timeout 5 bash "$VER" >/dev/null 2>&1 ); rc=$?
assert_exit_code 2 $rc "no --unit is a usage error"

# --- the selection is recorded (EN17 U4) -------------------------------------
# The tier a run chose is the raw material for "did test selection narrow
# anything". It is recorded by the helper that decided it, so nothing has to
# remember; outside a run it records nothing at all, which is the property every
# assertion above depends on.
RM="$REPO_ROOT/skills/en-build/scripts/ensemble-run-metrics"
export ENSEMBLE_ANALYTICS_DIR="$WORK/analytics"
# These scenarios test how the helpers find the open run, so the scratch
# ledger tests/run.sh exports for every test would mask exactly that.
unset ENSEMBLE_RUN_LEDGER
ledger() { ( cd "$P" && bash "$RM" "$@" ); }

agents <<'A'
- **Test:** `npm test`
- **Test (changed):** `npm test -- {files}`
A
L=$(ledger start --skill en-build)
out=$(sel --working)
sels=$(grep -c '"kind":"select"' "$L" || true)
assert_eq "1" "$sels" "a selection inside a run records exactly one event"
ev=$(grep '"kind":"select"' "$L" | tail -1)
assert_eq "$(val "$out" TEST_SELECT_TIER)"  "$(printf '%s' "$ev" | jq -r '.tier')"  "the recorded tier is the tier it printed"
assert_eq "$(val "$out" TEST_SELECT_COUNT)" "$(printf '%s' "$ev" | jq -r '.count')" "and the recorded count matches"
assert_eq "$(val "$out" TEST_SELECT_REASON)" "$(printf '%s' "$ev" | jq -r '.reason')" "and the reason verbatim"

# Every tier, including the ones that select nothing: a tier that found no
# tests is exactly the case worth having on disk.
agents <<'A'
- **Test:** `npm test`
A
before=$(grep -c '"kind":"select"' "$L" || true)
sel --working >/dev/null
sel --files "$P/nothing-here.js" >/dev/null
after=$(grep -c '"kind":"select"' "$L" || true)
assert_eq "$((before + 2))" "$after" "an empty or fallback selection records too"

# The stdout contract is byte-identical with and without a run open. Anything
# that eval's this output would break otherwise, and ensemble-unit-verify does.
agents <<'A'
- **Test:** `npm test`
- **Test (changed):** `npm test -- {files}`
A
in_run=$(sel --working)
closed=$(grep -c '"kind":"select"' "$L" || true)
ledger finish "$L"
no_run=$(sel --working)
assert_eq "$in_run" "$no_run" "the stdout contract is identical whether or not a run is open"
assert_eq "$closed" "$(grep -c '"kind":"select"' "$L" || true)" \
  "a selection after the run closed records nothing"
# The run log is append-only, so its size measures history rather than state.
# The property is that nothing resolves to the closed run any more, which the
# assertion above already proves by recording nothing.
assert_eq "1" "$(grep -c "^-	" "$P/.git/ensemble/runs/active" || true)" \
  "and the run log records the close"

# A carrier missing the sibling helper degrades to silence, not an error.
LONE="$WORK/lone"
mkdir -p "$LONE"
cp "$SEL" "$LONE/ensemble-test-select"
out=$( cd "$P" && bash "$LONE/ensemble-test-select" --working 2>&1 )
rc=$?
assert_exit_code 0 $rc "a carrier without ensemble-run-metrics still exits 0"
assert_eq "$no_run" "$out" "and prints the same selection, with nothing on stderr"

# --- the verification is recorded (EN17 U5) ----------------------------------
# All four exit codes, not just success: a failing unit is exactly the run worth
# measuring. The emit must not change the status, which is what /en-build
# commits on, so every assertion here checks the code as well as the event.
V="$WORK/vproj"
mkdir -p "$V/src"
(cd "$V" && git init -q && git config user.email t@e && git config user.name t)
: > "$V/src/a.js"; : > "$V/src/a.test.js"
vled() { ( cd "$V" && bash "$RM" "$@" ); }
ver() { ( cd "$V" && timeout 20 bash "$VER" "$@" ); }
vagents() { cat > "$V/AGENTS.md"; }
vevents() { grep -c '"kind":"verify"' "$VL" || true; }
vlast() { grep '"kind":"verify"' "$VL" | tail -1; }

VL=$(vled start --skill en-build)

vagents <<'A'
- **Test:** `true`
- **Lint:** `sleep 1`
- **Typecheck:** `true`
A
ver --unit U1 --working >/dev/null 2>&1; rc=$?
assert_exit_code 0 $rc "a passing unit still exits 0"
assert_eq "1" "$(vevents)" "and records exactly one verify event"
e=$(vlast)
assert_eq "U1" "$(printf '%s' "$e" | jq -r '.unit')"   "the event names the unit"
assert_eq "0"  "$(printf '%s' "$e" | jq -r '.rc')"     "and carries the exit code it returned"
assert_eq "0"  "$(printf '%s' "$e" | jq -r '.failed')" "and no failures"
assert_eq "3"  "$(printf '%s' "$e" | jq -r '.checks|length')" "with one entry per check run"
assert_eq "true" "$(printf '%s' "$e" | jq -r '[.checks[].seconds] | all(. >= 0)')" \
  "each carrying the timing run_check already measured"
assert_eq "true" "$(printf '%s' "$e" | jq -r '.seconds >= 1')" "verification duration includes elapsed lint time"

# A failing check: the status must survive the emit.
vagents <<'A'
- **Test:** `false`
- **Lint:** `true`
A
ver --unit U2 --working >/dev/null 2>&1; rc=$?
assert_exit_code 1 $rc "a failing check still exits 1"
e=$(vlast)
assert_eq "1" "$(printf '%s' "$e" | jq -r '.rc')"     "the failure is recorded as rc 1"
assert_eq "1" "$(printf '%s' "$e" | jq -r '.failed')" "with the failure counted"
assert_eq "fail" "$(printf '%s' "$e" | jq -r '.checks[] | select(.label=="tests") | .status')" \
  "and the failing check named"

# Nothing verifiable.
vagents <<'A'
- **Test:** `true`
A
ver --unit U3 --working --no-lint --no-typecheck --no-tests >/dev/null 2>&1; rc=$?
assert_exit_code 4 $rc "nothing verifiable still exits 4"
assert_eq "4" "$(vlast | jq -r '.rc')" "and is recorded as rc 4"
assert_eq "0" "$(vlast | jq -r '.ran')" "with nothing run"

assert_eq "number" "$(vlast | jq -r '.seconds | type')" "verification records elapsed seconds even with no checks"

# The tier this unit recorded is the tier the selection recorded in the same run.
vagents <<'A'
- **Test:** `true`
- **Test (changed):** `true {files}`
A
ver --unit U5 --working >/dev/null 2>&1
assert_eq "$(grep '"kind":"select"' "$VL" | tail -1 | jq -r '.tier')" "$(vlast | jq -r '.tier')" \
  "the verify event and the select event agree on the tier"

# The empty tier: rc 3, which /en-build reads as "zero tests found is a finding
# about the project, not a pass". Deleting the empty-tier branch from _verify_rc
# recorded rc 0 while the script still exited 3, and nothing was asserting it,
# so the number in the rollup contradicted the gate the build committed on.
mkdir -p "$V/orphan"
: > "$V/orphan/lonely.js"
# Lint declared too, so something ran: with nothing at all to run the ladder
# returns 4 (nothing verifiable) before it reaches the empty-tier branch, and
# that ordering is the script's, faithfully mirrored.
vagents <<'A'
- **Test:** `true`
- **Lint:** `true`
A
ver --unit U4 --files orphan/lonely.js >/dev/null 2>&1; rc=$?
assert_exit_code 3 $rc "an empty selection still exits 3"
assert_eq "3"     "$(vlast | jq -r '.rc')"   "and is recorded as rc 3"
assert_eq "empty" "$(vlast | jq -r '.tier')" "with the tier that produced it"

# A usage error verified nothing, so it records nothing.
before=$(vevents)
ver >/dev/null 2>&1; rc=$?
assert_exit_code 2 $rc "a usage error still exits 2"
assert_eq "$before" "$(vevents)" "and records no event, because nothing was verified"

# Outside a run: identical codes on every terminal path, and no ledger.
vled finish "$VL"
vagents <<'A'
- **Test:** `false`
- **Lint:** `true`
A
ver --unit U6 --working >/dev/null 2>&1
assert_exit_code 1 $? "a failing unit outside a run still exits 1"
ver --unit U7 --working --no-lint --no-typecheck --no-tests >/dev/null 2>&1
assert_exit_code 4 $? "nothing verifiable outside a run still exits 4"
assert_eq "$before" "$(vevents)" "and neither recorded anything after the run closed"

report
