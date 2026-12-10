# Host detection

Single source of truth for cross-host portability across every Ensemble skill. Loaded on demand; sets variables that the rest of the skill branches on.

> **Why this lives in one place.** Skills don't hard-code Claude Code or Codex tool names, CLI flags, or peer-CLI invocations. They consult this reference. When the underlying CLIs change a flag or an env var, one update propagates everywhere.

## Variables every skill exports

| Variable | Possible values | Used for |
|---|---|---|
| `HOST` | `claude-code` \| `codex` \| `antigravity` | Branching logic in skills |
| `PEER` | `codex` \| `claude` \| `antigravity` \| `<same-as-host>` | Display in messages and progress reports, and the `<host>` in `peer_model_<host>` / `peer_effort_<host>` |
| `PEER_MODE` | `cross-agent` \| `single-agent-fallback` \| `off` | Determines prompt augmentation; surfaced to user |
| `PEER_CMD` | `codex exec` \| `claude -p` \| `agy` \| `<host's own CLI>`, which is bare `agy` on Antigravity: its `-p` takes the prompt as its value, so the prompt goes on stdin | Subprocess invocation for peer review |
| `PEER_FORMAT` | `--json` \| `--output-format json` | Structured output flag |
| `PEER_TURNS` | `--max-turns 1` (claude peer) \| `` empty (codex or agy peer) | Per-agent turn cap — `claude -p` supports `--max-turns`; `codex exec` removed it and is single-shot, so it needs none, and bare `agy` runs the same way. Consumers write `$PEER_CMD $PEER_FORMAT $PEER_TURNS < prompt-file`, the prompt on stdin, since agy rejects a positional one. `ensemble-peer-invoke --access read-tree` overrides it with its own cap. |
| `PEER_AVAILABLE` | `true` \| `false` | Skip cross-review entirely if false |
| `QUESTION_TOOL` | `AskUserQuestion` \| `request_user_input` \| `ask_question` | Blocking prompts |
| `BLOCKING_QUESTION_AVAILABLE` | `true` \| `false` | Fall back to numbered prose options if false |
| `TASK_TOOL` | `TaskCreate/TaskUpdate` \| `update_plan` \| `update_steps` | Per-task progress tracking |

## Detection logic

Three steps, in order:

1. **Identify host** via env vars (`ANTIGRAVITY_AGENT` for Antigravity; `CLAUDE_CODE_VERSION` / `CLAUDE_AGENT_NAME` / `CLAUDECODE` / `CLAUDE_CODE_ENTRYPOINT` for Claude Code; `CODEX_HOME` / `CODEX_VERSION` for Codex). `ANTIGRAVITY_AGENT` is checked first because `agy` passes its parent's environment to child shells, so an `agy` started from a Claude Code terminal still carries `CLAUDECODE`. User override via `ENSEMBLE_HOST` env var. Inverse-CLI presence is the last-resort fallback.
2. **Read user overrides** from `~/.ensemble/config.json`: `peer_mode_override` (`auto` (default), `cross-agent-only`, `single-agent-only`, `off`) and `peer_for_<host>` (below).
3. **Detect peer mode**:
   - `peer_mode_override = off` → `PEER_AVAILABLE=false`. Skip cross-review with a one-line note.
   - Other CLI installed → `PEER_MODE=cross-agent`, `PEER_CMD` = the first candidate on `PATH`. By default Claude Code and Codex review each other (D23) and Antigravity's candidates are `claude`, then `codex` (D153); `peer_for_<host>` replaces that list (D154).
   - Other CLI missing AND `peer_mode_override = cross-agent-only` → fail with note. Don't fall back.
   - Other CLI missing AND `peer_mode_override` in {auto, single-agent-only} → `PEER_MODE=single-agent-fallback`, `PEER_CMD` = host's own CLI.

## Choosing the peer: `peer_for_<host>`

The global file only, read with `jq` like `peer_mode_override`; a repo's `.ensemble/config.local.yaml` does not set it. The value is a string of one or more words from `claude`, `codex` and `agy`, first installed wins; `null`, `""` or no key keeps the default order.

| Key | Host it applies to | Default order |
|---|---|---|
| `peer_for_claude` | Claude Code | `codex` |
| `peer_for_codex` | Codex | `claude` |
| `peer_for_antigravity` | Antigravity | `claude codex` |

A word outside the three, or the host's own CLI, is dropped with a warning on stderr; a host reviewing itself is `peer_mode_override: single-agent-only`, not this key. If nothing usable is left, the default order stands. A listed CLI that is not installed is skipped like a default candidate, so the single-agent fallback and the `cross-agent-only` warning apply unchanged. An `agy` peer is named `antigravity`, so its model and effort come from `peer_model_antigravity` and `peer_effort_antigravity`. **Choosing `agy` accepts TD52**: an agy peer can read outside the repo and call `search_web`.

