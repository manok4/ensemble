---
type: plan
plan_type: improvement
plan_id: EN52
title: Require fresh browser evidence for every required scenario
status: completed
location: completed
created: 2026-12-14
shipped: 2026-12-14
deepened:
covers_requirements: []
requirements_pending: true
related_design:
resolves: []
peer_review_verdict: approve
peer_review_iterations: 2
peer_review_last_run: 2026-12-14
peer_review_plan_hash: 8b4c2572383d9e3bd59adc3db2cc59b87b5198f1065c7e39e958002d42387ed6
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "One unit fuses the helper, five installs, and three caller gates"
    status: disagreed
    rationale: "Helper, copies and all gates must ship together. Implement core first, then QA, then caller gates."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Helper interface and persisted-state contract left to the implementer"
    status: applied
    rationale: "Specify the state transitions and diagnostics."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "Unstated bets on the EN50 assessment and the flows.json schema"
    status: applied
    rationale: "Bind the proof to the EN50 branch assessment and existing EN47 flow fields."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P1
    title: "Lifecycle-only allowance conflicts with how the plan flip edits files"
    status: applied
    rationale: "Check a separately frozen index immediately after the audited flip and require the same tree before push."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P1
    title: "Test scenarios miss the gating and lifecycle behaviour"
    status: applied
    rationale: "Test missing, stale and successful checks, lifecycle and parity."
    location: "U1"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Standalone Ship policy with no plan or assessment is unspecified"
    status: applied
    rationale: "Reassess standalone changes from the full diff plus any plan before QA."
    location: "U1"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "Dependencies field contradicts the stated build order"
    status: disagreed
    rationale: "Dependencies are local U IDs. The explicit sequence already places EN50 and EN51 first."
    location: "U1"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Parity pins and en-build wiring missing from the file list"
    status: applied
    rationale: "Build already records. Assert the five carrier paths and parity in tests."
    location: "U1"
  - finding_id: 1-9
    iteration: 1
    severity: P3
    title: "'Include relevant edge cases only' has no owner or rule"
    status: applied
    rationale: "QA selects relevant edge cases. All extra flows must pass."
    location: "U1"
  - finding_id: 1-4
    iteration: 2
    severity: P2
    title: "Two different lifecycle-flip comparisons now coexist in U1"
    status: applied
    rationale: "Use a single inspected lifecycle boundary."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "'Fresh' and 'unique run directory' have no stated test"
    status: applied
    rationale: "Require the run timestamp inside the attempt and file mtimes newer than begin."
    location: "U1"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Test scenarios section omits state-machine refusals the Approach specifies"
    status: applied
    rationale: "Test state refusals explicitly."
    location: "U1"
  - finding_id: 1-8
    iteration: 2
    severity: P2
    title: "Files list still lacks the parity pin for the three new helper and reference copies"
    status: applied
    rationale: "Check each carrier in the browser test, with automatic byte parity."
    location: "U1"
depth: standard
data_scale: small
---

# EN52. Require fresh browser evidence for every required scenario

## Context

EN47 checks selected flow IDs, but selected flows alone can omit a planned result. EN50 and EN51 supply the intended checks. Ship also has standalone callers.

## Requirements covered

Requirements pending. Preserve targeted browser coverage under D61 and the distinction between Fix and planned work under D143.

## Out of scope for this plan

No new backend service or automatic PR merge. Evidence is trusted local workflow data. Never execute recorded text.

## Approach (high-level)

Extend the same helper with begin --base REF, pass --base REF --page PATH and verify --base REF. Install identical copies for Build, Fix, QA, Conductor and Ship. Keep EN47 trail validation and replay.

## Technical design

One local assessment accepts a fresh attempt and its passing evidence. QA writes observations. Fix, Conductor and Ship verify the decision against their outgoing scope.

## Test seams

Run real Git and ledger fixtures plus EN47 replay, Ship, parity and skill size tests. Use the existing local runner with isolated analytics. Keep real browser work outside CI.

## Implementation units

### U1. Require fresh browser evidence for every required scenario

- **Goal:** Require fresh browser evidence for every required scenario.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Extend the same helper with begin --base REF, pass --base REF --page PATH and verify --base REF. Install identical copies for Build, Fix, QA, Conductor and Ship. Keep EN47 trail validation and replay.
  - *Consumes:* Extend the following outputs of EN50 and EN51 in place after both plans land on this branch. `skills/en-build/scripts/ensemble-browser-check`, `skills/en-fix/scripts/ensemble-browser-check`, `skills/en-build/references/browser-check.md`, `skills/en-fix/references/browser-check.md`, `tests/verification-receipt/browser-check.test.sh`.
