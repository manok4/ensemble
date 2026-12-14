---
type: plan
plan_type: improvement
plan_id: EN42
title: Pass PR feedback by reference and recheck it before acting
status: completed
location: active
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
peer_review_plan_hash: 6de860aba1eea491c689387348ed9fbfdaf2c255978021b4067b054011767965
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "What the resolver does differently for unchanged items is undefined"
    status: applied
    rationale: "Limited body reuse to already visible identical items in the same session."
    location: "U2"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Recheck granularity and fetch cost before effects not fixed"
    status: applied
    rationale: "Bound full refreshes and counted per-action lookups separately."
    location: "U3"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "Success and removal criterion has no measuring unit or control"
    status: applied
    rationale: "Specified the baseline fixture and rollback on no byte reduction."
    location: "Decisions, assumptions & risks"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Orphaned snapshots from unhandled exits are never pruned"
    status: applied
    rationale: "Added scoped cleanup after interruption."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P2
    title: "Git directory choice for worktrees unstated"
    status: applied
    rationale: "Bound storage to the current Git worktree."
    location: "U1"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Duplicated helper not registered with parity tests"
    status: applied
    rationale: "Used automatic parity and explicit presence checks."
    location: "U2"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "U3 fuses pre-effect recheck with uncertain-write reconciliation"
    status: applied
    rationale: "Separated uncertain write reconciliation into U4."
    location: "U3"
  - finding_id: 1-8
    iteration: 1
    severity: P3
    title: "Missing scenario for token passed without orchestration"
    status: applied
    rationale: "Added the standalone token control."
    location: "U2"
  - finding_id: 1-1
    iteration: 2
    severity: P1
    title: "The visibility condition that enables body reuse has no defined signal"
    status: applied
    rationale: "Required positive same-turn visibility and full bodies after any reset."
    location: "U2"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "The byte gate's baseline method and recheck inclusion are unfixed"
    status: applied
    rationale: "Bound all model-visible reads to the frozen EN35 control."
    location: "U3"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Five-minute TTL assumes save-to-compare latency it never states"
    status: applied
    rationale: "Recorded the conservative expiry assumption and miss control."
    location: "U1"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "compare output format left to the implementer"
    status: applied
    rationale: "Defined bucket arrays and success exit status."
    location: "U2"
  - finding_id: 2-4
    iteration: 2
    severity: P3
    title: "U4 lacks scenarios for resolution read-back and confirmed absence"
    status: applied
    rationale: "Tested confirmed resolution and verified absence."
    location: "U4"
depth: standard
data_scale: small
---

# EN42. Pass PR feedback by reference and recheck it before acting

## Context

Ship and Resolve PR both fetch and interpret the same feedback on a repair cycle. A comment can change without a push. Sharing the first response is safe only if the resolver can still see edits, new items and changes in trust.

Part of the [workflow efficiency roadmap](../workflow-efficiency-roadmap.md). Requires EN35. EN38 continues to treat Ship as one stage with its existing exit states.

## Requirements covered

The foundation has no assigned requirement IDs for this work. Use the unit scenarios and the [baseline](../../reviews/efficiency-baseline.md) to check the result.

Strategy: ST3, ST4, ST5, ST6, ST7

## Out of scope for this plan

No automatic merge, new external service, change to polling, higher repair cap or delegation of author trust to a file. No live PR writes in tests.

## Approach (high-level)

First keep raw feedback local and remove duplicated model input. Preserve a complete live read at resolver entry unless there is independently proven equivalent freshness. Measure network requests separately. Claim no API saving from this phase.

## Technical design

Only test this shortcut in Ship's existing session, when Ship already displayed the feedback to the same model. A fresh resolver, missing context or compaction forces full resolution. Ship owns the ID and digest snapshot until its synchronous resolver returns. Keep it in a new private directory under the checkout's Git metadata. Pass a random lookup token rather than an arbitrary path. A resolver may compare IDs and digests to prioritize work, never authorize it. Live data wins. Preserve all existing pagination, previous replies, resolved history and stale-thread rules.

## Test seams

Use local PR response fixtures and a recording substitute for the existing CLI. Inspect tool arguments, state changes and the resolver's verdict list. Runs must make zero external calls.

## Implementation units

### U1. Prepare a private snapshot

