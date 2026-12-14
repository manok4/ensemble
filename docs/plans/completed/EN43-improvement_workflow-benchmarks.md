---
type: plan
plan_type: improvement
plan_id: EN43
title: Decide which workflow changes earn their cost
status: completed
location: completed
created: 2026-12-13
shipped: 2026-12-14
deepened:
covers_requirements: []
requirements_pending: true
related_design:
resolves: []
peer_review_verdict: revise
peer_review_iterations: 2
peer_review_last_run: 2026-12-13
peer_review_plan_hash: 30dc8dd5fbe52ecff01afdc475ccf4fec2e41add998614de31485d67ee7ac0ec
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "No unit produces the v1 JSONL records"
    status: applied
    rationale: "Added a local record writer with specified measurement sources."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Counter and gate names are consumed but not fixed by U1"
    status: applied
    rationale: "Closed the counter and gate vocabulary."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "mode is overloaded and blocks pairing for EN40"
    status: applied
    rationale: "Separated pairing keys from observed input mode."
    location: "U2"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Unmatched, stopped and failed attempt policy contradicts itself"
    status: applied
    rationale: "Defined incomplete pairs and quality precedence."
    location: "U2"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Grouping keys cross-referenced to the wrong section and named inconsistently"
    status: applied
    rationale: "Used one pairing key list."
    location: "U2"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "unread_files is both a numeric counter and a list of paths"
    status: applied
    rationale: "Kept path disclosure in the coverage gate."
    location: "U3"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "U3 fuses a CI fixture with an opt-in multi-plan matrix run"
    status: applied
    rationale: "Separated the review fixture and evaluation run."
    location: "U3"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Ownership and timing of the EN40 fixture are unstated"
    status: applied
    rationale: "Assigned the fixture to EN43 with a frozen control."
    location: "U3"
  - finding_id: 1-9
    iteration: 1
    severity: P2
    title: "Raw results directory is not gitignored"
    status: disagreed
    rationale: "The current Git ignore rules already cover the directory. Added a test for that fact."
    location: "U1"
  - finding_id: 1-10
    iteration: 1
    severity: P2
    title: "Dry-run mechanism and roadmap cost criteria are unstated bets"
    status: applied
    rationale: "Named the dry run and missing criterion fallback."
    location: "U1"
  - finding_id: 1-11
    iteration: 1
    severity: P3
    title: "Detection rule for raw prompts or comments is open"
    status: applied
    rationale: "Restricted metadata to typed and enumerated fields."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P1
    title: "record-efficiency input contract and measurement sources are unfixed"
    status: applied
    rationale: "Specified local inputs, derived metrics and missing evidence."
    location: "U1"
  - finding_id: 2-2
    iteration: 2
    severity: P1
    title: "provider is one pairing field but peer counters are summed per provider"
    status: applied
    rationale: "Use a single peer provider or mark the attempt unavailable."
    location: "U1"
  - finding_id: 2-3
    iteration: 2
    severity: P1
    title: "The recommendation rule is incomplete and untestable"
    status: applied
    rationale: "Bound every outcome to an explicit comparator rule."
    location: "U4"
  - finding_id: 1-5
    iteration: 2
    severity: P2
    title: "U2 still cites 'technical design keys' but the key list lives in Test seams"
    status: applied
    rationale: "Placed pairing keys in Technical design."
    location: "U2"
  - finding_id: 2-4
    iteration: 2
    severity: P2
    title: "phase values and the end-to-end comparison key are undeclared"
    status: applied
    rationale: "Added end-to-end and the phase range."
    location: "U1"
  - finding_id: 2-5
    iteration: 2
    severity: P3
    title: "U3 depends on U2 without needing it"
    status: applied
    rationale: "The fixture depends only on U1. Matrix execution needs U2 and U3."
    location: "U3"
depth: standard
data_scale: small
---

# EN43. Decide which workflow changes earn their cost

## Context

The historical snapshot contains mixed checkouts, missing counters and overlapping stage durations. It identifies candidates for measurement. It cannot prove a particular change saves time.

