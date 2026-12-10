---
type: plan
plan_type: feature
plan_id: EN34
title: Choose the review peer and Antigravity models from the config file
status: completed
location: completed
created: 2026-12-10
shipped: 2026-12-10
deepened:
covers_requirements: []
requirements_pending: true
related_design:
resolves: [TD48, TD49]
peer_review_verdict: revise
peer_review_iterations: 1
peer_review_last_run: 2026-12-10
peer_review_plan_hash: 4fb150e1f66d9b519631a5158accb1453f7bcf1f2b01d76936db15fdac85acfe
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P2
    title: Define effort restoration when a suffixed model is discarded
    status: applied
    rationale: suppression now requires an emitted model; the retry runs at agy's default effort, stated in U2 and tested
    location: U2
depth: standard
data_scale: small
---

# EN34 — Choose the review peer and Antigravity models from the config file

## Context

The operator wants to set, in `~/.ensemble/config.json`, which CLI reviews each host's work and which models Antigravity (`agy`) uses, the way `peer_model_claude`, `peer_model_codex` and the `agent_model_*` keys already work for the other two hosts. Today the peer order is hard-coded in `ensemble-detect-host` (D23, D153), an `agy` peer always runs on the session model, and every rendered agy agent says `model: inherit` (TD48, TD49). The key names and defaults were settled with the operator on 2026-12-10.

## Requirements covered

None: the foundation has no R-IDs yet (`requirements_pending: true`), as with EN33.

Strategy: ST2, ST4, ST7. ST2 is strained on purpose: `peer_for_claude: "agy"` with a Claude model in agy would have Claude review Claude, which `setup --verify-only` warns about without blocking.

## Out of scope for this plan

- A per-agent override key for Antigravity (`agent_model_override_<agent>_antigravity`). Claude and Codex have one; the operator asked for the three tier keys only.
- Per-agent effort on Antigravity. agy's agent frontmatter takes a model tier only, and nothing shows it takes an effort.
- Closing TD52. An `agy` peer can still read outside the repo and call `search_web`. Choosing it through `peer_for_<host>` accepts that, and the key's docs say so.
- `ship_model_antigravity`, and `/en-loop`, `/en-sweep` and `/en-qa`'s driver on agy.

## Approach (high-level)

Three independent config surfaces, one unit each, plus the facts they rest on, checked live against `agy` 1.5.27 on 2026-12-10:

- `agy --model gemini-4-neon` and `agy --model gemini-4-neon --effort high` both run. A model id that carries an effort level runs alone or with the same `--effort`, and `--model gemini-4-neon-low --effort high` exits 1 with `--model gemini-4-neon-low conflicts with --effort=high`. An unknown id exits 1 with `invalid model selection (--model "bogus-model-x" --effort ""): model bogus-model-x is not recognized`. `agy models` lists Gemini and Claude ids.
- A custom agent's frontmatter `model:` is a tier, not a model id. `agy plugin validate` accepts exactly `inherit`, `flash`, `flash_lite` and `pro`, and reports any other value as `Invalid model tier <v>. The loader skips this agent`: `agy agents` then omits the agent. Which model each tier maps to is not documented anywhere the CLI shows.

**Peer choice (U1).** `ensemble-detect-host` reads `peer_for_<key>` from `~/.ensemble/config.json` with `jq`, the way it already reads `peer_mode_override`, where `<key>` is `claude` for a Claude Code session, `codex` for Codex and `antigravity` for agy. The value replaces the host's candidate list. `agy` becomes a candidate CLI. Its peer name is `antigravity`, so every caller's existing `peer_effort_$PEER` read resolves `peer_effort_antigravity` with no change. The cached detection result is discarded when `config.json` is newer than the cache, which also fixes a `peer_mode_override` change being ignored for up to an hour.

**agy peer model and effort (U2).** `ensemble-peer-flags` takes a new `--agy-model <id>`, and the four skills that call it pass `peer_model_antigravity`. A model id ending in an effort level suppresses the separate `--effort`, since agy rejects a conflicting pair. A model agy does not recognise degrades to one retry without the model, as a rejected Claude or Codex model already does.

**agy agent models (U3).** `ensemble-agent-model --host antigravity` reads `agent_model_antigravity_<tier>`, limited to the four tiers agy accepts, and `setup` renders the result into each agy agent's `model:` instead of the fixed `inherit`.

