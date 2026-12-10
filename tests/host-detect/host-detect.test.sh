#!/usr/bin/env bash
# Host-detection tests.
#
# Mock the environment (CLAUDE_CODE_VERSION, CODEX_HOME, ENSEMBLE_HOST,
# ~/.ensemble/config.json) and PATH (presence of `claude` / `codex` shims),
# then `eval` bin/ensemble-detect-host's output and assert the resolved
# variables.

set -u
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
. "$REPO_ROOT/tests/lib/assert.sh"
TEST_NAME="host-detect"

# en-review's copy: it resolves a peer on every run, so it is the carrier that
# cannot drop this script. (en-brainstorm's copy was the target until
# 2026-09-03, when that skill stopped carrying host detection.)
DETECT="$REPO_ROOT/skills/en-review/scripts/ensemble-detect-host"

# Helper: set up a mocked environment and run detect.
# $1 = scenario label (for failure diagnostics)
# Then a series of KEY=VALUE pairs describing the scenario:
#   has_claude=true|false
#   has_codex=true|false
#   env_claude=true|false   (CLAUDE_CODE_VERSION set)
#   env_codex=true|false    (CODEX_HOME set)
#   override=auto|cross-agent-only|single-agent-only|off  (~/.ensemble/config.json)
#   ensemble_host=<value>   (ENSEMBLE_HOST env var)
#   config_json=<json>      (written verbatim as config.json; replaces override=)
#
# Returns by setting OUTPUT_HOST, OUTPUT_PEER, OUTPUT_PEER_MODE, OUTPUT_PEER_CMD,
# OUTPUT_PEER_AVAILABLE.

run_scenario() {
  local label="$1"; shift
  local has_claude="false" has_codex="false" has_agy="false"
  local env_claude="false" env_codex="false" env_agy="false" env_claudecode="false"
  local override="auto"
  local ensemble_host=""
  local config_json=""

  while [ $# -gt 0 ]; do
    case "$1" in
      has_claude=*)    has_claude="${1#has_claude=}";    shift ;;
      has_codex=*)     has_codex="${1#has_codex=}";      shift ;;
      has_agy=*)       has_agy="${1#has_agy=}";          shift ;;
      env_agy=*)       env_agy="${1#env_agy=}";          shift ;;
      env_claudecode=*) env_claudecode="${1#env_claudecode=}"; shift ;;
      env_claude=*)    env_claude="${1#env_claude=}";    shift ;;
      env_codex=*)     env_codex="${1#env_codex=}";      shift ;;
      override=*)      override="${1#override=}";        shift ;;
      ensemble_host=*) ensemble_host="${1#ensemble_host=}"; shift ;;
      config_json=*)   config_json="${1#config_json=}";  shift ;;
      *) shift ;;
    esac
  done

  local tmpdir
  tmpdir=$(mktemp -d)
  local shim_dir="$tmpdir/bin"
  local home_dir="$tmpdir/home"
  mkdir -p "$shim_dir" "$home_dir/.ensemble"

  # PATH shims: only include the CLIs we want to be "installed"
  if [ "$has_claude" = "true" ]; then
    cat > "$shim_dir/claude" <<'EOF'
#!/usr/bin/env bash
echo "{}"
EOF
    chmod +x "$shim_dir/claude"
  fi
  if [ "$has_codex" = "true" ]; then
    cat > "$shim_dir/codex" <<'EOF'