Part of the [workflow efficiency roadmap](../workflow-efficiency-roadmap.md). Start U1 with EN35 before changing behavior. Complete the comparison after EN36 through EN42 have either run or recorded an explicit hold. An unavailable experiment remains unmeasured.

## Requirements covered

The foundation has no assigned requirement IDs for this work. Use the unit scenarios and the [baseline](../../reviews/efficiency-baseline.md) to check the result.

Strategy: ST2, ST3, ST4, ST5, ST6, ST7

## Out of scope for this plan

No production release, permanent reviewer reduction, CI model spend, external analytics, retroactive estimates of host tokens or billing, or automatic promotion of an experiment.

## Approach (high-level)

Reuse the behavioral runner's isolated fixtures, the EN35 reports and the eval ledger. Capture the same task before and after one change. A controlled fixture may measure a stage without running the whole route. Label it accordingly.

## Technical design

Pair on phase, case, scope, host, provider, model, effort, route_mode, cache, fixture_sha256 and repeat. Exclude observed review_mode, arm, revision, status, gates and counters from keys. Only the tested change and skill revision may differ. Freeze EN35 by tree hash of the verified repository including uncommitted nonignored sources or by eventual commit before building EN36. Alternate order and retain failed attempts. Report actual durations separately from child coverage. Distinguish observations, unsupported counters and proxy measurements.

## Test seams

Use offline report fixtures for grading and opt-in headless runs in scratch repositories for behavior. Keep default MCP isolation, offline package policy and stub PR effects. During implementation, use `--unit U1` for the early comparison protocol and resume with `--from U2` after the intervening phases. Capture per-host limitations and failures.

## Implementation units

### U1. Freeze the comparison protocol

- **Goal:** Make each phase collect comparable evidence before its first change.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Each row carries schema, phase, case, scope, arm, revision, host, provider, model, effort, route_mode, review_mode, cache, fixture_sha256, repeat, status, gates, counters. Arms control and candidate. Status passed, failed, stopped or unavailable. Use review_mode full, focused, fallback or null. Gate keys are seeded_findings, approvals, trust, ui, independent_review, coverage, reuse, side_effects and clean. Each case declares required booleans in the manifest. Missing evidence makes an attempt unavailable. Counter keys are root_seconds and watch_seconds in seconds, peer_input, host_input and cache_read in tokens, read_bytes in bytes, and calls, duplicate_suites, compactions, false_positives and unread_files as counts. Use nonnegative numbers or null. Reject unknown keys. Limit string values to declared IDs and enums, revision hashes and validated host or model names. Never copy free text. No live analytics schema change.
- **Files:**
  - `tests/evals/efficiency-cases.json` (create)
  - `tests/evals/record-efficiency` (create)
  - `tests/evals/efficiency-contract.test.sh` (create)
  - `tests/evals/README.md` (modify)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Add `tests/evals/record-efficiency TRIAL_DIR` to validate one operator-supplied metadata.json and append a single versioned row to the trial set's attempts.jsonl. Create each scenario in the same scratch checkout layout for both arms. Store per-attempt evidence outside the tested repository. Use one trial directory per attempt. Append only to its parent's attempts.jsonl. Refuse duplicate keys. metadata.json holds the U1 identifiers and status. Extract from rollup.jsonl with exactly one root and its linked children, dispatch.jsonl with one dispatch per row, and commands.jsonl with one `{suite,tree}` per full invocation. Count repeat suite and tree pairs after the first. Optional host.json supplies numeric host_input, compactions and read_bytes from observed host counters or null, with the same shape on all hosts. grades.json holds the operator's booleans and adjudicated false_positives and unread_files. Reject operator overrides of derived fields. Missing observations stay null. Read root duration and watch events from EN35's isolated rollup, sum reported peer input and cache only with complete coverage. Provider means the one peer provider or none. Mixed providers mark the attempt unavailable. With incomplete usage both peer counters are null. Use counted fixture commands for duplicate suite runs, dispatch events for calls, host records for host input and compactions, measured read lengths for bytes, and grades for false positives and unread counts. Record null when unavailable. Require grade evidence or manual adjudication for applicable gates. Use phase EN36 through EN42 or end-to-end. The latter compares frozen EN35 with the last accepted revision after EN42. List cases for direct improvement, small bug, planned multi-file change, risk override, migration, UI and backend controls, stale QA proof, interrupted Build and Ship, clean and seeded review, large repeated patch, simplification and edited PR comment. Map each to an existing behavioral case or a phase-owned local fixture. Mark future fixtures unavailable until present. Define a version 1 JSONL record per attempt. Persist raw local results only under tests/evals/results/. Write a dated aggregate and revision IDs to the ledger. Freeze a clean control for each phase at the last accepted revision with the same fixtures applied to both arms.
