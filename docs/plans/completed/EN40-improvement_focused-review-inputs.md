---
type: plan
plan_type: improvement
plan_id: EN40
title: Pilot focused testing input with full patch access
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
peer_review_plan_hash: 7211ba315c2c10714b973f8cd35ffd65c46dc13cb39c701f32a48ba549cdfa11
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "Unstated bet that heavy-input calls are specialist calls"
    status: applied
    rationale: "Distinguished peer costs from unmeasured host work and added a pilot precondition."
    location: "Context"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "U3 consumes fields U1 does not produce"
    status: applied
    rationale: "U3 parses slice headers and resolves both full hashes."
    location: "U3"
  - finding_id: 1-3
    iteration: 1
    severity: P1
    title: "Indexer may run, and fail fatally, on the default path"
    status: applied
    rationale: "Made index use opt-in with explicit errors and a disabled control."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P1
    title: "EN35 count changes have no files, and run mode is not recorded"
    status: applied
    rationale: "Kept the EN35 schema unchanged. EN43 owns experiment labels."
    location: "U2"
  - finding_id: 1-5
    iteration: 1
    severity: P1
    title: "Behavioral comparison has no owning unit"
    status: applied
    rationale: "Moved paired behavior and seed scoring to EN43."
    location: "Technical design"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "Test seams say every specialist, U2 pilots one"
    status: applied
    rationale: "Restricted the input change to testing."
    location: "Test seams"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "U2 fuses selection, response schema and metrics"
    status: disagreed
    rationale: "The opt-in must launch with its coverage guard. Experiment counters moved to EN43."
    location: "U2"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Test path recognition and access check are underspecified"
    status: applied
    rationale: "Defined test paths, pre-dispatch hashing and access checks."
    location: "U2"
  - finding_id: 1-9
    iteration: 1
    severity: P2
    title: "Repeated-patch experiment is a separate lever from the goal"
    status: applied
    rationale: "Kept offline compression as a separate estimate with the same patch index."
    location: "U3"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "U2 coverage check never defines which unread paths are required"
    status: applied
    rationale: "Every indexed file is required for complete coverage."
    location: "U2"
  - finding_id: 2-2
    iteration: 2
    severity: P2
    title: "Indexer exit 1 policy is set in U1 but wired and untested in U2"
    status: applied
    rationale: "Added explicit fatal listing and disabled controls."
    location: "U2"
  - finding_id: 2-3
    iteration: 2
    severity: P2
    title: "U3 hash resolution fails on unstaged edits that U1 includes"
    status: applied
    rationale: "Hash unstaged content directly and check its prefix."
    location: "U3"
  - finding_id: 2-4
    iteration: 2
    severity: P2
    title: "Pilot precondition has no recorded outcome or stop scope"
    status: applied
    rationale: "Record the trace decision and limit a hold to U2."
    location: "U2"
  - finding_id: 2-5
    iteration: 2
    severity: P3
    title: "The title names all specialists but the pilot covers one"
    status: applied
    rationale: "Narrowed the title to the testing pilot."
    location: "global"
depth: standard
data_scale: small
---

# EN40. Pilot focused testing input with full patch access

## Context

In the post-tier sample, 19 of 113 Codex calls accounted for most recorded input. Those were peer calls. Host specialist usage is unknown. EN43 owns paired behavioral trials and their measurement. Test whether narrower starting material helps before changing coverage or model effort.

Part of the [workflow efficiency roadmap](../workflow-efficiency-roadmap.md). Requires EN35 measurement and EN37's review entry split. Compatible with EN39's stage boundary but does not depend on it.

## Requirements covered

The foundation has no assigned requirement IDs for this work. Use the unit scenarios and the [baseline](../../reviews/efficiency-baseline.md) to check the result.

Strategy: ST2, ST3, ST4, ST7

## Out of scope for this plan

No roster cuts, tighter global diff limit, change to risk detection or removal of plan goals. The blind peer never sees host findings. Lite, file targets and ad hoc reviews keep their current paths.

## Approach (high-level)

