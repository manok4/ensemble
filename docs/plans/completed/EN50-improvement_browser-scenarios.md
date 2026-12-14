---
type: plan
plan_type: improvement
plan_id: EN50
title: Carry planned browser scenarios through Build
status: completed
location: completed
created: 2026-12-14
shipped: 2026-12-14
deepened:
covers_requirements: []
requirements_pending: true
related_design:
resolves: []
peer_review_verdict: revise
peer_review_iterations: 2
peer_review_last_run: 2026-12-14
peer_review_plan_hash: a7b432bfb157a63562e9e1341a0aca1e6208477ce2cd29b04f3eb267e3b83056
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "Single unit fuses marker format, new CLI and Build wiring"
    status: disagreed
    rationale: "One handoff needs both producer and consumer and their test in a single releasable change."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Linear plans are in the goal but no unit carries them"
    status: applied
    rationale: "Use the materialized Markdown plan from the existing Build preflight for Linear."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "Test scenarios lack concrete inputs and expected outcomes"
    status: applied
    rationale: "Add concrete record, mutation and failure fixtures."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P1
    title: "record/show contract and stored schema left to the implementer"
    status: applied
    rationale: "Specify state keys, paths and exit semantics."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P1
    title: "Mechanism for removing a scenario is undefined"
    status: applied
    rationale: "Remove only by explicit operator reset and fresh assessment of a corrected reviewed plan."
    location: "U1"
  - finding_id: 1-6
    iteration: 1
    severity: P1
    title: "Unstated bet that the plan hash already covers indented Approach lines"
    status: applied
    rationale: "Exercise Approach continuations in the existing hash and Linear tests."
    location: "U1"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "Marker grammar under-specified"
    status: applied
    rationale: "Require two spaces, positive decimal IDs and a nonblank single line."
    location: "U1"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Plan file may be outside the tree binding"
    status: applied
    rationale: "Bind the source markers and reread before reuse."
    location: "U1"
  - finding_id: 1-9
    iteration: 1
    severity: P2
    title: "Python 3 dependency and cross-skill copy not stated"
    status: applied
    rationale: "Use Python 3 as in the Conductor trail and discovered parity checks."
    location: "U1"
  - finding_id: 1-4
    iteration: 2
    severity: P1
    title: "show output contract and meaning of required still open"
    status: applied
    rationale: "show prints the stored state. A nonempty required object mandates every ID."
    location: "U1"
  - finding_id: 1-3
    iteration: 2
    severity: P2
    title: "Concrete fixtures landed in Approach, Test scenarios still vague"
    status: applied
    rationale: "Specify the exact fixtures in Test scenarios."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "No fallback if the existing hash excludes Approach continuations"
    status: applied
    rationale: "Stop before integration if Approach hashing fails."
    location: "U1"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Branch-keyed state undefined for detached HEAD and loses discoveries on rename"
    status: applied
    rationale: "Detached or renamed branches cannot reuse state. Reassess from source on rename."
    location: "U1"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "Marker syntax first checked after final review"
    status: applied
    rationale: "Reject invalid markers at Plan prewrite."
    location: "U1"
depth: standard
data_scale: small
---

# EN50. Carry planned browser scenarios through Build

## Context

EN49 defines reach. A plain recommendation loses expected results between sessions. Carry them inside hashed Approach text for local and Linear plans.

## Requirements covered

Requirements pending. Preserve targeted browser coverage under D61 and the distinction between Fix and planned work under D143.

## Out of scope for this plan

Execution and proof follow in EN51 and EN52. No new guest agent, CLI dependency or global state.

## Approach (high-level)

Add an indented line under Approach per scenario, for example '  - Browser B1: Refresh cart with two $5 items and see $10'. Assign unique positive B numbers across the plan. For isolation use '  - Browser none: reason'.

## Technical design

The reviewed plan supplies the minimum scenarios. Build adds discoveries and binds the union to a branch, base, Git tree and current source markers.

## Test seams

Run browser-check, plan hash, Linear round trip, route byte and size tests. Use the existing local runner with isolated analytics. Keep real browser work outside CI.

## Implementation units

### U1. Carry planned browser scenarios through Build

- **Goal:** Carry planned browser scenarios through Build.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Add an indented line under Approach per scenario, for example '  - Browser B1: Refresh cart with two $5 items and see $10'. Assign unique positive B numbers across the plan. For isolation use '  - Browser none: reason'.
- **Files:**
  - `skills/en-plan/references/templates/plan-template.md` (modify)
  - `skills/en-plan/references/plan-prewrite.md` (modify)
  - `skills/en-build/SKILL.md` (modify)
  - `+skills/en-build/scripts/ensemble-browser-check` (create)
  - `+skills/en-build/references/browser-check.md` (create)
  - `+tests/verification-receipt/browser-check.test.sh` (create)
  - `tests/evals/route-reads.json` (modify)