- **Goal:** Identify what Ship already saw without replaying comment bodies in another prompt.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* `ensemble-feedback-snapshot save --host HOST --repo OWNER/REPO --pr N --head SHA --cycle N --ids FILE` reads stdin and prints TOKEN, exit 1 on failure. `drop TOKEN` removes only that owned entry. No change to get-pr-comments output.
- **Files:**
  - `skills/en-ship/scripts/ensemble-feedback-snapshot` (create)
  - `skills/en-ship/SKILL.md` (modify)
  - `tests/en-resolve-pr/feedback-snapshot.test.sh` (create)
- **Approach:** After a successful complete get-pr-comments call, read its JSON from stdin. Capture version 1, exact host, repository, PR number, head SHA, creation time, cycle, the digest and ID of each item, plus IDs Ship judged actionable. Use the existing trusted-source policy. Compute per-item SHA256 over sorted compact UTF-8 JSON of the entire item including replies. Create a fresh 128-bit random lowercase hex token and private directory with mode 0700 under `git rev-parse --absolute-git-dir` in ensemble/feedback, scoped to this worktree for save and compare. On save prune only validated, owned snapshot.json entries older than five minutes, never following symlinks or removing unknown files. Publish a mode 0600 snapshot.json atomically. Return only the token. Keep the old invocation until U2. Failure to save uses ordinary resolution. Remove only the current token's files on return or handled interruption. Leave no durable analytics copy.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A complete fixture with threads, conversation comments, review bodies, author replies and cross-invocation history yields matching digests with private modes. A linked worktree gets a different root.
  - *Edge case:* Two PRs at the same head use different tokens. The next save prunes an expired owned snapshot and preserves foreign entries. A shell snippet stays inert data.
  - *Error / failure path:* Invalid JSON, partial pages, unsafe parent permissions or a storage failure return no token. No body reaches the command line or metrics.
- **Verification:** Run `./tests/run.sh -k feedback-snapshot` including a no-network check and verify file removal on normal and failed completion.

### U2. Reconcile the handoff with current feedback

- **Goal:** Use current trusted actionable items, including feedback created or edited after the first fetch.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* `compare TOKEN --host HOST --repo OWNER/REPO --pr N --head SHA` consumes live JSON on stdin and prints JSON keyed by bucket, each with unchanged, changed, new and removed string ID arrays. Exit 0 even on no changes. Exit 1 discards the hint. `--feedback-token` is optional and ignored outside orchestration.
- **Files:**
  - `skills/en-resolve-pr/scripts/ensemble-feedback-snapshot` (create)
  - `skills/en-ship/SKILL.md` (modify)
  - `skills/en-ship/scripts/ensemble-feedback-snapshot` (modify)
  - `skills/en-resolve-pr/SKILL.md` (modify)
  - `skills/en-resolve-pr/references/resolve-pr-triage.md` (modify)
  - `tests/en-resolve-pr/feedback-snapshot.test.sh` (modify)
  - `tests/lint/en-resolve-pr-seam.test.sh` (modify)
- **Approach:** Add compare to the U1 helper and copy it identically. Bind the token to the independently resolved PR identity and head. Accept only 32 hex digits, owner-only regular files with no symlink components under the expected root, matching version and age from zero to five minutes. With `--orchestrated --feedback-token TOKEN`, fetch the complete live set once and compare bucket, ID and content digest including thread state. Re-evaluate all author trust and resolution from live results. New, edited or reopened items get full triage. Drop removed or resolved items. Do full live triage on every bucket. Require a synchronous same-turn invocation with no intervening compaction and a positively confirmed visible prior tool result for each item. Unsupported or uncertain session signals disable reuse. For an exact match whose complete body remains visible to the same session, present the live ID and status and reference the already visible body. Hide no unseen context. All new or changed items and any uncertain visibility get the full live body. Never reuse Ship's verdict. Author replies and history also participate in the comparison. Standalone with a valid token must not open it. Invalid tokens take the ordinary path. On live read failure stop. Ship drops the token after the call and never forwards it to another cycle.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Identical items need one live entry read. No raw Ship body is pasted into the handoff.
  - *Edge case:* An edit at unchanged HEAD, a new reply, a new thread and revoked trust all change the work list appropriately.
  - *Error / failure path:* A forged token, stale timestamp, symlink or wrong repo cannot supply work. A failed live read authorizes nothing.
  - *Integration:* Fresh sessions and compaction see full live bodies even with a valid token. Expiry falls back and is counted as a miss. A valid token without orchestration is ignored. A different remote head invalidates the handoff and requires fresh checkout alignment before edits.
- **Verification:** Run `./tests/run.sh -k en-resolve-pr` and script parity. Compare normalized lists against a full independent fetch. Script parity auto-discovers shared basenames. Assert both copies exist in the fixture.

