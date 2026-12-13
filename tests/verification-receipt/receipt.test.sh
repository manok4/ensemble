#!/usr/bin/env bash
# Tests for skills/*/scripts/ensemble-verification-receipt (EN15 U1).
#
# This script is the one place that decides whether an expensive check can be
# skipped, so every refusal reason gets its own fixture. A receipt that wrongly
# reads as valid means /en-ship skips lint and tests and ships unverified code —
# the asymmetric failure this plan exists to avoid — so the bias throughout is
# that anything unclear must exit non-zero.
#
# Fixtures are real repos built with `git init` in a temp dir. Nothing here runs
# against the Ensemble checkout itself: a test that wrote a receipt into this
# repo's .git would leak state between runs.

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="verification receipt"

R="$REPO_ROOT/skills/en-ship/scripts/ensemble-verification-receipt"
assert_file_exists "$R" "the receipt helper exists"
[ -x "$R" ] && pass "the receipt helper is executable" || fail "the receipt helper is executable"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

new_repo() {  # $1=name -> path; prints the path
  d="$WORK/$1"
  mkdir -p "$d"
  ( cd "$d" && git init -q . && git config user.email t@example.com && git config user.name tester \
      && printf 'one\n' > src.txt && git add src.txt && git commit -qm "init" ) >/dev/null 2>&1
  printf '%s\n' "$d"
}

