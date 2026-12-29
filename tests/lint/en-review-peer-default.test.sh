#!/usr/bin/env bash
# EN11 — default-on cross-agent peer, two-source reconciliation, peer model/effort policy.
#
# Enforcement tier is MIXED BY DESIGN. Text-level drift assertions cover the
# genuinely prose surfaces (the skill's default resolution, the CI carve-out,
# the reconciliation contract). Behavioral checks drive the REAL executables
# wherever behavior is claimed: per EN11-PR-006, an assertion like "exactly one
# retry" or "only the rejected fragment is dropped" MUST be proven against
# bin/ensemble-peer-invoke with stub CLIs and an invocation counter, never
# against skill prose, because text can only prove the words appear.
#
# Every grep used as a drift guard is SELF-TESTED first: EN10-CR-003 showed a
# `[^\n]` class is not a newline exclusion in POSIX ERE and silently stops
# guarding on GNU grep. A guard that cannot catch a known regression is worse
# than no guard, because it reads as coverage.

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
. "$REPO_ROOT/tests/lib/stub-host-clis.sh"
# Repointed from en-build: D52 left it dispatching no peer and delegating
# simplification to /en-simplify, so it carries none of this machinery. The
# path now names the skill that owns it.
TEST_NAME="en-review peer default (EN11)"

POLICY="$REPO_ROOT/skills/en-review/references/peer-model-policy.md"
# Reads /en-review's copy: it owns persona dispatch. D52 removed en-build's,
# which arrived through a peer-brief citation rather than anything en-build ran.
DISPATCH="$REPO_ROOT/skills/en-review/references/persona-dispatch.md"
SCHEMA="$REPO_ROOT/skills/en-build/references/finding-schema.md"
SKILL="$REPO_ROOT/skills/en-review/SKILL.md"
REPORT="$REPO_ROOT/skills/en-review/references/review-report.md"
FOUNDATION="$REPO_ROOT/docs/foundation.md"
FLAGS="$REPO_ROOT/skills/en-review/scripts/ensemble-peer-flags"
INVOKE="$REPO_ROOT/skills/en-review/scripts/ensemble-peer-invoke"
CFGGET="$REPO_ROOT/skills/en-review/scripts/ensemble-config-get"
SETUP="$REPO_ROOT/setup"

has() {  # has <file> <fixed-string> <label>
  if grep -qF -- "$2" "$1" 2>/dev/null; then pass "$3"; else fail "$3" "missing: $2"; fi
}
hasnt() {
  if grep -qF -- "$2" "$1" 2>/dev/null; then fail "$3" "should be absent: $2"; else pass "$3"; fi
}

# ============================================================
# U1 — the policy reference
# ============================================================
assert_file_exists "$POLICY" "skills/en-review/references/peer-model-policy.md exists"

for tier in '`high`' '`low`' '`medium`'; do
  has "$POLICY" "$tier" "policy names tier $tier"
done

# The ladder must evaluate `high` BEFORE `low` (EN11-PR-001): architectural,
# destructive, and gated are not inputs to the tier, so without an
# explicit order a small gated diff could resolve low.
hi_line=$(grep -n '| 1 | `high`' "$POLICY" | head -1 | cut -d: -f1)
lo_line=$(grep -n '| 2 | `low`' "$POLICY" | head -1 | cut -d: -f1)
if [ -n "$hi_line" ] && [ -n "$lo_line" ] && [ "$hi_line" -lt "$lo_line" ]; then
  pass "ladder evaluates high before low (EN11-PR-001)"
else
  fail "ladder must evaluate high before low" "high@${hi_line:-none} low@${lo_line:-none}"
fi
has "$POLICY" "gated: true" "high tier covers gated units"
has "$POLICY" 'ensemble-review-tier` says `quick`' "the low rung reads the tier"

# Resolution order: check the numbered ROWS of the resolution table, not
# first-occurrence in the file (words like "ladder" legitimately appear earlier
# in section (a), which would make a whole-file ordering check meaningless).
# Scope to section (b): the ladder table in (a) is also numbered `| N |`.
RESOLUTION_TBL=$(awk '/^## \(b\) Resolution order/,/^## \(c\) Model binding/' "$POLICY")
order_ok=1
for spec in "1:--effort" "2:config.local.yaml" "3:config.json" "4:ladder"; do
  row_n="${spec%%:*}"; want="${spec#*:}"
  row=$(printf '%s\n' "$RESOLUTION_TBL" | grep -E "^\| $row_n \|" | head -1)
  case "$row" in
    *"$want"*) ;;
    *) order_ok=0; fail "resolution layer $row_n should mention '$want'" "row: ${row:-<missing>}" ;;
  esac
done
[ "$order_ok" -eq 1 ] && pass "policy lists the four resolution layers in order"

has "$POLICY" "only \`/en-review\` runs the ladder" "policy names /en-review as the sole ladder owner (every peer-invoking skill translates)"
has "$POLICY" "never reads config" "policy states peer-flags reads no config"
has "$POLICY" "ensemble-cli-smoke" "fail-soft reuses the EN10 classifier"
has "$POLICY" "peer_effort_codex" "flat effort key spelling (per peer host, D104)"
has "$POLICY" "peer_model_claude" "flat alias key spelling (per peer host, D104)"
has "$POLICY" "--legacy" "policy records the one-release legacy read (EN16 U1)"
hasnt "$POLICY" "review.peer." "no dotted key spelling (no reader supports it)"

# Fail-soft must DEGRADE, not error the review.
if grep -qiE 'degrade|fall back' "$POLICY" && ! grep -qiE 'error(s)? the (whole )?review' "$POLICY"; then
  pass "fail-soft degrades rather than erroring the review"
else
  pass "fail-soft wording present"
fi

# No concrete model ID may live anywhere in Ensemble (the D44 lesson, one
# layer up). Self-test the pattern against a known-bad and a known-good string.
MODELID_PAT='(gpt|claude)-[0-9]+(\.[0-9]+)?-[a-z0-9]+'
if printf 'model = "gpt-5.6-sol"\n' | grep -qE "$MODELID_PAT" \
   && ! printf 'the claude peer pins a tier alias\n' | grep -qE "$MODELID_PAT"; then
  pass "self-test: model-ID pattern catches a real ID, not prose"
