# `/en-qa` — contract for calling skills

What another skill may rely on. Owned by `en-qa`; a caller depends on this page,
never on `SKILL.md` internals and never on a file inside this directory.

## Accepted invocations

| Form | Caller |
|---|---|
| `/en-qa --verify [--base REF] [--plan PATH]` | `en-build`, `en-fix`, `en-resolve-pr` and `en-loop`. One verification by a fresh agent that cannot edit. Stage the reviewed work first. |
| `/en-qa` | `en-loop`'s Morning Review, as independent verification of the loop's branch |
| `/en-qa` | `en-conductor`, on the plan route, when the branch diff needs a browser |
| `/en-qa --browser --no-fix` | `en-fix` or an orchestrated `en-resolve-pr` repair passes the base and required B checks in the request. Return observations without editing. |
| `/en-qa --after-build ID` | `en-conductor` only, immediately after a successful Build. Verified proof may cover Phase 1. Browser and post-edit checks still run. |
| `/en-qa [--url <url>] [--browser \| --system-only] [--flow <name> \| --all-flows] [--driver <auto\|host\|playwright>] [--no-fix] [--deeper]` | a person |

This skill is model-invocable on purpose. A `disable-model-invocation: true`
flag would let only a person run it, and the callers above would have nothing
to invoke.

## Non-interactive guarantee

When a caller drives, this skill **never blocks**. The three pre-flow questions
a person would be asked, no URL found, no usable browser driver, no test
framework to bootstrap, each become a `Skip` with its reason, and the run
continues. Inside the flow window it pauses only for the five enumerated cases
in its autonomy contract, and a bug that needs judgment is reported, not
guessed. A caller may run it unattended.

## Return from `--verify`

The last line is `verify: <verdict>; checks: <p> pass, <f> fail, <b> blocked; runs: <n>; page: <path or none>`.
Verdicts are `verified`, `not-applicable`, `overridden`, `failed`, `blocked` and `missing`.
Only the first three mean the branch may go on. On `failed` the caller fixes the cause,
stages it, names the affected checks with `ensemble-verify-check record`, and calls again.
Before the last line come the checks that did not pass, with steps to reproduce them, and any
`recipe_fix: <recipe path>: <step>: <was>, <works>`. This mode applies none of them. It never
edits, never asks, and never runs lint, typecheck or the suite.

## Return

A QA report. Callers branch on these fields:

| Field | Values |
|---|---|
| system checks | `lint`, `typecheck`, `tests`: pass or fail; a failure stops the run before any flow |
| per flow | `Pass` · `Fail` · `Skip — <reason>`; **every flow selected for the run has one**, none is absent |
| Phase 2 | ran, or skipped with one named reason (no URL, no driver or the forced driver missing, confirmed isolation, `--system-only`) |
| bugs | each with root cause, fix commit, regression test; those past the per-run cap listed unfixed |
| impact undetermined | changed files no flow could be attributed to |
| evidence | `link: <url>` or `link: none: <reason>`, plus the run page's path; present whenever Phase 2 ran |

**Branch on these exact spellings.** An absent flow is the failure this shape
exists to prevent; do not read absence as a pass.

When Phase 2 runs, the local `.test-output/qa/<run-id>/` directory holds `index.html` and `flows.json`. The UTC directory name (`YYYYMMDDTHHMMSSZ`) matches `run_id`. The ledger lists each selected flow in `flows` with a distinct `id` and its `outcome`. Give Conductor the IDs selected before execution along with their results. Conductor requires a fresh page and a nonempty all-Pass ledger when browser work is required. Standalone QA still reports skips and reasons.

For each mandatory B scenario preserve its ID and exact `expected` text. Record a concrete `observed` result from the browser. For exact checks `observed` must equal the predefined `expected_value` string. For qualitative results supply a `comparison` explaining why the observation satisfies the expectation. Supply proof only for the complete assessed tree. No diagnostic, skipped or partial run satisfies a caller. The caller treats a rejected proof as failure.

## Authority envelope

Inherited from the caller. **Permitted:** edit source to fix a reproduced bug,
add its regression test, and commit each fix atomically as `fix(qa): …` on the
current branch; bootstrap the project's own test framework only with a person's
consent; write evidence (screenshots, one video per flow, the run page) under
the run's gitignored output dir and one symlink to it under `~/.ensemble/qa/`.
**Excluded:** pushing, opening PRs, installing a browser stack to make a
run possible, committing a guessed fix, and any edit outside a reproduced bug.
`--no-fix` narrows the envelope to reporting.

## Cost bounds

Phase 2 runs only for changes the detector classifies as able to change what a user sees or does in a browser,
or with `--browser`, and exercises only the flows the change reaches unless
`--all-flows` is passed. Fixes per run are capped (`qa.max_bugs_to_fix_per_run`,
default 5); the rest are listed. No peer subprocess and no learning prompt.

## Recursion

Under `ENSEMBLE_PEER_REVIEW=true` this skill exits without acting. It never
invokes itself and never invokes `/en-learn`; the learning checkpoint belongs to
`/en-build`.
