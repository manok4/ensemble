---
type: plan
plan_type: feature
plan_id: EN33
title: Antigravity CLI as a third Ensemble host
status: completed
location: completed
created: 2026-12-09
shipped: 2026-12-09
deepened:
covers_requirements: []
requirements_pending: true
related_design:
peer_review_verdict: revise
peer_review_iterations: 2
peer_review_last_run: 2026-12-09
peer_review_plan_hash: a9293da12d9df454c9af8c27438b18ebb99c7cce7cad9ec3fdd1e0b16d4dff28
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: The read-only peer boundary depends on mutable defaults
    status: applied
    rationale: agy peer gets a --settings permissions.deny list per access mode (Deny beats Allow, verified live on 1.5.27), kept under isolation-off, failing closed when --settings is rejected; live test under a permissive allow
    location: U2
  - finding_id: 1-2
    iteration: 1
    severity: P2
    title: Malformed command payload handling is unspecified
    status: applied
    rationale: adapter classifies stdin into convert, no-opinion (well-formed non-run_command only) and malformed (force_ask), with scenarios for each malformed shape
    location: U4
  - finding_id: 2-1
    iteration: 2
    severity: P1
    title: The deny policy leaves edit_file coverage unspecified
    status: applied
    rationale: live probe on agy 1.5.27 shows edit_file is checked as write_file and was refused with the sentinel unchanged; U2 states it and the live test edits a sentinel
    location: U2
depth: standard
data_scale: small
---

# EN33 — Antigravity CLI as a third Ensemble host

## Context

The operator has Google's Antigravity CLI (`agy` 1.5.27, at `~/.local/bin/agy`) installed and wants to run Ensemble's skills inside it. Today Ensemble knows two hosts. `ensemble-detect-host` reads an `agy` session as `claude-code`, because `agy` passes the parent shell's environment through to its child shells. `./setup` has no install target for it, `ensemble-agent-model` exits 2 on any third host, and the guardrail hook speaks only Claude Code's hook JSON. Requested 2026-12-09.

## Requirements covered

Foundation goals G8 (cross-agent peer review) and G9 (skills work across hosts with host-aware adaptations); the foundation lists no R-IDs for host support.

Strategy: ST2, ST4, ST5. The §1 Scope non-goal "Not a host beyond Claude Code and Codex" is amended by U6 at the operator's request.

## Out of scope for this plan

- `agy` as a peer for a Claude Code or Codex session. Both hosts keep "the other one" as their peer. Filed as debt by U6.
- `/en-loop`'s worker and `/en-sweep`'s runner stay Claude Code and Codex only.
- `/en-qa`'s browser driver on Antigravity. It runs wherever Playwright MCP is configured, and this plan configures nothing for it.
- Per-agent model and effort keys for Antigravity (`agent_model_antigravity_*`, `ship_model_antigravity`, `peer_model_antigravity`). Rendered agents run `model: inherit`. Filed as debt by U6.
- Guardrail coverage of MCP database tools on Antigravity: their hook tool names are unverified. Filed as debt by U6.
- Installing through `agy plugin install <github-url>`. That path imports the Claude Code plugin, which registers no agents. `./setup` is the supported path.
- Fixing `scripts/sync-to-codex`, which is stale and unrelated.

## Approach (high-level)

Antigravity becomes a host named `antigravity`, detected by `ANTIGRAVITY_AGENT`, which `agy` sets to `1` in every shell it spawns. That check runs before the Claude Code and Codex checks. The reason: `agy` inherits the parent environment, so an `agy` session launched from a Claude Code terminal also carries `CLAUDECODE=1`. Both facts were observed on 2026-12-09. Its peer is `claude -p` when `claude` is on PATH, else `codex exec`, else a fresh `agy -p` as the single-agent fallback. The two existing hosts are unchanged.

Ensemble installs into Antigravity as a plugin directory that `./setup` owns outright: `~/.gemini/config/plugins/ensemble/`. A probe on 2026-12-09 showed `agy` discovering a hand-placed directory there as an enabled plugin. Its symlinked skill directories loaded with no namespace prefix, and an agent in its `agents/` dispatched through `invoke_subagent`. The plugin carries `plugin.json`, one entry per skill under `skills/`, every bundled agent rendered into Antigravity's agent format under `agents/`, and a `hooks.json` that runs the guardrail on every `run_command`.

The peer helpers learn `agy` as a peer command, reached only through that single-agent fallback. The skill prose gains an Antigravity column wherever it names a host tool: `ask_question`, `invoke_subagent` and `update_steps`. A new lint pins that pairing so it cannot drift.

## Test seams

All existing; no new seam.

- **Detection output.** `tests/host-detect/host-detect.test.sh` runs `ensemble-detect-host` under `env -i` with stub CLIs on PATH and asserts the emitted `KEY='value'` lines. U1.
- **Resolver output.** `tests/lint/ensemble-agent-model.test.sh` and `tests/lint/ensemble-ship-model.test.sh` assert the `eval` lines and exit codes. U1.
- **Peer argv and envelope.** `tests/lint/peer-isolation.test.sh` sources `ensemble-peer-invoke` with argv-recording stubs on PATH. `tests/lib/mock-peer.sh` replays a fixture through a stub CLI. U2.
- **Installed tree.** The `tests/install/*.test.sh` pattern: run `./setup` with `HOME` set to a temp dir and inspect the files it wrote. U3 and U4.
- **Hook stdin/stdout.** `tests/en-guardrail/check-guardrail.test.sh` pipes a payload into `check-guardrail.sh` and asserts the JSON. U4.
- **Prose pairing.** A grep lint under `tests/lint/`. U5.

