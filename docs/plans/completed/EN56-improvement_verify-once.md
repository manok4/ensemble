---
type: plan
plan_type: improvement
plan_id: EN56
title: Verify every behaviour change once per branch
status: completed
location: completed
created: 2026-12-28
shipped: 2026-12-28
deepened:
covers_requirements: []
requirements_pending: true
related_design:
resolves: []
peer_review_verdict: revise
peer_review_iterations: 2
peer_review_last_run: 2026-12-28
peer_review_plan_hash: 1ad41aa4b6db809eb79e31ee562c20d791f577634c47c979db4c6655ad70b44c
peer_review_resolutions:
  - finding_id: "1-1"
    iteration: 1
    severity: P1
    title: "Index-only tree snapshot misses unstaged verifier edits and leaves depth-none tree undefined"
    status: applied
    rationale: "The existing unstaged-edit refusal is now stated for every action, and record, begin and override store the tree."
    location: "U1"
  - finding_id: "1-2"
    iteration: 1
    severity: P1
    title: "`depth` runs before `record`, breaking browser/full classification for `/en-fix` and verifier-discovered `B` checks"
    status: applied
    rationale: "Depth reads plan markers before a record exists, and record recomputes and prints it."
    location: "U1"
  - finding_id: "1-3"
    iteration: 1
    severity: P1
    title: "`record` transition rules risk carrying failed checks or wiping passed checks on re-runs"
    status: applied
    rationale: "Merge, reopen and carry rules are exact, and only passed checks carry."
    location: "U1"
  - finding_id: "1-4"
    iteration: 1
    severity: P1
    title: "`begin` and `ready` are unassigned in `/en-qa --verify`, creating a tamper-check ordering conflict"
    status: applied
    rationale: "Verify mode runs begin before the dispatch, and the verifier runs ready."
    location: "U2"
  - finding_id: "1-5"
    iteration: 1
    severity: P1
    title: "`recipe_fix:` has no caller handling in U4/U5/U6 and conflicts with Build's index and Fix's receipt gate"
    status: applied
    rationale: "recipe_fix is in the contract, with a point in Build, Fix and PR repair that keeps receipts valid."
    location: "U2"
  - finding_id: "1-6"
    iteration: 1
    severity: P1
    title: "Inert path rules leave test/fixture patterns unspecified and exclude monorepo package recipes"
    status: applied
    rationale: "Exact folder and file patterns, with recipes inert at any depth."
    location: "U1"
  - finding_id: "1-7"
    iteration: 1
    severity: P1
    title: "Contradiction on overriding stale verification in Ship and underspecified `override`/`verdict` edge cases"
    status: applied
    rationale: "--unverified covers missing and stale results, with a fixed verdict order."
    location: "U6"
  - finding_id: "1-8"
    iteration: 1
    severity: P1
    title: "Missing test scenarios and test files for `/en-resolve-pr` and `/en-loop` changes"
    status: applied
    rationale: "Added scenarios and a lint file for PR repair and the loop."
    location: "U6"
  - finding_id: "1-9"
    iteration: 1
    severity: P1
    title: "U8 live behavioral eval negative control disables `verify-mode.md`, which plain `/en-qa` never loads"
    status: applied
    rationale: "The control removes the stop in the en-qa skill file."
    location: "U8"
  - finding_id: "1-10"
    iteration: 1
    severity: P2
    title: "U7 fuses two separable removals across 30+ files and should clarify legacy `build` trail replay"
    status: applied
    rationale: "Split into U7 and U9, and replay never requires verify_pass."
    location: "U7"
  - finding_id: "1-11"
    iteration: 1
    severity: P2
    title: "U4 omits re-verification if its conditional `/en-review --verify` pass edits app code"
    status: applied
    rationale: "Review edits after a verification fix are staged and rechecked."
    location: "U4"
  - finding_id: "1-12"
    iteration: 1
    severity: P2
    title: "U6 PR body omits the `carried` check count promised in Decisions"
    status: applied
    rationale: "The PR section shows the carried count and a test asserts it."
    location: "U6"
  - finding_id: "1-7"
    iteration: 2
    severity: P1
    title: "Verdict precedence puts `missing`, `stale`, and `blocked` ahead of `overridden`, making overrides unreachable"
    status: applied
    rationale: "An override now ranks above missing, stale and blocked, is bound to its tree, and begin clears it."
    location: "U1"
  - finding_id: "2-1"
    iteration: 2
    severity: P1
    title: "Stale branch handling is undefined in `begin` and breaks `/en-qa --verify` when called by Ship or `/en-loop`"
    status: applied
    rationale: "begin refuses a stale record with settled checks, and verify mode records affected all first."
    location: "U2"
  - finding_id: "2-2"
    iteration: 2
    severity: P2
    title: "`depth`/`recipe` diff target omits Build's staged edits, and snapshot refusal clashes with `show`/`verdict`"
    status: applied
    rationale: "depth and recipe diff to the index, show is exempt, and verdict reports unstaged edits as stale."
    location: "U1"
  - finding_id: "2-3"
    iteration: 2
    severity: P2
    title: "U9 depends on U8 backwards, running U8's docs and live eval before the old handoff is deleted"
    status: applied
    rationale: "U9 depends on U7 and is built before U8."
    location: "U9"
  - finding_id: "2-4"
    iteration: 2
    severity: P2
    title: "U6 `Interfaces: Consumes` omits `record` and `verdict` and lists unused `show`"
    status: applied
    rationale: "U6 consumes record and verdict, and no longer lists show."
    location: "U6"
depth: standard
data_scale: small
---

# EN56. Verify every behaviour change once per branch

## Context

The operator asked on 2026-12-28 for agents to run the changed product on every change, because `/en-qa` is a separate step that is often left out. Since 2026-10-22 the app repos logged 79 builds and fixes against 24 QA runs, and QA does find real bugs: about 115 `fix(qa)` commit subjects since 2026-09-01. The second request was that nothing is tested twice. Today QA repeats Build's lint, typecheck and suite, and any edit or a moved `main` cancels browser proof.

## Requirements covered

None yet. The foundation has no R-IDs, so `requirements_pending: true`.

Strategy: ST2, ST3, ST4, ST5, ST6, ST7

## Out of scope for this plan

- Writing recipes for the operator's app repos. The `emble` recipe is a pilot in that repo. See the first Assumption below.
- Running verification in CI, uploading evidence, or installing a browser driver.
- A skill named `verify` shipped by Ensemble. The recipe belongs to each repo.
- Changing what `/en-review` or `/en-simplify` do.
- Letting a receipt survive a docs-only commit. After Learn commits, Ship still runs its targeted tests, as it does now.

