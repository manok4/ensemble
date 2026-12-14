---
type: plan
plan_type: improvement
plan_id: EN53
title: Exercise backend browser impact with a live application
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
peer_review_plan_hash: 3e89615fcbcebf699b2119849d359fee013f1415b470b5d18eaaddbea058e5fd
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "Test scenarios miss most stated behaviours and lack concrete outcomes"
    status: applied
    rationale: "Specify outcomes for every record, including negative controls."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "EN52 helper contract consumed but never named"
    status: applied
    rationale: "Use the bundled EN52 CLI and ledger keys."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "No source for the repaired backend in the scripted exercise"
    status: applied
    rationale: "Make the runner apply a single exact calculation replacement in a scratch copy."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P1
    title: "Opt-in mechanism and CI boundary left to the implementer"
    status: applied
    rationale: "Only direct invocation launches Chrome. Keep CI hermetic."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "One unit fuses four separable concerns"
    status: disagreed
    rationale: "The live comparison and its documentation are reproducible only with this version of the fixture."
    location: "U1"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "DOM capture method after an async fetch is unspecified"
    status: applied
    rationale: "Use headless DOM capture and wait for a rendered result."
    location: "U1"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "'Isolated logging skips QA' case has no fixture or definition"
    status: applied
    rationale: "Change only a diagnostic logger in the control."
    location: "U1"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Unstated environment assumptions"
    status: applied
    rationale: "Document Python, headless Chrome and source isolation."
    location: "U1"
  - finding_id: 1-9
    iteration: 1
    severity: P3
    title: "Risk medium looks high for a test-only, opt-in change"
    status: applied
    rationale: "Keep medium risk for temporary subprocesses and cleanup."
    location: "U1"
  - finding_id: 1-1
    iteration: 2
    severity: P1
    title: "Test scenarios section unchanged; the CI-run hermetic test has no scenarios"
    status: applied
    rationale: "Test the fixture and grading rules offline."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "EN52 dependency stated in prose but Dependencies says none, and the CLI contract is assumed"
    status: applied
    rationale: "EN52 provides all CLI commands. Cross-plan order is stated separately from unit IDs."
    location: "U1"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Fix behavioral prompt referenced but no file creates it"
    status: applied
    rationale: "Document the equivalent Fix invocation on the same base in README."
    location: "U1"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "Chrome discovery and missing-browser exit policy left open"
    status: applied
    rationale: "Allow CHROME, the macOS app or PATH and exit nonzero when missing."
    location: "U1"
  - finding_id: 2-4
    iteration: 2
    severity: P3
    title: "Timeouts for server, Chrome and the overall run unspecified"
    status: applied
    rationale: "Use a five-second browser budget and a thirty-second process timeout."
    location: "U1"
depth: standard
data_scale: small
---

# EN53. Exercise backend browser impact with a live application

## Context

The existing cart fixture changes a client hook. We need evidence for a backend-only change with an unchanged response shape and a negative control.

## Requirements covered

Requirements pending. Preserve targeted browser coverage under D61 and the distinction between Fix and planned work under D143.

## Out of scope for this plan

No production systems, paid model calls in CI or performance claims based on a scripted run.

## Approach (high-level)

Add an opt-in local exercise with a small real HTTP server, a browser rendering data and an isolated Git repository. Keep a separate behavioural case for live Conductor evaluation.

## Technical design

The HTTP fixture exercises one defect through a real browser. The offline suite checks the fixture separately so a missing browser cannot count as live coverage.

## Test seams

Run the opt-in Chrome exercise and the offline fixture checks and report the scope of each result. Use the existing local runner with isolated analytics. Keep real browser work outside CI.

## Implementation units

### U1. Exercise backend browser impact with a live application