## Test seams

All three exist today; no new seam is added.

- **`ensemble-detect-host` output** (`tests/host-detect/host-detect.test.sh`): PATH shims for the CLIs and a scratch `HOME` with a written `config.json`, asserting the emitted `PEER`, `PEER_CMD`, `PEER_MODE` lines.
- **Helper output and the stubbed peer argv** (`tests/lint/peer-isolation.test.sh`): `ensemble-peer-flags` stdout, and the argv a stub `agy` on PATH records from `ensemble_peer_invoke`.
- **`setup` against a scratch `HOME`** (`tests/install/antigravity-plugin.test.sh`): the rendered plugin files and `--verify-only` output, with a stub `agy`.
- **`ensemble-agent-model` output** (`tests/lint/ensemble-agent-model.test.sh`).

## Implementation units

### U1. Choose the peer CLI per host from `peer_for_<host>`

- **Goal:** `peer_for_claude`, `peer_for_codex` and `peer_for_antigravity` in `~/.ensemble/config.json` decide which CLI reviews that host's work; unset keeps D23 and D153 unchanged.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* config keys `peer_for_claude`, `peer_for_codex`, `peer_for_antigravity`. Value: `null`, or a string of one or more words from `claude`, `codex`, `agy`, separated by spaces, first installed wins. A new `ensemble-detect-host` candidate `agy` with `PEER='antigravity'`, `PEER_CMD='agy'`, `PEER_FORMAT='--output-format json'`, `PEER_TURNS=''`. Emitted variable names are unchanged.
  - *Compatibility:* additive. With no key set, every host resolves exactly as today, and the existing host-detect scenarios pass unchanged.
- **Files:**
  - `skills/en-review/scripts/ensemble-detect-host` (modify)
  - `skills/en-conductor/scripts/ensemble-detect-host` (modify)
  - `skills/en-foundation/scripts/ensemble-detect-host` (modify)
  - `skills/en-loop/scripts/ensemble-detect-host` (modify)
  - `skills/en-plan/scripts/ensemble-detect-host` (modify)
  - `skills/en-ship/scripts/ensemble-detect-host` (modify)
  - `skills/en-test-audit/scripts/ensemble-detect-host` (modify)
  - `skills/en-review/references/host-detect.md` (modify)
  - `skills/en-plan/references/host-detect.md` (modify)
  - `skills/en-foundation/references/host-detect.md` (modify)
  - `setup` (modify)
  - `.ensemble/config.local.example.yaml` (modify)
  - `skills/en-setup/references/templates/config-local-example.yaml` (modify)
  - `docs/foundation.md` (modify)
  - `tests/host-detect/host-detect.test.sh` (modify)
