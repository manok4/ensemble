---
type: plan
plan_type: improvement
plan_id: EN38
title: Derive the next Conductor stage from the trail
status: completed
location: completed
created: 2026-12-13
shipped: 2026-12-13
deepened:
covers_requirements: []
requirements_pending: true
related_design:
resolves: []
peer_review_verdict: approve
peer_review_iterations: 2
peer_review_last_run: 2026-12-13
peer_review_plan_hash: 5b4895c0761503a2c369ccc9c7054a7a5f69848956b4ba813c42f957b637f5e7
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "U1 both forbids writes and records plan skip evidence"
    status: applied
    rationale: "Made the host the only writer of skip evidence."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "next has no input for fresh versus explicit resume"
    status: applied
    rationale: "Specified explicit retry and tested a failed QA stage."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "JSON does not name which check a candidate requires"
    status: applied
    rationale: "Bound each candidate to its required check."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Exit code for corrupt trails and Git failures is ambiguous"
    status: applied
    rationale: "Separated read errors from policy stops."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Options normalization and no-ship precedence unspecified"
    status: applied
    rationale: "Defined canonical restrictions and precedence."
    location: "U2"
  - finding_id: 1-6
    iteration: 1
    severity: P1
    title: "U2 test depends on a U3 fixture and on host behavior U2 does not build"
    status: applied
    rationale: "Moved PR reconciliation to the host consumer."
    location: "U2"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "Persisting local_only changes the route options row without saying how"
    status: applied
    rationale: "Defined the writer, marker and legacy fallback."
    location: "U2"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Retiring duplicate prose has no owning unit"
    status: applied
    rationale: "Replaced repeated trail reconstruction in the consumer."
    location: "Decisions, assumptions & risks"
  - finding_id: 1-9
    iteration: 1
    severity: P2
    title: "U3 fuses fresh-run wiring, resume rewrite and Fix outcomes"
    status: disagreed
    rationale: "A single consumer change avoids two authorities reading the same trail during reroute."
    location: "U3"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "U3 Files widened to a glob and a directory that the Approach then narrows"
    status: disagreed
    rationale: "The three paths are exact in the approach. Active plan lint rejects modify entries before EN37 creates those files."
    location: "U3"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Fix pr_reconcile is unreachable on resume because U2 stops committed Fix runs"
    status: applied
    rationale: "Committed Fix runs always stop before dispatch."
    location: "U2"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "No defined result for a started-but-unfinished stage when --resume is absent"
    status: applied
    rationale: "An unmatched start requires explicit resume."
    location: "U1"
  - finding_id: 2-4
    iteration: 2
    severity: P2
    title: "\"Always apply user approval policy\" is not tied to the requires vocabulary"
    status: applied
    rationale: "Approval remains a host obligation on every stage."
    location: "U1"
  - finding_id: 2-5
    iteration: 2
    severity: P2
    title: "\"Require reduced resume reading\" has no measure"
    status: applied
    rationale: "Compare resume route bytes against EN37."
    location: "U3"
depth: standard
data_scale: small
---

# EN38. Derive the next Conductor stage from the trail

## Context

Conductor already persists a seven-column TSV trail. A model currently reconstructs stage order, restrictions and recovery from prose. Make the mechanical part reproducible after interruptions.

Part of the [workflow efficiency roadmap](../workflow-efficiency-roadmap.md). Requires EN37's conditional references and preserves the EN36 QA edge.

## Requirements covered

The foundation has no assigned requirement IDs for this work. Use the unit scenarios and the [baseline](../../reviews/efficiency-baseline.md) to check the result.

Strategy: ST1, ST3, ST4, ST5, ST7

## Out of scope for this plan

No daemon, task queue, automatic merge, autonomous approval, new model router or rewriting old trails. No second Build review or top-level simplification.

## Approach (high-level)

Keep Conductor as the user entry point. The model classifies intent and handles ambiguous decisions. A read-only extension of the existing trail helper returns the one candidate action or a reason to stop. The host validates the relevant gate before invoking a skill.

## Technical design

State comes from the newest eligible trail in this worktree. Recompute before each transition. Return data as JSON, never executable shell. A candidate can require the existing browser, learning, PR or approval check. Those decisions stay in the owning policy. A skipped row needs an explicit reason. Verify both the saved restrictions and current restrictions. Neither can expand the other.

## Test seams

