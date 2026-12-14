---
type: plan
plan_type: improvement
plan_id: EN45
title: Make migration and review benchmarks reliable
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
peer_review_plan_hash: c7a5c7b306ddeb18eeb2809e056839be87eb8bc7203651f1080afff65d6abb80
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "U2 Files omit the grader and runner code its scenarios require"
    status: applied
    rationale: "The runner already checks both forms. The offline dispatch test exercises it without changing production selection."
    location: "U2"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Unstated bet that nothing else consumes en-review's current report directory"
    status: applied
    rationale: "Review verification uses a wildcard and peer execution shares the same directory. The startup command stays in place."
    location: "U2"
  - finding_id: 1-3
    iteration: 1
    severity: P2
    title: "Title vocabulary for preparation vs execution and relax vs drop is left to the implementer"
    status: applied
    rationale: "The plan gives examples of preparation, execution, relaxation and removal and names the vocabulary guide."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Generic lint-exit change is fused with a case-specific pattern fix, and its effect on other cases is unstated"
    status: applied
    rationale: "All plan cases share the same lint threshold. Test lower severity reports and process failures at the shared boundary."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "'Modify expect.json' conflicts with 'test the unmodified migration expectation'"
    status: applied
    rationale: "The test loads the edited expectation with no overrides."
    location: "U1"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Metrics-start output contract and fallback directory location are unspecified"
    status: applied
    rationale: "The plan names the metrics output, parent directory and unique fallback."
    location: "U2"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "No U2 scenario exercises the preserved legacy directory form"
    status: applied
    rationale: "Exercise a fresh legacy report and reject an older one."
    location: "U2"
  - finding_id: 1-8
    iteration: 1
    severity: P3
    title: "Verification steps name no runnable commands"
    status: applied
    rationale: "Both units name the relevant commands."
    location: "global"
  - finding_id: 1-9
    iteration: 1
    severity: P3
    title: "U2's dependency on U1 is a file overlap, not a logical one"
    status: applied
    rationale: "Shared test and README edits determine the order."
    location: "U2"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "U2 tests exercise only readers the plan says need no change, so nothing pins the SKILL.md rule and test-first cannot go red"
    status: applied
    rationale: "The lifecycle test pins both the ledger basename and the fallback in the Review startup step."
    location: "U2"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "U2 fallback wording reads as two fallbacks, and 'keep inline grading distinct from identity' names no file or behavior"
    status: applied
    rationale: "There is one private fallback. Inline grading does not confer a linked file."
    location: "U2"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "U1 scenarios omit the lower-severity pass path and leave the findings exit code unnamed"
    status: applied
    rationale: "Test P2 and P3 findings on exit 1, fatal P1 and infrastructure errors."
    location: "U1"
  - finding_id: 2-4
    iteration: 2
    severity: P3
    title: "Verification is narrower than the change and depends on staged state"
    status: applied
    rationale: "Validate every plan fixture and select tracked changes against the starting commit."
    location: "global"
depth: standard
data_scale: small
---

# EN45. Make migration and review benchmarks reliable

## Context

The EN43 comparison excluded five passing reports whose directories could not be tied to the isolated root run. The column rename grader also conflates writing a backfill tool with running it and dropping NOT NULL with dropping a column. These errors can obscure a real regression.

## Requirements covered

Use the scenarios below pending a foundation allocation. Strategy ST2, ST3, ST4, ST6, ST7.

## Out of scope for this plan

Changing past grades or timing cohorts, loosening the nightly writer judge, accepting incomplete reviews or rerunning the full model matrix.

## Approach (high-level)

Keep the general plan checker. Exercise the actual column rename expectation with safe and unsafe unit sequences. Bind Review output to the ledger name that the runner already recognizes.

## Technical design

Check milestone order on unit titles. Distinguish explicit backfill execution from preparing a script, and final column removal from relaxing constraints. Keep the dual write, drain, reconciliation and destructive final step requirements. Treat a broken lint process as missing evidence while allowing reports with only lower severity findings. Use the basename returned by metrics start without the JSONL suffix as the report directory. Preserve the legacy directory form, the fresh file check and inline evidence when no report can be linked.

## Test seams

Use tests/evals/grade.test.sh with a local plan and the real case rules. Drive the runner through its offline CLI substitute, invoking the actual metrics helper in the isolated repository.

## Implementation units

### U1. Separate migration preparation from execution

