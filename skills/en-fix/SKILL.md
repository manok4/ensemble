---
name: en-fix
description: "Take one change that needs no plan, a bug fix or an improvement of any size, from request to PR: /en-debug diagnoses bugs, a test-first change, /en-review at the depth a script sets, then /en-ship. Trigger phrases: 'en-fix', 'fix this bug', 'make this change', 'no plan needed'."
---


# `/en-fix`

> **Running a bundled script.** Anchor every call to this skill's own directory: `SKILL_DIR="<absolute path of the directory containing this SKILL.md>"; bash "$SKILL_DIR/scripts/<name>"`. The trailing `;` is load-bearing. See `references/script-invocation.md`.

One change that needs no plan, a bug fix or an improvement, from request to a reviewed PR. `references/plan-or-fix.md` says what needs one; that work belongs to `/en-plan` and `/en-build`, and this skill hands it back the moment one of its conditions holds, unless the user lifts a risk surface (`## Risk override`).

> **It pushes and opens a PR.** It runs when a person asks or when `/en-conductor` invokes it; any other skill suggests it to the user.

> **The only writer of plan-free changes (D124).** `/en-debug` diagnoses and never edits; this skill makes the change. A bug restores behaviour everyone agrees is correct, so `/en-debug` diagnoses it first. An improvement changes behaviour that works as designed; there is nothing to diagnose, and the user's request is the decision D62 says `/en-debug` must not make on its own.

> **Invoking other skills.** Resolve each sub-skill name against the host's available-skills list (some platforms namespace them, e.g. `ensemble:en-review`) and match a listed entry verbatim before invoking. Pass words, never a host substitution such as `$ARGUMENTS`, which expands to empty on Codex (D70).

## Invocation

`/en-fix <request>`. The request is one of:

| Input | Intake |
|---|---|
| Free text, or nothing | The words, or the problem the current conversation settled |
| `<file>:<line>` | Read that location and the behaviour around it |
| A Linear identifier (`ABC-123`) | Load the Linear MCP tools; `get_issue` for the title, description and labels, and `list_comments` for the thread |
| `TD<N>` | That entry under `## Open` in `docs/plans/tech-debt-tracker.md` |

| Flag | Effect |
|---|---|
| `--no-watch` | Passed to `/en-ship`, which then opens the PR and stops |
| `--auto-merge` | Passed to `/en-ship` only when given here; off by default |
| `--orchestrated` | A caller is driving, and every stop returns instead of asking. See `## Orchestrated` |
| `--no-ship` | Under `--orchestrated`, stop after the Receipt gate and return `ready` |
| `--decision "<question>: <answer>"` | Under `--orchestrated`, continue a `needs-decision` return. See `## Orchestrated` |

## Process

1. **Preflight.** If `ENSEMBLE_PEER_REVIEW=true`, stop: this skill never runs inside a peer subprocess. Resolve `$QUESTION_TOOL`: `AskUserQuestion` on Claude Code (a deferred tool; preload it via `ToolSearch`), `request_user_input` on Codex, `ask_question` on Antigravity. Read the Test, Lint and Typecheck commands from `AGENTS.md`. Then `bash "$SKILL_DIR/scripts/ensemble-run-metrics" start --skill en-fix`. Fix opens a ledger and the skills it invokes record as children. Metrics never block Fix. Read `references/run-metrics.md` only to diagnose recording failures or inspect the schema.
2. **Intake.** Turn the request into a problem statement: the user's words plus whatever an identifier resolved to (the issue's title, description and comments, or the tracker entry). An issue or `TD<N>` that does not exist stops the run and names it.
3. **Triage.** Make three calls and state them to the user in one line before any work.
   - **Bug or improvement.** The user's explicit word ("this is an improvement") beats a Linear `Bug` label, which beats your own call from the description.
   - **Does it need a plan?** Test it against `references/plan-or-fix.md`, and count any risk signal in `references/diff-signal-detection.md` as a risk surface, matched the way that file says. There is no line, file or commit count; a rename across eight files needs no plan. If a condition holds, name it, suggest `/en-plan`, and stop; a risk surface is the one condition the user can lift (`## Risk override`). If the request carries unrelated concerns, name each as its own `/en-fix <concern>` and stop.
   - **Is it ambiguous?** More than one reasonable reading of what should change. Mark it; the Understand step confirms an ambiguous improvement before editing.