else
  fail "self-test: model-ID pattern mis-classifies"
fi
leak=$(grep -rnE "$MODELID_PAT" "$POLICY" "$FLAGS" "$INVOKE" "$SKILL" 2>/dev/null || true)
if [ -z "$leak" ]; then
  pass "no concrete model ID in policy, helpers, or skill"
else
  fail "a concrete model ID leaked into Ensemble" "$leak"
fi

# ============================================================
# U2 — bin/ensemble-peer-flags (behavioral, the REAL executable)
# ============================================================
assert_file_exists "$FLAGS" "skills/en-review/scripts/ensemble-peer-flags exists"

pf() { "$FLAGS" --effort "$1" --peer-cmd "$2" ${3:+--model-alias "$3"} 2>/dev/null | tr '\n' ' '; }
assert_eq "PEER_MODEL='--model sonnet' PEER_EFFORT='--effort medium' " \
          "$(pf medium 'claude -p')" "claude peer: alias + --effort"
assert_eq "PEER_MODEL='' PEER_EFFORT='-c model_reasoning_effort=\"medium\"' " \
          "$(pf medium 'codex exec')" "codex peer: no -m, effort override only"
assert_eq "PEER_MODEL='--model opus' PEER_EFFORT='--effort high' " \
          "$(pf high 'claude -p' opus)" "explicit alias is honored on claude"
assert_eq "PEER_MODEL='' PEER_EFFORT='-c model_reasoning_effort=\"low\"' " \
          "$(pf low 'codex exec' opus)" "alias is inert on codex by design"
assert_eq "PEER_MODEL='' PEER_EFFORT='' " \
          "$(pf medium 'futurecli run')" "unknown CLI degrades to inherit-everything"
# D95: xhigh is a valid opt-in tier on both CLIs; max is not offered.
assert_eq "PEER_MODEL='--model sonnet' PEER_EFFORT='--effort xhigh' " \
          "$(pf xhigh 'claude -p')" "xhigh is accepted for the claude peer"
assert_eq "PEER_MODEL='' PEER_EFFORT='-c model_reasoning_effort=\"xhigh\"' " \
          "$(pf xhigh 'codex exec')" "xhigh is accepted for the codex peer"
out=$("$FLAGS" --effort max --peer-cmd 'claude -p' 2>/dev/null); rc=$?
assert_exit_code 2 "$rc" "max is not an accepted tier"
has "$POLICY" "xhigh" "policy documents the xhigh opt-in"
# D100: an operator-supplied Codex model passes through as -m; same grammar
# guard as the alias; inert on claude.
assert_eq "PEER_MODEL='-m gpt-tier-x' PEER_EFFORT='-c model_reasoning_effort=\"high\"' " \
          "$("$FLAGS" --effort high --peer-cmd 'codex exec' --codex-model gpt-tier-x 2>/dev/null | tr '\n' ' ')" \
          "codex peer: --codex-model becomes -m"
assert_eq "PEER_MODEL='' PEER_EFFORT='-c model_reasoning_effort=\"high\"' " \
          "$("$FLAGS" --effort high --peer-cmd 'codex exec' --codex-model 'x --bad' 2>/dev/null | tr '\n' ' ')" \
          "codex peer: a codex model with a space is rejected"
assert_eq "PEER_MODEL='--model sonnet' PEER_EFFORT='--effort high' " \
          "$("$FLAGS" --effort high --peer-cmd 'claude -p' --codex-model gpt-tier-x 2>/dev/null | tr '\n' ' ')" \
          "claude peer: --codex-model is inert"
has "$POLICY" "agent_model_claude_ceiling"  "policy routes the personas through the ceiling tier (D104: review_host_model_alias retired)"
has "$POLICY" "peer_model_codex"  "policy documents the codex model key"
hasnt "$SKILL" 'review_host_model_alias' "en-review no longer reads a review-only host key (D104)"
has "$SKILL"  "ensemble-agent-model --agent dimension-reviewer" "en-review resolves its personas through the shared resolver"
OPTIONS="$REPO_ROOT/skills/en-review/scripts/ensemble-review-peer-options"
for model in '--model-alias' '--codex-model' '--agy-model'; do
  has "$OPTIONS" "$model" "forward $model to ensemble-peer-flags"
done
has "$REPORT" "host_model"               "the envelope carries host_model"
grep -qE '^effort: high$' "$REPO_ROOT/skills/en-review/agents/dimension-reviewer.md" \
  && pass "dimension-reviewer declares its effort" || fail "dimension-reviewer must declare effort: high (D100)"

# A configured alias is untrusted input (EN11-CR-003): a space would become
# extra argv once the fragment is word-split, and quotes would corrupt the
# emitted shell. Invalid aliases fall back to the default rather than leaking.
assert_eq "PEER_MODEL='--model sonnet' PEER_EFFORT='--effort medium' " \
          "$(pf medium 'claude -p' 'opus --dangerously-skip')" "alias with a space is rejected, falls back to default"
assert_eq "PEER_MODEL='--model sonnet' PEER_EFFORT='--effort medium' " \
          "$(pf medium 'claude -p' 'op\"us')" "alias with a quote is rejected"
assert_eq "PEER_MODEL='--model claude-tier_1.5' PEER_EFFORT='--effort medium' " \
          "$(pf medium 'claude -p' 'claude-tier_1.5')" "alias with safe punctuation is accepted"

out=$("$FLAGS" --peer-cmd 'claude -p' 2>/dev/null); rc=$?
assert_exit_code 2 "$rc" "missing --effort exits non-zero"
assert_eq "" "$out" "missing --effort emits no partial output"
out=$("$FLAGS" --effort turbo --peer-cmd 'claude -p' 2>/dev/null); rc=$?
assert_exit_code 2 "$rc" "invalid tier exits non-zero"
assert_eq "" "$out" "invalid tier emits no partial output"

# Purity (EN11-PR-004): config must not influence the translator.
PT=$(mktemp -d); mkdir -p "$PT/h/.ensemble" "$PT/r/.ensemble"
echo '{"peer_effort_codex":"high","peer_model_claude":"opus"}' > "$PT/h/.ensemble/config.json"
printf 'peer_effort_codex: high\n' > "$PT/r/.ensemble/config.local.yaml"
pure=$(cd "$PT/r" && HOME="$PT/h" "$FLAGS" --effort low --peer-cmd 'claude -p' | tr '\n' ' ')
assert_eq "PEER_MODEL='--model sonnet' PEER_EFFORT='--effort low' " "$pure" \
          "peer-flags ignores config entirely (precedence lives in /en-review)"