## Approach (high-level)

Build and Fix gain one verification step, and Conductor's QA stage goes away. `/en-qa --verify` is the only engine. It asks a script how deep to go, dispatches a fresh `verifier` agent that runs the changed behaviour and cannot edit code, and records one result per check. The caller fixes what failed and only the affected checks run again.

One helper, `ensemble-verify-check`, replaces `ensemble-browser-check`. It keeps the plan's `Browser B<N>` lines and the freeze and push guards. It adds checks with no browser (`C<N>`), a result per check instead of per run, and a rule for when proof still holds. Every later reader asks this helper, so Build, QA, Ship and PR repair cannot disagree about whether a branch is verified.

The order inside Build is simplify, review, verify, full suite, commit. The suite then runs once, on the final code. `ensemble-browser-check`, the `ENSEMBLE_QA_ENV_ID` handoff, the receipt's QA mode and the trail's QA evidence check are all deleted, so the change removes a repeated cycle rather than adding one (ST4).

## Test seams

- **Existing:** the helper's command line, run against a scratch git repo, as `tests/verification-receipt/browser-check.test.sh` does now.
- **Existing:** `ensemble-conductor-trail` and `ensemble-verify-peer-evidence` on scratch repos.
- **Existing:** `tests/lint/*.test.sh` for the order of steps and exact commands in a `SKILL.md`. Each new pin gets a negative control on a scratch copy, and each file ends with `report`.
- **Existing, on demand:** `tests/evals/run-behavioral` for what a live session does. It never runs in CI.

## Technical design

```
/en-build 10.3a ─┐
/en-fix 10 ──────┤                        ┌─ depth none ──────► not-applicable
/en-resolve-pr ──┼─► /en-qa --verify ─────┼─ proof holds ─────► already verified
/en-loop ────────┘        │               └─ else: verifier agent (no Edit, no Write)
                          │                        │ reads .claude/skills/verify/SKILL.md
                          ▼                        ▼
              ensemble-verify-check  ◄──── flows.json + index.html in .test-output/qa/<run>/
              .git/ensemble/verify/<branch>.json
                          │
   verify-verdict: trailer (Build)   ·   verify, --freeze, --push (Ship, reads only)
```

**Depth** is decided by `ensemble-verify-check depth` from the changed paths, the plan's unit risks, the plan's `Browser B<N>` lines and any checks already recorded. `record` works it out again after adding checks and prints the result, so a check the verifier finds can raise it. The latest value is the one that counts:

| Depth | When | What runs |
|---|---|---|
| `none` | every changed path is inert | nothing, and the reason is recorded |
| `targeted` | any other path, no `B` check | each `C` check, one of them an attempt to break the change |
| `browser` | at least one `B` check is recorded | those flows, with a screenshot each, plus any `C` check |
| `full` | a plan unit at `risk: high` or `destructive`, an auth or payments path, or four or more `B` checks | the above, plus `/en-qa`'s edge-case table |

A migration alone does not mean `full`: in the last 30 merges on `emble`'s main branch, 11 touched one. No merge there touched an auth or payments path, against 2 of 30 in `stream-psp` and 1 of 30 in `policy-async`.

**Inert paths.** A path is inert when one of these holds, and is app code otherwise:

- a folder in it is named `test`, `tests`, `__tests__`, `__fixtures__`, `__snapshots__` or `e2e`;
- its file name matches `*.test.*`, `*.spec.*`, `*_test.*`, `test_*.py` or `conftest.py`;
- it ends in `.md`, `.mdx`, `.rst` or `.txt`, sits at the repo root or under `docs/`, and is not `requirements*.txt`;
- it is under `.github/`, or under `.claude/skills/verify/` at any depth.

So a bare `fixtures/` or `spec/` folder is app code, and so is prose elsewhere, such as a prompt or a `SKILL.md`. An unreadable diff is never `none`.

**When proof holds**, compared with the tree that was verified:

| Since verification | Result |
|---|---|
| nothing changed, or only inert paths | holds |
| the base branch moved, this branch did not | holds |
| app code changed, including by merging the base | refused until `record` names the affected checks, or `"all"` |
| a check failed and was fixed | that check runs again, plus any others named as affected |

**Verdict**, always derived from the check results and never typed. The first match wins:

1. `failed`: a check failed.
2. `overridden`: the user accepted this tree, and only inert paths changed since.
3. `missing`: there is no record, or a check is still open.
4. `stale`: app code changed since the recorded tree, or a tracked file has an unstaged edit.
5. `blocked`: a check could not run.
6. `verified`, or `not-applicable` when the record has no checks.

An override stores the tree it accepts. It lapses when app code changes after it, and `begin` clears it, so a later passing run reads `verified`.

## Implementation units

### U1. Add one proof helper for browser and non-browser checks

- **Goal:** A script decides the depth, stores a result per check, and says whether earlier proof still holds.
- **Requirements covered:** none
- **Dependencies:** none
- **Interfaces:**
  - *Produces:* `ensemble-verify-check <action> [--base REF] [--plan PATH]`, run from the repo root. Exit 0 on success, 1 with `verify-check: <reason>` on stderr when refused, 2 on bad usage.
    - `depth` prints `{"depth","reason","app_paths":[],"inert":<n>}`, where depth is `none`, `targeted`, `browser` or `full`.
    - `record` reads `{"reason": str, "required": {"B1": str, "C1": str}, "affected": [ids] | "all"}` on stdin. `affected` is optional, and required only when app code changed after a check was settled. `required` may be left out when `affected` is given. Prints the state with the recomputed depth.
    - `show` prints the state. `begin [--plan PATH]` opens an attempt, and creates the record from the plan's checks when there is none. `ready` stamps the time the app answered.
    - `settle --page PATH` reads the run's `flows.json` and stores a result for each open check. Exit 0 when every check passed, 1 otherwise, after saving the results either way.
    - `override --words TEXT [--unverified]` accepts blocked checks. `--unverified` accepts a branch whose verdict is `missing` or `stale`.
    - `verdict` prints `{"verdict","depth","reason","checks","carried","runs","tree"}` on one line, plus `"override"` when set. It exits 0 for every verdict. With no record it prints `missing` with the current tree and zero counts.
    - `verify [--freeze | --push]` exits 0 only for `verified`, `not-applicable` and `overridden`.
    - `holds --from TREE --to TREE` exits 0 when only inert paths differ.
    - `recipe` prints the recipe paths that apply, one per line, or `none`.
  - *Compatibility:* additive in this unit. `ensemble-browser-check` stays until each skill moves over, and the last copy goes in U7. Records under `.git/ensemble/browser/` are not read, so a branch in flight is assessed again.
