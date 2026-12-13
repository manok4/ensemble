---
type: plan
plan_type: improvement
plan_id: EN37
title: Load only the instructions a route needs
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
peer_review_plan_hash: 685044bee48ea0ae65be03ea7a68047777a196103203c3414235e8cb07be5d97
peer_review_resolutions:
  - finding_id: 1-1
    iteration: 1
    severity: P1
    title: "Byte savings are checked against a hand-edited manifest"
    status: applied
    rationale: "Check mandatory and conditional reads transitively and reconcile observed traces."
    location: "U1"
  - finding_id: 1-2
    iteration: 1
    severity: P1
    title: "Manifest and output schema undefined for nested skills"
    status: applied
    rationale: "Defined nested subtotals and repeated reads."
    location: "U1"
  - finding_id: 1-3
    iteration: 1
    severity: P2
    title: "ledger.md missing from U1 Files"
    status: applied
    rationale: "Listed the existing ledger."
    location: "U1"
  - finding_id: 1-4
    iteration: 1
    severity: P2
    title: "Baseline cases do not cover routes U2 and U3 compare"
    status: applied
    rationale: "Added the missing comparison cases."
    location: "U1"
  - finding_id: 1-5
    iteration: 1
    severity: P1
    title: "Peer options helper contract contradicts legacy alias support"
    status: applied
    rationale: "Defined precedence, emitted variables and legacy key behavior."
    location: "U3"
  - finding_id: 1-6
    iteration: 1
    severity: P2
    title: "New helper and resolution-timing change fused with text relocation"
    status: applied
    rationale: "Separated option resolution from deferred peer instructions."
    location: "U3"
  - finding_id: 1-7
    iteration: 1
    severity: P2
    title: "Unstated bet that edited files are single-copy"
    status: applied
    rationale: "Identified skill-specific copies."
    location: "global"
  - finding_id: 1-8
    iteration: 1
    severity: P2
    title: "Targeted verification misses tests that grep moved clauses"
    status: applied
    rationale: "Kept moved clause assertions and a full-suite check."
    location: "global"
  - finding_id: 1-9
    iteration: 1
    severity: P2
    title: "EN36 ordering not recorded as a U2 dependency"
    status: applied
    rationale: "Recorded EN36 U3 and preserved the proof boundary."
    location: "U2"
  - finding_id: 1-10
    iteration: 1
    severity: P2
    title: "Keep or revert rule depends on undefined terms"
    status: applied
    rationale: "Chose explicit ordinary routes and an equal-weight regression check."
    location: "Decisions, assumptions & risks"
  - finding_id: 1-9
    iteration: 2
    severity: P2
    title: "EN36 U3 dependency and after-build rule live only in Context"
    status: applied
    rationale: "Bound U2 to the EN36 handoff."
    location: "U2"
  - finding_id: 2-1
    iteration: 2
    severity: P2
    title: "Exception list location and dynamic-pointer rule unspecified"
    status: applied
    rationale: "Defined literal and dynamic pointer controls and manifest keys."
    location: "U1"
  - finding_id: 2-2
    iteration: 2
    severity: P3
    title: "U3 lists route manifest and byte deltas but moves no text"
    status: applied
    rationale: "Kept U3 focused on option resolution."
    location: "U3"
  - finding_id: 2-3
    iteration: 2
    severity: P3
    title: "Observed-run reconciliation is manual but sits in a test-first scenario"
    status: applied
    rationale: "Moved live observation to manual verification."
    location: "U1"
depth: standard
data_scale: small
---

# EN37. Load only the instructions a route needs

## Context

Conductor carries Fix outcomes and resume rules on every path. Review loads peer instructions on paths that never call one. A smaller entry file can still cost more if it forces extra reads.

Part of the [workflow efficiency roadmap](../workflow-efficiency-roadmap.md). Base measurements on EN35. U2 requires EN36 U3. Keep the immediate `--after-build ID` rule in the entry.

## Requirements covered

The foundation has no assigned requirement IDs for this work. Use the unit scenarios and the [baseline](../../reviews/efficiency-baseline.md) to check the result.

Strategy: ST2, ST3, ST4, ST7

## Out of scope for this plan

Keep the existing skill names, descriptions, routes, tier policy, host roster and peer brief. No global prompt compression or new runtime dependency.

## Approach (high-level)

Measure the complete required reading for representative routes. Move only conditional instructions into local references with explicit triggers. Pilot Conductor and Review first. Apply the same rule to other skills only after a measured win.