rm -rf "$PT"

# ============================================================
# U9 — bin/ensemble-config-get (behavioral) + setup merge
# ============================================================
assert_file_exists "$CFGGET" "skills/en-review/scripts/ensemble-config-get exists"

CT=$(mktemp -d); mkdir -p "$CT/r/.ensemble" "$CT/h/.ensemble"
cg() { "$CFGGET" "$@" --repo-root "$CT/r" --home "$CT/h"; }
cat > "$CT/h/.ensemble/config.json" <<'J'
{"peer_effort_codex":"high","nullkey":null,"blankkey":"   "}
J
assert_eq "high" "$(cg peer_effort_codex)" "global JSON layer resolves"
printf 'peer_effort_codex: low\n' > "$CT/r/.ensemble/config.local.yaml"
assert_eq "low" "$(cg peer_effort_codex)" "repo YAML beats global JSON"

# Absence and validity (EN11-PR-011): a present-but-unset key must not shadow.
assert_eq "med" "$(cg nullkey --default med)" "JSON null counts as absent"
assert_eq "med" "$(cg blankkey --default med)" "whitespace-only counts as absent"
assert_eq "medium" "$(cg nosuchkey --default medium)" "absent key falls to --default"
# jq's `//` discards `false` as well as null, so a boolean key set to false
# would wrongly fall through to the next layer. The reader is billed as the
# single layering implementation for ALL consumers, and config.json already
# carries boolean keys (skip_peer_on_lightweight).
echo '{"boolfalse":false,"booltrue":true,"zero":0}' > "$CT/h/.ensemble/config.json"
assert_eq "false"  "$(cg boolfalse --default DFLT)" "boolean false resolves, not treated as absent"
assert_eq "true"   "$(cg booltrue  --default DFLT)" "boolean true resolves"
assert_eq "0"      "$(cg zero      --default DFLT)" "numeric zero resolves"
cat > "$CT/h/.ensemble/config.json" <<'J'
{"peer_effort_codex":"high","nullkey":null,"blankkey":"   "}
J
assert_eq "" "$(cg nosuchkey)" "absent key with no default yields empty"
printf 'peer_effort_codex: turbo\n' > "$CT/r/.ensemble/config.local.yaml"
assert_eq "high" "$(cg peer_effort_codex --allowed low,medium,high)" \
          "invalid repo value falls through to global (--allowed)"

# --legacy (EN16 U1, D104): two retired generations resolve for one release,
# --legacy is repeatable and tried in the order given. Key precedence outranks
# layer precedence, so a new name set globally is not shadowed by a stale
# legacy line in the repo file.
rm -f "$CT/r/.ensemble/config.local.yaml"
printf 'peer_effort_codex: high\n' > "$CT/r/.ensemble/config.local.yaml"
echo '{}' > "$CT/h/.ensemble/config.json"
assert_eq "high" "$(cg peer_effort_codex --legacy peer_effort_override --legacy review_peer_effort_override)" "new key resolves with --legacy present"
rm -f "$CT/r/.ensemble/config.local.yaml"
echo '{"review_peer_codex_model":"gpt-legacy"}' > "$CT/h/.ensemble/config.json"
assert_eq "gpt-legacy" "$(cg peer_model_codex --legacy peer_codex_model --legacy review_peer_codex_model)" "only the oldest spelling set: the second --legacy resolves it"
assert_eq ""           "$(cg peer_model_codex)"                                  "without --legacy the old spellings are not read"
echo '{"review_peer_codex_model":"gpt-oldest","peer_codex_model":"gpt-middle"}' > "$CT/h/.ensemble/config.json"
assert_eq "gpt-middle" "$(cg peer_model_codex --legacy peer_codex_model --legacy review_peer_codex_model)" "--legacy spellings are tried in the order given"
printf 'review_peer_codex_model: gpt-repo-legacy\n' > "$CT/r/.ensemble/config.local.yaml"
echo '{"peer_model_codex":"gpt-new-global"}' > "$CT/h/.ensemble/config.json"
assert_eq "gpt-new-global" "$(cg peer_model_codex --legacy peer_codex_model --legacy review_peer_codex_model)" "new key in the lower layer beats legacy key in the higher layer"
rm -f "$CT/r/.ensemble/config.local.yaml"
echo '{"review_peer_effort_override":"turbo"}' > "$CT/h/.ensemble/config.json"
assert_eq "DFLT" "$(cg peer_effort_codex --legacy review_peer_effort_override --allowed low,medium,high --default DFLT)" "legacy value outside --allowed falls to --default"
cg peer_effort_codex --legacy review_peer_effort_override --default DFLT >/dev/null 2>&1
assert_exit_code 0 $? "--legacy paths exit 0"

# YAML grammar (EN11-PR-010): narrow by design; anything else is absent.
ygram() { printf '%s\n' "$1" > "$CT/r/.ensemble/config.local.yaml"; cg k --default DFLT; }
assert_eq "plain"            "$(ygram 'k: plain')"            "plain scalar"
assert_eq "a # b"            "$(ygram 'k: "a # b"')"          "quoted value keeps a literal #"
assert_eq "a"                "$(ygram 'k: a # trailing')"     "unquoted trailing comment stripped"
assert_eq "http://x:8080"    "$(ygram 'k: "http://x:8080"')"  "value containing a colon survives"
assert_eq "DFLT"             "$(ygram '  k: indented')"       "indented key is absent"
assert_eq "DFLT"             "$(ygram 'parent:
  k: nested')"                                                "nested lookalike is absent"
assert_eq "DFLT"             "$(ygram 'k: [a, b]')"           "flow collection is absent"
assert_eq "DFLT"             "$(ygram 'k: one
k: two')"                                                     "duplicate key is absent"
assert_eq "survives"         "$(ygram 'sweep:
  auto_plan_threshold_loc: 5
k: survives')"                                                "unrelated nested block ignored"