#!/usr/bin/env bash
echo "{}"
EOF
    chmod +x "$shim_dir/codex"
  fi
  if [ "$has_agy" = "true" ]; then
    printf '#!/usr/bin/env bash\necho "{}"\n' > "$shim_dir/agy"
    chmod +x "$shim_dir/agy"
  fi

  # ~/.ensemble/config.json with the chosen override, or config_json verbatim
  if [ -n "$config_json" ]; then
    printf '%s\n' "$config_json" > "$home_dir/.ensemble/config.json"
  else
    printf '{ "peer_mode_override": "%s" }\n' "$override" > "$home_dir/.ensemble/config.json"
  fi

  # Run detect with mocked PATH and HOME
  local env_args=()
  [ "$env_claude" = "true" ] && env_args+=("CLAUDE_CODE_VERSION=test")
  [ "$env_codex" = "true" ]  && env_args+=("CODEX_HOME=$home_dir/.codex")
  [ -n "$ensemble_host" ]    && env_args+=("ENSEMBLE_HOST=$ensemble_host")
  [ "$env_agy" = "true" ]    && env_args+=("ANTIGRAVITY_AGENT=1")
  [ "$env_claudecode" = "true" ] && env_args+=("CLAUDECODE=1")

  local detect_output
  detect_output=$(env -i PATH="$shim_dir:/usr/bin:/bin" HOME="$home_dir" ${env_args[@]+"${env_args[@]}"} "$DETECT" 2>"$tmpdir/stderr")
  OUTPUT_STDERR="$(cat "$tmpdir/stderr")"
  OUTPUT_RAW="$detect_output"
  OUTPUT_CACHE_FILES="$(cd "$home_dir/.ensemble" && ls host-cache-*.env 2>/dev/null | tr '\n' ' ')"

  # Eval the output to populate our shell with the detected variables
  unset HOST HOST_CMD HOST_FORMAT PEER PEER_MODE PEER_CMD PEER_FORMAT PEER_TURNS PEER_AVAILABLE
  eval "$detect_output"
  OUTPUT_HOST_CMD="${HOST_CMD:-}"
  OUTPUT_HOST_FORMAT="${HOST_FORMAT:-}"
  OUTPUT_PEER_FORMAT="${PEER_FORMAT:-}"
  OUTPUT_PEER_TURNS="${PEER_TURNS:-}"

  OUTPUT_HOST="${HOST:-}"
  OUTPUT_PEER="${PEER:-}"
  OUTPUT_PEER_MODE="${PEER_MODE:-}"
  OUTPUT_PEER_CMD="${PEER_CMD:-}"
  OUTPUT_PEER_AVAILABLE="${PEER_AVAILABLE:-}"

  rm -rf "$tmpdir"
}

# --- Scenario: Claude env present, both CLIs installed → cross-agent ---
run_scenario "claude-env-both-clis" \
  env_claude=true has_claude=true has_codex=true override=auto
assert_eq "claude-code" "$OUTPUT_HOST" "[both-clis] HOST=claude-code"
assert_eq "codex" "$OUTPUT_PEER" "[both-clis] PEER=codex"
assert_eq "cross-agent" "$OUTPUT_PEER_MODE" "[both-clis] PEER_MODE=cross-agent"
assert_eq "codex exec" "$OUTPUT_PEER_CMD" "[both-clis] PEER_CMD=codex exec"
assert_eq "true" "$OUTPUT_PEER_AVAILABLE" "[both-clis] PEER_AVAILABLE=true"

# --- Scenario: Claude env present, only Claude CLI installed → single-agent fallback ---
run_scenario "claude-env-claude-only" \
  env_claude=true has_claude=true has_codex=false override=auto
assert_eq "claude-code" "$OUTPUT_HOST" "[claude-only] HOST=claude-code"
assert_eq "claude-code" "$OUTPUT_PEER" "[claude-only] PEER=claude-code (self-fallback)"
assert_eq "single-agent-fallback" "$OUTPUT_PEER_MODE" "[claude-only] PEER_MODE=single-agent-fallback"
assert_eq "claude -p" "$OUTPUT_PEER_CMD" "[claude-only] PEER_CMD=claude -p"
assert_eq "true" "$OUTPUT_PEER_AVAILABLE" "[claude-only] PEER_AVAILABLE=true"

# --- Scenario: Codex env present, only Codex CLI installed → single-agent fallback ---
run_scenario "codex-env-codex-only" \
  env_codex=true has_claude=false has_codex=true override=auto
assert_eq "codex" "$OUTPUT_HOST" "[codex-only] HOST=codex"
assert_eq "codex" "$OUTPUT_PEER" "[codex-only] PEER=codex (self-fallback)"
assert_eq "single-agent-fallback" "$OUTPUT_PEER_MODE" "[codex-only] PEER_MODE=single-agent-fallback"
assert_eq "codex exec" "$OUTPUT_PEER_CMD" "[codex-only] PEER_CMD=codex exec"

# --- Scenario: peer_mode_override=off → PEER disabled regardless ---
run_scenario "override-off" \
  env_claude=true has_claude=true has_codex=true override=off
assert_eq "off" "$OUTPUT_PEER_MODE" "[override-off] PEER_MODE=off"
assert_eq "false" "$OUTPUT_PEER_AVAILABLE" "[override-off] PEER_AVAILABLE=false"

# --- Scenario: peer_mode_override=cross-agent-only with no other CLI → off + warning ---
run_scenario "cross-agent-only-no-peer-cli" \
  env_claude=true has_claude=true has_codex=false override=cross-agent-only