- **Goal:** Exercise backend browser impact with a live application.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Add an opt-in local exercise with a small real HTTP server, a browser rendering data and an isolated Git repository. Keep a separate behavioural case for live Conductor evaluation.
- **Files:**
  - `+tests/evals/browser-impact` (create)
  - `+tests/evals/browser-impact.test.sh` (create)
  - `+tests/evals/behavioral/conductor-backend-browser/prompt.md` (create)
  - `+tests/evals/behavioral/conductor-backend-browser/expect.json` (create)
  - `+tests/evals/behavioral/conductor-backend-browser/base/server.py` (create)
  - `+tests/evals/behavioral/conductor-backend-browser/base/index.html` (create)
  - `+tests/evals/behavioral/conductor-backend-browser/base/AGENTS.md` (create)
  - `+tests/evals/behavioral/conductor-backend-browser/base/docs/plans/active/EN01-cart.md` (create)
  - `tests/evals/README.md` (modify)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Use Python 3 standard library, a random loopback port and headless Chrome with a disposable profile. Serve a real page that fetches a calculated amount. Observe a wrong total of 8 before and 13 after changing only backend quantity logic. Verify the browser DOM on two loads and pass actual observations to the EN52 helper through its ledger and page contract. Exercise both planned and Fix-style records. Confirm missing evidence blocks, a fresh retry works and isolated logging skips QA. Keep full model-driven Conductor and Fix prompts separate with no external push or live data. Add a hermetic test for fixture and grader integrity. Document commands and measured results separately from model-driven coverage. Clean up on error and never require Chrome in CI.
  The Python 3 runner is opt-in by direct execution only. The test script uses Python without a browser. In a temporary Git copy replace exactly one price sum with a price times quantity sum, assert a single match. Use current headless Chrome --dump-dom with a virtual time budget and fail on missing total. For plan and Fix call skills/en-qa/scripts/ensemble-browser-check record, begin, pass --page and verify with --base pointing at the original commit. Write run_id and flows with B1 and B2, expected, observed and outcome Pass only for the corrected 13 on each load. Refuse verify after begin without evidence, then accept after a fresh retry. In a separate branch change only a diagnostic log message and verify empty required plus a nonblank reason without launching Chrome. Keep fixtures untouched and terminate child processes even on timeout. CI validates only offline inputs and grading rules.
  Document the Fix prompt against the same base in README. Resolve CHROME, then the macOS app, then PATH. Missing Chrome or a timeout fails the live command. Use a five-second virtual budget and a thirty-second hard timeout per launch.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Both browser loads display 13 from the repaired backend. An internal logger skips with a reason.
  - *Error path:* The original value of 8 fails the expected result. Missing browser or evidence cannot be reported as a successful live run.
  - *Integration:* Offline validation checks exactly one editable expression, the two expected totals, scenario IDs and the grader requiring actual observations.
  - *Integration:* In the live run verify fails without evidence and passes after fresh B1 and B2 observations. The isolated logger verifies with zero flows.
- **Verification:** Run the opt-in Chrome exercise and the offline fixture checks and report the scope of each result. Run the complete suite on the integrated tree.

## Decisions, assumptions & risks

Build after EN52. Ship EN49 through EN53 together. A model must still identify consumers and judge actual behaviour. A local check can verify the evidence supplied, never infer all effects from filenames or guarantee the operator observed a screen.

## Tracked debt

None introduced.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 (P1, applied). Specify outcomes for every record, including negative controls.
- 1-2 (P1, applied). Use the bundled EN52 CLI and ledger keys.
- 1-3 (P1, applied). Make the runner apply a single exact calculation replacement in a scratch copy.
- 1-4 (P1, applied). Only direct invocation launches Chrome. Keep CI hermetic.
- 1-5 (P2, disagreed). The live comparison and its documentation are reproducible only with this version of the fixture.
- 1-6 (P2, applied). Use headless DOM capture and wait for a rendered result.
- 1-7 (P2, applied). Change only a diagnostic logger in the control.
- 1-8 (P2, applied). Document Python, headless Chrome and source isolation.
- 1-9 (P3, applied). Keep medium risk for temporary subprocesses and cleanup.

### Pass 2 on 2026-12-14

- 1-1 (P1, applied). Test the fixture and grading rules offline.
- 2-1 (P2, applied). EN52 provides all CLI commands. Cross-plan order is stated separately from unit IDs.
- 2-2 (P2, applied). Document the equivalent Fix invocation on the same base in README.
- 2-3 (P2, applied). Allow CHROME, the macOS app or PATH and exit nonzero when missing.
- 2-4 (P3, applied). Use a five-second browser budget and a thirty-second process timeout.

Mano accepted the revised plan on 2026-12-14 after two peer passes.