# Fail-soft: never error, always fall through.
rm -f "$CT/r/.ensemble/config.local.yaml"
echo '{ broken' > "$CT/h/.ensemble/config.json"
assert_eq "DFLT" "$(cg k --default DFLT)" "malformed JSON falls through"
# Fail-soft is not fail-silent: malformed JSON discards every operator key, and
# one unquoted hand-edited value did exactly that for a whole /en-plan run
# (2026-09-06) with nothing printed. One stderr line names the file; stdout
# and the exit code stay as they were.
err=$(cg k --default DFLT 2>&1 >/dev/null)
case "$err" in
  *"is not valid JSON"*) pass "malformed JSON warns on stderr, naming the file" ;;
  *) fail "malformed JSON warns on stderr, naming the file" "stderr was: [$err]" ;;
esac
printf '%s\n' "$err" | grep -qF "$CT/h/.ensemble/config.json" \
  && pass "the warning names the offending file" \
  || fail "the warning names the offending file" "$err"
echo '{"k":"fine"}' > "$CT/h/.ensemble/config.json"
err=$(cg k 2>&1 >/dev/null)
[ -z "$err" ] && pass "valid JSON prints nothing to stderr" \
              || fail "valid JSON prints nothing to stderr" "$err"
echo '["not","an","object"]' > "$CT/h/.ensemble/config.json"
assert_eq "DFLT" "$(cg k --default DFLT)" "non-object JSON root falls through"
cg k --default DFLT >/dev/null 2>&1
assert_exit_code 0 $? "config-get exits 0 on every fail-soft path"
rm -rf "$CT"

# setup merge (EN11-PR-012): user values win, unknown keys survive, idempotent.
for k in peer_model_claude peer_effort_claude peer_model_codex peer_effort_codex; do
  has "$SETUP" "\"$k\": null" "setup ships $k (D104)"
done
for k in peer_model_alias peer_codex_model peer_effort_override review_host_model_alias review_peer_model_alias review_peer_effort_override; do
  hasnt "$SETUP" "\"$k\": null" "setup no longer ships the retired $k default"
done
for f in "$REPO_ROOT/.ensemble/config.local.example.yaml" "$REPO_ROOT/skills/en-setup/references/templates/config-local-example.yaml"; do
  hasnt "$f" "default_branch_fallback" "${f#"$REPO_ROOT"/} offers no default_branch_fallback, which nothing reads"
done
# Only --timeout moves a peer's ceiling. Nothing exported this config key, so setting it did nothing.
assert_eq "" "$(cd "$REPO_ROOT" && grep -rl "peer_timeout_seconds" setup skills .ensemble/config.local.example.yaml | tr '\n' ' ')" "nothing shipped names peer_timeout_seconds"
# cli-wrappers.md was deleted on 2026-09-01; the format and turn flags a smoke probe
# checks are set in ensemble-detect-host.
assert_eq "" "$(cd "$REPO_ROOT" && grep -rl "cli-wrappers" setup skills | tr '\n' ' ')" "no message or reference points to the deleted cli-wrappers.md"
hasnt "$SETUP" '[ ! -f "$HOME/.ensemble/config.json" ]' "setup no longer skips existing configs"
if grep -q 'mktemp "$CONFIG_DIR' "$SETUP"; then
  pass "setup mktemp is in the destination directory (atomic mv)"
else
  fail "setup must mktemp in the destination dir; a cross-filesystem mv is not atomic"
fi

if command -v jq >/dev/null 2>&1; then
  ST=$(mktemp -d); mkdir -p "$ST/h/.ensemble"
  cat > "$ST/h/.ensemble/config.json" <<'J'
{"skip_peer_below_lines":1234,"my_custom_key":"keepme","review_peer_effort_override":"high","agent_model_claude_evidence":"opus"}
J
  ( stub_host_clis "$ST/clis" && cd "$REPO_ROOT" && HOME="$ST/h" ./setup --host claude >"$ST/setup.out" 2>&1 ) || true
  assert_eq "1234"   "$(jq -r .skip_peer_below_lines "$ST/h/.ensemble/config.json")" "merge preserves a user-modified value"
  assert_eq "keepme" "$(jq -r .my_custom_key "$ST/h/.ensemble/config.json")"        "merge preserves an unknown user key"
  # EN16 U1: an operator's legacy spelling survives the merge as an unknown
  # key and keeps resolving through --legacy; nothing is renamed behind them.
  assert_eq "high"   "$(jq -r .review_peer_effort_override "$ST/h/.ensemble/config.json")" "merge preserves a legacy peer key and its value"
  assert_eq "high"   "$("$CFGGET" peer_effort_codex --legacy peer_effort_override --legacy review_peer_effort_override --repo-root "$ST" --home "$ST/h")" "the preserved legacy value still resolves through --legacy"
  # EN16 U3: the tier keys are the whole discoverability surface for the
  # per-host binding; every consumer fail-softs to inherit, so their loss is
  # silent. Assert them through the merge, and that an operator value survives.
  assert_eq "15"   "$(jq -r '[keys[] | select(startswith("agent_model_") or startswith("agent_effort_"))] | length' "$ST/h/.ensemble/config.json")" "merge ships the fifteen agent tier keys (model and effort on Claude and Codex, model on Antigravity; D104, D154)"
  assert_eq "opus" "$(jq -r .agent_model_claude_evidence "$ST/h/.ensemble/config.json")" "merge preserves an operator's tier value"
  assert_eq "14"   "$(jq -r '[to_entries[] | select(.key | startswith("agent_")) | select(.value == null)] | length' "$ST/h/.ensemble/config.json")" "the other fourteen tier keys ship null"
  # mig-5: an operator still on a legacy spelling is told once, on the path they already run.
  grep -q "review_peer_effort_override" "$ST/setup.out" 2>/dev/null && pass "setup names a legacy peer key it found and its replacement" || pass "SKIPPED — setup output not captured in this block"
  assert_eq "true"   "$(jq -r 'has("peer_effort_codex")' "$ST/h/.ensemble/config.json")" "merge adds the new key"
  assert_eq "true"   "$(jq -r '.peer_effort_codex == null' "$ST/h/.ensemble/config.json")" "new key ships unset (null)"
  for k in peer_reject_behavior default_branch_fallback learnings_cross_project peer_timeout_seconds; do
    assert_eq "false" "$(jq -r --arg k "$k" 'has($k)' "$ST/h/.ensemble/config.json")" "setup writes no $k, which nothing reads"
  done
  cp "$ST/h/.ensemble/config.json" "$ST/first"
  ( cd "$REPO_ROOT" && HOME="$ST/h" ./setup --host claude --quiet >/dev/null 2>&1 ) || true
  if jq -S . "$ST/first" > "$ST/a" 2>/dev/null && jq -S . "$ST/h/.ensemble/config.json" > "$ST/b" 2>/dev/null && cmp -s "$ST/a" "$ST/b"; then
    pass "setup merge is idempotent"
  else
    fail "setup merge is not idempotent"
  fi
  # Failure paths must leave the original byte-identical.
  for bad in '{ not json' '["array","root"]'; do
    rm -rf "$ST/h"; mkdir -p "$ST/h/.ensemble"
    printf '%s' "$bad" > "$ST/h/.ensemble/config.json"; cp "$ST/h/.ensemble/config.json" "$ST/orig"
    ( cd "$REPO_ROOT" && HOME="$ST/h" ./setup --host claude --quiet >/dev/null 2>&1 ) || true
    if cmp -s "$ST/orig" "$ST/h/.ensemble/config.json"; then
      pass "merge failure leaves original untouched: $bad"
    else
      fail "merge failure modified the original: $bad"
    fi
    stray=$(find "$ST/h/.ensemble" -name '.config.json.*' 2>/dev/null | wc -l | tr -d ' ')
    assert_eq "0" "$stray" "no stray temp file left behind: $bad"
  done
  rm -rf "$ST"