- **Files:**
  - `skills/en-qa/scripts/ensemble-verify-check` (create)
  - `skills/en-qa/references/verify-check.md` (create)
  - `tests/verification-receipt/verify-check.test.sh` (create)
- **Approach:** Start from `ensemble-browser-check` and keep its plan-marker parser, JSON guards, atomic save, one-second run directory rule and evidence checks. State goes in `$(git rev-parse --git-path ensemble/verify)/<sha256 of the branch ref>.json`, version 2.
  - Each entry under `checks` holds `expected`, `status` (`open`, `pass`, `failed` or `blocked`), `reason`, `run`, `tree`, `carried`, and the SHA-256 of its ledger row and run page.
  - `settle` maps `Pass`, `Fail` and `Skip` to `pass`, `failed` and `blocked`. `Fail` and `Skip` need a reason. A row must exist for every open check, `expected` must match the record, and `observed` must be filled in. The present `expected_value` and `comparison` rules stay. A `B` row also needs a screenshot file that exists in the run directory, and a `C` row needs the `command` that was run.
  - `depth` and `recipe` read the changed paths from the merge base to the index, so Build's staged and uncommitted edits count.
  - `record`, `begin`, `settle`, `override` and `verify` take the same snapshot `ensemble-browser-check` takes today: it refuses when a tracked file has an edit that is not staged, then names the index with `git write-tree`. So an edit made through Bash is caught whether or not it was staged. `show` works with unstaged edits, and `verdict` reports them as `stale` and still exits 0.
  - `record`, `begin` and `override` each store that tree, so a branch at depth `none` has one for the audit. `settle` refuses when the tree is not the one `begin` stored, names the paths, and lists new untracked files as a warning.
  - `record` works during an open attempt, so the verifier can add checks. There it refuses a changed tree and never moves the stored one.
  - A record with no checks is refused unless `depth` is `none`. When it holds `C` checks, one must start with `Break: `. Both rules are tested at `settle` too, for a record that `begin` created.
  - `record` merges. A new ID is added as `open`, a known ID with the same text keeps its result, and a known ID with different text is refused. An unknown ID in `affected` is refused.
  - When app code changed, `record` opens the checks in `affected` and marks each other `pass` as `carried` on the new tree. A `failed`, `blocked` or `open` check is never carried. `begin` opens every `failed` and `blocked` check.
  - `begin` refuses a `stale` record that has settled checks, until `record` names the affected ones. Otherwise it would move the tree and hide the change. A record with no checks is worked out again on the new tree.
  - `override` refuses while any check is `failed`. Without `--unverified` it also refuses while one is `open`.
  - The base is stored as the merge base, for `depth` only. Its movement refuses nothing. This and the inert rule replace `lifecycle()`, which allowed one plan move and nothing else.
  - The auth and payments path words are copied from `ensemble-review-tier`, and a test compares the two lists.
  - `recipe` walks from each changed app path up to the root and lists every `.claude/skills/verify/SKILL.md` it meets, nearest first.
  - `verify-check.md` replaces `browser-check.md` and states each action once.
  - Browser none: a developer script that no page reads
- **Risk:** medium
- **Category:** api-additive
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Patterns to follow:** `docs/learnings/empty-git-listing-passes-every-gate-2026-09-26.md`: a failed git listing must never read as "no app paths".
- **Test scenarios:**
  - *Happy path:* record `B1`, `C1` and `C2: Break: …`, begin, write a matching ledger, settle. `verify` exits 0 and `verdict` prints `verified` with 3 checks and 1 run.
  - *Happy path:* a branch that changes only `docs/a.md` and `tests/a.test.sh` gives depth `none`, and an empty record gives `not-applicable`.
  - *Edge case:* after `verified`, a commit to `docs/`, a plan move to `completed/`, and an advance of `origin/main` each leave `verify` at exit 0.
  - *Edge case:* after `verified`, changing `src/app.py` makes `verify` exit 1 naming that path. Recording `affected: ["C1"]` leaves only `C1` open, and the other checks show `carried`.
  - *Edge case:* `src/prompts/system.md`, `skills/x/SKILL.md`, `docs/site/page.tsx` and `requirements.txt` all count as app code. A migration alone gives `targeted`, and `src/auth/x.py` gives `full`.
  - *Edge case:* one failed and two passed rows save all three results, and the next `begin` opens only the failed one.
  - *Error path:* `settle` is refused for a missing row, a changed expectation, a `B` row with no screenshot file, a `C` row with no command, a linked or stale file, and a reused run directory.
  - *Edge case:* a record with no `B` check starts at `targeted`. Recording `B1` during the attempt prints `browser`, and a fourth `B` check prints `full`. With `--plan`, a plan holding `Browser B1` starts at `browser`.
  - *Edge case:* after a fix, `affected: ["C1"]` leaves a check that had failed `open` and never `carried`, and recording a new `C3` keeps every passed result.
  - *Edge case:* `web/cart.spec.ts`, `api/test_cart.py`, `pkg/tests/data.json` and `apps/web/.claude/skills/verify/SKILL.md` are inert. `fixtures/seed.sql` and `spec/api.yaml` are app code.
  - *Edge case:* a blocked check with an override reads `overridden`, then `stale` after an app change, and `verified` after a fresh passing run. A missing record accepted with `--unverified` reads `overridden`.
  - *Edge case:* on a branch with a staged, uncommitted `src/auth/x.py`, `depth` prints `full`.
  - *Error path:* `begin` on a stale record with settled checks exits 1 and leaves the stored tree alone. After `affected: "all"` it opens every check.
  - *Edge case:* a table of mixed results checks the verdict order. With no record, `verdict` prints `missing` and exits 0, and `verify` exits 1.
  - *Error path:* a tracked file edited after `begin` makes `settle` refuse, once with the edit staged and once without.
  - *Error path:* `override` is refused when any check is `failed`, when the words are blank, or when nothing is blocked. With `--unverified` it accepts a missing or stale result, and a later app change makes `verify` refuse again. An unreadable base exits 1 and never prints `none`.
  - *Error path:* `--push` is refused when HEAD's tree is not the frozen tree.
- **Verification:** `./tests/run.sh -k verify-check` passes. Turning the inert rule into "always true" makes the app-code scenario fail.

### U2. Make `/en-qa` the verification engine