assert_eq "off" "$OUTPUT_PEER_MODE" "[cross-only-no-peer] PEER_MODE=off"
assert_eq "false" "$OUTPUT_PEER_AVAILABLE" "[cross-only-no-peer] PEER_AVAILABLE=false"

# --- Scenario: peer_mode_override=single-agent-only forces fallback even with both CLIs ---
run_scenario "single-only-with-both" \
  env_claude=true has_claude=true has_codex=true override=single-agent-only
assert_eq "single-agent-fallback" "$OUTPUT_PEER_MODE" "[single-only] PEER_MODE=single-agent-fallback"
assert_eq "claude -p" "$OUTPUT_PEER_CMD" "[single-only] PEER_CMD=claude -p"

# --- Scenario: ENSEMBLE_HOST=codex override ---
run_scenario "ensemble-host-codex" \
  has_claude=true has_codex=true override=auto ensemble_host=codex
assert_eq "codex" "$OUTPUT_HOST" "[ENSEMBLE_HOST=codex] HOST=codex"
assert_eq "claude" "$OUTPUT_PEER" "[ENSEMBLE_HOST=codex] PEER=claude"

# --- Scenario: shell-escape round-trip with eval ---
# Ensure values with spaces (HOST_CMD=claude -p) round-trip correctly.
run_scenario "shell-escape-round-trip" \
  env_claude=true has_claude=true has_codex=true override=auto

# After eval, $PEER_CMD should be a single string "codex exec" and unquoted
# expansion should split it into 2 args.
set -- $OUTPUT_PEER_CMD
assert_eq "2" "$#" "PEER_CMD splits into 2 args under unquoted expansion"
assert_eq "codex" "$1" "PEER_CMD first arg is codex"
assert_eq "exec" "$2" "PEER_CMD second arg is exec"

# --- Scenario: recursion guard short-circuit ---
# When ENSEMBLE_PEER_REVIEW=true, detect must skip the work entirely and
# emit PEER_AVAILABLE=false. Tests pass even with no CLIs installed,
# because the guard fires before any CLI lookup.
recursion_tmp=$(mktemp -d)
recursion_out=$(env -i PATH="/usr/bin:/bin" HOME="$recursion_tmp" \
  ENSEMBLE_PEER_REVIEW=true "$DETECT" 2>/dev/null)
unset HOST PEER PEER_MODE PEER_CMD PEER_AVAILABLE
eval "$recursion_out"
assert_eq "false" "${PEER_AVAILABLE:-}" "[recursion-guard] PEER_AVAILABLE=false"
assert_eq "off" "${PEER_MODE:-}" "[recursion-guard] PEER_MODE=off"
if echo "$recursion_out" | grep -q "DETECT_REASON=recursion-guard"; then
  pass "[recursion-guard] emits DETECT_REASON=recursion-guard"
else
  fail "[recursion-guard] should emit DETECT_REASON=recursion-guard" "$recursion_out"
fi
# Cache file should NOT be written when recursion guard fires
if [ ! -f "$recursion_tmp/.ensemble/host-cache-claude-code.env" ]; then
  pass "[recursion-guard] does not write cache"
else
  fail "[recursion-guard] should not write cache" "cache file exists at $recursion_tmp/.ensemble/host-cache-claude-code.env"
fi
rm -rf "$recursion_tmp"

# --- Scenario: cache hit on second invocation ---
cache_tmp=$(mktemp -d)
cache_shim="$cache_tmp/bin"
cache_home="$cache_tmp/home"
mkdir -p "$cache_shim" "$cache_home/.ensemble"
cat > "$cache_shim/claude" <<'EOF'
#!/usr/bin/env bash
echo "{}"
EOF
chmod +x "$cache_shim/claude"
cat > "$cache_shim/codex" <<'EOF'
#!/usr/bin/env bash
echo "{}"
EOF
chmod +x "$cache_shim/codex"
cat > "$cache_home/.ensemble/config.json" <<EOF
{ "peer_mode_override": "auto" }
EOF
# Older than any cache this block writes: the cache answers only while it is
# strictly newer than config.json.
touch -t "$(date -v-10M +%Y%m%d%H%M.%S 2>/dev/null || date -d '10 minutes ago' +%Y%m%d%H%M.%S)" "$cache_home/.ensemble/config.json"

# First invocation: cache miss → script runs full path
out1=$(env -i PATH="$cache_shim:/usr/bin:/bin" HOME="$cache_home" \
  CLAUDE_CODE_VERSION=test "$DETECT" 2>/dev/null)
