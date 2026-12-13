# Peer model and reasoning-effort policy

Which model and how much reasoning effort the cross-agent peer runs with, and who decides.

> **Three layers, deliberately separated.** **Policy** (this file) owns the stable risk ladder. **Binding** (the `ensemble-peer-flags` helper) owns the volatile per-CLI syntax. **Call sites** read `$PEER_MODEL` / `$PEER_EFFORT` and never a literal. This is the cli-wrappers pattern: when a CLI literal was scattered across nine files, one upstream flag removal cost a whole plan to repair (D44). Model IDs are the same hazard, so **no concrete model ID may appear anywhere in Ensemble**.

## (a) The effort ladder

An **ordered first-match cascade**. `high` is evaluated first, so a change that satisfies more than one condition always resolves to the strongest tier.

| Order | Tier | Condition |
|---|---|---|
| 1 | `high` | `security-reviewer` or `migrations-reviewer` fired, OR an architectural trigger is present, OR the unit is `risk: destructive` or `gated: true` |
| 2 | `low` | `/en-review`'s `lite_gate` is `applied`, or `ensemble-review-tier` says `quick`, on the skills that review a diff |
| 3 | `medium` | otherwise (the floor) |

**Rung 2 is unevaluable for a skill that reviews a document.** Both rung-2 inputs come from a diff: `lite_gate` and the tier both rest on `ensemble-review-tier`. A skill that ships a document it just wrote has no diff to classify, so the fail-closed default applies and the cascade lands on the rung-3 floor.

**Why `high` is tested first even though it looks redundant.** Both rung-2 inputs already require no risk signal (and `lite_gate: applied` requires no conditional persona to have fired), so security and migrations can never collide with `low`. But the **architectural**, **destructive**, and **gated** conditions are *not* inputs to the tier, and genuinely can co-occur with `quick`. A small, signal-free diff on a `gated: true` unit must still resolve `high`. Ordering the cascade makes that true by construction rather than by coincidence.

**`xhigh` is an opt-in, never a ladder rung.** The ladder resolves `low`, `medium` or `high`; `xhigh` reaches the peer only through layer 1 or 2 of the resolution order below, for a run someone has decided is worth it. Effort names do not mean the same amount of reasoning across model generations, so the rung-to-tier mapping is re-measured, not renamed, when the peer model changes (D95). `max` is not accepted: on a long artifact it drafts the reply in reasoning and again in output.

**Why the floor is `medium` and not `low`.** Review is a recall problem, and the findings that justify running a peer at all are the subtle ones. Bottoming out at `low` would erode the capability being paid for. `low` is an explicit cost opt-in for diffs that have earned it.

## (b) Resolution order, and its single owner

**Every skill that invokes a peer resolves through `$SKILL_DIR/scripts/ensemble-peer-flags`; only `/en-review` runs the ladder.** `/en-review` walks the chain below and produces **one final tier** and **one final model alias**. `/en-plan` and `/en-foundation` review a document, not a diff, so they read layers 2 and 3 only and pass `--effort inherit` when no override is set; their peer briefs state it (EN16 U2, D103).

| Order | Layer | How |
|---|---|---|
| 1 | `--effort <low\|medium\|high\|xhigh>` flag | Passed through by `/en-review` |
| 2 | `<repo>/.ensemble/config.local.yaml` | Via `$SKILL_DIR/scripts/ensemble-config-get` |
| 3 | `~/.ensemble/config.json` | Via `$SKILL_DIR/scripts/ensemble-config-get` |
| 4 | The ladder in (a) | Default |

First hit wins. After the final risk check, `ensemble-review-peer-options` selects the active peer with `ensemble-detect-host`, reads its settings through `ensemble-config-get` and passes the result to `ensemble-peer-flags`. Only the selected peer's keys apply. A Claude fallback uses the Claude keys. Invocation still owns any degradation reason.

**`$SKILL_DIR/scripts/ensemble-peer-flags` never reads config.** It is a pure translator: tier and alias in, CLI syntax out. Precedence therefore exists in exactly one place and is testable there.

Config keys are **flat**, matching every existing key in `~/.ensemble/config.json` and the `jq -r '.<key>'` read pattern already used in `$SKILL_DIR/scripts/ensemble-detect-host`:

| Key | Meaning |
|---|---|
| `peer_model_claude` | The Claude peer's model alias; unset means the documented default alias (`sonnet`) |
| `peer_effort_claude` | The Claude peer's effort; unset means the ladder here and inherit in a document review |
| `peer_model_codex` | The Codex peer's `-m` model ID; unset inherits `~/.codex/config.toml` |
| `peer_effort_codex` | The Codex peer's `model_reasoning_effort`; unset as above |
| `peer_model_antigravity` | The agy peer's `--model` id (`agy models` lists them); unset runs agy's default. An id ending in `-low`, `-medium`, `-high` or `-xhigh` already names an effort, so `--effort` is left off; an id agy rejects is retried once without it (`dropped-model-fragment`), at agy's default effort, and an effort the model lacks is dropped instead (`dropped-effort-fragment`). A dash-led id is never passed (D154) |
| `peer_effort_antigravity` | The agy peer's `--effort`; unset as above |

