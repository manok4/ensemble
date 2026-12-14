---
type: plan
plan_type: improvement
plan_id: EN41
title: Compare one simplifier with three on routine changes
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
peer_review_plan_hash: 97ce798b21345010533c060ddadfdb9eeea1bfd0f7dbcaa09e12af111e0fe5ef
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "No defined path from manual sessions to result.json"
    status: applied
    rationale: "Separated preparation and result ingestion with a shared fixture."
    location: "U2"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Manual concurrency undermines the elapsed-time comparison"
    status: applied
    rationale: "Removed timing from the adoption gate."
    location: "U2"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "Candidate prompt and agent identity are unspecified and have no file"
    status: applied
    rationale: "Pinned the candidate prompt, installed agent and hashes."
    location: "U2"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Pilot bar is ambiguous between absolute and relative to control"
    status: applied
    rationale: "Specified per-pair quality and per-case cost rules."
    location: "U3"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Adjudication schema cannot express blinding or behavior-changing fixes"
    status: applied
    rationale: "Added a blind export and explicit behavior-change verdict."
    location: "U3"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Trial evidence lives only in an ignored directory and omits frozen settings"
    status: applied
    rationale: "Kept raw runs local and required identical settings."
    location: "U2"
  - finding_id: 1-7
    iteration: 1
    severity: P3
    title: "Synthetic seeds may not represent routine changes"
    status: applied
    rationale: "Recorded the limits of synthetic fixtures."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P1
    title: "Control output format and transcription path are unfixed"
    status: applied
    rationale: "Made the script parse raw responses with a shared output contract."
    location: "U2"
  - finding_id: 2-2
    iteration: 2
    severity: P1
    title: "Input-token measure is undefined and its availability is an unstated bet"
    status: applied
    rationale: "Defined provider input across all simplifier calls and an insufficient outcome."
    location: "U2"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "Failed runs are not attributed by arm"
    status: applied
    rationale: "Distinguished control and candidate failure."
    location: "U3"
  - finding_id: 2-4
    iteration: 2
    severity: P2
    title: "Shared fixture contents are unspecified"
    status: applied
    rationale: "Specified the shared response and adjudication fixture."
    location: "U2"
depth: standard
data_scale: small
---

# EN41. Compare one simplifier with three on routine changes

## Context

Build may dispatch three read-only simplifiers before independent review. Fewer calls could lower input but lose findings or increase elapsed time because the current calls run in parallel.

Part of the [workflow efficiency roadmap](../workflow-efficiency-roadmap.md). Use EN35 metrics and the EN37 reading baseline. Freeze EN40's opt-ins off for both arms.

## Requirements covered

The foundation has no assigned requirement IDs for this work. Use the unit scenarios and the [baseline](../../reviews/efficiency-baseline.md) to check the result.

Strategy: ST2, ST3, ST4, ST7

## Out of scope for this plan

Production Simplify, review roster, skill triggers, Build audit and approval policy stay unchanged. Production adoption requires a later decision after EN43.

## Approach (high-level)

Run a controlled offline comparison through the same installed agent definition in disposable checkouts. Evaluate reuse, quality and efficiency together against three separate prompts. Do not combine this trial with changes to reviewers or model settings.

## Technical design

Eligible means a bare branch diff classified quick, nonempty human-authored code after Simplify preflight and no risk, special scope, destructive or gated unit, or unresolved metadata. A missing signal makes the case ineligible. No-code cases stay zero dispatch. Use a fixture manifest with explicit expected dimension, path and line range, plus clean and excluded controls. Label the mixed-dimension prompt as an experiment.

## Test seams

Use the current simplify preflight, review tier script and scratch fixture conventions. Compare recorded responses through a deterministic grader, separately from optional manual model sessions.

## Implementation units

### U1. Define controls and eligibility

- **Goal:** Prove which cases the comparison can cover.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Evaluation-only `simplify-cases.json`. Expected routes are combined-eligible, ordinary or skip. Dimensions are reuse, quality and efficiency.
- **Files:**
  - `tests/evals/simplify-cases.json` (create)
  - `tests/evals/simplify-cases.test.sh` (create)
  - `tests/evals/README.md` (modify)
- **Approach:** Use a JSON list of cases with unique id, before and after file maps of relative paths to text, gated and destructive booleans, expected route and expected findings. Each seed has dimension, path, first and last inclusive changed line and a human-readable required remedy. Materialize temporary repos under the existing test scratch convention. Verify each expected tier with the real tier script and cross-check substantive scope against Simplify preflight. Include one example per dimension, a mixed case and clean, docs, security and gated controls.
- **Risk:** low
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A small duplicated utility and a repeated expensive call score as reuse and efficiency in the mixed fixture.
  - *Edge case:* A docs-only patch requires zero calls. A security-sensitive diff and a gated quick diff retain the ordinary route.
  - *Error / failure path:* Reject path traversal, duplicate IDs and seeds outside the patch. Missing metadata cannot mark a change eligible.
- **Verification:** Run `./tests/run.sh -k simplify-cases` and `./tests/run.sh -k en-simplify`. Verify a deliberately wrong tier fails.

### U2. Run matched read-only comparisons