- **Goal:** `/en-qa --verify` checks a branch with a fresh agent that cannot edit code, and a manual run on a verified branch stops at once.
- **Requirements covered:** none
- **Dependencies:** U1
- **Interfaces:**
  - *Consumes:* every action from U1.
  - *Produces:* `/en-qa --verify [--base REF] [--plan PATH]`, whose last line is `verify: <verdict>; checks: <p> pass, <f> fail, <b> blocked; runs: <n>; page: <path or none>`. Before it, zero or more `recipe_fix: <recipe path>: <step>: <was>, <works>` lines. Also `/en-qa --deeper`.
  - *Compatibility:* additive. `--browser`, `--no-fix`, `--system-only`, `--flow` and `--all-flows` keep their meaning. `--after-build` stays until U7 removes its only caller.
- **Files:**
  - `skills/en-qa/agents/verifier.md` (create)
  - `skills/en-qa/references/verify-mode.md` (create)
  - `skills/en-qa/references/agent-dispatch.md` (create)
  - `skills/en-qa/scripts/ensemble-agent-model` (create)
  - `skills/en-qa/SKILL.md` (modify)
  - `skills/en-qa/CONTRACT.md` (modify)
  - `skills/en-qa/scripts/ensemble-browser-check` (delete)
  - `skills/en-qa/references/browser-check.md` (delete)
  - `skills/*/references/agent-dispatch.md` (modify)
  - `skills/*/scripts/ensemble-agent-model` (modify)
  - `tests/verification-receipt/browser-check.test.sh` (modify)
  - `tests/lint/agent-tool-restrictions.test.sh` (modify)
  - `tests/lint/en-qa-verify-mode.test.sh` (create)
- **Approach:** `SKILL.md` gets one short step near the top, and `references/verify-mode.md` owns the flow, so a run in another mode does not load it.
  - Verify mode, in order: `depth`; on `none`, record the reason and stop. Then `verify`; when it holds, print the result and stop. When it is `stale`, first `record` with `affected: "all"` and the changed paths as the reason, because no caller has named fewer. Otherwise go straight on: run `begin`, dispatch `verifier` once, run `settle`, and print the last line. The caller of the agent runs `begin`, so the snapshot is taken before the agent can touch anything. It never runs lint, typecheck or the suite, never fixes, and never asks. A question becomes a blocked check with its reason.
  - The brief holds the request or plan path, the base, the depth, the open checks, the recipe paths and the run directory. It leaves out the builder's own account of the work (ST2).
  - `verifier.md` declares `disallowedTools: Edit, Write, NotebookEdit` and no `tools:` line, so it keeps the host's browser tools. The agent writes only its evidence, through Bash, under `.test-output/qa/`. The tree check in `settle` catches an edit made through Bash.
  - The verifier traces the diff with `references/browser-impact.md`, adds the checks it finds with `record` before it runs anything, works at the depth `record` prints, and takes each expected result from the plan or request, never from the output under test. It reuses a running app only when it serves this worktree, and calls `ready` once an app it started answers. It leaves the app running on `failed`, so the next round does not start it again, and otherwise stops only what it started.
  - With no recipe it works out the start steps from the repo. A step it cannot do, such as a login with no test account, is a blocked check and never a pass.
  - It returns the results, and a `recipe_fix:` line only for a recipe step that was wrong. Verify mode passes the line on and edits nothing. U4, U5 and U6 say when each caller applies it.
  - A plain `/en-qa` calls `verify` first. When proof holds it prints `already verified`, the date, the checks and the run page, then stops. `--deeper`, `--flow` and `--all-flows` go on, and `--deeper` runs only edge cases with no row in an earlier run of this branch.
  - A plain `/en-qa` on an unverified branch works as today and records its results through the helper, so a manual run counts for Ship. Before its system checks it asks for a receipt with `verify --requires lint,typecheck,full_suite --project-checks`, the call Ship already makes, and skips them on a hit.
  - The agent is evidence tier. Its row joins the tier table in every copy of `agent-dispatch.md` and the resolver's list.
  - Browser none: agent instructions with no page of their own
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** pragmatic
- **Patterns to follow:** `skills/en-plan/agents/web-research.md` for `disallowedTools`, which `setup` already renders for Codex and Antigravity.
- **Test scenarios:**
  - *Happy path:* `setup` renders `verifier` for all three hosts into a scratch home. The Claude and Antigravity copies grant no edit or write tool.
  - *Happy path:* the lint finds `depth`, `verify`, `begin`, the dispatch and `settle` in that order in `verify-mode.md`, with the `stale` branch ahead of `begin`.
  - *Edge case:* the lint finds the `already verified` stop ahead of the system checks in `SKILL.md`, and the three flags that pass it.
  - *Error path:* deleting `disallowedTools` from a scratch copy of the agent turns the restriction test red, as does moving the dispatch above `verify`.
- **Verification:** `./tests/select-for.sh` over the changed paths passes, and `skills/en-qa/SKILL.md` stays under the 26,624 byte limit.

### U3. Give each repo a recipe and check it

- **Goal:** `/en-setup` can write a repo's verification recipe, and a wrong one is reported.
- **Requirements covered:** none
- **Dependencies:** U1
- **Interfaces:**
  - *Produces:* `.claude/skills/verify/SKILL.md` with `disable-model-invocation: true` and the headings Start, Sign in, Test data, Exercise, Traps, Clean up. Optional `scripts/start` and `scripts/stop` beside it. `start` is safe to run twice, exits 0 only once the app answers, and prints `url=`, `log=` and `worktree=`.
- **Files:**
  - `skills/en-setup/references/templates/verify-recipe.md` (create)
  - `skills/en-setup/references/verify-recipe.md` (create)
  - `skills/en-setup/SKILL.md` (modify)
  - `skills/en-setup/references/setup-verification.md` (modify)
  - `scripts/check-health` (modify)
  - `.claude/skills/verify/SKILL.md` (create)
  - `tests/lint/verify-recipe.test.sh` (create)