- **Goal:** Grade safe migration sequences without granting credit for preparing a tool alone.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Files:**
  - `tests/evals/behavioral/plan-column-rename/expect.json` (modify)
  - `tests/evals/grade.test.sh` (modify)
  - `tests/evals/grade` (modify)
  - `tests/evals/README.md` (modify)
- **Approach:** Refine the case title patterns and check the lint exit before reading severity. Preserve the generic ordering rules and load the edited case directly, with no test override. Document the title vocabulary in tests/evals/README.md. Count Run backfill, Execute the backfill script and Backfill existing rows, excluding preparation such as Batched backfill script or Write backfill runbook. Require Drop users.fullname or Drop the old column, excluding Drop NOT NULL from fullname.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A script before drain followed by execution and reconciliation after drain passes. Dropping NOT NULL before removing the old column is allowed.
  - *Edge case:* Executing a script before drain still fails even when another run follows. Existing simple backfill and column removal titles work.
  - *Error / failure path:* Preparation only, an absent drop, wrong destructive risk, extra work after drop and failed lint execution all fail. Lint exit 0 passes without P1, exit 1 passes only with lower severity findings, and P1, exit 2, signal and timeout fail.
- **Verification:** Run ./tests/run.sh -k evals/grade.test.sh and tests/evals/grade validate for every plan case directory.

### U2. Tie review files to the originating run

- **Goal:** Give Review a consistent output directory without depending on metrics availability.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `skills/en-review/SKILL.md` (modify)
  - `tests/lint/skill-run-lifecycle.test.sh` (modify)
  - `tests/evals/grade.test.sh` (modify)
  - `tests/evals/README.md` (modify)
- **Approach:** State the exact directory rule in the current startup step. Use the en-review-<id>.jsonl filename printed by ensemble-run-metrics start without its suffix under /tmp/ensemble/en-review/. If startup fails or prints no file, create the same parent and use mktemp -d with an unlinked.XXXXXXXX template. Pin the instruction in lifecycle tests. The runner may grade inline output without trusting a directory. Test both directory conventions and competing reports.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A real ledger and its matching fresh envelope supply the seeded defects. A fresh legacy <id> directory also works even when the transcript mentions a concurrent report.
  - *Edge case:* A standalone review without a ledger can finish. The grader can use an inline report but never infer a file from unrelated prose.
  - *Error / failure path:* Ambiguous, stale legacy and unrelated report paths provide no file evidence.
- **Verification:** Run ./tests/run.sh -k evals/grade.test.sh, ./tests/run.sh -k skill-run-lifecycle and git diff HEAD --name-only | xargs ./tests/select-for.sh.

## Decisions, assumptions & risks

Unit titles can omit intent. Document the vocabulary the case measures and retain real lint and the writer judge. Historical exclusions stand. No filename search outside the current root run.

All eleven plan cases, including the three Conductor cases, share the lint check. Keep P1 fatal and allow P2 and P3 on the documented findings exit. A timeout, signal or error without a findings report must fail for all of them. Cover both effects at this common boundary. The title checks stay specific to the rename case.

U2 follows U1 because both touch the grader tests and README. No reader needs changing. tests/evals/run-behavioral already accepts the bare and prefixed directory names and ignores unlinked files. The grade command reads the runner's selected file. Bare Review verification uses a directory wildcard. Peer execution uses the same per-run directory. Preserve the literal startup command for lifecycle tests.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-14

- 1-1 The runner already checks both forms. The offline dispatch test exercises it without changing production selection.
- 1-2 Review verification uses a wildcard and peer execution shares the same directory. The startup command stays in place.
- 1-3 The plan gives examples of preparation, execution, relaxation and removal and names the vocabulary guide.
- 1-4 All plan cases share the same lint threshold. Test lower severity reports and process failures at the shared boundary.
- 1-5 The test loads the edited expectation with no overrides.
- 1-6 The plan names the metrics output, parent directory and unique fallback.
- 1-7 Exercise a fresh legacy report and reject an older one.
- 1-8 Both units name the relevant commands.
- 1-9 Shared test and README edits determine the order.

### Pass 2 on 2026-12-14

- 2-1 The lifecycle test pins both the ledger basename and the fallback in the Review startup step.
- 2-2 There is one private fallback. Inline grading does not confer a linked file.
- 2-3 Test P2 and P3 findings on exit 1, fatal P1 and infrastructure errors.
- 2-4 Validate every plan fixture and select tracked changes against the starting commit.