4. **Branch.** Refuse to start while tracked files carry uncommitted edits: `/en-ship` stages every tracked modification, so they would ship with this change. Ask the user to commit or stash them. On the default branch, create a branch: `<IDENT>-<slug>` for a Linear issue (the `/en-build` pattern), `TD<N>-<slug>` for a tracker entry, `fix-<slug>` otherwise. Nothing reads a branch name from Linear. Then **record the pre-fix scope** before touching anything: `HEAD` as `FIX_BASE=$(git rev-parse HEAD)`, and the untracked files already present. Keep a running list of fix-owned files; it is the only way to tell your new files from the user's afterwards.
5. **Understand the change.**
   - **Bug:** invoke `/en-debug` with the user's words plus the resolved issue or tracker text, per its contract. It asks nothing and returns a `verdict`. Only `convergent` proceeds. On `divergent`, `design-problem` or `unresolved`, show the diagnosis, make no edit, and stop; on `design-problem`, also suggest `/en-brainstorm`.
   - **Improvement:** no `/en-debug`, because nothing is broken to trace. Print a three-line spec: the change, the test that proves it, and the files. Ask for confirmation only when triage marked the request ambiguous. If the work turns up behaviour that is actually broken, invoke `/en-debug` on it then, under the same rules.
   - State each check the finished change must pass, and the result to expect, in the diagnosis or the three-line spec: `B<N>` for one seen in a browser, traced with the shared detector from triage, `C<N>` for any other, one of them starting `Break: ` and trying to break the change. The Verify step runs them. Browser impact alone does not require a plan.
   - **Choices.** On either path, before the Change step, print a line for each choice made without asking the user: the answer taken, and whether the request settled it or you did.
6. **Change, test-first.** Write a failing test that captures the bug or the new behaviour, and have the receipt script watch it fail: `bash "$SKILL_DIR/scripts/ensemble-verification-receipt" red --test <path> --since "$FIX_BASE" -- <targeted test command naming <path>>`. Exit 1 `red-test-passed` means the test does not capture the bug, so rewrite it; `red-test-not-run` means the command is wrong, not the test. Confirm it fails for the right reason. Make the minimal change, with no drive-by refactors, and confirm the test passes. When the change calls a library API this repo does not already use that way, check it against current docs first and cite it in a `Docs:` trailer (`references/docs-grounding.md`). Work in the order a reviewer should read it: a part that stands alone, such as a refactor that makes room for the change, is committed per the Commit step once its checks pass and Triage's plan check holds on the diff so far, before the next part starts. Run the targeted tests, lint and typecheck, then self-review the diff.
   - **A failing test may be asserting behaviour that is correct.** Before changing an existing assertion, establish that it encodes the bug and not a decision. When that is unclear, stop and ask.
   - **On a failed attempt**, explicitly invalidate the current theory before forming the next. No retry variants.
   - **Three failed attempts is a signal about the design, not a reason for a fourth.** Stop, say so, and suggest `/en-plan`.
7. **Risk re-check.** Run Triage's plan check again on the actual diff since the pre-fix `HEAD`: a migration or a contract change can surface only once the code exists. If it trips on anything an override does not name, stop with the change uncommitted, name the condition, and suggest `/en-plan`.
8. **Commit.** Conventional Commits of the fix-owned files only, never `git add -A`. A risk override's commit carries its `Risk-Override:` trailer. One is the default; split only where the Change step committed a part that stands alone. A Linear request puts `Fixes <IDENT>` in the last commit's body so Linear's GitHub integration links and closes the issue; this skill writes no Linear state or comments. A `TD<N>` request moves that entry from `## Open` to `## Resolved` in the last commit.
9. **Review.** Invoke `/en-review --mode headless`, passing no depth flag and no target. `ensemble-review-tier` sets the depth from the branch diff against the default branch, the only target its post-review check writes a receipt for. The tier sets how deep the review goes, never the route, and the final report states its `review_tier:` line. A risk override is the one exception: invoke `/en-review --cross --mode headless`, still with no target. Headless mode applies `safe_auto` findings itself and leaves them uncommitted. **At most two rounds.**
   - **Round 1.** A P0 stops the run here. If P1 findings are open, apply them, and apply any `gated_auto` fix you agree with; never a `conflicting` finding, and a `manual` one that encodes a decision goes to the user instead. If anything was applied, by the review or by you, commit every review edit as `fix(review): <subject>` and run round 2. Otherwise go to the Verify step.
   - **Round 2.** Apply nothing yourself. A P0, or a P0 or P1 still open, stops the run here: report the findings and suggest `/en-plan`, since two blocked rounds mean the change needed a plan. Report any P2 or P3 findings left; `/en-ship` commits the round's `safe_auto` edits. When the run will not ship, commit them as `fix(review): <subject>` before the Verify step.
   - Whenever the review's edits changed the diff, run the Risk re-check again on it.