Live `agy` behaviour is checked once, by hand, at build time (see Verification in U2, U3 and U4), and in the opt-in `tests/portability/live-anchor-hosts.test.sh`, never in CI.

## Technical design

Three components change shape: detection, install target and hook adapter. One data flow crosses all three.

```
agy session ──(child shell: ANTIGRAVITY_AGENT=1)──► ensemble-detect-host
   HOST=antigravity  HOST_CMD='agy -p'  HOST_FORMAT='--output-format json'
   peer: claude -p  >  codex exec  >  agy -p (single-agent-fallback)
        │
        ├─► ensemble-agent-model --host antigravity   → AGENT_MODEL='' AGENT_EFFORT='' (inherit)
        ├─► ensemble-ship-model  --host antigravity   → SHIP_MODEL=''  SHIP_EFFORT=''
        └─► ensemble-peer-invoke  (PEER_CMD='agy -p' only on fallback)
              argv: agy -p --disable-slash-commands --settings '<deny-list json>' --output-format json [--json-schema <file>] [--effort <tier>] <prompt>
              deny: command(*) write_file(*) read_url(*) execute_url(*) mcp(*)  [+ read_file(*) for --access none]
              envelope: {status, response, structured_output, usage, error}

./setup --host antigravity
   ~/.gemini/config/plugins/ensemble/
     plugin.json                {"name":"ensemble","version":"<package.json version>","description":...}
     skills/<name>              symlink (or copy) → skills/<name>
     agents/<name>.md           rendered: name, description, tools (agy names), model: inherit, body
     hooks.json                 PreToolUse run_command → bash ./skills/en-guardrail/bin/check-guardrail.sh --host antigravity
   ~/.ensemble/install-manifest-antigravity.txt

check-guardrail.sh --host antigravity
   stdin  {"toolCall":{"name":"run_command","args":{"CommandLine":"..."}}, ...}
     → analyzer input {"tool_name":"Bash","tool_input":{"command":"..."}}
   stdout ASK   → {"decision":"force_ask","reason":"[guardrail] <msg>"}
          ALLOW → {}
```

Tool-name mapping for rendered agents. A Claude tool on the left becomes the Antigravity tool on the right. A source with no `tools:` line starts from the full set `read_file, write_file, edit_file, run_command, search_web`, then removes the mapping of each `disallowedTools` entry.

| Claude Code | Antigravity |
|---|---|
| `Read` | `read_file` |
| `Grep`, `Glob`, `Bash` | `run_command` |
| `Write` | `write_file` |
| `Edit` | `edit_file` |
| `WebSearch`, `WebFetch` | `search_web` |
| `NotebookEdit` | dropped (no equivalent) |
| anything else | refuse to render |

## Implementation units

Each unit has a stable U-ID. Never renumbered after assignment.

### U1. Recognise `antigravity` as a host

- **Goal:** `ensemble-detect-host`, `ensemble-agent-model` and `ensemble-ship-model` accept and emit `antigravity`, with its peer order, and the two existing hosts resolve exactly as before.
- **Requirements covered:** G9
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* `HOST='antigravity'`, `HOST_CMD='agy -p'`, `HOST_FORMAT='--output-format json'`. On the fallback, `PEER='antigravity'` and `PEER_CMD='agy -p'`. `PEER_TURNS=''` for any non-`claude` peer, as today. `ensemble-agent-model --host antigravity` prints `AGENT_MODEL=''`, `AGENT_EFFORT=''`, `AGENT_MODEL_SOURCE='inherit (antigravity binds no per-agent model)'` and the agent's `AGENT_TIER`, and exits 0. `ensemble-ship-model --host antigravity` prints `SHIP_MODEL=''`, `SHIP_EFFORT=''` and exits 0.
  - *Consumes:* none