if [ -f "$cache_home/.ensemble/host-cache-claude-code.env" ]; then
  pass "[cache] first invocation writes cache file"
else
  fail "[cache] first invocation should write cache" "no cache file at $cache_home/.ensemble/host-cache-claude-code.env"
fi

# Tamper with the cache file so we can prove the second invocation reads from it
echo "HOST='cache-marker'" > "$cache_home/.ensemble/host-cache-claude-code.env"
echo "PEER_AVAILABLE='cache-marker-flag'" >> "$cache_home/.ensemble/host-cache-claude-code.env"

# Second invocation: cache hit → emits the tampered content (proving it didn't re-run detection)
out2=$(env -i PATH="$cache_shim:/usr/bin:/bin" HOME="$cache_home" \
  CLAUDE_CODE_VERSION=test "$DETECT" 2>/dev/null)
unset HOST PEER_AVAILABLE
eval "$out2"
assert_eq "cache-marker" "${HOST:-}" "[cache] second invocation reads from cache (HOST tampered)"
assert_eq "cache-marker-flag" "${PEER_AVAILABLE:-}" "[cache] second invocation reads from cache (PEER_AVAILABLE tampered)"

# --no-cache flag bypasses cache → re-runs detection
out3=$(env -i PATH="$cache_shim:/usr/bin:/bin" HOME="$cache_home" \
  CLAUDE_CODE_VERSION=test "$DETECT" --no-cache 2>/dev/null)
unset HOST PEER_AVAILABLE
eval "$out3"
assert_eq "claude-code" "${HOST:-}" "[cache] --no-cache bypasses cache and re-runs detection"

# ENSEMBLE_DETECT_NO_CACHE env var also bypasses cache
out4=$(env -i PATH="$cache_shim:/usr/bin:/bin" HOME="$cache_home" \
  CLAUDE_CODE_VERSION=test ENSEMBLE_DETECT_NO_CACHE=true "$DETECT" 2>/dev/null)
unset HOST PEER_AVAILABLE
eval "$out4"
assert_eq "claude-code" "${HOST:-}" "[cache] ENSEMBLE_DETECT_NO_CACHE=true bypasses cache"

rm -rf "$cache_tmp"

# --- Scenario: the cache is keyed by host, and a live signal beats another host's file ---
# Observed 2026-11-04: a fresh cache written by a Codex session was read before
# any live signal, so a Claude Code session got a Claude peer labelled cross-agent.
key_tmp=$(mktemp -d)
key_home="$key_tmp/home"
key_shim="$key_tmp/bin"
mkdir -p "$key_home/.ensemble" "$key_shim"
for c in claude codex; do printf '#!/usr/bin/env bash\necho "{}"\n' > "$key_shim/$c"; chmod +x "$key_shim/$c"; done
plant() { printf "HOST='%s'\nPEER='planted'\nPEER_MODE='cross-agent'\n" "$1" > "$key_home/.ensemble/$2"; }
key_detect() { env -i PATH="$key_shim:/usr/bin:/bin" HOME="$key_home" "$@" "$DETECT" 2>/dev/null; }
key_reset() { rm -f "$key_home/.ensemble/"*.env; unset HOST PEER; }

# With only codex on PATH the inverse-CLI fallback says codex, so a claude-code
# answer can only come from the live signal, not from the fallback.
rm -f "$key_shim/claude"
for signal in CLAUDECODE=1 CLAUDE_CODE_ENTRYPOINT=cli; do
  key_reset; plant codex host-cache-codex.env; plant codex host-cache.env
  eval "$(key_detect "$signal")"
  assert_eq "claude-code" "${HOST:-}" "[cache-key] $signal beats a fresh codex cache, keyed or old"
  assert_eq "codex" "${PEER:-}" "[cache-key] and the peer is the other CLI, not a cached one"
done
printf '#!/usr/bin/env bash\necho "{}"\n' > "$key_shim/claude"; chmod +x "$key_shim/claude"

key_reset; plant claude-code host-cache-claude-code.env; before=$(cat "$key_home/.ensemble/host-cache-claude-code.env")
eval "$(key_detect CODEX_HOME=/x)"
assert_eq "codex" "${HOST:-}" "[cache-key] CODEX_HOME beats a fresh claude-code cache"
assert_eq "$before" "$(cat "$key_home/.ensemble/host-cache-claude-code.env")" "[cache-key] the other host's file is untouched"

