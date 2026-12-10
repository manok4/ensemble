# Peer review brief — reviewing a plan

What the peer is asked to judge when `/en-plan` sends it a plan, and what this
skill does with what comes back. The wire format both ends share is
`references/peer-contract.md`; everything here is en-plan's own.

These dimensions used to live in a heredoc inside
`scripts/ensemble-build-peer-prompt`, behind `if [ "$ARTIFACT_TYPE" = "plan" ]`.
Every other artifact type hit the `else` and got an empty string, so code review
and document review went to their peers with no dimensions at all. Prose belongs
where it can be read and reviewed, not inside a shell conditional.

## What the peer is asked

Plan review dimensions: does the plan build the right thing, and is it safe to run?

A. Does it achieve the goal? Read GOAL, then the units. Flag work the goal needs that no unit covers, and units that serve no stated goal.
B. Unit decomposition. Flag units too large to review or commit atomically, units that should have been split (auth/payments/migrations always stand alone), and independent concerns fused into one unit.
C. Test scenarios. Every feature-bearing unit needs real scenarios with concrete inputs and expected outcomes across happy path, edge cases and error paths — not \"tests pass\". A feature unit with none, or with vague ones, is P1.
D. risk: correctness. Cross-check against each unit's approach (DROP/TRUNCATE/mass-DELETE → destructive; backfills over large row counts → high). Misclassified destructive units are P0/P1.
E. Ordering violations (a `risk: destructive` unit listed before a non-destructive one).
F. gated: correctness. gated is for production-state-changing units only (customer-facing flag flips, production backfills, real-side-effect 3rd-party APIs, API contract breaks, production config changes). Flag gated:true on an internal/UI rename, refactor, test addition, or new code behind an off flag — over-gating trains users to autopilot through prompts and erodes signal value. Equally flag missing gated:true on units that DO change production state.
G. Stated assumptions. Flag anything the plan bets on without saying so, especially claims that something does not already exist.
H0. Decisions left to the implementer. Flag a unit buildable only after the implementer chooses a schema, API path or signature, dependency, or edge-case or error policy the plan does not fix. P1 when the open choice changes a signature another unit consumes, or is a bet the plan states nowhere; P2 otherwise. Either way, the fix names the decision to write in.
H. Builds more than the goal needs. Flag work that serves the goal but is bigger than the goal needs: a unit or design element for a future or speculative need, caching, queues or partitioning with no stated bottleneck, configuration nobody asked for, an abstraction the plan gives a single caller. A unit that serves no stated goal is not H; report it under A, at A's severity. H leaves the right thing built, so it is P2 when cutting it removes a unit or component and P3 otherwise. Reuse is not part of H: you have no repo access.

`summary`, for a plan, is what this plan builds, in your own words, 2-3 sentences: not an overall assessment. The host compares it with the plan's Context and Goals, and a paraphrase that misses a goal shows the gap better than a verdict sentence does.

### Severity on a plan

The wire scale is `references/peer-contract.md`; this is what each level means when the artifact is a plan, so the routing below has something to route on. Severity is set by impact and evidence alone. There is no quota and no per-unit ratio: a cap would demote real P1s and would bias the counts the loop-cap decision reads.

- **P0** is a plan `/en-build` must not run: a destructive change classified below `destructive`, an ordering violation, a unit that cannot be implemented as written.
- **P1** is a defect that changes what gets built or fails a build gate: a goal no unit covers, a wrong `risk:`, a signature one unit produces and another consumes under a different name, a feature unit with no scenarios, a bet the plan states nowhere. Name in each P1 what would be built wrongly or which phase check would fail.
- **P2** is consistency: naming, wording and cross-reference issues that do not change a signature another unit consumes.
- **P3** is advisory.

Deduplicate overlapping findings into one before returning; the host batches its apply edits per unit rather than one cycle per finding, so a pass costs what its distinct defects cost.

Do NOT flag: prose style, heading format, markdown formatting, unit ID numbering, or wording preferences. This is a plan, not a document review.

## Where a finding points

Use the unit id (e.g. "U3") when the finding is about a unit, the section name for plan-level issues, or "global".

The finding's `u_id` field: u_id            "U<N>" when the finding is about a specific unit, else null.
                  The host dispatches per-unit off this field, so set it
                  whenever the finding belongs to a unit.

## What en-plan does with the findings

Contract first: severity, confidence, the autofix classes and the resolution
statuses are defined in `references/peer-contract.md` and mean the same thing
everywhere. What follows is this skill's policy.

| Finding | en-plan's action |
|---|---|
| P0, any confidence | Stop. Surface to the user; a plan with a blocking defect is not buildable. |
| P1, confidence ≥ 7 | Apply to the plan text, record the resolution. |
| P1, confidence < 7 | Surface; the user decides. |
| P2 | Apply if the edit is cheap and local; otherwise record as `deferred` with a rationale. |
| P3 | Record as `deferred` unless it costs nothing to fix. |
| Disagree without evidence the peer could read | Record as `escalated`, naming what the user must decide (`references/finalize-loop.md`). |

**A plan is prose, so every fix is an edit to the plan file.** There is no code
to re-verify, which is why en-plan's policy has no re-verification step at all —
the code-shaped "re-run unit tests and lint" that used to sit in the shared
severity file means nothing here.

Record each finding in `peer_review_resolutions:` with its `finding_id`,
`iteration`, `severity`, `title`, `status` and, for anything not `applied`, a
`rationale`. That record is what the re-review reads; never assemble the
previous-review context from the iteration-log prose.

## The re-review loop

One verification pass at every depth (D49): review, apply, one re-review, done.
Re-invoke only when the pass returned at least one P0 or P1 — a second full round
to confirm a typo fix is not worth its latency. On cap-hit with findings outstanding, ask the user to accept
or stay in draft; never flip to `open` on the skill's own judgement.

## Effort and model

A plan review is a reading task on a bounded document, so it does not run the
diff-shaped effort ladder `/en-review` uses. It does honour the operator's keys
(EN16 U2, D103, D104), read through `scripts/ensemble-config-get` (repo file,
then `~/.ensemble/config.json`; the retired `peer_*` and `review_peer_*`
spellings resolve for one release). Only the pair for the peer's host applies:

- `peer_effort_<peer>` pins the tier. Unset means `--effort inherit`: the peer
  runs at its CLI default and no effort fragment is sent.
- `peer_model_claude` is the Claude peer's alias; unset means the translator's
  documented default alias (`sonnet`), not the CLI's own default. `peer_model_codex`
  is a Codex peer's `-m`; unset inherits `~/.codex/config.toml`.
  `peer_model_antigravity` is an agy peer's `--model`; unset runs agy's default,
  and an id ending in an effort level drops `--effort` (D154).

`scripts/ensemble-peer-flags` translates the pair into `$PEER_MODEL` and
`$PEER_EFFORT`; `scripts/ensemble-peer-invoke` degrades a rejected fragment
rather than failing the pass, and the `peer_decision` records what ran.
