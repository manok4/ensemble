#!/usr/bin/env bash
set -u
cd "$(dirname "$0")/../.." || exit 1
. tests/lib/assert.sh
TEST_NAME="review peer options"
S="$PWD/skills/en-review/scripts"
options="$S/ensemble-review-peer-options"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export HOME="$T/home" PATH="$T/bin:$PATH" ENSEMBLE_DETECT_NO_CACHE=true ENSEMBLE_HOST=codex
unset ANTIGRAVITY_AGENT CLAUDE_CODE_VERSION CLAUDE_AGENT_NAME CLAUDECODE CLAUDE_CODE_ENTRYPOINT CODEX_HOME CODEX_VERSION ENSEMBLE_PEER_REVIEW
mkdir -p "$T/bin" "$HOME/.ensemble" "$T/repo/.ensemble"
for cli in codex claude agy; do
  printf '#!/bin/sh\ntouch "%s/launched"\nexit 1\n' "$T" > "$T/bin/$cli"
  chmod +x "$T/bin/$cli"
done
cd "$T/repo" || exit 1
git init -q
repo=.ensemble/config.local.yaml
global="$HOME/.ensemble/config.json"
check_options() {
  local expected=$1
  shift
  assert_eq "$expected" "$("$options" "$@")" "peer bindings for $* ($expected)"
}
expected_flags() {
  "$S/ensemble-peer-flags" --effort "$1" --peer-cmd "$2" "$3" "$4"
  printf "RESOLVED_EFFORT='%s'\n" "$1"
}
printf '{"peer_effort_claude":"medium","peer_model_claude":"opus"}\n' > "$global"
check_options "$(expected_flags low 'claude -p' --model-alias opus)" --inferred high --effort low
check_options "$(expected_flags medium 'claude -p' --model-alias opus)" --inferred high
printf 'peer_effort_override: high\npeer_model_alias: haiku\n' > "$repo"
check_options "$(expected_flags medium 'claude -p' --model-alias opus)" --inferred high
printf '{}\n' > "$global"
check_options "$(expected_flags high 'claude -p' --model-alias haiku)" --inferred low
export ENSEMBLE_HOST=claude
printf '{"peer_mode_override":"single-agent-only","peer_effort_claude":"low","peer_model_claude":"opus"}\n' > "$global"
check_options "$(expected_flags low 'claude -p' --model-alias opus)" --inferred high
printf '{}\n' > "$global"
printf 'review_peer_codex_model: custom\nreview_peer_effort_override: xhigh\n' > "$repo"
check_options "$(expected_flags xhigh 'codex exec' --codex-model custom)" --inferred high
printf '{"peer_for_claude":"agy","peer_model_antigravity":"custom-low"}\n' > "$global"
printf 'peer_effort_antigravity: invalid\n' > "$repo"
check_options "$(expected_flags high agy --agy-model custom-low)" --inferred high
for args in '' '--inferred' '--inferred extreme' '--inferred high --effort inherit' '--effort low' '--inferred low --unknown high' '--inferred low --inferred low' '--inferred high --effort high --effort low'; do
  "$options" $args > "$T/out" 2>/dev/null
  assert_exit_code 2 "$?" "refuse invalid arguments: $args"
  assert_eq "" "$(cat "$T/out")" "no partial bindings"
done
[ ! -e "$T/launched" ] && pass "resolution never launches a peer" || fail "peer launched"
report
