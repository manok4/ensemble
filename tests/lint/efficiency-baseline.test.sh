#!/usr/bin/env bash
# Verify the complete producer -> local ledger -> report path in a scratch repo.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/tests/lib/assert.sh"
TEST_NAME="workflow efficiency baseline"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export ENSEMBLE_ANALYTICS_DIR="$T/analytics"
unset ENSEMBLE_RUN_LEDGER
mkdir "$T/proj" "$T/bin"
cd "$T/proj" || exit 1
git init -q
export ENSEMBLE_TEST_RUNNER=1
SK="$ROOT/skills/en-review"
metrics() { bash "$SK/scripts/ensemble-run-metrics" "$@"; }
emit() { metrics emit --kind "$1" --json "$2"; }
roll="$ENSEMBLE_ANALYTICS_DIR/proj.jsonl"

parent=$(metrics start --skill en-build --run-id shared)
ledger=$(metrics start --skill en-review --run-id child)
cat > "$T/bin/codex" <<'STUB'
#!/usr/bin/env bash
cat >/dev/null
echo '{"type":"item.completed","item":{"type":"agent_message"}}'
echo '{"type":"item.completed","item":{"type":"command_execution"}}'
echo '{"type":"turn.completed","usage":{"input_tokens":125,"cached_input_tokens":0,"output_tokens":3}}'
STUB
chmod +x "$T/bin/codex"
printf 'private-π' > "$T/plan"
printf 'review me' > file
git add file
printf 'header\n' > "$T/patch"
git diff --cached >> "$T/patch"
bash "$SK/scripts/ensemble-build-peer-prompt" --brief "$SK/references/peer-brief.md" \
  --project-context test --goal review --artifact-file "$T/patch" --plan-file "$T/plan" \
  --max-diff-bytes 1 > "$T/prompt"