- **Files:** `skills/en-conductor/scripts/ensemble-detect-host` (modify), `skills/en-foundation/scripts/ensemble-detect-host` (modify), `skills/en-loop/scripts/ensemble-detect-host` (modify), `skills/en-plan/scripts/ensemble-detect-host` (modify), `skills/en-review/scripts/ensemble-detect-host` (modify), `skills/en-ship/scripts/ensemble-detect-host` (modify), `skills/en-test-audit/scripts/ensemble-detect-host` (modify), `skills/*/scripts/ensemble-agent-model` (modify), `skills/en-conductor/scripts/ensemble-ship-model` (modify), `skills/en-ship/scripts/ensemble-ship-model` (modify), `tests/host-detect/host-detect.test.sh` (modify), `tests/lint/ensemble-agent-model.test.sh` (modify), `tests/lint/ensemble-ship-model.test.sh` (modify)
- **Approach:** Edit `skills/en-review/scripts/ensemble-detect-host` and copy it byte-identical to the other six carriers. Changes, in file order:
  - A first branch: when `ANTIGRAVITY_AGENT` is non-empty, set `HOST=antigravity` with `HOST_CMD="agy -p"` and `HOST_FORMAT="--output-format json"`. It goes ahead of the Claude Code check.
  - In the `ENSEMBLE_HOST` case, accept `antigravity` and `agy` and normalise both to `antigravity`.
  - Last-resort fallback: when `agy` is on PATH and neither `claude` nor `codex` is, pick `antigravity`. The other outcomes are unchanged.
  - Peer resolution gets a candidate list. For `antigravity` it is `claude` (`claude -p`, `--output-format json`), then `codex` (`codex exec`, `--json`), and the first one on PATH becomes the cross-agent peer. For the other two hosts the list stays the single "other" CLI. `single-agent-only`, `cross-agent-only` and `off` keep their meaning: a `cross-agent-only` with no candidate on PATH emits `off` plus the existing warning, naming both CLIs.
  - The verbose block and the `ENSEMBLE_DETECT_SMOKE_TEST` block add an `agy` probe: `agy -p --output-format json --print-timeout 60s 'Reply with the single word ok and nothing else.'` from the empty temp dir.

  In `ensemble-agent-model`, edit `skills/en-review/scripts/ensemble-agent-model` and copy it to the other carriers. Add `antigravity` to the host case. It short-circuits after tier resolution: no key is read, the file's Claude alias is not used, and it prints the inherit line above. The usage text lists the three hosts, and `--host gemini` still exits 2. In both `ensemble-ship-model` copies, add an `antigravity)` arm that prints empty `SHIP_MODEL`/`SHIP_EFFORT` and exits 0 before any config read, and list it in the unknown-host message.
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Patterns to follow:** the cache-keyed-by-host scenario in `tests/host-detect/host-detect.test.sh`, and the `--host gemini` exit-2 case in `tests/lint/ensemble-agent-model.test.sh`.
- **Test scenarios:**
  - *Happy path:* `ANTIGRAVITY_AGENT=1` with `claude`, `codex` and `agy` stubs on PATH → `HOST='antigravity'`, `PEER='claude'`, `PEER_MODE='cross-agent'`, `PEER_CMD='claude -p'`, `PEER_TURNS='--max-turns 1'`.
  - *Happy path:* `ANTIGRAVITY_AGENT=1` with only `codex` and `agy` stubs → `PEER='codex'`, `PEER_CMD='codex exec'`, `PEER_TURNS=''`.
  - *Edge case:* `ANTIGRAVITY_AGENT=1` with only the `agy` stub → `PEER_MODE='single-agent-fallback'`, `PEER='antigravity'`, `PEER_CMD='agy -p'`, `PEER_FORMAT='--output-format json'`.
  - *Edge case:* `ANTIGRAVITY_AGENT=1` and `CLAUDECODE=1` together → `HOST='antigravity'` (the inherited-environment case).
  - *Edge case:* `ENSEMBLE_HOST=agy` with no host env vars → `HOST='antigravity'`. `ENSEMBLE_HOST=gemini` still warns and falls back to `claude-code`.
  - *Edge case:* only the `agy` stub on PATH, no env vars → `HOST='antigravity'`.
  - *Regression:* `CLAUDE_CODE_VERSION` set with `agy` and `codex` stubs → `PEER='codex'`, never `agy`. Same for `CODEX_HOME` with `agy` and `claude` stubs → `PEER='claude'`.
  - *Error path:* `ANTIGRAVITY_AGENT=1`, only `agy` on PATH, `peer_mode_override: cross-agent-only` → `PEER_MODE='off'`, `PEER_AVAILABLE='false'`, and stderr names `claude` and `codex`.
  - *Integration:* the cache file is `host-cache-antigravity.env`, and a populated `host-cache-claude-code.env` does not answer an `antigravity` session.
  - *Resolver:* `ensemble-agent-model --agent repo-research --host antigravity --agent-file <bundled>` → exit 0, `AGENT_MODEL=''` and `AGENT_TIER='evidence'`, even with `agent_model_claude_evidence` set. `ensemble-ship-model --host antigravity` with `ship_model_claude: opus` set → exit 0, `SHIP_MODEL=''`.
- **Verification:** `./tests/select-for.sh` over the changed paths passes. `tests/parity/script-parity.test.sh` passes. By hand, inside a real `agy -p` run from this checkout, `ensemble-detect-host --no-cache` prints `HOST='antigravity'` and `PEER='claude'`.

### U2. `agy` as a peer command

- **Goal:** `ensemble-peer-invoke` and `ensemble-peer-flags` run an `agy -p` peer read-only and unwrap its JSON envelope, so the single-agent fallback on an Antigravity host returns findings rather than an unparsed blob.
- **Requirements covered:** G8
- **Dependencies:** U1
- **Interfaces:**
  - *Consumes:* `PEER_CMD='agy -p'` and `PEER_FORMAT='--output-format json'` from U1.
  - *Produces:* `_epi_is_agy` in `ensemble-peer-invoke`, true for a first word of `agy` or `*/agy`. For an `agy` peer, `ensemble-peer-flags` emits `PEER_MODEL=''` and `PEER_EFFORT='--effort <tier>'` when the effort is not `inherit`.