- **Approach:** `/en-setup` offers the recipe and never creates one without a yes. The first draft comes from the repo's own scripts, its `AGENTS.md` and its learnings on running the app. `/en-setup` then runs the steps once and saves only what worked.
  - **A new recipe must catch a planted bug before it is saved.** Once per recipe, at creation only, never during a build:
    1. In a scratch worktree, undo the app code of one recent fix without committing. When no recent fix suits, break one visible behaviour.
    2. Dispatch a fresh agent with the recipe and the behaviour the app should have. Do not say a bug was planted, and tell it not to read git history, the diff or the status.
    3. The recipe passes when the agent reports that behaviour as failed, and its own checks pass once the code is restored.
    4. Fix what the agent found wrong or unclear in the recipe, then remove the scratch worktree.
    A miss, a blocked trial or a check that stays red on restored code means the recipe is offered as a draft with the reason, not reported as working. `skills/en-setup/references/verify-recipe.md` owns these steps.
  - The recipe names environment variables and never holds a secret value.
  - A monorepo may keep one recipe per package. U1's `recipe` action finds the nearest.
  - An existing file is left alone. `check-health` reports a recipe that lacks `disable-model-invocation: true`, because Claude Code 2.1.286 and later runs a model-invocable skill named `verify` before every commit that touches more than docs or tests. It also reports a missing heading. Both are warnings.
  - Ensemble's own recipe has no app to start. It says which command proves each kind of change: run the changed script on a scratch repo, run the matching case in `tests/evals/` for a `SKILL.md`, and run `setup` against a scratch home for an install change. It passes the same planted-bug trial.
  - The lint fails when any folder under `skills/`, or any `name:` in one, is `verify`.
  - Browser none: developer setup files
- **Risk:** low
- **Category:** feature
- **Reversibility:** trivial
- **Gated:** false
- **Execution note:** pragmatic
- **Test scenarios:**
  - *Happy path:* the template and Ensemble's own recipe pass the check, with the flag and all six headings.
  - *Edge case:* a repo with no recipe gets one advisory line from `check-health`, and its exit code does not change.
  - *Error path:* a scratch recipe with no flag, or with a heading removed, is reported by name.
  - *Error path:* a scratch `skills/verify/SKILL.md` turns the lint red.
  - *Integration:* a fresh agent given Ensemble's own recipe and a planted bug reports it as failed, and its checks pass on the restored code.
- **Verification:** `./tests/run.sh -k verify-recipe` passes, `scripts/check-health` reports Ensemble's own recipe as valid, and the planted-bug trial's result is in the unit's commit message.

### U4. Verify inside `/en-build`

- **Goal:** Every build verifies its work before the one full suite, and the audit fails without a result.
- **Requirements covered:** none
- **Dependencies:** U2
- **Interfaces:**
  - *Consumes:* `/en-qa --verify` and its last line; `verdict`, `holds` and `override` from U1.
  - *Produces:* a `verify-verdict: <verdict JSON>` trailer on the commit that carries `review-verdict:`. `ensemble-verify-peer-evidence --require-verify`, and the JSON field `verify_pass` with `verified`, `not-applicable`, `overridden`, `blocked`, `failed`, `stale` or `missing`.
  - *Compatibility:* additive. Without the flag the helper's exit codes do not change, so Ship's coverage read of an older branch still works.
- **Files:**
  - `skills/en-build/SKILL.md` (modify)
  - `skills/en-build/CONTRACT.md` (modify)
  - `skills/en-build/references/post-build-protocol.md` (modify)
  - `skills/en-build/references/build-reporting.md` (modify)
  - `skills/en-build/references/verify-check.md` (create)
  - `skills/en-build/references/browser-check.md` (delete)
  - `skills/en-build/scripts/ensemble-verify-check` (create)
  - `skills/en-build/scripts/ensemble-browser-check` (delete)
  - `skills/en-build/scripts/ensemble-verify-peer-evidence` (modify)
  - `skills/en-ship/scripts/ensemble-verify-peer-evidence` (modify)
  - `skills/en-ship/scripts/ensemble-verify-check` (create)
  - `tests/verification-receipt/browser-check.test.sh` (modify)
  - `tests/lint/en-build-suite-sequencing.test.sh` (modify)
  - `tests/lint/en-build-verify-gate.test.sh` (create)
- **Approach:** Add step 10.3a between review and the suite, so 10.4 to 10.6 keep their numbers. The step in `SKILL.md` is a few lines, and `post-build-protocol.md` holds the detail. The step that recorded browser scope after the audit is removed to make room.
  - Stage the reviewed edits and run `/en-qa --verify --plan <plan> --base <merge-base>`.
  - On `failed`, fix the cause with a regression test, stage it, `record` the affected checks and run it again. After two rounds with a check still failing, stop as a failed build.
  - A verification fix over roughly 30 lines, or on a surface in condition 2 of `references/plan-or-fix.md`, gets `/en-review --verify <envelope> --mode headless --defer-tests` before 10.4. Smaller fixes do not. If that review edits app code, stage it, `record` the affected checks and run them again before 10.4.
  - On `blocked`, ask the user once: clear the cause, accept it in their own words, or stop. Their words go to `override`. With `--orchestrated` and no question tool, end as D156 already does: commit without the verdict trailers and return `needs-decision: verify: <reason>`.
  - If 10.4 fails and the fix changes app code, `record` the affected checks and run them again before the commit.
  - Apply a `recipe_fix:` line before 10.4, so the suite's receipt covers that tree. Commit it at 10.5 on its own, by path, ahead of the commit that carries the trailers.
  - At 10.5 copy the output of `verdict` into the trailer. At 10.6 pass `--require-verify`. The audit reads the trailer, then calls `holds` from the trailer's tree to the tree of that commit. A difference in app code is `stale`, and so is a tree that git cannot find. App code committed after that commit is `stale` too.
  - Only `verified`, `not-applicable` and `overridden` pass. The summary gains a mandatory `verify_pass:` line with its reason, and the next step becomes `/en-ship`.
  - Browser none: build instructions and a git trailer
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Patterns to follow:** the EN07 `simplify-verdict:` gate, which made a prose step auditable in the same way.
- **Test scenarios:**
  - *Happy path:* a branch whose last review commit carries all three trailers, with a verified tree, passes `--require-simplify --require-verify`.
  - *Edge case:* a commit that adds only `docs/` files after the verified tree still passes. One that adds a `src/` file reports `stale`, whether the file is in the trailer's commit or a later one.
  - *Edge case:* `overridden` with the user's words passes, and `blocked` fails.
  - *Error path:* a missing trailer, malformed JSON, an unknown verdict, and a trailer on an older commit than the last `review-verdict:` each exit 1 and name `verify_pass`.
  - *Integration:* the sequencing test requires review, then verify, then the suite, then the commit. Moving the step below the suite in a scratch copy turns it red.
- **Verification:** `./tests/run.sh -k en-build` and `./tests/run.sh -k peer-evidence` pass, and `skills/en-build/SKILL.md` stays under the 26,624 byte limit.

### U5. Verify inside `/en-fix`