Replay disposable Git histories through the trail CLI. Compare action traces with the current Conductor cases, including interrupted reroutes and remote changes. Use a local PR double for confirmation.

## Implementation units

### U1. Read one validated state

- **Goal:** Get the effective route, flags, plan source and next unfinished stage without appending anything.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Additive `next --json [--resume]` returns run_id, route, options array, plan_source, stage, action, requires and reason. Derive requires from stage on check. Plan needs plan_source_check, Build needs build_audit, QA needs browser_qa, Learn needs learn_signal, Ship and Fix need pr_reconcile, other stages need stage_result. The only additional token is confirm_remote. The host always enforces user approval separately. Use an empty list for stop and finish. Normalize options to a fixed order of local_only, --no-ship, --no-watch with no duplicates. Exclusive none maps to an empty list. A plan path goes only in plan_source. Action is check, stop or finish. Stage and plan_source may be null. Exit 0 for a decision, 1 for read errors, 2 for usage and 3 for no live run. Preserve TSV and existing commands.
- **Files:**
  - `skills/en-conductor/scripts/ensemble-conductor-trail` (modify)
  - `tests/en-conductor/ensemble-conductor-trail.test.sh` (modify)
- **Approach:** Implement `next --json [--resume]` against the same trail selected by latest. Fold rows in order. A route plan decision overrides a Fix start even if its following skip row is absent. Read saved options as data. Recognize `none`, `--no-watch`, `--no-ship` and the remote markers from U2. For legacy `--plan` rows require an unambiguous match to plan evidence. Read explicit plan paths from plan skipped evidence supplied by the host. Use the plan stage evidence for file or Linear identifiers. Choose plan, build, qa, learn, ship in that order or one fix, brainstorm or foundation. Only ok and justified skipped rows advance. Write `log decision STAGE started RUN_ID` immediately before dispatch in U3. An unmatched started decision stops with reason interrupted unless the host passes `--resume`. A stopped or failed stage returns stop unless `--resume` is passed. For an interrupted open run the host supplies `--resume` when recovering and always reconciles potential side effects. A later successful row clears that failure. Reject contradictory ordering, missing options, unknown values and ambiguous paths.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* An open plan with Plan and Build ok returns qa. Two calls leave the trail byte-identical.
  - *Edge case:* A Fix reroute interrupted before its skip returns plan. A supplied plan with skip evidence returns build.
  - *Error / failure path:* No live run exits 3. Missing options, unknown values, corrupt order or an ambiguous legacy path returns stop with exit 0. An unmatched Ship start stops without resume. A failed QA trail stops normally and yields check for QA with `--resume`.
  - *Integration:* Fixtures for all four routes, a published issue and a path containing spaces round trip without shell execution.
- **Verification:** Run `./tests/run.sh -k ensemble-conductor-trail` and compare the trail checksum before and after repeated reads.

### U2. Guard against stale or repeated work

- **Goal:** Stop unsafe resumes and reconstruct restrictions before any dispatch.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* Same JSON as U1. `action=stop` includes a reason and no dispatch. Effective options are the union of restrictions, with no-ship taking precedence.
- **Files:**
  - `skills/en-conductor/scripts/ensemble-conductor-trail` (modify)
  - `tests/en-conductor/ensemble-conductor-trail.test.sh` (modify)
- **Approach:** Evaluate current branch, HEAD, tracked dirt, default branch ancestry and remotes on every read. Require exact branch and HEAD after Build, QA, Learn or Ship. After Plan allow a descendant HEAD. Block a resumed Fix with commits past its default base even when a PR exists. Only uncommitted interrupted Fix attempts reach host reconciliation. Preserve no-ship and no-watch. Read local_only or remote_present from the existing space-separated route options row as a new leading token. Strip remote_present from returned options. Use none alone only for legacy rows. The host persists the token in U3. Preserve local_only and never upgrade it when a remote appears. Legacy trails lacking a reliable remote decision require a fresh user decision before a push. Missing Git facts stop the host on exit 1. Valid reads with mismatched facts return stop on exit 0. No-ship suppresses Ship entirely even when no-watch is present. A legacy missing remote marker requests `confirm_remote` in requires alongside pr_reconcile before any push.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A descendant of the Plan commit may build. The same drift after QA stops.
  - *Edge case:* Restoring a remote cannot lift saved local_only. Removing one disables Ship. A stopped no-ship run still ends locally.
  - *Error / failure path:* Wrong branch, dirty tracked file, failed Git read, divergent history and committed Fix stop without appending rows.
  - *Integration:* Resuming an interrupted Ship requires pr_reconcile. A legacy options row with none is readable and additionally requires confirm_remote.
