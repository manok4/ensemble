# Where Ensemble spends model time and context

Reviewed on 2026-12-13 at `546fbb1`. Local comparisons used Compound Engineering at `b1c12a37` and pstack at `a1940ee`.

**Keep Conductor. Start with expensive reviews and repeated verification.** Across nine recorded plan routes, child skills covered a median 96.2% of elapsed time. The clearest avoidable work is in QA, which runs the suite Build just proved. A small group of Codex review calls dominates the measured peer input. The logs cannot yet explain what those calls read.

## What the runs tell us

I read 910 unique finished runs in 64 local analytics files, spanning 2026-09-12 through 2026-12-12 UTC. File names include worktrees. The separate 2,816 guardrail events count hook firings, with no duration or model usage. I excluded them. I also separated 727 runs whose repo name does not start with `ensemble` for the application comparisons below.

### Review has a long tail

I used 2026-11-05 UTC onward to focus on runs after the review tier change landed in this checkout. Installed versions are unknown. Across 92 application reviews, 113 of 146 Codex peer events reported input tokens. I split those 113 at 500,000 tokens to inspect the largest calls. I would avoid using that threshold as a limit.

| Reported input per call | Calls | Total reported input | Median elapsed | Sum of elapsed seconds |
|---|---:|---:|---:|---:|
| Below 500,000 | 94 | 5,474,881 | 27 s | 3,554 |
| At least 500,000 | 19 | 30,147,728 | 134 s | 2,647 |

Those 19 calls accounted for **84.6% of reported input and 42.7% of elapsed peer seconds** among calls with token data. They occurred in 17 reviews. Thirteen calls were in reviews linked to Build. The other 33 calls with missing input took 1,964 seconds. The concentration also appears across the full period, with 26 of 211 measured calls accounting for 77.9% of input.

The [peer wrapper](../../skills/en-review/scripts/ensemble-peer-invoke) takes usage from the last Codex `turn.completed` event and omits the separate cached-input count. These figures do not measure unique context, billable tokens, or end-to-end delay. Parallel reviewers can overlap. Repeated reads, large diffs, long plans and cache reuse are hypotheses to test. A hard limit based on these figures could cut off the most valuable reviews.

**Independent review earns its place.** Across the full period, 54 of 66 application reviews linked directly to Build recorded the finding breakdown. Of those 54, 36 reported peer-only findings, 51 host-only, and 35 both. For Fix, 5 of 39 scored reviews reported peer-only findings. The modes, change mix and time periods differ. A single-source review cannot establish what another reviewer missed. The rollup also cannot tell which source found an accepted P0 or P1. Keep the blind peer and the script's risk escalation while measuring that distinction.

### Most Conductor time overlaps child stages

Of 15 runs, nine recorded a plan route, two a fix, one a brainstorm and three no route. For each plan route I joined direct children by `parent_run_id`, clipped their timestamps to the parent interval and counted overlapping time once. Eight of nine had at least 90% coverage. One had 23.4%, with 62,597 seconds outside recorded children. The cause is unknown. One run's child count exceeded the number of linked rows.

This small sample includes Ensemble itself and one stopped plan route. It gives no measure of the extra context a child inherits. In particular, [Conductor](../../skills/en-conductor/SKILL.md) runs stages in session on Codex and Antigravity. Claude Code can use fresh agents for eligible stages. Optimizing handoffs can still save input even when dispatch itself is quick.

## How much instruction text travels with a task

I counted each UTF-8 file once with `tiktoken` 0.14.0 and `o200k_base`, including frontmatter. This is a consistent unit for comparing text. Actual host usage depends on which files are read, repetitions, caching and agent placement.

| Example route | Entry files included | Tokens |
|---|---|---:|
| Direct improvement | Fix, Review, Ship | 17,727 |
| Same change through Conductor | Add Conductor | 22,594 |
| Bug through Conductor | Add Debug to the preceding route | 26,447 |
| Planned change | Conductor, Plan, Build, Simplify, Review, Ship | 33,703 |
| Planned UI change with learning capture | Add QA and Learn | 43,620 |
| Same with one PR feedback pass | Add Resolve PR | 48,035 |

These examples assume one invocation per listed skill. Brainstorm is a separate 5,346-token entry. Conductor stops there for exploratory work. Fix can request a second review. Simplify, QA, Learn and PR repair have conditions. The table excludes references, agent instructions, project files, tool results and generated output. The 18 entry files total 87,748 tokens on disk. Charging every request that amount would overstate the problem.

### What to borrow from the other projects

| Local checkout | Entry files | Median tokens | Useful pattern |
|---|---:|---:|---|
| Ensemble | 18 | 4,707 | Evidence on disk, tiered review and a resumable trail |
| Compound Engineering | 39 | 1,650 | A short ordered procedure with an explicit exit before deeper review |
| pstack | 60 | 303.5 | A router opens the playbook for the current task |

The medians reflect different jobs. In Compound Engineering, `skills/ce-code-review/SKILL.md` has 1,690 tokens. Add the two references before its Lite exit and it reaches 11,143. The 1,664-token `ce-plan` plus the nine references named in steps 1 through 8 and handoff reaches 41,223 before the renderer. Likewise, Ensemble's 6,748-token Review plus just `host-detect`, `peer-model-policy`, `persona-dispatch`, `mutation-protocol` and `review-report` totals 20,395 if read in full. Moving required text to another file can hide it from a size test.