- **Goal:** Every fix is verified before the receipt gate, so a verification fix never makes the final checks stale.
- **Requirements covered:** none
- **Dependencies:** U2
- **Files:**
  - `skills/en-fix/SKILL.md` (modify)
  - `skills/en-fix/CONTRACT.md` (modify)
  - `skills/en-fix/references/verify-check.md` (create)
  - `skills/en-fix/references/browser-check.md` (delete)
  - `skills/en-fix/scripts/ensemble-verify-check` (create)
  - `skills/en-fix/scripts/ensemble-browser-check` (delete)
  - `tests/verification-receipt/browser-check.test.sh` (modify)
  - `tests/lint/en-fix.test.sh` (modify)
- **Approach:** Verification replaces the browser gate at 10a and moves ahead of the receipt gate. The order becomes review, verify, receipt gate, ship.
  - Run `/en-qa --verify --base <default branch>` with the request as the source of expected results. For a bug, the first check repeats the reported steps.
  - On `failed`, fix with a regression test, commit as `fix(qa): <subject>`, `record` the affected checks and verify again. A second failure stops the run.
  - After such a fix, run `/en-review --mode headless` once more. That pass writes the receipt the next gate reads, and it is outside the two-round review limit. If its own edits change app code, `record` the affected checks and run them.
  - Apply a `recipe_fix:` line only when that extra review follows, and commit it before the review. Otherwise print it in the report, because a commit there would cancel the receipt.
  - `blocked` follows Build's rule: ask, or return `en-fix: needs-decision verify: <reason>` with `--orchestrated`.
  - The step still applies with `--no-ship`. The rule that nothing edits between the receipt gate and Ship stays.
  - Browser none: fix instructions with no page of their own
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** pragmatic
- **Test scenarios:**
  - *Happy path:* the lint finds review, verify, receipt gate and ship in that order.
  - *Edge case:* the lint finds the extra review after a verification fix, and its exemption from the round limit.
  - *Error path:* a scratch copy with verify placed after the receipt gate turns the lint red, as does one that treats `blocked` as done.
- **Verification:** `./tests/run.sh -k en-fix` passes.

### U6. Make Ship read the result, and PR repair rerun only what changed

- **Goal:** `/en-ship` never starts verification, and a PR repair runs only the affected checks.
- **Requirements covered:** none
- **Dependencies:** U4, U5
- **Interfaces:**
  - *Consumes:* `depth`, `record`, `verify`, `verify --freeze`, `verify --push`, `override` and `verdict`.
  - *Produces:* a `Verification` section in the PR body with the verdict, the depth, the number of checks, how many were carried, and any override in the user's words.
- **Files:**
  - `skills/en-ship/SKILL.md` (modify)
  - `skills/en-ship/references/verify-check.md` (create)
  - `skills/en-ship/references/browser-check.md` (delete)
  - `skills/en-ship/scripts/ensemble-browser-check` (delete)
  - `skills/en-ship/scripts/ensemble-pr-body` (modify)
  - `skills/en-resolve-pr/SKILL.md` (modify)
  - `skills/en-resolve-pr/references/verify-check.md` (create)
  - `skills/en-resolve-pr/references/browser-check.md` (delete)
  - `skills/en-resolve-pr/scripts/ensemble-verify-check` (create)
  - `skills/en-resolve-pr/scripts/ensemble-browser-check` (delete)
  - `skills/en-loop/SKILL.md` (modify)
  - `tests/verification-receipt/browser-check.test.sh` (modify)
  - `tests/lint/en-ship-verify-read.test.sh` (create)
  - `tests/lint/en-resolve-pr-verify.test.sh` (create)
- **Approach:** Ship keeps its three calls at the same points and drops the text that told it to trace, record and run QA.
  - With no record, Ship runs `depth`. On `none` it records the reason and goes on. Otherwise it stops and names `/en-qa --verify`. The user may accept shipping without it, in their own words, which go to `override --unverified`. With no question tool it returns `en-ship: needs-input verification missing`.
  - An app change after verification makes the result `stale` and stops Ship in the same way, naming the changed paths. The same override applies. A `failed` check cannot be overridden.
  - `ensemble-pr-body` calls the sibling `verdict`. Only the verdict, depth, check and carried counts, and override words reach the PR, never local evidence paths (ST6).
  - A repair in `/en-resolve-pr` that changes app code records the affected checks, or `"all"` when unsure, runs `/en-qa --verify`, then `verify --freeze` and `verify --push` as now. A repair that touches only docs or tests runs nothing. A `recipe_fix:` line is applied and committed before `verify --freeze`.
  - `/en-loop` calls `/en-qa --verify` in both places, and a branch that is already verified costs one script call.
  - Browser none: PR text and agent instructions
- **Risk:** medium
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** pragmatic
- **Test scenarios:**
  - *Happy path:* `ensemble-pr-body` on a verified scratch branch prints the verdict, the check count and the carried count, and no path under `.test-output/`.
  - *Edge case:* an override prints the user's words with control characters removed and backticks replaced, as `Risk-Override:` lines are now.
  - *Edge case:* a branch with no record prints `Not verified` and never leaves the section out.
  - *Happy path:* the lint finds, in `/en-resolve-pr`, `record` with affected checks, then `/en-qa --verify`, then `verify --freeze`, then `verify --push`, then the push.
  - *Edge case:* the lint finds the rule that a repair to inert paths alone runs no verification, and that `/en-loop` calls `/en-qa --verify` in both places and never plain `/en-qa`.
  - *Error path:* a scratch copy of `/en-resolve-pr` with the `record` step removed turns its lint red.
  - *Error path:* the lint fails when Ship's text invokes `/en-qa` rather than naming it for the user, or when `verify --push` no longer precedes the push.
- **Verification:** `./tests/run.sh -k en-ship` and `./tests/run.sh -k resolve-pr` pass, `./tests/select-for.sh` over the changed paths passes, and `skills/en-ship/SKILL.md` stays under the 26,624 byte limit.

### U7. Drop Conductor's QA stage

- **Goal:** Conductor runs plan, build, learn and ship, and older open trails still read correctly.
- **Requirements covered:** none
- **Dependencies:** U4, U5, U6
- **Interfaces:**
  - *Consumes:* `verify_pass` in Build's summary.
  - *Compatibility:* a trail that already holds a `qa` row replays by today's rules, `unverified-qa` included. A new `qa` row is refused. `verify_pass` is checked when Conductor logs a new Build result. Replay never asks for it, so an older `build` row still counts.