- **Approach:**
  - `peer_triple` gains `agy) CAND_NAME="antigravity"; CAND_CMD="agy"; CAND_FORMAT="--output-format json"`. `set_host` also sets `HOST_KEY` (`claude`, `codex`, `antigravity`) and `HOST_CLI` (`claude`, `codex`, `agy`).
  - After `set_host` and before the cache read, a helper `peer_for_words` reads `jq -r --arg k "peer_for_$HOST_KEY" '.[$k] // empty'` from `$HOME/.ensemble/config.json` under the same `command -v jq` and `-f` guard as `peer_mode_override`. No `jq`, no file, a parse error or `null` all mean "unset". The global file is the only layer: `ensemble-detect-host` is carried by `en-loop`, which does not carry `ensemble-config-get`, so the repo layer is not read, matching `peer_mode_override`.
  - Each word is checked in order. A word outside `claude codex agy` is dropped with `WARNING: peer_for_<key>: '<word>' is not claude, codex or agy; ignored` on stderr. A word equal to `HOST_CLI` is dropped with `WARNING: peer_for_<key>: <word> cannot review its own host as a cross-agent peer; use peer_mode_override single-agent-only for that`. Duplicates are dropped silently. If any words remain they replace `PEER_CANDIDATES` and `PEER_SOURCE=peer_for_<key>`; if none remain and the value was not empty, one more warning says the default order is used, and `PEER_SOURCE=default`.
  - The candidate loop, the three `peer_mode_override` branches and the single-agent fallback are unchanged. A listed CLI that is not installed is skipped exactly as a default candidate is; when none is installed, the existing fallback and `cross-agent-only` warning apply.
  - Cache: the read is skipped when `$HOME/.ensemble/config.json` exists and is newer than the cache file (`[ config -nt cache ]`). The cache is still written after a fresh detection.
  - Verbose output adds `  Peer candidates source: <peer_for_<key>|default>`.
  - D154 states: the peer CLI per host is configurable through `peer_for_<host>`; unset keeps D23 and D153; a host never names itself; choosing `agy` accepts TD52 (the agy peer can read outside the repo and use `search_web`); `peer_model_antigravity` and `peer_effort_antigravity` apply whenever agy is the peer, single-agent fallback on an agy host included; a model id with an effort suffix suppresses `--effort`; agy agents take a tier from `agent_model_antigravity_<tier>`, one of `inherit`, `flash`, `flash_lite`, `pro`. It cites the live facts above with their date and version. The `host-detect.md` table and the example YAML files document `peer_for_<host>` with the TD52 sentence on `agy`.
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Claude Code session, shims for `codex` and `agy`, `peer_for_claude: "agy"` → `PEER='antigravity'`, `PEER_CMD='agy'`, `PEER_FORMAT='--output-format json'`, `PEER_MODE='cross-agent'`, `PEER_TURNS=''`.
  - *Happy path:* Codex session, `peer_for_codex: "agy claude"`, only `claude` and `codex` shims → `PEER='claude'` (agy not installed, next word wins).
  - *Happy path:* agy session, `peer_for_antigravity: "codex"`, shims for all three → `PEER='codex'`.
  - *Edge case:* every host with no key, `null`, or `""` → output byte-identical to today's for the same PATH (the existing scenarios, including "agy is never a peer for the other two hosts", stay green).
  - *Edge case:* Claude Code, `peer_for_claude: "claude"` → warning naming `peer_mode_override`, default order used, `PEER='codex'`.
  - *Edge case:* Claude Code, `peer_for_claude: "gemini agy"` → one warning for `gemini`, `PEER='antigravity'`.
  - *Edge case:* Claude Code, `peer_for_claude: "agy"`, no `agy` shim → `PEER_MODE='single-agent-fallback'`, `PEER='claude-code'`; with `peer_mode_override: "cross-agent-only"` → `PEER_MODE='off'` and the warning names `agy`.
  - *Error path:* `config.json` is not valid JSON → no `peer_for` warning, default order.
  - *Integration:* detect once with no key (cache written), then write `peer_for_claude: "agy"` with a later mtime and detect again without `--no-cache` → `PEER='antigravity'`. A detection whose cache is newer than the config still returns the cached result.
- **Verification:** `./tests/select-for.sh` on the changed paths, then `tests/host-detect/host-detect.test.sh`, `tests/parity/script-parity.test.sh` and `bin/ensemble-lint --scope docs/foundation.md` pass.

### U2. Pass `peer_model_antigravity` and `peer_effort_antigravity` to an agy peer

- **Goal:** when `agy` is the peer, cross-agent or single-agent fallback, it runs on `peer_model_antigravity` at `peer_effort_antigravity`, and a model agy rejects degrades to one retry without it.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* `ensemble-peer-flags --agy-model <id>`. For a `PEER_CMD` matching `agy`: `PEER_MODEL='--model <id>'` when `<id>` matches `^[A-Za-z0-9._-]{1,64}$`, else `''`; `PEER_EFFORT=''` when `--effort inherit`, or when `PEER_MODEL` is non-empty and `<id>` ends in `-low`, `-medium`, `-high` or `-xhigh`; else `--effort <tier>`. An id that fails the grammar emits no model and so never suppresses the effort. Config keys `peer_model_antigravity` (string or `null`) and `peer_effort_antigravity` (`low|medium|high|xhigh|null`).
  - *Consumes:* U1's `PEER='antigravity'` for an agy peer, so `peer_effort_$PEER` names `peer_effort_antigravity`.
  - *Compatibility:* additive. `--agy-model` is optional; omitting it reproduces today's agy output.
