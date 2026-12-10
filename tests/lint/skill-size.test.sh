#!/usr/bin/env bash
# tests/lint/skill-size.test.sh
#
# The foundation said a SKILL.md "targets 150-400 lines" and nothing checked it.
# Lines were never the measure anyway: on 2026-09-03 the average line ran from
# 73 to 127 characters across the sixteen skills, so en-simplify at 87 lines was
# 11KB and en-build at 439 lines was 56KB. What the model pays for is bytes.
#
# Budget: 26624 bytes (26KB, about 6.5K tokens) per SKILL.md.
#
# Five skills were over it when this was written. They are pinned below at
# their size that day, and a pinned skill may shrink but never grow. When a
# skill's review round brings it under budget, delete its row here: the test
# fails on a stale row, so the list can only get shorter. That is the point;
# a report-only version of this test would be decorative.
#
# Negative controls run at authoring: 2,000 bytes appended to en-brainstorm
# (under budget, and enough to cross it) went red; 100 bytes appended to
# en-build (pinned) went red; removing a pinned skill's row while it is still
# over budget went red. A first attempt appended 100 bytes to en-flow, which
# at 8KB cannot cross the budget, and passed: a control that cannot fail
# proves nothing, so it was replaced.

set -u
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="skill size budget"

BUDGET=26624

# skill  bytes  (over budget; may only shrink; delete the row when under)
# Re-pinned 2026-09-08 after D107 moved en-build's post-build protocol to a
# reference and en-ship's test selection to a script: a pin left at the old
# number is 10KB of room for the same weight to come back.
#
# en-build's row was deleted the same day. It entered the trim at 46,095 bytes
# and left it under budget, so the budget checks it now and the row would only
# have licensed a regression.
#
# en-plan's row went the same way on 2026-09-09: 40,191 bytes down to 24,353,
# with the peer loop stated once and four gated blocks moved to references.
# en-review followed the same day: 30,715 down, one envelope instead of three,
# the outcome-line rule stated once, and the mutation protocol in a reference.
# en-ship's row went on 2026-09-09, and it is the interesting one: it shrank
# from 27,407 while GAINING three helpers, because a bundled script displaces
# more prose than it costs.
#
# en-setup's went on 2026-09-10 and the list is now empty: 30,301 down, with
# six mechanical install steps replaced by one ensemble-scaffold call. Every
# SKILL.md in the repo is under budget, so the next one over is a regression
# rather than a legacy.
#
# The budget moved from 24576 to 26624 on 2026-11-03, for EN25. en-build,
# en-review and en-plan sat 71, 14 and 322 bytes under it, and EN25 adds an
# excuse table, a docs-grounding step and two planning pointers to them. The
# user chose raising the budget over trimming each skill to make room. The
# shrink-only baseline below is unchanged; only the ceiling moved.
BASELINE='
'

baseline_for() { printf '%s\n' "$BASELINE" | awk -v s="$1" '$1==s {print $2}'; }

over=""; grew=""; stale=""; checked=0
for f in "$REPO_ROOT"/skills/*/SKILL.md; do
  name=$(basename "$(dirname "$f")")
  size=$(wc -c < "$f" | tr -d ' ')
  checked=$((checked + 1))
  base=$(baseline_for "$name")
  if [ -n "$base" ]; then
    [ "$size" -le "$base" ] || grew="$grew $name:$size>$base"
    [ "$size" -gt "$BUDGET" ] || stale="$stale $name:$size"
  else
    [ "$size" -le "$BUDGET" ] || over="$over $name:$size"
  fi
done

[ "$checked" -ge 10 ] && pass "found skills to measure ($checked)" \
                      || fail "found skills to measure" "only $checked"
[ -z "$over" ] && pass "every unpinned SKILL.md is within $BUDGET bytes" \
               || fail "every unpinned SKILL.md is within $BUDGET bytes" "$over"
[ -z "$grew" ] && pass "no pinned SKILL.md grew past its baseline" \
               || fail "no pinned SKILL.md grew past its baseline" "$grew"
[ -z "$stale" ] && pass "every baseline row is still needed" \
                || fail "every baseline row is still needed" "under budget now, delete the row:$stale"

# A row naming a skill that does not exist is a typo that pins nothing.
unknown=""
for name in $(printf '%s\n' "$BASELINE" | awk 'NF {print $1}'); do
  [ -f "$REPO_ROOT/skills/$name/SKILL.md" ] || unknown="$unknown $name"
done
[ -z "$unknown" ] && pass "every baseline row names a skill" \
                  || fail "every baseline row names a skill" "$unknown"

# Antigravity loads only the first 24,000 bytes of a SKILL.md body (TD51), and
# five bodies run past it. Until they are trimmed, what the cut drops must not
# be a skill's safety rules: each "What this skill never does" section ends
# inside the limit. Negative control at authoring: restoring en-ship's old order,
# with the section after its failure protocol, went red.
AGY_BODY_LIMIT=24000
never_past_limit() {  # <skills-root> -> one "<skill>:<end-byte>" per section ending past the limit
  python3 -I - "$1" "$AGY_BODY_LIMIT" <<'PY'
import glob, os, re, sys
root, limit = sys.argv[1], int(sys.argv[2])
for f in sorted(glob.glob(os.path.join(root, "*", "SKILL.md"))):
    t = open(f, "rb").read()
    m = re.match(rb"---\n.*?\n---\n", t, re.S)
    body = t[m.end():] if m else t
    s = re.search(rb"(?m)^## What this skill never does\n", body)
    if not s:
        continue
    n = re.search(rb"(?m)^## ", body[s.end():])
    end = s.end() + n.start() if n else len(body)
    if end > limit:
        print(f"{os.path.basename(os.path.dirname(f))}:{end}")
PY
}
late=$(never_past_limit "$REPO_ROOT/skills")
[ -z "$late" ] && pass "every never-do section sits inside Antigravity's $AGY_BODY_LIMIT-byte body limit" \
               || fail "every never-do section sits inside Antigravity's $AGY_BODY_LIMIT-byte body limit" "$late"

report