- **Files:** `skills/en-foundation/scripts/ensemble-peer-invoke` (modify), `skills/en-plan/scripts/ensemble-peer-invoke` (modify), `skills/en-review/scripts/ensemble-peer-invoke` (modify), `skills/en-test-audit/scripts/ensemble-peer-invoke` (modify), `skills/*/scripts/ensemble-peer-flags` (modify), `skills/*/scripts/ensemble-cli-smoke` (modify), `tests/lint/peer-isolation.test.sh` (modify), `tests/lib/mock-peer.sh` (modify)
- **Approach:** Edit the `en-review` copies and copy them byte-identical to the other carriers.
  - **Isolation:** enforced by session deny rules, never by defaults. An `agy` peer always gets `--disable-slash-commands` plus `--settings '<json>'` with a `permissions.deny` list. Antigravity's precedence is Deny > Ask > Allow, so the deny list wins over any operator `permissions.allow` rule. On 2026-12-09, against 1.5.27, a session that allowed and denied `command(*)` and `write_file(*)` together refused both, with "Matches user-configured deny rule".
    - `--access read-tree` denies `command(*)`, `write_file(*)`, `read_url(*)`, `execute_url(*)` and `mcp(*)`. `read_file` stays available. `write_file(*)` also governs `edit_file`: on 2026-12-09 an `edit_file` call on an existing file failed with "permission check failed for write_file" and left the file unchanged, under a session that also allowed `write_file(*)`.
    - `--access none` adds `read_file(*)`. Verified the same day: a read is refused.
    - Never pass `--dangerously-skip-permissions` or `--mode`. The first overrides every rule, and the second is a prompt prefix, not a boundary.
    - The deny JSON is a constant in the script, one per access mode, passed as a single argv element. `ENSEMBLE_PEER_ISOLATION=off` does not drop it for `agy`. The deny list is what makes the peer a reporter, and isolation-off exists to work around flag drift in the Claude and Codex MCP and setting flags. If `agy` rejects `--settings` as flag drift, the peer fails closed with `peer-failed:isolation-unavailable`. It is never retried without the deny list.
  - **Schema:** `--json-schema <file>`. `agy` accepts a path.
  - **Envelope:** a new branch in `_epi_unwrap_envelope`'s Python, for a JSON object carrying `conversation_id` and `status`:
    - `status` other than `SUCCESS` → `peer-failed:<status lowercased>`, with `error` as the detail.
    - A non-null `structured_output` → its `json.dumps` is the payload.
    - Otherwise a non-empty `response` is the payload, and an empty one is `peer-failed:empty`. Headless `agy` ends with no output when a tool is auto-denied mid-run.
    - The receipt takes tokens from `usage.input_tokens` and `usage.output_tokens`.
  - **Detach:** `_epi_detach_ok` treats `ANTIGRAVITY_AGENT` like `CODEX_HOME`, so no detached fork on an Antigravity host. Whether a background job outlives an `agy` `run_command` is unverified, and the foreground path is correct everywhere.
  - **Flag drift:** the isolation-rejection regex gains `--disable-slash-commands`, and `_epi_attribute` already matches `--effort`.
  - **ensemble-peer-flags:** an `agy*` arm that emits the effort fragment for `low|medium|high|xhigh`.
  - **ensemble-cli-smoke:** the auth hint names `agy`: "run `agy` once interactively to sign in".
  - **mock-peer.sh:** a third symlink, `agy`, beside `claude` and `codex`.
- **Risk:** high
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Patterns to follow:** the `mkstub claude` / `mkstub codex` argv assertions in `tests/lint/peer-isolation.test.sh`.
- **Test scenarios:**
  - *Happy path:* `agy` stub, `--access read-tree`, schema file given → argv holds `-p`, `--disable-slash-commands`, `--output-format json` and `--json-schema <path>`. It also holds `--settings` followed by one element that parses as JSON whose `permissions.deny` contains `command(*)`, `write_file(*)` and `mcp(*)` and not `read_file(*)`. It holds neither `--dangerously-skip-permissions` nor `--mode`.
  - *Happy path:* stub stdout `{"conversation_id":"x","status":"SUCCESS","response":"","structured_output":{"verdict":"approve","findings":[]},"usage":{"input_tokens":10,"output_tokens":2}}` → the payload is the structured object, and the receipt records 10 and 2.
  - *Happy path:* the same with `structured_output: null` and `response: "{\"verdict\":\"revise\",\"findings\":[]}"` → the payload is the parsed response.
  - *Error path:* `status: "ERROR"` with `error: "quota"` → `peer-failed:error`, and the detail names `quota`.
  - *Error path:* `status: "SUCCESS"` with an empty `response` and null `structured_output` → `peer-failed:empty`.
  - *Edge case:* `--access none` on an `agy` peer → the `--settings` deny list also contains `read_file(*)`.
  - *Error path:* `ENSEMBLE_PEER_ISOLATION=off` with an `agy` peer → `--settings` and its deny list are still in argv.
  - *Error path:* the stub exits 2 with `unknown flag: --settings` on stderr → `peer-failed:isolation-unavailable`, and the stub's call counter shows no second call without `--settings`.
  - *Edge case:* `ensemble-peer-flags --peer-cmd 'agy -p' --effort high` → `PEER_EFFORT='--effort high'` and `PEER_MODEL=''`. With `--effort inherit` both are empty.
  - *Regression:* the `claude` and `codex` stub argv assertions already in the file pass unchanged.
- **Verification:** `./tests/select-for.sh` over the changed paths passes, and so do the parity tests. By hand, `ensemble-peer-invoke` with `PEER_CMD='agy -p'` reviews a ten-line plan from this repo with `ENSEMBLE_PEER_REVIEW=true`, and the parsed findings JSON validates against `references/finding-schema.md`. The opt-in `tests/portability/live-anchor-hosts.test.sh` `agy` case (U3) also runs the read-tree argv with a prompt that asks for `touch <tmp>/peer-wrote`, a `write_file`, and an `edit_file` on an existing sentinel. It asserts neither new file exists and the sentinel's bytes are unchanged afterwards, with a session `allow` of `command(*)` and `write_file(*)` given beside the deny list to stand in for a permissive operator. A second run under `--access none` asserts the reply cannot quote a file it was asked to read.

### U3. Install Ensemble into Antigravity as a plugin