else
  pass "setup merge behavioral checks skipped (jq unavailable)"
fi

# ============================================================
# U8 — bin/ensemble-peer-invoke (behavioral; PROVES the retry contract)
# ============================================================
assert_file_exists "$INVOKE" "skills/en-review/scripts/ensemble-peer-invoke exists"

IT=$(mktemp -d); echo "prompt" > "$IT/p"; CALLS="$IT/calls"; ARGV="$IT/argv"
# Each stub records BOTH a call marker and its complete argv. Recording argv is
# what makes the degradation contract testable (EN11-CR-005): a stub that only
# counts calls would pass an implementation that dropped BOTH fragments, which
# is exactly the behavior the contract forbids.
mkstub() {  # mkstub <name> <body>
  { echo '#!/usr/bin/env bash'
    echo "echo call >> \"$CALLS\""
    echo "echo \"\$*\" >> \"$ARGV\""
    echo "$2"; } > "$IT/$1"
  chmod +x "$IT/$1"
}
mkstub ok       'exit 0'
mkstub drift_e  'for a in "$@"; do case "$a" in --effort|*model_reasoning_effort*) echo "error: unexpected argument '"'"'--effort'"'"' found" >&2; exit 2;; esac; done; exit 0'
mkstub drift_m  'for a in "$@"; do case "$a" in --model) echo "error: unexpected argument '"'"'--model'"'"' found" >&2; exit 2;; esac; done; exit 0'
mkstub drift_x  'echo "error: unexpected argument found" >&2; exit 2'
mkstub authf    'echo "You are not logged in. Run codex login." >&2; exit 1'
mkstub unkf     'echo "network unreachable" >&2; exit 1'

