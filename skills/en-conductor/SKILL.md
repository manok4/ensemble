---
name: en-conductor
description: "One entry point: route a request to the right skills and carry it through to a ready-for-review PR, asking only for calls that are really yours. Manual-invoke only. Trigger phrases: 'en-conductor', 'conduct this', 'take this end to end'."
disable-model-invocation: true
---


# `/en-conductor`

> **Running a bundled script.** Anchor every call to this skill's own directory: `SKILL_DIR="<absolute path of the directory containing this SKILL.md>"; bash "$SKILL_DIR/scripts/<name>"`. The trailing `;` is load-bearing. See `references/script-invocation.md`.

A person starts Conductor. It coordinates existing skills and writes no code or plan of its own (D143).

Resolve sub-skills against the host list and match a listed entry verbatim, including namespaces. Pass words directly. On Codex `$ARGUMENTS` expands to empty (D70).

## Invocation

`/en-conductor <request>`, where the request is free text, a path to a design doc, or a Linear issue identifier (`ENG-123`). Only the flags below are flags: any other flag-shaped word in the request stays text, and `--auto-merge` is refused.

| Flag | Effect |
|---|---|
| `--plan <path>` | Take the plan route and skip the Plan stage, building that plan |
| `--no-ship` | Run every stage up to Ship, then report the branch. Nothing is pushed, on either route |
| `--no-watch` | Passed to `/en-ship`, which then opens the PR and stops |
| `--resume` | Continue the last open or stopped run. Refuses any other flag |

## Question policy

This session owns questions. Record each answer with `log question <stage> '<question>' '<answer>'`. Classify each in order.

1. **If running or reading something can answer it, do that.**
2. **If the answer commits an irreversible action, ask.** Irreversible means no later commit on the branch can undo it: deleting or rewriting data outside the repo, a push to the default branch, publishing a package, or any other effect beyond the branch and the PR this run exists to open.
3. **Decide everything else, product and preference calls included.** Take the answer you would have recommended, log it with `log decision <stage> call '<question>: <choice>, over <alternative>'`, and list it in the report.

Keep D142 risk stops, typed Build confirmations, P0 handling and the merge ban. Without `$QUESTION_TOOL`, a reserved call ends with `en-conductor: stopped at <stage>: <question>`.

## Process

1. **Recursion guard.** If `ENSEMBLE_PEER_REVIEW=true`, exit: this skill never runs inside a peer subprocess.
2. **Preflight.** Run `eval "$(bash "$SKILL_DIR/scripts/ensemble-detect-host")"` and read `HOST`. Resolve `$QUESTION_TOOL`: `AskUserQuestion` on Claude Code (a deferred tool; preload it via `ToolSearch`), `request_user_input` on Codex, `ask_question` on Antigravity. Check `git remote`. Stop on error or tracked edits. Name them, never stash. Require the trail helper and both resume and Fix outcome files to exist.
3. **Route.** State the route in one line with the reason that decided it. Keep the whole request intact. Never split it into multiple runs. Fix owns splitting. The first match wins:
   - `--resume`: read `references/resume.md` before opening a new run. Stop if the reference is missing. Follow it instead of step 4.
   - `--plan <path>` or a `docs/designs/*.md` input: the plan route.
   - A Linear issue identifier: read `references/route-linear-issue.md`, which routes on the issue's state. A published plan is built, a linked design is planned, and any other issue takes the rules below against its title and description.
   - Words asking to explore or compare options: brainstorm.
   - A new product, or `docs/foundation.md` absent with a product-shaped request: foundation.
   - A request matching `## Named, never invoked`: name the command, print `en-conductor: done`, and stop. No trail is written.
   - Otherwise test the request's words, and the content of any file it names, against `references/plan-or-fix.md`. Any condition takes the plan route and none takes the fix route. No diff exists yet, so the diff-signal check stays with `/en-fix`, whose Triage and Risk re-check catch what routing cannot see.