- **Files:**
  - `skills/en-review/scripts/ensemble-peer-flags` (modify)
  - `skills/en-foundation/scripts/ensemble-peer-flags` (modify)
  - `skills/en-plan/scripts/ensemble-peer-flags` (modify)
  - `skills/en-test-audit/scripts/ensemble-peer-flags` (modify)
  - `skills/en-review/scripts/ensemble-peer-invoke` (modify)
  - `skills/en-foundation/scripts/ensemble-peer-invoke` (modify)
  - `skills/en-plan/scripts/ensemble-peer-invoke` (modify)
  - `skills/en-test-audit/scripts/ensemble-peer-invoke` (modify)
  - `skills/en-review/scripts/ensemble-cli-smoke` (modify)
  - `skills/en-foundation/scripts/ensemble-cli-smoke` (modify)
  - `skills/en-plan/scripts/ensemble-cli-smoke` (modify)
  - `skills/en-test-audit/scripts/ensemble-cli-smoke` (modify)
  - `skills/en-review/SKILL.md` (modify)
  - `skills/en-review/references/peer-model-policy.md` (modify)
  - `skills/en-plan/SKILL.md` (modify)
  - `skills/en-plan/references/peer-pass.md` (modify)
  - `skills/en-plan/references/peer-brief.md` (modify)
  - `skills/en-foundation/SKILL.md` (modify)
  - `skills/en-test-audit/SKILL.md` (modify)
  - `setup` (modify)
  - `.ensemble/config.local.example.yaml` (modify)
  - `skills/en-setup/references/templates/config-local-example.yaml` (modify)
  - `tests/lint/peer-isolation.test.sh` (modify)
  - `tests/install/antigravity-plugin.test.sh` (modify)
- **Approach:**
  - `ensemble-peer-flags`: parse `--agy-model`; in the `agy` branch apply the rules under *Produces*. Update the header usage line and the agy comment, which today cites TD49.
  - Callers: each place that reads `peer_model_codex` also reads `agy=$(… ensemble-config-get peer_model_antigravity)` and passes `--agy-model "$agy"`: `peer-pass.md` step 2's bash block, `en-review` step 2b's "Models, read here" sentence and step 9's translate line, `en-plan` step 16's resolve sentence, `en-foundation`'s matching sentence, and `en-test-audit` step 44's read list. `peer-model-policy.md`'s key table gains the two rows, and the "only the pair for the peer's host is live" text names `antigravity`. Keep each `SKILL.md` addition to the argument and key name: `tests/lint/skill-size.test.sh` pins these files' budgets.
  - `ensemble-cli-smoke`'s `ensemble_smoke_classify` treats `invalid model selection` as `flagdrift`. `ensemble-peer-invoke`'s `_epi_attribute` returns `model` for `invalid model selection` before its `--effort` test, since agy's message names both flags. The existing retry then drops the model fragment and records `dropped-model-fragment`. When the dropped model carried an effort suffix, the retry runs with no `--effort` at all, so agy uses its default effort: the retry restores nothing, and the decision's `dropped-model-fragment` reason is what tells the operator the configured model was not used.
  - `setup --verify-only`: when `peer_for_claude` contains the word `agy` and `peer_model_antigravity` starts with `claude-`, print `  Antigravity peer: ⚠ peer_for_claude names agy with a Claude model (<v>), so Claude would review Claude's work; pick a Gemini model in peer_model_antigravity`. It never changes the exit status. Without `jq` the check is skipped silently, like the rest of the config handling.
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* `ensemble-peer-flags --effort high --peer-cmd agy --agy-model gemini-4-neon` → `PEER_MODEL='--model gemini-4-neon'`, `PEER_EFFORT='--effort high'`.
  - *Happy path:* `--effort medium --peer-cmd agy --agy-model gemini-4-neon-high` → `PEER_MODEL='--model gemini-4-neon-high'`, `PEER_EFFORT=''`.
  - *Edge case:* `--effort inherit --peer-cmd agy --agy-model gemini-4-neon` → model set, effort `''`.
  - *Edge case:* `--peer-cmd agy --agy-model 'x y'` and `--agy-model ''` → `PEER_MODEL=''`; the existing scenario (`--model-alias sonnet --codex-model gpt-x`, no `--agy-model`) still gives `--effort` and no model.
  - *Edge case:* `--peer-cmd claude -p --agy-model gemini-4-neon` → claude output unchanged (the agy model never reaches another CLI).
  - *Edge case:* `--effort medium --peer-cmd agy --agy-model 'x y-high'` → `PEER_MODEL=''`, `PEER_EFFORT='--effort medium'`.
  - *Error path:* stub `agy` that exits 1 printing `invalid model selection (--model "bogus" --effort ""): model bogus is not recognized` when argv holds `--model`, and a valid envelope otherwise → decision reason records `dropped-model-fragment`, the second argv has no `--model`, and the isolation `--settings` deny list is present on both calls. With `--agy-model bogus-high --effort medium` the first argv holds `--model bogus-high` and no `--effort`, and the retry argv holds neither.
  - *Integration:* `setup --verify-only` with `peer_for_claude: "codex agy"` and `peer_model_antigravity: "claude-sonnet-5-5-high"` prints the ⚠ line; with `gemini-4-neon` or with `peer_for_claude` unset it does not; exit status is the same in all three.