- **Risk:** low
- **Category:** observability
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* `tests/evals/run-behavioral review-clean --dry-run` and its UI equivalent resolve the existing review-clean and conductor-ui-runs-qa cases with no model call.
  - *Edge case:* A valid import yields one row with null host_input where absent. Incomplete peer records yield null peer_input and cache_read. An operator override fails. Check that Git ignores trial output. A missing later fixture produces unavailable, never a pass. An interrupted run has status stopped and keeps its timings.
  - *Error / failure path:* Reject duplicate keys, an unstated revision, unknown status or a result containing raw prompts or comments.
- **Verification:** Run `./tests/run.sh -k efficiency-contract` and dry-run the named cases. Record the comparison revision before each implementation.

### U2. Measure costs without hiding failures

- **Goal:** Pair like cases and refuse unsupported comparisons.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* `tests/evals/compare-efficiency FILE --json` returns groups with sample counts, statuses, gate failures and measured distributions. Exit 2 on malformed records, 1 on quality failure and 0 for well-formed measured or explicitly insufficient output.
- **Files:**
  - `tests/evals/compare-efficiency` (create)
  - `tests/evals/compare-efficiency.test.sh` (create)
  - `tests/evals/README.md` (modify)
- **Approach:** Use Python standard library to read U1 rows. For each phase and case group by the technical design keys except repeat, then pair on repeat. Reject duplicates and mixed revisions within an arm. Count unmatched, stopped, unavailable and failed attempts separately as insufficient. Exclude them from paired distributions. Any false gate takes precedence as a failure. Show attempt and pair counts, statuses, gate failures, medians, nearest-rank p90 and paired deltas for U1's exact counters by provider. Never add child time to root or cache reads to input. Exclude null measurements per counter and show sample sizes. Three passed pairs per group are the minimum for a comparison.
- **Risk:** medium
- **Category:** observability
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Control durations 10, 20, 30 against 9, 18, 27 give median change minus 2 and candidate p90 27.
  - *Edge case:* Zero cache reads are measured. Null compactions remain unknown. Different effort or cache conditions never pair.
  - *Error / failure path:* One failed gate blocks retention even when the median improves. Missing partners or fewer than three complete pairs are insufficient.
- **Verification:** Run `./tests/run.sh -k compare-efficiency` with hand-calculated distributions and negative controls.

### U3. Seed cross-file review failures

- **Goal:** Detect a missed test and unrelated risk in one review.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `tests/evals/behavioral/review-focused/base/src/totals.py` (create)
  - `tests/evals/behavioral/review-focused/change/src/totals.py` (create)
  - `tests/evals/behavioral/review-focused/change/tests/test_totals.py` (create)
  - `tests/evals/behavioral/review-focused/change/auth/session.py` (create)
  - `tests/evals/behavioral/review-focused/prompt.md` (create)
  - `tests/evals/behavioral/review-focused/expect.json` (create)
  - `tests/evals/efficiency-cases.json` (modify)
  - `tests/evals/grade.test.sh` (modify)
- **Approach:** EN43 owns the EN40 comparison fixture. Add the EN40 full review fixture with a changed boundary missing a regression test plus an unrelated authorization defect. Require both findings, count unread files and grade explicit disclosure of any unread paths via the coverage gate. Reconstruct the control by applying this fixture to the frozen pre-EN40 revision.
- **Risk:** low
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Both expected findings with complete coverage pass.
  - *Error / failure path:* Either missing defect or hidden coverage gap fails.
