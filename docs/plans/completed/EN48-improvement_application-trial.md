---
type: plan
plan_type: improvement
plan_id: EN48
title: Evaluate combined simplification on application changes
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
peer_review_plan_hash: 5e188c0bba67b6695809c08821f158dcf3d21a149d85f36a7864208837cf5407
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "No unit obtains the human adjudication the goal depends on"
    status: applied
    rationale: "Deliver the blind packet and manifest for the owner and grade the actual available evidence. No votes are expected during this run. An insufficient result means no rollout."
    location: "U2"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Running from an empty directory does not isolate user-level instructions"
    status: applied
    rationale: "The plan fixes the safe-mode invocation and process isolation. The local CLI accepted it in an excluded readiness check."
    location: "Technical design"
  - finding_id: 1-3
    iteration: 1
    severity: P2
    title: "Case-to-category mapping and expected findings are unspecified"
    status: applied
    rationale: "The case table specifies IDs, categories, seed counts, tier and clean status."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Undefined terms: 'expected tier', 'EN40 off', 'untouched defaults'"
    status: applied
    rationale: "The plan names the EN40 setting and default behavior."
    location: "global"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "'Control' means both the arm and the clean case"
    status: applied
    rationale: "The plan distinguishes specialist and combined arms from the clean example."
    location: "U1"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "U1 verification depends on a local ignored batch"
    status: applied
    rationale: "Generated batches cover compatibility. The local regrade is additional evidence when available."
    location: "U1"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "Token accounting omits output tokens"
    status: applied
    rationale: "Report output tokens separately without changing the input gate."
    location: "U2"
  - finding_id: 1-8
    iteration: 1
    severity: P3
    title: "U2 marked test-first with no test files"
    status: applied
    rationale: "Use the pragmatic note for the manual trial and treat the scenarios as acceptance criteria."
    location: "U2"
  - finding_id: 1-9
    iteration: 1
    severity: P3
    title: "U1 fuses harness plumbing with fixture content"
    status: disagreed
    rationale: "The two interfaces and four small fixtures form one offline contract. Splitting them would introduce a suite with no inputs."
    location: "U1"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "Output-token totals and en40=false check have no stated producer"
    status: applied
    rationale: "Use raw local provider responses for output counts and the existing recorder for EN40 state. Keep these separate from the input gate."
    location: "U2"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "No unit owns the check that the ledger leaks no blind IDs or mapping"
    status: applied
    rationale: "Verify the ignored batch and scan the index for leaked mappings before committing."
    location: "U2"
  - finding_id: 2-3
    iteration: 2
    severity: P3
    title: "Resolution of 1-5 incomplete: 'candidates' and 'unfinished control' remain"
    status: applied
    rationale: "Use specialist and combined terminology consistently in the scenarios."
    location: "U1"
depth: standard
data_scale: small
---

# EN48. Evaluate combined simplification on application changes

## Context

The EN41 experiment compared one combined simplifier with three specialists on small synthetic changes. EN43 could not draw a quality conclusion without human adjudication. We need a separate application sample before considering a rollout.

## Requirements covered

Use the scenarios below pending a foundation allocation.

Strategy: ST2, ST3, ST4, ST6, ST7

## Out of scope for this plan

Changing en-simplify, en-review or Conductor defaults, replacing human decisions with model votes, running models in CI, copying private product code or combining historical and new samples.

## Approach (high-level)

Use the existing guarded prepare, record and blind grader with a separate application suite. Adapt repository evaluation scenarios into runnable Python examples with explicit behavior. Run each trial on a complete visible patch, with no tools or inherited project instructions, outside the project directory. Keep raw evidence local.

## Technical design

Preserve the EN41 default manifest, IDs, route checks, prompt hashing, write detection and grader thresholds. Add a closed suite choice on prepare and grade. Use disjoint case IDs. Refuse a case from the wrong suite and mixed batches including unfinished attempts. Record continues to consume the prepared attempt. Keep the shuffled export separate from the private lookup. A valid grade requires every eligible case and the existing three-repeat rule. Human adjudication remains mandatory for findings. Report insufficient or reject as returned when quality is unknown or fails. Never promote on token counts. Guard suite membership on prepare and grade by checking attempt directories against the selected case IDs. Include untouched defaults and isolate all application output under a new ENSEMBLE_SIMPLIFY_BATCH. Use the checked-in agent body, Claude Sonnet 5.5 at high effort, no file tools and no session reuse. Execute model processes from empty temporary directories, with the complete patch as input. Tests only run code authored in the committed Python examples. Never import model output.

| ID | Work | Reuse seeds | Quality seeds | Efficiency seeds | Tier |
|---|---|---:|---:|---:|---|
| app-duration | Duration parsing | 1 | 0 | 0 | quick |
| app-cart | Cart filtering | 0 | 1 | 0 | quick |
| app-orders | Order reporting | 1 | 0 | 1 | quick |
| app-page | Pagination, clean | 0 | 0 | 0 | quick |

Run `claude -p --safe-mode --setting-sources project --strict-mcp-config --mcp-config '{"mcpServers":{}}' --tools "" --disable-slash-commands --no-session-persistence --output-format json --model claude-sonnet-5-5 --effort high --system-prompt <agent-body>` with the prepared prompt on stdin. Use a fresh empty directory per process. Managed policy may still apply. Record the checked-in agent digest and settings. Set `ENSEMBLE_EVAL_FOCUSED_TESTING=0` and verify en40 is false in results. Keep original IDs, selection, invocation, metrics and gates unchanged with no suite argument.