# Runs the helper inside a fixture and reports "<exit> <reason>".
verdict() {  # $1=repo  $2..=args
  d="$1"; shift
  out=$( cd "$d" && "$R" verify --json "$@" 2>/dev/null ); rc=$?
  reason=$(printf '%s' "$out" | python3 -c 'import json,sys
try: print(json.load(sys.stdin).get("reason",""))
except Exception: print("UNPARSEABLE")' 2>/dev/null)
  printf '%s %s\n' "$rc" "$reason"
}

# --- happy path --------------------------------------------------------------
A=$(new_repo happy)
( cd "$A" && "$R" write --check full_suite=passed --check lint=passed --by en-build ) >/dev/null
assert_eq "0 ok" "$(verdict "$A" --requires full_suite,lint)" \
  "a fresh receipt satisfies the checks it recorded"

# --- no receipt at all -------------------------------------------------------
B=$(new_repo empty)
assert_eq "2 no-receipt" "$(verdict "$B")" \
  "a missing receipt is exit 2, distinct from an invalid one"

# --- fingerprint: tracked modification ---------------------------------------
C=$(new_repo tracked)
( cd "$C" && "$R" write --check full_suite=passed ) >/dev/null
printf 'two\n' >> "$C/src.txt"
assert_eq "1 fingerprint-mismatch" "$(verdict "$C")" \
  "editing a tracked file invalidates the receipt"

# --- fingerprint: untracked file ---------------------------------------------
# The case a name-only fingerprint would miss, and the one where being wrong is
# worst: a new source file's tests do not exist in the committed tree at all.
D=$(new_repo untracked)
( cd "$D" && "$R" write --check full_suite=passed ) >/dev/null
printf 'new\n' > "$D/added.txt"
assert_eq "1 fingerprint-mismatch" "$(verdict "$D")" \
  "an untracked file appearing invalidates the receipt"

# ...but an IGNORED file must not, or every build artifact would invalidate it.
E=$(new_repo ignored)
( cd "$E" && printf 'build/\n' > .gitignore && git add .gitignore && git commit -qm ignore ) >/dev/null
( cd "$E" && "$R" write --check full_suite=passed ) >/dev/null
mkdir -p "$E/build" && printf 'artifact\n' > "$E/build/out.o"
assert_eq "0 ok" "$(verdict "$E")" \
  "an ignored build artifact does not invalidate the receipt"

# --- fingerprint tracks the TREE, not HEAD -----------------------------------
# Amending only the message leaves the tree identical, so the tests still hold.
# Asserted so a refactor cannot quietly bind validity to head_sha instead.
F=$(new_repo amend)
( cd "$F" && "$R" write --check full_suite=passed ) >/dev/null
( cd "$F" && git commit -q --amend -m "reworded, same tree" ) >/dev/null 2>&1
assert_eq "0 ok" "$(verdict "$F")" \
  "rewording a commit does not invalidate an unchanged tree"

# --- committing the checked content keeps the receipt ------------------------
# /en-build writes its receipt at 10.4 and commits at 10.5. The tree a test sees
# is the same before and after that commit, so the receipt must survive it. The
# first fingerprint hashed HEAD^{tree} plus `git diff HEAD`, both of which move
# on commit, and /en-ship refused nearly every receipt it was handed.
F2=$(new_repo commit-after)
printf 'two\n' >> "$F2/src.txt"; printf 'new\n' > "$F2/added.txt"
( cd "$F2" && "$R" write --check full_suite=passed ) >/dev/null
( cd "$F2" && git add -A && git commit -qm "unit work" ) >/dev/null 2>&1
assert_eq "0 ok" "$(verdict "$F2")" \
  "committing exactly the checked content does not invalidate the receipt"
printf 'three\n' >> "$F2/src.txt"
assert_eq "1 fingerprint-mismatch" "$(verdict "$F2")" \
  "an edit after that commit still invalidates it"

# Staging is bookkeeping, not content: the same bytes staged or unstaged are the
# same tree to a test.
F3=$(new_repo staged)
printf 'two\n' >> "$F3/src.txt"
( cd "$F3" && "$R" write --check full_suite=passed ) >/dev/null
( cd "$F3" && git add src.txt ) >/dev/null
assert_eq "0 ok" "$(verdict "$F3")" \
  "staging the checked change does not invalidate the receipt"

# The fingerprint is computed in a throwaway index; the real one must not move.
F4=$(new_repo index-untouched)
printf 'untracked\n' > "$F4/fresh.txt"
( cd "$F4" && "$R" write --check full_suite=passed ) >/dev/null
assert_eq "?? fresh.txt" "$(cd "$F4" && git status --porcelain)" \
  "fingerprinting leaves the real index untouched"

# --- submodule content counts ------------------------------------------------
# The parent tree holds a submodule only as its HEAD commit, so an edit inside
# one left the parent fingerprint unchanged and the receipt read as valid.
SUBSRC=$(new_repo sub-src)
SM=$(new_repo super)
( cd "$SM" && git -c protocol.file.allow=always submodule add -q "$SUBSRC" lib \
    && git commit -qm "add submodule" ) >/dev/null 2>&1
if [ -f "$SM/lib/src.txt" ]; then
  ( cd "$SM" && "$R" write --check full_suite=passed ) >/dev/null
  assert_eq "0 ok" "$(verdict "$SM")" "a repo with a submodule still gets a valid receipt"
  printf 'two\n' >> "$SM/lib/src.txt"
  assert_eq "1 fingerprint-mismatch" "$(verdict "$SM")" \
    "editing a file inside a submodule invalidates the receipt"
  git -C "$SM/lib" checkout -q -- src.txt; printf 'new\n' > "$SM/lib/added.txt"
  assert_eq "1 fingerprint-mismatch" "$(verdict "$SM")" \
    "an untracked file inside a submodule invalidates the receipt"
  rm -f "$SM/lib/added.txt"
  assert_eq "0 ok" "$(verdict "$SM")" "restoring the submodule restores the receipt"
else
  fail "submodule fixture could not be built"
fi

# --- base moved --------------------------------------------------------------
G=$(new_repo base)
( cd "$G" && git branch -q base-ref && "$R" write --check full_suite=passed --base base-ref ) >/dev/null
( cd "$G" && git checkout -q base-ref && printf 'moved\n' > other.txt \
    && git add other.txt && git commit -qm "base advances" && git checkout -q - ) >/dev/null 2>&1
assert_eq "1 base-moved" "$(verdict "$G")" \
  "the base advancing invalidates the receipt"

# A receipt written without a base makes no claim about one, so a moving base
# must not invalidate it. Otherwise every caller would be forced to pass --base.
H=$(new_repo nobase)
( cd "$H" && git branch -q base-ref && "$R" write --check full_suite=passed ) >/dev/null
( cd "$H" && git checkout -q base-ref && printf 'moved\n' > other.txt \
    && git add other.txt && git commit -qm "base advances" && git checkout -q - ) >/dev/null 2>&1
assert_eq "0 ok" "$(verdict "$H")" \
  "a receipt with no recorded base is not invalidated by the base moving"

# --- dependency changed ------------------------------------------------------
I=$(new_repo deps)
printf 'lock-v1\n' > "$I/uv.lock"
( cd "$I" && git add uv.lock && git commit -qm lock ) >/dev/null
( cd "$I" && "$R" write --check full_suite=passed --dep uv.lock ) >/dev/null
printf 'lock-v2\n' > "$I/uv.lock"
res=$(verdict "$I")
case "$res" in
  "1 dependency-changed") pass "a changed lockfile invalidates the receipt" ;;
  # A lockfile edit is also a tracked modification, so fingerprint-mismatch is a
  # correct refusal too — both are non-zero, which is what actually matters.
  "1 fingerprint-mismatch") pass "a changed lockfile invalidates the receipt (via fingerprint)" ;;
  *) fail "a changed lockfile invalidates the receipt" "got: $res" ;;