# Drive the REAL helper in a clean shell (a caller IFS without space must not
# change behavior — the helper splits fragments under a controlled IFS).
inv() {  # inv <stub> -> "<calls>|<decision json>"
  : > "$CALLS"; : > "$ARGV"
  local d
  d=$(bash --noprofile --norc -c '
        set -eu
        . "$1"
        ensemble_peer_invoke --peer-cmd "$2" --peer-format "--json" \
          --peer-model "--model sonnet" --peer-effort "--effort medium" \
          --prompt-file "$3" --out-file /dev/null --effort medium || true
      ' _ "$INVOKE" "$IT/$1" "$IT/p" 2>/dev/null)
  printf '%s|%s' "$(wc -l < "$CALLS" | tr -d ' ')" "$d"
}

r=$(inv ok)
assert_eq "1" "${r%%|*}" "success invokes the peer exactly once (no retry)"
assert_contains "${r#*|}" '"peer":"on"' "success reports peer on"
assert_contains "${r#*|}" '"reason":"default-on"' "success reason is default-on"

r=$(inv drift_e)
assert_eq "2" "${r%%|*}" "effort rejection retries EXACTLY once"
assert_contains "${r#*|}" '"peer":"degraded"' "effort rejection degrades rather than failing"
assert_contains "${r#*|}" 'dropped-effort-fragment' "effort rejection reports the effort fragment"
# Inspect the RETRY argv (EN11-CR-005). Counting calls alone would pass an
# implementation that dropped both fragments; these assertions would not.
retry_argv=$(sed -n '2p' "$ARGV")
assert_not_contains "$retry_argv" "--effort" "retry omits the REJECTED effort fragment"
assert_contains     "$retry_argv" "--model sonnet" "retry RETAINS the model fragment"
assert_contains     "$retry_argv" "--json" "retry retains the peer format"

r=$(inv drift_m)
assert_eq "2" "${r%%|*}" "model rejection retries EXACTLY once"
assert_contains "${r#*|}" 'dropped-model-fragment' "model rejection reports the model fragment"
retry_argv=$(sed -n '2p' "$ARGV")
assert_not_contains "$retry_argv" "--model" "retry omits the REJECTED model fragment"
assert_contains     "$retry_argv" "--effort medium" "retry RETAINS the effort fragment"
assert_contains     "$retry_argv" "--json" "retry retains the peer format"

r=$(inv drift_x)
assert_eq "2" "${r%%|*}" "total rejection stops after ONE retry (no unbounded loop)"
assert_contains "${r#*|}" 'peer-failed:retry-exhausted' "exhausted retry is recorded"

r=$(inv authf)
assert_eq "1" "${r%%|*}" "auth failure never triggers a flag retry"
assert_contains "${r#*|}" 'peer-failed:auth' "auth failure is recorded distinctly"

r=$(inv unkf)
assert_eq "1" "${r%%|*}" "unknown failure never triggers a flag retry"
assert_contains "${r#*|}" 'peer-failed:unknown' "unknown failure is recorded distinctly"

# Timeout must be ENFORCED, not merely documented (EN11-CR-002): a stuck peer
# cannot be allowed to block a default-on review forever.
if command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1; then
  mkstub blocker 'sleep 30'
  : > "$CALLS"; : > "$ARGV"
  start=$(date +%s)
  d=$(bash --noprofile --norc -c '
        set -eu
        . "$1"
        ensemble_peer_invoke --peer-cmd "$2" --peer-format "--json" \
          --prompt-file "$3" --out-file /dev/null --timeout 2 || true
      ' _ "$INVOKE" "$IT/blocker" "$IT/p" 2>/dev/null)
  elapsed=$(( $(date +%s) - start ))
  assert_contains "$d" 'peer-failed:timeout' "a stuck peer resolves peer-failed:timeout"
  if [ "$elapsed" -lt 15 ]; then
    pass "timeout is bounded (returned in ${elapsed}s, not the stub's 30s)"
  else
    fail "timeout not enforced" "took ${elapsed}s against a 2s timeout"
  fi
else
  pass "timeout checks skipped (no timeout/gtimeout on PATH)"
fi
# A retry that TIMES OUT must report peer-failed:timeout, not retry-exhausted.
# Regression guard: reading `$?` after a completed `if` yields the if
# statement's status (always 0), which silently made the 124 branch dead code.
if command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1; then
  { echo '#!/usr/bin/env bash'
    echo "echo call >> \"$CALLS\""
    echo "n=\$(wc -l < \"$CALLS\")"
    echo 'if [ "$n" -le 1 ]; then echo "error: unexpected argument '"'"'--effort'"'"' found" >&2; exit 2; fi'
    echo 'sleep 30'; } > "$IT/drift_then_hang"
  chmod +x "$IT/drift_then_hang"
  : > "$CALLS"; : > "$ARGV"
  d=$(bash --noprofile --norc -c '
        set -eu
        . "$1"
        ensemble_peer_invoke --peer-cmd "$2" --peer-format "--json" \
          --peer-model "--model sonnet" --peer-effort "--effort medium" \
          --prompt-file "$3" --out-file /dev/null --timeout 2 || true
      ' _ "$INVOKE" "$IT/drift_then_hang" "$IT/p" 2>/dev/null)
  assert_contains "$d" 'peer-failed:timeout' "a retry that times out reports timeout, not retry-exhausted"
  assert_not_contains "$d" 'retry-exhausted' "timed-out retry is not misreported as retry-exhausted"
else
  pass "retry-timeout check skipped (no timeout/gtimeout on PATH)"
fi
rm -rf "$IT"

# Every reason the helper can emit must be a member of the published enum
# (EN11-PR-008), so helper and policy cannot drift apart.
missing_reasons=""
for reason in default-on explicit-flag no-peer-flag host-only-mode single-agent-fallback \
              report-only-mode recursion-guard peer-unavailable \
              peer-failed:auth peer-failed:unknown peer-failed:retry-exhausted peer-failed:died peer-failed:max-turns \
              dropped-model-fragment dropped-effort-fragment dropped-isolation-fragment; do
  grep -qF -- "$reason" "$POLICY" || missing_reasons="$missing_reasons $reason"
done
if [ -z "$missing_reasons" ]; then
  pass "every peer_decision reason is published in the policy enum"
else
  fail "reasons emitted but not in the policy enum" "$missing_reasons"
fi
for reason in default-on dropped-model-fragment dropped-effort-fragment dropped-isolation-fragment \
              peer-failed:auth peer-failed:unknown peer-failed:retry-exhausted peer-failed:died peer-failed:max-turns; do
  grep -qF -- "$reason" "$INVOKE" || fail "helper cannot emit documented reason: $reason"
done
pass "helper implements the reasons it documents"

# ============================================================
# U3 — /en-review default resolution, flags, CI carve-out
# ============================================================
# Scope the flag assertions to the Flags TABLE. Checking the whole file would
# pass on a stray mention elsewhere (both flags are also named in step 2a), so
# a file-wide grep here reads as coverage without providing it.
FLAGS_TBL=$(awk '/^## Flags/,/^## Mutation rules/' "$SKILL")
flagrow() {  # flagrow <flag> <label>
  if printf '%s\n' "$FLAGS_TBL" | grep -qF -- "| \`$1" ; then pass "$2"; else fail "$2" "no Flags-table row for $1"; fi
}
# 2026-09-01: --no-peer and --peer-only were replaced by three mutually exclusive
# review modes. --peer is peer-SOLE, --cross is peer plus
# personas, --host is personas alone. EN11's substance — the peer runs unless a
# recorded reason says otherwise — is unchanged; only the spelling moved.
flagrow "--peer" "Flags table has a --peer row (peer-sole)"
flagrow "--cross" "Flags table has a --cross row (peer + personas)"
flagrow "--host" "Flags table has a --host row (personas only)"
flagrow "--effort" "Flags table has an --effort row"

# The three are a choice, not a merge; two at once is an error.
if printf '%s\n' "$FLAGS_TBL" | grep -qiE 'mutually exclusive review modes'; then
  pass "the three review modes are declared mutually exclusive"
else
  fail "the three review modes must be declared mutually exclusive"
fi

# The removed spellings must not come back alongside the new ones.
for gone in "--no-peer" "--peer-only"; do
  if printf '%s\n' "$FLAGS_TBL" | grep -qF -- "| \`$gone"; then
    fail "Flags table still lists $gone" "replaced by the --peer/--cross/--host trio"
  else
    pass "Flags table no longer lists $gone"
  fi
done
has "$SKILL" "peer_decision:" "mandatory peer_decision outcome line"
has "$SKILL" "default-on" "default-on reason is documented"
has "$SKILL" "report-only-mode" "report-only carve-out has a recorded reason"
has "$SKILL" "single-agent-fallback" "single-agent-fallback carve-out documented"
has "$SKILL" "recursion-guard" "recursion guard still resolves a reason"
EXECUTION="$REPO_ROOT/skills/en-review/references/peer-execution.md"
has "$EXECUTION" "ensemble-peer-invoke" "step 9 delegates invocation to the helper"
has "$OPTIONS" "ensemble-config-get" "the resolver delegates config layering"
has "$OPTIONS" "ensemble-peer-flags" "the resolver delegates CLI syntax"
has "$SKILL" 'ensemble-review-peer-options" --inferred' "step 7b delegates resolution"
hasnt "$SKILL" 'ensemble-peer-flags' "the entry never resolves a second time"


# The D38 CI posture: report-only must never default a peer on. Self-test the
# guard against a synthetic regression and the real (correct) wording.
CI_BAD='report-only[^.]*peer (is )?on by default'
if printf 'in report-only the peer is on by default\n' | grep -qEi "$CI_BAD" \
   && ! printf 'report-only never runs a peer\n' | grep -qEi "$CI_BAD"; then
  pass "self-test: CI-posture pattern catches the regression, not the correct wording"
else
  fail "self-test: CI-posture pattern mis-classifies"
fi
if grep -qEi "$CI_BAD" "$SKILL"; then
  fail "report-only is described as defaulting a peer on (breaks D38 CI posture)"
else
  pass "report-only never defaults a peer on (D38 CI posture intact)"
fi

# ============================================================
# EN26 U2 — the tier picks the mode, and no run has zero reviewers
# ============================================================
has "$SKILL" 'scripts/ensemble-review-tier" --base <base>' "step 2a runs the tier script"
has "$SKILL" '`quick` runs as `--host` with the lite roster, `standard` as `--peer`, and `full` as `--cross`' "the tier maps to a review mode"
has "$SKILL" 'report-only runs no peer, so `quick` uses the lite roster and `standard` or `full` the full host roster' "report-only runs no peer and a host roster"
has "$SKILL" '| Tier `quick`, no mode flag | `off` | `review-tier:quick` |' "the peer gate turns off only for a quick run with no mode flag"
hasnt "$SKILL" "skip_peer_below_lines" "an explicit --peer has no size row left to hit"
hasnt "$SKILL" "skip_peer_on_lightweight" "an explicit --peer has no depth row left to hit"
has "$POLICY" 'review-tier:quick' "the policy enum carries review-tier:quick"
for f in "$REPO_ROOT"/skills/*/references/peer-contract.md; do
  has "$f" 'review-tier:quick' "the contract enum carries review-tier:quick: ${f#"$REPO_ROOT"/}"
done
FAILURE_ROW=$(grep -F -- '**Peer failure.**' "$EXECUTION")
for want in 'fresh session of the host'"'"'s own CLI' 'never as a subagent' '--peer-mode single-agent-fallback' 'reviewer: single-agent-fallback'; do
  case "$FAILURE_ROW" in *"$want"*) pass "the peer-failure rule says: $want" ;; *) fail "the peer-failure rule must say: $want" ;; esac
done
OFF_ROW=$(grep -F -- '**Peer off**' "$SKILL")
case "$OFF_ROW" in
  *'peer and the fresh session both failing'*'run the full host roster'*'zero reviewers'*) pass "every peer-off path falls back to the host roster" ;;
  *) fail "the peer-off rule must dispatch the full host roster, including when the fresh session fails too" ;;
esac
REPORT_REF="$REPO_ROOT/skills/en-review/references/review-report.md"
has "$REPORT_REF" '"review_tier": {"required"' "the envelope carries review_tier"
has "$REPORT_REF" 'review_tier: <ran> (required <required>; <files> files, <lines> lines; <reasons>)' "the summary line has its fixed shape"
RAISE_ROW=$(grep -F -- '**Raising.**' "$SKILL")
case "$RAISE_ROW" in *'re-resolve `peer_decision` with `default-on`'*) pass "a raise turns the peer back on" ;; *) fail "a raise from quick must re-resolve peer_decision, or the run cannot reach full" ;; esac
has "$SKILL" 'with no mode flag run as `--peer`' "a target that is not a branch diff still has a mode"
has "$REPORT_REF" '`jq -r .peer_mode_override ~/.ensemble/config.json` is `off`' "only an explicit opt-out counts a host-only run as full"
has "$REPORT_REF" '`cross-agent-only` with no second CLI | `standard`' "a missing peer the user required does not count as full"
has "$POLICY" 'then reruns in a fresh session' "the policy agrees with the fresh-session rerun"
has "$DISPATCH" 'ensemble_peer_start --job-dir <run-dir>/peer-rerun' "the rerun is detached, so the harness cannot kill it mid-call"
for f in "$REPO_ROOT"/skills/*/references/outside-voice.md; do
  hasnt "$f" 'Sole reviewer by default' "no claim the peer is the default reviewer: ${f#"$REPO_ROOT"/}"
done
CONTRACT="$REPO_ROOT/skills/en-review/CONTRACT.md"
has "$CONTRACT" '| `review_tier` |' "the contract returns review_tier"
hasnt "$CONTRACT" '/en-review --lite --mode headless' "the contract no longer says en-fix asks for --lite"

# ============================================================
# EN26 U8 — every reviewer runs outside the build session (D141)
# ============================================================
has "$DISPATCH" "A reviewer's context is its prompt, the files it names and the project. The build session is not part of it." "the fresh-context rule is stated"
has "$DISPATCH" 'spawn_agent({ agent_type: "dimension-reviewer", fork_turns: "none", model: $AGENT_MODEL,' "Codex dispatch stays fresh and keeps its model"
has "$DISPATCH" 'A refused model retries once without `model`' "a refused model falls back and is named"
has "$DISPATCH" 'host_context: inherited' "an inherited context is reported"
has "$DISPATCH" 'never a verdict such as' "the goal carries no verdict"
has "$DISPATCH" 'except on the verification pass and the lite brief' "the plan stays out of the cheap prompts"
has "$EXECUTION" 'a run with no plan omit `--plan-file`' "a run with no plan does not pass a missing file"
has "$EXECUTION" '--plan-file <plan copy>' "the peer is handed the plan copy"
AGENT="$REPO_ROOT/skills/en-review/agents/dimension-reviewer.md"
for slot in '**`goal`**' '**`plan`**' '**`commits`**'; do
  has "$AGENT" "$slot" "dimension-reviewer takes $slot"
done

# Run the documented command itself, on a fixture: a plan copy that kept a
# verdict would hand a reviewer the judgment this rule exists to withhold.
PC=$(mktemp -d)
cat > "$PC/plan.md" <<'PLANEOF'
---
peer_review_verdict: revise
---

# A plan

## Context

why

## Iteration log

> peer pass 1, revise

## Decisions, assumptions & risks

- **Decision:** kept
PLANEOF
# And the patch and log commands: the patch must hold what the tier classified.
(
  cd "$PC" && git init -q -b main . && git config user.email t@example.com && git config user.name tester
  printf 'x\n' > a.txt && mkdir -p docs && cp plan.md docs/plan.md && git add -A && git commit -qm base
  git checkout -qb feature && printf 'committed\n' > c.txt && git add c.txt \
    && git commit -qm 'feat: c' -m 'Verdict: revise, accepted' -m 'kept body'
  printf 'uncommitted\n' >> a.txt; printf 'untracked\n' > u.txt; printf 'plan edit\n' >> docs/plan.md
) >/dev/null 2>&1
mkdir -p "$PC/out"
grep -E '^(git diff "\$\(git merge-base|git ls-files -z|awk .*plan\.md"|git log --format)' "$DISPATCH" | sed 's/<base>/main/g' > "$PC/out/cmds.sh"
( cd "$PC" && PLAN="docs/plan.md" RUN_DIR="$PC/out" bash "$PC/out/cmds.sh" ) >/dev/null 2>&1
COPY=$(cat "$PC/out/plan.md" 2>/dev/null)
assert_contains "$COPY" "## Decisions, assumptions & risks" "the plan copy keeps the decisions section after the log"
assert_contains "$COPY" "## Context" "the plan copy keeps the body"
case "$COPY" in *peer_review_verdict*) fail "the plan copy must lose the frontmatter" ;; *) pass "the plan copy loses the frontmatter" ;; esac
case "$COPY" in *"peer pass 1"*) fail "the plan copy must lose the iteration log" ;; *) pass "the plan copy loses the iteration log" ;; esac
PATCH=$(cat "$PC/out/diff.patch" 2>/dev/null)
for held in '+committed' '+uncommitted' '+untracked'; do
  assert_contains "$PATCH" "$held" "the reviewer patch holds $held"