- **Approach:** Plan traces proposed consumers and uses the marker within Approach. After final review Build traces the full branch and calls the bundled executable Python 3 ensemble-browser-check record --base REF --plan PATH from the repo root with JSON stdin {"reason":"consumer trace","required":{"B2":"input, action and expected result"}} for discoveries. Parse plan markers and union them with required, reject conflicting or malformed markers, duplicate JSON keys and blank explanations. Older plans without markers need the full assessment. Store JSON atomically in the worktree Git directory under ensemble, keyed by branch. Bind to resolved base commit and git write-tree with no unstaged tracked edits. Fail on Git errors. Keep untracked files out of scope until staged. show --base REF validates the current snapshot and prints the decision, with empty required meaning skip. Preserve earlier requirements when reassessing, stop on conflicts and require an explicit reviewed correction to remove a scenario. Document local recovery. Use the same helper in later carriers. Avoid changes to legacy plan hash algorithms.
  Use Build's materialized Markdown for Linear. Prove the existing hash includes the two-space Approach continuation and that materialization preserves it. Marker syntax is exactly two spaces then '- Browser ', B[1-9][0-9]* or none, colon, space and nonblank text. Keep none exclusive per unit. Reject repeated IDs in a plan. Store version 1, branch, base, tree, plan path and parsed markers, reason, required under git rev-parse --git-path ensemble/browser/<SHA256 of branch>.json. Re-read the markers on show even for ignored materializations. Use Python 3 as in the trail. Both commands emit JSON on success, diagnostics to stderr and nonzero on failure. Re-record unions prior scenarios on this branch. Removal requires an operator-confirmed correction to the reviewed source and explicit archival of the local record with the rationale. Never automate removal. Test record with B1 cart and added B2 reload, empty follow-up keeps both, duplicate B1 rejects, ignored source edit invalidates show and a new base SHA rejects. Later copies use automatic parity discovery.
  show prints the described state object. Nonempty required means every key is mandatory. An empty map means isolation with a reason. Prewrite checks grammar. Stop on a failing Approach hash proof. Refuse detached HEAD. On rename recover previous discoveries before reassessment.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A planned B1 plus discovered B2 survive a second read and a git commit of the same index. Legacy plans still support an explained skip.
  - *Error path:* A malformed B1, a changed tree or base, a missing plan or an attempt to silently drop B1 cannot yield a valid skip.
  - *Integration:* A cart B1 plus discovered reload B2 yields exactly B1 and B2 even after an empty update.
  - *Integration:* Duplicate B1, editing a materialized plan or changing the base SHA produces a nonzero diagnostic instead of a skip.
- **Verification:** Run browser-check, plan hash, Linear round trip, route byte and size tests. Run the complete suite on the integrated tree.

## Decisions, assumptions & risks

Build after EN49. Ship EN49 through EN53 together. A model must still identify consumers and judge actual behaviour. A local check can verify the evidence supplied, never infer all effects from filenames or guarantee the operator observed a screen.

## Tracked debt

None introduced.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 (P1, disagreed). One handoff needs both producer and consumer and their test in a single releasable change.
- 1-2 (P1, applied). Use the materialized Markdown plan from the existing Build preflight for Linear.
- 1-3 (P1, applied). Add concrete record, mutation and failure fixtures.
- 1-4 (P1, applied). Specify state keys, paths and exit semantics.
- 1-5 (P1, applied). Remove only by explicit operator reset and fresh assessment of a corrected reviewed plan.
- 1-6 (P1, applied). Exercise Approach continuations in the existing hash and Linear tests.
- 1-7 (P2, applied). Require two spaces, positive decimal IDs and a nonblank single line.
- 1-8 (P2, applied). Bind the source markers and reread before reuse.
- 1-9 (P2, applied). Use Python 3 as in the Conductor trail and discovered parity checks.

### Pass 2 on 2026-12-14

- 1-4 (P1, applied). show prints the stored state. A nonempty required object mandates every ID.
- 1-3 (P2, applied). Specify the exact fixtures in Test scenarios.
- 2-1 (P2, applied). Stop before integration if Approach hashing fails.
- 2-2 (P2, applied). Detached or renamed branches cannot reuse state. Reassess from source on rename.
- 2-3 (P2, applied). Reject invalid markers at Plan prewrite.

Mano accepted the revised plan on 2026-12-14 after two peer passes.