esac

# A DELETED dependency must not vanish from the comparison.
J=$(new_repo depgone)
printf 'lock\n' > "$J/uv.lock"
( cd "$J" && git add uv.lock && git commit -qm lock && "$R" write --check full_suite=passed --dep uv.lock ) >/dev/null
( cd "$J" && git rm -q uv.lock && git commit -qm "drop lock" ) >/dev/null
res=$(verdict "$J")
case "$res" in
  1\ *) pass "a deleted dependency invalidates the receipt ($res)" ;;
  *) fail "a deleted dependency invalidates the receipt" "got: $res" ;;
esac

# The two cases above both ALSO move the fingerprint, so either refusal is
# correct and neither proves the dependency comparison itself runs. Isolate it:
# a gitignored lockfile is excluded from the fingerprint by construction, so only
# the dependency check can refuse here. Without this the whole dependency path
# could be dead code and every test above would still pass.
I2=$(new_repo depisolated)
( cd "$I2" && printf 'vendor.lock\n' > .gitignore && git add .gitignore && git commit -qm ignore ) >/dev/null
printf 'lock-v1\n' > "$I2/vendor.lock"
( cd "$I2" && "$R" write --check full_suite=passed --dep vendor.lock ) >/dev/null
assert_eq "0 ok" "$(verdict "$I2")" "an unchanged ignored dependency leaves the receipt valid"
printf 'lock-v2\n' > "$I2/vendor.lock"
assert_eq "1 dependency-changed" "$(verdict "$I2")" \
  "a changed dependency is refused by the dependency check specifically"
rm "$I2/vendor.lock"
assert_eq "1 dependency-changed" "$(verdict "$I2")" \
  "a deleted dependency is refused by the dependency check specifically"

# --- wrong repo --------------------------------------------------------------
# A receipt copied into another checkout describes a tree this one cannot vouch
# for, even when the fingerprints coincidentally agree — which they do here,
# because both fixtures were built identically.
K=$(new_repo origin-repo)
L=$(new_repo other-repo)
( cd "$K" && "$R" write --check full_suite=passed ) >/dev/null
mkdir -p "$L/.git/ensemble" && cp "$K/.git/ensemble/receipt.json" "$L/.git/ensemble/receipt.json"
assert_eq "1 wrong-repo" "$(verdict "$L")" \
  "a receipt from another checkout is refused"

# --- expired -----------------------------------------------------------------
# Backdated rather than slept: deterministic, and the clock is the point.
M=$(new_repo expiry)
( cd "$M" && "$R" write --check full_suite=passed ) >/dev/null
python3 - "$M/.git/ensemble/receipt.json" <<'PY'
import json, sys, time, calendar
p = sys.argv[1]
r = json.load(open(p))
r['written_at'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(time.time() - 7200))
json.dump(r, open(p, 'w'), indent=2, sort_keys=True)
PY
assert_eq "1 expired" "$(verdict "$M" --ttl 60)" \
  "a receipt older than the TTL is refused"