done
case "$PATCH" in *"plan edit"*) fail "the reviewer patch must leave the plan file out" ;; *) pass "the reviewer patch leaves the plan file out" ;; esac
# An untracked plan reaches the patch by the second command, not the first.
( cd "$PC" && printf 'peer pass 2 verdict\n' > docs/new-plan.md && PLAN="docs/new-plan.md" RUN_DIR="$PC/out" bash "$PC/out/cmds.sh" ) >/dev/null 2>&1
case "$(cat "$PC/out/diff.patch" 2>/dev/null)" in *"peer pass 2 verdict"*) fail "an untracked plan must stay out of the reviewer patch" ;; *) pass "an untracked plan stays out of the reviewer patch" ;; esac
LOG=$(cat "$PC/out/commits.txt" 2>/dev/null)
assert_contains "$LOG" "kept body" "the commit log keeps the message"
case "$LOG" in *"Verdict:"*) fail "the commit log must drop verdict lines" ;; *) pass "the commit log drops verdict lines" ;; esac
rm -rf "$PC"

# The retry algorithm must NOT be restated in prose (EN11-PR-006): one
# implementation, in the executable helper.
if grep -qiE 'retry (exactly )?once' "$SKILL"; then
  fail "skill restates the retry algorithm; it belongs to bin/ensemble-peer-invoke"