## Tool-name adaptations

Skills do not hard-code Claude Code tool names. Where a built-in differs across hosts:

| Function | Claude Code | Codex | Antigravity |
|---|---|---|---|
| Block-on user question | `AskUserQuestion` (deferred — preload via `ToolSearch`) | `request_user_input` | `ask_question` |
| Update task list | `TaskCreate` / `TaskUpdate` / `TaskList` | `update_plan` | `update_steps` |
| Spawn subagent | `Agent` tool with `subagent_type` | `spawn_agent` | `invoke_subagent` with `TypeName` |
| Run shell command | `Bash` | `shell` | `run_command` |
| Read file | `Read` | `read_file` | `read_file` |
| Edit file | `Edit` | `apply_patch` | `edit_file` |
| Search files | `Glob` / `Grep` | `find` / `grep` via `shell` | `run_command` |

Antigravity's tools need no `ToolSearch` preload, and it honours `disable-model-invocation` as Claude Code does (agy 1.5.27). It loads only the first 24,000 bytes of a `SKILL.md` body, so a longer skill loses its closing sections there (TD51).

When a skill needs to invoke one of these, it references the variable name, not the literal tool name.

## Running the detection

`$SKILL_DIR/scripts/ensemble-detect-host` is the implementation. Run it and `eval` its `KEY=VALUE` output: it reads `~/.ensemble/config.json` for the override, walks every detection branch above, applies the recursion-guard short-circuit and the session cache described below, and prints the resolved variables. The script is canonical. This file carried an inline copy of its logic until 2026-09-04; the copy lacked the short-circuit and the cache, and every carrier paid ~900 tokens per read for it.

## Setup-script behavior

On first install, `./setup` runs the detection and warns if `PEER_MODE` is `single-agent-fallback`:

> "Only $HOST CLI detected. Ensemble will run cross-review as single-agent fallback (fresh instance of $HOST). For full cross-agent peer review, install the other CLI: <install instructions>. To silence this warning, set `peer_mode_override: \"single-agent-only\"` in `~/.ensemble/config.json`."

The setup script doesn't block on single-agent fallback — Ensemble works fine with one CLI. The warning surfaces the value of installing both.

## Recursion guard

A peer process must not recursively invoke another peer. The host sets `ENSEMBLE_PEER_REVIEW=true` in the subprocess environment before calling the peer CLI. Every cross-review entry point checks this var first; if `true`, skip cross-review and return.

```bash
if [ "${ENSEMBLE_PEER_REVIEW:-false}" = "true" ]; then
  echo "Recursion guard active (ENSEMBLE_PEER_REVIEW=true). Skipping cross-review." >&2
  exit 0
fi
```

Every peer entry point checks the variable first and skips the peer when it is set; the peer subprocess itself can still read files and return findings.

## Performance: detection cache and recursion-guard short-circuit

`$SKILL_DIR/scripts/ensemble-detect-host` has two performance fast-paths so skills don't pay full detection cost on every invocation:

1. **Recursion-guard short-circuit.** When `ENSEMBLE_PEER_REVIEW=true`, the script emits `PEER_AVAILABLE=false` and exits immediately without doing any detection work. (The calling skill would short-circuit anyway; this just avoids the wasted bash.)
2. **Session cache.** `HOST` is resolved from live signals first, never cached. The rest of the result is written to `$HOME/.ensemble/host-cache-$HOST.env`, keyed by host so one host's session cannot answer for another, with a 1-hour TTL (configurable via `ENSEMBLE_DETECT_CACHE_TTL_MIN`). The first invocation in a session populates the cache; subsequent invocations within the TTL read from it (~6× faster: ~50ms → ~8ms wall time).

Cache controls:

| Mechanism | Effect |
|---|---|
| `--no-cache` flag | Bypass cache for this invocation; do not read or write |
| `ENSEMBLE_DETECT_NO_CACHE=true` | Same as `--no-cache` (env-var form) |
| `ENSEMBLE_DETECT_CACHE_FILE=<path>` | Override cache file location (default `$HOME/.ensemble/host-cache-$HOST.env`) |
| `ENSEMBLE_DETECT_CACHE_TTL_MIN=<minutes>` | Override TTL (default 60) |
| Delete `$HOME/.ensemble/host-cache-$HOST.env` | Force re-detection on next invocation |

The cache is invalidated automatically when the file's mtime exceeds the TTL, or when `~/.ensemble/config.json` is newer than it, so a changed `peer_for_<host>` or `peer_mode_override` applies on the next run. Skills don't need to manage the cache themselves — they invoke `$SKILL_DIR/scripts/ensemble-detect-host` as before, and the script handles caching transparently.

**When to bypass cache:** if the user installs/uninstalls a CLI mid-session, the cache will lag until TTL expiry. Either delete the file or pass `--no-cache` for one invocation to refresh it.