- **Verification:** Run trail tests with branch changes and Git failures. Assert exit codes and the requires array without a remote call.

### U3. Drive both fresh and resumed runs from one decision

- **Goal:** Use the same transition checks at every stage while preserving approval authority.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U2
- **Files:**
  - `skills/en-conductor/SKILL.md` (modify)
  - `skills/en-conductor/references/*.md` (modify)
  - `tests/lint/en-conductor.test.sh` (modify)
  - `tests/lint/en-conductor-gate-contracts.test.sh` (modify)
  - `tests/en-conductor/route-replay.test.sh` (create)
  - `tests/evals/` (modify)
- **Approach:** Limit the reference edits to EN37's `resume.md` and `fix-outcomes.md`. In the eval directory update only EN37's `route-reads.json`. Refuse to start without these files. Run preflight and first-match routing. Do not dispatch on a stop result. Recheck run identity before `log decision STAGE started RUN_ID`. Use `log decision route options` with local_only or remote_present then any saved flags. For `--plan` append the skip row with path via `log stage plan skipped` before calling next. Only Conductor owns this TSV. Replace duplicate stage ordering and resume reconstruction prose in the entry and resume reference. Use `next --json --resume` for the resumed stage, then normal next. On resume validate before appending resume and recheck run identity before dispatch. Abort on mismatch, unavailable helper or invalid output. Consume every requires value, stopping on unknowns. Require user confirmation for confirm_remote only when a push is possible. Never prompt on a local-only or no-ship route. Reconcile interrupted Ship or Fix and fallback against current PR state before dispatch. If a PR exists, confirm the known outcome or stop. Never repeat uncertain pushes. Evaluate the existing stage gate for check, log a reason for skips, then recompute. Preserve UI detection, Learn signals, Build trailer audit, same-run QA proof, stop states, seven Fix outcomes, bounded fallback and flags. A failed stage ends this attempt. Only explicit resume can retry. Confirm Ship exits externally before logging success. Finish once, retain QA links and never pass auto-merge.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A UI plan checks browser QA once. Backend skips it with a reason. A completed run has no eligible resume.
  - *Edge case:* Brainstorm and foundation end after one stage. `--plan` bypasses Plan. An edited Fix reroute stops. A committed interrupted Fix with an existing PR stops at U2. An interrupted Ship with an existing PR never creates another.
  - *Error / failure path:* Missing review evidence, risk override without user words, changed run ID or uncertain PR stops before mutation.
  - *Integration:* Replay fresh and interrupted routes including failed QA, no-watch, Learn skip, a blocked Ship and session fallback. Assert the same gates and no duplicated completed stage.
- **Verification:** Run `./tests/run.sh -k conductor` plus trigger and route byte checks. Compare stage traces and bytes against EN37. Require fewer bytes on EN37's resume case measured by route-bytes and reject any lost gate or replayed side effect.

## Decisions, assumptions & risks

Keep fresh, resumed and rerouted consumers together. Running two transition authorities on the same trail would make interrupted reroutes ambiguous. Optimize for fewer incorrect resumptions and less repeated reading. Nine plan routes give little evidence of direct orchestration delay. Prefer a visible stop to replaying a push. Retire the duplicate prose once trace comparisons agree. Revert the consumer first if routes diverge. Old commands and rows remain readable.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-13

- 1-1 Made the host the only writer of skip evidence.
- 1-2 Specified explicit retry and tested a failed QA stage.
- 1-3 Bound each candidate to its required check.
- 1-4 Separated read errors from policy stops.
- 1-5 Defined canonical restrictions and precedence.
- 1-6 Moved PR reconciliation to the host consumer.
- 1-7 Defined the writer, marker and legacy fallback.
- 1-8 Replaced repeated trail reconstruction in the consumer.
- 1-9 A single consumer change avoids two authorities reading the same trail during reroute.

### Pass 2 on 2026-12-13

- 2-1 The three paths are exact in the approach. Active plan lint rejects modify entries before EN37 creates those files.
- 2-2 Committed Fix runs always stop before dispatch.
- 2-3 An unmatched start requires explicit resume.
- 2-4 Approval remains a host obligation on every stage.
- 2-5 Compare resume route bytes against EN37.
