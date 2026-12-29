# `/en-build` — contract for calling skills

Owned by `en-build`. Callers depend on this page, not on `SKILL.md`.

## Accepted invocations

| Form | Caller |
|---|---|
| `/en-build <plan-path> --orchestrated` | `en-conductor`, on the plan route |
| `/en-build <IDENT> --orchestrated` | `en-conductor`, on the plan route for a Linear issue, under `plan_store: linear` (D147) |
| `--unit U<N>` · `--from U<N>` | selection; universal safety gates still fire per unit |
| `--review cross\|peer\|none` · `--no-simplify` | post-build control; each outcome is recorded in the `review-verdict:` / `simplify-verdict:` trailers and the audit. No flag skips verification |
| `--orchestrated` | a caller is driving: the learning checkpoint never asks, no `manual` review finding is left open, and with no question tool a stop returns instead of asking |
| `--no-phasing` · `--dry-run` · `--finalize-only` · `--commit-wip` · `--re-baseline` | run control |

There is no flavor flag and no `--no-peer`: since D52 the host implements every
unit on every host, and the single post-build review is `/en-review`'s.

The plan must be at `status: open` (or `in_progress` when resuming). A caller
passing a `draft` plan gets a refusal or a recovery prompt, not a build.

## Non-interactive guarantee

**Not guaranteed, and this is deliberate.** Destructive and `gated: true` units
always stop for explicit confirmation, and **no flag disables that**. A caller
must either accept that a build can block, or verify the plan has no such units
first. With no question tool a gate is neither answered nor skipped: the build
returns `gate_required`. Everything else advances autonomously.

## Return

A build summary. Callers branch on:

| Field | Values |
|---|---|
| `simplify_pass` | `completed` · `not_applicable` · `failed` · `missing` |
| `branch_review_pass` | `completed` · `fallback_completed` · `failed` · `missing` |
| `verify_pass` | `verified` · `not-applicable` · `overridden` · `blocked` · `failed` · `stale` · `missing` (EN56). Only the first three hold |
| `learning_checkpoint` | `captured (N learnings)` · `intentionally_skipped` · `up_to_date` · `ci_environment` |
| `decided: U<N>: <question>: <choice>, over <alternative>` | one line for each `manual` review finding settled under `--orchestrated`, for the caller to report |
| audit verdict | `ok` · `failed` |
| `gate_required: U<N>` | no question tool reached the user at a safety gate; the unit did not run, and earlier units stay committed |
| `needs-decision: U<N>: <question>` | no question tool reached the user at another stop-and-ask; earlier units stay committed |
| `needs-decision: verify: <reason>` | a check could not run and nobody could answer; the work is committed with `verify_pass` still `blocked` or `missing`, so the audit fails. The same command, run again where the user can answer, starts at that check and repeats no simplify, review or passing suite |

**Branch on these exact spellings**, never the bare word `skipped`. A `missing`
or `failed` on any gate, and a `blocked` or `stale` `verify_pass`, makes the audit `failed` even when every unit is
covered, and blocks the ship hand-off.

## Authority envelope

Writes code, runs tests, and commits per unit on a feature branch. **Never opens
a PR** (that is `en-ship`), never modifies plan content beyond the lifecycle
status flip, never deletes outside a unit's scope, and never auto-commits or
auto-stashes on abort or Ctrl-C.

## Cost bounds

The branch-level model runs `en-simplify` and the Outside Voice review **once**
over the branch diff, not per unit. No unit class is an exception: destructive
and gated units are covered by the same branch-level review as every other unit
(D52). What they keep is the user confirmation at step 9a, which is not review.

Verification starts the product **once** per round, for the checks that are open
(`/en-qa --verify`), and the full suite runs once, after it. A suite that fails
runs again after the fix, unless the fix touched only test files, which are then
rerun alone (D158). A caller never needs to run `/en-qa` on what this returns.

## Recursion

Under `ENSEMBLE_PEER_REVIEW=true` the branch-level review at step 10.3 is
skipped, and the branch records a `review-verdict:` whose `reviewer` is
`recursion-guard-active`, so the evidence audit reads a reason rather than an
absence. Unit commits are unaffected: the host implements and commits every
unit either way, and no unit commit carries peer evidence under D52. It never
invokes itself.
