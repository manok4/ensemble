---
name: en-build
description: "Execute an implementation plan unit by unit on a feature branch: implement, test, lint, commit per unit, then one simplify pass and one cross-agent review over the branch diff. Trigger phrases: 'build this plan', 'implement <plan_id>', 'start building', 'execute the plan'."
---


# `/en-build`

> **Running a bundled script.** Anchor every call to this skill's own directory: `SKILL_DIR="<absolute path of the directory containing this SKILL.md>"; bash "$SKILL_DIR/scripts/<name>"`. The trailing `;` is load-bearing. See `references/script-invocation.md`.

Execute a plan, unit by unit. **The host implements every unit**: the session running it writes the code, runs the tests, commits. The peer is never a worker here; it enters once, at the branch-level review in step 10, after `/en-simplify` has run. That is what keeps implementer ≠ reviewer (D52).

> **Hard preconditions.** A plan in `docs/plans/active/<PREFIX><NN>-<plan_type>_<slug>.md` (e.g. `EN03-improvement_dashboard-overview.md`; `<PREFIX>` from foundation's `plan_id_prefix`, default `FR`) with `status: open` (or `in_progress` when resuming), all U-IDs present, no unblocked dependencies. A recoverable `status: draft` is offered one finalize-and-build prompt instead of being refused.
>
> **Universal safety gates** (EVERY code path: the unit loop, `--unit`, `--from`, manual resume): every unit with `risk: destructive` or `gated: true` requires explicit confirmation before running. **No flag disables these gates.** See step 8b.
>
> **Boundaries.** en-build **never modifies plan content** (units, approach, scope and U-IDs are `/en-plan`'s; the status flip at step 4 and per-unit `status` updates are bookkeeping) and **never opens a PR** (`/en-ship`).
>
> **Peer contract.** Severity, confidence, autofix class and the `peer_decision` object are defined once in `references/peer-contract.md`, byte-identical across every skill that exchanges findings. What this skill does with a finding is its own policy.

## Process

1. **Resolve the question tool.** `$QUESTION_TOOL` is `AskUserQuestion` on Claude Code (a deferred tool; preload it via `ToolSearch`), `request_user_input` on Codex and `ask_question` on Antigravity, for the confirmation prompts at 9a. It resolves no peer variables.

   **Payload check, fail-fast.** `references/linear-plan-format.md` owns Linear intake. Confirm the files `references/build-preflight.md` lists are present. Any missing → **fail at start with a clear error**, naming the paths, and tell the user to re-run `/en-setup` or sync the plugin.
2. **Recursion guard.** If `ENSEMBLE_PEER_REVIEW=true`, skip step 10.3's review and record `review-verdict: {"verdict":"skipped","reviewer":"recursion-guard-active",...}`, so the step 10.6 audit reads a reason rather than an absence. Every unit is still implemented and committed.
3. **Confirm the implementer.** The host, on any host: `/en-build` never hands authoring to another agent. `/en-review` decides at step 10.3 whether the branch-level review is cross-agent, single-agent fallback, or skipped; that never changes who writes the code.
4. **Load plan and run pre-flight.** **Resolve the argument first**: read `plan_store` through `$SKILL_DIR/scripts/ensemble-config-get`, and resolve it against the argument's shape per the four-row matrix in `references/build-preflight.md`. On `local` with a path, nothing changes. On `linear` with an `ABC-123` identifier, materialize the plan into `.ensemble/materialized-plans/<identifier>.md` per that reference (which owns the marker normalization, the per-unit `get_issue`, and the U-ID ordering) and name the branch from the identifier at step 5. A disallowed combination refuses before any fetch and before the branch exists. Then read `<plan-path>`. Verify all U-IDs present and unblocked, and each unit carrying Goal, Files, Approach, Test scenarios, **Risk, Gated**. **Then resolve the plan's state against the pre-flight sub-state matrix in `references/build-preflight.md`**, which owns every buildable and refused combination and the recovery prompt. It returns one of four:

   **Proceed** on `status: open` with verdict `approve` or `null` and no unresolved findings. **Offer auto-commit, then proceed** when that plan file is untracked. **Offer finalize-and-build**, one prompt, on `status: draft` + `revise` with every finding resolved. **Refuse** on unresolved draft findings, a missing verdict, `reject`, `completed` or `abandoned`.

   `--finalize-only` runs the finalize and stops without building. A plan with no `peer_review_verdict` field at all is a legacy plan: `references/build-legacy-plans.md` owns its inference and may refuse.

   **4a. Plan-hash baseline.** Record `peer_review_plan_hash` as the build's baseline for the checkpoint at 9f. Absent (legacy plan) → compute one with `$SKILL_DIR/scripts/ensemble-plan-hash <plan-path>`, record it, skip the boundary check this run, surface a notice. **Always that helper, never your own canonicalization**, or the baseline and the check will disagree and refuse a plan nobody edited.

   **4b. Status flip.** If `status: open`, flip to `in_progress` (frontmatter-only edit; plan content is untouched). Already-`in_progress` (resume) stays, and may start at 10.3a (`references/build-preflight.md`). In `linear` mode, also move the parent to In Progress, first reconciling one already In Progress (`references/build-preflight.md`, *Linear state*).

   **4c. Start the run ledger.** `bash "$SKILL_DIR/scripts/ensemble-run-metrics" start --skill en-build --plan <plan_id>`, then record at the call points in `references/run-metrics.md`: unit start/end, each checkpoint, every full-suite run, and the review pass. Fire-and-forget: it never blocks a build (D106).
5. **Set up branch.**
   - If on default branch → create `<plan_id>-<slug>` feature branch.
   - If on a feature branch → use it.
   - If working tree is dirty → ask user: stash, commit, or abort.
   - **Worktree** (D28): if user passed `--worktree`, create one at `../<repo>-<plan_id>/` and build in there.
6. **Read context, bounded.** In one message, `AGENTS.md`, `CLAUDE.md`, project conventions, and the plans this plan names in `related:`; none depends on another's result. From `docs/foundation.md` read the frontmatter, then `grep -n '^#' docs/foundation.md` for the section index, then only the Functional Requirements entries for the R-IDs in the plan's `covers_requirements`. **Never read it whole**; the plan already carries the approach and file list the build needs.
7. **Plan review with user.** Surface concerns: "Plan touches 12 files; some intersect with EN05 (in-flight). Continue, pause, or split?" Address before starting.
8. **Order the units.** Build them **in the order the plan lists them**, respecting `Depends:` edges. The plan's order is the plan's decision; the build does not re-sort it. Two rules apply:
   - **Irreversible work runs last.** A `risk: destructive` unit must not precede a non-destructive one. `/en-plan`'s lint enforces this at plan time (`unit.destructive-order`); if a plan reaches the build violating it, **refuse** and name the units, because the point of the rule is that everything reversible is proven before anything irreversible runs.
   - **Batch size** (A2 / D25) is how many units to work through before surfacing: independent units 3-5, tightly-coupled 1-2, auth / payments / migrations alone.

8b. **Universal safety gates** (apply on EVERY execution path — the unit loop, `--unit`, `--from`, manual resume; **no flag disables them**):

    For every unit selected for execution, classify it (using `risk:` or the ordered inference fallback) and enforce:

    | Classification | Gate |
    |---|---|
    | `risk: destructive` | Literal-string confirmation `"run unit U<N>"` typed verbatim, with goal/files/approach surfaced first. |
    | `gated: true` | y/skip/abort confirmation, with goal and approach surfaced first. |
    | `risk: high` AND `build.strict_destructive` | Literal-string confirmation `"run unit U<N>"`. |
    | Anything else | No mandatory gate at the unit level. |

    **Every gate is per unit. Nothing group-confirms them**: one typed string covering three irreversible units is weaker than three typed strings, which is why the phase-level group confirmation was removed (D108).

    **Two narrow categories, nothing more**: `risk: destructive`, its own literal-string category for irreversible data loss, and `gated: true` for production-state-changing actions. `references/unit-loop.md` lists what qualifies as each and what explicitly does not. Everything outside them advances autonomously.

    **Preflight gate summary.** Before entering the unit loop (step 9), surface a one-line count so gates are never a surprise mid-build: *"Plan has N gated/destructive units that will pause: U<a> (gated), U<b> (destructive). The remaining M units run autonomously."* If N is 0, say so: *"No gated or destructive units — this plan runs fully autonomously."*

**The agent autonomy contract governs everything from here to the end of step 10.** `/en-build` is autonomous by design: the user authorized the work at plan time (peer-reviewed plan, `status: open`, hash recorded), so after a unit commits, advance to the next immediately. **Read `references/autonomy-contract.md` now**; it owns the scope of the window, the five legitimate pause cases (exhaustive within scope) and the anti-pattern table with each one's tell. **Uncertainty is not a pause case: advance, not ask.**

9. **Unit loop.** For each unit, in plan order:
     - **9a. Mandatory safety gate (cannot be bypassed by any flag, on any code path).** Classify the unit (`risk:`, or the ordered classifier when absent; `gated:` defaults to `false`) and apply the 8b table before doing any work, surfacing goal, files and approach first. A person's other input at a typed gate records the unit `skipped` and advances; `abort` stops the build per the abort protocol. With no question tool to reach the user, a gate is neither answered nor skipped: stop before the unit's work and return `gate_required: U<N>`. Any other stop-and-ask then ends the run with `needs-decision: U<N>: <question>`; committed units stay. Identical on the full loop, `--unit U<N>`, `--from U<N>` and manual resume; **no flag suppresses it**.
     - **9b. Honor execution note** (test-first / characterization-first / pragmatic).
     - **9c. Implement.** In `linear` mode, move this unit's sub-issue to **In Progress** first, per the state table in `references/build-preflight.md`. The host writes the code, in this session. No dispatch, no worker, no other agent. Say in one line which unit is starting and its goal before the first edit. **The unit's scope is the deliverable**: a pre-existing bug or behaviour the unit does not mention is a `Note:` in the progress report and a follow-up, not a fix here, unless the unit's own behaviour cannot work without it. **Check first whether the unit is already done** and record it as already-satisfied rather than reimplementing. A call into a library API the repo does not already use that way is checked against current docs first and cited in a `Docs:` trailer (`references/docs-grounding.md`). `references/unit-loop.md` owns the rest, including the five-question system-wide check that runs before a feature-bearing unit is called done.
     - **9d. Verification gate.** One call, not a sequence: `bash "$SKILL_DIR/scripts/ensemble-unit-verify" --unit U<N> --working --prefer-full-when-cheap --cheap-seconds 120`. It resolves the unit's tests through `$SKILL_DIR/scripts/ensemble-test-select`, runs lint, typecheck and that selection, writes every byte to a log under `.git/ensemble/runs/`, and prints one line per check plus the tail of whatever failed. A test file the unit just wrote selects itself, so a unit that ships tests is covered without the project declaring anything. **Read the exit code, it is the gate:** `0` green; `1` a check failed, fix it before committing; `3` the selection was empty, so name the unit's tests yourself and run them (zero tests found is a finding about the project, never a pass); `4` AGENTS.md declares no commands, so verify by hand and say so in the progress report.
     - **9e. Commit.** **Only after 9d exited 0**, with nothing edited since. If anything changed after that call, re-run it joined to the commit (`ensemble-unit-verify --unit U<N> --working && git commit …`) so a red assertion cannot reach a commit through inattention. Conventional subject + the U-ID. **Stage only the unit's own files**, never `git add .`, which absorbs whatever was already in the index. If the unit needed a file that was already dirty, ask once whether to include or exclude it, and record the answer in the progress report. In `linear` mode, move this unit's sub-issue to **Done** once the commit lands, per the state table in `references/build-preflight.md`.

       The one trailer here is `plan-provenance:` (`references/unit-loop.md`); step 10's `review-verdict:` covers every unit.

   **9f. Checkpoint, before the risk (D108, D131).** Run `bash "$SKILL_DIR/scripts/ensemble-unit-verify" --unit checkpoint --range <first-unit-commit>^..HEAD --prefer-full-when-cheap` **immediately before the first `risk: destructive` or `gated: true` unit**, so everything reversible is proven before anything irreversible runs. Not after the last unit: 10.4 runs the suite minutes later. On failure: stop; surface; offer investigate / `--commit-wip` / abort, and **do not enter the gated unit**.

     **The selection is resolved, never guessed (D105).** `ensemble-test-select` reports the tier that chose it (`graph`, `impact-map`, `sibling`, or `full-suite` when `test_full_seconds` says the suite is cheap). **Surface the tier**: a selection nobody can audit is one nobody will notice is wrong. `references/unit-loop.md` owns the tiers and the D53 trade this makes.

   - **Plan-hash check**, at every checkpoint. Re-compute via `$SKILL_DIR/scripts/ensemble-plan-hash <plan-path>` (it covers the immutable plan inputs and excludes the iteration log, per-unit `status` and `peer_review_resolutions`). On mismatch with the build's baseline → refuse to advance; surface that the plan was edited externally during build. (User can re-baseline with `/en-build --re-baseline` after reviewing the diff.)
   - **Working-tree contract**, at every checkpoint. Verify clean tree, expected feature branch, up to the last unit's commit. Any divergence → refuse to advance; surface state.

10. **Post-build phase (branch-level simplify → review → verify → suite → audit → learn).** Runs ONCE after all units commit, over the branch diff rather than per unit (D52). **`references/post-build-protocol.md` owns the mechanics**: the receipt, the trailer schemas, what `/en-review` returns, the audit's report shape and the learning checkpoint's steps. Read it here. The gates, in order:

    1. **Cheap gate: lint + typecheck only.** **The full suite does not run here**; it runs at 10.4, after review.
    2. **Code-simplification pass**, at the branch level, not per-unit. Invoke `/en-simplify --defer-tests` on the branch diff (`git diff <merge-base>..HEAD`). Skip on docs-only or trivial (<~10 changed lines) branches, or with `--no-simplify`; it leaves changes in the working tree and does not commit.
    3. **Branch-level Outside Voice review (cross-agent required; host personas additive).** **Invoke `/en-review --cross --mode headless --base <merge-base> --defer-tests`**, or `--peer` in place of `--cross` when `--review peer` was passed. The cross-agent peer is **mandatory** here: the host implemented every unit, so the other architecture reviews it (D23). Host personas run alongside as fresh-context sub-agents (D46). The envelope's `reviewer` records whether the cross-agent property held (`cross-agent`, or `single-agent-fallback` / `en-review-host-fallback` when no peer was available), and that is what the 10.6 audit reads. Grade and route what comes back per `references/severity.md` and `references/finding-schema.md`; a finding on a changed line, at any confidence, is fixed or dropped, never deferred (`references/post-build-protocol.md`). **Apply every finding in one batch, then verify once**; fix-verify-fix-verify pays a full suite per partial fix. When the batch addressed a P0 or P1, run `/en-review --verify <envelope-path> --mode headless --defer-tests` before 10.4, so the trailer records the verdict on the code that ships (D80). **`--review none` skips this step entirely**, personas included, and the audit then fails with `branch_review_pass: missing`.
    - **10.3a. Verify the work.** Stage the reviewed changes, then invoke `/en-qa --verify --plan <plan> --base <merge-base>`: a fresh agent runs the change and cannot edit it. A `failed` check: fix its cause with a regression test, name the affected checks, verify again; **after two rounds still failing, stop** as a failed build. `blocked` or `missing`: ask once, and only the user's own words accept it. Fix and question rules, and `--orchestrated`: the protocol's *Verify the work*. No flag skips this step.
    4. **The full suite, once.** With every fix above applied, run the project's full test suite, lint and typecheck. **On failure**, let every suite finish and record the failing files. Only leaf test files wrong: fix them, and `ensemble-verification-receipt carry` reruns those alone; any other fix reruns the suite. App code at fault, or unsure: stop; surface; offer investigate / `--commit-wip` / abort (protocol's *When the suite fails*). **Do not interrupt a running suite**; one that looks stalled is reported, not killed and retried.

       **On success, write a verification receipt** and report the elapsed time, per the reference: `bash "$SKILL_DIR/scripts/ensemble-verification-receipt" write --check full_suite=passed …`. Only on a passing suite, and never fatal if the write itself fails.
    5. **Commit the simplify + review changes** (if any) with a `review-verdict:`, a `simplify-verdict:` (EN07) and a `verify-verdict:` trailer (EN56), the last copied from `$SKILL_DIR/scripts/ensemble-verify-check verdict`. No working-tree changes → an empty commit (`--allow-empty`) carrying all three. `simplify-verdict.outcome` is one of `completed` / `not_applicable` / `failed`, the last two with a reason. Two rules bind here: a **missing** `simplify-verdict:` is not a legitimate skip, and `--no-simplify` / `--review none` are recorded as explicit, visible opt-outs, never silence.
    6. **End-of-build evidence audit (mandatory, mechanical).** `$SKILL_DIR/scripts/ensemble-verify-peer-evidence --branch-coverage <merge-base>..HEAD --require-simplify --require-verify --json` → `covered_units`, `simplify_pass`, `branch_review_pass` and `verify_pass`. The two flags make it **exit non-zero** when a gate is `missing`/`failed`, or verification is `blocked`/`stale`. Confirm every plan U-ID appears in `covered_units`; one branch-level review covers every unit, so a U-ID missing from it is a genuine gap. **Surface the per-unit table and the gate lines** (shape in the reference): `simplify_pass`, `branch_review_pass` and `verify_pass` are **mandatory in every build summary**, each with its reason when it did not simply pass. A missing unit or a `missing`/`failed` gate makes the verdict `failed`; the audit surfaces but never auto-reverts, and while it fails the success path is **blocked**: the next step is `/en-review --peer <sha>` on the failing units, or 10.3a for `verify_pass`, then re-audit.

    - **Linear mode:** move the parent to In Review here, after the audit, then touch it no further. A graceful stop or abort before this returns it to Agent Ready.
    - Summary: completion status per U-ID, deviations, branch-level simplifier + review verdict.
    - **Learning checkpoint** (structured, non-droppable - A3, D26). **The SOLE learning-capture point in the lifecycle**: it fires here, after the branch-level simplify, review and evidence audit, so capture reflects the fully reviewed build. No other skill prompts for learnings. **Deferral guard: deferred whenever the evidence audit failed**, which includes a `missing`/`failed` `simplify_pass` or `branch_review_pass` and an unverified branch, with a one-line note naming the gate; the seven steps are in the reference. It emits one `learning_checkpoint:` outcome line in the build summary, one of `captured (N learnings)` / `intentionally_skipped` / `up_to_date` (zero commits since the last capture: idempotency, no prompt) / `ci_environment` (`CI=true` or `--orchestrated`: no prompt), never the bare word `skipped`.
    - Close the run: `bash "$SKILL_DIR/scripts/ensemble-run-metrics" finish`.
    - Suggest next, in a fresh session (branch, receipt and trailers are the handoff): `/en-ship`, but only if the audit passed. Otherwise: the next step 10.6 names for the gate that failed.

## Flags

| Flag | Effect |
|---|---|
| `--orchestrated` | A caller is driving: the learning checkpoint records `ci_environment` and never asks, and 10.3 settles every `manual` review finding instead of leaving it open (`references/post-build-protocol.md`). |
| `--no-simplify` | Skip step 10.2. Records `simplify-verdict: {"outcome":"not_applicable","reason":"--no-simplify",...}`: a visible, recorded opt-out that passes the audit, never a silent skip. |
| `--review cross\|peer\|none` | What runs at 10.3. **Default `cross`** — peer plus host personas (D46). **`peer`** runs the peer alone, cheaper, and the peer is mandatory either way. **`none`** skips 10.3 **entirely**, peer and personas both; the audit then reports `branch_review_pass: missing` and **fails**. |
| `--unit U<N>` | Build only the named unit; don't auto-advance. |
| `--dry-run` | Show what would happen; don't write or commit. |
| `--from U<N>` | Resume from a specific unit (skip earlier ones). |
| `--finalize-only` | Run the finalize loop and stop without building. |
| `--commit-wip` | After a stopped run, create a `wip/<plan_id>` branch and commit current state. Explicit user invocation only, never automatic. |
| `--re-baseline` | After reviewing an external plan-file diff, accept the new state as the build's baseline `peer_review_plan_hash`. |

**Standing policy lives in `.ensemble/config.local.yaml`, not here**: `build.worktree`, `build.strict_destructive`, `build.learning_checkpoint`. Config-set skips are surfaced in the 10.6 audit exactly like flag-set ones.

**No flag disables universal safety gates.** Every flag changes pacing or selection; none turn off destructive or gated confirmations.

## Reporting

**`references/build-reporting.md` owns both formats**: the per-unit line and the build summary. Two rules live here.

**Per unit, after it commits**, surface one line and append the same record to `/tmp/ensemble/en-build/<run-id>/ledger.json` (unit, outcome, commit, tests, notes). The final summary and the 10.6 audit table are derived from that file, which survives a compaction. Simplify and review results appear once, in the final summary; they run over the branch, not per unit.

**The build summary carries six mandatory lines**, and each is a gate someone can read:

| Line | Rule |
|---|---|
| `Review:` | **The `Review:` line is mandatory** and carries both halves: `Found 11 — P0:1 P1:3 P2:5 P3:2` and `Addressed 6 (1 P0, 3 P1, 2 P2)`. Addressed-only cannot tell 6-of-11 from 6-of-6. Deferred findings name their TD IDs; disagreed ones are counted, so a silent drop shows as a number. A skipped or fallen-back review says which and why, in place of the counts. |
| `simplify_pass:` | EN07. Echoes the `simplify-verdict:` trailer, with its reason when it is anything but `completed`. |
| `branch_review_pass:` | EN07. Echoes the `review-verdict:` trailer, same rule. A `missing`/`failed` value on either blocks the learning checkpoint and the ship hand-off. |
| `verify_pass:` | EN56. Echoes the `verify-verdict:` trailer, same rule: verdict, checks and runs, and the user's words on an override. |
| `learning_checkpoint:` | One of the four canonical outcomes. |
| `metrics: <path> (<summary>)` | The run ledger's path and summary, or `metrics: disabled (<reason>)`, so a missing file is never read as a run that recorded nothing. |

## Failure protocol

**`references/build-failures.md` owns the table**: one row per failure, what to do, and the rule they share — a failure surfaces, never auto-reverts, auto-commits or auto-stashes, and the user decides. Five of them come up mid-build:

| Failure | Behavior |
|---|---|
| Unit needs files outside its `Files` list | **Widen without asking** when the unit's Goal cannot be met without them, and record each added path and why as a `Scope widened:` line in the commit body. **Stop and ask** only when the extra work is a deliverable of its own, or gated or destructive work, which must not skip 9a. |
| Unit's `Approach` is too thin to implement | Stop and ask. Pre-flight checks the field is present, not that it is sufficient, and a guessed interpretation passes tests written to match the guess. |
| Unit verification fails (9d) | Fix and re-run. **After two failed attempts on the same unit, stop** — show the output and ask: retry, skip the unit, or abort. Guessing a third time is how a unit gets "fixed" by weakening its test. |
| A 9f checkpoint fails | Stop. Do **not** enter the gated or destructive unit it was guarding. Surface failing tests; offer investigate / `--commit-wip` / abort. |
| Ctrl-C or abort mid-unit | **Stop cleanly. No signal-time git operations.** Surface branch, current unit, dirty files, last successful commit and the resume command (`--from U<N>`). WIP capture is opt-in via `--commit-wip`, never automatic. |

## Excuses

Each row is an excuse an agent reaches for at this skill's weak points, with the answer.

| Excuse | Answer |
|---|---|
| "Tests pass; I'll fix lint in the next unit." | 9e commits only after 9d exits 0 on the same tree. |
| "This pre-existing bug blocks the unit, so I'll fix it here." | The unit's scope is the deliverable. Note it and follow up, unless the unit cannot work without it. |
| "The plan is thin here; I'll improvise." | Stop and ask, per the failure protocol. A guessed reading passes tests written to match the guess. |
| "The selected tests passed, so the suite is fine." | The selection is approximate. Only the full suite at 10.4 counts. |
| "A test outside this unit went red; I'll fix it at the end." | Stop the line. Every unit built after an unexplained failure stands on it. Fix it now, or stop and surface it. |