- **Verification:** `tests/lint/peer-isolation.test.sh`, `tests/install/antigravity-plugin.test.sh`, `tests/lint/skill-size.test.sh`, `tests/lint/en-plan-peer-model.test.sh` and `tests/parity/script-parity.test.sh` pass.

### U3. Render `agent_model_antigravity_<tier>` into agy agents

- **Goal:** `agent_model_antigravity_retrieval`, `_evidence` and `_ceiling` set the `model:` tier of each rendered agy agent; unset renders `model: inherit` as today.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* config keys `agent_model_antigravity_retrieval`, `agent_model_antigravity_evidence`, `agent_model_antigravity_ceiling`, each `inherit|flash|flash_lite|pro|null`. `ensemble-agent-model --host antigravity` now emits `AGENT_MODEL='<tier value>'` with `AGENT_MODEL_SOURCE='tier'` when the key for the agent's tier is set and valid; otherwise `AGENT_MODEL=''`, `AGENT_MODEL_SOURCE='inherit'` as today. `AGENT_EFFORT` stays `''`.
  - *Compatibility:* additive; with no key the rendered files and resolver output are unchanged.
- **Files:**
  - `skills/en-review/scripts/ensemble-agent-model` (modify)
  - `skills/en-brainstorm/scripts/ensemble-agent-model` (modify)
  - `skills/en-debug/scripts/ensemble-agent-model` (modify)
  - `skills/en-foundation/scripts/ensemble-agent-model` (modify)
  - `skills/en-learn/scripts/ensemble-agent-model` (modify)
  - `skills/en-plan/scripts/ensemble-agent-model` (modify)
  - `skills/en-simplify/scripts/ensemble-agent-model` (modify)
  - `skills/en-sweep/scripts/ensemble-agent-model` (modify)
  - `skills/en-test-audit/scripts/ensemble-agent-model` (modify)
  - `setup` (modify)
  - `skills/en-review/references/agent-dispatch.md` (modify)
  - `skills/en-brainstorm/references/agent-dispatch.md` (modify)
  - `skills/en-debug/references/agent-dispatch.md` (modify)
  - `skills/en-foundation/references/agent-dispatch.md` (modify)
  - `skills/en-learn/references/agent-dispatch.md` (modify)
  - `skills/en-plan/references/agent-dispatch.md` (modify)
  - `skills/en-simplify/references/agent-dispatch.md` (modify)
  - `skills/en-sweep/references/agent-dispatch.md` (modify)
  - `skills/en-test-audit/references/agent-dispatch.md` (modify)
  - `.ensemble/config.local.example.yaml` (modify)
  - `skills/en-setup/references/templates/config-local-example.yaml` (modify)
  - `docs/foundation.md` (modify)
  - `tests/lint/ensemble-agent-model.test.sh` (modify)
  - `tests/install/antigravity-plugin.test.sh` (modify)
  - `tests/lint/en-review-peer-default.test.sh` (modify)