# Both CLIs on PATH: the fallback says claude-code, so codex can only come from ENSEMBLE_HOST.
key_reset; plant claude-code host-cache-claude-code.env; plant claude-code host-cache.env
eval "$(key_detect ENSEMBLE_HOST=codex)"
assert_eq "codex" "${HOST:-}" "[cache-key] ENSEMBLE_HOST beats a fresh cache from the other host"

# Same host, fresh file: the slow probe does not rerun.
key_reset; plant claude-code host-cache-claude-code.env
eval "$(key_detect CLAUDECODE=1)"
assert_eq "planted" "${PEER:-}" "[cache-key] the same host reads its own cache"
rm -rf "$key_tmp"
unset HOST PEER

# --- Scenario: stale cache (TTL exceeded) is bypassed ---
ttl_tmp=$(mktemp -d)
ttl_home="$ttl_tmp/home"
ttl_shim="$ttl_tmp/bin"
mkdir -p "$ttl_home/.ensemble" "$ttl_shim"
cat > "$ttl_shim/claude" <<'EOF'
#!/usr/bin/env bash
echo "{}"
EOF
chmod +x "$ttl_shim/claude"
cat > "$ttl_shim/codex" <<'EOF'
#!/usr/bin/env bash
echo "{}"
EOF
chmod +x "$ttl_shim/codex"
cat > "$ttl_home/.ensemble/config.json" <<EOF
{ "peer_mode_override": "auto" }
EOF

# Plant a stale cache (mtime in the past) with tampered content
echo "HOST='stale-marker'" > "$ttl_home/.ensemble/host-cache-claude-code.env"
# Set mtime to 2 hours ago (well beyond default 60-minute TTL)
touch -t "$(date -v-2H +%Y%m%d%H%M.%S 2>/dev/null || date -d '2 hours ago' +%Y%m%d%H%M.%S)" \
  "$ttl_home/.ensemble/host-cache-claude-code.env" 2>/dev/null

out5=$(env -i PATH="$ttl_shim:/usr/bin:/bin" HOME="$ttl_home" \
  CLAUDE_CODE_VERSION=test "$DETECT" 2>/dev/null)
unset HOST
eval "$out5"
assert_eq "claude-code" "${HOST:-}" "[cache-ttl] stale cache (2h old) is bypassed; detection re-runs"

rm -rf "$ttl_tmp"

# --- Antigravity (EN33 U1) ---------------------------------------------------
# agy sets ANTIGRAVITY_AGENT=1 in every shell it spawns and passes the parent
# environment through, so an agy launched from a Claude Code terminal also
# carries CLAUDECODE=1 (observed 2026-12-09, agy 1.5.27). ANTIGRAVITY_AGENT is
# therefore checked first.
run_scenario "agy-all-clis" env_agy=true has_claude=true has_codex=true has_agy=true
assert_eq "antigravity" "$OUTPUT_HOST" "[agy-all] HOST=antigravity"
assert_eq "agy" "$OUTPUT_HOST_CMD" "[agy-all] HOST_CMD=agy (prompt on stdin; -p takes a value)"
assert_eq "--output-format json" "$OUTPUT_HOST_FORMAT" "[agy-all] HOST_FORMAT=--output-format json"
assert_eq "claude" "$OUTPUT_PEER" "[agy-all] PEER=claude (first candidate)"
assert_eq "cross-agent" "$OUTPUT_PEER_MODE" "[agy-all] PEER_MODE=cross-agent"
assert_eq "claude -p" "$OUTPUT_PEER_CMD" "[agy-all] PEER_CMD=claude -p"
assert_eq "--max-turns 1" "$OUTPUT_PEER_TURNS" "[agy-all] PEER_TURNS for a claude peer"
assert_eq "host-cache-antigravity.env " "$OUTPUT_CACHE_FILES" "[agy-all] cache is keyed host-cache-antigravity.env"

run_scenario "agy-codex-only" env_agy=true has_codex=true has_agy=true
assert_eq "antigravity" "$OUTPUT_HOST" "[agy-codex] HOST=antigravity"
assert_eq "codex" "$OUTPUT_PEER" "[agy-codex] PEER=codex (second candidate)"
assert_eq "codex exec" "$OUTPUT_PEER_CMD" "[agy-codex] PEER_CMD=codex exec"
assert_eq "" "$OUTPUT_PEER_TURNS" "[agy-codex] PEER_TURNS empty for codex"