- **Files:**
  - `+skills/en-qa/scripts/ensemble-browser-check` (create)
  - `+skills/en-ship/scripts/ensemble-browser-check` (create)
  - `+skills/en-conductor/scripts/ensemble-browser-check` (create)
  - `+skills/en-qa/references/browser-check.md` (create)
  - `+skills/en-conductor/references/browser-check.md` (create)
  - `+skills/en-ship/references/browser-check.md` (create)
  - `skills/en-qa/SKILL.md` (modify)
  - `skills/en-qa/CONTRACT.md` (modify)
  - `skills/en-conductor/SKILL.md` (modify)
  - `skills/en-ship/SKILL.md` (modify)
  - `skills/en-fix/SKILL.md` (modify)
  - `tests/evals/route-reads.json` (modify)
  - `docs/foundation.md` (modify)
- **Approach:** From the repo root begin invalidates old success and records dispatch time for the current nonempty assessment. After passing system checks and a real browser run use pass on the existing .test-output/qa/<YYYYMMDDTHHMMSSZ>/index.html and sibling flows.json. Require fresh regular nonsymlink files and matching run_id, all unique flows Pass, and a flow per required B ID with exact expected string and nonblank observed value judged against it by QA. Include relevant edge cases only. No partial, system-only or failed rerun can certify the branch. Persist success only for this attempt, requirements and snapshot. verify accepts current explicit isolation or checked success, otherwise fails. Require verification before Fix ready, Conductor success or skip including local finishes, and Ship before lifecycle edits and again before push, including repairs. Keep EN47 stage and selected ID checks. For missing or stale decisions reassess with the plan and diff, never infer a skip. Stop on unknowns or failed Git operations. Use references to stay within budgets.
  Use EN50's worktree ensemble/browser/<branch digest>.json. Preserve its branch, base, tree, plan, markers, required and reason. On begin clear proof, save UTC dispatch time and emit it. On pass require a pending begin, unique run directory, matching run_id and flows array with unique string id, outcome Pass, plus expected and observed strings on required IDs. Store the accepted run ID only on success. Refuse reuse after pass or a new begin. All commands exit 0 on success or nonzero with stderr on error. Verify reads current state. Trust only local recorded evidence. QA chooses edge cases tied to the change and requires every additional flow to pass. Ship without state traces the diff and any applicable plan. Verify before the lifecycle flip, capture the index immediately after checking only the exact active to completed plan move with lifecycle metadata changes and generated plan index, then compare HEAD tree before push. An unrelated staged edit, pre-push repair or new base requires reassessment. Test B1 plus extra passing F1, stale B1 after begin, edits across the staging boundary, an allowed lifecycle-only flip and all five carrier paths. Build already records in EN50.
  Use UTC run IDs within the current begin and pass seconds. Require both files newer than begin, no future times and no reused run from a previous attempt. Pin all five expected carrier paths in the browser test.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A new all-pass ledger covering B1 and B2 allows the same reviewed tree to ship. An isolated change needs no browser.
  - *Error path:* Refuse unrelated passing flows, a missing B2, changed expectations, no observation, stale or symlink files, duplicate IDs, later edits and incomplete retries.
  - *Integration:* Pass before begin, pass twice, an unknown ID replacing B1 or stale evidence after a retry each returns nonzero with a reason.
  - *Integration:* An audited plan move may pass. Staging any application change after verification blocks the push.
- **Verification:** Run real Git and ledger fixtures plus EN47 replay, Ship, parity and skill size tests. Run the complete suite on the integrated tree.

## Decisions, assumptions & risks

Build after EN51. Ship EN49 through EN53 together. A model must still identify consumers and judge actual behaviour. A local check can verify the evidence supplied, never infer all effects from filenames or guarantee the operator observed a screen.

## Tracked debt

None introduced.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 (P1, disagreed). Helper, copies and all gates must ship together. Implement core first, then QA, then caller gates.
- 1-2 (P1, applied). Specify the state transitions and diagnostics.
- 1-3 (P1, applied). Bind the proof to the EN50 branch assessment and existing EN47 flow fields.
- 1-4 (P1, applied). Check a separately frozen index immediately after the audited flip and require the same tree before push.
- 1-5 (P1, applied). Test missing, stale and successful checks, lifecycle and parity.
- 1-6 (P2, applied). Reassess standalone changes from the full diff plus any plan before QA.
- 1-7 (P2, disagreed). Dependencies are local U IDs. The explicit sequence already places EN50 and EN51 first.
- 1-8 (P2, applied). Build already records. Assert the five carrier paths and parity in tests.
- 1-9 (P3, applied). QA selects relevant edge cases. All extra flows must pass.

### Pass 2 on 2026-12-14

- 1-4 (P2, applied). Use a single inspected lifecycle boundary.
- 2-1 (P2, applied). Require the run timestamp inside the attempt and file mtimes newer than begin.
- 2-2 (P2, applied). Test state refusals explicitly.
- 1-8 (P2, applied). Check each carrier in the browser test, with automatic byte parity.

### Implementation on 2026-12-14

Ship delegates repair pushes to `en-resolve-pr`. That skill also carries the helper so a delegated edit must clear the same gate. Exact checks compare the observed string with `expected_value`. Qualitative checks require a comparison. Verification checks both evidence files again before pushing.