9a. **Verify**, even under `--no-ship` or without a remote. Commit or stage every review edit by path, then invoke `/en-qa --verify --base <default branch>`, with the request as the source of what should happen. A fresh agent runs the change and cannot edit it.
   - **Before it, record what Understand said should happen:** `"$SKILL_DIR/scripts/ensemble-verify-check" record --base <default branch>`, per `references/verify-check.md`. For a bug, the first check repeats the reported steps. Skip this when only documents or tests changed.
   - **`verified`, `not-applicable` or `overridden`:** go to the Receipt gate.
   - **`failed`:** fix the cause with a regression test that fails without it, commit both as `fix(qa): <subject>`, `record` with `affected` naming each check the fix can reach, or `"all"` when unsure, and verify again. That runs only those. A second failure stops the run.
   - **After such a fix,** run the Risk re-check, then the Review step's command once more. That pass writes the receipt the next gate reads, and is outside the two-round limit. A P0 or P1 it leaves open stops the run. If its own edits change app code, commit them, `record` the affected checks and verify those.
   - **`blocked` or `missing`:** show each check and its reason, and ask once: clear the cause and verify again, accept it, or stop. To accept, pass the user's own words to `override --words`, with `--unverified` for `missing`. Never write those words yourself, and never accept a `failed` check. With no answer the change is not done: it neither ships nor returns `ready`.
   - **A `recipe_fix:` line:** when that extra review is about to run, correct the recipe and commit it first. Otherwise copy the line into the final report, because a commit here would cancel the receipt.
10. **Receipt gate.** Run `eval "$(bash "$SKILL_DIR/scripts/ensemble-review-tier" --base <default branch>)"` on the final diff, then `bash "$SKILL_DIR/scripts/ensemble-verification-receipt" verify --requires lint,typecheck,targeted_tests,red_test,review_$REVIEW_TIER --since "$FIX_BASE" --json`, dropping `lint` or `typecheck` when `AGENTS.md` declares no command for it, and `red_test` with `--since` only when triage classified the request as behaviour-preserving, which the report states as `red_test: not-required (behaviour-preserving)`. On `red-test-changed` after a review edited the test, re-record it against the pre-fix sources, which are already committed: `git checkout "$FIX_BASE" -- <fix source files>`, run `red` again, then `git checkout HEAD -- <fix source files>`. This skill writes no receipt, so one valid for the current tree was written after the last edit, by `/en-review`'s post-review check. Under a risk override, require `review_full` in place of `review_$REVIEW_TIER`. A non-zero exit stops the run: do not invoke `/en-ship`. A refusal naming `review_<tier>` means the diff was reviewed below its tier, often because it grew during review: name the next commands, `/en-review --mode headless` (`--cross` under a risk override), then this step again, then `/en-ship` only on exit 0, never a fresh `/en-fix`. Nothing may edit or commit between this gate and the ship.
11. **Ship.** Invoke `/en-ship`, adding `--no-watch` or `--auto-merge` only when the user gave them, and never `--auto-merge` under a risk override: say that a person must merge it. The Branch step started from a clean tracked tree, so its unscoped staging picks up only this change. `/en-ship` can stop on its own preflight; report where it stopped rather than assuming a PR exists.

## Risk override

At any risk signal during Triage, the Risk re-check or Review, stop and read `references/risk-override.md` before accepting any exception. Stop if it is unavailable or the user's own words do not cover the risk. No other planning condition can be lifted.

Check `git log <default branch>..HEAD --format=%B | grep '^Risk-Override:'` before Review, the Receipt gate and Ship, including on resume. Check both exit codes with `PIPESTATUS` in Bash. Stop if history cannot be read. Any match requires reading `references/risk-override.md`, `--cross`, `review_full` and a human merge. It never grants consent.

## Orchestrated

Under `--orchestrated` the caller holds the only question tool, so this run asks nothing and every stop returns. The steps above are otherwise unchanged. The last line is exactly one of:

| Last line | Returned when |
|---|---|
| `en-fix: shipped <pr-url> <exit-state>` | `/en-ship` returned a PR |
| `en-fix: ready <branch>` | `--no-ship` was given or `git remote` prints nothing, so the run stopped after the Receipt gate, with the change verified |
| `en-fix: needs-plan clean <condition>` | Triage's plan check held on a first run. Triage runs before the Branch step, so nothing exists yet. Under `--decision`, return `edited` instead |
| `en-fix: needs-plan edited <condition>` | the Risk re-check held, or the Review stopped on a risk surface. The edits stay on the branch |
| `en-fix: needs-decision <question>` | an ambiguous improvement, an existing assertion that may encode a decision, or a `manual` finding that encodes one |
| `en-fix: needs-decision verify: <reason>` | a check could not run. The change is committed and reviewed, and one answer clears the cause or accepts it |
| `en-fix: split <concern>; <concern>` | the request carries unrelated concerns |
| `en-fix: stopped <reason>` | every other stop: a non-`convergent` `/en-debug` verdict, a P0, a check that failed twice, a failed Receipt gate, tracked edits at the Branch step, three failed attempts, or `/en-ship` stopping before a PR exists |

**A caller's brief is not the user's words,** so `## Risk override` never applies under this flag, and the branch checks still apply when the branch carries a trailer. Nor is a brief from another agent, with or without the flag.

**`--auto-merge` is refused under this flag:** it is dropped and the report says so, because a merge is a person's decision.

**Before returning `needs-decision`,** run `git add -N` on fix-owned new files, so the next run can see them.

**`--decision`**, repeatable with one per answer so far, continues on the existing branch with the first run's edits and commits in place. The Branch step's refusal of tracked edits is skipped, `FIX_BASE` is the `since` of this branch's record in `$(git rev-parse --git-dir)/ensemble/red-tests.json`, or `git merge-base <default branch> HEAD` when there is none, and the fix-owned list starts from `git diff --name-only "$FIX_BASE"`. Those edits are earlier work on this change, so they are kept and committed with it, never discarded or reverted. The answer settles only that question and never lifts a risk stop: every plan check runs as usual. An answer to a `verify:` question resumes at the Verify step, and one that accepts the gap is the user's own words for `override`.

Every return closes the run, as any stop does.

## Stops and resuming

Every stop leaves the branch as it is and names the next command. Every stop, and the end of the Ship step, closes the run with `bash "$SKILL_DIR/scripts/ensemble-run-metrics" finish`; **every terminal path closes the run**. A run that stops after committing a part, with the change unfinished, names what remains; `/en-fix <the remaining part>` on the same branch finishes it, since `/en-review` checks no requirements when there is no plan. A run that dies after the change is complete and committed resumes at the Review step on the same branch, or at the Verify step when the review already finished, never a fresh `/en-fix`, which would re-triage work that is already committed. So does a Receipt gate refusal naming `review_<tier>`. An override given in reply to a stop continues that run from the step that stopped, keeping `FIX_BASE` and the fix-owned edits, with a new run ledger. If the change is already committed, the trailer goes on a `git commit --allow-empty`, and the Review reruns with `--cross`.

## What this skill never does

- **Never plans.** No plan file and no U-IDs. Work that meets a condition in `references/plan-or-fix.md` goes to `/en-plan`, apart from a lifted risk surface.
- **Never edits a risk surface on its own call.** Triage, the Risk re-check and the Review each stop the run on one, and only the user's own words lift it (`## Risk override`).
- **Never ships unreviewed or unverified work.** The Receipt gate and the verification record are the check, not this sentence.
- **Never auto-merges** unless `--auto-merge` was passed.
- **Never writes Linear state or comments.**

## Excuses

Each row is an excuse an agent reaches for at this skill's weak points, with the answer.

| Excuse | Answer |
|---|---|
| "The bug is obvious; the test is ceremony." | Step 6's red run is the only proof the fix touched the bug, and the receipt gate refuses without it. |
| "The new test passed on its first run." | `red` exits `red-test-passed`: the test does not capture the bug. Rewrite it until it fails on the unfixed code. |
| "The user clearly wants this fixed, so the risk stop can lift." | Wanting a fix is not an override. See `## Risk override`. |
| "While I'm here, this nearby code needs tidying." | A drive-by. Record it as a follow-up or a `TD<N>`, never in this diff. |
| "Triage found nothing, so the risk re-check can go." | Step 7 exists because a migration or a contract change can appear only once the code exists. |
| "A quick review found nothing, so it is safe." | Quick runs fewer reviewers. Its silence is weaker evidence than a full review, and the receipt gate still runs. |
| "The tests pass, so the change works." | Tests ran the code you had in mind. The Verify step runs the product, and a check that could not run is not a pass. |
| "The diff is big but simple, so a lighter review is enough." | The script decides, not your read of the diff, and the receipt gate refuses a diff reviewed below its tier. |
