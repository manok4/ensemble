---
type: plan
plan_type: improvement
plan_id: EN39
title: Pass validated evidence between isolated stages
status: completed
location: completed
created: 2026-12-13
shipped: 2026-12-13
deepened:
covers_requirements: []
requirements_pending: true
related_design:
resolves: []
peer_review_verdict: revise
peer_review_iterations: 2
peer_review_last_run: 2026-12-13
peer_review_plan_hash: 1eac9b0643b520fdd4539c1a81decf5152b19ec8fa6596806f961ddb517907dc
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "Handoff field set and overflow policy contradict each other"
    status: applied
    rationale: "Made overflow a stop and fixed the projection shape."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P2
    title: "Behavior of --handoff on non-check actions and without --json is unset"
    status: applied
    rationale: "Defined non-check and invalid flag behavior."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P2
    title: "Linear ID validation format is undefined"
    status: applied
    rationale: "Used the existing Linear pattern and store signal."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P1
    title: "QA receipt ID source and the post-reset policy are not fixed"
    status: applied
    rationale: "Bound the proof ID to one immediate QA transition."
    location: "U2"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "HEAD recheck baseline is ambiguous across Build"
    status: applied
    rationale: "Compare against the latest check after each stage."
    location: "U2"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Cross-host integration scenario has no runnable home"
    status: applied
    rationale: "Assigned host comparisons to a dated manual check."
    location: "U2"
  - finding_id: 1-7
    iteration: 1
    severity: P1
    title: "Research reuse depends on designs carrying Git blob IDs that nothing produces"
    status: applied
    rationale: "Added an optional design citation producer before U3."
    location: "U3"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Question-match rule and cost cutoff are left to the implementer"
    status: applied
    rationale: "Defined exact normalized matching and an offline adoption rule."
    location: "U3"
  - finding_id: 1-9
    iteration: 1
    severity: P3
    title: "Check whether plan-intake.md has duplicate copies"
    status: applied
    rationale: "Verified Plan intake is skill specific."
    location: "U3"
  - finding_id: 1-1
    iteration: 2
    severity: P1
    title: "Oversize stop contradicts the plan-level fallback and can block long requests"
    status: applied
    rationale: "An oversized projection falls back to EN38 after revalidation."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "U4 producer behavior lives only in a template the named test cannot exercise"
    status: applied
    rationale: "Separated fixture schema checks from Plan behavior."
    location: "U4"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Exact question matching bets that Plan regenerates Brainstorm's wording"
    status: applied
    rationale: "Use the supplied questions as candidates."
    location: "U3"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "Outcome of a failed offline adoption check is undefined"
    status: applied
    rationale: "A failed cost check retains neither part of research reuse."
    location: "U3"
  - finding_id: 2-4
    iteration: 2
    severity: P2
    title: "Placement of the three handoff keys is ambiguous"
    status: applied
    rationale: "Specified one nested handoff object."
    location: "U1"
depth: standard
data_scale: small
---

# EN39. Pass validated evidence between isolated stages

## Context

Conductor already uses fresh agents where supported. Large reports, repeated research and fallback transcripts can still travel across boundaries. Keep the useful evidence discoverable after a context reset.

Part of the [workflow efficiency roadmap](../workflow-efficiency-roadmap.md). Requires EN38 for the candidate stage and EN36 for the optional QA receipt. Keep EN37's conditional reads.

## Requirements covered

The foundation has no assigned requirement IDs for this work. Use the unit scenarios and the [baseline](../../reviews/efficiency-baseline.md) to check the result.

Strategy: ST1, ST3, ST4, ST5, ST6

## Out of scope for this plan

No second workflow store, new background runner, automatic reuse of permission or research claims, copying raw conversation history, or reducing the required contents of a review.

## Approach (high-level)

Construct a short handoff from the current trail and the stage's existing inputs. Give a fresh agent its exact invocation and evidence references. In-session fallback uses the same restricted brief. Make the existing explicit research path usable without treating old conclusions as verified.

## Technical design

Keep `next` as the source of eligibility. The handoff is derived, transient and read-only. It contains no execution authority. The receiving skill opens the canonical plan, review, receipt or QA evidence only as necessary. Initial requests and exact arguments are data. Each stage validates its own inputs even if an earlier summary says they passed.

## Test seams

Observe the generated brief and resulting contract lines in scratch worktrees. Use existing stage replay and Plan intake tests. Compare the bytes actually delivered to each stage including referenced content read.