assert_eq "0 ok" "$(verdict "$M" --ttl 600)" \
  "the same receipt is accepted under a longer TTL"

# The default is a day: age stands in only for a toolchain that moved under an
# unchanged tree, and 120 minutes expired before most builds reached their ship.
assert_eq "0 ok" "$(verdict "$M")" \
  "a two-hour-old receipt is valid under the default TTL"
assert_eq "1 expired" "$(ENSEMBLE_RECEIPT_TTL_MINUTES=60 verdict "$M")" \
  "ENSEMBLE_RECEIPT_TTL_MINUTES still overrides the default"
python3 - "$M/.git/ensemble/receipt.json" <<'PY'
import json, sys, time
p = sys.argv[1]
r = json.load(open(p))
r['written_at'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(time.time() - 25 * 3600))
json.dump(r, open(p, 'w'), indent=2, sort_keys=True)
PY
assert_eq "1 expired" "$(verdict "$M")" \
  "a receipt older than a day is refused under the default TTL"

# --- required check not recorded ---------------------------------------------
N=$(new_repo requires)
( cd "$N" && "$R" write --check full_suite=passed ) >/dev/null
assert_eq "1 check-not-recorded" "$(verdict "$N" --requires lint)" \
  "asking for a check the receipt never recorded is refused"
assert_eq "0 ok" "$(verdict "$N" --requires full_suite)" \
  "asking only for what was recorded succeeds"

# --- malformed ---------------------------------------------------------------
# Must never crash and must never pass. A half-written or hand-edited receipt is
# the case where a false positive is silent.
O=$(new_repo malformed)
( cd "$O" && "$R" write --check full_suite=passed ) >/dev/null
printf '{"schema": 1, "source_fing' > "$O/.git/ensemble/receipt.json"
assert_eq "1 malformed" "$(verdict "$O")" "a truncated receipt is refused, not crashed on"
printf 'not json at all\n' > "$O/.git/ensemble/receipt.json"
assert_eq "1 malformed" "$(verdict "$O")" "a non-JSON receipt is refused"
printf '{"schema": 99}\n' > "$O/.git/ensemble/receipt.json"
assert_eq "1 malformed" "$(verdict "$O")" "an unknown schema version is refused"

# --- only `passed` is recordable ---------------------------------------------
# Keeps "a receipt exists" and "something passed" the same statement, so no
# consumer has to check both.
P=$(new_repo failed)
if ( cd "$P" && "$R" write --check full_suite=failed ) >/dev/null 2>&1; then
  fail "recording a failed check is refused"
else
  pass "recording a failed check is refused"
fi

# --- writes accumulate on an unchanged tree ----------------------------------
# The field failure: /en-build proved the full suite, then /en-ship wrote its own
# receipt seconds later on the identical tree and the write CLOBBERED it. The
# project's pre-push hook then asked for full_suite, got check-not-recorded, and
# re-ran the whole suite the build had just paid for.
M=$(new_repo merge)
( cd "$M" && "$R" write --check full_suite=passed --check lint=passed --check unit=passed \
      --base HEAD --by en-build ) >/dev/null
( cd "$M" && "$R" write --check lint=passed --check targeted_tests=passed --by en-ship ) >/dev/null
merged=$( cd "$M" && "$R" show --json | python3 -c 'import json,sys; print(",".join(sorted(json.load(sys.stdin)["checks"])))' )
assert_eq "full_suite,lint,targeted_tests,unit" "$merged" \
  "a second write adds its checks instead of erasing the first writer's"
rc=0; ( cd "$M" && "$R" verify --requires lint,full_suite ) >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 0 ] \
  && pass "full_suite survives a later targeted-tests write, so the hook can still skip" \
  || fail "full_suite must survive a later write on the same tree" "verify exited $rc"

# Both writers are named, so a skip is still attributable.
by=$( cd "$M" && "$R" show --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["written_by"])' )
assert_eq "en-build+en-ship" "$by" "the merged receipt names every writer"

# A base recorded by the first writer is not dropped by a write that omits --base;
# losing it would silently disable the base-moved check.
base=$( cd "$M" && "$R" show --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["base_ref"])' )
assert_eq "HEAD" "$base" "an earlier --base survives a later write that names none"

