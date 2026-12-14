#!/usr/bin/env bash
set -u
. "$(cd "$(dirname "$0")/../.." && pwd)/tests/lib/assert.sh"
TEST_NAME="browser assessment and proof"
(
set -eo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
tool="$root/skills/en-build/scripts/ensemble-browser-check"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
git config user.name tester
git config user.email qa@example.invalid
git commit -qm base --allow-empty
base=$(git rev-parse HEAD)
branch=$(git branch --show-current)
check() { "$tool" "$1" --base "$base" "${@:2}"; }
reject() {
  if "$@" >out 2>err; then echo "unexpected success: $*"; exit 1; fi
  test -s err
}
isolated='{"reason":"log sink","required":{}}'
printf '### U1. Cart\n- **Approach:** Recalculate\n  - Browser B1: Cart shows 13\n' >plan.md
check record --plan plan.md <<<'{"reason":"cart","required":{"B2":"Reload shows 13"}}'
check record <<<"$isolated" | jq -e '.required == {"B1":"Cart shows 13","B2":"Reload shows 13"}' >/dev/null
check show >/dev/null
cp plan.md good
echo '  - Browser B1: duplicate' >>plan.md
reject check show
reject check record --plan plan.md <<<"$isolated"
for line in '  - Browser none: logging' ' - Browser B3: bad indent' '  - Browser B0: zero' '  - Browser B4:  '; do
  { cat good; echo "$line"; } >plan.md
  reject check record --plan plan.md <<<"$isolated"
done
cp good plan.md
reject check record <<<'{"reason":"cart","required":{"B1":"changed"}}'
reject check record <<<'{"reason":"x","required":{"B3":"a","B3":"b"}}'
reject check record <<<'{"reason":"  ","required":{}}'
echo edit >app
git add app
reject check show
check record <<<"$isolated" >/dev/null
git commit -qm app
check show >/dev/null
reject "$tool" show --base HEAD
echo changed >app
reject check show
git restore app
git switch -qc logger
reject check show
echo '### U1. Legacy' >legacy
check record --plan legacy <<<"$isolated" | jq -e '.required == {}' >/dev/null
git switch --detach -q
reject check record <<<"$isolated"
git switch -q "$branch"
)
assert_exit_code 0 "$?" "$TEST_NAME"
report
