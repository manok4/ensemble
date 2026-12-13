---
type: plan
plan_type: improvement
plan_id: EN35
title: Measure workflow efficiency before changing execution
status: completed
location: completed
created: 2026-12-13
shipped: 2026-12-13
deepened:
covers_requirements: []
requirements_pending: true
related_design:
resolves: []
peer_review_verdict: approve
peer_review_iterations: 2
peer_review_last_run: 2026-12-13
peer_review_plan_hash: d3350c43832c4105c17ab1f18cee8ef8e9bb82158458a47379d79f25547437c7
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "U1 scenarios skip most of what U1 builds"
    status: applied
    rationale: "Added explicit cache, detached and outcome checks"
    location: U1
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "U1 and U2 leave field names, enums and shapes to the implementer while U3 consumes them"
    status: applied
    rationale: "Defined event fields and validation"
    location: U1
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "U2 scenarios miss timing, version and test-tagging behavior"
    status: applied
    rationale: "Added version, timing and test controls"
    location: U2
  - finding_id: 1-4
    iteration: 1
    severity: P1
    title: "U3 has no happy path with real numbers and no scenario for two of the four reports"
    status: applied
    rationale: "Defined report results on measured fixtures"
    location: U3
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Legacy parent join rule and interval data are assumed, not defined"
    status: applied
    rationale: "Specified time joins and unknowns"
    location: U3
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "New prompt events and fields lack a regression check on existing reports and older readers"
    status: applied
    rationale: "Regression checks preserve legacy interpretation"
    location: Technical design
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "U1 fuses three separable concerns"
    status: disagreed
    rationale: "Keep one end to end review unit because the same allowlist and review fixture verify all producers"
    location: U1
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Wildcard file paths hide the parity scope"
    status: applied
    rationale: "Documented copy counts and parity tests"
    location: U1
  - finding_id: 1-9
    iteration: 1
    severity: P2
    title: "Unstated reason for test_run tagging and an undefined version source"
    status: applied
    rationale: "Limited version discovery to Ensemble and isolated direct test calls"
    location: U2
  - finding_id: 1-10
    iteration: 1
    severity: P3
    title: "Four new flags overlap the three existing reports"
    status: applied
    rationale: "Separate flags preserve legacy readers and isolate new filtering"
    location: U3
  - finding_id: 1-11
    iteration: 1
    severity: P3
    title: "AGENTS.md Metrics bullet is machine-parsed"
    status: applied
    rationale: "Preserve command bullet format"
    location: U3
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "Codex turns and the 'inconsistent totals' check are undefined"
    status: applied
    rationale: "Codex turns count turn.completed events. Attribution must sum to applied."
    location: U1
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "U1 scenarios: one expected outcome is ambiguous and several fields are untested"
    status: applied
    rationale: "Each call starts empty. Assert prompt byte count, invalid tier, incomplete count and attribution mismatch."
    location: U1
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "Suite and receipt event producers are absent from U2 Files"
    status: applied
    rationale: "Existing Build suite and receipt verifier events supply detail. One suite of 12 seconds gives [12]."
    location: U2
  - finding_id: 2-4
    iteration: 2
    severity: P2
    title: "'Scored review' is undefined, and the baseline snapshot will have few new-field samples"
    status: applied
    rationale: "Score only valid review_mode and applied_by_source. Show unknown for absent measures in the historical snapshot."
    location: U3
depth: standard
data_scale: small
---

# EN35. Measure workflow efficiency before changing execution

## Context

The [workflow review](../../reviews/llm-workflow-efficiency.md) found concentrated peer input, missing cache data and repeated verification. Establish the first baseline before optimizing the workflow.

## Requirements covered

Requirements pending. Strategy: ST2, ST4, ST6, ST7.

## Out of scope for this plan

Changing reviewer depth, workflow routing, QA receipt policy or shipping. Host session tokens and compactions remain unknown where hosts provide no event.

## Approach (high-level)

Extend the existing scripts and the local report command. Add no dependencies. Preserve the self-contained skill copies and existing callers.

## Technical design

Producers emit numeric measurements and closed categories. The existing allowlist and rollup retain optional schema 1 fields. A missing measurement stays unknown. A measured zero contributes to the distribution. No new prompt text, paths, review comments or log content enter analytics. The reader consumes both retained generations without rewriting historical rows.

### Event contract

All new counts, seconds and bytes are nonnegative integers or null. Unknown categories normalize to null unless otherwise stated.

