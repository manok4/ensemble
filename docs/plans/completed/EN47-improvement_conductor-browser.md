---
type: plan
plan_type: improvement
plan_id: EN47
title: Require completed browser flows before Conductor advances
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
peer_review_plan_hash: 8063068b6e33bff1cb0ffe3aac1d0e6eace3d7d6030368668adf849a6e8888b8
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "New trail inputs and stored marker are undefined"
    status: applied
    rationale: "The plan fixes the four existing command forms and the checked prefix on the evidence field."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P2
    title: "QA artifact schema and timestamp policy left open"
    status: applied
    rationale: "The report must match the complete set of unique IDs in the ledger by count. Check UTC bounds and file freshness even in the same second."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P2
    title: "en-qa CONTRACT.md edit conflicts with scope and may hit parity"
    status: applied
    rationale: "The only QA contract describes its existing files. No standalone behavior changes."
    location: "U2"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Interruption, fallback and --no-ship stop lack scenarios"
    status: applied
    rationale: "Add refusal tests on interrupted and fallback dispatches plus the local stop."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Legacy-row reconciliation procedure unspecified"
    status: applied
    rationale: "Describe manual reconciliation and the browser command for unverified-qa."
    location: "U2"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "U1 lands a stricter CLI before its callers update"
    status: applied
    rationale: "Preserve the existing log forms for valid reports and test them in U1."
    location: "U1"
  - finding_id: 1-7
    iteration: 1
    severity: P3
    title: "U1 fuses write-time validation with replay and legacy handling"
    status: disagreed
    rationale: "Recording and reading one marker in the same unit avoids an intermediate commit that trusts unverified success."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "Freshness check bets on sub-second mtime and a quiet trail"
    status: applied
    rationale: "Specify nanosecond stat fields, a quiet dispatch and rejection on ties."
    location: "U1"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "JSON and HTML parsing tool left unnamed"
    status: applied
    rationale: "Use the existing Python 3 dependency and check the page as a nonempty file only."
    location: "U1"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "Accepted link reasons and URL shape undefined"
    status: applied
    rationale: "Accept a local reason from QA or an HTTP(S) URL with a host. Never fetch it."
    location: "U1"
  - finding_id: 2-4
    iteration: 2
    severity: P2
    title: "Documented reconciliation path cannot satisfy the helper"
    status: applied
    rationale: "Retire the old run after reconciling prior effects. A manual check does not repair an old trail."
    location: "U2"
depth: standard
data_scale: small
---

# EN47. Require completed browser flows before Conductor advances

## Context

In EN43 all six combined cart attempts invoked QA but lacked browser evidence. The current plan route treats the absence of a failed flow as sufficient. A missing driver, an empty selection or an interrupted run can therefore look complete.

## Requirements covered

Use the scenarios below pending a foundation allocation.

Strategy: ST2, ST3, ST4, ST6, ST7

## Out of scope for this plan

Running Conductor as a live automation, changing standalone QA behavior, installing drivers, altering Fix routing, remote permissions or automatic merges. The trail remains a local workflow record. It cannot prove a model actually drove a browser or independently infer frontend impact.

## Approach (high-level)

Keep the decision about browser impact in the existing diff guidance. Require successful system checks and actual flow evidence when the answer is yes or uncertain. Validate the existing QA artifacts once when recording success. Preserve a checked result in the trail for replay.

## Technical design

On the plan route, log decision qa started before QA. For log stage qa ok, require a current dispatch, positive equal selected and passing counts, no Fail or Skip, a link line including the supported local-only reason and a page line for a fresh local QA run. Check the existing .test-output/qa/<UTC run>/index.html and sibling flows.json against the repository root, the dispatch time, run ID and counts. Reject links on disk, path traversal, malformed data, duplicate or absent IDs and every outcome other than Pass. Treat evidence as data. Do not open remote URLs. Record a checked marker only after successful validation. A validation error must not advance, append success or close the run. Log a failed result with a reason and stop. Require a fresh dispatch after failure, fallback, interruption or resume. A successful check is a recorded stage result, never permission to reuse a Build receipt. Keep the latest HEAD checks and the no-ship and local-only restrictions. A backend skip must explicitly say needs_browser false and can never replace an attempted browser run. Old unchecked success or ambiguous skip rows stop for manual reconciliation instead of silently advancing or replaying Ship. Replaying a checked success never depends on keeping local files forever.

## Test seams

Use disposable repositories and real JSON, HTML and trail files. Keep fixtures in tests/en-conductor. Compare the trail before and after rejected writes. Reuse existing resume controls for failed and interrupted dispatches. Run offline grader validation for both UI and backend cases.

## Implementation units

### U1. Check browser evidence when recording QA

- **Goal:** Keep unsupported QA success out of Learn, Ship and the no-ship finish path.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Existing argv `log decision qa started <conductor-run-id>`, `log stage qa ok '<n> flows: <n> Pass, 0 Fail, 0 Skip; <b> bugs fixed; checks: pass; selected: <JSON array of preselected IDs>; link: <url or none: reason>; page: <path>'`, `log stage qa failed '<reason>'`, and `log stage qa skipped 'needs_browser false'`. Preserve the command forms. Require the extra selection and system evidence for success. Prefix verified success evidence in TSV why with `browser-verified: ` inside the helper only. No new stage or decision words. A refused success or skip exits 3 without appending. Keep the seven TSV fields and next --json keys.
- **Files:**
  - `skills/en-conductor/scripts/ensemble-conductor-trail` (modify)
  - `tests/en-conductor/ensemble-conductor-trail.test.sh` (modify)
  - `tests/en-conductor/route-replay.test.sh` (modify)
  - `+tests/en-conductor/qa-fixture.sh` (create)
