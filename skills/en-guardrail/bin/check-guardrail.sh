#!/usr/bin/env bash
# check-guardrail.sh — PreToolUse hook for /en-guardrail
#
# Reads tool-input JSON from stdin and decides whether a Bash command or a
# DB-writing MCP tool call is destructive enough to force a permission prompt.
# Emits {"permissionDecision":"ask","message":"..."} to prompt, or {} to allow.
#
# --host antigravity (EN33) reads Antigravity's payload instead,
# {"toolCall":{"name":"run_command","args":{"CommandLine":"..."}}}, and asks
# with {"decision":"force_ask","reason":"..."}. ALLOW prints NOTHING there:
# Antigravity reads {} as a decision-less verdict and DENIES the call, while an
# empty stdout leaves the call to its own permission policy, as if no hook ran
# (agy 1.5.27, checked live). It never prints "allow", which would approve the
# command past the operator's settings. agy runs the hook from the plugin's own
# directory, so the analyzer is run from the command's working directory (the
# call's Cwd, else the payload's cwd): a relative `> file` must be checked
# against the project, not the plugin.
#
# Thin wrapper (EN09): all shell/SQL parsing lives in guardrail_analyze.py —
# proper tokenization (shlex), structural connection-target parsing, and a
# single statement-scope analyzer shared by the Bash and MCP paths. Bash-regex
# parsing of shell and SQL was bypassable (rm option ordering / compound
# commands, quoted redirection, spoofable localhost substrings, quoted/aliased
# UPDATE tables, piped SQL through wrappers). This wrapper only handles stdin,
# the human bypass, and the output envelope + analytics.
set -euo pipefail

HOST=claude-code
USAGE_ERROR=""
case "${1:-}:${2:-}" in
  :) ;;
  --host:claude-code|--host:antigravity) HOST="$2" ;;
  *) USAGE_ERROR=1 ;;
esac

INPUT=$(cat)

# No opinion: Claude Code reads {} as "proceed as usual"; Antigravity needs an
# empty stdout for the same meaning, because it denies on {}.
no_opinion() {
  [ "$HOST" = "antigravity" ] || echo '{}'
  exit 0
}

# An unknown argument fails closed: the default host's ask envelope, so a
# miswired hook prompts rather than letting every command through.
if [ -n "$USAGE_ERROR" ]; then
  echo "usage: check-guardrail.sh [--host claude-code|antigravity] < hook-payload.json" >&2
  echo '{"permissionDecision":"ask","message":"[guardrail] hook called with unknown arguments; confirm the command is safe."}'
  exit 0
fi

# Bypass (EN09 A3/F1): read ONLY from the hook's own inherited process
# environment, which the human exports in their shell BEFORE launching the
# agent. Never parsed from the command string and never from an agent-writable
# file, so a command-level `VAR=value <cmd>` assignment (which only scopes the
# subprocess) cannot activate it and the agent cannot self-exempt within the
# session. The old inline `ENSEMBLE_GUARDRAIL=off` command prefix no longer
# bypasses. Applies to Bash AND MCP tool calls.
if [ "${ENSEMBLE_GUARDRAIL_BYPASS:-}" = "on" ]; then
  no_opinion
fi

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
RESULT=""

# Antigravity: classify the payload into exactly one of four outcomes. A
# run_command with a non-empty string CommandLine and an existing working
# directory becomes the analyzer's own input shape, run from that directory;
# one whose directory cannot be resolved asks, since relative paths cannot be
# judged; another tool's call gets no opinion; anything else asks without the
# analyzer, because a payload this script cannot read is one it cannot judge.
if [ "$HOST" = "antigravity" ]; then
  CLASS=$(printf '%s' "$INPUT" | python3 -I -c '
import json, os, sys
try:
    d = json.loads(sys.stdin.read())
except Exception:
    d = None
tc = d.get("toolCall") if isinstance(d, dict) else None
if not isinstance(tc, dict) or not isinstance(tc.get("name"), str):
    print("MALFORMED")
elif tc["name"] != "run_command":
    print("NO_OPINION")
else:
    a = tc.get("args")
    c = a.get("CommandLine") if isinstance(a, dict) else None
    if not (isinstance(c, str) and c):
        print("MALFORMED")
        sys.exit(0)
    pc = d.get("cwd")
    base = pc if isinstance(pc, str) and os.path.isabs(pc) else None
    ac = a.get("Cwd")
    if isinstance(ac, str) and ac:
        wd = ac if os.path.isabs(ac) else (os.path.join(base, ac) if base else None)
    else:
        wd = base
    if wd is None or "\t" in wd or "\n" in wd or not os.path.isdir(wd):
        print("NO_CWD")
    else:
        print("CONVERT\t" + wd + "\t" + json.dumps({"tool_name": "run_command", "tool_input": {"command": c}}))
' 2>/dev/null || echo MALFORMED)
  case "$CLASS" in
    NO_OPINION) no_opinion ;;
    CONVERT$'\t'*)
      CLASS=${CLASS#CONVERT$'\t'}
      WORKDIR=${CLASS%%$'\t'*}
      INPUT=${CLASS#*$'\t'}
      cd "$WORKDIR" 2>/dev/null || RESULT=$(printf 'ASK\tunresolved_cwd\tcannot enter the directory the command runs in; confirm the command is safe.')
      ;;
    NO_CWD) RESULT=$(printf 'ASK\tunresolved_cwd\tcannot tell which directory the command runs in; confirm the command is safe.') ;;
    *) RESULT=$(printf 'ASK\tunrecognised_payload\tunrecognised Antigravity hook payload; confirm the command is safe.') ;;
  esac