Index one canonical branch patch. Pilot focused input on the testing persona behind an evaluation-only opt-in. Compare a separate experiment for repeated shared skill diffs. Keep both off by default.

## Technical design

The full patch remains the source of truth. Correctness and the blind peer retain today's complete review scope and omission rules. Only the opted-in testing persona sees a compact full file list, its assigned hunks, a pointer to the full patch and the existing plan and commit context. Failure to select material restores ordinary inputs. Unreadable required inputs retain the current incomplete verdict.

## Test seams

Exercise a local patch indexer on temporary Git histories and run paired behavioral fixtures against unchanged and focused prompts. Score findings and explicit coverage separately from bytes.

## Implementation units

### U1. Index the canonical patch

- **Goal:** Identify every changed file or refuse a partial index.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* `ensemble-review-index --base REF --patch PATH [--plan PATH]` prints JSON with patch_sha256 and files containing path, old_path or null, start, end. Exit 0 for exact coverage, 2 for unsupported input, 1 for failed reads. Existing full path remains available.
- **Files:**
  - `skills/en-review/scripts/ensemble-review-index` (create)
  - `skills/en-review/references/persona-dispatch.md` (modify)
  - `tests/en-review/review-index.test.sh` (create)
- **Approach:** Document use only for the opt-in and offline experiment. Never run the indexer on the ordinary path. Capture the existing review scope from the merge base at the repository root including staged, unstaged and nonignored untracked files, excluding exactly the current plan as today. Check listing exit codes separately from empty output. Match NUL-delimited file records against patch blocks. Use zero-based byte offsets with exclusive end, in patch order. Preserve source and destination for renames. Treat binary, quoted or ambiguous paths, mismatched lists and unknown blocks as unsupported and return no index. A failed source listing must stop an opted-in review. Only exit 2 enables ordinary full fallback.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A staged edit, unstaged edit and untracked test produce three slices whose bytes reconstruct the patch.
  - *Edge case:* A deletion remains visible. A rename preserves both paths or selects full fallback.
  - *Error / failure path:* A binary or ambiguous block returns fallback. A failed Git listing is fatal even when stdout is empty.
- **Verification:** Run `./tests/run.sh -k review-index` and exercise the empty listing negative control from the Git listing learning.

### U2. Pilot scoped testing inputs

- **Goal:** Reduce duplication only where coverage can be established.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* Pilot testing responses add string arrays `reviewed_paths` and `unread_paths`. Only the pilot validates these. Existing results and public review envelope remain compatible.
- **Files:**
  - `skills/en-review/SKILL.md` (modify)
  - `skills/en-review/references/persona-dispatch.md` (modify)
  - `skills/en-review/agents/dimension-reviewer.md` (modify)
  - `skills/en-review/references/review-report.md` (modify)
  - `tests/lint/reviewer-fail-closed.test.sh` (modify)
  - `tests/en-review/testing-scope.test.sh` (create)
- **Approach:** Before U2 use one ordinary full review trace to confirm testing receives unrelated hunks and that host input or read bytes can be observed. Record the trace decision in the plan iteration log. If absent record U2 on hold and continue U1 and U3 only. Testing provides a narrow recognizable set of files. Only for full branch reviews with `ENSEMBLE_EVAL_FOCUSED_TESTING=1`, supply testing with the index and complete test blocks for paths with an exact tests, test or spec directory segment or a basename matching `\.(test|spec)\.[^.]+$`, case sensitive. Require a successful host read of the full patch with matching SHA256 immediately before dispatch and the existing reviewer readability check on entry. Retain full access and require checking corresponding changed production behavior. On index exit 1 stop as incomplete. On no recognized tests, index mismatch, missing access or unsupported input restore the full prompt before dispatch. Keep all other inputs intact. Require the pilot response to list reviewed and unread paths partitioning the index. Require every indexed file, including production paths. Reject unknown or missing paths, overlap or any unread required input as incomplete. Use EN35's existing incomplete count unchanged. EN43 records input mode and unread path counts per trial outside production analytics.
- **Risk:** high
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A multi-file fixture delivers all test blocks and the full index. Correctness and risk personas receive unchanged input.
  - *Edge case:* A production-only change uses the full path. Disabled mode matches existing prompts and never invokes the indexer.
  - *Error / failure path:* A listing error, unread production file, missing file or incomplete partition cannot count as clean. A changed patch hash disables selection.
  - *Integration:* A stale digest or failed host access selects full input. A failed reviewer read yields incomplete.
