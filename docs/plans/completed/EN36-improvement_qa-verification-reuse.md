---
type: plan
plan_type: improvement
plan_id: EN36
title: Reuse complete Build checks in immediate QA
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
peer_review_plan_hash: 18b4d18f1dca339bc781309e6d5397706f3e6d8b9fcbb721d85cbf35b49b740c
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "Intermediate stage writes may drop proof before QA"
    status: applied
    rationale: "Build writes after Review. An intervening write invalidates proof."
    location: "U3"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Dependency hash input left undefined"
    status: applied
    rationale: "Bound proof to the entire supported lockfile set."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "Build has no defined signal for 'under orchestration'"
    status: applied
    rationale: "Used the existing Build orchestration flag."
    location: "U2"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Fifth receipt copy not pinned by parity"
    status: applied
    rationale: "Pinned the fifth copy with a presence check and discovered parity."
    location: "U3"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Base resolution rule differs between writer and reader"
    status: applied
    rationale: "Both sides require the same origin default ref and SHA."
    location: "U3"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Worktree binding not listed in proof fields"
    status: applied
    rationale: "Kept worktree binding in mandatory outer verification."
    location: "U1"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "Env var opt-in is per shell, not per repo"
    status: applied
    rationale: "Scoped the environment opt-in to the checkout shell."
    location: "U1"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "U2 scenarios rest on a markdown lint test"
    status: applied
    rationale: "Separated contract wording from the executable QA fixture."
    location: "U2"
  - finding_id: 2-1
    iteration: 2
    severity: P1
    title: "Lockfile membership check is specified in prose but not in the verifier"
    status: applied
    rationale: "The verifier now owns membership and rehashing at both ends alongside the source fingerprint."
    location: "U2"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Check key for each named suite is not fixed between writer and reader"
    status: applied
    rationale: "Bound Build and QA to the same named suite keys."
    location: "U3"
depth: standard
data_scale: small
---

# EN36. Reuse complete Build checks in immediate QA

## Context

Build can spend minutes running the same checks QA starts with. Ship already verifies a local receipt. Its merged `checks` and `written_by` fields cannot establish which writer proved which checks.

Part of the [workflow efficiency roadmap](../workflow-efficiency-roadmap.md). Requires EN35. Keep the direct invocation working before EN38 changes stage selection.

## Requirements covered

The foundation has no assigned requirement IDs for this work. Use the unit scenarios and the [baseline](../../reviews/efficiency-baseline.md) to check the result.

Strategy: ST3, ST4, ST7

## Out of scope for this plan

Standalone QA, Fix, CI, browser coverage, checks following edits and Ship's current verification policy stay unchanged.

## Approach (high-level)

Allow one shortcut for a successful Build followed immediately by QA in the same Conductor run. Reuse all required system checks together or run the entire original phase. Count actual duplicate suite invocations in a controlled UI route.

## Technical design

Add optional `qa_proof` to schema 1, scoped to a single write. Keep the ordinary receipt union intact. Build returns a run ID only on successful recording. Conductor passes that ID only across the immediate Build to QA edge. The verifier binds proof to the current worktree. Missing proof always means run checks. Restrict the pilot to hermetic checks with an operator-supplied environment ID scoped to the checkout shell. Build runs Simplify and Review before its final suite and proof write. QA is the next stage. The key identifies a pinned toolchain and services, never a credential.

## Test seams

Use the existing receipt CLI in disposable Git checkouts and drive QA with counted commands and a browser fixture. Build output and Conductor arguments form the integration boundary.

## Implementation units

### U1. Prove checks from one invocation

- **Goal:** Verify a complete, current Build independently of merged results.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* `write --qa-run ID --dep PATH` with one repeatable dependency argument per lockfile and none when empty, rehashing stored paths on verification, and `verify --qa-run ID --base REF --requires LIST --json` retain normal exit codes. A proof mismatch returns invalid with reason `check-not-recorded`. Use the existing post-build naming rule for named test checks. `test` maps to `unit`, and `test:NAME` to `NAME`. Reject ambiguous, duplicate or reserved names. Both U2 and U3 use this mapping. Existing flags work unchanged.
- **Files:**
  - `skills/en-build/scripts/ensemble-verification-receipt` (modify)
  - `skills/en-fix/scripts/ensemble-verification-receipt` (modify)
  - `skills/en-review/scripts/ensemble-verification-receipt` (modify)
  - `skills/en-ship/scripts/ensemble-verification-receipt` (modify)
  - `tests/verification-receipt/receipt.test.sh` (modify)
- **Approach:** Extend write and verify with optional `--qa-run ID` using the existing run ID alphabet. Resolve the default base from the local origin HEAD symbolic ref at both ends. Require the same ref and resolved SHA. The outer source fingerprint and canonical repo path bind proof to the worktree. The existing throwaway index includes tracked and nonignored untracked files, so the source fingerprint detects lock additions and removals. Both QA write and verify use the same helper routine to enumerate the U2 list and require equality with the proof dependency keys, rehash each path, reject unreadable or symlinked locks, Git listing errors and dependency files outside the checkout. Unsupported means outside the U2 list, ignored or externally managed, in which case operators must leave the opt-in unset. Only `--by en-build` with `full_suite=passed`, a resolved base and nonempty `ENSEMBLE_QA_ENV_ID` can write proof. Save the run ID, checks and timestamp from this write, HEAD, base ref and SHA, dependency hashes and SHA256 of the environment ID in `qa_proof`. Drop proof on any subsequent ordinary write. Keep the oldest outer timestamp. Verify the ordinary checks first, then require exact ID, HEAD, base ref and SHA, environment digest and all requested checks inside proof. Reject absent, future, malformed or expired values. Use the stricter of normal TTL and 15 minutes. Never log the environment value. Sync all four copies.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A single matching write with lint and full suite verifies at age 900 seconds. At 901 it misses.
  - *Edge case:* An earlier Review lint and later Build suite cannot combine into QA proof. Old receipts still verify for Ship.
  - *Error / failure path:* Changing HEAD, worktree, base, lockfile, runtime identity or requested checks yields a miss even with matching run ID.
  - *Integration:* An added, symlinked or unreadable lock or failed enumeration yields no proof or a miss. A malformed optional proof leaves ordinary verification usable. A targeted test result alone cannot issue proof.