### U3. Protect the mutation boundary

- **Goal:** Never act on a stale suggestion or duplicate an uncertain reply.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U2
- **Files:**
  - `skills/en-resolve-pr/SKILL.md` (modify)
  - `skills/en-resolve-pr/references/resolve-pr-triage.md` (modify)
  - `skills/en-resolve-pr/references/resolve-pr-failures.md` (modify)
  - `tests/en-resolve-pr/scripts.test.sh` (modify)
  - `tests/en-resolve-pr/feedback-race.test.sh` (create)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Use the entry read for local edits. Recheck the complete live set once immediately before a push and once before the reply batch, reusing the post-push read for the latter. At most two extra full reads per cycle excluding existing final verification. Immediately before each reply or resolution read that target once to check identity, head, content, prior replies, trust and resolution. Count these narrow reads separately. Compare with the last validated live item, never the snapshot. On drift stop the affected batch as needs-human, preserve local work and report any completed effects. After an intentional push bind to its verified new SHA, refetch feedback and run normal final verification. Reconcile own replies before resolving. Stop on timeout and use U4 before any retry. Preserve six verdicts, staged secret scan, validation, feedback before CI, two Ship repair cycles and final closed or merged sweep.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A trusted fix passes targeted and combined checks before a simulated push. All six verdicts retain their existing reply rules.
  - *Edge case:* A duplicate reply or resolved thread is skipped. A third cycle escalates without a push.
  - *Error / failure path:* An edit or loss of trust just before push prevents that push. A lost reply response cannot cause a duplicate.
  - *Integration:* A push changing HEAD invalidates prior state. Final feedback includes comments posted during validation. Assert at most two extra full reads plus one per target action. Compare UTF-8 bytes of all model-visible feedback across Ship, handoff, rechecks and resolver against the frozen EN35 tree recorded by EN43 U1 with the same repeated thread fixture and all model-visible control reads. Record both figures in the ledger. Require a strict reduction and identical authorized effects. If it fails, remove U1 and U2 before merging and retain the safety checks.
- **Verification:** Run `./tests/run.sh -k feedback-race`, Ship watch and resolver tests. Record counts and any remaining check-to-write race in the ledger.

### U4. Reconcile unknown write outcomes

- **Goal:** Avoid duplicate pushes, replies and resolutions after a timeout.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U3
- **Files:**
  - `skills/en-resolve-pr/references/resolve-pr-failures.md` (modify)
  - `tests/en-resolve-pr/feedback-race.test.sh` (modify)
- **Approach:** Reconcile once by reading the affected remote head, authored reply with exact content and thread ID, or resolved state. Count the lookup separately. Record confirmed effects and continue only through normal freshness gates. Otherwise return needs-human with the uncertain item and make no further write.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A missing push response with the expected remote SHA needs no second push.
  - *Edge case:* An authored matching reply in another thread cannot confirm this action.
  - *Error / failure path:* A confirmed resolution needs no retry. A successful read showing no effect or a failed read yields needs-human with no further writes.
- **Verification:** Run `./tests/run.sh -k feedback-race` and inspect the recorded call order.

## Decisions, assumptions & risks

Five minutes is a conservative ceiling for an immediate handoff. Record hit and expiry counts to test that assumption. Trust is time-dependent. If full validation costs more than it saves in model reads, remove the handoff and keep standalone resolution. Require reduced combined model-visible feedback bytes on the repeated-feedback case and no extra reads on the unchanged entry path beyond the current two fetches. Count additional checks separately as network calls and include any text they expose to the model in the byte total.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-13

- 1-1 Limited body reuse to already visible identical items in the same session.
- 1-2 Bound full refreshes and counted per-action lookups separately.
- 1-3 Specified the baseline fixture and rollback on no byte reduction.
- 1-4 Added scoped cleanup after interruption.
- 1-5 Bound storage to the current Git worktree.
- 1-6 Used automatic parity and explicit presence checks.
- 1-7 Separated uncertain write reconciliation into U4.
- 1-8 Added the standalone token control.

### Pass 2 on 2026-12-13

- 1-1 Required positive same-turn visibility and full bodies after any reset.
- 2-1 Bound all model-visible reads to the frozen EN35 control.
- 2-2 Recorded the conservative expiry assumption and miss control.
- 2-3 Defined bucket arrays and success exit status.
- 2-4 Tested confirmed resolution and verified absence.

### Acceptance on 2026-12-13

The user accepted the revised plan for implementation after two review passes and 13 applied findings. The recorded verdict remains revise.
