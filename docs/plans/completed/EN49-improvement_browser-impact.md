---
type: plan
plan_type: improvement
plan_id: EN49
title: Assess browser impact through data consumers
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
peer_review_plan_hash: 950fcdbfcbb83e4491afc16cf9eb9308b157dd03abfaf3ec287681630ba9fae1
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "New detector copies are never wired into Plan, Build or Ship, and parity is not pinned"
    status: applied
    rationale: "Pin all seven paths in the detector test. EN50 wires Plan and Build and EN52 wires Ship in this same PR."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Per-behaviour scenario output has no fixed shape, but EN50 and EN52 consume it"
    status: applied
    rationale: "Use B numbers and one line with screen, inputs, action and independently expected value."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "Test scenarios lack expected outcomes and cannot be checked by the listed lint test"
    status: applied
    rationale: "Test the written rules and copy set here. Reserve execution for EN53."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P1
    title: "Block, bound and isolation-evidence policies are left to the implementer"
    status: applied
    rationale: "Follow changed values to the first visible outcome or proven isolation. Unresolved consumers stop automation before success."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Access changes are named in Context but not traced in the design"
    status: applied
    rationale: "Trace role changes to available actions."
    location: "U1"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "One unit fuses detector semantics, propagation to three skills, and doc alignment"
    status: disagreed
    rationale: "The shared contract, its copies and their tests must land together for parity."
    location: "U1"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "Unstated assumptions about current detector state"
    status: applied
    rationale: "The existing rules count displayed responses. Preserve them when adding indirect consumers."
    location: "U1"
  - finding_id: 1-8
    iteration: 1
    severity: P3
    title: "Hot-path cost of three new detector call sites is not justified"
    status: applied
    rationale: "Plan anticipates, Build reconciles and Ship reads a current decision before considering a new trace."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P1
    title: "Detector output shape is fixed only for needs_browser true; skip and unresolved carry no defined fields"
    status: applied
    rationale: "For isolation output needs_browser false with the consumer trace and reason. For unresolved reach output needs_browser true and name the missing consumer. Block unattended success until a concrete check exists."
    location: "U1"
  - finding_id: 1-3
    iteration: 2
    severity: P1
    title: "Disputing resolution: test scenarios still describe execution, not the lint assertions U1 now limits itself to"
    status: applied
    rationale: "Assert the exact seven files exist and pin their rules for displayed values, permissions, logging and unresolved reach."
    location: "U1"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Copy pinning may duplicate or bypass the tests/parity mechanism"
    status: applied
    rationale: "The auto-discovered reference parity test owns byte equality. The detector test pins presence and rule text."
    location: "U1"
depth: standard
data_scale: small
---

# EN49. Assess browser impact through data consumers

## Context

File matches miss calculations, async writes and access changes. The existing detector already counts backend responses but gives no tracing method and the skip message still implies path matching.

## Requirements covered

Requirements pending. Preserve targeted browser coverage under D61 and the distinction between Fix and planned work under D143.

## Out of scope for this plan

EN50 records scenarios. EN52 validates them. No static dependency graph or changes to risk routing.

## Approach (high-level)

Keep needs_browser boolean and the existing risk rules. Give Plan, Build and Ship the identical detector used by QA, Fix, Review and Conductor.

## Technical design

The detector produces one reason and zero or more checks. The reason distinguishes proven isolation from an unresolved consumer. The latter stops automation.

## Test seams

Run detector, browser detector and reference parity tests. Use the existing local runner with isolated analytics. Keep real browser work outside CI.

## Implementation units

### U1. Assess browser impact through data consumers

- **Goal:** Assess browser impact through data consumers.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Keep needs_browser boolean and the existing risk rules. Give Plan, Build and Ship the identical detector used by QA, Fix, Review and Conductor.
- **Files:**
  - `skills/en-qa/references/diff-signal-detection.md` (modify)
  - `skills/en-fix/references/diff-signal-detection.md` (modify)
  - `skills/en-conductor/references/diff-signal-detection.md` (modify)
  - `skills/en-review/references/diff-signal-detection.md` (modify)
  - `+skills/en-plan/references/diff-signal-detection.md` (create)
  - `+skills/en-build/references/diff-signal-detection.md` (create)
  - `+skills/en-ship/references/diff-signal-detection.md` (create)
  - `skills/en-qa/SKILL.md` (modify)
  - `skills/en-conductor/SKILL.md` (modify)
  - `docs/foundation.md` (modify)
  - `tests/lint/diff-signal-detection.test.sh` (modify)