run_scenario "agy-alone" env_agy=true has_agy=true
assert_eq "antigravity" "$OUTPUT_HOST" "[agy-alone] HOST=antigravity"
assert_eq "single-agent-fallback" "$OUTPUT_PEER_MODE" "[agy-alone] PEER_MODE=single-agent-fallback"
assert_eq "antigravity" "$OUTPUT_PEER" "[agy-alone] PEER=antigravity"
assert_eq "agy" "$OUTPUT_PEER_CMD" "[agy-alone] PEER_CMD=agy"
assert_eq "--output-format json" "$OUTPUT_PEER_FORMAT" "[agy-alone] PEER_FORMAT=--output-format json"
assert_eq "" "$OUTPUT_PEER_TURNS" "[agy-alone] PEER_TURNS empty for agy"

run_scenario "agy-inside-claude-terminal" env_agy=true env_claudecode=true has_claude=true has_codex=true has_agy=true
assert_eq "antigravity" "$OUTPUT_HOST" "[agy+CLAUDECODE] ANTIGRAVITY_AGENT wins over an inherited CLAUDECODE"

run_scenario "ensemble-host-agy" ensemble_host=agy has_claude=true has_codex=true
assert_eq "antigravity" "$OUTPUT_HOST" "[ENSEMBLE_HOST=agy] normalises to antigravity"
assert_eq "claude" "$OUTPUT_PEER" "[ENSEMBLE_HOST=agy] PEER=claude"
run_scenario "ensemble-host-antigravity" ensemble_host=antigravity has_codex=true
assert_eq "antigravity" "$OUTPUT_HOST" "[ENSEMBLE_HOST=antigravity] HOST=antigravity"
assert_eq "codex" "$OUTPUT_PEER" "[ENSEMBLE_HOST=antigravity] PEER=codex"
run_scenario "ensemble-host-gemini" ensemble_host=gemini has_claude=true has_codex=true
assert_eq "claude-code" "$OUTPUT_HOST" "[ENSEMBLE_HOST=gemini] still falls back to claude-code"

run_scenario "path-agy-only" has_agy=true
assert_eq "antigravity" "$OUTPUT_HOST" "[PATH agy only] fallback picks antigravity"
run_scenario "path-all-three" has_claude=true has_codex=true has_agy=true
assert_eq "claude-code" "$OUTPUT_HOST" "[PATH all three] fallback unchanged: claude-code"

run_scenario "claude-host-ignores-agy" env_claude=true has_codex=true has_agy=true
assert_eq "codex" "$OUTPUT_PEER" "[claude host] PEER stays codex with agy on PATH"
run_scenario "claude-host-agy-no-codex" env_claude=true has_claude=true has_agy=true
assert_eq "single-agent-fallback" "$OUTPUT_PEER_MODE" "[claude host] agy is never a peer for claude-code"
run_scenario "codex-host-ignores-agy" env_codex=true has_claude=true has_agy=true
assert_eq "claude" "$OUTPUT_PEER" "[codex host] PEER stays claude with agy on PATH"

run_scenario "agy-cross-only-no-candidate" env_agy=true has_agy=true override=cross-agent-only
assert_eq "off" "$OUTPUT_PEER_MODE" "[agy cross-only] PEER_MODE=off with no claude or codex"
assert_eq "false" "$OUTPUT_PEER_AVAILABLE" "[agy cross-only] PEER_AVAILABLE=false"
case "$OUTPUT_STDERR" in
  *claude*codex*|*codex*claude*) pass "[agy cross-only] warning names claude and codex" ;;
  *) fail "[agy cross-only] warning names claude and codex" "$OUTPUT_STDERR" ;;
esac

run_scenario "agy-single-only" env_agy=true has_claude=true has_agy=true override=single-agent-only
assert_eq "agy" "$OUTPUT_PEER_CMD" "[agy single-only] self-fallback is agy"

# A fresh claude-code cache does not answer an antigravity session.
agyc_tmp=$(mktemp -d); mkdir -p "$agyc_tmp/home/.ensemble" "$agyc_tmp/bin"
for c in claude codex agy; do printf '#!/usr/bin/env bash\necho "{}"\n' > "$agyc_tmp/bin/$c"; chmod +x "$agyc_tmp/bin/$c"; done
printf "HOST='claude-code'\nPEER='planted'\n" > "$agyc_tmp/home/.ensemble/host-cache-claude-code.env"
unset HOST PEER
eval "$(env -i PATH="$agyc_tmp/bin:/usr/bin:/bin" HOME="$agyc_tmp/home" ANTIGRAVITY_AGENT=1 CLAUDECODE=1 "$DETECT" 2>/dev/null)"
assert_eq "antigravity" "${HOST:-}" "[agy cache] a claude-code cache does not answer"
assert_eq "claude" "${PEER:-}" "[agy cache] the peer is resolved live"
rm -rf "$agyc_tmp"; unset HOST PEER