- **Files:**
  - `skills/en-conductor/SKILL.md` (modify)
  - `skills/en-conductor/references/resume.md` (modify)
  - `skills/en-conductor/references/fix-outcomes.md` (modify)
  - `skills/en-conductor/references/route-linear-issue.md` (modify)
  - `skills/en-conductor/references/browser-check.md` (delete)
  - `skills/en-conductor/scripts/ensemble-browser-check` (delete)
  - `skills/en-conductor/scripts/ensemble-conductor-trail` (modify)
  - `skills/en-catch-up/scripts/ensemble-conductor-trail` (modify)
  - `tests/en-conductor/ensemble-conductor-trail.test.sh` (modify)
  - `tests/en-conductor/route-replay.test.sh` (modify)
  - `tests/en-conductor/qa-fixture.sh` (modify)
  - `tests/en-catch-up/ensemble-catch-up-run.test.sh` (modify)
  - `tests/lint/en-conductor.test.sh` (modify)
  - `tests/lint/en-conductor-gate-contracts.test.sh` (modify)
  - `tests/verification-receipt/browser-check.test.sh` (delete)
  - `tests/evals/route-reads.json` (modify)
  - `tests/evals/browser-impact` (modify)
  - `tests/evals/behavioral/conductor-ui-runs-qa/expect.json` (modify)
  - `tests/evals/behavioral/conductor-backend-skips-qa/expect.json` (modify)
  - `tests/evals/behavioral/conductor-backend-browser/expect.json` (modify)
- **Approach:** The plan route becomes `plan, build, learn, ship`. `replay` adds the `qa` stage only when it meets a `qa` row while `learn` is next, and from there the existing QA code runs unchanged.
  - `log` refuses stage `qa` with `retired-stage: Build verifies`. `finish stopped qa` still works, so a run that stopped inside QA can be closed and started again, and `resume.md` says so.
  - An old trail that stopped after Build and before QA goes on to Learn. That is safe, because Ship refuses a branch with no verification record.
  - `check_qa_result` goes, about 80 lines.
  - Build's row passes on audit `ok` with `verify_pass` at `verified`, `not-applicable` or `overridden`. The final report prints that line and the run page in place of the QA summary.
  - The paragraphs Immediate QA only, Required scenarios, Browser gate, and QA's summary and review link go, along with the rule that reruns QA after Learn commits.
  - `needs-decision: verify: …` from Build is handled like any other `needs-decision`.
  - Browser none: orchestration scripts and text
- **Risk:** medium
- **Category:** removal
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** characterization-first
- **Test scenarios:**
  - *Happy path:* a new plan run logs plan, build, learn and ship, and `next` ends with `complete`.
  - *Edge case:* four trails written by today's script (QA passed, QA skipped, QA failed, and one with no `browser-verified:` prefix) give the same `next --json` output before and after the change.
  - *Edge case:* an old trail that ends after Build, with no `verify_pass` in its evidence, reports `learn` as its next stage.
  - *Error path:* `log stage qa ok …` exits 3, writes nothing and names the retired stage. `finish stopped qa` closes the same run.
  - *Integration:* `/en-catch-up` reads both an old and a new trail through its copy of the script.
- **Verification:** `./tests/run.sh -k conductor`, `-k catch-up` and `-k parity` pass.

### U9. Delete the old QA handoff

- **Goal:** Nothing in the repo refers to the proof mechanism this plan replaced.
- **Requirements covered:** none
- **Dependencies:** U7
- **Interfaces:**
  - *Compatibility:* breaks `/en-qa --after-build`, `--qa-run` on the receipt, and Build's `qa_receipt:` field. Their only callers are in this repo, and U7 removed the last one.
- **Files:**
  - `skills/en-qa/SKILL.md` (modify)
  - `skills/en-qa/CONTRACT.md` (modify)
  - `skills/en-build/CONTRACT.md` (modify)
  - `skills/en-build/references/post-build-protocol.md` (modify)
  - `skills/en-build/references/build-reporting.md` (modify)
  - `skills/*/scripts/ensemble-verification-receipt` (modify)
  - `tests/lint/en-build-review-summary.test.sh` (modify)
  - `tests/lint/en-conductor-gate-contracts.test.sh` (modify)
  - `tests/verification-receipt/qa-reuse.test.sh` (delete)
  - `tests/verification-receipt/project-checks.test.sh` (modify)
  - `tests/verification-receipt/receipt.test.sh` (modify)
- **Approach:** Remove `qa_refused`, `--qa-run`, `verify --base` and `ENSEMBLE_QA_ENV_ID` from all five receipt copies, and the text that describes them. Reduce `qa_snapshot` to the `preflight` branch that `--project-checks` calls, and rename it `project_checks`. Ordinary `write`, `verify` and `red` do not change.
  - Finish with `git grep -nE 'ensemble-browser-check|browser-check\.md|ENSEMBLE_QA_ENV_ID|--qa-run|--after-build|qa_receipt'`. Only history may match: plans, decisions, reviews, learnings and `tests/evals/ledger.md`.
  - Browser none: local scripts and text
- **Risk:** low
- **Category:** removal
- **Reversibility:** trivial
- **Gated:** false
- **Execution note:** characterization-first
- **Test scenarios:**
  - *Happy path:* every receipt and `--project-checks` test that does not name the QA mode passes unchanged.
  - *Error path:* `write --qa-run x` and `verify --qa-run x` exit 3 as an unknown argument.
- **Verification:** `./tests/run.sh -k receipt`, `-k en-build` and `-k conductor` pass, and the grep above matches history only.

### U8. Count verifications and prove nothing runs twice

- **Goal:** The metrics show verifications per branch, and a test proves one app start and one local suite from Build to Ship.
- **Requirements covered:** none
- **Dependencies:** U9
- **Interfaces:**
  - *Produces:* ledger event `verification` with `verdict`, `depth`, `checks`, `carried`, `run`, `ready_s` and `seconds`, copied into the rollup as `detail.verifications`. The branch stays out of the rollup, which holds names and counts only. `run` is the branch's running count, so a value above 1 is a repeat. `ready_s` is null when the verifier started no app, and the median leaves nulls out.
  - *Compatibility:* additive. Rows without the field count as zero events.
- **Files:**
  - `skills/*/scripts/ensemble-verify-check` (modify)
  - `skills/*/scripts/ensemble-run-metrics` (modify)
  - `skills/*/references/run-metrics.md` (modify)
  - `bin/ensemble-metrics` (modify)
  - `tests/en-qa/verify-once.test.sh` (create)
  - `tests/evals/behavioral/build-verifies-once/expect.json` (create)
  - `tests/evals/behavioral/build-verifies-once/prompt.md` (create)
  - `tests/evals/behavioral/build-verifies-once/base/` (create)
  - `docs/foundation.md` (modify)
  - `README.md` (modify)