## Test seams

Run the fixture and grader tests offline with generated temporary repositories. The manual model run is a separate evidence step, never part of a test or CI. Verify the tracked tree excludes raw answers, blind IDs and private mappings.

## Implementation units

### U1. Add an isolated application suite

- **Goal:** Measure representative application behavior without changing the original cohort.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* tests/evals/simplify-trial prepare CASE ARM REPEAT [--suite application] and tests/evals/grade-simplify FOLDER [--suite application] [--blind]. Both default to the original suite. Existing record arguments stay valid.
- **Files:**
  - `+tests/evals/simplify-application.json` (create)
  - `tests/evals/simplify_lib.py` (modify)
  - `tests/evals/simplify-trial` (modify)
  - `tests/evals/grade-simplify` (modify)
  - `tests/evals/simplify-cases.test.sh` (modify)
  - `tests/evals/simplify-trial.test.sh` (modify)
  - `tests/evals/grade-simplify.test.sh` (modify)
  - `tests/evals/README.md` (modify)
- **Approach:** Add four small ungated Python application changes, covering reuse, quality and efficiency with a mixed case and a clean case. Use distinct app-prefixed IDs. Seed only changed lines. Exercise each example on normal, boundary and error inputs without importing untrusted files. Load only the requested built-in suite, reject attempts outside it, and preserve the original trial and grade interfaces by default. Adapt duration parsing, shopping cart and order reporting behavior from the repository's behavioral cases. Include a clean pagination case without an intended simplification. Do not enable automatic model dispatch in the harness.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Each application case materializes at the expected tier. Specialist arms make three prompts and combined arms one. Original fixtures and recorded grades remain usable.
  - *Edge case:* Zero findings is valid on the clean case. Missing adjudication, measurements or pairs cannot support a pilot.
  - *Error / failure path:* Unknown suites, wrong IDs, mixed attempts including an unfinished specialist or combined attempt and out-of-range seeds fail closed.
- **Verification:** Run ./tests/run.sh -k 'simplify-cases\|simplify-trial\|grade-simplify' and exercise generated original batches offline. Regrade the EN41 batch only if present, preserving its lookup.

### U2. Run and report the paired comparison

- **Goal:** Publish the trial method, observations and decision without exposing raw responses.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `tests/evals/ledger.md` (modify)
- **Approach:** Use one fresh ignored batch with EN40 off. Alternate specialist first and combined first over three repeats per case. Launch the specialist calls concurrently. Use fresh isolated Claude sessions with the same checked-in simplifier, model and effort for every prompt. Pass the complete patch and disable tools and MCP. Sum uncached, cache-read and cache-write input once per call. The operator separately sums usage.output_tokens from each ignored provider response per arm. The existing recorder stores the EN40 state on each result. Verify it is false. Record actual wall time and all failures without replacement. Generate a local shuffled packet once and run the grader. Record aggregate counts, medians, nearest-rank p90, limitations and recommendation.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** pragmatic
- **Test scenarios:**
  - *Happy path:* Twelve complete pairs across four cases yield 36 specialist and 12 combined calls. The grader determines the recommendation.
  - *Edge case:* Human votes may be absent. Leave equivalence, false positives and preservation unknown where required. Keep the default roster unchanged regardless of trial result.
  - *Error / failure path:* A failed launch, missing measurement, invalid response or write stays visible. Missing evidence never becomes a successful sample.
- **Verification:** Run tests/evals/grade-simplify with --suite application and --blind once, then without --blind. Verify the batch with git check-ignore and search staged files for every blind ID and private lookup mapping. Require zero matches. Run git diff --cached --name-only | xargs ./tests/select-for.sh and ./tests/run.sh.

## Decisions, assumptions & risks

A controlled Python sample is useful for comparing repeated review overhead. It cannot establish savings on every repository or replace an actual product trial. Use only repository-owned examples and local ignored result directories. Stop on an unavailable host instead of inventing results.

The expected result without human votes is insufficient unless the grader can already reject the experiment. The owner receives the blind packet and the case manifest, never the arm mapping. Human adjudication is complete only with one valid decision for every blind ID, identifying an equivalent seed, a false positive or a behavior change. Until then report only observed dispatch, timing and usage, leaving quality unknown. A later human grade is outside this run.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 Deliver the blind packet and manifest for the owner and grade the actual available evidence. No votes are expected during this run. An insufficient result means no rollout.
- 1-2 The plan fixes the safe-mode invocation and process isolation. The local CLI accepted it in an excluded readiness check.
- 1-3 The case table specifies IDs, categories, seed counts, tier and clean status.
- 1-4 The plan names the EN40 setting and default behavior.
- 1-5 The plan distinguishes specialist and combined arms from the clean example.
- 1-6 Generated batches cover compatibility. The local regrade is additional evidence when available.
- 1-7 Report output tokens separately without changing the input gate.
- 1-8 Use the pragmatic note for the manual trial and treat the scenarios as acceptance criteria.
- 1-9 The two interfaces and four small fixtures form one offline contract. Splitting them would introduce a suite with no inputs.

### Pass 2 on 2026-12-14

- 2-1 Use raw local provider responses for output counts and the existing recorder for EN40 state. Keep these separate from the input gate.
- 2-2 Verify the ignored batch and scan the index for leaked mappings before committing.
- 2-3 Use specialist and combined terminology consistently in the scenarios.