## Implementation units

Execute in the written order. U4 supplies the optional producer discovered during review. Its identifier stays stable and U3 depends on it.

### U1. Produce a bounded stage brief

- **Goal:** Recreate the same essential inputs from current evidence without carrying chat history.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* `next --json [--resume] --handoff` adds `handoff` containing branch, head and `completed` pairs of stage and status. Keep all EN38 fields at top level. Only check actions gain the three handoff keys. Without --json exit 2. The 4096 byte cap applies to the compact complete JSON result. On overflow stop the projection only. U2 retries plain next for reason oversize. `handoff` is the sole new top-level object and contains exactly branch, head and completed, an array of `{stage,status}` objects. Omission preserves EN38.
- **Files:**
  - `skills/en-conductor/scripts/ensemble-conductor-trail` (modify)
  - `tests/en-conductor/ensemble-conductor-trail.test.sh` (modify)
- **Approach:** Add an optional handoff projection to EN38's next command. Build it only for check actions. Reuse run_id, stage, route, options and plan_source. Include current branch and HEAD, plus a list of completed stage names and statuses in route order, latest per stage. Restrict paths to canonical in-repo plans under docs/plans/active. Accept only `^[A-Z][A-Z0-9]*-[0-9]+$` as the opaque issue ID when ensemble-config-get resolves plan_store to linear. Reject symlink escape, stale run, unsupported source and control characters. Measure compact UTF-8 JSON without a trailing newline. Above 4096 bytes return a minimal stop with reason oversize and no handoff. Never degrade completed. Never truncate arguments or the plan source. Do not serialize unrestricted evidence or QA links.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* An interrupted QA route with a long earlier report emits the same branch and plan as before compaction and excludes report text.
  - *Edge case:* A path with spaces and a Linear ID round trip as data. Quoted shell text has no effects.
  - *Error / failure path:* A path outside the checkout, invalid identifier or oversize required field stops before dispatch.
  - *Integration:* Omitting the option leaves EN38 JSON and TSV untouched. A finish or stop omits handoff. Without --json the flag exits 2.
- **Verification:** Run `./tests/run.sh -k ensemble-conductor-trail` and compare the serialized byte count on the long fixture.

### U2. Consume the brief without losing stage evidence

- **Goal:** Keep cross-stage context small on fresh and fallback execution.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `skills/en-conductor/SKILL.md` (modify)
  - `skills/en-conductor/references/stage-handoff.md` (create)
  - `tests/lint/en-conductor-gate-contracts.test.sh` (modify)
  - `tests/en-conductor/stage-handoff.test.sh` (create)
  - `tests/evals/ledger.md` (modify)
- **Approach:** For oversize only, rerun EN38 next without --handoff, revalidate and use the original brief. Compare run ID, branch and HEAD at dispatch to the check immediately before that dispatch, never a prior stage's starting commit. Send the existing verbatim stage-agent brief, the skill invocation with separate exact arguments, and the U1 projection only. Keep requests in the invocation when needed. Do not persist QA IDs in this projection. Pass `qa_receipt: ID` from a successful Build response only to the adjacent QA invocation as `--after-build ID` in this uninterrupted Conductor session. If lost or resumed, omit it and run all system checks. Read Build proof from Git, QA summary and links from the trail and PR state from the remote. Retain full mandatory fields even if a result is large. On unavailable fresh context report session mode. Keep the single fallback with existing dirty tree, PR and HEAD checks. Missing required evidence stops.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A plan route dispatches Build with a plan path, QA with one live ID and Ship with the original restrictions. No transcript is sent.
  - *Edge case:* An oversized optional brief falls back to EN38 with the exact request. After reset pending QA executes all checks. A new Build commit followed by a fresh check does not block Ship. An existing QA link is still reported, but an old receipt ID is never forwarded.
  - *Error / failure path:* A changed HEAD or missing Build trailer stops before Ship. A refused dispatch after a push never repeats it.
  - *Integration:* Compare an isolated agent, a forced session fallback and a reset on each supported host. Mark unavailable hosts untested.
- **Verification:** Run `./tests/run.sh -k conductor` and manually exercise each host in a scratch checkout with a local PR double. Compare terminal lines and input sizes with EN38. Record date, results and unavailable hosts in `tests/evals/ledger.md`.

### U4. Cite reusable answers at the source

