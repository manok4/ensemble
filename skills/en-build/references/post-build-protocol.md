# Post-build protocol (the `/en-build` post-build phase)

The mechanics of the post-build phase: what to write once the suite is green,
the trailer schemas, the shape of the evidence audit's report, and the
learning checkpoint's own steps. `SKILL.md` keeps the flow and the gates that
stop a build; this file is read when the build reaches the post-build phase.

It is a reference rather than skill body because of what it costs to carry: a
build long enough to compact re-injects every invoked skill in full on every
compaction, and 9KB of protocol that matters once, at the end, was
being paid for from the first unit onwards. The rules did not change when they moved here.

## Verify the work (step 10.3a)

`CHECK` is `"$SKILL_DIR/scripts/ensemble-verify-check"` with `--base <merge-base> --plan <plan>` on every call. `references/verify-check.md` states each action and refusal.

1. **Stage the reviewed changes**, new files included, by path. Run `/en-qa --verify --plan <plan> --base <merge-base>` and read its last line. `verified`, `not-applicable` and `overridden` go on to 10.4.
2. **`failed`.** Fix the cause and add a regression test that fails without the fix. Stage both, then `CHECK record` with `{"reason": "<what the fix changed>", "affected": ["C1"]}`, naming every check the fix can reach, or `"all"` when unsure. Run `/en-qa --verify` again, which runs only those. After two rounds with a check still failing, stop as a failed build: show the check, what was seen and what was tried.
3. **A verification fix is new code that no one reviewed.** Over roughly 30 lines, or on an authentication, payments, migration or external-contract surface, run `/en-review --verify <envelope-path> --mode headless --defer-tests` before 10.4. If that review edits app code, stage it, `record` the affected checks and verify again. A smaller fix goes on without it.
4. **`blocked` or `missing`.** Ask the user once, showing each check and its reason: clear the cause and verify again, accept it, or stop. To accept, pass their own words to `CHECK override --words "<their words>"`, with `--unverified` when the verdict is `missing`. Never write those words for them, and never accept a `failed` check. Under `--orchestrated` with no question tool, do as the changed-line rule below does for a decision nobody can answer: run 10.4, commit without the verdict trailers so that the audit cannot pass, and end with `needs-decision: verify: <reason>`.
5. **`recipe_fix:` lines.** Correct the recipe before 10.4, so the suite's receipt covers that tree. At 10.5 commit it on its own, by path, ahead of the commit that carries the trailers.

**When 10.4 fails and its fix changes app code**, `record` the affected checks and verify again before 10.5. A test-only fix keeps the proof.

## Once the suite passes

**On success, write a verification receipt.** `bash "$SKILL_DIR/scripts/ensemble-verification-receipt" write --check full_suite=passed --check lint=passed --check typecheck=passed --base origin/<default-branch> --by en-build`, omitting checks that did not run, plus a `--dep <path>` for each lockfile the project has, **plus one `--check <suite>=passed` per named test command in `AGENTS.md`'s Test line** (a project that declares `test`, `test:db` and `test:e2e` records `unit`, `db` and `e2e`). `full_suite` is the conjunction and is what `/en-ship` asks for; the per-suite names let a later layer ask for exactly the suite it needs and get `check-not-recorded` for the rest. This is the layer that just paid for the expensive run, so it is the layer that records it: `/en-ship` and a project's pre-push hook can then skip what this proved, instead of re-running it minutes later on the identical tree.

**Only on a passing suite, and never fatal.** A receipt is evidence something succeeded, not a log that it ran, so a failed suite leaves none behind. If the write itself fails, warn and carry on — the receipt is an optimisation, and a build that fails because it could not record an optimisation has turned a saving into a liability.

**Do not interrupt a running suite.** Bound it with the project's own timeout if it has one, and otherwise let it finish. A suite that looks stalled is reported, not killed and retried: in the FR78 build eight of twelve launches were interrupted before producing a result, which is where most of its 2h48m of suite time went. If a run genuinely exceeds what the project expects, say so with the elapsed time and let the user decide — a suite slow enough to look hung is a finding about the project, not a reason to guess again.

**Report the elapsed time in the summary.** A full suite over ~10 minutes is worth the user knowing about; sharding it is their call, and they cannot make it if the number is never surfaced.

### Immediate QA, opt in per checkout shell

Only consider reuse with `--orchestrated`, a Build ledger run ID and a nonempty `ENSEMBLE_QA_ENV_ID` set before testing. The operator supplies a stable, nonsecret ID for a pinned toolchain, services and all inputs Git cannot see. Never print its value. Leave it unset for nonhermetic checks, ignored or externally managed locks, or unsupported layouts. A failed or uncertain step below disables reuse without changing Build's verdict.