## Technical design

Use a test-only manifest of ordered read events per case. Count repeated reads, the entry file and every required reference. Report nested skills separately and a summed route total. Treat these bytes as a reproducible estimate. Check real tool reads in a small sample to catch omissions. Preserve the original entry and reference list at the comparison revision.

## Test seams

Run static path and byte checks, existing skill contract tests and isolated behavioral comparisons. Keep the current 26,624 byte per-entry guard and all existing tighter pins.

## Implementation units

### U1. Account for required reads

- **Goal:** Compare complete reading paths before and after moving instructions.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* `tests/evals/route-bytes --json` returns `{cases:{name:{reads:[{skill,path,bytes}],by_skill:{skill:bytes},total_bytes}}}`. Include nested entry files and repeated reads in the route total. New offline tool with no runtime calls.
- **Files:**
  - `tests/evals/route-bytes` (create)
  - `tests/evals/route-reads.json` (create)
  - `tests/evals/route-bytes.test.sh` (create)
  - `tests/evals/README.md` (modify)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Use Python standard library. Map case names to ordered arrays of `{skill,path}` records with repository-relative paths under skills. Include fresh plan with and without UI, Fix success, clean and edited reroutes, resume, resumed Fix, ordinary full cross review, report-only, quick review, explicit host, raised full and peer fallback. Trace from the current instructions, including mandatory references before each exit. Count each read in bytes and report by file. Reject empty cases, missing entries, paths outside skills and unreadable files. Walk literal reference pointers transitively from each entry. Default to mandatory. Use manifest keys `cases` and `conditional_edges`. Each edge has source, target and cases array. Backticked or linked references/ paths are literal pointers unless they contain a variable or glob, which must resolve to a listed edge for that case. Fail on missing required reads, out-of-route conditional reads or unknown dynamic pointers. Prevent cycles by tracking visited edges separately from read counts. Freeze the pre-change report in the evaluation ledger before U2.
- **Risk:** low
- **Category:** observability
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* A 100 byte entry plus a 40 byte file read twice totals 180.
  - *Edge case:* Moving 40 bytes into a mandatory reference saves zero.
  - *Error / failure path:* Deleting a mandatory pointer target from a manifest fails. An unknown variable pointer, a missing literal reference and a symlink escaping skills both return nonzero.
  - *Integration:* Conductor calling Plan has separate skill subtotals that sum to the route total.
- **Verification:** Run `./tests/run.sh -k route-bytes` and manually compare one isolated Plan and Fix trace each via `tests/evals/run-behavioral` with the manifest. Record the baseline and reconcile any unexplained reads in `tests/evals/ledger.md`.

### U2. Split rare Conductor branches

- **Goal:** Keep Fix and resume details off the fresh plan route.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Files:**
  - `skills/en-conductor/SKILL.md` (modify)
  - `skills/en-conductor/references/fix-outcomes.md` (create)
  - `skills/en-conductor/references/resume.md` (create)
  - `tests/lint/en-conductor.test.sh` (modify)
  - `tests/lint/en-conductor-gate-contracts.test.sh` (modify)
  - `tests/evals/route-reads.json` (modify)
  - `tests/evals/ledger.md` (modify)
- **Approach:** U2 depends on EN36 U3. Keep the immediate `--after-build ID` rule in the entry. Read resume only for `--resume` before opening a new run. Read Fix outcomes on every Fix result, including a resumed Fix. Keep first-match routing, restrictions, preflight, questions and stage gates in the entry. Retarget assertions to follow the conditional pointer and prove the pointer itself is mandatory. Carry all seven outcomes and preserve the EN36 handoff. Compare against U1.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Fresh plan retains the immediate QA proof pointer, omits both references and reads fewer bytes.
  - *Edge case:* A resumed Fix loads both and retains `--no-ship`. All seven result forms still route identically.
  - *Error / failure path:* Missing saved options or a missing required reference stops before dispatch.
  - *Integration:* A clean reroute reaches Plan once. An edited reroute stops with the user's edits.
- **Verification:** Run `./tests/run.sh -k en-conductor`, route byte tests and trigger ranking. Compare every affected route and reconcile observed reads on fresh plan and resumed Fix.

### U3. Resolve peer options once