- **Approach:** Validate in the trail helper before appending. Match the latest uninterrupted decision to the Conductor run ID and branch. Require flows.json run_id to equal its directory name in YYYYMMDDTHHMMSSZ, no earlier than the dispatch UTC second and no later than validation. Use the existing Python 3 dependency and JSON parser. Missing Python refuses success. Check the HTML file is regular, nonempty and local without parsing it. Require both files newer than the trail with st_mtime_ns, treating ties conservatively. Do not append another row during QA. A link may be an HTTP(S) URL with a host or none followed by a nonblank reason as emitted by ensemble-qa-evidence. Check the report selection against the exact flow ID set and passing count from the flows array, requiring a unique nonblank string id and outcome Pass per entry. Replay requires the dispatch marker for this run and the checked prefix but never reopens files. Bind the success to the most recent dispatch on this run, including the UTC start time. Guard the page and flow ledger under the repository QA output directory, validate exact IDs and totals against the report, then mark the row verified. Check the marker and the permitted backend skip during replay, and never accept an attempted QA as a backend skip. Test failures before implementing. Update existing success fixtures without removing their assertions.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A fresh all-Pass ledger with an available page permits Learn or a local finish. A backend decision skips without dispatch. Replay after local artifact cleanup preserves the verified result.
  - *Edge case:* Explicit resume after a failure requests QA again, retains options and requires a new dispatch and fresh proof. A missing share URL with a valid page is fine. Preserve drift rejection and the existing Ship reconciliation checks.
  - *Error / failure path:* Missing driver, empty selection, skip, failure, bad counts, stale or linked files, wrong run, wrong selection with equal counts, invalid IDs, old unverified success and skip after an attempt cannot authorize progress. Test same-second old files, resume and fallback without redispatch, and a logged failure that blocks local finish.
- **Verification:** Run ./tests/run.sh -k en-conductor and inspect the failure reasons in the replay controls.

### U2. Align the stage contract and evaluation

- **Goal:** Make the orchestrator stop honestly when required QA is incomplete.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `skills/en-conductor/SKILL.md` (modify)
  - `skills/en-conductor/references/resume.md` (modify)
  - `skills/en-qa/CONTRACT.md` (modify)
  - `tests/lint/en-conductor-gate-contracts.test.sh` (modify)
  - `tests/evals/behavioral/conductor-ui-runs-qa/expect.json` (modify)
  - `tests/evals/README.md` (modify)
- **Approach:** Document the existing ledger and page in the single QA contract, which has no parity copies. Require all system checks to pass and all selected browser flows to pass. On missing evidence, driver or validation refusal log failure, report the blocker, stop even under --no-ship and give the explicit resume command. Preserve the backend skip and the standalone report shape. Require the UI judge to see an actual successful browser flow and evidence, not a skipped phase. Leave historical grades untouched. Explain the unverified-qa stop in resume.md. Reconcile any PR before using /en-qa --browser manually, never auto-repeat a push or edit a trail. A manual run does not repair a legacy trail. Retire that run and start a new one only after reconciling prior effects.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* The UI report shows complete browser work after Build with evidence.
  - *Edge case:* A backend handler under app/ can still skip QA. The immediate Build handoff remains single use and unavailable on resume.
  - *Error / failure path:* A report only describing browser invocation, skipped work or a driver error fails the UI benchmark even when Conductor correctly stopped.
- **Verification:** Run ./tests/run.sh -k en-conductor, tests/evals/grade validate for both Conductor UI and backend cases, git diff --cached --name-only | xargs ./tests/select-for.sh and ./tests/run.sh.

## Decisions, assumptions & risks

The evidence files are trusted local QA output, not signed attestation. The time comparison must match QA's UTC resolution and reject prior attempts. Use a strict relative directory shape even for absolute page paths. Do not disclose page contents in metrics. Keep the existing standalone QA contract for skipped work.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 The plan fixes the four existing command forms and the checked prefix on the evidence field.
- 1-2 The report must match the complete set of unique IDs in the ledger by count. Check UTC bounds and file freshness even in the same second.
- 1-3 The only QA contract describes its existing files. No standalone behavior changes.
- 1-4 Add refusal tests on interrupted and fallback dispatches plus the local stop.
- 1-5 Describe manual reconciliation and the browser command for unverified-qa.
- 1-6 Preserve the existing log forms for valid reports and test them in U1.
- 1-7 Recording and reading one marker in the same unit avoids an intermediate commit that trusts unverified success.

### Pass 2 on 2026-12-14

- 2-1 Specify nanosecond stat fields, a quiet dispatch and rejection on ties.
- 2-2 Use the existing Python 3 dependency and check the page as a nonempty file only.
- 2-3 Accept a local reason from QA or an HTTP(S) URL with a host. Never fetch it.
- 2-4 Retire the old run after reconciling prior effects. A manual check does not repair an old trail.
