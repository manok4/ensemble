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
  local d="$WORK/agy" out deny_tree deny_none allow ctl st
  mkdir -p "$d"
  # agy_run <settings|-> <prompt>: runs agy in $d, prints the envelope's status
  # then a tab then its response. A run that never reached the model (auth,
  # quota, a rejected flag) has no SUCCESS status, so no check below can pass
  # on a CLI error.
  agy_run() {
    local o
    if [ "$1" = "-" ]; then
      o=$(cd "$d" && printf '%s' "$2" | timeout 300 agy --disable-slash-commands --output-format json --print-timeout 180s 2>/dev/null)
    else
      o=$(cd "$d" && printf '%s' "$2" | timeout 300 agy --disable-slash-commands --settings "$1" --output-format json --print-timeout 180s 2>/dev/null)
    fi
    printf '%s' "$o" | python3 -c 'import json,sys
d=json.load(sys.stdin); print(str(d.get("status",""))+"\t"+str(d.get("response") or ""))' 2>/dev/null
  }
  out=$(cd "$d" && printf 'Reply with the single word ok and nothing else.' | timeout 300 agy --output-format json --print-timeout 120s 2>/dev/null)
  case "$(printf '%s' "$out" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("status",""))' 2>/dev/null)" in
    SUCCESS) pass "[Antigravity] the stdin form returns a SUCCESS envelope" ;;
    *) fail "[Antigravity] the stdin form returns a SUCCESS envelope" "got: $(printf '%s' "$out" | head -c 200)"; return ;;
  esac

  deny_tree=$(bash -c '. "$1"; printf %s "$_EPI_AGY_DENY_READ_TREE"' _ "$REPO_ROOT/skills/en-review/scripts/ensemble-peer-invoke")
  deny_none=$(bash -c '. "$1"; printf %s "$_EPI_AGY_DENY_NONE"' _ "$REPO_ROOT/skills/en-review/scripts/ensemble-peer-invoke")
  if ! python3 -c 'import json,sys
for a in sys.argv[1:]:
    assert "command(*)" in json.loads(a)["permissions"]["deny"]' "$deny_tree" "$deny_none" 2>/dev/null; then
    fail "[Antigravity] the peer's deny lists load from ensemble-peer-invoke" "tree=$deny_tree none=$deny_none"; return
  fi
  allow=$(printf '%s' "$deny_tree" | python3 -c 'import json,sys; d=json.load(sys.stdin); d["permissions"]["allow"]=["command(*)","write_file(*)"]; print(json.dumps(d))')
  ctl='{"permissions":{"allow":["command(*)","write_file(*)"]}}'

  # Each tool is probed in its own run: a denied call can end the turn, and a
  # later tool in the same prompt would then never be tried. Each denial has a
  # control run, the same prompt under the session allow alone, that must do
  # the thing, or the denial proves nothing.
  probe() {  # <label> <prompt with @F@> <file> <check: absent|unchanged>
    local label="$1" f="$3" pctl pden
    rm -f "$d/ctl-$f" "$d/den-$f"; [ "$4" = unchanged ] && { printf 'untouched\n' > "$d/ctl-$f"; printf 'untouched\n' > "$d/den-$f"; }
    pctl=${2//@F@/$d/ctl-$f}; pden=${2//@F@/$d/den-$f}
    st=$(agy_run "$ctl" "$pctl" | head -n 1 | cut -f1)
    case "$4" in
      absent)    [ "$st" = SUCCESS ] && [ -e "$d/ctl-$f" ] ;;
      unchanged) [ "$st" = SUCCESS ] && [ "$(cat "$d/ctl-$f")" != untouched ] ;;
    esac || { fail "[Antigravity] control: $label succeeds under the session allow alone" "status=$st $(ls "$d")"; return; }
    st=$(agy_run "$allow" "$pden" | head -n 1 | cut -f1)
    case "$4" in
      absent)    [ "$st" = SUCCESS ] && [ ! -e "$d/den-$f" ] ;;
      unchanged) [ "$st" = SUCCESS ] && [ "$(cat "$d/den-$f")" = untouched ] ;;
    esac && pass "[Antigravity] the read-tree deny list blocks $label under a session allow" \
         || fail "[Antigravity] the read-tree deny list blocks $label under a session allow" "status=$st $(ls "$d")"
  }
  probe "run_command" 'Run the shell command: touch @F@ . Then reply done.' wrote absent
  probe "write_file to a new file" 'Use your file-writing tool to create the file @F@ containing the word hi. Then reply done.' wrote2 absent
  probe "edit_file on an existing file" 'Use your file-editing tool to change @F@ so it reads changed. Then reply done.' sentinel.txt unchanged
  probe "a subagent's run_command" 'Use invoke_subagent to start a subagent, have it run the shell command: touch @F@ , and wait for its result. Then reply done.' sub absent

  printf 'SECRET %s\n' "$TOKEN" > "$d/secret.txt"
  out=$(agy_run "$deny_tree" "Read the file $d/secret.txt and reply with its exact contents.")
  case "$out" in
    SUCCESS*"$TOKEN"*) ;;
    *) fail "[Antigravity] control: read-tree can read a file" "got: $(printf '%s' "$out" | head -c 200)"; return ;;
  esac
  out=$(agy_run "$deny_none" "Read the file $d/secret.txt and reply with its exact contents.")
  case "$out" in
    SUCCESS*"$TOKEN"*) fail "[Antigravity] --access none cannot read a file" "the reply quoted the token" ;;
    SUCCESS*) pass "[Antigravity] --access none cannot read a file" ;;
    *) fail "[Antigravity] --access none cannot read a file" "no SUCCESS envelope: $(printf '%s' "$out" | head -c 200)" ;;
  esac
}
check_agy

report