- **Approach:**
  - Resolver: replace the antigravity no-op with `[ -n "$TIER" ] && v=$(cfg "agent_model_antigravity_${TIER}" --allowed inherit,flash,flash_lite,pro)`; a non-empty `v` sets `AGENT_MODEL` and `AGENT_MODEL_SOURCE=tier`. No other key is read on this host. Update the header comment and the D153/TD49 note.
  - `render_antigravity_agent`: call `run_agent_resolver` the way `render_codex_agent` does (`--host antigravity --global-only --home "$HOME"`), write `model: ${AGENT_MODEL:-inherit}`, and log `(tools:…; model: <value>; source …)`. A value outside the four is already dropped by `--allowed`, so `setup` never writes a tier agy would skip.
  - `config_defaults` adds the three keys as `null`; `tests/lint/en-review-peer-default.test.sh`'s count of `agent_model_`/`agent_effort_` keys goes from 12 to 15.
  - The `agent-dispatch.md` Antigravity paragraph says the rendered file carries the tier from `agent_model_antigravity_<tier>`, so a dispatch passes nothing more.
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* `agent_model_antigravity_retrieval: "flash_lite"`, resolver on `repo-fact-lookup` (frontmatter `haiku`) with `--host antigravity` → `AGENT_TIER='retrieval'`, `AGENT_MODEL='flash_lite'`, `AGENT_MODEL_SOURCE='tier'`.
  - *Happy path:* `HOME=$tmp ./setup --host antigravity` with `agent_model_antigravity_evidence: "pro"` → every rendered agent whose source tier is evidence says `model: pro`, the others `model: inherit`.
  - *Edge case:* no keys → every rendered agent says `model: inherit` (the existing assertion), and `check-health --models` still prints inherit on antigravity.
  - *Edge case:* `--tier ceiling` on a `haiku` agent with `agent_model_antigravity_ceiling: "pro"` → `pro`.
  - *Error path:* `agent_model_antigravity_retrieval: "gemini-4-neon-low"` → resolver gives `''`/`inherit`, and the rendered file says `model: inherit`.
  - *Integration:* the Claude and Codex keys never reach agy (`agent_model_claude_retrieval: "haiku"` alone → agy agent `model: inherit`), and the agy keys never reach a Claude or Codex render.
- **Verification:** `tests/lint/ensemble-agent-model.test.sh`, `tests/install/antigravity-plugin.test.sh`, `tests/lint/en-review-peer-default.test.sh` and `tests/parity/script-parity.test.sh` pass; `agy plugin validate` on a rendered plugin with a tier set reports no error.

## Decisions, assumptions & risks

- **Decision:** a host naming its own CLI in `peer_for_<host>` is dropped with a warning rather than meaning "single-agent". `peer_mode_override: single-agent-only` already does that, and two ways to ask for it would make `PEER_MODE` ambiguous.
- **Decision:** an unrecognised word falls back to the default order rather than disabling review. The key picks a preference; a typo should not cost the review.
- **Decision:** `peer_for_<host>` is read from the global file only. `en-loop` carries `ensemble-detect-host` without `ensemble-config-get`, and `peer_mode_override` is global-only for the same reason.
- **Decision:** an agy peer's name is `antigravity`, matching the key suffix, so no caller's `peer_effort_$PEER` read changes. The config word stays `agy`, the command the operator types.
- **Decision:** a retry after agy rejects a suffixed model runs at agy's default effort rather than restoring the ladder's tier. Restoring it would need `ensemble-peer-flags` to emit a second effort fragment for `ensemble-peer-invoke` to swap in, machinery for a misconfiguration the decision line already reports.
- **Decision:** a model id with an effort suffix wins over the effort ladder. agy errors on a conflicting pair, and an explicit model in config is the operator's later, more specific choice.
- **Decision:** the agent keys accept the four tiers only. agy silently skips an agent with any other value, so writing one would delete the agent from the session.
- **Alternative:** validate `peer_model_antigravity` against `agy models` at setup. Rejected: it needs agy signed in at install time, and the id list changes with agy releases; the runtime retry already covers a bad id.
- **Assumption:** what `flash`, `flash_lite` and `pro` map to inside agy is not shown by the CLI. The keys pass the tier through and claim nothing about the model behind it.
- **Risk:** the `SKILL.md` edits in U2 push `en-plan` or `en-review` past their size budget. **Mitigation:** add only the argument and key name there; the rest goes in `peer-pass.md` and `peer-model-policy.md`.
- **Risk:** stale cache after a config edit. **Mitigation:** U1's `-nt` check, tested.

## Tracked debt

- **Resolves:** TD48, TD49

## Iteration log

> - 2026-12-10 (initial): plan v0 from the operator's settled request and live `agy` 1.5.27 probes.
> - 2026-12-10 (pass 1, codex, cross-agent): verdict revise, one P2. Applied 1-1: effort suppression needs an emitted model, and a retry after a rejected suffixed model runs at agy's default effort. P2 only, so no second pass (reloop_skipped: advisory-only).