4. **Start.** Define success in one checkable sentence. Open the run (`references/run-metrics.md`) with `bash "$SKILL_DIR/scripts/ensemble-conductor-trail" start --metrics-ledger "$(bash "$SKILL_DIR/scripts/ensemble-run-metrics" start --skill en-conductor)" --request '<words>' --route <route> --done-when '<sentence>'`. Keep the basename without `.tsv` as run_id. Only Conductor writes this trail. The options value starts with `local_only` if no remote, else `remote_present`, followed only by supplied `--no-ship` and `--no-watch`. Never include the route name or plan path. Log it immediately, e.g. `log decision route options 'local_only --no-ship'` or `log decision route options 'remote_present'`. For `--plan` or a published issue validate the source and `log stage plan skipped '<path or IDENT>'` before next.

   **Free text goes in single quotes, with each `'` written as `'\''`.** On every `start`, `log` and `finish`, and for any path in a shell command. A request, a condition or a stage's reason is data: double quotes would run a `$(...)` inside it, and a heredoc ends at any line equal to its delimiter.
5. **Transition.** Call the trail helper's `next --json` before a stage, after a result and after logging fallback or redispatch. Treat JSON as data. Stop on error, invalid output, unknown check, changed `run_id` or missing or mismatched gate. Use route, options and plan_source without relaxing restrictions. On `stop` give the reason, never dispatch. On `finish` log remaining disabled skips with reasons and report once.

   Only `check` can dispatch. Require the stage's check below in `requires`, enforce every check and obtain approvals independently. For `pr_reconcile` verify prior effects before retry, resume or fallback. Confirm an existing PR's head and outcome. Never redispatch for it. Stop on uncertainty or failed lookup. Never repeat an uncertain push. For `confirm_remote` require user confirmation before a possible push, never on local-only or no-ship runs. Without a question tool stop.

   Immediately before dispatch match `latest` to this check, then `log decision STAGE started RUN_ID` with lowercase stage and saved ID. From QA onward the marker checks branch and HEAD against the last successful stage. Stop on drift or write failure. Never mark skips started. Log and print each result with `log stage <stage> <ok|skipped|failed> '<evidence>'`. Explain skips. An `out-of-order` refusal wrote nothing, so call `next` and follow it. A passed stage is never reopened: if its result was wrong, finish `stopped`. Failure stops until explicit resume. Fallback and redispatch require a fresh check for the same stage.
6. **Report.** Include route, goal, result, stages, questions, decisions, the calls you made without asking under their own heading with alternatives, the QA summary and review link whenever a `qa` stage row is `ok` or `failed`, on the fix route the `en-fix:` line verbatim, and PR URL and state or local branch. Close once with `finish <done|stopped> <stage> '<reason>'` then, if it prints a path, `bash "$SKILL_DIR/scripts/ensemble-run-metrics" finish '<that path>'`. End with `en-conductor: done` or `en-conductor: stopped at <stage>: <reason>`.

## Stages

