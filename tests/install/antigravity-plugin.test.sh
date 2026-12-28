#!/usr/bin/env bash
# tests/install/antigravity-plugin.test.sh
#
# EN33 U3. Antigravity CLI discovers a plugin as a directory under
# ~/.gemini/config/plugins/<name>/ holding plugin.json, skills/<name>/SKILL.md
# and agents/<name>.md. Its agent frontmatter names Antigravity's own tools
# (read_file, run_command, ...), so setup renders each bundled agent rather than
# linking the Claude Code markdown, whose Read/Grep/Bash names Antigravity does
# not know. Every property below is one a broken install would violate quietly:
# agy skips a file it cannot read and still lists the plugin as enabled.

set -u
SELF_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
REPO_ROOT="$(cd "$SELF_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="setup installs Ensemble as an Antigravity plugin"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT INT TERM HUP

SRC="$WORK/src"; mkdir -p "$SRC"
cp "$REPO_ROOT/setup" "$REPO_ROOT/package.json" "$SRC/"; cp -R "$REPO_ROOT/skills" "$SRC/skills"

# A PATH with no real host CLI on it: setup's smoke probe would otherwise spend
# tokens on whichever of claude, codex or agy this machine has. The agy here is
# a stub that records its argv, so --verify-only's validate call is observable.
BIN="$WORK/bin"; mkdir -p "$BIN"
for t in git jq python3 awk sed grep; do p="$(command -v "$t" 2>/dev/null)" && ln -sf "$p" "$BIN/$t"; done
cat > "$WORK/agy-stub" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$AGY_LOG"
echo "Plugin ensemble: valid"
STUB
chmod +x "$WORK/agy-stub"
export AGY_LOG="$WORK/agy.log"
CLEAN_PATH="$BIN:/usr/bin:/bin"

run_setup() {  # <home> [flags...]; output in $WORK/out
  local home="$1"; shift
  ( cd "$WORK" && HOME="$home" PATH="$CLEAN_PATH" bash "$SRC/setup" "$@" ) >"$WORK/out" 2>&1
}
root_of() { printf '%s/.gemini/config/plugins/ensemble' "$1"; }
fm_list() {  # <agent.md> -> the tools list items, one per line
  awk 'NR==1{next} /^---$/{exit} /^tools:/{t=1; next} t && /^  - /{sub(/^  - /,""); print; next} t{t=0}' "$1"
}
canonical_agents=$(ls "$REPO_ROOT"/skills/*/agents/*.md | xargs -n1 basename | sort -u)
canonical_skills=$(ls -d "$REPO_ROOT"/skills/*/ | xargs -n1 basename | sort)
version=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$REPO_ROOT/package.json")

# --- 1. symlink install: plugin.json, linked skills, rendered agents, manifest ---
H1="$WORK/h1"; mkdir -p "$H1"
run_setup "$H1" --host antigravity --symlink; rc=$?
R1="$(root_of "$H1")"
assert_exit_code 0 "$rc" "setup --host antigravity exits 0 ($(tail -1 "$WORK/out"))"
assert_eq "ensemble|$version" "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["name"]+"|"+d["version"])' "$R1/plugin.json" 2>&1)" \
  "plugin.json parses, names the plugin ensemble and carries the package.json version"
