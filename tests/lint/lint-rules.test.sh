#!/usr/bin/env bash
# Per-rule lint tests. Each rule has at least one fixture that should fire it.
# We test rules NOT already covered by tests/golden/frontmatter/ to keep the
# suite minimally redundant.

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="lint rules"

LINT="$REPO_ROOT/skills/en-setup/references/templates/ensemble-lint"

# Setup: tempdir mirroring repo layout
TMP=$(mktemp -d)
trap "rm -rf '$TMP'" EXIT

setup_minimum() {
  rm -rf "$TMP"/*
  mkdir -p "$TMP/docs/plans/active" "$TMP/docs/plans/completed" "$TMP/docs/learnings/sources" "$TMP/docs/generated" "$TMP/docs/designs"
  cat > "$TMP/docs/generated/plan-index.md" <<EOF
---
type: learning-index
generated: true
generator: en-learn
updated: 2026-04-29
total_entries: 0
---
EOF
  cat > "$TMP/docs/generated/learning-index.md" <<EOF
---
type: learning-index
generated: true
generator: en-learn
updated: 2026-04-29
total_entries: 0
---
EOF
  cat > "$TMP/docs/foundation.md" <<EOF
---
project: Test
type: foundation
status: draft
created: 2026-04-29
updated: 2026-04-29
owner: Test
depth: standard
---

# Test foundation

## 5. Functional Requirements

### R1. First requirement

### R2. Second requirement
EOF
}

run_lint() {
  pushd "$TMP" >/dev/null
  local output rc
  output=$("$LINT" --scope docs/ 2>&1)
  rc=$?
  popd >/dev/null
  echo "$output|||$rc"
}

FIRED="" # every rule a case below saw the lint emit
assert_rule_fires() {
  local rule="$1"
  local label="$2"
  local result
  result=$(run_lint)
  local output="${result%%|||*}"
  local rc="${result##*|||}"

  if [ "$rc" -ne 0 ] && echo "$output" | grep -qF "$rule"; then
    FIRED="$FIRED $rule"
    pass "$label fires $rule"
  else
    fail "$label should fire $rule" "rc=$rc, output: $(echo "$output" | head -5)"
  fi
}

# --- path.absolute ---
setup_minimum
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Path absolute test
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

This plan references /Users/somebody/code/foo.ts (an absolute path) outside backticks.
EOF
assert_rule_fires "path.absolute" "absolute path outside backticks"

# Path absolute INSIDE backticks should NOT fire (regression test for our backtick fix)
setup_minimum
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Backtick path test
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

This plan references \`/Users/somebody/code/foo.ts\` inside backticks; should NOT trigger path.absolute.
EOF
result=$(run_lint)
output="${result%%|||*}"
rc="${result##*|||}"
if [ "$rc" -eq 0 ] || ! echo "$output" | grep -qF "path.absolute"; then
  pass "absolute path inside backticks does NOT fire path.absolute"
else
  fail "absolute path inside backticks should not fire" "$(echo "$output" | grep path.absolute)"
fi

# --- cross-link.broken-r ---
setup_minimum
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Broken R-ID test
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

Cites R99 which doesn't exist in foundation.md.
EOF
assert_rule_fires "cross-link.broken-r" "missing R-ID"
# A single-file scope must fire the same cross-link finding as the directory
# scope. /en-plan's finalize loop lints the plan file alone between passes
# (EN16 U10); if someone later gates check_cross_links on `docs/` the way the
# collision and index checks are, that loop would report clean on a broken
# citation and the defect would surface only at promotion.
single=$(cd "$TMP" && "$LINT" --scope docs/plans/active/FR50-test.md 2>&1)
if printf '%s' "$single" | grep -qF "cross-link.broken-r"; then
  pass "single-file scope still fires cross-link.broken-r"
else
  fail "single-file scope must still fire cross-link.broken-r" "$(printf '%s' "$single" | head -3)"
fi
dir_count=$(cd "$TMP" && "$LINT" --scope docs/plans/active 2>&1 | grep -c "cross-link.broken-r")
single_count=$(printf '%s' "$single" | grep -c "cross-link.broken-r")
assert_eq "$dir_count" "$single_count" "directory and single-file scopes agree on the cross-link finding"
# The same holds for a file outside docs/plans/: a design doc scoped alone runs
# its per-file rules and reports the same as the directory run.
mkdir -p "$TMP/docs/designs"
cat > "$TMP/docs/designs/2026-01-01-x.md" <<EOF
---
type: design
created: 2026-01-01
topic: x
status: open
related_plan:
---
Cites R98 which does not exist.
EOF
d_single=$(cd "$TMP" && "$LINT" --scope docs/designs/2026-01-01-x.md 2>&1 | grep -c "cross-link.broken-r")
d_dir=$(cd "$TMP" && "$LINT" --scope docs/designs 2>&1 | grep -c "cross-link.broken-r")
[ "$d_single" -ge 1 ] && assert_eq "$d_dir" "$d_single" "a design doc scoped alone reports the same cross-link findings as its directory" \
  || fail "a design doc scoped alone must run its per-file rules" "single=$d_single dir=$d_dir"
# A dotted code such as the SKU ORN.ZX811.V2.R0 holds an R and digits, but it
# is not a requirement citation; R97 beside it still is.
printf '# Report\n\nOrder lines: ORN.ZX811.V2.R0 and ORN.ZXDIP.R12. Cites R97.\n' > "$TMP/docs/designs/2026-01-02-skus.md"
out=$(cd "$TMP" && "$LINT" --scope docs/designs/2026-01-02-skus.md 2>&1)
printf '%s' "$out" | grep -qE 'Citation of R(0|12) ' \
  && fail "an R-ID inside a dotted code is not a citation" "$(printf '%s' "$out" | grep 'broken-r')" \
  || pass "an R-ID inside a dotted code is not a citation"
printf '%s' "$out" | grep -qF 'Citation of R97 ' \
  && pass "a plain R-ID beside a dotted code still fires" \
  || fail "a plain R-ID beside a dotted code still fires" "$out"

# --- temp files are placed explicitly (EN16 U14) ------------------------------
# Three bare `mktemp` calls relied on the platform default. macOS falls back to
# the per-user temp dir when TMPDIR is unusable, and a sandbox can make that
# fallback the one unwritable path, leaving TMP_FINDINGS empty and the run
# ending in an unbound-variable trace. The lint now tries TMPDIR, then /tmp
# with one stderr line, and otherwise exits 3 naming both paths.
setup_minimum
TMPWORK=$(mktemp -d)
mkdir -p "$TMPWORK/ro" "$TMPWORK/ro2"; chmod 500 "$TMPWORK/ro" "$TMPWORK/ro2"
before=$(ls /tmp/ensemble-lint.* 2>/dev/null | wc -l | tr -d ' ')
err=$(cd "$TMP" && env -u TMPDIR "$LINT" --scope docs/ 2>&1 >/dev/null)
after=$(ls /tmp/ensemble-lint.* 2>/dev/null | wc -l | tr -d ' ')
[ -z "$err" ] && pass "TMPDIR unset: no stderr" || fail "TMPDIR unset: no stderr" "$err"
assert_eq "$before" "$after" "TMPDIR unset: no temp file left behind"
err=$(cd "$TMP" && TMPDIR="$TMPWORK/nonexistent" "$LINT" --scope docs/ 2>&1 >/dev/null); rc=$?
[ "$rc" -eq 0 ] && printf '%s' "$err" | grep -q "is not writable; using /tmp" \
  && pass "TMPDIR nonexistent: completes on /tmp with one stderr line" \
  || fail "TMPDIR nonexistent: completes on /tmp with one stderr line" "rc=$rc err=$err"
assert_eq "1" "$(printf '%s\n' "$err" | grep -c .)" "TMPDIR nonexistent: exactly one stderr line"
# Two DISTINCT read-only roots: with equal paths the fallback probe is skipped by
# the picker's own guard and the arm under test never runs. chmod does not bind
# root, so the case is skipped there rather than inverted.
if [ "$(id -u)" -eq 0 ]; then
  pass "SKIPPED — running as root; chmod cannot make a path unwritable"
else
  err=$(cd "$TMP" && TMPDIR="$TMPWORK/ro" ENSEMBLE_LINT_TMP_FALLBACK="$TMPWORK/ro2" "$LINT" --scope docs/ 2>&1 >/dev/null); rc=$?
  [ "$rc" -eq 3 ] && printf '%s' "$err" | grep -q "cannot create a temp file under $TMPWORK/ro or $TMPWORK/ro2" \
    && pass "TMPDIR and fallback read-only: exit 3 naming both paths" \
    || fail "TMPDIR and fallback read-only: exit 3 naming both paths" "rc=$rc err=$err"
  printf '%s' "$err" | grep -q "unbound variable" \
    && fail "no unbound-variable trace when temp creation fails" "$err" \
    || pass "no unbound-variable trace when temp creation fails"
fi
chmod 700 "$TMPWORK/ro" "$TMPWORK/ro2"; rm -rf "$TMPWORK"

# --- cross-link.broken-u ---
setup_minimum
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Broken U-ID test
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

### U1. Real unit

This unit references U7 which doesn't have a declaration in this plan.
EOF
assert_rule_fires "cross-link.broken-u" "missing U-ID"

# --- cross-link.broken-fr ---
setup_minimum
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Broken FR test
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

This plan cites FR99 which doesn't exist as a plan file.
EOF
assert_rule_fires "cross-link.broken-fr" "missing FR plan file"

# --- cross-link.broken-td ---
setup_minimum
cat > "$TMP/docs/plans/tech-debt-tracker.md" <<EOF
---
type: tech-debt-tracker
generated: false
created: 2026-04-29
updated: 2026-04-29
---

# Tech debt tracker

## Open

### TD1. Real entry
EOF
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Broken TD test
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

## Tracked debt

- **Resolves:** TD42
EOF
assert_rule_fires "cross-link.broken-td" "missing TD entry"

# --- id-stability.fr-collision ---
setup_minimum
cat > "$TMP/docs/plans/active/FR42-a.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR42
title: First
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR42 — first
EOF
cat > "$TMP/docs/plans/completed/FR42-b.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR42
title: Collision
status: completed
location: completed
created: 2026-04-29
covers_requirements: []
requirements_pending: true
---

# FR42 — collision
EOF
assert_rule_fires "id-stability.fr-collision" "duplicate FR id across plans"

# --- index-coverage.plan-missing ---
setup_minimum
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Test
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50
EOF
# plan-index.md is empty so the new plan is missing
assert_rule_fires "index-coverage.plan-missing" "plan not in plan-index.md"

# --- index-coverage.learning-missing ---
setup_minimum
cat > "$TMP/docs/learnings/test-2026-04-29.md" <<EOF
---
title: Test
applies_when: never
date: 2026-04-29
category: patterns
tags: []
related: []
status: active
---

# Test
EOF
assert_rule_fires "index-coverage.learning-missing" "learning not in learning-index.md"

# --- generated.missing-marker ---
setup_minimum
cat > "$TMP/docs/generated/synthetic.md" <<EOF
# Generated file without proper marker
EOF
assert_rule_fires "generated.missing-marker" "generated/ file lacks frontmatter marker"

# --- freshness.architecture-90 ---
setup_minimum
cat > "$TMP/docs/architecture.md" <<EOF
---
project: Test
type: architecture
status: seed
created: 2025-01-01
updated: 2025-01-01
last_drift_check: 2025-01-01
freshness_target_days: 30
---

# Architecture (very stale)
EOF
assert_rule_fires "freshness.architecture-90" "architecture >90 days stale"

# --- the freshness window is the file's own freshness_target_days ---
arch_aged() { # <days old> <freshness_target_days>
  local d
  d=$(date -v-"$1"d +%Y-%m-%d 2>/dev/null || date -d "$1 days ago" +%Y-%m-%d)
  setup_minimum
  printf -- '---\nproject: Test\ntype: architecture\nstatus: active\ncreated: %s\nupdated: %s\nlast_drift_check: %s\nfreshness_target_days: %s\n---\n\n# Architecture\n' \
    "$d" "$d" "$d" "$2" > "$TMP/docs/architecture.md"
}
arch_aged 10 7
assert_rule_fires "freshness.architecture-30" "a 7-day window flags a 10-day-old architecture.md"
arch_aged 100 120
r=$(run_lint)
assert_not_contains "${r%%|||*}" "freshness.architecture" "a 120-day window leaves a 100-day-old architecture.md alone"
arch_aged 130 120
assert_rule_fires "freshness.architecture-90" "past a window longer than 90 days is P1"
arch_aged 10 08
assert_rule_fires "freshness.architecture-30" "a zero-padded window reads as decimal, not octal"
arch_aged 5 09
r=$(run_lint)
assert_not_contains "${r%%|||*}" "freshness.architecture" "a 5-day-old file sits inside a 09-day window"
assert_not_contains "${r%%|||*}" "value too great" "a 09-day window does not crash the lint"
setup_minimum
printf '# Architecture, no frontmatter\n' > "$TMP/docs/architecture.md"
assert_rule_fires "frontmatter.missing" "architecture.md without frontmatter"

# --- length.agents-md-over-150 ---
setup_minimum
{
  cat <<EOF
---
project: Test
type: agent-map
host: any
created: 2026-04-29
updated: 2026-04-29
target_length_lines: 100
---

EOF
  for i in $(seq 1 200); do echo "Line $i — filler content to exceed the 150-line ceiling."; done
} > "$TMP/AGENTS.md"
assert_rule_fires "length.agents-md-over-150" "AGENTS.md over 150 lines"

# --- length.claude-md-over-80 ---
setup_minimum
{
  cat <<EOF
---
project: Test
type: agent-map
host: claude-code
created: 2026-04-29
updated: 2026-04-29
target_length_lines: 60
references: ./AGENTS.md
---

> See [AGENTS.md](./AGENTS.md) for the project map and shared agent guidance.

EOF
  for i in $(seq 1 100); do echo "Line $i — filler content to exceed the 80-line ceiling."; done
} > "$TMP/CLAUDE.md"
assert_rule_fires "length.claude-md-over-80" "CLAUDE.md over 80 lines"

# --- Custom plan_id_prefix: EN -------------------------------------------------
# Foundation declares plan_id_prefix: EN. A plan named EN01-feature_test.md with
# plan_id: EN01 should lint clean. A plan citing EN99 (no such file) should fire
# cross-link.broken-fr (the rule code is preserved for back-compat).
setup_minimum
# Override foundation to advertise the EN prefix.
sed -i.bak 's/^depth: standard$/depth: standard\nplan_id_prefix: EN/' "$TMP/docs/foundation.md" && rm -f "$TMP/docs/foundation.md.bak"
cat > "$TMP/docs/plans/active/EN01-feature_test.md" <<EOF
---
type: plan
plan_type: feature
plan_id: EN01
title: First EN-prefixed plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# EN01

Body. Cites EN99 which doesn't exist.
EOF
echo "- [\`EN01-feature_test.md\`](../plans/active/EN01-feature_test.md) — fixture" >> "$TMP/docs/generated/plan-index.md"
assert_rule_fires "cross-link.broken-fr" "EN-prefix plan citing missing EN99"

# Same plan without the broken cite should NOT fire id-stability.fr-format
# (regression: plan_id 'EN01' must be accepted as valid 2-letter prefix + 2-digit number).
setup_minimum
sed -i.bak 's/^depth: standard$/depth: standard\nplan_id_prefix: EN/' "$TMP/docs/foundation.md" && rm -f "$TMP/docs/foundation.md.bak"
cat > "$TMP/docs/plans/active/EN01-feature_test.md" <<EOF
---
type: plan
plan_type: feature
plan_id: EN01
title: Clean EN-prefixed plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# EN01
EOF
echo "- [\`EN01-feature_test.md\`](../plans/active/EN01-feature_test.md) — fixture" >> "$TMP/docs/generated/plan-index.md"
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -qF "id-stability.fr-format"; then
  fail "EN01 should be accepted as valid plan_id format" "$(echo "$output" | grep id-stability.fr-format)"
else
  pass "EN01 accepted as valid <PREFIX><NN> plan_id"
fi

# --- Retired FR prefix is not a live plan prefix ------------------------------
# get_plan_prefixes used to seed its alternation with `FR` unconditionally. A
# repo that renumbered its plans to EM and kept docs/features/FR<NN>-*.md for
# history then saw every mention of those docs flagged as a broken plan
# citation (185 P1s on one repo, 2026-09-06). Prefixes now come only from
# foundation `plan_id_prefix:` and observed plan filenames. FR07 must pass while
# EM99, a live prefix with no file, must still fire.
setup_minimum
sed -i.bak 's/^depth: standard$/depth: standard\nplan_id_prefix: EM/' "$TMP/docs/foundation.md" && rm -f "$TMP/docs/foundation.md.bak"
cat > "$TMP/docs/plans/completed/EM01-feature_x.md" <<EOF
---
type: plan
plan_type: feature
plan_id: EM01
title: Renumbered plan
status: completed
location: completed
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# EM01
EOF
echo "- [\`EM01-feature_x.md\`](../plans/completed/EM01-feature_x.md) — fixture" >> "$TMP/docs/generated/plan-index.md"
mkdir -p "$TMP/docs/features"
printf 'Historical note. Superseded FR07; see also EM99.\n' > "$TMP/docs/features/FR07-history.md"
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -qF "FR07 cited but no plan file"; then
  fail "retired FR prefix is not treated as a live plan prefix" "$(echo "$output" | grep FR07)"
else
  pass "retired FR prefix is not treated as a live plan prefix"
fi
if echo "$output" | grep -qF "EM99 cited but no plan file"; then
  pass "live EM prefix still fires cross-link.broken-fr for a missing plan"
else
  fail "live EM prefix still fires cross-link.broken-fr for a missing plan" "$(echo "$output" | head -5)"
fi

# No plan_id_prefix and no plans at all: the alternation is empty. The rule must
# skip rather than build \b()[0-9]{2,3}\b, and no FR mention may fire.
setup_minimum
mkdir -p "$TMP/docs/features"
printf 'Mentions FR07 with no plans anywhere.\n' > "$TMP/docs/features/note.md"
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -qE "cross-link.broken-fr|grep: "; then
  fail "empty prefix set skips the plan-ID check cleanly" "$(echo "$output" | grep -E 'broken-fr|grep: ')"
else
  pass "empty prefix set skips the plan-ID check cleanly"
fi

# --- unit.risk-class: new-style plan missing Risk fires P1 ---
setup_minimum
cat > "$TMP/docs/plans/active/FR60-no-risk.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR60
title: No-risk-field plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
---

# FR60

### U1. First unit

- **Goal:** do something
- **Files:** src/foo.ts
- **Approach:** straightforward
EOF
assert_rule_fires "unit.risk-class" "new-style plan with unit missing Risk:"

# --- unit.risk-class: invalid value fires ---
setup_minimum
cat > "$TMP/docs/plans/active/FR61-bad-risk.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR61
title: Bad-risk plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
---

# FR61

### U1. First unit

- **Goal:** do something
- **Risk:** kinda-risky
- **Files:** src/foo.ts
- **Approach:** straightforward
EOF
assert_rule_fires "unit.risk-class" "invalid Risk: enum value"

# --- unit.risk-class: legacy plan (no peer_review_resolutions field) gets P3 advisory only ---
setup_minimum
cat > "$TMP/docs/plans/active/FR62-legacy.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR62
title: Legacy plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR62

### U1. Pre-spec unit

- **Goal:** do something
- **Files:** src/foo.ts
- **Approach:** straightforward
EOF
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -q '\[P3\] unit.risk-class'; then
  pass "legacy plan missing Risk fires P3 advisory (not P1)"
else
  fail "legacy plan should fire P3 unit.risk-class advisory" "$(echo "$output" | grep risk-class)"
fi
if echo "$output" | grep -q '\[P1\] unit.risk-class'; then
  fail "legacy plan should NOT fire P1 unit.risk-class" "$(echo "$output" | grep -E '\[P1\] unit.risk-class')"
else
  pass "legacy plan does NOT fire P1 unit.risk-class"
fi

# --- unit.risk-class + unit.gated-flag: clean fixture passes ---
setup_minimum
cat > "$TMP/docs/plans/active/FR63-clean.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR63
title: Clean fixture
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
---

# FR63

### U1. Clean unit

- **Goal:** do something
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Files:** src/foo.ts
- **Approach:** straightforward
EOF
result=$(run_lint)
output="${result%%|||*}"
rc="${result##*|||}"
if [ "$rc" -eq 0 ] || ! echo "$output" | grep -qE 'unit\.(risk-class|gated-flag|category-enum)'; then
  pass "clean new-style plan fires no risk/gated/category violations"
else
  fail "clean fixture unexpectedly fired" "$(echo "$output" | grep -E 'unit\.')"
fi

# --- unit.category-enum: bad category fires ---
setup_minimum
cat > "$TMP/docs/plans/active/FR64-bad-cat.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR64
title: Bad-category plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
---

# FR64

### U1. Unit

- **Goal:** do something
- **Risk:** medium
- **Category:** newfangled
- **Gated:** false
- **Files:** src/foo.ts
- **Approach:** ok
EOF
assert_rule_fires "unit.category-enum" "invalid Category: enum"

# --- unit.destructive-order: a non-destructive unit listed after a destructive one fires ---
setup_minimum
cat > "$TMP/docs/plans/active/FR65-bad-deps.md" <<EOF
---
type: plan
plan_type: improvement
plan_id: FR65
title: Plan with irreversible work first
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
---

# FR65

### U1. Drop the table

- **Goal:** drop legacy_users
- **Risk:** destructive
- **Category:** drop
- **Gated:** false
- **Dependencies:** none
- **Files:** migrations/0001_drop.sql
- **Approach:** DROP TABLE

### U2. Add a docstring

- **Goal:** add comment to module
- **Risk:** low
- **Category:** observability
- **Gated:** false
- **Dependencies:** U1
- **Files:** src/foo.py
- **Approach:** add docstring referring to dropped table
EOF
assert_rule_fires "unit.destructive-order" "a low-risk unit listed after a destructive one"

# --- unit.destructive-order: irreversible work last does NOT fire ---
setup_minimum
cat > "$TMP/docs/plans/active/FR66-good-deps.md" <<EOF
---
type: plan
plan_type: improvement
plan_id: FR66
title: Phase-invariant-respecting plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
---

# FR66

### U1. Add docstring

- **Goal:** docs
- **Risk:** low
- **Category:** observability
- **Gated:** false
- **Dependencies:** none
- **Files:** src/foo.py
- **Approach:** straightforward

### U2. Drop the table

- **Goal:** cleanup
- **Risk:** destructive
- **Category:** drop
- **Gated:** false
- **Dependencies:** U1
- **Files:** migrations/0001_drop.sql
- **Approach:** DROP TABLE
EOF
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -q "unit.destructive-order"; then
  fail "unit.destructive-order fired on a plan whose destructive unit is last" "$(echo "$output" | grep destructive-order)"
else
  pass "unit.destructive-order silent when the destructive unit is last"
fi

# --- peer-review-resolutions.schema: missing required field fires ---
setup_minimum
cat > "$TMP/docs/plans/active/FR67-bad-res.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR67
title: Bad-resolution-entry plan
status: draft
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_verdict: revise
peer_review_resolutions:
  - finding_id: 1-1
    severity: P1
    status: applied
    title: Race in refresh path
---

# FR67

### U1. Unit

- **Goal:** stuff
- **Risk:** medium
- **Gated:** false
- **Files:** src/foo.ts
- **Approach:** ok
EOF
assert_rule_fires "peer-review-resolutions.schema" "resolution entry missing iteration"

# --- peer-review-resolutions.schema: deferred without rationale fires ---
setup_minimum
cat > "$TMP/docs/plans/active/FR68-no-rationale.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR68
title: Deferred-without-rationale plan
status: draft
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_verdict: revise
peer_review_resolutions:
  - finding_id: 1-2
    iteration: 1
    severity: P2
    title: Edge case
    status: deferred
---

# FR68

### U1. Unit

- **Goal:** stuff
- **Risk:** medium
- **Gated:** false
- **Files:** src/foo.ts
- **Approach:** ok
EOF
assert_rule_fires "peer-review-resolutions.schema" "deferred entry without rationale"

# --- peer-review-resolutions.schema: clean entry passes ---
setup_minimum
cat > "$TMP/docs/plans/active/FR69-clean-res.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR69
title: Clean-resolution plan
status: draft
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_verdict: revise
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: Race in refresh path
    status: applied
  - finding_id: 1-2
    iteration: 1
    severity: P2
    title: Edge case
    status: deferred
    rationale: lower confidence; tracked in TD12
---

# FR69

### U1. Unit

- **Goal:** stuff
- **Risk:** medium
- **Gated:** false
- **Files:** src/foo.ts
- **Approach:** ok
EOF
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -q "peer-review-resolutions.schema"; then
  fail "schema rule fired on clean resolution entries" "$(echo "$output" | grep peer-review-resolutions)"
else
  pass "schema rule silent on well-formed resolution entries"
fi

# --- frontmatter.invalid-enum: peer_review_verdict bad value ---
setup_minimum
cat > "$TMP/docs/plans/active/FR70-bad-verdict.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR70
title: Bad-verdict plan
status: draft
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_verdict: maybe
peer_review_resolutions: []
---

# FR70

### U1. Unit

- **Goal:** stuff
- **Risk:** medium
- **Gated:** false
- **Files:** src/foo.ts
- **Approach:** ok
EOF
assert_rule_fires "frontmatter.invalid-enum" "invalid peer_review_verdict"

# --- frontmatter.invalid-enum: data_scale bad value ---
setup_minimum
cat > "$TMP/docs/plans/active/FR71-bad-scale.md" <<EOF
---
type: plan
plan_type: feature
plan_id: FR71
title: Bad-scale plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
data_scale: enormous
---

# FR71

### U1. Unit

- **Goal:** stuff
- **Risk:** medium
- **Gated:** false
- **Files:** src/foo.ts
- **Approach:** ok
EOF
assert_rule_fires "frontmatter.invalid-enum" "invalid data_scale"

# --- unit.risk-class: a "## " heading closes the units section ---
# Regression: extract_units only reset at the next `### U<N>`, so the final unit
# stayed open to end-of-file and absorbed the "- **Risk:** … — **Mitigation:** …"
# bullets the plan template prescribes under "## Decisions, assumptions & risks".
# A well-formed plan then reported its last unit's risk as an invalid enum.
setup_minimum
cat > "$TMP/docs/plans/active/FR70-risk-section.md" <<EOF
---
type: plan
plan_type: improvement
plan_id: FR70
title: Risk section after final unit
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
---

# FR70 — Risk section after final unit

## Implementation units

### U1. Only unit

- **Goal:** stuff
- **Risk:** medium
- **Category:** feature
- **Gated:** false
- **Files:** src/foo.ts
- **Approach:** ok
- **Test expectation:** none — fixture
- **Verification:** lint clean

## Decisions, assumptions & risks

- **Risk:** the copies drift out of sync — **Mitigation:** a byte-parity test in CI
- **Assumption:** hosts resolve relative reads against the skill directory
EOF
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -qF "unit.risk-class"; then
  fail "a '## ' heading closes the units section" "$(echo "$output" | grep -F 'unit.risk-class' | head -2)"
else
  pass "a '## ' heading closes the units section"
fi

# --- cross-link.broken-td: only a Resolves: field is a citation ---
# The rule matched every \bTD[0-9]+\b in every file, so creating the tracker
# turned prose that merely names the syntax into P1 errors: foundation.md's
# "cites them as `Resolves: TD7` in unit metadata" and a spec's sample output
# "1 deferred to TD8". Neither cites anything. The rule's own definition
# (references/tech-debt-tracker-format.md:147) scopes it to `Resolves: TD<n>`.
make_tracker() {
  cat > "$TMP/docs/plans/tech-debt-tracker.md" <<EOF
---
type: tech-debt-tracker
generated: false
created: 2026-04-29
updated: 2026-04-29
---

# Tech debt tracker

## Open

### TD1. A real entry

- **Severity:** P2
- **Logged:** 2026-04-29

## Resolved
EOF
}

# Fires: a genuine citation of a TD-ID with no entry.
setup_minimum
make_tracker
cat >> "$TMP/docs/foundation.md" <<EOF

## Tracked debt

- **Resolves:** TD99
EOF
assert_rule_fires "cross-link.broken-td" "a Resolves: field naming a missing TD"

# Does not fire: prose naming the syntax, and sample output mentioning a TD-ID.
setup_minimum
make_tracker
cat >> "$TMP/docs/foundation.md" <<EOF

- **Q19.** \`en-plan\` cites them as \`Resolves: TD98\` in unit metadata.

Sample run output:

    Peer review: verdict revise. Applied 2 of 3 findings (1 deferred to TD97).
EOF
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -qF "cross-link.broken-td"; then
  fail "prose and sample output are not TD citations" "$(echo "$output" | grep -F 'broken-td' | head -2)"
else
  pass "prose and sample output are not TD citations"
fi

# Does not fire: a real citation that resolves.
setup_minimum
make_tracker
cat >> "$TMP/docs/foundation.md" <<EOF

- **Resolves:** TD1
EOF
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -qF "cross-link.broken-td"; then
  fail "a Resolves: field naming an existing TD is clean" "$(echo "$output" | grep -F 'broken-td' | head -2)"
else
  pass "a Resolves: field naming an existing TD is clean"
fi

# --- index-coverage must not ask the index to list itself --------------------
# Found by actually running /en-setup: a freshly seeded store has index.md and
# log.md at docs/learnings/, and index-coverage flagged both as learnings missing
# from the generated index. The required-field check already excluded them; this
# loop did not, and an edit that was reported as applying to both silently
# matched only one.
setup_minimum
mkdir -p "$TMP/docs/learnings" "$TMP/docs/generated"
cat > "$TMP/docs/learnings/index.md" <<'EOF'
---
type: learning-index
generated: true
generator: en-learn
updated: 2026-08-28
total_entries: 0
---
# Learnings — index
EOF
cat > "$TMP/docs/learnings/log.md" <<'EOF'
---
type: learning-log
generated: true
generator: en-learn
updated: 2026-08-28
---
# Learnings — log
EOF
cat > "$TMP/docs/generated/learning-index.md" <<'EOF'
---
type: learning-index
generated: true
generator: en-learn
updated: 2026-08-28
total_entries: 0
---
# Learnings — generated index
EOF
output=$(cd "$TMP" && bash "$LINT" --scope docs/ 2>&1)
if echo "$output" | grep -q 'index-coverage.learning-missing'; then
  fail "index.md and log.md are not treated as learnings needing an index entry" \
       "$(echo "$output" | grep 'index-coverage' | head -2 | tr '\n' ' ')"
else
  pass "index.md and log.md are not treated as learnings needing an index entry"
fi

# --- Legacy plans: valid citation targets, never linted ------------------------
# /en-setup archives non-conforming plans to docs/plans/legacy/. Before the lint
# knew about them, one repo saw 288 broken-fr P1s (2026-10-09): every ID inside
# a legacy file, plus every live plan citing one. FR08 exists only in legacy and
# must resolve; FR99 exists nowhere and must still fire. The legacy file itself
# cites FR03 and holds an absolute path, and must produce no finding at all.
setup_minimum
mkdir -p "$TMP/docs/plans/legacy"
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Cites a legacy plan
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

Builds on FR08. Also cites FR99, which exists nowhere.
EOF
echo "- [\`FR50-test.md\`](../plans/active/FR50-test.md) — fixture" >> "$TMP/docs/generated/plan-index.md"
printf '# Old plan\n\nSuperseded FR03. Lived at /Users/somebody/old/plan.md once.\n' > "$TMP/docs/plans/legacy/FR08-old-plan.md"
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -qF "FR08 cited but no plan file"; then
  fail "a plan archived to legacy resolves as a citation target" "$(echo "$output" | grep 'FR08 cited')"
else
  pass "a plan archived to legacy resolves as a citation target"
fi
if echo "$output" | grep -qF "FR99 cited but no plan file"; then
  pass "a plan ID with no file anywhere still fires cross-link.broken-fr"
else
  fail "a plan ID with no file anywhere still fires cross-link.broken-fr" "$(echo "$output" | head -5)"
fi
if echo "$output" | grep -qF "docs/plans/legacy/"; then
  fail "no rule reports on files under docs/plans/legacy/" "$(echo "$output" | grep 'docs/plans/legacy/')"
else
  pass "no rule reports on files under docs/plans/legacy/"
fi
for scope in ./docs/ "$TMP/docs/"; do
  label="a ${scope%%docs/}-prefixed scope also skips docs/plans/legacy/"
  [ "$scope" = "./docs/" ] || label="an absolute scope also skips docs/plans/legacy/"
  output=$(cd "$TMP" && "$LINT" --scope "$scope" 2>&1)
  if echo "$output" | grep -qF "plans/legacy/"; then
    fail "$label" "$(echo "$output" | grep 'plans/legacy/')"
  else
    pass "$label"
  fi
done

# --- Linear plan store: plan IDs resolve in Linear, not in docs/plans/ ---------
# Under plan_store: linear a reviewed plan is published to Linear and archived,
# with no plan commit (D118), so an ID cited in docs has no repo file. One repo
# saw 59 broken-fr P1s for its Linear plans (2026-12-06). The switch is read
# from the repo's .ensemble/config.local.yaml only, so CI sees what a laptop does.
setup_minimum
mkdir -p "$TMP/.ensemble"
perl -pi -e 's/^depth: standard$/depth: standard\nplan_id_prefix: FR/' "$TMP/docs/foundation.md"
printf '# Notes on FR99 live in Linear.\n' > "$TMP/docs/notes.md"
printf 'sweep:\n  enabled: true\n\nplan_store: linear   # plans live in Linear\n' > "$TMP/.ensemble/config.local.yaml"
result=$(run_lint); output="${result%%|||*}"
assert_not_contains "$output" "FR99 cited but no plan file" "under plan_store: linear a plan ID with no repo file is not a finding"
printf 'plan_store: local\n' > "$TMP/.ensemble/config.local.yaml"
result=$(run_lint); output="${result%%|||*}"
echo "$output" | grep -qF "FR99 cited but no plan file" \
  && pass "under plan_store: local the missing plan still fires" \
  || fail "under plan_store: local the missing plan still fires" "$(echo "$output" | head -5)"
printf '# plan_store: linear\n  plan_store: linear\n' > "$TMP/.ensemble/config.local.yaml"
result=$(run_lint); output="${result%%|||*}"
echo "$output" | grep -qF "FR99 cited but no plan file" \
  && pass "a commented or nested plan_store line is not the switch" \
  || fail "a commented or nested plan_store line is not the switch" "$(echo "$output" | head -5)"

# --- broken-u: units qualified with another plan's ID --------------------------
# "FR80 U5" cites FR80's unit, not this plan's, and so does a bare "U5" in the
# same file. U7 is never qualified and "FR50 U9" names this plan, so both must
# still fire.
setup_minimum
cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Cites another plan's units
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

### U1. Real unit

Waits on FR80 U5. U5 remains approval-gated. See also U7 and FR50 U9.
EOF
result=$(run_lint)
output="${result%%|||*}"
if echo "$output" | grep -qF "U5 cited but no"; then
  fail "a unit qualified with another plan's ID is not checked locally" "$(echo "$output" | grep 'U5 cited')"
else
  pass "a unit qualified with another plan's ID is not checked locally"
fi
if echo "$output" | grep -qF "U7 cited but no" && echo "$output" | grep -qF "U9 cited but no"; then
  pass "unqualified and self-qualified units still fire cross-link.broken-u"
else
  fail "unqualified and self-qualified units still fire cross-link.broken-u" "$(echo "$output" | grep broken-u)"
fi

# Citing the same unit with this plan's own ID claims it locally, so "FR50 U5"
# cancels the exemption "FR80 U5" would otherwise give.
sed -i.bak 's/See also U7 and FR50 U9\./FR50 U5 is ours too./' "$TMP/docs/plans/active/FR50-test.md" && rm -f "$TMP/docs/plans/active/FR50-test.md.bak"
assert_rule_fires "U5 cited but no" "a unit also cited with this plan's own ID"


# --- unit.files-missing / unit.files-unmarked (EN24 U4) ---
# A plan citing a file to modify that does not exist hands the build a unit it
# cannot implement as written. Plan order is build order, so a modify of a file
# an earlier unit creates is fine and one only a later unit creates is not.
files_plan() {  # <plan-id> <status> <dir> ; units on stdin
  local id="$1" st="$2" dir="$3"
  { cat <<EOF
---
type: plan
plan_type: feature
plan_id: $id
title: Files fixture
status: $st
location: $dir
created: 2026-10-29
covers_requirements: [R1]
requirements_pending: false
peer_review_resolutions: []
---

# $id

EOF
    cat; } > "$TMP/docs/plans/$dir/$id-feature_files.md"
}
files_unit() {  # <n> <files-line>
  printf '### U%s. Unit\n\n- **Goal:** do something\n- **Risk:** low\n- **Category:** other\n- **Gated:** false\n- **Files:** %s\n- **Approach:** ok\n\n' "$1" "$2"
}
files_lint() { result=$(run_lint); output="${result%%|||*}"; }
mk_tree() { mkdir -p "$TMP/bin" "$TMP/tests"; : > "$TMP/bin/ensemble-lint"; }

setup_minimum; mk_tree
files_unit 1 '`bin/ensemble-lint` (modify), `tests/new.test.sh` (create)' | files_plan EN70 open active
files_lint
assert_not_contains "$output" "unit.files-" "marked existing and created paths fire nothing"

setup_minimum; mk_tree
files_unit 1 '`bin/does-not-exist` (modify)' | files_plan EN71 open active
files_lint
echo "$output" | grep -q '\[P1\] unit.files-missing.*U1.*bin/does-not-exist' \
  && pass "a missing (modify) path is P1, naming the unit and path" \
  || fail "a missing (modify) path is P1, naming the unit and path" "$output"

setup_minimum; mk_tree
{ files_unit 1 '`tests/made.test.sh` (create)'; files_unit 2 '`tests/made.test.sh` (modify)'; } | files_plan EN72 open active
files_lint
assert_not_contains "$output" "unit.files-missing" "a modify of a file an earlier unit creates passes"

setup_minimum; mk_tree
{ files_unit 2 '`tests/later.test.sh` (modify)'; files_unit 3 '`tests/later.test.sh` (create)'; } | files_plan EN73 open active
files_lint
echo "$output" | grep -q '\[P1\] unit.files-missing.*before the unit that creates it' \
  && pass "a modify before the creating unit is P1" \
  || fail "a modify before the creating unit is P1" "$output"

setup_minimum; mk_tree
files_unit 1 '`skills/*/agents/nope-*.md` (delete)' | files_plan EN74 open active
files_lint
echo "$output" | grep -q '\[P1\] unit.files-missing' \
  && pass "a (delete) glob matching nothing is P1" \
  || fail "a (delete) glob matching nothing is P1" "$output"

setup_minimum; mk_tree
{ files_unit 1 'src/a.ts, src/b.ts'; files_unit 2 '`src/c.ts`, `src/d.ts`'; files_unit 3 '`src/e.ts`'; } | files_plan EN75 open active
files_lint
assert_eq 1 "$(echo "$output" | grep -c 'unit\.files-unmarked')" "five unmarked paths across three units give one P2"
echo "$output" | grep -q '\[P2\] unit.files-unmarked.*5 Files path.*first in U1' \
  && pass "the unmarked advisory names the count and the first unit" \
  || fail "the unmarked advisory names the count and the first unit" "$(echo "$output" | grep files-unmarked)"

setup_minimum; mk_tree
printf '### U1. Unit\n\n- **Goal:** x\n- **Risk:** low\n- **Category:** other\n- **Gated:** false\n- **Files:**\n  - `src/x.ts` (new)\n  - `bin/ensemble-lint` (modify)\n- **Approach:** ok\n' | files_plan EN76 open active
files_lint
assert_not_contains "$output" "unit.files-" "nested bullets parse, and (new) reads as (create)"

# Branch review, 2026-10-30: a built (delete) removes the path its own plan
# names, so existence is checked only while the plan is a proposal.
setup_minimum; mk_tree
files_unit 1 '`bin/old-tool` (delete)' | files_plan EN78 in_progress active
files_lint
assert_not_contains "$output" "unit.files-missing" "an in_progress plan whose (delete) already ran fires nothing"

# A backticked span later in an entry is description, not an unmarked path;
# an annotation may follow the marker inside its parentheses.
setup_minimum; mk_tree
printf '### U1. Unit\n\n- **Goal:** x\n- **Risk:** low\n- **Category:** other\n- **Gated:** false\n- **Files:**\n  - `bin/ensemble-lint` (modify): adds the `--fast` flag\n  - `bin/new-tool` (new, executable)\n- **Approach:** ok\n' | files_plan EN79 open active
files_lint
assert_not_contains "$output" "unit.files-" "description spans and annotated markers fire nothing"

# A path joined to the one before it by "and" or ";" is a path too, so the
# rules see it. Once the entry turns to description, a span after "and" is
# still description.
setup_minimum; mk_tree
files_unit 1 '`bin/ensemble-lint` (modify) and `src/p.ts`; `src/q.ts`' | files_plan EN82 open active
files_lint
echo "$output" | grep -q '\[P2\] unit.files-unmarked.*2 Files path' \
  && pass "paths after and or ; are counted when unmarked" \
  || fail "paths after and or ; are counted when unmarked" "$output"
setup_minimum; mk_tree
files_unit 1 '`bin/ensemble-lint` (modify) and `bin/gone` (modify)' | files_plan EN83 open active
files_lint
echo "$output" | grep -q '\[P1\] unit.files-missing.*bin/gone' \
  && pass "a missing path after and is P1" \
  || fail "a missing path after and is P1" "$output"
setup_minimum; mk_tree
files_unit 1 '`bin/ensemble-lint` (modify): adds `--fast` and `--slow`' | files_plan EN84 open active
files_lint
assert_not_contains "$output" "unit.files-" "a span after and inside a description is not a path"

# An inline Files list may wrap onto indented lines; the wrapped paths are
# part of the list. A wrapped description stays description.
setup_minimum; mk_tree
printf '### U1. Unit\n\n- **Goal:** x\n- **Risk:** low\n- **Category:** other\n- **Gated:** false\n- **Files:** `bin/ensemble-lint` (modify),\n  `src/wrapped.ts`,\n  `bin/gone-wrapped` (modify)\n- **Approach:** ok\n' | files_plan EN85 open active
files_lint
echo "$output" | grep -q '\[P2\] unit.files-unmarked.*1 Files path' \
  && pass "an unmarked path on a wrapped Files line is counted" \
  || fail "an unmarked path on a wrapped Files line is counted" "$output"
echo "$output" | grep -q '\[P1\] unit.files-missing.*bin/gone-wrapped' \
  && pass "a missing path on a wrapped Files line is P1" \
  || fail "a missing path on a wrapped Files line is P1" "$output"
setup_minimum; mk_tree
printf '### U1. Unit\n\n- **Goal:** x\n- **Risk:** low\n- **Category:** other\n- **Gated:** false\n- **Files:** `bin/ensemble-lint` (modify): adds the\n  `--fast` flag\n- **Approach:** ok\n' | files_plan EN86 open active
files_lint
assert_not_contains "$output" "unit.files-" "a wrapped description span is not a path"

# A unit that names no files may say why after "none"; the note is not a
# path. A bare path that merely starts with "none" still is.
setup_minimum; mk_tree
{ files_unit 1 'none, production operation with protected evidence artifacts'; files_unit 2 'none (operational)'; } | files_plan EN87 open active
files_lint
assert_not_contains "$output" "unit.files-" "a note after none is not a path"
setup_minimum; mk_tree
files_unit 1 'none_tool.py' | files_plan EN88 open active
files_lint
echo "$output" | grep -q '\[P2\] unit.files-unmarked.*1 Files path' \
  && pass "a path that starts with none is still a path" \
  || fail "a path that starts with none is still a path" "$output"

# A (modify) glob is satisfied by a file an earlier unit creates, and not by
# one only a later unit creates.
setup_minimum; mk_tree
{ files_unit 1 '`src/made.ts` (create)'; files_unit 2 '`src/*.ts` (modify)'; } | files_plan EN80 open active
files_lint
assert_not_contains "$output" "unit.files-missing" "a glob matching an earlier unit's creation passes"
setup_minimum; mk_tree
{ files_unit 1 '`src/*.ts` (modify)'; files_unit 2 '`src/made.ts` (create)'; } | files_plan EN81 open active
files_lint
echo "$output" | grep -q '\[P1\] unit.files-missing.*before the unit that creates it' \
  && pass "a glob matched only by a later creation is P1" \
  || fail "a glob matched only by a later creation is P1" "$output"

setup_minimum; mk_tree
files_unit 1 '`src/gone.ts` (modify)' | files_plan EN77 completed completed
files_lint
assert_not_contains "$output" "unit.files-" "a completed plan's since-deleted path fires nothing"

# --- cross-link.broken-st / strategy.duplicate-section ---
# An ST<N> in plain text is a citation of a Strategy principle; one in an
# inline code span or a fenced block is an example and is never checked.
st_foundation() {  # $1 = body appended after the frontmatter
  cat > "$TMP/docs/foundation.md" <<EOF
---
project: Test
type: foundation
status: draft
created: 2026-04-29
updated: 2026-04-29
owner: Test
depth: standard
---

# Test foundation

$1
## 5. Functional Requirements

### R1. First requirement
EOF
}
ST_MARKED='## 1. Strategy

<!-- strategy: author-approved 2026-04-29 -->

### ST1. Plain output

'
st_plan() {  # $1 = body
  cat > "$TMP/docs/plans/active/FR50-test.md" <<EOF
---
type: plan
plan_type: feature
fr_id: FR50
title: Strategy citation test
status: open
location: active
created: 2026-04-29
covers_requirements: [R1]
requirements_pending: false
---

# FR50

$1
EOF
}
st_lint() { output=$(cd "$TMP" && "$LINT" --scope docs/ 2>&1); }

setup_minimum; st_foundation "$ST_MARKED"; st_plan "Touches ST1."
st_lint
assert_not_contains "$output" "cross-link.broken-st" "a citation the Strategy section declares resolves"

setup_minimum; st_foundation "$ST_MARKED"; st_plan "Touches ST9."
st_lint
echo "$output" | grep -q '\[P1\] cross-link.broken-st docs/plans/active/FR50-test.md .*ST9' \
  && { FIRED="$FIRED cross-link.broken-st"; pass "an undeclared ST citation is P1 when the section exists"; } \
  || fail "an undeclared ST citation is P1 when the section exists" "$output"

setup_minimum; st_foundation '## 1. Strategy

### ST1. Plain output
'; st_plan "Touches ST1."
st_lint
echo "$output" | grep -q '\[P3\] cross-link.broken-st .*ST1' \
  && pass "with no marked section a citation is P3" \
  || fail "with no marked section a citation is P3" "$output"

setup_minimum; rm "$TMP/docs/foundation.md"; st_plan "Touches ST1."
st_lint
assert_not_contains "$output" "cross-link.broken-st" "with no foundation the rule does not run"

setup_minimum; st_foundation "$ST_MARKED"; st_plan "Stored in S3 per STEP1 and BEST1."
st_lint
assert_not_contains "$output" "cross-link.broken-st" "S3, STEP1 and BEST1 are not ST citations"

setup_minimum; st_foundation "$ST_MARKED"; st_plan 'An example: `ST7` in a span.

```
### ST8. Fenced example
```

A real citation of ST6.'
st_lint
assert_eq "1" "$(printf '%s\n' "$output" | grep -c 'cross-link.broken-st')" "backticked and fenced IDs are examples; only the plain-text one fires"
assert_contains "$output" "Citation of ST6" "the plain-text citation is the one reported"

setup_minimum; st_foundation "$ST_MARKED"; st_plan 'A double-backtick span: ``ST7``, and `` `ST8` `` with a literal backtick.

````
```
ST9 inside a fence shown in a fence
```
````

A real citation of ST6.'
st_lint
assert_eq "1" "$(printf '%s\n' "$output" | grep -c 'cross-link.broken-st')" "double-backtick spans and nested fences are examples too"

setup_minimum; st_foundation "$ST_MARKED## 2. Goals

### ST4. Declared outside
"; st_plan "Touches ST4."
st_lint
echo "$output" | grep -q '\[P1\] cross-link.broken-st .*ST4' \
  && pass "an ST heading outside the section does not declare it" \
  || fail "an ST heading outside the section does not declare it" "$output"

setup_minimum; st_foundation "$ST_MARKED## 2. Strategy

<!-- strategy: author-approved 2026-04-29 -->
"; st_plan "Touches ST1."
st_lint
echo "$output" | grep -q '\[P1\] strategy.duplicate-section docs/foundation.md' \
  && { FIRED="$FIRED strategy.duplicate-section"; pass "two Strategy headings are P1 on the foundation"; } \
  || fail "two Strategy headings are P1 on the foundation" "$output"
echo "$output" | grep -q '\[P3\] cross-link.broken-st .*ST1' \
  && pass "with duplicate headings citations are checked as if no section exists" \
  || fail "with duplicate headings citations are checked as if no section exists" "$output"

# --- the architecture template names only rules a case above saw the lint emit ---
for tpl in "$REPO_ROOT"/skills/*/references/templates/architecture-template.md; do
  ids=$(awk '$0=="## Lint rules"{f=1; next} f&&/^## /{exit} f' "$tpl" | grep -oE '^- `[a-z-]+\.[a-z0-9.-]+`' | grep -oE '[a-z-]+\.[a-z0-9.-]+')
  [ -n "$ids" ] || { fail "${tpl#"$REPO_ROOT"/} lists its lint rules"; continue; }
  for id in $ids; do
    case " $FIRED " in *" $id "*) pass "${tpl#"$REPO_ROOT"/} names $id, which the lint emits" ;;
      *) fail "${tpl#"$REPO_ROOT"/} names $id, which no case saw the lint emit" ;; esac
  done
done

report