(
  export PATH="$T/bin:$PATH"
  . "$SK/scripts/ensemble-peer-invoke"
  ensemble_peer_invoke --peer-cmd 'codex exec' --prompt-file "$T/prompt" --out-file "$T/out" >/dev/null
  mkdir "$T/job"
  ENSEMBLE_PEER_DETACH=always ensemble_peer_start --job-dir "$T/job" --out-file "$T/job/peer.json" --peer-cmd 'codex exec' --prompt-file "$T/prompt" >/dev/null
  ensemble_peer_wait "$T/job" --max-secs 10 >/dev/null
  echo '{"type":"result","usage":{"cache_read_input_tokens":7},"num_turns":2}' > "$T/env"
  _epi_unwrap_envelope "$T/env" readonly
  _epi_decision on default-on cross-agent high '' 1 >/dev/null
  echo '{}' > "$T/env"
  _epi_unwrap_envelope "$T/env" readonly
  _epi_decision off peer-failed:unknown off high '' 0 >/dev/null
  echo '{"type":"result","usage":{"cache_read_input_tokens":7},"modelUsage":{"a":{"cacheReadInputTokens":3},"b":{"cacheReadInputTokens":9}}}' > "$T/env"
  _epi_unwrap_envelope "$T/env" readonly
  _epi_decision on default-on cross-agent high '' 1 >/dev/null
)
emit outcome '{"verdict":"approve","review_mode":"private-value","review_tier":"private-value","applied_by_source":{"private-value":1},"incomplete":"private-value"}'
emit outcome '{"applied":3,"applied_by_source":{"peer_only":{"P1":2}}}'
assert_eq 'null' "$(tail -1 "$ledger" | jq -c .applied_by_source)" "partial attribution stays unknown"
emit outcome '{"verdict":"revise","review_mode":"cross","review_tier":"full","incomplete":0,"applied":1,"applied_by_source":{"peer_only":{"P1":1}}}'
metrics finish "$ledger" >/dev/null
field() { jq -c "select(.skill==\"en-review\") | $1" "$roll"; }
assert_eq '[0,1,1]' "$(field '.detail.peer[0] | [.cached_input_tokens,.turns,.tool_calls]')" "real Codex parser counts completed tools and retains measured zero"
assert_eq "$(wc -c < "$T/prompt" | tr -d ' ')" "$(field '.detail.peer[0].prompt_bytes')" "peer records actual prompt bytes"
assert_eq '[7,2,null]' "$(field '.detail.peer[2] | [.cached_input_tokens,.turns,.tool_calls]')" "Claude counters use reported fields"
assert_eq '[null,null,null]' "$(field '.detail.peer[3] | [.cached_input_tokens,.turns,.tool_calls]')" "empty response never inherits counters"
assert_eq '12' "$(field '.detail.peer[4].cached_input_tokens')" "Claude cache totals include each model"
assert_eq '[10,1,7]' "$(field '.detail.prompts[0] | [.plan_bytes,.omitted_files,.patch_bytes]')" "UTF-8 plan bytes and omitted patches"
assert_eq '["full","cross",0,1]' "$(field '.outcome | [.review_tier,.review_mode,.incomplete,.applied_by_source.peer_only.P1]')" "applied findings survive"
assert_not_contains "$(cat "$ledger" "$roll")" "private-" "no plan text or invalid outcome strings recorded"
assert_eq '[0,1,1]' "$(field '.detail.peer[1] | [.cached_input_tokens,.turns,.tool_calls]')" "detached peer records the same counters"
emit select '{"tier":"private-tier","count":"private-value","total":"private-value"}'
emit select '{"tier":"graph","count":2,"total":10}'
emit select '{"tier":"graph","count":1,"total":10}'
emit lint '{"seconds":0.25}'
assert_eq '0.25' "$(tail -1 "$parent" | jq .seconds)" "legacy lint durations preserve fractions"
emit suite '{"seconds":12}'
emit verify '{"seconds":0}'
emit watch '{"seconds":4}'
emit dispatch '{"agent":"one"}'
emit dispatch '{"agent":"two"}'
emit receipt '{"op":"write","result":"ok","reason":"wrote"}'
emit receipt '{"op":"verify","result":"hit","reason":"ok"}'
emit receipt '{"op":"verify","result":"miss","reason":"private-reason"}'
metrics finish "$parent" >/dev/null
version=$(jq -r .version "$ROOT/package.json")
assert_eq "[\"en-build\",true,\"$version\"]" "$(field '[.parent_skill,.test_run,.ensemble_version]')" "child provenance belongs to Ensemble"
assert_not_contains "$(cat "$roll")" "private-" "no arbitrary receipt or selection values in the rollup"
assert_eq '[3,1,2,[12],[0],[4]]' "$(jq -c 'select(.skill=="en-build") | [(.detail.selections|length),.detail.select.count,.counts.dispatch,.detail.suite_seconds,.detail.verify_seconds,.detail.watch_seconds]' "$roll")" "timing and selection details"
assert_eq '["wrote","ok","unknown"]' "$(jq -c 'select(.skill=="en-build") | [.detail.receipts[].reason]' "$roll")" "receipt reasons stay bounded"
unset ENSEMBLE_TEST_RUNNER
cp "$SK/scripts/ensemble-run-metrics" "$T/bin/standalone"
standalone=$(bash "$T/bin/standalone" start --skill en-qa)
bash "$T/bin/standalone" finish "$standalone" >/dev/null
assert_eq '[false,null]' "$(jq -c 'select(.skill=="en-qa") | [.test_run,.ensemble_version]' "$roll")" "no installed package means version unknown"
m() { "$ROOT/bin/ensemble-metrics" --repo bench "$@"; }
for mode in efficiency workflow review-value verification; do
  assert_eq '0' "$(m "--$mode" --json | jq '.runs')" "$mode handles empty stores"