# --- merging NEVER crosses a tree change -------------------------------------
# This is the half that makes the merge safe. Prior checks describe code that is
# no longer here, so they must not be carried forward on any pretext.
X=$(new_repo mergefence)
( cd "$X" && "$R" write --check full_suite=passed --by en-build ) >/dev/null
printf 'two\n' >> "$X/src.txt"
( cd "$X" && "$R" write --check targeted_tests=passed --by en-ship ) >/dev/null
after=$( cd "$X" && "$R" show --json | python3 -c 'import json,sys; print(",".join(sorted(json.load(sys.stdin)["checks"])))' )
assert_eq "targeted_tests" "$after" "a changed tree replaces the receipt instead of merging into it"

# --- a re-write cannot renew an expiring receipt -----------------------------
# Refreshing written_at on every write would let a one-second lint check renew an
# hour-old suite result indefinitely, which is the TTL defeated by bookkeeping.
A=$(new_repo ageing)
( cd "$A" && "$R" write --check full_suite=passed --by en-build ) >/dev/null
python3 - "$A/.git/ensemble/receipt.json" <<'INNER'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
d['written_at'] = '2020-01-01T00:00:00Z'
json.dump(d, open(p, 'w'))
INNER
( cd "$A" && "$R" write --check lint=passed --by en-ship ) >/dev/null
aged=$( cd "$A" && "$R" show --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["written_at"])' )
assert_eq "2020-01-01T00:00:00Z" "$aged" "the merged receipt keeps the OLDEST written_at"
assert_eq "1 expired" "$(verdict "$A")" "an aged receipt stays expired after a fresh cheap write"