- **Verification:** Run `./tests/run.sh -k reviewer-fail-closed` and `./tests/run.sh -k testing-scope`. EN43 compares full and pilot cases on identical revisions with a missing test and an unrelated risk.

### U3. Test repeated patch compression offline

- **Goal:** Quantify how often identical skill copies make a meaningful difference.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* `tests/evals/repeated-patch --index PATH --patch PATH` prints original_bytes, candidate_bytes and groups as JSON. Exit 1 for invalid inputs. Evaluation only.
- **Files:**
  - `tests/evals/repeated-patch` (create)
  - `tests/evals/repeated-patch.test.sh` (create)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Read U1 slices. For each ordinary modification parse Git index lines and modes. Resolve the old blob uniquely with Git. Compute the new full ID with git hash-object on the live file and require its prefix to match the patch. Require regular modes, no create, delete or rename headers and complete resolved IDs. Skip missing or ambiguous metadata. Group only regular tracked files under skills with identical full pre-image and post-image blob IDs, modes and exact hunk bytes. Validate the live post-image and reject additions, deletions, renames and symlinks. Choose the lexically first path per group. Retain every path, its representative and both hashes in the comparison text. Count its UTF-8 bytes including mapping overhead. Skip a group unless smaller. Keep original patches for per-path caller checks. No runtime builder changes.
- **Risk:** low
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Three byte-identical copies produce one hunk and three mapped paths.
  - *Edge case:* Different modes, pre-images or a one-line hunk difference prevent grouping.
  - *Error / failure path:* A hash mismatch or unreadable file aborts comparison. An unstaged copy with a matching prefix qualifies. No gain returns original size.
- **Verification:** Run `./tests/run.sh -k repeated-patch`. Record byte differences and supporting group counts for repeated and unrelated fixtures in the eval ledger.

## Decisions, assumptions & risks

Keep the focused selection and coverage checks atomic so no pilot can run without its safeguard. U3 uses the same index to quantify a separate opportunity on peer inputs. Its estimate never counts toward the specialist result. A smaller prompt may shift cost to follow-up reads. Compare total provider input and cache counters within the same provider and full tier. Enable no default until EN43 shows fewer input tokens with every seeded defect found, unchanged false positives and no hidden gaps. If results are inconclusive remove the opt-in or keep it in evaluation only.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-13

- 1-1 Distinguished peer costs from unmeasured host work and added a pilot precondition.
- 1-2 U3 parses slice headers and resolves both full hashes.
- 1-3 Made index use opt-in with explicit errors and a disabled control.
- 1-4 Kept the EN35 schema unchanged. EN43 owns experiment labels.
- 1-5 Moved paired behavior and seed scoring to EN43.
- 1-6 Restricted the input change to testing.
- 1-7 The opt-in must launch with its coverage guard. Experiment counters moved to EN43.
- 1-8 Defined test paths, pre-dispatch hashing and access checks.
- 1-9 Kept offline compression as a separate estimate with the same patch index.

### Pass 2 on 2026-12-13

- 2-1 Every indexed file is required for complete coverage.
- 2-2 Added explicit fatal listing and disabled controls.
- 2-3 Hash unstaged content directly and check its prefix.
- 2-4 Record the trace decision and limit a hold to U2.
- 2-5 Narrowed the title to the testing pilot.

### Testing trace on 2026-12-13

Proceed with U2 for evaluation only. In an ordinary full host review on Claude Code of `e9e187b..8dcf218`, the testing reviewer read the branch patch in two tool results totaling 91,649 UTF-8 bytes, including the generated plan index and roadmap. The patch itself contained 86,902 bytes. This establishes observable input beyond tests. It does not establish savings. EN43 owns the paired behavioral comparison.