- **Approach:** Extend diff-signal-detection.md with a bounded trace from changed behaviour to persisted results, endpoints, binding, page and action. Use the request before code and the full diff after review. Include semantic value changes even with identical schemas. Require a concrete input, action and independently expected visible result per affected behaviour. Uncertainty requires investigation and browser coverage. If no check can be named, block the automation. Skip only for evidenced isolation. Keep --browser forcing coverage and --system-only limited to diagnostics. Align QA skip text, Conductor and foundation guidance.
  Pin the exact seven detector paths with byte comparisons. These are distribution copies. The EN50 template and Build handoff consume them, Ship reads one only on reassessment in EN52. For each changed value follow data and permission checks until the first visible outcome per path or evidence of isolation, such as a log sink with no application reader. Emit needs_browser true with B1, B2 and so on, each naming screen, input, action and independently expected value. Unresolved attribution must stop automatic success with the missing consumer named. Require coverage for a role losing an action. Lint pins rules and carriers only. EN53 tests execution.
  An isolated change returns needs_browser false with consumer trace and reason. Unknown reach returns needs_browser true and names the missing consumer. The detector lint checks all seven paths exist and the shared rules mention calculated values, role changes, isolation and unresolved reach. Missing rules or files must fail. Existing reference parity owns byte identity.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Require a changed backend total and a job feeding a report, allow a diagnostic logger with no consumer.
  - *Error path:* Unknown consumers cannot clear coverage. Detect missing copies or drift without weakening risk checks.
  - *Integration:* Deleting a carrier fails the presence check. Removing permission tracing fails the rule test. A differing copy fails reference parity.
- **Verification:** Run detector, browser detector and reference parity tests. Run the complete suite on the integrated tree.

## Decisions, assumptions & risks

Start from EN48. Ship EN49 through EN53 together. A model must still identify consumers and judge actual behaviour. A local check can verify the evidence supplied, never infer all effects from filenames or guarantee the operator observed a screen.

## Tracked debt

None introduced.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 (P1, applied). Pin all seven paths in the detector test. EN50 wires Plan and Build and EN52 wires Ship in this same PR.
- 1-2 (P1, applied). Use B numbers and one line with screen, inputs, action and independently expected value.
- 1-3 (P1, applied). Test the written rules and copy set here. Reserve execution for EN53.
- 1-4 (P1, applied). Follow changed values to the first visible outcome or proven isolation. Unresolved consumers stop automation before success.
- 1-5 (P2, applied). Trace role changes to available actions.
- 1-6 (P2, disagreed). The shared contract, its copies and their tests must land together for parity.
- 1-7 (P2, applied). The existing rules count displayed responses. Preserve them when adding indirect consumers.
- 1-8 (P3, applied). Plan anticipates, Build reconciles and Ship reads a current decision before considering a new trace.

### Pass 2 on 2026-12-14

- 2-1 (P1, applied). For isolation output needs_browser false with the consumer trace and reason. For unresolved reach output needs_browser true and name the missing consumer. Block unattended success until a concrete check exists.
- 1-3 (P1, applied). Assert the exact seven files exist and pin their rules for displayed values, permissions, logging and unresolved reach.
- 2-2 (P2, applied). The auto-discovered reference parity test owns byte equality. The detector test pins presence and rule text.

Mano accepted the revised plan on 2026-12-14 after two peer passes.

### Implementation on 2026-12-14

The shared text lives in `browser-impact.md` so Plan, Build and Foundation can use the browser rules without pulling in review and risk detection. The existing four diff detectors refer to it. The nine carriers include Foundation for its shared plan template and Resolve PR for delegated repairs.
