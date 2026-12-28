---
name: en-qa
description: "Test the work like a real user: lint, typecheck, tests, then Playwright browser end-to-end on the golden path and edge cases; each bug gets a fix, a regression test and a commit. Trigger phrases: 'test this', 'qa', 'browser test', 'end-to-end', 'verify the feature works', 'click through it'."
---


# `/en-qa`

System checks plus live browser end-to-end testing. Bug fixes commit atomically with regression tests.

> **Running a bundled script.** Anchor every call to this skill's own directory: `SKILL_DIR="<absolute path of the directory containing this SKILL.md>"; bash "$SKILL_DIR/scripts/<name>"`. The trailing `;` is load-bearing. See `references/script-invocation.md`.

## Process

1. **Resolve context.** Establish once: the branch and its base, the changed files, and **whether a human is driving**. A caller (`/en-build`, `/en-loop`) drives this unattended; a person invoking it directly does not. This skill is model-invocable on purpose: a `disable-model-invocation: true` flag would let only a person run it and leave those callers with nothing to invoke. That single fact changes what happens at every prompt below, so resolve it first and state it in the report.

2. **Recursion guard.** If `ENSEMBLE_PEER_REVIEW=true`, exit (peer subprocess shouldn't QA in CI).
2a. **Start the run ledger.** `bash "$SKILL_DIR/scripts/ensemble-run-metrics" start --skill en-qa`. Fire-and-forget; it never blocks a run, and `references/run-metrics.md` states the contract.
2b. **`--verify`: read `references/verify-mode.md`, do what it says, close the run, and stop.** Nothing below applies.
2c. **Read the record.** Run `"$SKILL_DIR/scripts/ensemble-verify-check" verify` per `references/verify-check.md`, with the plan and base. Exit 0 means this branch is verified: print `already verified`, then the date and checks of each run, its page and what `--deeper` would add, and stop. `--deeper`, `--flow` and `--all-flows` go on. `--deeper` runs only edge cases with no row in an earlier run of this branch. `--system-only` is a diagnostic and skips this step.

   Otherwise trace the scope with `references/browser-impact.md`, `record` the checks, naming the affected ones when the record is stale, and `begin`, even on a retry. With no valid snapshot, continue as a diagnostic and report no proof.
3. **Phase 1 — system checks.** With `--after-build ID` from Conductor, try the handoff below. Otherwise ask first whether they already ran on this tree: `bash "$SKILL_DIR/scripts/ensemble-verification-receipt" verify --requires lint,typecheck,full_suite --project-checks --json`. On `valid: true` report them as reused and go on. On anything else run in this order; stop on first failure:
   - Project lint (the lint command `AGENTS.md` declares).
   - Typecheck if applicable.
   - Project test suite, including every named suite.
   On failure: report what failed, surface to user, exit. Don't proceed to browser QA on a broken build.

   **Immediate Build handoff.** Require caller-driven QA and a nonempty `ENSEMBLE_QA_ENV_ID`. Independently read the current project map. LIST starts with `full_suite`, plus every declared lint and typecheck except explicit `<unset>`. Include every test suite. A single command or `test` maps to `unit`, and `test:NAME` to `NAME`. Names must be unique and match `[A-Za-z0-9_.-]+`. Named suites cannot use `unit`, `lint`, `typecheck`, `full_suite`, `targeted_tests` or `red_test`. Resolve `git symbolic-ref refs/remotes/origin/HEAD` locally and strip `refs/remotes/` for REF. On missing or ambiguous inputs, skip lookup and run all checks.

   From the root run `bash "$SKILL_DIR/scripts/ensemble-verification-receipt" verify --qa-run "$ID" --base "$REF" --requires "$LIST" --json` with comma-separated LIST. The helper checks LIST against the project map. Exit 0 with `valid: true` permits reuse for Phase 1 only. Any other result runs the entire phase in order. Label each check reused, executed or unset. Keep browser work, evidence, CI and every post-edit regression check unchanged. Never reuse proof after an edit.
4. **Detect URL.** Browser QA needs a URL. Sources, in order:
   - `--url <url>` flag.
   - PR comment containing a Vercel/Cloudflare preview URL (regex match).
   - Local dev server detection (e.g., `localhost:3000` if a dev server is responsive).
   - User asks if none found.
5. **Select a browser driver, then keep it.** Per `references/browser-driver.md`. First read the requested driver: the `--driver` flag, else `bash "$SKILL_DIR/scripts/ensemble-config-get" qa_driver --allowed auto,host,playwright --default auto --strict`. The flag beats the key. A non-zero exit means the key holds an unknown value: skip Phase 2 and name the value, rather than guessing a driver. `host` or `playwright` uses only that driver, and when it is missing, Phase 2 is skipped with that driver named. The run never falls back to another driver, because a project that set `playwright` to get away from a host pane would get the pane's evidence with no sign of it. `auto` selects in order:
   1. **A host-native browser surface**, if the harness has one that can navigate, inspect rendered state, click and type, screenshot, and read console errors: T3 Code's preview tools, or the Claude desktop app's browser pane. Prefer it: it needs no install and is already permitted. Act one dependent step per message and make the dev server reachable first (`references/browser-driver.md`).
   2. **Playwright MCP**, when present.
   3. Neither → Phase 1 only, and say which drivers were looked for.

   **Never introduce a third stack.** Do not install Puppeteer, a standalone Playwright, or another automation surface to make a run possible; a project that has none is a finding, not a setup task.

   **One driver for the whole run.** After the first flow is exercised, do not switch: element references, screenshots, session and auth state do not carry across drivers, and a run that mixes them produces a report where half the evidence describes a session that no longer exists. Falling back is allowed only before the first flow runs.
6. **Bootstrap the project's test framework if absent.** If the project has no test suite at all and a person is driving, offer to set up the project's preferred framework; the bootstrap is its own commit. This is the project's own suite, installed with consent, and it is not the browser driver: step 5's rule against installing a stack to make this run possible still holds. When a caller drives, record `Skip — no test framework` and continue.
6a. **Browser-phase detector.** Before running Phase 2, classify the change via `references/diff-signal-detection.md`. A recorded B check sets `needs_browser` true. Run Phase 2 only when `needs_browser` is `true` (the diff can change what a user sees or does in a browser) **OR** the user passed `--browser`. When `needs_browser` is `false` AND `--browser` was not passed: skip Phase 2 with the one-line note *"Browser QA auto-skipped — no browser-visible effect; pass --browser to force."* and proceed to the report. **Fail closed:** if the diff can't be classified (no base ref, detached HEAD), treat as `needs_browser: true` and run Phase 2. `--browser` always forces Phase 2; `--system-only` always skips it (and wins over `--browser`).
7. **Phase 2 — browser QA of what was implemented.**

   **Scope first: map the change to flows.** Take the changed files and attribute each to the flows (foundation §6 F-IDs) it can reach, through routes, components, and the modules those import. **Exercise only those flows.** Include every B check, even without a catalogue entry. Use its B number as the ledger `id`, copy its text to `expected` and record what the browser actually showed under `observed`. For exact results set `expected_value` to the independently known string before testing and record the actual string in `observed`. For qualitative results explain the comparison in `comparison` instead. Compare the UI against independent expectations, including bindings, persistence and related screens where relevant. A missing data condition is a Skip. A mismatch is a Fail. For an explicit subset report omitted checks and withhold proof. This is QA of a change, not a release regression sweep: walking twenty flows for a one-route edit spends most of the run re-proving things nobody touched, and buries the finding that matters in a wall of green.

   **Write the flow ledger before the first flow runs.** `<run-id>` is the UTC time Phase 2 starts, as `YYYYMMDDTHHMMSSZ`, and `.test-output/qa/<run-id>/` is the run dir. Put every selected flow into `.test-output/qa/<run-id>/flows.json` with `outcome: pending`, as one object, `{"run_id": "<run-id>", "flows": [...]}`, each entry carrying `id`, `name`, `outcome`, `reason`, `video` and `screenshots`. `video` and each `screenshots` entry are file names relative to the run dir (`F3.mp4`, `F3-golden-1.png`), never repo-relative paths, because the run page resolves them from the run dir. Update the entry as each flow ends; print one line per flow as it completes. A Phase 2 run is long enough for the context to be compacted under it, and after that the only record of which flows were selected, which ran and what each found is this file. The report at step 9 is derived from it, never from memory.

   **When attribution is incomplete, say so — do not fall back to everything.** If a changed file cannot be attributed to any flow (a shared utility, a build-config change, no route map available), exercise the flows you *did* attribute, then list the unattributed files in the report under "impact undetermined". Expanding silently to the full catalogue trades a stated gap for an unstated cost, and the reader can no longer tell which flows were run because they were implicated and which were swept up. `--flow <name>` overrides attribution; `--all-flows` is the explicit way to ask for the sweep.

   For each in-scope flow, exercise the golden path (navigate to the entry point, do what a user would, verify the end state), then only the following edge cases relevant to the affected behaviour, capturing a screenshot at each decision point. Screenshots go to disk in the run dir, with whichever driver; only the path enters the report, so image bytes never sit in context. For a visual bug, capture the element or region at fault rather than the whole viewport, so the evidence shows the defect at a size a reader can judge:

   | Edge case | What to check |
   |---|---|
   | **Empty state** | Form with no input; list with no items; cart with no products |
   | **Maximum input** | Field at the maximum allowed length; pagination at the last page |
   | **Error state** | Trigger a 4xx (bad form data); trigger a 5xx (offline; bad backend) |
   | **Slow network** | Throttle to slow 3G; loading states show; no double-submit on lag |
   | **Double-click** | Click a button twice rapidly; idempotent or single-firing |
   | **Navigate-mid-action** | Submit a form and navigate away at once; either cancels or completes |
   | **Keyboard-only** | Tab through the flow; focus order; every action reachable |
   | **Mobile viewport** | 375x667; the flow still works |

   **Record the golden path.** Start the driver's recorder (`references/browser-driver.md`, "Recording a flow") at the flow's entry point and stop it at the verified end state, or at the failing step on `Fail`. Then run `bash "$SKILL_DIR/scripts/ensemble-qa-evidence" video --run-dir <run-dir> --flow <id> --src <recording>` and store its value, the text after `video: `, in the flow's `video` field. Edge cases are not recorded. A re-verify after a `fix(qa):` commit re-records and replaces the clip. A recorder that fails to start or stop never changes the flow's outcome: the field reads `unavailable: <reason>`.

   **A flow that cannot be driven automatically is Skipped, never faked.** OAuth handoffs, email or SMS confirmation, real payments, third-party APIs without a sandbox: when a human is driving, ask whether to do that step manually; when a caller is driving, record `Skip — needs external interaction: <what>` and continue.
8. **Bug protocol** (for each bug found). A fix changes the tree, so settle this run first (step 9a):
   - Reproduce — confirm consistently.
   - Identify root cause — read source; trace path.
   - Fix in source code. **Fix what the change broke.** A bug in a flow the change did not reach, or behaviour unrelated to the diff, is recorded in the report as a follow-up, not fixed here, unless the in-scope flow cannot pass without it: QA of a change is not a licence to repair the product. Regression tests are sized like the neighbouring test files, one focused test per bug.
   - Add regression test (must fail on unfixed code, pass on fix). It exercises the behaviour through a real interface and asserts the observable result: the output, the state, the side effect. A test whose only evidence is that a source file contains, or no longer contains, some string proves nothing: the text can be dead or commented out, and a behaviour-preserving refactor breaks the test while the bug stays fixed.
   - Atomic commit: `fix(qa): <one-line>`. Body cites the QA flow.
   - Re-verify — `record` the affected checks, `begin`, and re-run those flows and the regression test in a new run directory.
8a. **Done means every in-scope flow has an outcome.** The run ends one of two ways: a report in which **every flow selected at step 7 is marked Pass, Fail, or Skip with its reason**, or a preflight blocker that stopped QA before any flow could run, named alongside what would clear it. Ending in neither, or dropping a flow from the report because nothing could reach it, is the failure this bar exists to prevent — an absent flow reads as a flow that passed.

9. **Output QA report**, from the flow ledger: system-check status, flows exercised, bugs found and fixed, follow-ups recorded, regression tests added, screenshot paths, skipped flows with reasons. When Phase 2 ran, first render the run page with `bash "$SKILL_DIR/scripts/ensemble-qa-evidence" page --run-dir <run-dir>`, then `bash "$SKILL_DIR/scripts/ensemble-qa-evidence" link --run-dir <run-dir>`, and print its `link:` and `page:` lines in the report as `Evidence:`. A `link: none: <reason>` line is reported as it reads.
9a. **Settle.** After every run with recorded checks, `settle --page PATH` stores each result, failures and skips included. A diagnostic, `--system-only` or a narrower `--flow` cannot satisfy a check it did not run. When it refuses the ledger, report incomplete QA.
10. **Close the run.** `bash "$SKILL_DIR/scripts/ensemble-run-metrics" finish`. **Every terminal path closes the run**: a failed Phase 1, a lost driver and a pause for judgement each end here.

## Flags

| Flag | Effect |
|---|---|
| `--verify [--base REF] [--plan PATH]` | One verification by a fresh agent that cannot edit code. What `/en-build`, `/en-fix`, `/en-resolve-pr` and `/en-loop` call. |
| `--deeper` | On a verified branch, run the edge cases no earlier run covered |
| `--after-build ID` | Optional immediate handoff from Conductor only |
| `--url <url>` | Override URL detection |
| `--system-only` | Skip Phase 2 (browser QA). Wins over `--browser`. |
| `--browser` | Force Phase 2 even when the detector finds no browser-visible effect. |
| `--flow <name>` | Run only the named flow; overrides change attribution |
| `--all-flows` | Exercise the whole §6 catalogue, not just flows the change reaches. The explicit way to ask for a regression sweep. |
| `--no-fix` | Find bugs, don't fix; output as a list for triage |
| `--mobile-only` / `--desktop-only` | Limit viewports |
| `--driver <auto\|host\|playwright>` | Force the browser driver for this run; beats the `qa_driver` config key. Step 5 has the rules. |

## When Phase 2 is skipped

Surface a one-line note in the report: "Browser QA skipped — <reason>." Reasons:

- No URL provided and none detected.
- No usable browser driver (host-native or Playwright MCP), or the driver `--driver` or `qa_driver` forced is missing, or `qa_driver` holds an unknown value.
- Branch is doc-only (`git diff --name-only` shows only `docs/`).
- **No browser-visible effect** (detector `needs_browser: false`, no `--browser`) — per `references/diff-signal-detection.md`.
- `--system-only` flag.

## Cross-review

**Off.** Bug fixes from QA are mechanical; over-reviewing them costs more than it surfaces. The user can run `/en-review --peer` ad-hoc on a QA branch if they want a peer pass before shipping.

## Agent autonomy contract (same shape as `/en-build`'s, different cases)

`/en-qa` is autonomous by design. After fixing a bug (or confirming a flow passed), advance to the next flow immediately. **Do not pause** for confirmation, "let me checkpoint before the bigger test surface," or any reason not in the enumerated cases below.

**What `/en-build` shares with this and what it does not.** The shape is the same: a named window, an exhaustive pause list, anti-patterns each carrying a tell, and *advance, not ask* on uncertainty. **The cases are not.** Its five are about units, plans and gates; these five are about phases, drivers and flows, and none of them overlaps. Read that contract for its own window, not as a description of this one.

### Scope of the contract

The contract governs **already-runnable QA flows** — the period after setup has cleared, during which Phase 1 system checks are executing or Phase 2 Playwright flows are running and the bug-fix loop is iterating. Within this window, pauses are restricted to the five cases below.

**Pre-flow setup is NOT governed by this contract.** Specifically, the following en-qa prompts and skip decisions have their own documented handlers and are NOT inter-flow pauses:

- **URL discovery prompt** — when no app URL is found, ask the user. Pre-flow; the QA flow can't start without a URL.
- **Phase 2 skip on doc-only branches / `--system-only` / browser-disabled config** — Phase 2 is correctly skipped; the contract doesn't force it to run.
- **Test-framework bootstrap offer** when none is detected — pre-flow setup question; out of contract scope.

**When a caller is driving, none of those three may block.** `/en-build` and `/en-loop` both hand off to `/en-qa`, and `/en-loop` runs unattended overnight. Each pre-flow question becomes a **Skip with its reason** instead: no URL found, no driver available, no framework to bootstrap. The run continues and the report says what could not be done. A question asked with nobody watching does not fail — it waits, which is worse, because the caller cannot tell a stalled run from a slow one.

Why scope this way: the autonomy bug class is the same as en-build's — agent-initiated checkpoints during the QA loop ("the next flow has more assertions; let me checkpoint"). The contract closes that, without invalidating legitimate pre-flow decisions about whether QA can sensibly run at all.

### Legitimate pause cases within the contract window (exhaustive within scope, no others permitted)

1. **System check fails** at Phase 1 (e.g. test suite red, typecheck broken). The QA flow can't sensibly proceed; surface and stop.
2. **Browser driver lost mid-flow.** A flow that started but lost its driver (MCP connectivity dropped, the host surface closed); surface the gap and skip the remaining flows. *(Distinct from the pre-flow driver selection at setup, which is out of scope per Scope above.)*
3. **Bug found that requires user judgment** to fix (e.g. ambiguous expected behavior; missing requirement). Surface the bug and ask the user.
4. **Bug fix breaks Phase 1 checks** (regression). Stop; surface state.
5. **User-initiated abort.**

### Anti-patterns (explicitly forbidden), each with its tell

A prohibition nobody can detect is decorative, so each of these carries what to look for in the pause itself.

- **"Phase 1 passed; should I proceed to Phase 2?"** Proceed automatically. *The tell: the pause reports a success and asks nothing that would change what happens next.*
- **"Test fixture X is more complex; let me verify before running it."** Run it. *The tell: the reason cites the size or complexity of what is coming, which no answer alters.*
- **"All bugs fixed; should I run the full suite once more?"** The autoflow already does. *The tell: the question proposes work the flow performs anyway a step later.*
- **"Big surface area in the next flow; checkpoint here."** Advance. *The tell: the checkpoint is agent-initiated and lands between flows rather than at one of the five cases.*

### Right response to LLM uncertainty: advance, not ask

If uncertain, continue. The pause cases above and Phase 1's system checks are the safety net. Agent-initiated checkpoints add no protection on top — they just add friction.

## Learning capture

`/en-qa` does **not** prompt for learnings. Learning capture is a single, structured checkpoint at **`/en-build` completion** (after the branch-level review — see foundation D26). If a QA pass surfaces something worth filing, capture it with an explicit `/en-learn capture`; otherwise the en-build checkpoint is the one place the decision is made.

## Budgets and config

Browser QA is the most expensive part of any Ensemble flow, so two caps bound a run, and both live with the test accounts in the repo-local `.ensemble/config.local.yaml` (`/en-setup`'s template carries the keys):

```yaml
qa:
  browser_flow_timeout_minutes: 15   # soft cap per flow; past it, a person is asked to continue or skip, a caller gets a Skip
  max_bugs_to_fix_per_run: 5         # fix the first N; list the rest for follow-up
  test_accounts:
    primary:
      email: qa-primary@example.com
      password: $QA_PRIMARY_PASSWORD   # an env-var reference, never the secret
```

## Output format

```markdown
# QA report — FR07-auth-rotation

## System checks

- Lint: ✓
- Typecheck: ✓
- Test suite: ✓ (247 passing, 0 failing)

## Browser QA

URL: https://preview-fr07.vercel.app
Evidence: link: https://qa-mini.example.ts.net:8443/app/20261112T161420Z/index.html · page: <repo>/.test-output/qa/20261112T161420Z/index.html

### Golden-path flows

- ✓ Sign in (desktop, mobile)
- ✓ Refresh token rotation (golden)

### Edge cases

- ✗ **Bug:** Refresh token race when 2 tabs open (mobile, throttled 3G)
  - **Root cause:** singleFlight TTL too short under network jitter.
  - **Fix:** `src/auth/refresh.ts:34` — bumped TTL from 5s to 10s.
  - **Regression test:** `tests/auth/refresh.test.ts:142` — `expectsSingleRotateUnderNetworkJitter`.
  - **Commit:** `fix(qa): adjust singleFlight TTL for network jitter` (b7c2e1d)
- ✓ Empty form
- ✓ Slow network (throttle 3G)
- ⏭ Keyboard-only (skipped — flow has no keyboard-actionable elements)

## Summary

- 1 bug found and fixed.
- 1 regression test added.
- 4 screenshots captured under `.test-output/qa/`.
```

## Failure protocol

| Failure | Behavior |
|---|---|
| Lint fails | Surface; exit. Don't proceed to browser. |
| Test suite fails | Surface failing tests; exit. Don't proceed. |
| No usable browser driver | Phase 1 only; name the drivers looked for, or the forced one. Never install one to proceed. |
| URL unreachable | Surface; ask user for a different URL or `--system-only`. |
| Bug found but root cause unclear | Surface the symptom; capture screenshot; mark as "needs human" in the report; don't commit a guessed fix. |
| Regression test passes on unfixed code | The test isn't actually exercising the fix. Surface; iterate on the test until it fails on unfixed code. |
| `max_bugs_to_fix_per_run` exceeded (default 5) | Fix the first N; surface the rest as a list for follow-up. |

## Excuses

Each row is an excuse an agent reaches for at this skill's weak points, with the answer.

| Excuse | Answer |
|---|---|
| "Unit tests pass, so the browser pass is redundant." | Phase 2 tests what a user sees, which unit tests never reach. |
| "It's cosmetic; it doesn't need a regression test." | Step 8 requires one for every fixed bug. |
| "It didn't reproduce on one try, so it's not a bug." | Reproduce it consistently before calling it either way. |
| "I can't drive the OAuth step, so I'll mark it Pass." | A flow that cannot be driven is Skipped with its reason, never faked. |