assert_eq "$canonical_skills" "$(ls "$R1/skills" | sort)" "every skill is installed under the plugin's skills/"
nonlink=""; for s in "$R1"/skills/*; do [ -L "$s" ] || nonlink="$nonlink $(basename "$s")"; done
assert_eq "" "$(echo $nonlink)" "--symlink links every skill rather than copying it"
assert_eq "$SRC/skills/en-plan" "$(readlink "$R1/skills/en-plan")" "a skill link points into the checkout"
assert_eq "$canonical_agents" "$(ls "$R1/agents" | sort)" "one rendered markdown file per bundled agent"
nonfile=""; for a in "$R1"/agents/*; do { [ -f "$a" ] && [ ! -L "$a" ]; } || nonfile="$nonfile $(basename "$a")"; done
assert_eq "" "$(echo $nonfile)" "agents are rendered files, never links to the Claude Code markdown"
assert_eq "$(printf 'read_file\nrun_command\nwrite_file')" "$(fm_list "$R1/agents/repo-research.md")" \
  "repo-research (Read, Grep, Glob, Write) renders read_file, run_command, write_file"
assert_eq "$(printf 'read_file\nrun_command')" "$(fm_list "$R1/agents/dimension-reviewer.md")" \
  "dimension-reviewer (Read, Grep, Glob) searches through run_command, agy's only search tool"
assert_eq "$(printf 'read_file\nwrite_file\nsearch_web')" "$(fm_list "$R1/agents/web-research.md")" \
  "web-research (no tools line, Edit, NotebookEdit and Bash disallowed) renders read_file, write_file, search_web"
assert_eq "$(printf 'read_file\nrun_command\nsearch_web')" "$(fm_list "$R1/agents/verifier.md")" \
  "verifier (Edit, Write and NotebookEdit disallowed) renders no write tool"
assert_eq "$(printf 'read_file\nrun_command')" "$(fm_list "$R1/agents/code-simplifier.md")" "code-simplifier (Read, Bash) renders read_file, run_command"
bad_model=""; claude_tool=""; for a in "$R1"/agents/*.md; do
  grep -qx 'model: inherit' "$a" || bad_model="$bad_model $(basename "$a")"
  awk 'NR==1{next} /^---$/{exit} {print}' "$a" | grep -Eq '^(disallowedTools|effort):|^  - (Read|Grep|Glob|Bash|Write|Edit|WebSearch|WebFetch)$' && claude_tool="$claude_tool $(basename "$a")"
done
assert_eq "" "$(echo $bad_model)" "every rendered agent says model: inherit"
assert_eq "" "$(echo $claude_tool)" "no rendered frontmatter keeps a Claude tool name, effort or disallowedTools"
assert_eq '"Scans the project codebase' "$(awk 'NR==1{next} /^---$/{exit} /^description:/{print substr($0, 14, 27)}' "$R1/agents/repo-research.md")" \
  "the description is a YAML double-quoted scalar"
body_src=$(awk 'NR==1{next} p{print; next} /^---$/{p=1}' "$SRC/skills/en-plan/agents/repo-research.md")
body_out=$(awk 'NR==1{next} p{print; next} /^---$/{p=1}' "$R1/agents/repo-research.md")
assert_eq "$body_src" "$body_out" "the agent body is copied unchanged"
# The guardrail hook (U4): hooks.json parses, its command names the installed
# script by absolute path, and running it from an unrelated directory, as a
# project's own skills/ would sit, still forces a prompt on a destructive payload.
hook_cmd=$(python3 -c 'import json,sys; h=json.load(open(sys.argv[1]))["ensemble-guardrail"]["PreToolUse"][0]; print(h["matcher"]+" :: "+h["hooks"][0]["command"])' "$R1/hooks.json" 2>&1)
assert_eq "run_command :: bash '$R1/skills/en-guardrail/bin/check-guardrail.sh' --host antigravity" "$hook_cmd" "hooks.json matches run_command with the guardrail command by absolute path"
[ -x "$R1/skills/en-guardrail/bin/check-guardrail.sh" ] && pass "the hook command resolves to an executable script" || fail "the hook command resolves to an executable script"
mkdir -p "$WORK/project/skills/en-guardrail/bin"; printf '#!/bin/sh\n' > "$WORK/project/skills/en-guardrail/bin/check-guardrail.sh"
AGY_RM='{"toolCall":{"name":"run_command","args":{"CommandLine":"rm -rf ~/projects"}},"cwd":"/"}'
hook_out=$(cd "$WORK/project" && printf '%s' "$AGY_RM" | ENSEMBLE_ANALYTICS_DIR="$WORK/analytics" sh -c "${hook_cmd#* :: }")
case "$hook_out" in *'which directory'*) fail "the installed hook judges the command, not a missing cwd" "got: $hook_out" ;; *'"decision":"force_ask"'*) pass "the installed hook forces a prompt on rm -rf from a project holding its own skills/ path" ;; *) fail "the installed hook forces a prompt on rm -rf from a project holding its own skills/ path" "got: $hook_out" ;; esac
written=$( { echo "$R1/plugin.json"; echo "$R1/hooks.json"; ls -d "$R1"/skills/* "$R1"/agents/*; } | sort)
assert_eq "$written" "$(sort "$H1/.ensemble/install-manifest-antigravity.txt")" "the manifest lists exactly the paths written"
[ -e "$H1/.claude" ] || [ -e "$H1/.codex" ] && fail "--host antigravity touches no other host" "$(ls -a "$H1")" || pass "--host antigravity touches no other host"
assert_eq "0" "$(ls -A "$R1/agents" | grep -c '^\.')" "no temp render files are left in agents/"

# --- 2. copy install: real skill directories, the same agents ---
H2="$WORK/h2"; mkdir -p "$H2"
run_setup "$H2" --host antigravity --copy; rc=$?
R2="$(root_of "$H2")"
assert_exit_code 0 "$rc" "setup --host antigravity --copy exits 0"
{ [ -d "$R2/skills/en-plan" ] && [ ! -L "$R2/skills/en-plan" ] && [ -f "$R2/skills/en-plan/SKILL.md" ]; } \
  && pass "--copy installs real skill directories" || fail "--copy installs real skill directories"
hook2=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["ensemble-guardrail"]["PreToolUse"][0]["hooks"][0]["command"])' "$R2/hooks.json" 2>&1)
hook_out=$(cd "$WORK" && printf '%s' "$AGY_RM" | ENSEMBLE_ANALYTICS_DIR="$WORK/analytics" sh -c "$hook2")
case "$hook_out" in *'"decision":"force_ask"'*) pass "the hook command also resolves in copy mode" ;; *) fail "the hook command also resolves in copy mode" "got: $hook_out" ;; esac
diff -r "$R1/agents" "$R2/agents" >/dev/null && pass "rendered agents are identical in copy and symlink mode" || fail "rendered agents are identical in copy and symlink mode" "$(diff -r "$R1/agents" "$R2/agents" | head -5)"

# --- 3. a re-run sweeps what the last run wrote and spares a foreign file ---
echo "mine" > "$R1/notes.md"
mv "$SRC/skills/en-sweep" "$WORK/en-sweep.away"
run_setup "$H1" --host antigravity --symlink; rc=$?
mv "$WORK/en-sweep.away" "$SRC/skills/en-sweep"
assert_exit_code 0 "$rc" "a re-run exits 0"
[ -e "$R1/skills/en-sweep" ] || [ -L "$R1/skills/en-sweep" ] && fail "a skill gone from the source is swept" || pass "a skill gone from the source is swept"
[ -L "$R1/skills/en-plan" ] && [ -f "$R1/plugin.json" ] && pass "the rest are reinstalled, plugin.json included" || fail "the rest are reinstalled, plugin.json included"
assert_eq "mine" "$(cat "$R1/notes.md" 2>/dev/null)" "a foreign file in the plugin root survives the re-run"
grep -q "already exists" "$WORK/out" && fail "a re-run reports nothing as foreign" "$(grep 'already exists' "$WORK/out" | head -2)" || pass "a re-run reports nothing as foreign"

# --- 3b. foreign plugin.json and hooks.json are left alone and never listed ---
H3="$WORK/h3"; R3="$(root_of "$H3")"; mkdir -p "$R3"
echo '{"name":"theirs"}' > "$R3/plugin.json"; echo '{"theirs":{}}' > "$R3/hooks.json"
run_setup "$H3" --host antigravity; rc=$?
assert_exit_code 0 "$rc" "setup over a foreign plugin.json and hooks.json exits 0"
assert_eq '{"name":"theirs"}|{"theirs":{}}' "$(cat "$R3/plugin.json")|$(cat "$R3/hooks.json")" "a foreign plugin.json and hooks.json are left as they were"
grep -qE "/(plugin|hooks)\.json$" "$H3/.ensemble/install-manifest-antigravity.txt" \
  && fail "neither foreign file enters the manifest" "$(grep json "$H3/.ensemble/install-manifest-antigravity.txt")" || pass "neither foreign file enters the manifest"
grep -q "guardrail is not active on Antigravity" "$WORK/out" && pass "a foreign hooks.json is reported, naming the inactive guardrail" || fail "a foreign hooks.json is reported, naming the inactive guardrail" "$(tail -5 "$WORK/out")"

# --- 3c. a plugin root holding a quote or backslash gets no hook command ---
# The root is embedded in a single-quoted sh -c string inside JSON, so setup
# refuses it rather than escape it.
for odd in "h'q" 'h\b' 'h"d'; do
  HQ="$WORK/$odd"; mkdir -p "$HQ"
  run_setup "$HQ" --host antigravity; rc=$?
  RQ="$(root_of "$HQ")"
  { [ "$rc" -eq 0 ] && [ -f "$RQ/plugin.json" ] && [ ! -e "$RQ/hooks.json" ] && grep -q "quote or backslash" "$WORK/out" \
    && ! grep -q "hooks.json" "$HQ/.ensemble/install-manifest-antigravity.txt"; } \
    && pass "a root containing $odd installs without a hook and says why" \
    || fail "a root containing $odd installs without a hook and says why" "rc=$rc $(grep -i 'guardrail\|quote' "$WORK/out" | head -2)"
done

# --- 4. auto installs Antigravity when its directory exists; both never does ---
H4="$WORK/h4"; mkdir -p "$H4/.gemini/antigravity-cli"
run_setup "$H4" --host auto; rc=$?
assert_exit_code 0 "$rc" "--host auto with only ~/.gemini/antigravity-cli exits 0"
[ -f "$(root_of "$H4")/plugin.json" ] && pass "auto installs the Antigravity plugin" || fail "auto installs the Antigravity plugin" "$(tail -3 "$WORK/out")"
[ -e "$H4/.claude" ] || [ -e "$H4/.codex" ] && fail "auto installs no host whose directory is absent" || pass "auto installs no host whose directory is absent"
H4b="$WORK/h4b"; mkdir -p "$H4b/.gemini/antigravity-cli"
run_setup "$H4b" --host both; rc=$?
assert_exit_code 0 "$rc" "--host both exits 0"
[ -e "$H4b/.gemini/config" ] && fail "--host both never installs Antigravity" || pass "--host both never installs Antigravity"
H4c="$WORK/h4c"; mkdir -p "$H4c"
run_setup "$H4c" --host all; rc=$?
assert_exit_code 0 "$rc" "--host all exits 0"
{ [ -d "$H4c/.claude/skills" ] && [ -d "$H4c/.codex/agents" ] && [ -f "$(root_of "$H4c")/plugin.json" ]; } \
  && pass "--host all installs all three hosts" || fail "--host all installs all three hosts" "$(ls -a "$H4c")"
H4d="$WORK/h4d"; mkdir -p "$H4d"
run_setup "$H4d" --host auto; rc=$?
[ "$rc" -ne 0 ] && grep -q "antigravity-cli" "$WORK/out" \
  && pass "auto with no host directory fails and names the Antigravity directory too" \
  || fail "auto with no host directory fails and names the Antigravity directory too" "rc=$rc $(tail -1 "$WORK/out")"

# --- 5. an unmapped tool refuses that agent by name, exit 3 ---
BAD="$SRC/skills/en-plan/agents/frob-agent.md"
printf -- '---\nname: frob-agent\ndescription: "x"\nmodel: sonnet\ntools: Read, Frobnicate\n---\n# frob\n' > "$BAD"
H5="$WORK/h5"; mkdir -p "$H5"
run_setup "$H5" --host antigravity; rc=$?
rm -f "$BAD"
assert_exit_code 3 "$rc" "an unmapped tool makes setup exit 3"
grep -q "Frobnicate" "$WORK/out" && pass "the refusal names the unmapped tool" || fail "the refusal names the unmapped tool" "$(tail -3 "$WORK/out")"
[ -e "$(root_of "$H5")/agents/frob-agent.md" ] && fail "no file is written for the refused agent" || pass "no file is written for the refused agent"
[ -f "$(root_of "$H5")/agents/repo-research.md" ] && pass "the other agents still render" || fail "the other agents still render"

# --- 6. a dot-dot manifest line is refused; nothing outside the root is touched ---
H6="$WORK/h6"; mkdir -p "$H6"
run_setup "$H6" --host antigravity
R6="$(root_of "$H6")"
mkdir -p "$H6/.gemini/config/.ssh"; echo key > "$H6/.gemini/config/.ssh/id"
echo "$R6/../../.ssh" >> "$H6/.ensemble/install-manifest-antigravity.txt"
run_setup "$H6" --host antigravity; rc=$?
assert_exit_code 0 "$rc" "a re-run with a dot-dot manifest line exits 0"
assert_eq "key" "$(cat "$H6/.gemini/config/.ssh/id" 2>/dev/null)" "the path the dot-dot line names is untouched"
grep -q "manifest path contains .." "$WORK/out" && pass "the dot-dot line is refused with the existing warning" || fail "the dot-dot line is refused with the existing warning"

# --- 7. plugin.json and hooks.json are sweepable under the antigravity slug only ---
H7="$WORK/h7"; mkdir -p "$H7/.codex"
echo keep > "$H7/.codex/plugin.json"
mkdir -p "$H7/.ensemble"; echo "$H7/.codex/plugin.json" > "$H7/.ensemble/install-manifest-codex.txt"
run_setup "$H7" --host codex; rc=$?
assert_exit_code 0 "$rc" "setup --host codex exits 0"
assert_eq "keep" "$(cat "$H7/.codex/plugin.json" 2>/dev/null)" "a codex manifest naming <root>/plugin.json does not delete it"
grep -q "outside $H7/.codex" "$WORK/out" && pass "the codex manifest line is refused as outside the allowlist" || fail "the codex manifest line is refused as outside the allowlist" "$(grep plugin.json "$WORK/out")"

# --- 8. --verify-only validates an installed plugin through agy ---
ln -sf "$WORK/agy-stub" "$BIN/agy"; : > "$AGY_LOG"
run_setup "$H1" --host antigravity --verify-only; rc=$?
assert_exit_code 0 "$rc" "--verify-only exits 0"
grep -qxF "plugin validate $R1" "$AGY_LOG" && pass "--verify-only runs agy plugin validate on the plugin root" || fail "--verify-only runs agy plugin validate on the plugin root" "$(cat "$AGY_LOG")"
grep -q "Plugin ensemble: valid" "$WORK/out" && pass "--verify-only reports validate's last line" || fail "--verify-only reports validate's last line"
grep -q "No files written" "$WORK/out" && pass "--verify-only writes nothing" || fail "--verify-only writes nothing"
grep -q "Antigravity guardrail: ✓" "$WORK/out" && pass "--verify-only runs the installed hook and sees it ask" || fail "--verify-only runs the installed hook and sees it ask" "$(grep -i guardrail "$WORK/out")"

# --- 8b. --verify-only warns when agy would have Claude review Claude (EN34 U2) ---
# Advisory only: the exit status is the same whether or not it warns.
mkdir -p "$H1/.ensemble"; vo_rcs=""; vo_warn=""
for cfg in '{"peer_for_claude":"codex agy","peer_model_antigravity":"claude-sonnet-5-5-high"}' \
           '{"peer_for_claude":"codex agy","peer_model_antigravity":"gemini-4-neon"}' \
           '{"peer_model_antigravity":"claude-sonnet-5-5-high"}'; do
  printf '%s\n' "$cfg" > "$H1/.ensemble/config.json"
  run_setup "$H1" --host antigravity --verify-only; vo_rcs="$vo_rcs $?"
  if grep -q "Antigravity peer: ⚠" "$WORK/out"; then vo_warn="$vo_warn y"; else vo_warn="$vo_warn n"; fi
  [ "$vo_warn" != " y" ] || vo_line=$(grep "Antigravity peer: ⚠" "$WORK/out")
done
assert_contains "${vo_line:-}" "peer_for_claude names agy with a Claude model (claude-sonnet-5-5-high)" "--verify-only names the Claude model it warns about"
assert_eq " y n n" "$vo_warn" "--verify-only warns only when peer_for_claude names agy and peer_model_antigravity is a Claude model"
assert_eq " 0 0 0" "$vo_rcs" "--verify-only exits the same with or without the warning"
rm -f "$H1/.ensemble/config.json"
rm -f "$BIN/agy"
# A hook that cannot run prints nothing, which agy reads as no objection.
python3 -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p)); h=d["ensemble-guardrail"]["PreToolUse"][0]["hooks"][0]; h["command"]=h["command"].replace("check-guardrail.sh","gone.sh"); json.dump(d,open(p,"w"))' "$R2/hooks.json"
run_setup "$H2" --host antigravity --verify-only
grep -q "Antigravity guardrail: ⚠" "$WORK/out" && pass "--verify-only flags a hook whose script is missing" || fail "--verify-only flags a hook whose script is missing" "$(grep -i guardrail "$WORK/out")"


# --- 9. agent_model_antigravity_<tier> sets each agent's model tier (EN34 U3) ---
# The source frontmatter's alias names the tier: haiku retrieval, sonnet
# evidence, opus ceiling. agy accepts inherit, flash, flash_lite and pro only.
src_tier() {  # <agent name> -> the tier of the first carrier's copy
  case "$(awk 'NR==1{next} /^---$/{exit} /^model:/{print $2}' "$(ls "$REPO_ROOT"/skills/*/agents/"$1".md | head -1)")" in
    haiku) echo retrieval ;; sonnet) echo evidence ;; *) echo ceiling ;;
  esac
}
H9="$WORK/h9"; mkdir -p "$H9/.ensemble"
printf '{"agent_model_antigravity_retrieval":"flash_lite","agent_model_antigravity_evidence":"pro","agent_model_antigravity_ceiling":"flash"}\n' > "$H9/.ensemble/config.json"
run_setup "$H9" --host antigravity --symlink; rc=$?
assert_exit_code 0 "$rc" "setup with the Antigravity tier keys exits 0"
R9="$(root_of "$H9")"; wrong=""; seen=""
for a in "$R9"/agents/*.md; do
  n=$(basename "$a" .md); t=$(src_tier "$n")
  case "$t" in retrieval) want=flash_lite ;; evidence) want=pro ;; *) want=flash ;; esac
  case " $seen " in *" $t "*) ;; *) seen="$seen $t" ;; esac
  grep -qx "model: $want" "$a" || wrong="$wrong $n:$(awk '/^model:/{print $2; exit}' "$a")"
done
assert_eq "" "$(echo $wrong)" "each agent renders the tier its source names: retrieval flash_lite, evidence pro, ceiling flash"
assert_eq "3" "$(echo $seen | wc -w | tr -d ' ')" "the bundled agents span all three tiers, so each key is exercised"
grep -q "rendered agents/repo-research.md (tools:.*; model: pro" "$WORK/out" \
  && pass "setup logs the rendered tier" || fail "setup logs the rendered tier" "$(grep 'agents/repo-research' "$WORK/out")"

printf '{"agent_model_antigravity_retrieval":"gemini-4-neon-low","agent_model_claude_retrieval":"haiku","agent_model_claude_evidence":"opus"}\n' > "$H9/.ensemble/config.json"
run_setup "$H9" --host antigravity --symlink
bad=""; for a in "$R9"/agents/*.md; do grep -qx 'model: inherit' "$a" || bad="$bad $(basename "$a")"; done
assert_eq "" "$(echo $bad)" "a model id in a tier key, and Claude keys, leave every agy agent at model: inherit"

# --- 10. the closing smoke test covers agy with the flags its peer boundary needs ---
ln -sf "$WORK/agy-stub" "$BIN/agy"; : > "$AGY_LOG"
run_setup "$H1" --host antigravity --symlink
grep -q "Antigravity CLI: ✓ flags accepted" "$WORK/out" \
  && pass "setup reports agy's flags" || fail "setup reports agy's flags" "$(grep -A4 'smoke test' "$WORK/out")"
probe=$(grep -- '--output-format json' "$AGY_LOG")
for flag in --disable-slash-commands --settings --print-timeout; do
  case "$probe" in *"$flag"*) pass "the agy probe sends $flag" ;; *) fail "the agy probe sends $flag" "$probe" ;; esac
done
rm "$BIN/agy"
run_setup "$H1" --host antigravity --symlink; rc=$?
assert_exit_code 0 "$rc" "setup without agy on PATH exits 0"
grep -q "Antigravity CLI:" "$WORK/out" && fail "no agy on PATH, no agy line" || pass "no agy on PATH, no agy line"

report
