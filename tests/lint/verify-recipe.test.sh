#!/usr/bin/env bash
# EN56 U3. A repo's verification recipe has a fixed shape that check-health
# reports on, and Ensemble never ships a skill named `verify`: Claude Code runs
# a model-invocable one before every commit, and the name belongs to each repo.
set -u
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
. "$ROOT/tests/lib/assert.sh"
TEST_NAME="verification recipe"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT

# Both runners carry the check: the plugin's own, and the one /en-setup installs.
health() { ( cd "$P" && ENSEMBLE_ANALYTICS_DIR="$W/a" HOME="$W" bash "$ROOT/$RUNNER" 2>&1 ); }
row() { health | grep -A1 'erification recipe'; }
RECIPE=.claude/skills/verify/SKILL.md

for RUNNER in scripts/check-health skills/en-setup/scripts/check-health; do
  P="$W/$(dirname "$RUNNER" | tr / -)"
  mkdir -p "$P" && git -C "$P" init -q
  health >"$W/none"; without=$?
  assert_eq 1 "$(grep -c 'No verification recipe' "$W/none")" "$RUNNER: no recipe is one plain line"

  mkdir -p "$P/$(dirname $RECIPE)"
  for source in skills/en-setup/references/templates/verify-recipe-template.md $RECIPE \
                tests/evals/behavioral/build-verifies-once/base/$RECIPE; do
    cp "$ROOT/$source" "$P/$RECIPE"
    assert_contains "$(row)" "🟢 verification recipe $RECIPE" "$RUNNER: $source has the flag and headings"
  done
  health >"$W/with"; assert_exit_code "$without" $? "$RUNNER: having no recipe does not change the exit code"
  assert_eq "$(grep -o '🟡 [0-9]*' "$W/none")" "$(grep -o '🟡 [0-9]*' "$W/with")" "$RUNNER: nor the warning count"

  sed '/^disable-model-invocation/d' "$ROOT/$RECIPE" >"$P/$RECIPE"
  assert_contains "$(row)" "disable-model-invocation: true" "$RUNNER: a missing flag is named"
  { sed '/^disable-model-invocation/d' "$ROOT/$RECIPE"; echo 'disable-model-invocation: true'; } >"$P/$RECIPE"
  assert_contains "$(row)" "🟡" "$RUNNER: the flag counts only in the frontmatter"
  sed '/^## Traps$/d' "$ROOT/$RECIPE" >"$P/$RECIPE"
  assert_contains "$(row)" "missing heading '## Traps'" "$RUNNER: a missing heading is named"
  mkdir -p "$P/apps/web/$(dirname $RECIPE)"; echo x >"$P/apps/web/$RECIPE"
  assert_contains "$(row)" "🟡 verification recipe apps/web/$RECIPE" "$RUNNER: a package's own recipe is checked too"
done

# --- the reserved name ---------------------------------------------------
named_verify() { # skills dir -> anything that would install a skill called verify
  ( cd "$1" && ls -d verify 2>/dev/null; grep -lE '^name:[[:space:]]*["'\'']?verify["'\'']?[[:space:]]*$' ./*/SKILL.md 2>/dev/null )
}
assert_eq "" "$(named_verify "$ROOT/skills")" "Ensemble ships no skill named verify"
mkdir -p "$W/skills/verify" "$W/skills/en-x"; echo 'name: other' >"$W/skills/verify/SKILL.md"
assert_contains "$(named_verify "$W/skills")" "verify" "control: a folder of that name is caught"
rm -r "$W/skills/verify"; printf -- '---\nname: verify\n---\n' >"$W/skills/en-x/SKILL.md"
assert_contains "$(named_verify "$W/skills")" "en-x/SKILL.md" "control: a name: field is caught"

report