- Each detail.peer item gains prompt_bytes, cached_input_tokens, turns and tool_calls. Count completed command, MCP and web search items in Codex streams. Preserve the provider's raw input. No unavailable counters become zero.
- Each prompt event in detail.prompts holds brief_bytes, plan_bytes, patch_bytes, omitted_files and purpose (review or lite). Count bytes in the rendered component, excluding framing and omission list for patch_bytes.
- outcome adds review_mode (cross, host or peer), review_tier (quick, standard or full), incomplete (number of incomplete reviewer results) and applied_by_source (object keyed by peer_only, host_only, corroborated or conflicting, each mapping P0 through P3 to counts). Reject invalid attribution and inconsistent totals as null. Missing buckets in a valid object mean zero.
- start and the summary gain parent_skill (skill string or null), test_run (boolean from ENSEMBLE_TEST_RUNNER) and ensemble_version (string from the named ensemble package at the physical helper directory plus ../../../package.json, else null). The direct fixture can run outside tests/run.sh, so force a scratch ledger there too. Historical test contamination is unidentifiable and remains in legacy data.
- detail.selections is an array of {tier,count,total}, like detail.select. detail.receipts holds {op,result,reason}, write/ok or verify/hit or verify/miss. Allow only wrote, ok, the receipt verifier's refusal codes or unknown. detail.watch_seconds, detail.verify_seconds and detail.suite_seconds list durations from watch, verify and suite events. counts retains every kind including dispatch.
- Parent joins use repo-local (skill, run_id) when possible, else a unique run_id across both generations. Report ambiguous, missing and untimed children. Existing started_at and ended_at are UTC timestamps. Exclude invalid intervals from time calculations. Wall time always uses the root duration.
- Keep all twelve metrics script copies and twelve references in sync, plus the four peer wrappers. Run script-parity and reference-parity. Review and Test Audit share the code prompt builder. The peer resolution evidence test checks those copies separately.

## Test seams

Use the existing shell fixture harness, scratch Git repositories and the CLI JSON output. Test against mixed old and new rows. Real analytics are read only for validation.

## Implementation units

### U1. Measure peer work and review quality

- **Goal:** Capture prompt size, cache use, turns and applied findings without retaining content.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* Additive fields in the run ledger and analytics schema 1.
  - *Compatibility:* Existing CLI flags and fields retain their meanings. Missing values are allowed.
- **Files:**
  - `skills/*/scripts/ensemble-peer-invoke` (modify)
  - `skills/en-review/scripts/ensemble-build-peer-prompt` (modify)
  - `skills/*/scripts/ensemble-run-metrics` (modify)
  - `skills/*/references/run-metrics.md` (modify)
  - `skills/en-review/SKILL.md` (modify)
  - `skills/en-review/references/review-report.md` (modify)
  - `tests/lint/peer-isolation.test.sh` (modify)
  - `tests/lint/efficiency-baseline.test.sh` (create)
- **Approach:** Add optional peer fields cached_input_tokens, turns, tool_calls and prompt_bytes. Record code review prompt builds separately as prompt events with brief_bytes, plan_bytes, patch_bytes, omitted_files and purpose. Count the actual components in the builder before rendering. Count Codex completed tool items and last-turn usage, Claude cache reads and reported turns. Add review_mode, review_tier, incomplete and applied_by_source to the review outcome. Validate enums and a closed set of source by severity counts. Keep measurements optional and ensure synchronous and detached calls use the same wrapper.
- **Risk:** medium
- **Category:** observability
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A Codex stream with cached input and one tool call reports both.
  - *Edge case:* An empty object after a Claude result with 7 cache reads and 2 turns yields null for both. Detached and synchronous calls on identical Codex streams record the same counters. Two applied fixes from peer_only P1 and host_only P2 retain one each, an invalid mode becomes null.
  - *Edge case:* A malformed source key and a path in a count never reach analytics.
  - *Edge case:* A capped patch reports omissions and unchanged prompt text.
- **Verification:** Run `./tests/run.sh -k efficiency-baseline` and the affected metrics, parity and lint tests.

### U2. Retain execution evidence

- **Goal:** Distinguish execution time from checks and PR waiting. Detect test data and absent parents.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* Additive fields in the run ledger and analytics schema 1.
  - *Compatibility:* Existing CLI flags and fields retain their meanings. Missing values are allowed.