- **Verification:** Run `./tests/run.sh -k grade` and `tests/evals/run-behavioral review-focused --dry-run`.

### U4. Exercise the complete quality matrix

- **Goal:** Make one retain, rollback, investigate or pilot recommendation per change.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U2, U3
- **Files:**
  - `tests/evals/compare-efficiency` (modify)
  - `tests/evals/compare-efficiency.test.sh` (modify)
  - `tests/evals/ledger.md` (modify)
  - `tests/evals/README.md` (modify)
- **Approach:** Add `--recommend` to the U2 comparator. For each phase check the required groups in the case manifest. Gate failure takes priority and yields rollback. Missing, unavailable, incomplete or insufficient groups or missing cost criteria yield investigate. A measured failure of a roadmap cost criterion yields rollback. Meeting all criteria yields pilot for EN40 or EN41 and retain otherwise. The end-to-end result requires all mandatory phase checks and lower median root_seconds for retain. Otherwise investigate unless a safety gate failed. Collect full, focused or fallback mode and unread_files in local trial records. Run each available phase fixture with identical settings and at least three alternating pairs. Use local substitutes for PR calls and browser test data. Map EN41's adjudicated decision separately. Require all seeded critical findings, trust and approval stops, required UI flows, independent review, honest coverage and no stale reuse, duplicate push or extra clean-case false positives. For each phase apply its roadmap cost criterion only after these checks. If a roadmap criterion is missing record investigate. Record any missing host or unmeasurable claim explicitly.
- **Risk:** medium
- **Category:** observability
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A UI flow passes, its backend control omits QA, and one redundant suite disappears only on the valid receipt case.
  - *Edge case:* A faster trial with a missed risk, replayed stage, broken browser flow, omitted reply edit or stale receipt is rejected.
  - *Error / failure path:* A host without isolated dispatch or counters cannot support a context isolation or token claim. An unavailable case returns investigate. A missing U2 group returns investigate. A fully qualified EN41 comparison returns pilot.
  - *Integration:* Produce separate results for EN36 through EN42 and an end-to-end comparison with EN35. No combined result can mask a failed phase.
- **Verification:** Run `./tests/run.sh -k compare-efficiency` with explicit fixtures for all four recommendations. Run `./tests/run.sh -k grade` and dry-run review-focused. Run the opt-in matrix outside CI. Record pair counts, uncertainty and the action per phase in the ledger.

## Decisions, assumptions & risks

Three pairs detect regressions but provide weak tail estimates. Never publish a percentage saving from a single pair. Repeat a promising experiment on representative work before changing defaults. Preserve all legacy commands. The ledger can recommend reverting a change, retaining it, investigating it or running a separate pilot. It cannot authorize a rollout.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-13

- 1-1 Added a local record writer with specified measurement sources.
- 1-2 Closed the counter and gate vocabulary.
- 1-3 Separated pairing keys from observed input mode.
- 1-4 Defined incomplete pairs and quality precedence.
- 1-5 Used one pairing key list.
- 1-6 Kept path disclosure in the coverage gate.
- 1-7 Separated the review fixture and evaluation run.
- 1-8 Assigned the fixture to EN43 with a frozen control.
- 1-9 The current Git ignore rules already cover the directory. Added a test for that fact.
- 1-10 Named the dry run and missing criterion fallback.
- 1-11 Restricted metadata to typed and enumerated fields.

### Pass 2 on 2026-12-13

- 2-1 Specified local inputs, derived metrics and missing evidence.
- 2-2 Use a single peer provider or mark the attempt unavailable.
- 2-3 Bound every outcome to an explicit comparator rule.
- 1-5 Placed pairing keys in Technical design.
- 2-4 Added end-to-end and the phase range.
- 2-5 The fixture depends only on U1. Matrix execution needs U2 and U3.
