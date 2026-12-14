---
type: plan
plan_type: improvement
plan_id: EN44
title: Reuse receipts for configured project checks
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
peer_review_iterations: 1
peer_review_last_run: 2026-12-14
peer_review_plan_hash: c82db357ecb8b6835e375bff84265fb78d92c29e55911c237cead54d0167a1a0
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P2
    title: "Which probes take --project-checks is not pinned"
    status: applied
    rationale: "Pinned both existing requests for each caller."
    location: "U2"
  - finding_id: 1-2
    iteration: 1
    severity: P2
    title: "Parser source and its sharing across five copies undecided"
    status: applied
    rationale: "Named the embedded parser and copy direction."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P2
    title: "Error-path scenarios lack expected outcomes"
    status: applied
    rationale: "Specified refusal reasons and near misses."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Narrowing Ship's second probe is a behavior change without a stated reason or scenario"
    status: applied
    rationale: "Confirmed the second probe already requires check-not-recorded."
    location: "Technical design"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Possible duplicated reference docs and helper usage docs missing from Files"
    status: applied
    rationale: "Confirmed both references are singletons and included helper usage."
    location: "U2"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Unstated bet that the receipt fingerprint covers AGENTS.md"
    status: applied
    rationale: "Added a fingerprint scenario for a changed tracked command."
    location: "Decisions, assumptions & risks"
  - finding_id: 1-7
    iteration: 1
    severity: P3
    title: "Projects whose map lives only in CLAUDE.md never benefit"
    status: applied
    rationale: "Limited command declarations to the shared project map."
    location: "Technical design"
depth: standard
data_scale: small
---

# EN44. Reuse receipts for configured project checks

## Context

EN43 Ship repeated lint and selected tests because the Build receipt correctly omitted typecheck. The project declares it unset. Review asks the same fixed question.

## Requirements covered

Use the scenarios below pending a foundation allocation. Strategy ST2, ST3, ST4, ST6, ST7.

## Out of scope for this plan

No change to the receipt schema, QA proofs, Fix gates, trust decisions, TTL, secret scans or diff checks.

## Approach (high-level)

Make the ordinary Review and Ship queries explicitly project aware. Keep existing literal requests strict. Record only checks that ran.

## Technical design

Opt in on the two existing complete requests only. Reuse the embedded qa_snapshot project_checks parser in the en-build helper, then copy the file byte for byte to its four siblings. Update its usage. Read the project map for lint and typecheck. Require both project bullets exactly once, with a single nonempty backticked value each. Read a regular root AGENTS.md that matches the Git index. Discard only an exact `<unset>` entry. An unreadable or ambiguous map leaves the full literal request intact. Keep the suite key even if both optional checks are unset. Retain the second targeted probe only after check-not-recorded.

## Test seams

Use scratch Git repositories and real check records. Test both the helper and the exact commands in the skill prompts. Keep byte parity.

## Implementation units

### U1. Resolve the two optional checks

- **Goal:** Allow an identical tree to reuse complete verification.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* `ensemble-verification-receipt verify --requires lint,typecheck,full_suite --project-checks [--json]` or the same request ending in targeted_tests. Invalid combinations including QA, red or arbitrary lists are usage errors. Existing exit codes, output and callers without the flag are unchanged.
- **Files:**
  - `skills/en-build/scripts/ensemble-verification-receipt` (modify)
  - `skills/en-fix/scripts/ensemble-verification-receipt` (modify)
  - `skills/en-qa/scripts/ensemble-verification-receipt` (modify)
  - `skills/en-review/scripts/ensemble-verification-receipt` (modify)
  - `skills/en-ship/scripts/ensemble-verification-receipt` (modify)
  - `+tests/verification-receipt/project-checks.test.sh` (create)
- **Approach:** Use one parser for the optional labels in all five copies. Leave QA test-name validation intact. Only change the optional requirements for these probes. Preserve fingerprint, dependency and base validation.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A receipt with lint and full suite passes when typecheck is explicitly unset.
  - *Edge case:* Both unset still requires full_suite or the requested targeted_tests. A literal request still requires both.
  - *Error / failure path:* Missing or duplicate labels, an untracked or symlinked map, a missing configured check, and a near miss like `<UNSET>` leave the absent check required and yield check-not-recorded. Changing the tracked typecheck from unset to configured yields fingerprint-mismatch. A configured typecheck still runs when lint is unset.
- **Verification:** Run `./tests/run.sh -k verification-receipt` and the parity checks.

### U2. Use the new probes at both boundaries

- **Goal:** Avoid redundant work without inventing passes.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `skills/en-ship/SKILL.md` (modify)
  - `skills/en-review/references/post-review-check.md` (modify)
  - `skills/en-ship/references/verification-receipt.md` (modify)
  - `tests/lint/en-review-receipt.test.sh` (modify)
  - `tests/lint/en-ship-preflight.test.sh` (modify)
- **Approach:** For both consumers append `--project-checks` to `verify --requires lint,typecheck,full_suite` and `verify --requires lint,typecheck,targeted_tests`. As today, only check-not-recorded triggers the second query, state when commands and corresponding writes apply, preserve reporting and mandatory preflight steps.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A full Build proof satisfies both consumers without another suite.
  - *Edge case:* A targeted Review proof can satisfy Ship on the second probe.
  - *Error / failure path:* On other failures the normal project checks still run. Skipped checks never get a pass record.
- **Verification:** Run the Ship and Review receipt lint tests and the complete suite.

## Decisions, assumptions & risks

Only AGENTS.md supplies project commands. CLAUDE.md may import that file but is not a second source of truth. The fingerprint covers the tracked map. An explicit unset is the sole exception. Do not infer absence from an unfamiliar map. A stricter fallback may cost a rerun. The optimization is local and reversible.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 Pinned both existing requests for each caller.
- 1-2 Named the embedded parser and copy direction.
- 1-3 Specified refusal reasons and near misses.
- 1-4 Confirmed the second probe already requires check-not-recorded.
- 1-5 Confirmed both references are singletons and included helper usage.
- 1-6 Added a fingerprint scenario for a changed tracked command.
- 1-7 Limited command declarations to the shared project map.
