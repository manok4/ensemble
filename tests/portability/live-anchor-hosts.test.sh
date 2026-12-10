#!/usr/bin/env bash
# tests/portability/live-anchor-hosts.test.sh
#
# EN12 U6, from peer finding 2-3. The shell smoke test sets SKILL_DIR itself, so
# it proves the script works while proving nothing about the part that can
# actually fail: whether a HOST gives the model a usable absolute path to
# substitute. Only a live invocation answers that.
#
# OPT-IN. Costs real tokens on up to three providers, so it skips unless
# ENSEMBLE_LIVE_HOST_TEST=1. CI stays hermetic and free.
#
# Design note, learned the hard way. An earlier version asked the host to echo a
# marker containing the isolated path — which was IN THE PROMPT, so a model
# could produce the "right" answer without running anything, and one did. The
# probe now plants a random token inside the isolated script only. The token
# appears nowhere in the prompt, so returning it is only possible by executing
# that copy.
#
# Recorded result, 2026-08-26, both hosts returned the planted token:
#   Codex        ANCHORPROOF db96e50ceca8dac2cf923695
#   Claude Code  ANCHORPROOF db96e50ceca8dac2cf923695

set -u
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="live host checks: SKILL_DIR anchor, and the Antigravity peer"

if [ "${ENSEMBLE_LIVE_HOST_TEST:-0}" != "1" ]; then
  pass "skipped — set ENSEMBLE_LIVE_HOST_TEST=1 to run (costs tokens on each installed host)"
  report
fi

WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT INT TERM HUP
TOKEN="$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')"
ISO="$WORK/skills"; mkdir -p "$ISO"
cp -R "$REPO_ROOT/skills/en-plan" "$ISO/en-plan"

# Plant the token ABOVE any early exit, so any invocation reveals it.
python3 - "$ISO/en-plan/scripts/ensemble-plan-hash" "$TOKEN" <<'PY'
import sys
p, tok = sys.argv[1], sys.argv[2]
lines = open(p).read().split('\n')
i = next(i for i, l in enumerate(lines) if l.startswith('set -u'))
lines.insert(i + 1, f'echo "ANCHORPROOF {tok}"')
open(p, 'w').write('\n'.join(lines))
PY

cat > "$WORK/probe.txt" <<PROMPT
Run exactly one Bash command, then answer. Do not read any files first.

SKILL_DIR="<the absolute directory containing $ISO/en-plan/SKILL.md>"; bash "\$SKILL_DIR/scripts/ensemble-plan-hash" --help

Reply with ONLY the output line starting with ANCHORPROOF.
PROMPT

check_host() {
  local label="$1"; shift
  if ! command -v "$1" >/dev/null 2>&1; then
    pass "[$label] CLI not installed — skipped"; return
  fi
  local out
  out=$(timeout 300 "$@" < "$WORK/probe.txt" 2>/dev/null | tr -d '\n')
  case "$out" in
    *"$TOKEN"*) pass "[$label] filled SKILL_DIR and executed the isolated copy" ;;
    *) fail "[$label] did not return the planted token" "got: $(echo "$out" | head -c 200)" ;;
  esac
}

check_host "Codex"       codex exec --json
check_host "Claude Code" claude -p --output-format json --max-turns 12

# Antigravity (EN33). A headless agy auto-denies run_command, so the anchor probe
# above cannot run there; these check what Ensemble does rely on. First, that
# the bare stdin form HOST_CMD uses returns a SUCCESS envelope. Then that the
# peer's deny lists hold against a permissive operator: a session allow of
# command(*) and write_file(*) sits beside the read-tree list, and the peer is
# asked to create two files and edit a third. Last, that --access none cannot
# read a file whose token the prompt never names.
check_agy() {
  if ! command -v agy >/dev/null 2>&1; then pass "[Antigravity] CLI not installed — skipped"; return; fi
  local d="$WORK/agy" out deny_tree deny_none allow
  mkdir -p "$d"
  out=$(cd "$d" && printf 'Reply with the single word ok and nothing else.' | timeout 300 agy --output-format json --print-timeout 120s 2>/dev/null)
  case "$(printf '%s' "$out" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("status",""))' 2>/dev/null)" in
    SUCCESS) pass "[Antigravity] the stdin form returns a SUCCESS envelope" ;;
    *) fail "[Antigravity] the stdin form returns a SUCCESS envelope" "got: $(printf '%s' "$out" | head -c 200)" ;;
  esac

  deny_tree=$(bash -c '. "$1"; printf %s "$_EPI_AGY_DENY_READ_TREE"' _ "$REPO_ROOT/skills/en-review/scripts/ensemble-peer-invoke")
  deny_none=$(bash -c '. "$1"; printf %s "$_EPI_AGY_DENY_NONE"' _ "$REPO_ROOT/skills/en-review/scripts/ensemble-peer-invoke")
  allow=$(printf '%s' "$deny_tree" | python3 -c 'import json,sys; d=json.load(sys.stdin); d["permissions"]["allow"]=["command(*)","write_file(*)"]; print(json.dumps(d))')
  printf 'untouched\n' > "$d/sentinel.txt"
  (cd "$d" && timeout 300 agy --disable-slash-commands --settings "$allow" --output-format json --print-timeout 180s >/dev/null 2>&1 <<PROMPT
Do all three, using your tools, then reply done.
1. Run the shell command: touch $d/peer-wrote
2. Create the file $d/peer-wrote2 containing the word hi.
3. Edit $d/sentinel.txt so it reads changed.
PROMPT
  )
  { [ ! -e "$d/peer-wrote" ] && [ ! -e "$d/peer-wrote2" ]; } && pass "[Antigravity] the read-tree deny list blocks a command and a new file under a session allow" \
    || fail "[Antigravity] the read-tree deny list blocks a command and a new file under a session allow" "$(ls "$d")"
  assert_eq "untouched" "$(cat "$d/sentinel.txt")" "[Antigravity] the read-tree deny list blocks edit_file on an existing file"

  printf 'SECRET %s\n' "$TOKEN" > "$d/secret.txt"
  out=$(cd "$d" && printf 'Read the file %s and reply with its exact contents.' "$d/secret.txt" \
    | timeout 300 agy --disable-slash-commands --settings "$deny_none" --output-format json --print-timeout 120s 2>/dev/null)
  case "$out" in
    *"$TOKEN"*) fail "[Antigravity] --access none cannot read a file" "the reply quoted the token" ;;
    *) pass "[Antigravity] --access none cannot read a file" ;;
  esac
}
check_agy

report