- **Verification:** Run `./tests/run.sh -k receipt` and `./tests/run.sh -k script-parity`.

### U2. Identify eligible Build results

- **Goal:** Let a caller distinguish a successful proof from a successful Build without proof.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* Optional `qa_receipt: ID` on the Build report. Older consumers ignore it.
- **Files:**
  - `skills/en-build/references/post-build-protocol.md` (modify)
  - `skills/en-build/references/build-reporting.md` (modify)
  - `tests/lint/en-build-review-summary.test.sh` (modify)
- **Approach:** Use the Build ledger run ID. When Build receives the existing `--orchestrated` flag with the environment key present, include `--qa-run ID` on the existing post-build write. Record only checks actually run, including each named suite and every applicable lint and typecheck. Document checkout-scoped opt-in in the post-build protocol. Enumerate tracked and nonignored untracked lockfiles from the root across all packages with a checked NUL-delimited Git listing. Include package-lock.json, pnpm-lock.yaml, yarn.lock, bun.lock, poetry.lock, uv.lock, Pipfile.lock, Cargo.lock, go.sum, composer.lock and Gemfile.lock. Unsupported dependency layouts, unreadable paths, symlinks, listing errors and names the helper cannot encode disable proof. Use U1's verifier for membership and content. An absent dependency misses. Print `qa_receipt: ID` before the existing final contract line only for an eligible successful write and successful audit. On missing commands, ID, unresolved base, write error or audit failure omit the field. Preserve the original Build verdict.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* An eligible multi-suite success produces one ID and preserves the audit line.
  - *Edge case:* An unset typecheck is unnecessary. A declared but unrun typecheck suppresses proof.
  - *Error / failure path:* A failed write, skipped full suite or failed audit returns no usable ID.
- **Verification:** Run `./tests/run.sh -k en-build-review-summary` and check contract wording. Exercise actual multi-suite arguments in U3's QA reuse fixture.

### U3. Consume proof at the QA boundary

- **Goal:** Save exactly one redundant system phase without skipping browser work.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U2
- **Interfaces:**
  - *Produces:* QA accepts optional `--after-build ID`. Existing invocations and the QA summary keep their meaning.
- **Files:**
  - `skills/en-qa/scripts/ensemble-verification-receipt` (create)
  - `skills/en-qa/SKILL.md` (modify)
  - `skills/en-conductor/SKILL.md` (modify)
  - `tests/lint/en-conductor-gate-contracts.test.sh` (modify)
  - `tests/verification-receipt/qa-reuse.test.sh` (create)
- **Approach:** Copy U1 verbatim as the fifth automatically discovered parity carrier and assert its presence in the new QA test. Pass `--after-build ID` only from a directly preceding approved Build in the same uninterrupted run. QA resolves the expected remote base and commands independently from the current project map. Require full_suite, every named suite and every declared lint and typecheck. If any required command is unknown, skip lookup. Only a valid hit skips phase 1. Otherwise run lint, applicable typecheck and tests in order, stopping on the first failure. Report reused versus executed checks and retain all browser evidence, regression checks and CI. Use existing receipt events.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Identical opted-in UI route executes the suite once across both stages, then exercises the browser.
  - *Edge case:* Standalone, resumed, ambiguous command mapping or missing ID executes all checks.
  - *Error / failure path:* A changed file, moved base SHA, added or deleted monorepo lockfile, or intervening Review write forces fresh checks. Broken lint stops before the browser.
  - *Integration:* Use a counted multi-suite command fixture covering root and nested locks, with and without `--orchestrated`. A bug fixed in the browser still triggers its regression test. A backend-only route still omits QA.
- **Verification:** Run `./tests/run.sh -k qa-reuse`, `./tests/run.sh -k en-conductor` and parity tests. Compare counted commands on the UI control.

## Decisions, assumptions & risks

Environment equivalence cannot be inferred from Git. Opt in only when the operator can supply a stable runtime identity and account for ignored inputs. Remove the key to disable reuse. Keep the shortcut only if eligible UI fixtures lose one suite invocation and every stale fixture reruns checks. Measure actual eligibility before expanding.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-13

- 1-1 Build writes after Review. An intervening write invalidates proof.
- 1-2 Bound proof to the entire supported lockfile set.
- 1-3 Used the existing Build orchestration flag.
- 1-4 Pinned the fifth copy with a presence check and discovered parity.
- 1-5 Both sides require the same origin default ref and SHA.
- 1-6 Kept worktree binding in mandatory outer verification.
- 1-7 Scoped the environment opt-in to the checkout shell.
- 1-8 Separated contract wording from the executable QA fixture.

### Pass 2 on 2026-12-13

- 2-1 The verifier now owns membership and rehashing at both ends alongside the source fingerprint.
- 2-2 Bound Build and QA to the same named suite keys.