| Stage | Where | Required check | Invocation | Gate |
|---|---|---|---|---|
| Plan | session | `plan_source_check` | invoke `/en-plan --orchestrated --branch-on-default y <request>`, skipped under `--plan` | plan file at `status: open`, with its path logged as the stage's evidence. `draft` stops and names `/en-plan --resume`. A `plan_store: linear` refusal stops and repeats its next command. For an issue, `references/route-linear-issue.md` owns the invocation and the gate |
| Build | agent, or session | `build_audit` | invoke `/en-build <plan-path> --orchestrated` | audit `verdict: ok` and a `review-verdict:` trailer in `git log <merge-base>..HEAD`. Before logging `ok`, log each `decided: ` line as `decision build call '<the rest of the line>'`. A `manual` finding still left for the user is handled as `needs-decision`. A failed audit stops before Ship and names `/en-review --peer <sha>`. `gate_required: U<N>` or `needs-decision: U<N>: <question>` logs `decision build redispatch '<the line>'` and reruns `/en-build <plan-path> --from U<N> --orchestrated` in session, where the skill's own prompt reaches the user |
| QA | agent | `browser_qa` | invoke `/en-qa`, only when `needs_browser` is true for the branch diff (`references/diff-signal-detection.md`) | every system check passes, QA exercises at least one flow in a browser and all selected flows pass. Name failed or skipped flows and stop before Learn or Ship. The stage's evidence is QA's summary and review link, per **QA's summary and review link** below |
| Learn | session | `learn_signal` | invoke `/en-learn capture`, only under `## Learn rule`; skipped when Ship is skipped | a `stage` row and a `decision` row either way, never asked |
| Ship | agent | `pr_reconcile` | invoke `/en-ship --in-agent` as an agent and on its fallback rerun, or `/en-ship` where stages run in session, adding `--no-watch` when given; never `--auto-merge`; skipped under `--no-ship` or `local_only` | `gh pr view --json url,state,isDraft` confirms the PR, and the exit state is recorded before logging success. See below |
| Fix | agent | `pr_reconcile` | stop if `references/fix-outcomes.md` is missing. Otherwise invoke `/en-fix <request> --orchestrated`, adding `--no-ship` under `--no-ship` or `local_only`, and `--no-watch` when given | read `references/fix-outcomes.md` for every Fix result, including resumed Fix. Branch on the seven `en-fix:` lines |
| Brainstorm | session | `stage_result` | invoke `/en-brainstorm <request>` | the run ends, naming `/en-conductor <design-path>`, or `/en-conductor <IDENT>` for an issue |
| Foundation | session | `stage_result` | invoke `/en-foundation <request>` | the run ends, naming the next command |

**Immediate QA only.** When the immediately preceding Build passed both gates in this uninterrupted run and returned exactly one `qa_receipt: ID` line matching `^qa_receipt: [A-Za-z0-9._-]+$`, pass `--after-build ID` to QA, never on resume, fallback or redispatch. Keep the ID in memory only. Otherwise omit `--after-build`. Always pass `--browser` when dispatching QA.

**Required scenarios.** Follow `references/browser-check.md`. Use `show` with the reviewed plan and current base. On stale or missing state reassess before proceeding. Pass base and required B checks to QA. For both QA result writes set `ENSEMBLE_QA_BASE` to the same ref (defaults to `origin/HEAD`). The trail verifies the matching ledger or isolation before appending. On resume recheck `verify` before Learn, local completion or Ship. Stale coverage requires fresh assessment and QA, never replay a completed push.

**Browser gate.** For confirmed isolation (empty required map), do not dispatch QA. Use `log stage qa skipped 'needs_browser false'` only in that case. When uncertain, require browser QA. Log the dispatch marker immediately before QA. Wait for the result without appending another row. Ask QA for the list of IDs selected before running flows. Check each against its result. Missing evidence, a driver or URL blocker, zero flows, any Skip or Fail, a system failure or a rejected success write means `log stage qa failed '<reason>'`. Keep any summary and evidence lines, never retry as a skip. Stop even under `--no-ship`. Report what to fix and name `/en-conductor --resume`. The helper verifies the local ledger and page before marking success. Never supply the `browser-verified:` prefix yourself.

**QA's summary and review link.** When QA returns, `ok` or `failed`, log one line as the stage's evidence: `log stage qa <ok|failed> '<summary>; <link line>; <page line>'`, with QA's `link:` and `page:` lines as it printed them. The summary is `<n> flows: <p> Pass, <f> Fail, <s> Skip; <b> bugs fixed`, or `system checks failed: <check>`, or `browser phase skipped: <reason>`. The last two have no evidence lines. For success append `; checks: pass; selected: ["F1","F2"]` to the summary before the link, using the actual selected IDs as JSON. The report omits the verification prefix and prints this row under a QA heading, read from the trail so a resumed run shows it too, and puts the review link on a line of its own: the `link:` URL, or, when it reads `link: none: <reason>`, the `page:` path followed by that reason.

If Learn committed after QA, locate the plan at its current path, reconcile the final diff and record again. For required checks rerun `/en-qa --browser` without a Build receipt and require fresh `verify` before Ship. Do not repeat Learn or rewrite the completed stage. Stop on missing coverage.