- **Goal:** Let Brainstorm supply verifiable repository answers to Plan.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Optional JSON lines under a Repository answers heading. Each object has question, answer, path, symbol and blob strings. Old designs remain valid.
- **Files:**
  - `skills/en-brainstorm/references/templates/design-doc-template.md` (modify)
  - `tests/lint/brainstorm-answers.test.sh` (create)
- **Approach:** The current design template has no required blob field. For an already answered repository lookup, record the exact question, short answer, tracked relative file, literal symbol and Git blob ID of the clean cited file when available. Omit the section when empty. Never perform a new research pass just to populate it.
- **Risk:** low
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Verify the template fields against one complete example matching the fixture blob.
  - *Error / failure path:* Check the template excludes dirty or unavailable evidence. Confirm acceptance on old designs in the U3 fixture.
- **Verification:** Run `./tests/run.sh -k brainstorm-answers` against clean and dirty fixture files.

### U3. Reuse only verified research

- **Goal:** Keep Plan from paying twice for the same scoped repository lookup.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U4
- **Files:**
  - `skills/en-plan/SKILL.md` (modify)
  - `skills/en-plan/references/plan-intake.md` (modify)
  - `skills/en-plan/references/research-reuse.md` (create)
  - `tests/lint/plan-research-reuse.test.sh` (create)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Add a conditional intake rule for repository facts cited by a supplied design. Take the design's recorded questions verbatim as candidate questions. Reuse a cited answer only when the question matches exactly after trimming and collapsing whitespace, the U4 object is valid and unique, its cited file and symbol still resolve, and the cited Git blob ID matches the current file. Require fresh checks for absence claims, security, external facts and unresolved questions. Pass only remaining questions to the ordinary research dispatch. If all repository questions are proven omit that scout and name the evidence. Preserve the learnings rule and explicit `--research` behavior. No automatic search over old sessions. Keep the entry under its byte budget by moving the design-specific guidance into the new reference.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* An unchanged cited function and matching question suppress one repeated lookup while a new question still dispatches.
  - *Edge case:* A design without blob IDs uses ordinary research. Explicit research still follows its existing intake rules.
  - *Error / failure path:* A renamed or edited file, a stale negative claim or an ambiguous question triggers a fresh lookup.
  - *Integration:* On a real design fixture compare total reads and dispatches. Compare total read bytes once before rollout, including U4 evidence. Measure before adopting U3. Unless the combined route shrinks, drop both the reuse rule and optional producer, keep normal research and record the negative result in the ledger. This is an offline decision. Plan intake has no parity copy.
- **Verification:** Run `./tests/run.sh -k research`, skill size checks and an isolated Plan fixture. Confirm identical decisions and fewer redundant calls.

## Decisions, assumptions & risks

Some hosts cannot isolate context. Label same-session runs separately. Oversize never blocks the underlying EN38 route. A smaller prompt that forces repeated reads has failed. Require lower combined brief and read bytes on the multi-stage fixture, identical decisions after a forced reset and zero duplicate dispatches. Fall back to normal invocation and research if optional context is unusable.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-13

- 1-1 Made overflow a stop and fixed the projection shape.
- 1-2 Defined non-check and invalid flag behavior.
- 1-3 Used the existing Linear pattern and store signal.
- 1-4 Bound the proof ID to one immediate QA transition.
- 1-5 Compare against the latest check after each stage.
- 1-6 Assigned host comparisons to a dated manual check.
- 1-7 Added an optional design citation producer before U3.
- 1-8 Defined exact normalized matching and an offline adoption rule.
- 1-9 Verified Plan intake is skill specific.

### Pass 2 on 2026-12-13

- 1-1 An oversized projection falls back to EN38 after revalidation.
- 2-1 Separated fixture schema checks from Plan behavior.
- 2-2 Use the supplied questions as candidates.
- 2-3 A failed cost check retains neither part of research reuse.
- 2-4 Specified one nested handoff object.

### Acceptance on 2026-12-13

The user asked to start EN39 after both review passes and all 14 fixes. The recorded verdict stays at revise.

### Outcome on 2026-12-13

U1 and U2 added 1,143 bytes to the three agent calls without saving a follow-up read. Removed the trial projection and consumer. Retained the dispatch identity check after Build, selective resume reads and the Build proof requirement before Ship. U4 and U3 added 729 bytes and still required a scout, so neither change ships. See the [matched comparisons and host limitations](../../../tests/evals/ledger.md#en39-stage-context-2026-12-13).
