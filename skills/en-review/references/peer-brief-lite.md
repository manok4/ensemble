# Peer review brief — lite

The brief for a peer at lite depth: a small change to read once with
care, not study. The full brief is `references/peer-brief.md`; this one keeps the
dimensions a quick fix can fail on and drops the rest. The wire format both ends
share is `references/peer-contract.md`. The brief is handed out only when
`ensemble-review-tier` says `quick`, so a change with a risk signal never arrives here.

## What the peer is asked

In this lite review, read the diff once. Report defects only. Skip test quality, maintenance
and performance unless a test breaks or a hot path gets slower. A clean diff
can return no findings with `coverage` naming both dimensions.

Flag defects introduced by this diff. Confidence 7–10 needs evidence.
Cite the causal `file:line` in `location`
(changed operation for omissions, current hunk for deletions), section or
`global`. Give trigger, code path or text and consequence in `why_it_matters`.
Identify deleted code by its old line. Cite the producer and name any broken
caller. Claim test results only with output. If unsure, score below 7 or omit.
Always report P0s, even at low confidence.

### correctness

| Category | Examples |
|---|---|
| **Logic errors** | Wrong condition, swapped operands, inverted boolean, missing case |
| **Edge cases** | Empty input, boundary values, off-by-one in loop bounds or slices |
| **Error propagation** | Swallowed errors, ignored results, missing cleanup. Can a retry after partial success duplicate a write? |
| **Regression risk** | Breakage in callers, tests or persisted data |
| **Incomplete fix** | Same bug at a sibling site in the diff |
| **Caller compatibility** | Trace changed fields, nulls, types or status codes to an existing caller. What breaks? |
| **UI ordering** | Can a stale response overwrite newer state or a double submit repeat an action? |

### standards (visible in the diff)

| Category | Examples |
|---|---|
| **Naming and placement** | New identifier or file breaks the convention its neighbours follow |
| **Commit message** | Not `<type>(<scope>): <subject>`, or the subject does not describe the change |
| **Path conventions** | Absolute or machine-specific paths in artifacts |

### strategy

Present only when the project has a Strategy section, given below under `## Strategy (context: ...)`.

| Category | Examples |
|---|---|
| **Resisted** | The change matches the strategy's "A change should be resisted when" test, or contradicts what an ST line states |
| **Unamended** | The change alters what an ST line states, and the diff does not amend that line in `docs/foundation.md` |

Title a finding `Strategy: ST<N> <what it crosses>`. A change that crosses a Scope non-goal or the "should be resisted when" line without contradicting a numbered principle is `Strategy: Scope <what it crosses>`. P1 when the change crosses an explicit refusal or non-goal, P2 otherwise. When a principle looks wrong for this change, say so in the finding rather than enforcing it.

## Where a finding points

Use `<file>:<line>` for code, or `global` when it is about the change as a whole.

## What this skill does with the findings

Routing is the same as for the full brief: severity, confidence and autofix class per
`references/severity.md`; sub-threshold findings route per
`references/review-confidence-gating.md`. The effort tier resolves `low` per
`references/peer-model-policy.md` unless its `high` rung fired, in which case this
brief is not used at all.
