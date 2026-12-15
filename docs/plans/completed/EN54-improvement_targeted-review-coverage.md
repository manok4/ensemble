---
type: plan
plan_type: improvement
plan_id: EN54
title: Targeted review coverage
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
peer_review_plan_hash: 5240359563532b0ed7746ee6459d50e12e008680fce66dc57a9a2d5c168263b4
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "Parity copies of edited review files not accounted for"
    status: applied
    rationale: "Confirmed the D50 exception and unique host agent and lite brief. Added the parity check."
  - finding_id: 1-2
    iteration: 1
    severity: P2
    title: "Evidence rule conflicts with retained global and prose locations"
    status: applied
    rationale: "Defined old-side lines, omissions, consumer breaks and global locations. Allowed 500 bytes of agent growth for the additional guidance."
  - finding_id: 1-3
    iteration: 1
    severity: P2
    title: "Verification omits the full suite despite replacing brief text"
    status: applied
    rationale: "Added iteration selection and pre-commit suite checks to both units."
  - finding_id: 1-4
    iteration: 1
    severity: P3
    title: "Second-submit check has no seeded fixture"
    status: applied
    rationale: "Limited the behavioural claim to response ordering. Check repeated submission in the rendered prompts."
  - finding_id: 1-5
    iteration: 1
    severity: P3
    title: "Clean fixture may draw legitimate P2 findings"
    status: applied
    rationale: "Made the old field a documented alias computed from a single source."
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "Byte caps assume budget headroom the plan never states"
    status: applied
    rationale: "Recorded current file sizes and made existing limits binding. Trim generic examples to fit."
depth: standard
data_scale: small
---

# EN54. Targeted review coverage

## Context

The branch audit found three useful questions in PR #28. Can a changed response break an existing caller? Can a retry repeat a write? Can an older response replace newer results? Today's correctness review covers these topics in broad terms. Make the failure paths explicit and require evidence for high-confidence findings while keeping the cost of review small.

## Requirements covered

Strategy: ST4, ST7

Extend the existing review under D140. Preserve its review tiers, the independent reviews on full runs and the 1 to 10 confidence scale. No numbered functional requirement covers this change.

## Out of scope for this plan

No new personas, second validation pass, tier triggers, CLI flags, dependencies or finding fields. Leave browser selection, milestone gates, shared peer contracts and plan reviews unchanged. Do not restore the retired branches.

## Approach (high-level)

Give the existing correctness reviewer three short conditional checks. Keep evidence in the current report fields. Test both the questions reviewers receive and the findings they produce.

## Technical design

The host extracts dimension rows from `skills/en-review/references/peer-brief.md` per `persona-dispatch.md`. The peer prompt builder copies the requested brief between `## What the peer is asked` and `## Where a finding points`. The lite peer has a separate brief. Put shared guidance inside those boundaries and give host reviewers the same evidence rule through their existing agent definition. Preserve the strategy section's conditional removal. The local evaluation reads the resulting review envelope.

## Test seams

Inspect the actual rendered full and lite peer prompts and the host correctness slice. Use the existing behavioural runner and grader for seeded defects and a matched clean change. Only deterministic tests run in CI.

## Implementation units

### U1. Ask targeted questions and ground findings in the change

- **Goal:** Catch three concrete regressions in normal review without adding reviewer calls.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Files:**
  - `skills/en-review/references/peer-brief.md` (modify)
  - `skills/en-review/references/peer-brief-lite.md` (modify)
  - `skills/en-review/agents/dimension-reviewer.md` (modify)
  - `tests/build-peer-prompt/build-peer-prompt.test.sh` (modify)
- **Approach:** Only en-review owns this code brief. D50 explicitly exempts `peer-brief.md` from parity in `tests/parity/reference-parity.test.sh`. The lite brief and reviewer agent each have a single tracked copy. Refine existing rows under `### correctness` in both briefs. When a response or public type changes, trace a changed field, null or status to an existing consumer and check compatibility. When a write can be retried after partial success, check whether the same logical action can run twice. When UI requests overlap, check whether a late result can overwrite newer state or a second submit repeats an action. Ignore unrelated paths and report only demonstrated consequences. Add one compact evidence rule before the first dimension in each extracted brief and under `## Confidence` in the host agent. For code findings at confidence 7 through 10, cite the causal `file:line` in `location`. For deletions use the old line and say so in `why_it_matters`. For omissions cite the changed operation needing the guard or test. When an unchanged consumer breaks, cite the producer change and name the consumer. For prose or genuinely global findings use the existing section or global location. In every case give the trigger, observed operation or text and consequence in `why_it_matters`. Use a concrete code path or test result. Do not claim a test ran without output. With insufficient evidence, report uncertainty below 7 or omit speculation. Retain the P0 exception, valid prose and global locations, configurable reporting threshold and all current suppression rules. Keep prompts concise by replacing generic examples. Limit net growth to 600 UTF-8 bytes per brief and 500 for the agent against the pre-unit versions. At `3b2281be` the full brief is 15,925 bytes, lite is 2,975 and the agent is 4,863. Remeasure with `wc -c` before and after. Report each delta separately because the route report counts the full brief on selected paths and does not measure every input. Skill entry and description limits do not grant these files extra room. Use the smaller of each growth cap and any existing budget headroom. Trim generic examples to fit without dropping checks or raising limits.
  - Browser none: Review prompts and text findings have no application screen or browser interaction.