1. From the project map, require every configured lint, typecheck and full test command. Record only checks that actually ran and passed. An explicit `<unset>` lint or typecheck needs no check. A single test command or `test` maps to `unit`, and `test:NAME` to `NAME`. Require unique, unambiguous names matching `[A-Za-z0-9_.-]+`. Reject named suites called `unit`, `lint`, `typecheck`, `full_suite`, `targeted_tests` or `red_test`. Include `full_suite` only when every suite passed. The helper checks the root `AGENTS.md` Test, Lint and Typecheck bullets independently. For multiple suites it accepts `&&` between test script commands, for example `npm test && npm run test:db`. Unrecognized layouts run fresh checks.
2. At the repo root, resolve `git symbolic-ref refs/remotes/origin/HEAD` to `origin/<default>` by stripping `refs/remotes/`. Use a checked `git ls-files -z --cached --others --exclude-standard` listing, split on NUL only. Pass one `--dep PATH` for every package-lock.json, pnpm-lock.yaml, yarn.lock, bun.lock, poetry.lock, uv.lock, Pipfile.lock, Cargo.lock, go.sum, composer.lock and Gemfile.lock at any depth. Stop reuse on a failed listing, missing, unreadable or symlinked lock, or unencodable path.
3. Keep the ordinary 10.4 receipt. Save this invocation's exact check and dependency arguments. Only after 10.5 and a successful 10.6 audit, verify the 10.4 receipt against the final tree with `verify --requires LIST --json`. Require the same base, runtime and tested files, including hook edits. On a hit, repeat that successful Build write once with the saved arguments and `--qa-run ID` so proof names the final HEAD. Never reconstruct checks from the merged receipt. The helper independently checks lock membership and hashes. If either write failed, or `verify --qa-run ID --base origin/<default> --requires LIST --json` on the final receipt misses, omit the ID. LIST is the complete comma-separated set from step 1.

## The three trailers

**Trailer schemas.** These three are the branch's whole evidence record, so they live here rather than in a reference:

- **`review-verdict:`** — one per post-build review commit. Required keys: `verdict` (`approve`/`revise`/`reject`), `reviewer` (`cross-agent` normally; `single-agent-fallback` / `en-review-host-fallback` when the cross-agent peer was unavailable — the value IS the recorded reason a fallback was used, and it records which fallback), `mode`, `units_covered` (JSON array of **every U-ID built this run**), `findings_count`. A unit counts as reviewed when its U-ID appears in some `review-verdict.units_covered` on the branch. A fallback `reviewer` maps to `branch_review_pass: fallback_completed` — valid, because the field records why the cross-agent peer was not used.
- **`simplify-verdict:`** (EN07) — emitted on the **same** commit, so the `/en-simplify` pass is auditable rather than prose. Required keys: `outcome` (`completed` / `not_applicable` / `failed`), `reason` (non-empty and REQUIRED when `not_applicable` or `failed`: `docs-only`, `trivial:<10-lines`, `--no-simplify`, or the gate regression that reverted it), `findings_count`, `units_covered`. **`--no-simplify` records `{"outcome":"not_applicable","reason":"--no-simplify",...}` explicitly — a visible, recorded opt-out, never silence.** A **missing** `simplify-verdict:` trailer is NOT a legitimate skip; the audit treats it as `missing` and fails. **`--review none`** likewise records the branch review as a loud, recorded skip (`branch_review_pass: missing`, and the audit fails) — never a silent pass.

- **`verify-verdict:`** (EN56), on the **same** commit: the one line `CHECK verdict` prints, copied and never typed. Take it after the last app-code edit, with the commit's files staged. An `overridden` verdict carries the user's words.

```
review-verdict: {"verdict":"approve","reviewer":"cross-agent","mode":"headless","units_covered":["U1","U2","U3"],"findings_count":1}
simplify-verdict: {"outcome":"completed","reason":"","findings_count":2,"units_covered":["U1","U2","U3"]}
verify-verdict: {"verdict":"verified","depth":"browser","reason":"started from the plan and the diff","checks":3,"carried":1,"runs":2,"tree":"<tree>"}
```

`ensemble-verify-peer-evidence --branch-coverage <range> --require-simplify --require-verify` derives `simplify_pass`, `branch_review_pass` and `verify_pass` from these. It fails when either of the first two is `missing`/`failed`, and when `verify_pass` is anything but `verified`, `not-applicable` or `overridden`. App code that differs from the verified tree, in that commit or a later one, reads as `stale`. Trailers rather than sidecar files because `git interpret-trailers --parse` and `git log --grep` are stable and scriptable.