In pstack, `skills/poteto-mode/SKILL.md` is 3,649 tokens and its Feature playbook adds 591 before any principles or workers. Borrow the small playbook and file pointers. Its mandatory delegation and alternative implementations on some tasks would add work to a straightforward fix.

## Changes I would make, in order

1. **Measure the expensive calls where they happen.** Extend [run metrics](../../skills/en-build/scripts/ensemble-run-metrics) with peer pass purpose, review mode and tier, prompt bytes split by brief, plan and patch, omitted file count, cached input, tool turns and elapsed time where available. Keep missing fields null. Track accepted findings by severity and source, plus incomplete coverage. Separate model work, test time and CI waiting. Keep only counts and enums in the rollup. No source, prompts or comments. Tag test runs explicitly. I found 25 copies of the [test fixture](../../tests/lint/peer-isolation.test.sh) token pair 55,102 in and 78 out in Ensemble's own data despite [runner isolation](../../tests/run.sh). The entry path is unknown.

2. **Reuse Build's proof in QA.** [Build](../../skills/en-build/references/post-build-protocol.md) records the full suite, lint and typecheck. [Ship](../../skills/en-ship/SKILL.md) checks that receipt. [QA phase 1](../../skills/en-qa/SKILL.md) unconditionally runs the checks again. Start with QA immediately after a successful Build in the same checkout. Bundle the same receipt verifier in QA under the existing parity rule. Require a fresh Build receipt for the exact inputs, expected base, dependencies, check set and equivalent environment. On any doubt, run all checks. Reject targeted-only proof. Keep browser flows, regression tests after edits and CI independent. Five of nine plan routes recorded QA as successful. Actual receipt eligibility and minutes saved are unknown.

3. **Make the review input fit its job.** Keep [tier selection](../../skills/en-review/scripts/ensemble-review-tier), independent correctness review and every risk-triggered specialist. The default [post-build path](../../skills/en-build/SKILL.md) can send the branch through three simplifiers, four standing reviewers and a peer before conditional reviewers. Give specialists a file index, relevant hunks and direct access to the complete patch. Preserve whole-change coverage for correctness and the blind peer. Keep the plan's goals, scenarios, decisions and risks available. Require explicit coverage gaps. Test a single combined simplifier on routine changes before reducing any reviewer roster. That would remove two of eight dispatches on a branch with no conditional reviewers or learning lookup. Parallel execution means the time saving could be much smaller.

4. **Let scripts handle repeatable decisions.** Extend [the trail helper](../../skills/en-conductor/scripts/ensemble-conductor-trail) to return the next valid stage, saved flags and evidence paths after checking branch and head. Keep user intent, risk overrides and approvals visible. Load Fix outcomes and Resume only on those paths. Those two sections occupy 1,054 of Conductor's 4,867 tokens. Have Review resolve effective peer flags and effort in one call after risk detection. Defer peer invocation details on host-only runs, with an explicit path back on escalation. Keep the [unit loop's bounded reads](../../skills/en-build/references/unit-loop.md) across stages. Pass paths to the design, plan, receipts and QA evidence with a short summary. Reuse prior research only when it answers Plan's actual questions.

5. **Pass PR feedback by reference.** [Ship step 13](../../skills/en-ship/SKILL.md) and [Resolve PR step 4](../../skills/en-resolve-pr/SKILL.md) both fetch comments. Save the first result locally and pass its path and trusted item IDs. Revalidate the PR head, changed comments, author trust and resolution state before acting. Comments can change without a push. Refetch on uncertainty. Preserve the six verdicts, fresh checks after pushes and the repair limit. Leave polling in the existing watch script.

### A measured optimization for this repository

I replayed [the peer prompt builder](../../skills/en-review/scripts/ensemble-build-peer-prompt) locally on `546fbb1^..546fbb1`, excluding the completed EN34 plan from the patch. I passed the plan separately without frontmatter or iteration log, used the commit subject as goal and Ensemble as project context. No model reviewed this replay.

| Input | Prompt tokens |
|---|---:|
| All 62 file patches | 80,590 |
| Existing 100,000-byte setting, 26 patches inline | 39,790 |
| Same selection, eight duplicate patches represented by path and blob IDs | 31,937 |

The last row is an in-memory experiment. It saved **7,853 tokens, or 19.7%**, on a change with many identical copies. I grouped regular files under `skills/` only when old and new Git blobs, modes and hunk text matched. Each repeated copy retained its path, representative and both full blob IDs. Keep per-path caller checks and the complete patch available. Only pursue this if repeats are common. It preserves self-contained installation. A lower global diff limit alone can shift work to file reads.

## How to tell whether the changes help

Use [the behavioral cases](../../tests/evals/README.md) for quick, raised and security reviews, clean diffs, risk overrides, and UI versus backend routing. Add a large multi-file change, stale QA proof and a comment edited on an unchanged head. Compare the same revisions, hosts, model settings and cache conditions across repeated trials. Change one thing at a time.

Report median and p90 elapsed time, input split by cache status, reviewer calls, duplicate suite runs and compactions per route. Include failed and stopped runs. Reject a change that misses a seeded critical finding, skips a required approval or browser flow, accepts stale evidence, or labels partial coverage complete. Track false positives on clean changes too.

Keep the existing [per-file budget](../../tests/lint/skill-size.test.sh). Add route totals including required references to the evaluation report before choosing a limit. The current rollups retain only the last test selection. Only one of 336 runs with a selection has a positive total. They cannot establish how much test selection saved.