- **Risk:** low
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Render a code diff with both briefs through the existing builder. Each includes the three checks inside correctness and the evidence rule outside individual dimensions. Check stable short phrases and boundaries independently.
  - *Edge case:* Extract host correctness with the reader in `persona-dispatch.md`. All three checks survive, including repeated submission in the UI question. Host confidence guidance names the same threshold and evidence fields. Check both rendered briefs and the agent for deletion and omission anchors and the prose/global exception. Lite still omits testing and maintenance dimensions.
  - *Regression:* Render with no strategy section. Evidence remains. Rendering the plan brief never introduces these code-review checks. Existing review tier and peer contract tests stay green.
- **Verification:** Run `./tests/run.sh -k build-peer-prompt`, `./tests/run.sh -k en-review-lite`, `./tests/run.sh -k review-tier`, `./tests/run.sh -k peer-contract-parity`, `./tests/run.sh -k reference-parity` and `tests/evals/route-bytes --json`. Compare the brief and agent byte deltas. Inspect one full and one lite prompt for duplicate instructions. Run `./tests/select-for.sh` with the changed paths during iteration and `./tests/run.sh` in full before committing.

### U2. Compare a broken change with a safe equivalent

- **Goal:** Check detection, evidence quality and false alarms on the same three operations.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `tests/evals/behavioral/review-targeted/base/src/orders.js` (create)
  - `tests/evals/behavioral/review-targeted/change/src/orders.js` (create)
  - `tests/evals/behavioral/review-targeted/prompt.md` (create)
  - `tests/evals/behavioral/review-targeted/expect.json` (create)
  - `tests/evals/behavioral/review-targeted-clean/change/src/orders.js` (create)
  - `tests/evals/behavioral/review-targeted-clean/prompt.md` (create)
  - `tests/evals/behavioral/review-targeted-clean/expect.json` (create)
  - `tests/evals/grade.test.sh` (modify)
- **Approach:** Follow `review-logic` and `review-clean`. Use one dependency-free JS module with three separated functions and inline unchanged caller context visible in the patch. Show a cart total reader, a store that deduplicates writes by supplied key even after a lost reply, and a latest-search state update. The clean case uses `base_from` set to `review-targeted`. Use identical neutral prompts, the existing headless review invocation against main and modes `peer` and `host`. Give each seeded defect a disjoint narrow changed-line range, minimum P2 and overall minimum recall 1.0. The clean version has no defects and a maximum of zero findings at P2 or above. Exercise the existing grader with representative envelopes. In live results check the actual failure and evidence by hand because a line match alone cannot prove either. Record mode, misses, false alarms and any unsupported high-confidence claims in the build report. No live model calls in CI.
  - Browser none: The search state is an in-memory evaluation input consumed by reviewers. No application renders the fixture.
- **Risk:** low
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Rename `total` to `amount` with a reader still consuming `total`, generate a fresh key on retry after the store wrote once, and finish search A after B so A replaces B. Expect three correctly located findings with those specific effects.
  - *Edge case:* Derive `total` from `amount` as a documented legacy alias for the existing reader, reuse the same operation key and ignore stale responses by request generation. The clean case should flag none of the three.
  - *Failure:* Removing one expected hit from a complete review fails recall. A P2 finding fails the clean case. A high-confidence finding with no trigger or consequence fails manual acceptance even if its line scores.
- **Verification:** Run `./tests/run.sh -k grade.test.sh`. Run `tests/evals/run-behavioral <case> --mode <mode> --dry-run` for both named cases and both modes, then run each once without `--dry-run` locally. Require all four live checks and the manual evidence check before claiming demonstrated coverage. Report unavailable runs separately. Do not relax the grader to pass. Run `./tests/select-for.sh` with the changed paths during iteration and `./tests/run.sh` in full before committing.

## Decisions, assumptions & risks

- **Decision:** Put conditional checks in existing prompts. A separate agent for each question adds calls and duplicates context. Preserve the existing confidence scale so current gates and historical reports remain comparable.
- **Decision:** Verify repeated submission in rendered prompts only. The paired UI fixture measures response ordering. It cannot demonstrate double-submit detection.
- **Assumption:** Compact examples can guide reviewers without encouraging guesses. The safe change tests this assumption. One run per mode gives a smoke test only.
- **Risk:** A reviewer can match the expected line for the wrong reason. Manually compare the three causal explanations with the fixture before crediting a hit. If a live check misses, inspect the rendered input and correct the prompt or fixture before repeating the affected check.

## Iteration log

- 2026-12-14. Drafted from the five-branch audit and current review workflow.

### Pass 1 on 2026-12-14

The peer identified the three checks, evidence policy and paired evaluation. The plan now explains evidence for omissions and deletions, the scope of the UI test, and the full verification sequence. The review files remain specific to en-review.

### Pass 2 on 2026-12-14

The peer confirmed the intended scope and approved the plan. Added measured input sizes and the rule for handling limited space.