## What the evidence audit reports

```
Evidence audit — FR07-auth-rotation (5 units)
  ✓ U1 — branch-level review-verdict (approve, covered)
  ✓ U2 — branch-level review-verdict (approve, covered)
  ✓ U3 — branch-level review-verdict (revise→applied, covered)
  ✓ U4 — branch-level review-verdict (revise→applied, covered)  [gated:true]
  ✓ U5 — branch-level review-verdict (approve, covered)

simplify_pass: completed
branch_review_pass: completed
verify_pass: verified (3 checks, 2 runs)
Audit verdict: ok (5/5 units covered by the branch-level review; simplify, review and verification gated)
```

**Each gate line carries its reason when it is anything but `completed`** — `simplify_pass: not_applicable (build config: simplifier off)` reads as loudly as `(--no-simplify)`. A policy set once in `.ensemble/config.local.yaml` and forgotten must be as visible here as a flag typed this morning; that is the whole reason it is safe to move standing policy out of the flag surface.

**The three gate lines are mandatory in every build summary** (the human-visible echo of the durable trailers). A `simplify_pass`/`branch_review_pass` of `missing` or `failed`, or a `verify_pass` that does not hold, makes the audit verdict `failed` even when every U-ID is covered - a skipped simplify, an unrecorded review or unverified work is a build defect, not a clean finish.

A unit not in `covered_units`, or a `missing`/`failed` gate line, makes the audit verdict `failed`; the same table then marks the uncovered units `✗` and names the gate that failed (`simplify_pass: missing` reads "no simplify-verdict trailer on the branch"). The audit surfaces, but does NOT auto-revert — the user decides. If the audit fails **for any reason** (uncovered unit, or a gate that does not hold), the suggested next step changes from `/en-ship` to `/en-review --peer <sha>` on the failing units, or step 10.3a for `verify_pass`, then re-audit - the success path is **blocked** until the audit passes.

## The learning checkpoint, step by step

The checkpoint fires at the very end of the post-build phase, after the audit,
and emits one `learning_checkpoint:` outcome line in the build summary.

1. **Deferral guard.** **Defer** the checkpoint whenever the peer-evidence audit failed (the end-of-build audit at step 10.6) - do not fire it on a build with missing evidence. This covers an uncovered unit **and (EN07) a `simplify_pass` or `branch_review_pass` of `missing`/`failed`** - a skipped `/en-simplify`, an unrun/unrecorded branch review or a `verify_pass` that does not hold blocks the learning checkpoint exactly as a missing review-verdict does. Surface a one-line note that the learning checkpoint is deferred (name which gate failed) and skip the rest. This emits **no** `learning_checkpoint:` outcome value - the checkpoint did not run, so none of the four canonical outcomes applies.
2. **CI short-circuit.** If `CI=true` or `--orchestrated`, record `learning_checkpoint: ci_environment` in the build summary; skip the prompt (nobody was asked; a caller owns the decision).
3. **Determine the capture baseline.** Read `docs/learnings/log.md`; find the latest `## [YYYY-MM-DD] capture | <subject> | <head-sha>` entry. If a `<head-sha>` is present, baseline = that SHA (`git log <sha>..HEAD`). Legacy entry without a SHA → one-line imprecise-baseline notice + `git log --since=<date>` fallback. No capture entries at all → baseline = `git merge-base HEAD <default-branch>` (since branch creation).
4. **Idempotency check.** If the scope is zero commits since the last capture, record `learning_checkpoint: up_to_date` and skip the prompt silently.
5. **Surface the checkpoint prompt** (structured, not a soft prompt):
   ```
   Learning checkpoint
   ───────────────────
   <N> commits since last /en-learn capture (<baseline date or "branch creation">).
   Diff: <X> files changed, <Y> lines.
   Recent commits touch: <comma-separated areas from changed files>

   Worth filing learnings from this build? (yes / skip / details)
   ```
6. **Handle response.** `yes` → invoke `/en-learn capture`; record `learning_checkpoint: captured (<N> learnings)`. `skip` → record `learning_checkpoint: intentionally_skipped` (auditable). `details` → print the commit list + per-area summary; re-prompt.
7. **Policy override.** `build.learning_checkpoint: false` skips the whole step (records `learning_checkpoint: intentionally_skipped (--no-learning-checkpoint flag)`).

The four canonical outcome values are `captured (N learnings)` /
`intentionally_skipped` / `up_to_date` / `ci_environment` (never the bare word
`skipped`). It fires at the `/en-learn` hand-off, after the evidence audit and **outside**
the inter-unit autonomy-contract window, so it is a legitimate terminal
checkpoint rather than an inserted inter-unit pause.