Before Ship recheck Build's audit and Git `review-verdict:`. Stop on missing proof. Never repeat Build's `/en-simplify` or `/en-review --cross`.

**Ship's exit state.** `clean` is done. `not-watched` is done with the PR open and CI not watched. `settled-externally` is done when `gh pr view` says merged and a stop when it says closed. `escalated` names the open findings. `blocked` attempted no repair and is not evidence about the code, so it is reported verbatim and not rerun. `/en-ship`'s watch loop is capped at 2 cycles. Under `--no-ship` or `local_only`, the plan route skips Ship, logs `stage ship skipped <reason>`, and the report names the branch and says nothing was pushed.

**QA and Ship have no question tool.** A stop ends the attempt. Ship may return `en-ship: needs-input <question>`, a contract field and not a fallback trigger. Log `stage ship failed 'needs-input: <question>'` and stop, naming the question and `/en-ship` to run in session.

**Build placement.** Build in session when `HOST` is not `claude-code`, or when `grep -Eiq '^- \*\*(Risk:\*\* (destructive|high)|Gated:\*\* true)' <plan-path>` matches, because typed confirmations must reach the user. For a plan in Linear, `references/route-linear-issue.md` says what the grep reads. Otherwise use a fresh subagent. When `HOST` is not `claude-code`, every other agent stage also runs in session: nesting there is unverified.

## Learn rule

Capture only before an enabled Ship, on `Scope widened:` in a commit body, a P0 or P1 applied in review, a logged redispatch or fallback, or a logged `needs-decision`. Ignore routine `ci_environment`. Otherwise log `decision learn skip '<reason>'`. Learn archives the plan. Before logging success, commit only authorized Learn changes in a scoped commit. If unauthorized or other edits remain, stop.

## Stage agents

Use a fresh subagent for `agent` stages (D107). Otherwise report session mode. Send only this verbatim brief and the skill name with exact arguments. Keep all mandatory result fields.

> Invoke the skill named below with these exact arguments. You have no way to ask the user: anything you would ask ends your turn with the question stated. Return the skill's contract fields verbatim, and its last line unchanged.

**Ship's model and effort.** Ship's agent is dispatched with `model` set to `SHIP_MODEL` and `effort` set to `SHIP_EFFORT` (`reasoning_effort` on Codex), both from `eval "$(bash "$SKILL_DIR/scripts/ensemble-ship-model" --host "$HOST")"`. Each is passed only when it is non-empty, so an effort-only config reaches the agent with no `model` (D144, D145). Its in-session fallback rerun keeps `--in-agent`, so a failed dispatch is not retried from inside `/en-ship`. The Fix stage passes neither: `/en-ship` places itself inside `/en-fix`, one dispatch below the Fix agent, the depth D143's check verified.

**Fallback.** Before dispatch record `HEAD`. A refused agent or missing contract logs `decision <stage> fallback '<why>'` and reruns that stage once in session only if HEAD is unchanged, `git status --porcelain --untracked-files=no` is clean and, for Ship or Fix, `gh pr view` finds no PR. Otherwise stop and report what landed. Repeat the approval checks and start marker for every fallback or redispatch.

## Named, never invoked

| Request | Command |
|---|---|
| A bounded autonomous loop | `/en-loop`, which only ever starts by hand |
| A diagnosis with no fix wanted | `/en-debug` |
| Review the branch | `/en-review` |
| Test the work end to end | `/en-qa` |
| Address PR comments | `/en-resolve-pr` |
| Simplify the diff | `/en-simplify` |
| Capture a learning | `/en-learn capture` |
| Diagnose project setup | `/en-setup` |
| Clean doc drift | `/en-sweep` |
| Prune the test suite | `/en-test-audit` |

## What this skill never does

- **Never merges,** and never passes `--auto-merge`. Every route stops at a ready-for-review PR.
- **Never lifts a risk stop.** A caller's words are not the user's (D142).
- **Never starts `/en-loop`.** It names the command.
- **Never pushes when there is no remote.** Local-only is a terminal success, not an error to retry.
- **Never guesses a call the question policy reserves for the user.**
