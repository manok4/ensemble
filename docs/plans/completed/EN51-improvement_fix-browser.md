---
type: plan
plan_type: improvement
plan_id: EN51
title: Check browser scenarios before Fix can ship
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
peer_review_plan_hash: 839dc3009971d85a6fdd5feea51247f811992ad9f098a0658be4a07d94d8c497
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "en-qa flags assumed to exist; only its CONTRACT.md is edited"
    status: applied
    rationale: "Existing browser and no-fix flags take a scenario list in the invocation text."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Boundary between EN51 checks and EN52 proof validator is undefined"
    status: applied
    rationale: "Count every ID against the observed ledger and recheck show before success. EN52 adds durable proof."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "Stop conditions and run modes lack test scenarios"
    status: applied
    rationale: "Cover failed checks, missing resources, partial results and changed tree across modes."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Outcome on a stopped gate is fixed only for orchestration; Conductor's post-Fix QA suggestion is unresolved"
    status: applied
    rationale: "Standalone stops with the reason. Remove Conductor's advice to rerun after ready."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Bundled EN50 helper has no parity pin; cross-plan dependencies undeclared"
    status: applied
    rationale: "Existing parity tests discover copies by basename."
    location: "U1"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Storage of intake expected results is unspecified"
    status: applied
    rationale: "Retain the intake list in the stated specification and merge before record."
    location: "U1"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "One unit fuses helper bundling, the Fix workflow change and caller contract updates"
    status: disagreed
    rationale: "Changing an outcome and all of its callers atomically avoids an inconsistent intermediate Fix."
    location: "U1"
  - finding_id: 1-3
    iteration: 2
    severity: P1
    title: "Applied resolution for stop-condition scenarios never reached Test scenarios"
    status: applied
    rationale: "Exercise every stop before ready or shipping."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P1
    title: "Assumes en-qa's ledger records caller-supplied IDs with Pass and observed result"
    status: applied
    rationale: "EN52 adds expected and observed strings to required entries in flows.json. Fail closed until both exist."
    location: "U1"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "'skipped B2' is undefined in this plan"
    status: applied
    rationale: "B2 means a second required result, such as refresh."
    location: "U1"
depth: standard
data_scale: small
---

# EN51. Check browser scenarios before Fix can ship

## Context

Fix can currently move straight from a review receipt to Ship. Conductor can only suggest QA after a local Fix returns.

## Requirements covered

Requirements pending. Preserve targeted browser coverage under D61 and the distinction between Fix and planned work under D143.

## Out of scope for this plan

Do not change the seven outcome spellings or let QA commit further changes on a reviewed Fix. EN52 installs the final proof validator.

## Approach (high-level)

Keep the existing Fix outcomes. Insert browser assessment and conditional QA after review and receipt verification, before ready or Ship. Apply to standalone, orchestrated and local runs.

## Technical design

Fix captures intent before editing and reassesses the reviewed diff. A local ready result and a shipping run require the same evidence.

## Test seams

Check Fix step ordering, caller contract, no-ship outcomes, parity and skill budgets. Use the existing local runner with isolated analytics. Keep real browser work outside CI.

## Implementation units

### U1. Check browser scenarios before Fix can ship

- **Goal:** Check browser scenarios before Fix can ship.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Keep the existing Fix outcomes. Insert browser assessment and conditional QA after review and receipt verification, before ready or Ship. Apply to standalone, orchestrated and local runs.
- **Files:**
  - `skills/en-fix/SKILL.md` (modify)
  - `skills/en-fix/CONTRACT.md` (modify)
  - `+skills/en-fix/scripts/ensemble-browser-check` (create)
  - `+skills/en-fix/references/browser-check.md` (create)
  - `skills/en-qa/CONTRACT.md` (modify)
  - `skills/en-conductor/references/fix-outcomes.md` (modify)
  - `tests/lint/en-fix.test.sh` (modify)
  - `tests/evals/route-reads.json` (modify)
- **Approach:** At intake trace the symptom to screens and retain expected results. Recheck the final outgoing branch including review edits with EN49. Bundle the EN50 helper and reference. Call ensemble-browser-check record --base REF with JSON reason and required B IDs from both assessments. Use the same default branch as review. Invoke /en-qa --browser --no-fix once for nonempty requirements, passing each ID and expected result. Require system checks, current evidence and matching passing observations for every required scenario. EN52 supplies machine proof before release. Any missing data, URL, driver, skipped or failed check, changed tree or uncertain attribution stops before Ship or ready, returning stopped under orchestration. Preserve risk and review gates. Do not create a plan solely for QA. Update caller contracts and the declared successful fix read list.
  The existing flags take no new CLI options. Send B IDs and expectations in the invocation text from the intake specification plus final diff. Read the QA ledger for every requested ID, Pass and observed result, then rerun show on the same base. No driver, no URL or data, failed checks, skipped B2, changed tree or missing observation each stops standalone with a reason and returns en-fix: stopped <reason> under orchestration, including no-ship. Remove Conductor's duplicate QA suggestion after ready. The en-fix lint test asserts each control and the order. Existing parity tests discover same-name files automatically. EN52 supplies durable verification before this series ships.
  Read .test-output/qa/<run-id>/flows.json for id, outcome, expected and observed from EN52. Treat absent fields as failure.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A backend display correction requires a browser before ready even with --no-ship. A logger takes the explained skip without invoking QA.
  - *Error path:* Driver absence returns stopped. An auto edit with new visible impact joins the original checks. No shipping on incomplete evidence.
  - *Integration:* For each of missing URL, browser and test data require a specific reason and no ready outcome.
  - *Integration:* A Verify check failure or changed final tree stops before Ship.
  - *Integration:* If B1 total passes but B2 refresh skips, stop local and orchestrated runs. Reject a Pass without observed data.
- **Verification:** Check Fix step ordering, caller contract, no-ship outcomes, parity and skill budgets. Run the complete suite on the integrated tree.

## Decisions, assumptions & risks

Build after EN50. Ship EN49 through EN53 together. A model must still identify consumers and judge actual behaviour. A local check can verify the evidence supplied, never infer all effects from filenames or guarantee the operator observed a screen.

## Tracked debt

None introduced.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 (P1, applied). Existing browser and no-fix flags take a scenario list in the invocation text.
- 1-2 (P1, applied). Count every ID against the observed ledger and recheck show before success. EN52 adds durable proof.
- 1-3 (P1, applied). Cover failed checks, missing resources, partial results and changed tree across modes.
- 1-4 (P2, applied). Standalone stops with the reason. Remove Conductor's advice to rerun after ready.
- 1-5 (P2, applied). Existing parity tests discover copies by basename.
- 1-6 (P2, applied). Retain the intake list in the stated specification and merge before record.
- 1-7 (P2, disagreed). Changing an outcome and all of its callers atomically avoids an inconsistent intermediate Fix.

### Pass 2 on 2026-12-14

- 1-3 (P1, applied). Exercise every stop before ready or shipping.
- 2-1 (P1, applied). EN52 adds expected and observed strings to required entries in flows.json. Fail closed until both exist.
- 2-2 (P2, applied). B2 means a second required result, such as refresh.

Mano accepted the revised plan on 2026-12-14 after two peer passes.