## What `/en-review` returns, and what the host does with it

en-review returns the findings envelope with a `reviewer` field (`cross-agent` normally; `single-agent-fallback` / `en-review-host-fallback` when no peer) plus `reconciliation[]` buckets. `reviewer` records whether the cross-agent property held, which is what the step 10.6 audit gates on. **Host applies** eligible findings per `references/severity.md` (grades and wire shape per `references/peer-contract.md`), as surgical edits: auto-apply `safe_auto`; surface P0 disagreements and high-confidence security or architecture findings; **`conflicting` findings are never auto-applied**; triage `corroborated` first. **Apply every finding in one batch, then verify once**; fix-verify-fix-verify pays a full suite per partial fix. When the batch addressed a P0 or P1, run `/en-review --verify <envelope-path> --mode headless` before 10.4, so the `review-verdict:` trailer records the verdict on the code that ships rather than the code before the fixes (D80). `--review none` skips this step entirely, personas included, and records the branch as review-skipped. It is not "run the review without the peer": when `PEER_AVAILABLE=false` en-review runs its host personas anyway and records `reviewer: single-agent-fallback` or `en-review-host-fallback`, which the audit accepts as `branch_review_pass: fallback_completed`.

**A finding on a changed line is fixed or dropped, never deferred (D125).** Before the batch, take every finding whose location falls on a line this branch changed: the hunks of `git diff <merge-base>` against the working tree, the same tree the review saw, so `/en-simplify`'s uncommitted edits count too. That covers every confidence, and every entry of the envelope's `sub_threshold_findings[]`. Check its claim against the code and name the `file:line` where it holds:

- **True and small** (roughly 30 lines, no design decision): it joins the batch.
- **True but needs a decision:** it is listed in the summary as a `manual` finding for the user. It is not filed as a TD.
- **False, or not worth the change:** it is dropped, with one line of reason in the summary.

**Under `--orchestrated`, no `manual` finding is left open (D156).** The caller ships what Build returns, and a commit after Build's audit ends its run. So settle each one before 10.4: those from the rule above, and the P1 and P2 `manual` rows in `references/severity.md`.

- **A later commit on the branch can undo it:** take the answer you would have recommended. A code change joins the batch. Return one line for each, whether or not code changed: `decided: U<N>: <question>: <choice>, over <alternative>`.
- **It cannot be undone that way:** do not act on it. Ask the user. With no question tool, run 10.4 on the rest of the batch, commit it without the verdict trailers so the audit cannot pass, and end with `needs-decision: U<N>: <question>`.

The pauses in `references/severity.md`'s "When to surface to user" still stop the build. Leaving a security finding at confidence 8 or above as it is counts as deferring it. Run by hand, the build lists `manual` findings for the user as before.

Only a finding outside the diff can be deferred, as `references/severity.md`'s "Agree but defer". The reason, from the triage that produced this rule: of 15 findings `/en-review` once filed below its threshold, 9 were true and small, every one in code its branch had just written, and confidence 4 to 6 did not predict which.

## The audit, in full

6. **End-of-build evidence audit (mandatory, mechanical).** Compute branch-level coverage once, **with every gate**: `$SKILL_DIR/scripts/ensemble-verify-peer-evidence --branch-coverage <merge-base>..HEAD --require-simplify --require-verify --json` → `covered_units`, plus the derived outcome fields **`simplify_pass`** (`completed | not_applicable | failed | missing`) **`branch_review_pass`** (`completed | fallback_completed | failed | missing`) and **`verify_pass`** (`verified | not-applicable | overridden | blocked | failed | stale | missing`). `--require-simplify` makes it **exit non-zero** when either is `missing`/`failed`, so a skipped `/en-simplify` or an unrecorded branch review fails the audit here rather than silently. `--require-verify` does the same unless `verify_pass` is one of the first three. Then confirm every plan U-ID appears in `covered_units`. One branch-level review covers every unit, so a U-ID missing from it is a genuine gap. **Surface a per-unit table plus the three gate lines in the summary** (its shape, and the reason each gate line carries, are in `references/post-build-protocol.md`). **The gate lines are mandatory in every build summary**, and one that does not hold makes the verdict `failed` even when every U-ID is covered.

  A unit not in `covered_units`, or a `missing`/`failed` gate line, makes the audit verdict `failed`; the audit surfaces but does NOT auto-revert, and the user decides. While it fails **for any reason**, the success path is **blocked**: the suggested next step is `/en-review --peer <sha>` on the failing units, then re-audit, not `/en-ship`.