# --- peer_for_<host> (EN34 U1) -------------------------------------------------
# The key replaces the host's candidate list; unset keeps D23 and D153.
run_scenario "peer-for-claude-agy" env_claude=true has_claude=true has_codex=true has_agy=true \
  config_json='{"peer_for_claude":"agy"}'
assert_eq "antigravity" "$OUTPUT_PEER" "[peer_for_claude=agy] PEER=antigravity"
assert_eq "agy" "$OUTPUT_PEER_CMD" "[peer_for_claude=agy] PEER_CMD=agy"
assert_eq "--output-format json" "$OUTPUT_PEER_FORMAT" "[peer_for_claude=agy] PEER_FORMAT=--output-format json"
assert_eq "cross-agent" "$OUTPUT_PEER_MODE" "[peer_for_claude=agy] PEER_MODE=cross-agent"
assert_eq "" "$OUTPUT_PEER_TURNS" "[peer_for_claude=agy] PEER_TURNS empty"
assert_eq "" "$OUTPUT_STDERR" "[peer_for_claude=agy] no warning"

run_scenario "peer-for-codex-agy-claude" env_codex=true has_claude=true has_codex=true \
  config_json='{"peer_for_codex":"agy claude"}'
assert_eq "claude" "$OUTPUT_PEER" "[peer_for_codex=agy claude] agy not installed, claude wins"
assert_eq "cross-agent" "$OUTPUT_PEER_MODE" "[peer_for_codex=agy claude] PEER_MODE=cross-agent"

run_scenario "peer-for-antigravity-codex" env_agy=true has_claude=true has_codex=true has_agy=true \
  config_json='{"peer_for_antigravity":"codex"}'
assert_eq "codex" "$OUTPUT_PEER" "[peer_for_antigravity=codex] PEER=codex over the default claude"

# Unset, null and "" all leave the output byte-identical to a config with no key.
for _h in "env_claude=true" "env_codex=true" "env_agy=true"; do
  run_scenario "peer-for-baseline" "$_h" has_claude=true has_codex=true has_agy=true config_json='{}'
  _base="$OUTPUT_RAW"
  for _k in claude codex antigravity; do
    for _v in null '""'; do
      run_scenario "peer-for-unset" "$_h" has_claude=true has_codex=true has_agy=true \
        config_json="{\"peer_for_$_k\":$_v}"
      assert_eq "$_base" "$OUTPUT_RAW" "[peer_for unset] $_h, peer_for_$_k=$_v matches no key"
      assert_eq "" "$OUTPUT_STDERR" "[peer_for unset] $_h, peer_for_$_k=$_v warns nothing"
    done
  done
done

run_scenario "peer-for-claude-self" env_claude=true has_claude=true has_codex=true has_agy=true \
  config_json='{"peer_for_claude":"claude"}'
assert_eq "codex" "$OUTPUT_PEER" "[peer_for_claude=claude] self dropped, default order"
case "$OUTPUT_STDERR" in
  *"cannot review its own host"*peer_mode_override*) pass "[peer_for_claude=claude] warning names peer_mode_override" ;;
  *) fail "[peer_for_claude=claude] warning names peer_mode_override" "$OUTPUT_STDERR" ;;
esac
assert_contains "$OUTPUT_STDERR" "default order" "[peer_for_claude=claude] says the default order is used"

run_scenario "peer-for-claude-unknown-word" env_claude=true has_claude=true has_codex=true has_agy=true \
  config_json='{"peer_for_claude":"gemini agy"}'
assert_eq "antigravity" "$OUTPUT_PEER" "[peer_for_claude=gemini agy] the known word wins"
assert_eq "1" "$(printf '%s\n' "$OUTPUT_STDERR" | grep -c "WARNING: peer_for_claude: 'gemini'")" "[peer_for_claude=gemini agy] one warning, for gemini"
assert_eq "1" "$(printf '%s\n' "$OUTPUT_STDERR" | grep -c .)" "[peer_for_claude=gemini agy] and no other line"

run_scenario "peer-for-claude-duplicate" env_claude=true has_claude=true has_codex=true has_agy=true \
  config_json='{"peer_for_claude":"agy agy"}'
assert_eq "antigravity" "$OUTPUT_PEER" "[peer_for_claude=agy agy] a repeated word still resolves"
assert_eq "" "$OUTPUT_STDERR" "[peer_for_claude=agy agy] and is dropped silently"