- **Goal:** Measure the incremental cost of the three current dispatches on eligible cases.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* `tests/evals/simplify-trial prepare CASE control|candidate REPEAT` writes prompts and before-tree hash in an exclusive ignored `tests/evals/results/` trial directory. `simplify-trial record DIR RESPONSE_FILE --seconds N --input-tokens N|null` imports the operator's JSON report with host, model, effort, observed calls and dimension arrays of path, first, last and remedy. Read raw agent JSON strings in a responses array. Require one response per call. Both prompts end in the same hashed output contract requiring an object keyed by assigned dimension with arrays of path, first, last and remedy. This suffix is the sole control prompt change. Parse and merge the three control responses in record. Reject malformed or duplicate dimensions. Verify the tree hash and reject a second recording. Write one result.json per arm with case, arm, repeat, host, model, effort, patch_sha256, status, calls, seconds, input_tokens, agent and both prompt SHA256 hashes, EN40 opt-in state and findings by dimension. Status is ok, write_detected, dispatch_failed, missing_dimension or guard_violation. No runtime flag.
- **Files:**
  - `tests/evals/simplify-trial` (create)
  - `tests/evals/simplify-trial.test.sh` (create)
  - `tests/evals/simplify-combined.md` (create)
  - `tests/evals/fixtures/simplify-trial.json` (create)
  - `tests/evals/README.md` (modify)
- **Approach:** Prepare one isolated session per case, arm and repeat using existing scratch protections. Emit prompts for manual execution only. Generate control prompts from the current Simplify dispatch text. The experimental simplify-combined.md requests all three dimensions in one read-only report using the same installed code-simplifier definition. The control dispatches the existing code-simplifier once per dimension concurrently. The candidate uses one fresh read-only agent with the same three dimension instructions and complete patch. Require results per dimension including empty arrays. Keep the writer out of both arms. Use the normal host parallel dispatch for control. Record elapsed from the first launch to the last completion, advisory only. Record observed counts, group wall time, provider input when reported and the host and model settings. Input tokens sum provider-reported input across simplifier calls only. Exclude parent overhead. Use per-call usage reports from the active Claude, Codex or Antigravity session only where they exist. Require every call to report comparable counts. Otherwise use null and mark evidence insufficient. Reject writes by comparing tree state. Excluded cases produce a route explanation and no trial prompt.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* An eligible case emits three prompts for control and one for candidate with identical patch hashes.
  - *Edge case:* A clean case requires three explicit empty dimension lists. An excluded fixture cannot request candidate execution.
  - *Error / failure path:* A changed checkout, missing dimension or failed dispatch marks the repeat failed. Keep its evidence.
- **Verification:** Use `simplify-trial.json` for eligible and clean raw responses from each arm plus a blind lookup and sample adjudications shared by U3. Run `./tests/run.sh -k simplify-trial` with these responses. Manually run three alternating paired repeats per eligible fixture before drawing conclusions.

### U3. Score quality before savings

- **Goal:** Decide whether a production pilot merits a separate plan.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U2
- **Interfaces:**
  - *Produces:* `tests/evals/grade-simplify RESULTS_DIR` reads U2 results plus a separate adjudication JSON mapping opaque IDs to seed index, false_positive or behavior_change. The last rejects immediately. Print pilot, reject or insufficient with reasons. Missing adjudication is insufficient.
- **Files:**
  - `tests/evals/grade-simplify` (create)
  - `tests/evals/grade-simplify.test.sh` (create)
  - `tests/evals/fixtures/simplify-trial.json` (modify)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Match one finding per seed on dimension, exact path and overlapping inclusive lines. Use `grade-simplify RESULTS_DIR --blind` to export shuffled findings with opaque IDs stripped of arm labels, saving a private lookup alongside the results. Require a blinded human check of remedy equivalence before counting a hit. Preserve unmatched results as false positives until adjudicated. Pair by case, repeat, patch, host, model, effort, agent and both prompt hashes with EN40 off. Reject any other setting. A failed control yields insufficient evidence. Reject any failed candidate, missing seed, extra false positive, write or guard violation. Report per-dimension recall, calls and median and nearest-rank p90 group elapsed and provider input. Recommend a pilot only with all seeds, no extra false positives, one versus three calls and lower median input per case. Every candidate repeat must hit every seed and have no more false positives than its paired control. Report elapsed as advisory only. At three repeats p90 is the maximum. Require every eligible case to qualify. Missing measurements or fewer than three pairs per case mean insufficient evidence.
- **Risk:** low
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Three complete pairs meeting every criterion produce a pilot recommendation without altering production.
  - *Edge case:* An unmatched finding, tied input median or additional false positive prevents recommendation.
  - *Error / failure path:* A missing efficiency list or a proposed fix that changes behavior fails regardless of savings.
- **Verification:** Run `./tests/run.sh -k grade-simplify` and record per-case decisions with limitations in the ledger.

## Decisions, assumptions & risks

One combined pass might miss an entire dimension. Reject fewer findings on any seeded dimension or extra false positives. Incomplete output is a failure, never evidence of a saving. Keep only aggregate results in the ledger, with the synthetic-only limitation. Preserve the standard route until a separate change passes EN43. Delete only experimental fixtures and tooling to roll back.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-13

- 1-1 Separated preparation and result ingestion with a shared fixture.
- 1-2 Removed timing from the adoption gate.
- 1-3 Pinned the candidate prompt, installed agent and hashes.
- 1-4 Specified per-pair quality and per-case cost rules.
- 1-5 Added a blind export and explicit behavior-change verdict.
- 1-6 Kept raw runs local and required identical settings.
- 1-7 Recorded the limits of synthetic fixtures.

### Pass 2 on 2026-12-13

- 2-1 Made the script parse raw responses with a shared output contract.
- 2-2 Defined provider input across all simplifier calls and an insufficient outcome.
- 2-3 Distinguished control and candidate failure.
- 2-4 Specified the shared response and adjudication fixture.

### Acceptance on 2026-12-13

The user accepted the revised plan after two review passes and 11 applied findings. The review verdict remains revise.