done
B="$ENSEMBLE_ANALYTICS_DIR/bench.jsonl"
for i in {1..10}; do
  file=$B
  if [ "$i" -lt 6 ]; then file=$B.1; fi
  echo "{\"run_id\":\"r$i\",\"skill\":\"en-plan\",\"duration_s\":$i}" >> "$file"
done
cat >> "$B" <<'ROWS'
{"run_id":"test","test_run":true,"skill":"en-plan","duration_s":1000}
{"run_id":"root","skill":"en-conductor","started_at":"2026-12-13T00:00:00Z","ended_at":"2026-12-13T00:00:10Z","duration_s":10,"detail":{"conductor":{"route":"plan","state":"done"}}}
{"run_id":"a","parent_run_id":"root","skill":"en-review","started_at":"2026-12-12T23:59:59Z","ended_at":"2026-12-13T00:00:06Z","outcome":{"applied":1,"review_mode":"cross","applied_by_source":{"peer_only":{"P1":1}}},"detail":{"peer":[{"peer":"codex","tokens_in":12,"cached_input_tokens":0},{"peer":"codex","tokens_in":null}]}}
{"run_id":"b","parent_run_id":"root","skill":"en-ship","started_at":"2026-12-13T00:00:04Z","ended_at":"2026-12-13T00:00:09Z","detail":{"receipts":[{"op":"write","result":"ok"},{"op":"verify","result":"hit"},{"op":"verify","result":"miss","reason":"expired"},{"op":"verify","result":"hit"},{"op":"write","result":"ok"},{"op":"write","result":"ok"}]}}
{"run_id":"untimed","parent_run_id":"root","skill":"en-qa"}
{"run_id":"timed","parent_run_id":"r1","parent_skill":"en-build","skill":"en-qa","started_at":"2026-12-13T00:00:00Z","ended_at":"2026-12-13T00:00:10Z"}
{"run_id":"c","skill":"en-review","outcome":{"applied":12}}
{"run_id":"r1","skill":"en-build","counts":{}}
{"run_id":"r2","skill":"en-build","counts":{"dispatch":2}}
{"run_id":"r3","skill":"en-build"}
{"run_id":"d","skill":"en-qa","parent_run_id":"r1"}
{"run_id":"e","skill":"en-qa","parent_run_id":"absent"}
ROWS
assert_eq '[10,5.5,9]' "$(m --efficiency --json | jq -c '.skills[]|select(.skill=="en-plan")|.duration_s|[.n,.median,.p90]')" "both generations contribute and tagged runs are excluded"
assert_eq '[2,1,12,0]' "$(m --efficiency --json | jq -c '.peers[0]|[.events,.tokens_in.n,.tokens_in.total,.cached_input_tokens.median]')" "missing counters excluded from distributions"
assert_eq '[9,10]' "$(m --workflow --json | jq -c '.workflows[]|select(.run_id=="root")|[.child_seconds,.duration_s]')" "direct children clipped and merged"
assert_eq '[1,1,1]' "$(m --workflow --json | jq -c '[.ambiguous_parents,.missing_parents,.untimed_children]')" "legacy ambiguous and missing parents stay visible"
assert_eq '[2,1]' "$(m --efficiency --json | jq -c '.skills[]|select(.skill=="en-build")|.dispatches|[.n,.median]')" "empty counts mean zero dispatches, missing counts stay unknown"
assert_eq '1' "$(m --workflow --json | jq '.workflows[] | select(.skill=="en-build" and .run_id=="r1") | .children')" "parent skill disambiguates duplicate IDs"
assert_eq '[1,1,1]' "$(m --review-value --json | jq -c '[.scored,.unscored,.applied_by_source.peer_only.P1]')" "legacy rows do not invent attribution"
assert_eq '[2,1,3,1]' "$(m --verification --json | jq -c '[.hits,.misses,.writes,.miss_reasons.expired]')" "verify hits, misses and writes are separate"
for mode in efficiency workflow review-value verification; do
  assert_contains "$(m "--$mode")" 'en-' "$mode text names skills"
done

report