# A word is never a glob: with a file named agy in the working directory,
# `ag*` must still be rejected, not expanded into a valid word.
glob_dir=$(mktemp -d); : > "$glob_dir/agy"; cd "$glob_dir"
run_scenario "peer-for-claude-glob" env_claude=true has_claude=true has_codex=true has_agy=true \
  config_json='{"peer_for_claude":"ag*"}'
cd "$REPO_ROOT"; rm -rf "$glob_dir"
assert_eq "codex" "$OUTPUT_PEER" "[peer_for_claude=ag*] not expanded against the working directory"
assert_contains "$OUTPUT_STDERR" "'ag*' is not claude, codex or agy" "[peer_for_claude=ag*] rejected with a warning"

run_scenario "peer-for-claude-agy-missing" env_claude=true has_claude=true has_codex=true \
  config_json='{"peer_for_claude":"agy"}'
assert_eq "single-agent-fallback" "$OUTPUT_PEER_MODE" "[peer_for_claude=agy, no agy] single-agent fallback"
assert_eq "claude-code" "$OUTPUT_PEER" "[peer_for_claude=agy, no agy] PEER=claude-code"

run_scenario "peer-for-claude-agy-missing-cross-only" env_claude=true has_claude=true has_codex=true \
  config_json='{"peer_for_claude":"agy","peer_mode_override":"cross-agent-only"}'
assert_eq "off" "$OUTPUT_PEER_MODE" "[peer_for_claude=agy, cross-only] PEER_MODE=off"
assert_contains "$OUTPUT_STDERR" "no agy CLI" "[peer_for_claude=agy, cross-only] warning names agy"

run_scenario "peer-for-bad-json" env_claude=true has_claude=true has_codex=true has_agy=true \
  config_json='{"peer_for_claude": agy'
assert_eq "codex" "$OUTPUT_PEER" "[config.json not JSON] default order"
assert_not_contains "$OUTPUT_STDERR" "peer_for" "[config.json not JSON] no peer_for warning"

# A config.json newer than the cache discards the cache; an older one does not.
pfc_tmp=$(mktemp -d); pfc_home="$pfc_tmp/home"; mkdir -p "$pfc_home/.ensemble" "$pfc_tmp/bin"
for c in claude codex agy; do printf '#!/usr/bin/env bash\necho "{}"\n' > "$pfc_tmp/bin/$c"; chmod +x "$pfc_tmp/bin/$c"; done
pfc_detect() { env -i PATH="$pfc_tmp/bin:/usr/bin:/bin" HOME="$pfc_home" CLAUDE_CODE_VERSION=test "$DETECT" 2>/dev/null; }
pfc_ago() { date -v-"$1"M +%Y%m%d%H%M.%S 2>/dev/null || date -d "$1 minutes ago" +%Y%m%d%H%M.%S; }
printf '{}\n' > "$pfc_home/.ensemble/config.json"
touch -t "$(pfc_ago 10)" "$pfc_home/.ensemble/config.json"
unset PEER; eval "$(pfc_detect)"
assert_eq "codex" "${PEER:-}" "[peer_for cache] first detection, no key: codex"
# bash 3.2's -nt compares whole seconds, so age the cache rather than race the clock.
touch -t "$(pfc_ago 2)" "$pfc_home/.ensemble/host-cache-claude-code.env"
printf '{"peer_for_claude":"agy"}\n' > "$pfc_home/.ensemble/config.json"
unset PEER; eval "$(pfc_detect)"
assert_eq "antigravity" "${PEER:-}" "[peer_for cache] a newer config.json discards the cache"
printf "HOST='claude-code'\nPEER='planted'\n" > "$pfc_home/.ensemble/host-cache-claude-code.env"
touch -t "$(pfc_ago 5)" "$pfc_home/.ensemble/config.json"
unset PEER; eval "$(pfc_detect)"
assert_eq "planted" "${PEER:-}" "[peer_for cache] a cache newer than config.json still answers"
# An edit in the same second as the cache (bash 3.2's -nt sees whole seconds)
# is not missed: only a strictly newer cache answers.
printf '{"peer_for_claude":"codex"}\n' > "$pfc_home/.ensemble/config.json"
touch -r "$pfc_home/.ensemble/host-cache-claude-code.env" "$pfc_home/.ensemble/config.json"
unset PEER; eval "$(pfc_detect)"
assert_eq "codex" "${PEER:-}" "[peer_for cache] a config.json as old as the cache discards it"
rm -rf "$pfc_tmp"; unset HOST PEER

report
