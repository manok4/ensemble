#!/usr/bin/env bash
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
. "$root/tests/lib/assert.sh"
TEST_NAME="project-aware receipt requirements"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work" || exit 1
git init -q -b main
git config user.name tester
git config user.email tester@example.test
build="$root/skills/en-build/scripts/ensemble-verification-receipt"
review="$root/skills/en-review/scripts/ensemble-verification-receipt"
ship="$root/skills/en-ship/scripts/ensemble-verification-receipt"
full=lint,typecheck,full_suite
target=lint,typecheck,targeted_tests
map_checks() {
  printf '%s\n' "- **Lint:** \`$1\`" "- **Typecheck:** \`$2\`" > AGENTS.md
  git add AGENTS.md
}
probe() {
  tool=$1; requested=$2; shift 2
  result=$("$tool" verify --requires "$requested" --json "$@" 2>/dev/null)
  rc=$?
  printf '%s %s' "$rc" "$(printf '%s' "$result" | jq -r .reason)"
}
map_checks lint '<unset>'
git commit -qm base
"$build" write --by en-build --check full_suite=passed --check lint=passed >/dev/null
for consumer in "$ship" "$review"; do
  assert_eq '0 ok' "$(probe "$consumer" "$full" --project-checks)" "reuse full verification without typecheck"
  assert_eq '1 check-not-recorded' "$(probe "$consumer" "$full")" "literal requirements stay strict"
done
map_checks lint typecheck
assert_eq '1 fingerprint-mismatch' "$(probe "$ship" "$full" --project-checks)" "new inputs require verification"
map_checks '<unset>' '<unset>'
"$review" write --by en-review --check targeted_tests=passed >/dev/null
assert_eq '1 check-not-recorded' "$(probe "$ship" "$full" --project-checks)" "targeted evidence cannot stand for full"
assert_eq '0 ok' "$(probe "$ship" "$target" --project-checks)" "targeted evidence still requires a real run"
"$ship" verify --requires lint --project-checks >/dev/null 2>&1
assert_exit_code 3 "$?" "cannot generalize the exception to arbitrary lists"
"$ship" verify --requires "$full" --qa-run live --project-checks >/dev/null 2>&1
assert_exit_code 3 "$?" "QA cannot opt into the ordinary exception"
map_checks '<unset>' typecheck
"$build" write --by en-build --check full_suite=passed >/dev/null
assert_eq '1 check-not-recorded' "$(probe "$review" "$full" --project-checks)" "configured typecheck is mandatory"
"$build" write --by en-build --check typecheck=passed >/dev/null
assert_eq '0 ok' "$(probe "$review" "$full" --project-checks)" "explicitly unset lint can be omitted"
map_checks lint typecheck
sed 's/`typecheck`/`<unset>`/' AGENTS.md > unstaged
mv unstaged AGENTS.md
"$build" write --by en-build --check full_suite=passed --check lint=passed >/dev/null
assert_eq '1 check-not-recorded' "$(probe "$ship" "$full" --project-checks)" "unstaged map cannot remove a required check"
for invalid in missing duplicate malformed near symlink untracked; do
  map_checks '<unset>' '<unset>'
  case $invalid in
    missing) printf '%s\n' '- **Lint:** `<unset>`' > AGENTS.md ;;
    duplicate) printf '%s\n' '- **Lint:** `lint`' >> AGENTS.md ;;
    malformed) printf '%s\n' '- **Lint:** `<unset>` trailing' '- **Typecheck:** `<unset>`' > AGENTS.md ;;
    near) map_checks '<UNSET>' '<unset>' ;;
    symlink) mv AGENTS.md other; ln -s other AGENTS.md ;;
    untracked) git rm -q --cached -f AGENTS.md ;;
  esac
  if [ "$invalid" != untracked ]; then git add AGENTS.md; fi
  "$build" write --by en-build --check full_suite=passed >/dev/null
  assert_eq '1 check-not-recorded' "$(probe "$ship" "$full" --project-checks)" "refuse $invalid project map"
  rm -f AGENTS.md
done
report
