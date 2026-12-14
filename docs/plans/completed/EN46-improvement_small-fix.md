---
type: plan
plan_type: improvement
plan_id: EN46
title: Reduce reading on the small fix path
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
peer_review_iterations: 1
peer_review_last_run: 2026-12-14
peer_review_plan_hash: 79689754043d58fd5633db7a2a7f17b8bda1d001183b0c0832c4edf1ab77145f
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P2
    title: "Baseline byte capture has no owning unit and lands after U1 edits"
    status: applied
    rationale: "U1 captures the baseline first. U2 appends both measurements to the ledger."
    location: "Test seams"
  - finding_id: 1-2
    iteration: 1
    severity: P2
    title: "U2 verification misses the new file and tests that grep moved clauses"
    status: applied
    rationale: "Search for existing assertions, include the staged policy and run the full suite."
    location: "U2"
  - finding_id: 1-3
    iteration: 1
    severity: P2
    title: "Child attribution guarantee has no failure scenario"
    status: applied
    rationale: "Pin the child attribution instruction as well as both lifecycle commands."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P3
    title: "Fail-closed default when the override reference is unread is implied, not pinned"
    status: applied
    rationale: "Require the inline stop when the policy is unavailable."
    location: "U2"
  - finding_id: 1-5
    iteration: 1
    severity: P3
    title: "Metrics reference named inconsistently"
    status: applied
    rationale: "Only the edge to the named metrics reference changes. Leave all copies intact."
    location: "U1"
depth: standard
data_scale: small
---

# EN46. Reduce reading on the small fix path

## Context

The EN43 small bug comparison rose from 94 to 103 seconds. That sample does not identify a cause. The declared Fix path includes the entire telemetry reference even though Fix records no custom events. Every invocation also loads override instructions that apply only on risk or an existing trailer.

## Requirements covered

Use the scenarios below pending a foundation allocation.

Strategy: ST2, ST3, ST4, ST6, ST7

## Out of scope for this plan

Changing routing, risk thresholds, receipt rules, review depth, nested skills, hosted model settings or claiming a measured speedup.

## Approach (high-level)

Keep required actions in the entry point. Load the two detailed references only when needed. Measure bytes using the same thirteen routes before and after. Keep the previous ledger as historical evidence.

## Technical design

Preflight still starts metrics and every terminal path still finishes. Cite the shared reference only for diagnosis or schema inspection. Keep the risk stop and a branch trailer check in the entry point. Load the override reference before considering any exception, including after edits or review and on resume. A trailer adds costs without granting permission. A caller cannot consent. Keep the review, receipt and Ship checks inline. Represent the conditional reads in route-reads.json using the existing conditional_edges schema. Do not delete stages or exclude nested skill reads. The edited reroute hits a risk after changes, so it reads the policy. The clean reroute takes a non-risk planning condition before the risk signal read. Successful and resumed controls have no override or trailer. Keep logging, full review and the no-merge rule on every trailer path, including an early commit or a resume directly at the receipt gate. The new policy file can refer to plan-or-fix.md, already included on every Fix path.

## Test seams

The lifecycle and Fix contract tests pin the commands and D142 rules. The byte counter validates declared reads against the checkout's pointers. Run tests/evals/route-bytes --json before editing and on the final tree, compare totals and the en-fix contribution, and record exactly what changed.

## Implementation units

### U1. Keep routine metrics instructions inline

- **Goal:** Skip the detailed schema during normal Fix operation.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Files:**
  - `skills/en-fix/SKILL.md` (modify)
  - `tests/evals/route-reads.json` (modify)
  - `tests/evals/route-bytes.test.sh` (modify)
  - `tests/lint/en-fix.test.sh` (modify)
- **Approach:** First run tests/evals/route-bytes --json on the unedited checkout and retain route totals and Fix contributions. Specify the diagnostic trigger for skills/en-fix/references/run-metrics.md and retain all three lifecycle guarantees, start, child attribution and terminal close. Mark only the en-fix metrics reference conditional in all four Fix routes. Keep shared copies untouched.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* fix-success saves the reference read and still includes debug, review and ship.
  - *Edge case:* clean-reroute, edited-reroute and resumed-fix still carry their existing nested stages.
  - *Error / failure path:* An unconditional schema read, missing ledger start, missing child attribution or missing finish fails the tests.
- **Verification:** Run ./tests/run.sh -k 'route-bytes\|skill-run-lifecycle\|en-fix.test' and tests/evals/route-bytes --json.

### U2. Read override instructions at the risk boundary

- **Goal:** Keep ordinary fixes short without changing who can authorize risk or the checks required for it.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `skills/en-fix/SKILL.md` (modify)
  - `+skills/en-fix/references/risk-override.md` (create)
  - `tests/lint/en-fix.test.sh` (modify)
  - `tests/evals/route-reads.json` (modify)
  - `tests/evals/route-bytes.test.sh` (modify)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Search all tests for moved clauses first. Move the detailed policy, retain the stop and trailer detection, and update every pointer. Keep the branch check reachable from review and receipt even on resume. Move existing assertions to the new source and test the triggers. Pin the inline stop when the reference cannot be read. Append baseline and final byte totals and measurement limits to the ledger. Leave the required git log check inline in the entry point. Make it clear that discovering a trailer later still requires full review. Verify tests/evals/route-bytes.test.sh retains its nested stage checks.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A normal fix skips both references. A direct, explicit risk override still needs the trailer, cross review, full receipt and no automatic merge.
  - *Edge case:* A branch trailer forces all costs even on a resumed or orchestrated run. An orchestrated caller never authorizes an exception. Model the clean and edited reroute cases consistently with their risk signals.
  - *Error / failure path:* Unclear consent, a different risk after editing or during review, and unrelated planning conditions still stop. Every original D142 assertion stays enforced.
- **Verification:** Run ./tests/run.sh -k 'en-fix.test\|route-bytes\|skill-run-lifecycle', tests/evals/route-bytes --json and git diff --cached --name-only | xargs ./tests/select-for.sh after staging the new file. Run ./tests/run.sh before commit.

## Decisions, assumptions & risks

Modeled reads can differ from what a model actually requests. Count any additional read on unusual routes, report increases and keep runtime claims separate. Both units edit the entry point, manifest and tests, so land them in order.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 U1 captures the baseline first. U2 appends both measurements to the ledger.
- 1-2 Search for existing assertions, include the staged policy and run the full suite.
- 1-3 Pin the child attribution instruction as well as both lifecycle commands.
- 1-4 Require the inline stop when the policy is unavailable.
- 1-5 Only the edge to the named metrics reference changes. Leave all copies intact.