fi

# Fail closed: if the analyzer can't run, prompt (never silently allow).
if [ -z "$RESULT" ]; then
  RESULT=$(printf '%s' "$INPUT" | python3 -I "$SCRIPT_DIR/guardrail_analyze.py" 2>/dev/null || printf 'ASK\tanalyzer_error\tguardrail analyzer failed; confirm the command is safe.')
fi

VERDICT=${RESULT%%$'\t'*}

if [ "$VERDICT" = "ALLOW" ]; then
  no_opinion
fi

# ASK — parse the pattern + message (tab-separated) and emit the prompt.
REST=${RESULT#ASK$'\t'}
PATTERN=${REST%%$'\t'*}
MESSAGE=${REST#*$'\t'}
[ "$MESSAGE" = "$REST" ] && MESSAGE="destructive command detected."

# Analytics. ENSEMBLE_ANALYTICS_DIR exists so a test suite can redirect this:
# without it, every run of tests/en-guardrail/check-guardrail.test.sh appended
# to the operator's real store, and by 2026-09-10 that file was 71,171 events
# of which 97% landed in the same second as another — test noise, not use.
ANALYTICS_DIR=${ENSEMBLE_ANALYTICS_DIR:-$HOME/.ensemble/analytics}
mkdir -p "$ANALYTICS_DIR" 2>/dev/null || true
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || echo "")
REPO=$(basename "$(git rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null || echo "unknown")
# PATTERN is escaped like MESSAGE below. It was not, and a label containing a
# quote or backslash wrote a line no reader could parse.
PATTERN_ESCAPED=$(printf '%s' "$PATTERN" | sed 's/\\/\\\\/g; s/"/\\"/g')
# mode, tool and cmd_sha make a fire explainable without the transcript: the
# 2026-10 review had to join 1,690 fires back to their commands by timestamp to
# learn which were noise and whether any prompt was ever seen. The command is
# hashed, never logged: commands carry tokens and connection strings.
# `-I` on every Python call here: the hook runs in the agent's working tree,
# and `python3 -c` would import a json.py or hashlib.py sitting there.
EXTRA=$(printf '%s' "$INPUT" | python3 -I -c '
import hashlib, json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    d = {}
ti = d.get("tool_input") if isinstance(d.get("tool_input"), dict) else {}
cmd = ti.get("command") if isinstance(ti.get("command"), str) else json.dumps(ti, sort_keys=True)
mode = d.get("permission_mode") if isinstance(d.get("permission_mode"), str) else ""
tool = d.get("tool_name") if isinstance(d.get("tool_name"), str) else ""
print(json.dumps({"mode": mode, "tool": tool, "cmd_sha": hashlib.sha256(cmd.encode()).hexdigest()[:12]}, separators=(",", ":"))[1:-1])
' 2>/dev/null || printf '"mode":"","tool":"","cmd_sha":""')
printf '{"event":"hook_fire","skill":"en-guardrail","pattern":"%s","ts":"%s","repo":"%s",%s}\n' \
  "$PATTERN_ESCAPED" "$TS" "$REPO" "$EXTRA" >> "$ANALYTICS_DIR/guardrail.jsonl" 2>/dev/null || true

MSG_ESCAPED=$(printf '%s' "$MESSAGE" | sed 's/\\/\\\\/g; s/"/\\"/g')
if [ "$HOST" = "antigravity" ]; then
  # force_ask ignores Antigravity's cached "Always Allow", as Claude's ask does.
  printf '{"decision":"force_ask","reason":"[guardrail] %s"}\n' "$MSG_ESCAPED"
else
  printf '{"permissionDecision":"ask","message":"[guardrail] %s"}\n' "$MSG_ESCAPED"
fi