- **Goal:** Resolve effective flags once after risk detection, keeping the existing instruction layout.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* `ensemble-review-peer-options --inferred LEVEL [--effort LEVEL]` emits the shell-escaped `PEER_MODEL` and `PEER_EFFORT` from `ensemble-peer-flags` plus `RESOLVED_EFFORT` with the selected level. Accept low, medium, high or xhigh. Invalid arguments exit 2. Existing helpers remain callable.
- **Files:**
  - `skills/en-review/SKILL.md` (modify)
  - `skills/en-review/references/peer-model-policy.md` (modify)
  - `skills/en-review/scripts/ensemble-review-peer-options` (create)
  - `tests/lint/en-review-peer-default.test.sh` (modify)
  - `tests/lint/en-review-lite.test.sh` (modify)
  - `tests/lint/review-peer-options.test.sh` (create)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Keep tier selection, risk detection, recursion and mode precedence in the entry. Resolve model and effort once after detection by composing the existing host, config and peer flag helpers. Use sibling `ensemble-detect-host` and `ensemble-config-get`. Preserve flag over `peer_effort_<peer>` over inferred effort. Legacy aliases refer to config keys only. Carry the existing step 2b legacy key lists, validation and model precedence into this helper. Peer invocation still owns degraded reasons. Keep host persona setup independent. Record only the entry byte change from replacing step 2b.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* An explicit low flag beats inferred high. Without a flag, configured medium beats inferred high. Legacy peer_effort_override selects high when the new key is absent.
  - *Edge case:* A raised cross review resolves once with the final risk and explicit effort. An ordinary full run matches prior flags on each host.
  - *Error / failure path:* Report-only and recursion never launch peers. Unsupported settings follow existing fallback or refusal with a visible reason.
  - *Integration:* Inferred extreme exits 2. The independent peer still receives its complete brief.
- **Verification:** Run `./tests/run.sh -k en-review`, `./tests/run.sh -k review-peer-options` and skill size tests. Compare raised and clean behavioral cases.

### U4. Load peer execution instructions conditionally

- **Goal:** Reduce quick and host-only reading while keeping escalation available.
- **Requirements covered:** none (requirements pending)
- **Dependencies:** U3
- **Files:**
  - `skills/en-review/SKILL.md` (modify)
  - `skills/en-review/references/peer-execution.md` (create)
  - `tests/lint/en-review-lite.test.sh` (modify)
  - `tests/lint/en-review-peer-default.test.sh` (modify)
  - `tests/evals/route-reads.json` (modify)
  - `tests/evals/ledger.md` (modify)
- **Approach:** Move peer invocation and retry instructions only. Load them on final peer-on or escalation. Keep the tier and risk rules and all host setup in the entry. Retarget clause tests and assert trigger order. Update the route manifest and compare against U1.
- **Risk:** medium
- **Category:** other
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* Quick and explicit host stay host-only, omit the peer reference and cost fewer bytes.
  - *Edge case:* A raised cross review loads it once after detection and delivers the full brief.
  - *Error / failure path:* Removing the escalation pointer fails the routing test. Report-only never dispatches a peer.
- **Verification:** Run `./tests/run.sh -k en-review`, compare observed quick and raised reads and record route deltas.

## Decisions, assumptions & risks

Use pointers like pstack and early decisions like Compound Engineering. Their entry sizes alone undercount required work. Retain each extraction only when the ordinary path reads fewer bytes and every conditional fixture reaches the correct gate. Record any growth on exceptional paths and restore the previous text if the equal-weight total across the listed cases grows. Require individual savings on fresh plan and quick review. Record both deltas in the ledger. These fixtures do not establish production frequencies. The two entry files and peer-model-policy are skill specific. Before each move search tests for the moved clauses and follow the new pointers in affected assertions. Run the full suite before commit.

## Tracked debt

None claimed.

## Iteration log

### Pass 1 on 2026-12-13

- 1-1 Check mandatory and conditional reads transitively and reconcile observed traces.
- 1-2 Defined nested subtotals and repeated reads.
- 1-3 Listed the existing ledger.
- 1-4 Added the missing comparison cases.
- 1-5 Defined precedence, emitted variables and legacy key behavior.
- 1-6 Separated option resolution from deferred peer instructions.
- 1-7 Identified skill-specific copies.
- 1-8 Kept moved clause assertions and a full-suite check.
- 1-9 Recorded EN36 U3 and preserved the proof boundary.
- 1-10 Chose explicit ordinary routes and an equal-weight regression check.

### Pass 2 on 2026-12-13

- 1-9 Bound U2 to the EN36 handoff.
- 2-1 Defined literal and dynamic pointer controls and manifest keys.
- 2-2 Kept U3 focused on option resolution.
- 2-3 Moved live observation to manual verification.