- **Files:**
  - `skills/*/scripts/ensemble-run-metrics` (modify)
  - `skills/*/references/run-metrics.md` (modify)
  - `skills/en-ship/scripts/ensemble-ship-watch` (modify)
  - `skills/en-build/scripts/ensemble-unit-verify` (modify)
  - `tests/lint/efficiency-baseline.test.sh` (modify)
  - `tests/lint/peer-isolation.test.sh` (modify)
- **Approach:** Add parent_skill, test_run and ensemble_version at start. Read only Ensemble package metadata relative to the physical helper, returning null when unavailable. Track watch seconds on terminal states, verification seconds, suite and dispatch counts, all selections and receipt operations with closed reasons. Preserve the final selection field. Mark test runner sessions and isolate direct peer fixture execution. Use existing opt-out, locking and rotation.
- **Risk:** medium
- **Category:** observability
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Two selections retain both and the legacy last value.
  - *Edge case:* A receipt write and hit stay distinct.
  - *Edge case:* Unknown reasons normalize to unknown.
  - *Edge case:* Same run ID in two skills preserves the correct parent.
  - *Edge case:* With ENSEMBLE_TEST_RUNNER=1 the tag is true, otherwise false. Only scratch analytics receive fixture events. A lone helper reports null version. A successful, failed or timed out watch records the same seconds as its terminal stdout exactly once. One unit verification and two dispatches give a duration and counts of 1 and 2.
- **Verification:** Run `./tests/run.sh -k efficiency-baseline` and the affected metrics, parity and lint tests.

### U3. Report the baseline

- **Goal:** Expose timing distributions, parent coverage, review value and verification reuse.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U2
- **Interfaces:**
  - *Produces:* Four new read-only report flags.
  - *Compatibility:* Existing CLI flags and fields retain their meanings. Missing values are allowed.
- **Files:**
  - `bin/ensemble-metrics` (modify)
  - `tests/lint/ensemble-metrics-report.test.sh` (modify)
  - `tests/lint/efficiency-baseline.test.sh` (modify)
  - `AGENTS.md` (modify)
  - `docs/reviews/efficiency-baseline.md` (create)
- **Approach:** Add --efficiency, --workflow, --review-value and --verification with text and --json output. Group skill and peer separately, include sample counts, medians and nearest-rank p90. Join direct children using parent skill and ID or an unambiguous legacy ID. Clip child intervals and merge overlaps. Count applied findings only for scored reviews. Group verifier hits and misses separately from writes. Exclude tagged tests from new reports. Document repeated benchmark scenarios and a snapshot from read-only local data.
- **Risk:** medium
- **Category:** observability
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* An empty store and an old schema return valid JSON with missing measurements absent or null.
  - *Edge case:* Overlapping child intervals never exceed parent duration.
  - *Edge case:* Duplicate IDs do not guess parentage.
  - *Edge case:* Fixture runs are excluded.
  - *Edge case:* Ten durations 1 through 10 split across generations give ten runs, median 5.5 and p90 9. Exclude an unscored review from source totals. Separate two hits, one miss and three writes. Check original report fields on mixed versions. Keep the machine parsed Metrics bullet and lint AGENTS.md.
- **Verification:** Run `./tests/run.sh -k efficiency-baseline` and the affected metrics, parity and lint tests.

## Decisions, assumptions & risks

- Use per-provider counters as reported. No derived billing estimates or assumed cache semantics.
- A prompt build may be retried. Report build counts separately from peer passes.
- Record supported timing sources separately because concurrent work overlaps.
- A source attribution records an applied fix. Single-source reviews cannot prove uniqueness.

- The existing package.json names ensemble and tests/run.sh exports ENSEMBLE_TEST_RUNNER. Direct fixture isolation lives in peer-isolation.test.sh.
- Use existing parent_run_id on each child. Reject nonunique legacy matches.
- Codex turns count turn.completed events. Attribution must sum to applied.
- Each call starts empty. Assert prompt byte count, invalid tier, incomplete count and attribution mismatch.
- Existing Build suite and receipt verifier events supply detail. One suite of 12 seconds gives [12].
- Score only valid review_mode and applied_by_source. Show unknown for absent measures in the historical snapshot.

## Tracked debt

None.

## Iteration log

- 2026-12-13. U1 also updates `skills/en-test-audit/scripts/ensemble-build-peer-prompt` to keep the two code prompt builders identical. The first full suite exposed this dependency in `tests/lint/peer-resolution-evidence.test.sh`. The affected check passed after synchronization.