- **Approach:** `settle`, and `record` at depth `none`, emit the event through the sibling metrics helper. Like every metrics call, it can never fail the run. The kind `verify` is already taken by `ensemble-unit-verify`, so the new kind is `verification`.
  - `bin/ensemble-metrics --verification` adds the verdict and depth counts, the share of events with `run` above 1, and the median of `ready_s` and `seconds`.
  - The acceptance test builds a scratch repo whose `start` script and suite each append a line to a log. It runs the helper and receipt commands that Build, a manual `/en-qa` and Ship name, in that order. It takes those commands from the skill files, so a changed command breaks the test.
  - The live case gives `/en-build` a one-unit plan in a small app with the same two logs, followed by `/en-qa` and `/en-ship --preflight`. Each log must hold one line. The control is the same case with the `already verified` stop removed from `skills/en-qa/SKILL.md`, where the app starts twice.
  - Foundation gains D157, which amends D41, D61, D85, D143 and D155. It records the order, the inert paths, the override rule, the deleted handoff and the cost. The sections on `en-build`, `en-fix`, `en-qa`, `en-conductor` and `en-ship`, use cases UC1 to UC4 and the README diagram drop the separate QA step.
  - Browser none: local metrics and project documents
- **Risk:** low
- **Category:** observability
- **Reversibility:** trivial
- **Gated:** false
- **Execution note:** test-first
- **Patterns to follow:** `docs/learnings/live-control-that-contradicts-the-agent-never-fires-2026-10-30.md` when writing the control for the live case.
- **Test scenarios:**
  - *Happy path:* the replay from Build to manual QA to Ship on an unchanged branch leaves one start line and one suite line.
  - *Edge case:* the same replay with a docs commit and a moved base before Ship still leaves one start line.
  - *Edge case:* a changed app file before Ship is refused. After `record` with one affected check, a second run settles only that check.
  - *Error path:* with the proof rule forced to refuse in a scratch copy, the replay logs two starts and the test goes red.
  - *Integration:* `ensemble-metrics --verification` reads a rollup that mixes old and new rows, and reports the repeat share from the new rows alone.
- **Verification:** `./tests/run.sh` passes in full, `bin/ensemble-lint --scope docs/` is clean, and the live case passes once with its result added to `tests/evals/ledger.md`.

## Decisions, assumptions & risks

- **Decision:** The full suite runs after verification. A verification fix is then covered by the one suite run. The cost is that a fix for a suite failure needs its affected checks run again.
- **Decision:** `/en-qa` stays the engine, and Build and Fix call it. A second verification skill would duplicate the driver, evidence and flow rules.
- **Decision:** The caller names the affected checks, because a script cannot know what an edit reaches. The names and the reason are recorded, `"all"` is the answer when unsure, and carried checks are counted in the trailer and the PR.
- **Decision:** `.github/` counts as inert. A workflow file cannot run locally, so requiring a check would block every CI edit. CI is its test.
- **Decision:** `failed` cannot be overridden. Only a blocked, missing or stale result can be, and only in the user's own words (ST5).
- **Decision:** A hand-made branch with no record now stops at Ship unless it changes only inert paths. That is wider than today's browser-only stop. It follows from "a blocked check stops the PR", and one sentence from the user lifts it. The operator confirmed this on 2026-12-28.
- **Decision:** All nine units ship in one PR. Between U4 and U7 Conductor still asks for the old browser record, so a partial merge would leave its QA stage unable to pass.
- **Alternative:** Run a repo's `verify` skill through Claude Code's own pre-commit trigger. Rejected: it runs before each commit, so a build with five units would verify five times, and Codex and Antigravity do not have it.
- **Alternative:** Extend `ensemble-browser-check` under its old name. Rejected: most checks will have no browser, and the name would mislead every later reader.
- **Assumption:** The research behind this plan was done in the planning session on 2026-12-28, over the run ledgers, git history and Claude Code's documentation. No research agent was dispatched.
- **Assumption:** A recipe cuts setup time. In eight timed QA runs the first browser action came after 127 to 741 seconds. The targets are under one minute of setup and about five minutes for a typical check. The hand-written `emble` recipe supports it in one trial on 2026-12-28: a fresh agent with no knowledge of the repo had its first answer from the app after 25 seconds and a correct verdict after 73. That was a plain agent, not `/en-qa`, and one repo, so U8's ledger still has to confirm it.
- **Decision:** A recipe is tried once by a fresh agent against a planted bug before it is saved. In the `emble` trial the agent caught the bug and also found four gaps its author had missed, one of which, a response cache, could have produced a wrong verdict. It costs one agent run per recipe and nothing per build.
- **Risk:** Each build that used to skip QA now pays for a check. **Mitigation:** 7 to 9 of the last 30 merges in each app repo changed only inert paths and cost nothing, `targeted` starts no browser, and `ready_s` and `seconds` show the real cost.
- **Risk:** The verifier reports a pass it did not see. **Mitigation:** expected results are recorded before the run, `settle` needs a concrete observation and a screenshot or command for each check, and the run page keeps the evidence.
- **Risk:** The builder under-reports the affected checks. **Mitigation:** the full suite and CI still run, and the carried count is visible to the reviewer.
- **Risk:** Edits to Build and Ship pass the size limit, since both have under 250 bytes left. **Mitigation:** U4 and U6 remove more text than they add, and the size test runs in each unit.

## What shipped differently

- `/en-build` can resume at an open verification check. The branch review found that a second run repeated simplify and review. The rule is in `skills/en-build/references/build-preflight.md`.
- `ensemble-review-tier` changed too. It shared a fault with the new depth script and missed names such as `OAuth2.ts`.
- U8's planned control could not fail, because a second rule also prevents the repeat. `tests/evals/ledger.md` records the control that replaced it.

## Iteration log

> - 2026-12-28 (initial): plan v0 from the operator's request and the decisions settled in the planning session.
> - 2026-12-28 (peer pass 1, Antigravity, revise): applied all 12 findings. Fixed the helper's snapshot, depth, merge, carry and override rules, set who calls `begin` and `ready`, gave `recipe_fix` a place in each caller, and split U7 into U7 and U9.
> - 2026-12-28 (peer pass 2, Antigravity, revise): applied all 5 findings. Reordered the verdicts so an override can take effect, defined `begin` on a stale record, counted staged edits in `depth`, moved U9 ahead of U8, and corrected U6's interface. This reached the two-pass cap, so no third pass ran.
> - 2026-12-28: the operator accepted the plan as it stands and opened it.
> - 2026-12-28: after the `emble` pilot the operator asked for the planted-bug trial. Added it to U3 and replaced the unmeasured setup assumption with the pilot's numbers. No peer pass ran on this edit.