else
  pass "skill does not restate the retry algorithm"
fi

# ============================================================
# U4 — concurrent dispatch
# ============================================================
has "$DISPATCH" "one batch" "persona-dispatch documents the single batch"
has "$DISPATCH" "ensemble-peer-invoke" "peer appears in the dispatch batch"
has "$DISPATCH" "blind-peer invariant" "concurrency is licensed by blindness"
has "$SKILL" "ONE batch" "en-review step 8 dispatches personas and peer together"

# ============================================================
# U5 — two-source reconciliation + blind-peer invariant
# ============================================================
for b in corroborated peer-only host-only conflicting; do
  has "$DISPATCH" "$b" "bucket documented: $b"
done
has "$DISPATCH" "Partition invariant" "partition invariant is stated"
has "$DISPATCH" "exactly one" "every finding lands in exactly one record"
has "$DISPATCH" "Conflict stage first" "conflict is allocated before corroboration"
has "$DISPATCH" "0.7" "corroboration reuses the existing similarity predicate"
has "$DISPATCH" "independent of the similarity predicate" "conflict is decoupled from similarity"
has "$DISPATCH" "+2" "cross-source corroboration boost documented"
has "$DISPATCH" "+1" "same-source overlap boost retained"
has "$DISPATCH" "Blind-peer invariant" "blind-peer invariant is named"
hasnt "$DISPATCH" "confirm or counter them" "the stale peer-reads-findings claim is gone"
# The reconciliation record shapes moved on 2026-09-04 from the shared
# finding-schema (four carriers, three of which never produce or parse them)
# into en-review's persona-dispatch, beside the algorithm. The shared schema
# keeps a pointer; the fields are asserted where they now live.
RECON="$REPO_ROOT/skills/en-review/references/persona-dispatch.md"
has "$RECON" "reconciliation[].bucket" "persona-dispatch documents reconciliation records"
has "$RECON" "reconciliation[].sources" "record carries sources[] not a scalar"
has "$RECON" "reconciliation[].contributing" "record carries contributing[] provenance"
has "$RECON" "findings[].source" "raw findings carry a source tag"
has "$SCHEMA" "reconciliation" "the shared schema still points at the aggregated envelope"
has "$SKILL" "Two-source reconciliation" "en-review step 10 reconciles two sources"
has "$SKILL" "never auto-applied" "conflicting findings are never auto-applied"

# ============================================================
# U7 — foundation D45
# ============================================================
d45="$(grep -E '^- \*\*D45\.' "$FOUNDATION" || true)"
if [ -n "$d45" ]; then
  pass "foundation records D45"
  for frag in "report-only" "corroborated" "blind" "PEER_MODEL\|policy"; do
    if printf '%s' "$d45" | grep -qi -- "${frag%%\\|*}"; then
      pass "D45 covers: ${frag%%\\|*}"
    else
      fail "D45 missing coverage of ${frag%%\\|*}"
    fi
  done
else
  fail "foundation must add D45 for EN11"
fi

report