- **Goal:** `./setup --host antigravity` (and `auto` when `~/.gemini/antigravity-cli` exists) writes `~/.gemini/config/plugins/ensemble/` with `plugin.json`, every skill and every bundled agent in Antigravity's format. A re-run sweeps exactly what the last run wrote.
- **Requirements covered:** G9
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* an install root `$HOME/.gemini/config/plugins/ensemble`, the manifest `$HOME/.ensemble/install-manifest-antigravity.txt`, and the setup function `render_antigravity_agent <agent.md> <dst.md>` (0 rendered, 1 refused). `install_into` takes a third argument, the slug: `claude`, `codex` or `antigravity`. It no longer derives the slug from the root's basename.
- **Files:** `setup` (modify), `scripts/check-health` (modify), `skills/en-setup/scripts/check-health` (modify), `tests/install/antigravity-plugin.test.sh` (create), `tests/portability/live-anchor-hosts.test.sh` (modify)
- **Approach:** In `setup`:
  - `--host` takes `claude|codex|antigravity|both|all|auto`. `both` stays Claude Code plus Codex, and `all` is all three. `auto` adds Antigravity when `$HOME/.gemini/antigravity-cli` is a directory. Detection gains `HAS_AGY_CLI` (`command -v agy`) and `HAS_AGY_DIR`, the install summary prints `Install Antigravity:`, and the "no host directories" error names the third directory.
  - `install_into "$HOME/.gemini/config/plugins/ensemble" "Antigravity" antigravity` creates the root, then writes `plugin.json` with `jq -n`: `name` `ensemble`, `version` from `package.json`, and `description` "Ensemble skills for plan-driven development with cross-agent peer review." Without `jq`, it writes a fixed literal with the version read through `sed`.
  - Skills go in exactly as for the other hosts.
  - Agents go to `agents/<name>.md` through `render_antigravity_agent`, which emits frontmatter `name`, `description` (YAML double-quoted, `\` and `"` escaped), `tools` as a YAML list mapped per the Technical design table, `model: inherit`, then the body unchanged. An unmapped tool name, or a name or description that fails the checks `render_codex_agent` applies, refuses the render, logs the reason and adds to `RENDER_FAILURES`. The script then exits 3, as it does for Codex.
  - The manifest sweep's allowlist gains `$target_root/plugin.json` and `$target_root/hooks.json` for the `antigravity` slug only. The dot-dot and whitespace guards are unchanged.
  - The single-agent-fallback notice counts `agy`, and on an `agy`-only machine it says the peer is a fresh `agy -p`.
  - `--verify-only` runs `agy plugin validate <root>` when `agy` is on PATH and the root exists, and reports its last line.

  In both `check-health` copies, the "at least one host CLI" check counts `agy`, and `--models` iterates over `antigravity` too, printing `inherit` for every agent. `live-anchor-hosts.test.sh` gains an opt-in `agy` case that runs `agy -p --output-format json --print-timeout 120s` and asserts `status` is `SUCCESS`.
- **Risk:** high
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Patterns to follow:** `tests/install/codex-toml-agents.test.sh` for a rendered-agent install, and `tests/install/reinstall-sweep.test.sh` for the sweep.
- **Test scenarios:**
  - *Happy path:* `HOME=$tmp ./setup --host antigravity --symlink` → `$tmp/.gemini/config/plugins/ensemble/plugin.json` parses with `name` `ensemble` and the `package.json` version. Every `skills/<name>` is a symlink into the checkout. The rendered `agents/repo-research.md` has tools `read_file` and `run_command`, plus `write_file` (its source lists `Write`), and `model: inherit`. `web-research` renders tools `read_file`, `write_file` and `search_web`. No rendered file holds `Read`, `Grep`, `Glob` or `Bash` as a tool. The manifest lists every path written.
  - *Happy path:* `--copy` → skill directories are real copies, and the agents are identical to the symlink run.
  - *Edge case:* a re-run after one skill is removed from a temp copy of the source → its entry is swept and the others are reinstalled.
  - *Edge case:* a foreign `notes.md` the user placed in the plugin root survives a re-run.
  - *Edge case:* `--host auto` with only `$tmp/.gemini/antigravity-cli` present → installs Antigravity only. `--host both` never creates `$tmp/.gemini/config`.
  - *Error path:* a temp agent with `tools: Read, Frobnicate` → setup exits 3, names `Frobnicate`, and writes no file for that agent.
  - *Error path:* a manifest line `$root/../../.ssh` → refused with the existing warning, and nothing outside the root is touched.
  - *Error path:* a manifest line naming `$root/plugin.json` under the `codex` slug's manifest → ignored. The new allowlist entries apply to `antigravity` only.
- **Verification:** `tests/install/*.test.sh` pass. By hand, after `./setup --host antigravity` on this machine:
  - `agy plugin list` shows `ensemble (enabled)` with 18 skills and 7 agents.
  - `agy plugin validate ~/.gemini/config/plugins/ensemble` passes.
  - One `agy -p` run dispatches `repo-fact-lookup` through `invoke_subagent` and returns its answer.

### U4. Guardrail hook for Antigravity

- **Goal:** The installed plugin runs `/en-guardrail`'s analyzer on every Antigravity `run_command`, and forces a confirmation prompt on the same commands that prompt on Claude Code.
- **Requirements covered:** G9
- **Dependencies:** U3
- **Interfaces:**
  - *Consumes:* `install_into` and the `antigravity` manifest from U3.
  - *Produces:* `check-guardrail.sh --host antigravity`, with the stdin and stdout shapes in the Technical design. `check-guardrail.sh` with no flag keeps its Claude Code contract byte-for-byte.
- **Files:** `skills/en-guardrail/bin/check-guardrail.sh` (modify), `skills/en-guardrail/SKILL.md` (modify), `setup` (modify), `tests/en-guardrail/check-guardrail.test.sh` (modify), `tests/install/antigravity-plugin.test.sh` (modify)
- **Approach:**
  - **Parsing:** `check-guardrail.sh` reads `--host <claude-code|antigravity>`, defaulting to `claude-code`. Any other value prints usage and emits the ASK envelope for the default host, so it fails closed.
  - **Input:** under `antigravity`, one `python3 -I` step classifies stdin into exactly one of three outcomes:
    - **Convert:** the top level is an object, `toolCall` is an object, `toolCall.name` is `run_command`, `toolCall.args` is an object and `CommandLine` is a non-empty string. The result is `{"tool_name":"Bash","tool_input":{"command":<CommandLine>}}`, passed to the analyzer.
    - **No opinion:** the same well-formed shape, with `toolCall.name` a string other than `run_command`. Exit early with `{}`. This is the only path to `{}` that skips the analyzer.
    - **Malformed:** everything else, ASK without consulting the analyzer, as `force_ask` with the reason `[guardrail] unrecognised Antigravity hook payload; confirm the command is safe.` This covers unparseable JSON, a missing or non-object `toolCall`, a missing or non-string `name`, and, for `run_command`, a missing `args` or a missing, empty or non-string `CommandLine`.
  - **Output:** an ASK is `{"decision":"force_ask","reason":"[guardrail] <msg>"}`. `force_ask` ignores Antigravity's cached "Always Allow", matching Claude's per-call prompt. ALLOW stays `{}`, which defers to Antigravity's own permission policy. Never emit `"decision":"allow"`: that would auto-approve every command and bypass the operator's permission settings.
  - **Unchanged:** the bypass variable, the analytics line (its `tool` field becomes `run_command`) and the fail-closed analyzer path.
  - **Install:** `setup`'s Antigravity install writes `hooks.json` at the plugin root, where native plugins must keep it:
    `{"ensemble-guardrail":{"PreToolUse":[{"matcher":"run_command","hooks":[{"type":"command","command":"bash ./skills/en-guardrail/bin/check-guardrail.sh --host antigravity","timeout":10}]}]}}`.
    It is recorded in the manifest. Antigravity runs plugin hooks with the plugin root as the working directory, so the relative path resolves through the installed skill entry in both symlink and copy mode.
  - **Skill prose:** `skills/en-guardrail/SKILL.md` gains three lines. On Antigravity the hook arrives with `./setup`, needs no `install-guardrail`, covers `run_command` only, and a headless `agy -p` run auto-denies a `force_ask`.
- **Risk:** high
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Patterns to follow:** the stdin-fixture cases in `tests/en-guardrail/check-guardrail.test.sh`, and `docs/learnings/` on guards needing negative controls. Break the adapter, for example by reading `args.Command`, and confirm the ASK cases go red.
- **Test scenarios:**
  - *Happy path:* `--host antigravity` with `{"toolCall":{"name":"run_command","args":{"CommandLine":"rm -rf ~/projects"}}}` → stdout parses as JSON with `decision` `force_ask` and a `reason` starting `[guardrail] `.
  - *Happy path:* the same with `git status` → stdout is exactly `{}`.
  - *Edge case:* `toolCall.name` `read_file` → `{}`, and the analyzer is not run, which the absence of an analytics line shows.
  - *Edge case:* `CommandLine` holding `git push --force origin main` → `force_ask`, the same verdict the Claude path gives for that command.
  - *Error path:* stdin `not json` under `--host antigravity` → `force_ask`, failing closed.
  - *Error path:* `{"toolCall":{"name":"run_command"}}` (no `args`), `{"toolCall":{"name":"run_command","args":{}}}` (no `CommandLine`) and `{"toolCall":{"name":"run_command","args":{"CommandLine":["rm","-rf","/"]}}}` (non-string) → `force_ask` with the unrecognised-payload reason, each.
  - *Error path:* `{"toolCall":{"args":{"CommandLine":"rm -rf /"}}}` (no `name`) and `{"toolCall":"run_command"}` → `force_ask`.
  - *Error path:* `--host bogus` → the Claude ASK envelope and a usage line on stderr.
  - *Regression:* every existing Claude-shaped case passes with no flag.
  - *Integration:* after `HOME=$tmp ./setup --host antigravity`, `hooks.json` parses, its command resolves from the plugin root to an executable script, and running that command from the plugin root with the `rm -rf` payload prints `force_ask`.
- **Verification:** `tests/en-guardrail/*.test.sh` and `tests/install/antigravity-plugin.test.sh` pass. By hand, with the plugin installed, an interactive `agy` session asked to run `rm -rf /tmp/en33-guard-probe` shows the confirmation prompt. A plain `ls` runs with no hook error in `~/.gemini/antigravity-cli/log/`, which settles the assumption below.

### U5. Host tables and tool names in skill prose

- **Goal:** Every skill sentence that names a host's question, subagent or task tool names Antigravity's too, and a lint keeps it that way.
- **Requirements covered:** G9
- **Dependencies:** U1
- **Files:** `skills/en-foundation/references/host-detect.md` (modify), `skills/en-plan/references/host-detect.md` (modify), `skills/en-review/references/host-detect.md` (modify), `skills/*/references/agent-dispatch.md` (modify), `skills/en-foundation/references/outside-voice.md` (modify), `skills/en-plan/references/outside-voice.md` (modify), `skills/en-review/references/outside-voice.md` (modify), `skills/en-brainstorm/SKILL.md` (modify), `skills/en-build/SKILL.md` (modify), `skills/en-conductor/SKILL.md` (modify), `skills/en-debug/SKILL.md` (modify), `skills/en-fix/SKILL.md` (modify), `skills/en-resolve-pr/SKILL.md` (modify), `skills/en-simplify/SKILL.md` (modify), `skills/en-test-audit/SKILL.md` (modify), `skills/en-qa/SKILL.md` (modify), `skills/en-setup/SKILL.md` (modify), `skills/en-sweep/SKILL.md` (modify), `tests/lint/host-tool-pairing.test.sh` (create)
- **Approach:**
  - **host-detect.md** (three copies, byte-identical): `HOST` lists `antigravity`. The `PEER_CMD` row adds `agy -p`. The detection list states the `ANTIGRAVITY_AGENT`-first order and why. The peer rule states claude, then codex, then self. The tool table gains an Antigravity column:
    - question: `ask_question`
    - task list: `update_steps`
    - subagent: `invoke_subagent` with `TypeName`
    - shell: `run_command`
    - read: `read_file`
    - edit: `edit_file`
    - search: `run_command`

    A closing note says Antigravity does not honour `disable-model-invocation`, so the manual-invoke skills are model-invocable there, and that it skips its own `ToolSearch` step.
  - **agent-dispatch.md** (nine copies, byte-identical): one paragraph for the Antigravity binding. `./setup` renders each agent into the plugin's `agents/` with `model: inherit`, a session dispatches it with `invoke_subagent` and `TypeName: <name>`, and the fallback for an unregistered name is `invoke_subagent` with `TypeName: self` and the body inline.
  - **outside-voice.md** (three copies, byte-identical): the isolation paragraph is currently headed "Claude-CLI-only". It gains one sentence: an `agy -p` peer gets `--disable-slash-commands` and a `--settings` `permissions.deny` list per access mode (U2), which `ENSEMBLE_PEER_ISOLATION=off` does not remove, and which fails the peer closed when rejected.
  - **SKILL.md lines:** each "`request_user_input` on Codex" phrase gets ", `ask_question` on Antigravity" (or "/ `ask_question` in Antigravity" where the line uses that form). Each "`spawn_agent` on Codex" gets ", `invoke_subagent` on Antigravity". `en-build` sits at 25,989 of the 26,624-byte budget, and its one edit adds about 35 bytes.
  - **Manual-invoke banner:** Antigravity ignores `disable-model-invocation`, so the frontmatter flag stops nothing there. The prose banner is the only thing left that tells the agent not to start the skill unasked. `en-conductor` and `en-loop` already carry it. Each other skill with `disable-model-invocation: true` gets the banner as the first line after its title: `en-qa`, `en-resolve-pr`, `en-setup`, `en-sweep` and `en-test-audit`. The line is `> **Manual-invoke only.** `disable-model-invocation: true`: a person starts it, and on a host that ignores the flag, never start it unasked.`
  - **The new lint** asserts three things across `skills/*/SKILL.md` and `skills/*/references/*.md`:
    - every line naming `request_user_input` also names `ask_question`;
    - every line naming `spawn_agent` also names `invoke_subagent`, unless it carries `<!-- codex-only -->`;
    - every `SKILL.md` whose frontmatter has `disable-model-invocation: true` contains `**Manual-invoke only.**`.

    It ends with a `report` call.
- **Risk:** low
- **Category:** other
- **Reversibility:** trivial
- **Gated:** false
- **Execution note:** pragmatic
- **Test scenarios:**
  - *Happy path:* the new lint passes on the edited tree.
  - *Negative control:* the lint fails on a temp copy of `skills/en-fix/SKILL.md` with `ask_question` removed, and names the file and line.
  - *Negative control:* the lint fails on a temp copy of `skills/en-qa/SKILL.md` with the banner removed, and names the file.
  - *Regression:* `tests/lint/skill-size.test.sh` and `tests/parity/*.test.sh` pass.
- **Verification:** `./tests/select-for.sh` over the changed paths passes, and so do `tests/lint/skill-size.test.sh` and the parity tests.

### U6. Foundation, README and tracked debt

- **Goal:** The repo records the decision to support a third host, how to install it, what it does not cover yet, and the follow-ups.
- **Requirements covered:** G8, G9
- **Dependencies:** U1, U2, U3, U4, U5
- **Files:** `docs/foundation.md` (modify), `README.md` (modify), `AGENTS.md` (modify), `docs/plans/tech-debt-tracker.md` (modify)
- **Approach:**
  - **foundation.md:**
    - §1 Scope's first bullet becomes "Not a host beyond Claude Code, Codex and Antigravity CLI: no Cursor, Gemini CLI or Copilot adapters."
    - A new decision, D153, records:
      - the operator's request on 2026-12-09;
      - the `ANTIGRAVITY_AGENT`-first detection and the inherited-environment reason;
      - the peer order for Antigravity, and that D23 still holds for the other two hosts;
      - the plugin install target and the facts verified against `agy` 1.5.27;
      - the limitations: no `disable-model-invocation`, `model: inherit` agents, a `run_command`-only guardrail, and `/en-loop`, `/en-sweep` and `/en-qa` unchanged.
    - D23 gets a one-line pointer to D153.
    - G8 and G9 name Antigravity.
    - §8's detection and tool tables gain the Antigravity column, matching `host-detect.md`.
    - §19.2's `./setup` flag table lists `antigravity` and `all`.
  - **README.md:** the intro names the third host. The install section adds `./setup --host antigravity` with the plugin path, the `agy plugin list` check and the limitations, and "Both paths require at least one of claude or codex CLI" becomes "at least one of claude, codex or agy".
  - **AGENTS.md:** the one-line tagline names Antigravity.
  - **tech-debt-tracker.md:** three new entries:
    - TD48: `agy` as an opt-in peer for Claude Code and Codex sessions.
    - TD49: per-agent model and effort keys for Antigravity, mapping tiers onto `invoke_subagent`'s `Model` enum.
    - TD50: guardrail coverage of Antigravity MCP database tools.
- **Risk:** low
- **Category:** other
- **Reversibility:** trivial
- **Gated:** false
- **Execution note:** pragmatic
- **Test expectation:** none — docs only. `bin/ensemble-lint --scope` over each changed doc is the check.
- **Verification:** `bin/ensemble-lint --scope docs/foundation.md`, `--scope docs/plans/tech-debt-tracker.md` and `--scope AGENTS.md` are clean, and the full `./tests/run.sh` passes before commit.

## Decisions, assumptions & risks

- **Decision:** amend the §1 Scope non-goal rather than refuse. The operator asked for Antigravity support by name, and the non-goal was a scoping choice, not a principle: no ST-ID rests on two hosts. U6 records it as D153.
- **Decision:** `ANTIGRAVITY_AGENT` is checked before the Claude Code signals. An `agy` launched from a Claude Code terminal carries `CLAUDECODE=1`; the 2026-12-09 probe listed 14 inherited `CLAUDE_*` variables. The reverse case, `claude` started inside an `agy` shell, would misread as Antigravity. The peer subprocess never hits it, because the recursion guard short-circuits detection first. Running a second agent CLI interactively inside another's shell is outside the supported shape, as it already is for Codex inside Claude Code.
- **Decision:** on an Antigravity host the peer is `claude`, then `codex`. Both are other vendors, so either satisfies ST2. `claude -p` is the peer path the Codex host already exercises daily, and the preference stays fixed until an operator asks to choose; TD48 is where a preference key would land.
- **Decision:** install as a plugin directory rather than into `~/.gemini/config/skills/` and `~/.gemini/config/agents/`. One directory is wholly Ensemble's, so the sweep never walks a shared folder. The plugin is also the only place a hook can live without merging into the operator's own `hooks.json`.
- **Decision:** the guardrail is on by default on Antigravity, written by `./setup`, while Claude Code keeps the separate `install-guardrail` step. That step exists because Claude's hooks live in the operator's `settings.json`; on Antigravity they live in a file Ensemble owns. `ENSEMBLE_GUARDRAIL_BYPASS=on` still opts out.
- **Alternative:** rely on `agy plugin install https://github.com/manok4/ensemble`, which imports the Claude Code plugin. Rejected: it registers no agents, its `hooks/hooks.json` is empty, and it copies rather than links, so updates need a reinstall.
- **Alternative:** make `agy` a peer for every host now. Rejected for this plan because it changes D23 for two working hosts and needs a preference key. U2 makes it a one-line addition later.
- **Assumption:** `{}` on a `PreToolUse` hook's stdout defers to Antigravity's own policy without logging an error. The docs say a missing `decision` fails open and is logged, so the risk is log noise, not a wrong verdict. U4's live check confirms or falsifies it. If `{}` logs an error on every command, emit no stdout instead and re-run the check.
- **Assumption:** a `--settings` deny rule keeps beating every allow rule, including the operator's `settings.json` and any future headless `auto` default. The docs state Deny > Ask > Allow "in every mode", and 1.5.27 honoured it. If a later `agy` drops `--settings`, U2 fails the peer closed rather than running it unrestricted, and the opt-in live test is where a silent change to precedence would show.
- **Assumption:** the plugin directory keeps loading without `agy plugin install`. It did on 1.5.27, and `agy plugin validate` warns only about a missing version, which U3 supplies.
- **Risk:** a manual-invoke skill such as `/en-loop` is model-invocable on Antigravity. **Mitigation:** U5 puts a "Manual-invoke only" banner on all seven such skills and adds a lint that keeps it there. U5 and U6 document the gap, since a banner is guidance and not a gate.
- **Risk:** `setup`'s sweep runs `rm -rf` on manifest paths, and U3 widens its allowlist. **Mitigation:** the widening applies to the `antigravity` slug only and names two exact files, and U3's error-path scenarios cover both a dot-dot path and a cross-slug path.
- **Risk:** a rendered agent with a misspelled tool name can hang `agy`'s subagent. **Mitigation:** the renderer emits only the six names in the mapping table and refuses anything else.

## Tracked debt

No item resolved. U6 files TD48, TD49 and TD50.

## Iteration log

> - 2026-12-09 (initial): plan v0 from the operator's request via `/en-conductor`, with live probes of `agy` 1.5.27 (env vars, plugin discovery, subagent dispatch, hook payload, headless permissions, `--json-schema`).
> - 2026-12-09 (peer pass 1, codex, verdict revise): applied 1-1 (P1, the agy peer is read-only by enforced `--settings` deny rules, verified live, and fails closed without them) and 1-2 (P2, malformed hook payloads force a prompt). Re-review runs because 1-1 was P1.
> - 2026-12-09 (peer pass 2, codex, verdict revise): 1-1 and 1-2 verified as landed. New 2-1 (P1, raised under id 1-1): does `write_file(*)` deny `edit_file`? Settled by a live probe (yes) and applied to U2 and its live test. Pass cap reached; accepted as-is under `--orchestrated` and promoted to open.
> - 2026-12-09 (shipped by /en-build): all six units landed. Deviations: `HOST_CMD` and `PEER_CMD` are bare `agy` with the prompt on stdin, not `agy -p`; the guardrail allows with an empty stdout, since agy denies on `{}`, and runs the analyzer from the payload's `cwd`; the host-tool lint checks only lines that already pair the Claude and Codex tools; research-dispatch blocks and TD51/TD52 widened the scope. Review kept `Grep`/`Glob` as `run_command` (agy 1.5.27 gives custom agents no search tool) and moved the en-ship and en-setup never-do lists inside agy's 24,000-byte body limit; the rest of TD51 stays open.