# --- --json shape ------------------------------------------------------------
Q=$(new_repo jsonshape)
( cd "$Q" && "$R" write --check full_suite=passed --by en-ship ) >/dev/null
shape=$( cd "$Q" && "$R" verify --json 2>/dev/null | python3 -c 'import json,sys
d=json.load(sys.stdin)
print(",".join(k for k in ("valid","reason","checks","age_seconds","written_by") if k in d))')
assert_eq "valid,reason,checks,age_seconds,written_by" "$shape" \
  "verify --json carries the documented fields"

# --- the plan's stated assumption, checked -----------------------------------
# EN15 assumes hashing untracked non-ignored files is cheap. A repo with many
# large untracked files falsifies it. This is a sanity bound, not a benchmark:
# it fails only if the cost has become obviously wrong.
T=$(new_repo timing)
i=0; while [ "$i" -lt 200 ]; do printf 'padding line %s\n' "$i" > "$T/untracked-$i.txt"; i=$((i + 1)); done
start=$(date +%s)
( cd "$T" && "$R" write --check full_suite=passed ) >/dev/null
elapsed=$(( $(date +%s) - start ))
if [ "$elapsed" -le 20 ]; then
  pass "fingerprinting 200 untracked files stays within a sane bound (${elapsed}s)"
else
  fail "fingerprinting 200 untracked files stays within a sane bound" \
       "took ${elapsed}s — EN15's cheap-hashing assumption is falsified; record the set, not the contents"
fi

# --- receipt hits and misses are recorded (EN17 U6) --------------------------
# The whole point of the receipt is skipping a suite the tree already proved, so
# "did it hit" needs evidence. The exit code is the contract /en-build and
# /en-ship branch on, and 1 and 2 mean different things to them, so every
# assertion below checks the code alongside the event.
RM="$REPO_ROOT/skills/en-build/scripts/ensemble-run-metrics"
export ENSEMBLE_ANALYTICS_DIR="$WORK/analytics"
# These scenarios test how the helpers find the open run, so the scratch
# ledger tests/run.sh exports for every test would mask exactly that.
unset ENSEMBLE_RUN_LEDGER
RD=$(new_repo recorded)
led() { ( cd "$RD" && bash "$RM" "$@" ); }
rcp() { ( cd "$RD" && "$R" "$@" ); }
nev() { grep -c '"kind":"receipt"' "$RL" || true; }
last() { grep '"kind":"receipt"' "$RL" | tail -1; }

RL=$(led start --skill en-build)

rcp write --check unit=passed --check full_suite=passed >/dev/null 2>&1
assert_exit_code 0 $? "a write inside a run still exits 0"
assert_eq "1" "$(nev)" "and records one receipt event"
e=$(last)
assert_eq "write" "$(printf '%s' "$e" | jq -r '.op')" "the event names the operation"
assert_eq "full_suite unit" "$(printf '%s' "$e" | jq -r '.checks | sort | join(" ")')" \
  "and the checks it recorded"

rcp verify --requires full_suite >/dev/null 2>&1
assert_exit_code 0 $? "a valid receipt still exits 0"
e=$(last)
assert_eq "verify" "$(printf '%s' "$e" | jq -r '.op')"     "the verify is recorded"
assert_eq "hit"    "$(printf '%s' "$e" | jq -r '.result')" "as a hit"
assert_eq "ok"     "$(printf '%s' "$e" | jq -r '.reason')" "with the ok reason"
assert_eq "true"   "$(printf '%s' "$e" | jq -r '.age_s >= 0')" "and a non-negative age"

# Each miss keeps its own exit code and its own reason from the published enum.
( cd "$RD" && printf 'two\n' >> src.txt )
rcp verify --requires full_suite >/dev/null 2>&1
assert_exit_code 1 $? "a changed tree still exits 1"
assert_eq "miss" "$(last | jq -r '.result')" "and records a miss"
assert_eq "fingerprint-mismatch" "$(last | jq -r '.reason')" "naming the reason verbatim"
( cd "$RD" && git checkout -q -- src.txt )

rcp verify --requires nothing-recorded >/dev/null 2>&1
assert_exit_code 1 $? "an unrecorded check still exits 1"
assert_eq "check-not-recorded" "$(last | jq -r '.reason')" "and records that reason"

# Backdated, not raced: `--ttl 0` expires only an age above zero, and a fast
# runner wrote and verified within the same second (CI, 2026-10-19).
python3 - "$RD/.git/ensemble/receipt.json" <<'PY'
import json, sys, time
p = sys.argv[1]
r = json.load(open(p))
r['written_at'] = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(time.time() - 120))
json.dump(r, open(p, 'w'), indent=2, sort_keys=True)
PY
rcp verify --ttl 1 >/dev/null 2>&1
assert_exit_code 1 $? "an expired receipt still exits 1"
assert_eq "expired" "$(last | jq -r '.reason')" "and records expired"

# No receipt at all is exit 2, which is a DIFFERENT signal from exit 1 to every
# caller, so it is asserted on its own.
NR=$(new_repo norecord)
nled() { ( cd "$NR" && bash "$RM" "$@" ); }
NL=$(nled start --skill en-ship)
( cd "$NR" && "$R" verify ) >/dev/null 2>&1
assert_exit_code 2 $? "a missing receipt still exits 2"
assert_eq "no-receipt" "$(grep '"kind":"receipt"' "$NL" | tail -1 | jq -r '.reason')" \
  "and records no-receipt rather than a generic miss"
nled finish "$NL"

# `show` reads and prints; measuring a read of a read is noise.
before=$(nev)
rcp show >/dev/null 2>&1
assert_eq "$before" "$(nev)" "show records nothing"

# Two operations in one run, in order.
assert_eq "true" "$(jq -rs '[.[] | select(.kind=="receipt") | .op] | length >= 2' "$RL")" \
  "a write and a verify both land in one ledger"

# Outside a run: every exit code and every byte of stdout unchanged.
# age_seconds legitimately advances between two calls, so it is normalised out;
# everything else in the envelope must be byte-identical.
noage() { printf '%s' "$1" | jq -Sc 'del(.age_seconds)'; }
# CAPTURED BEFORE THE RUN CLOSES. Both captures used to sit after `led finish`,
# so the in-run case was never exercised and a recorder leaking a whole JSON
# line into the stdout /en-build parses passed this assertion by name.
in_run_out=$( cd "$RD" && "$R" verify --json 2>/dev/null ); in_rc=$?
# That verify was inside the run, so it recorded. Baseline the count here, so
# the closed-run assertion below measures the closed run and nothing else.
closed_base=$(nev)
led finish "$RL"
no_run_out=$( cd "$RD" && "$R" verify --json 2>/dev/null ); no_rc=$?
assert_eq "$(noage "$in_run_out")" "$(noage "$no_run_out")" \
  "stdout is identical whether or not a run is open"
