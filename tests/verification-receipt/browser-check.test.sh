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
  local reason=$1
  shift
  if "$@" >out 2>err; then echo "unexpected success: $*"; exit 1; fi
  if ! grep -Fq "browser-check: $reason" err; then
    echo "expected refusal for $reason, got $(cat err)"
    exit 1
  fi
}
isolated='{"reason":"log sink","required":{}}'
printf '### U1. Cart\n- **Approach:** Recalculate\n  - Browser B1: Cart shows 13\n' >plan.md
cat >prose.md <<'PLAN'
- Browser support includes keyboard navigation.
### U1. Total
- **Approach:** Preserve the existing calculation.
  ```python
  # Browser calculation
  - Browser B9: example, not a check
  ```
  - Browser B1: Cart shows 13
PLAN
git switch -qc prose
check record --plan prose.md <<<"$isolated" | jq -e '.required == {"B1":"Cart shows 13"}' >/dev/null
git switch -q "$branch"
ln -s plan.md linked.md
reject 'linked or missing plan' check record --plan linked.md <<<"$isolated"
check record --plan plan.md <<<'{"reason":"cart","required":{"B2":"Reload shows 13"}}'
check record <<<"$isolated" | jq -e '.required == {"B1":"Cart shows 13","B2":"Reload shows 13"}' >/dev/null
check show >/dev/null
cp plan.md good
echo '  - Browser B1: duplicate' >>plan.md
reject 'duplicate scenario' check show
reject 'duplicate scenario' check record --plan plan.md <<<"$isolated"
{ cat good; echo '  - Browser none: logging'; } >plan.md
reject 'mixed Browser markers' check record --plan plan.md <<<"$isolated"
for line in ' - Browser B3: bad indent' '  - Browser B0: zero' '  - Browser B4:  '; do
  { cat good; echo "$line"; } >plan.md
  reject 'invalid Browser marker' check record --plan plan.md <<<"$isolated"
done
cp good plan.md
reject 'conflicting scenario' check record <<<'{"reason":"cart","required":{"B1":"changed"}}'
reject 'duplicate JSON key' check record <<<'{"reason":"x","required":{"B3":"a","B3":"b"}}'
reject 'explain the consumer trace' check record <<<'{"reason":"  ","required":{}}'
echo edit >app
git add app
reject 'changed tree' check show
check record <<<"$isolated" >/dev/null
git commit -qm app
check show >/dev/null
reject 'base changed' "$tool" show --base HEAD
echo changed >app
reject 'unstaged tracked edits' check show
git restore app
git switch -qc logger
reject 'missing assessment' check show
echo '### U1. Legacy' >legacy
check record --plan legacy <<<"$isolated" | jq -e '.required == {}' >/dev/null
git switch --detach -q
reject 'detached HEAD' check record <<<"$isolated"
git switch -q "$branch"
for skill in build fix conductor qa ship resolve-pr; do
  test -x "$root/skills/en-$skill/scripts/ensemble-browser-check"
  test -s "$root/skills/en-$skill/references/browser-check.md"
done
reject 'run browser QA first' check verify
check begin >/dev/null
stamp=$(date -u +%Y%m%dT%H%M%SZ)
dir=".test-output/qa/$stamp"
mkdir -p "$dir"
page="$dir/index.html"
ledger="$dir/flows.json"
sleep 0.03
echo '<p>Cart</p>' >"$page"
jq -n --arg id "$stamp" '{run_id:$id,flows:[
  {id:"B1",expected:"Cart shows 13",observed:"13",expected_value:"13",outcome:"Pass"},
  {id:"B2",expected:"Reload shows 13",observed:"13 after refresh",comparison:"total persisted",outcome:"Pass"},
  {id:"F1",outcome:"Pass"}]}' > valid
while IFS='|' read -r reason filter; do
  jq "$filter" valid > "$ledger"
  reject "$reason" check pass --page "$page"
  reject 'run browser QA first' check verify
done <<'CASES'
missing required scenario|del(.flows[1])
missing required scenario|.flows[1].id="F4"
incomplete flow|.flows[2].outcome="Skip"
incomplete flow|.flows[0].outcome="Fail"
missing observation|.flows[0].expected="changed"
missing observation|.flows[0].observed=" "
value mismatch|.flows[0].observed="8"
explain the comparison|del(.flows[1].comparison)
missing observation|del(.flows[1].observed)
invalid flow ID|.flows += .flows
invalid ledger|.run_id="old"
CASES
rm "$ledger"
ln -s "$PWD/valid" "$ledger"
reject 'linked or missing QA file' check pass --page "$page"
rm "$ledger"
cp valid "$ledger"
touch -t 200101010101 "$ledger"
reject 'empty or stale QA file' check pass --page "$page"
touch "$ledger"
check pass --page "$page" >/dev/null
check verify --page "$page" >/dev/null
reject 'no pending QA attempt' check pass --page "$page"
check verify --freeze >/dev/null
check verify --push >/dev/null
jq 'del(.flows[1])' valid > "$ledger"
reject 'missing required scenario' check verify
reject 'missing required scenario' check verify --push
cp valid "$ledger"
cp "$page" original
echo altered > "$page"
reject 'QA evidence changed' check verify --push
cp original "$page"
check verify >/dev/null
reject 'cannot skip required QA' check verify --isolated
check begin >/dev/null
reject 'run browser QA first' check verify
touch "$page" "$ledger"
reject 'reuse of QA directory' check pass --page "$page"

git switch -qc learn
mkdir -p docs/plans/{active,completed} docs/learnings
cp good docs/plans/active/EN01.md
git add docs
check record --plan docs/plans/active/EN01.md <<<"$isolated" >/dev/null
git mv docs/plans/{active,completed}/EN01.md
echo lesson >docs/learnings/example.md
git add docs
git commit -qm learn
reject 'changed tree' check verify
check record --plan docs/plans/completed/EN01.md <<<"$isolated" | jq -e '.required.B1 == "Cart shows 13"' >/dev/null
reject 'run browser QA first' check verify
reject 'supply --base' "$tool" show
git update-ref refs/remotes/origin/main "$base"
git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
"$tool" show >/dev/null

git switch -qc lifecycle
plan=docs/plans/active/EN01-x.md
doneplan=docs/plans/completed/EN01-x.md
mkdir -p docs/plans/{active,completed}
printf '%s\n' '---' 'status: open' 'location: active' 'shipped:' '---' 'body' >"$plan"
git add docs
check record --plan "$plan" <<<"$isolated" >/dev/null
check verify --isolated >/dev/null
reject 'no pending QA attempt' check pass --page "$page"
git mv "$plan" "$doneplan"
sed -e 's/: open/: completed/' -e 's/: active/: completed/' -e 's/shipped:/shipped: 2026-12-13/' "$doneplan" >new
cp new "$doneplan"
echo unexpected >>"$doneplan"
git add docs
reject 'unexpected plan edits' check verify --freeze
sed 's/2026-12-13/2026-02-30/' new >"$doneplan"
git add docs
reject 'invalid shipment date' check verify --freeze
cp new "$doneplan"
git add docs
check verify --freeze >/dev/null
git commit -qm lifecycle
check verify --push >/dev/null
echo changed >app
git add app
reject 'push is not the frozen tree' check verify --push
git commit -qm drift
reject 'push is not the frozen tree' check verify --push
check record --plan "$doneplan" <<<"$isolated" | jq -e --arg plan "$doneplan" '.plan == $plan' >/dev/null
check verify --freeze >/dev/null
check verify --push >/dev/null
)
assert_exit_code 0 "$?" "$TEST_NAME"
report