Only the pair for the peer is live on a run, named by `$PEER`: `claude`, `codex` or `antigravity` (D154). The host personas have no key of their own: they are the `dimension-reviewer` agent, dispatched at the ceiling tier for correctness, security and migrations and at the evidence tier for the rest (`persona-dispatch.md`), so `agent_model_claude_ceiling` and `agent_model_claude_evidence` (or a per-agent override, which pins every dimension) set their models through the same resolver every other agent uses, and `agent_effort_claude_ceiling` is rendered into the installed file's `effort:` by `setup` (D104). All keys are unset by default, so the ladder and the agent frontmatter govern. **Deprecated spellings**, read as fallbacks through `ensemble-config-get <key> --legacy <old-key>...` for one release and then dropped together (TD12): `review_peer_model_alias` and `peer_model_alias` for `peer_model_claude`; `review_peer_codex_model` and `peer_codex_model` for `peer_model_codex`; `review_peer_effort_override` and `peer_effort_override` for both effort keys; `review_host_model_alias` for `agent_model_claude_ceiling`. Key precedence outranks layer precedence: the new name in either layer beats an old name in either layer. Values in these files are the operator's and may be full model IDs; Ensemble's own defaults stay aliases. `setup` writes and merges them (see `$SKILL_DIR/scripts/ensemble-config-get` and the `setup` merge, which owns that block).

## (c) Model binding

**Claude peer: pin a tier alias.** `claude --model <alias>` resolves an alias to the latest model of that tier, so an alias is drift-free and inherits upgrades without an Ensemble change.

**Codex peer: pin nothing by default.** `codex exec -m` takes a concrete model ID, and concrete IDs go stale on every vendor release, so Ensemble's own files never name one; the peer inherits the operator's `~/.codex/config.toml` model, and Ensemble overrides `model_reasoning_effort`. An operator who wants a fixed Codex peer sets `peer_model_codex` in their config, which the translator passes as `-m`; that ID lives in their file, not in Ensemble.

**Host personas: model per call, effort per installed file.** The Agent tool accepts a `model` and, since Claude Code 2.1.292, an `effort` per invocation (D145), but persona dispatches pass only the model (TD45). The resolver's model for `dimension-reviewer` at each dimension's tier reaches that persona at dispatch; effort is whatever `effort:` the installed agent file carries, which is `high` as shipped, `agent_effort_claude_ceiling` when `setup` rendered one (D104), or a repo copy at `.claude/agents/dimension-reviewer.md`. A file with no `effort:` runs at the session's level on the session's model, and at its model's default on any other. This is the one asymmetry between the two reviewers, and Ensemble keeps it until TD45 moves personas to per-call effort.

`peer_model_claude` resolves through the same owner and the same chain as effort (layers 2, 3, then the documented default alias). There is deliberately **no `--model` run flag** on `/en-review`: model choice is an operator setting, not a per-run one. On a Codex peer the alias is **ignored by design** and `peer_model_codex` governs instead, so neither key is silently unused.

## (d) Fail-soft, and its owner

**Degradation is handled at the invocation layer** (`$SKILL_DIR/scripts/ensemble-peer-invoke`, called from `/en-review`'s Outside Voice peer step), never in the translator.

When a peer invocation fails, classify it with `ensemble_smoke_classify` from `$SKILL_DIR/scripts/ensemble-cli-smoke` (reused from D44, not duplicated):

| Classification | Behavior |
|---|---|
| `flagdrift` | **Bounded single retry** dropping **only** the rejected fragment (`PEER_MODEL` or `PEER_EFFORT`, never both, never the prompt). The peer degrades to inherited defaults and the review still gets its cross-agent pass. |
| `auth` | No flag retry. Ordinary peer failure, reported as `peer-failed:*`; `/en-review`'s Outside Voice peer step then reruns in a fresh session. |
| `unknown` | No flag retry. Ordinary peer failure, reported as `peer-failed:*`; `/en-review`'s Outside Voice peer step then reruns in a fresh session. |
| Second failure | Stop. Reason `peer-failed:retry-exhausted`; `/en-review`'s Outside Voice peer step then reruns in a fresh session. |

Every outcome is recorded in `peer_decision.reason` and echoed in the mandatory `peer_decision:` summary line. A degradation is never silently swallowed.

A rejected effort or model value degrades **that peer call**; it never errors the review.

## (e) The `peer_decision` schema

Published here once, and consumed verbatim by `/en-review` and the drift tests, so there is a single definition to drift from.

```json
{"peer": "on" | "off" | "degraded",
 "reason": "<enum>",
 "peer_mode": "cross-agent" | "single-agent-fallback" | "off",
 "effort": "low" | "medium" | "high" | "xhigh",
 "model_alias": "<alias>" | null,
 "model_actual": "<served model>" | null}
```

`peer: "degraded"` is the canonical representation of a successful-but-reduced peer run, so the three states are the same everywhere.

| `peer` | `reason` values |
|---|---|
| `on` | `default-on` , `explicit-flag` |
| `off` | `no-peer-flag` , `host-only-mode` , `single-agent-fallback` , `report-only-mode` , `recursion-guard` , `peer-unavailable` , `auto-skip:diff-below-threshold` , `auto-skip:lightweight-depth` , `review-tier:quick` , `peer-failed:auth` , `peer-failed:timeout` , `peer-failed:died` , `peer-failed:max-turns` , `peer-failed:unknown` , `peer-failed:retry-exhausted` , `peer-failed:isolation-unavailable` , `peer-failed:empty` (agy) , `peer-failed:<status>` (agy, its envelope status lowercased) |
| `degraded` | `dropped-model-fragment` , `dropped-effort-fragment` , `dropped-isolation-fragment` (an isolation, access or schema flag the installed CLI rejected; the set is dropped as one fragment) |

Anything outside this enum is a contract violation, the same standard the build flavors apply to `peer-skipped:`.

## Related

- cli-wrappers — the per-CLI flag tables this policy binds against (carried by the skills that bind them)
- `references/host-detect.md` — emits `PEER_CMD` / `PEER_FORMAT` / `PEER_TURNS`
- persona-dispatch — how the peer's findings reconcile with the host personas (carried by `/en-review`)