assert_eq "$in_rc" "$no_rc" "and so is the exit code"
assert_eq "$closed_base" "$(nev)" "nothing is recorded once the run has closed"

# --- a same-size edit in the second of the last commit ----------------------
# git re-hashes an entry whose mtime is not older than the index file ("racily
# clean"). The fingerprint copies the index; a plain cp gave the copy a fresh
# mtime, git trusted the stale stat and hashed the OLD content, and write and
# verify disagreed on 10 of 25 measured runs (0 of 25 with cp -p). git smudges
# racy entries itself, so pinning stats from a shell does not reproduce it; the
# real sequence does, so it runs 12 times: with the bug, 12 clean runs in a row
# is about a 0.2% chance (0.6^12).
racy_bad=0
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
  d=$(new_repo "racy$i")
  ( cd "$d" && printf 'two\n' > src.txt && "$R" write --check lint=passed --by test >/dev/null 2>&1 \
      && "$R" verify --requires lint >/dev/null 2>&1 ) || racy_bad=$((racy_bad + 1))
done
assert_eq 0 "$racy_bad" "a same-size edit right after a commit verifies against its own receipt (12 runs)"

# Immediate QA needs proof from one Build. The outer Ship receipt still merges.
Q=$(new_repo qa)
qgit() { git -C "$Q" "$@"; }
qgit update-ref refs/remotes/origin/main HEAD
qgit symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
export ENSEMBLE_QA_ENV_ID="fixture-pinned-runtime"
qfile="$Q/.git/ensemble/receipt.json"
cat > "$Q/AGENTS.md" <<'MAP'
- **Test:** `node --test`
- **Lint:** `<unset>`
- **Typecheck:** `<unset>`
MAP
qwrite() { (cd "$Q" && "$R" write --qa-run build.1 --base origin/main --by en-build --check unit=passed "$@") >/dev/null 2>&1; }
qverify() { verdict "$Q" --qa-run build.1 --base origin/main --requires "$1,unit" "${@:2}"; }
(cd "$Q" && "$R" write --by en-review --check lint=passed) >/dev/null
qwrite --check full_suite=passed
assert_eq "1 check-not-recorded" "$(qverify full_suite,lint)" "Review lint cannot complete Build proof"
assert_eq "0 ok" "$(verdict "$Q" --requires full_suite,lint)" "Ship keeps the ordinary union"
qwrite --check full_suite=passed --check lint=passed
assert_eq "0 ok" "$(qverify full_suite,lint)" "proof includes this write's checks"
assert_eq "1 check-not-recorded" "$(verdict "$Q" --qa-run other --base origin/main --requires full_suite,unit)" "wrong Build"
assert_eq "1 check-not-recorded" "$(ENSEMBLE_QA_ENV_ID=other qverify full_suite)" "wrong runtime"
assert_eq "1 check-not-recorded" "$(qverify full_suite,full_suite)" "duplicate requirement"
assert_eq "1 check-not-recorded" "$(qverify lint)" "no full suite requested"
assert_eq "1 check-not-recorded" "$(verdict "$Q" --qa-run build.1 --requires full_suite)" "base is mandatory"
if grep -qF "$ENSEMBLE_QA_ENV_ID" "$qfile"; then fail "runtime ID exposed"; else pass "runtime ID stays private"; fi
cp "$qfile" "$WORK/saved"
# Freeze Python's wall clock for a deterministic boundary without a production override.
mkdir -p "$WORK/clock"
echo 'import time, os; time.time = lambda: float(os.environ["NOW"])' > "$WORK/clock/sitecustomize.py"
stamp=$(jq -r '.qa_proof.written_at | fromdateiso8601' "$qfile" 2>/dev/null || echo 0)
at_age() { PYTHONPATH="$WORK/clock" NOW=$((stamp + $1)) qverify full_suite "${@:2}"; }
assert_eq "0 ok" "$(at_age 900)" "15 minutes inclusive"
assert_eq "1 check-not-recorded" "$(at_age 901)" "older proof expires"
assert_eq "1 check-not-recorded" "$(at_age -1)" "future proof refused"
assert_eq "1 expired" "$(at_age 121 --ttl 2)" "stricter ordinary TTL wins"
for change in '.qa_proof = []' '.qa_proof.written_at = "bad"' '.qa_proof.dependency_hashes = null' '.qa_proof.checks = {}'; do
  jq "$change" "$WORK/saved" > "$qfile"
  assert_eq "1 check-not-recorded" "$(qverify full_suite)" "invalid proof ($change)"
  assert_eq "0 ok" "$(verdict "$Q" --requires full_suite)" "ordinary checks ignore $change"
done
cp "$WORK/saved" "$qfile"
qgit update-ref refs/remotes/origin/other HEAD
qgit symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/other
assert_eq "1 check-not-recorded" "$(qverify full_suite)" "default ref changed at identical SHA"
qgit symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
qgit commit -qm empty --allow-empty
assert_eq "1 check-not-recorded" "$(qverify full_suite)" "same tree at different HEAD"
qwrite --check full_suite=passed
(cd "$Q" && "$R" write --by en-review --check lint=passed) >/dev/null
assert_eq "1 check-not-recorded" "$(qverify full_suite)" "ordinary write drops proof"
for invalid in '--check targeted_tests=passed' '--check full_suite=passed --by en-review' \
    '--check full_suite=passed --check full_suite=passed' '--check full_suite=passed --check red_test=passed'; do
  if qwrite $invalid; then fail "accepted $invalid"; else pass "no QA proof for $invalid"; fi
done
if ENSEMBLE_QA_ENV_ID= qwrite --check full_suite=passed; then fail "empty runtime"; else pass "runtime required"; fi
mkdir "$Q/pkg"
echo lock > "$Q/pkg/yarn.lock"
chmod 000 "$Q/pkg/yarn.lock"
if qwrite --check full_suite=passed --dep pkg/yarn.lock; then fail "unreadable lock"; else pass "refuse unreadable locks"; fi
chmod 600 "$Q/pkg/yarn.lock"
if qwrite --check full_suite=passed; then fail "missing lock"; else pass "must name every lock"; fi
qwrite --check full_suite=passed --dep pkg/yarn.lock
assert_eq "0 ok" "$(qverify full_suite)" "untracked nested lock included"
jq '.qa_proof.dependency_hashes = {}' "$qfile" > "$WORK/missing" && cp "$WORK/missing" "$qfile"
assert_eq "1 check-not-recorded" "$(qverify full_suite)" "stored membership rechecked"
rm "$Q/pkg/yarn.lock"; ln -s ../src.txt "$Q/pkg/yarn.lock"
if qwrite --check full_suite=passed --dep pkg/yarn.lock; then fail "symlink"; else pass "no symlink lock"; fi
rm "$Q/pkg/yarn.lock"
qwrite --check full_suite=passed
mkdir "$WORK/fail-list"
cat > "$WORK/fail-list/git" <<'GIT'
#!/bin/sh
[ "$*" != "ls-files -z --cached --others --exclude-standard" ] || exit 1
exec "$REAL_GIT" "$@"
GIT
chmod +x "$WORK/fail-list/git"
export REAL_GIT=$(command -v git)
# Empty on purpose. Swallowing a failed listing would otherwise also look like a missing lock.
assert_eq "0 ok" "$(qverify full_suite)" "empty lock set normally qualifies"
assert_eq "0 ok" "$(PATH="$WORK/fail-list:$PATH" verdict "$Q" --requires full_suite)" "listing failure leaves ordinary fingerprint intact"
assert_eq "1 check-not-recorded" "$(PATH="$WORK/fail-list:$PATH" qverify full_suite)" "enumeration error is not an empty set"
if PATH="$WORK/fail-list:$PATH" qwrite --check full_suite=passed; then fail "failed listing"; else pass "listing required at write"; fi
report
