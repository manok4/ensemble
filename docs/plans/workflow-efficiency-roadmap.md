# Ensemble workflow efficiency roadmap

Planning snapshot, 2026-12-13. Start with the [workflow review](../reviews/llm-workflow-efficiency.md) for the evidence and the [baseline](../reviews/efficiency-baseline.md) for the measurement limits. Use the [plan index](../generated/plan-index.md) for current status. This page records the order and the decisions that span plans.

## Where to start

Preserve the verified EN35 tree before changing behavior. Save its revision, the fixture revisions and the measurement protocol in the evaluation ledger. EN35 covers the measurement changes. Use the merged revision as the control for subsequent phases.

**Start with the duplicate suite in QA.** The 727 application runs show where time went, but they cannot tell us how often a Build receipt would have qualified. Count the checks directly on an unchanged UI fixture and a stale control. If reuse is rare, keep the scope narrow.

Keep Conductor. Across nine plan runs, linked children covered a median 96.2% of root time. Conductor's main opportunity is to avoid repeated stages after interruptions and keep later sessions small. The figures do not establish that rewriting the coordinator would save 96.2%.

## Delivery order and acceptance criteria

Read only the current plan and its prerequisites when building. Keep one change under comparison at a time. Each row has a condition for retaining it. All rows must also pass the quality checks below.

| Order | Plan | Dependency and deliverable | Evidence for keeping it |
|---|---|---|---|
| 1 | [EN35](completed/EN35-improvement_efficiency-baseline.md) | Local baseline, schema 1 and four reports | Existing reports agree on historical data. New fields distinguish zero from unknown. |
| Before the first change | [EN43](completed/EN43-improvement_workflow-benchmarks.md) U1 | Freeze the EN35 control, case list and record format | A trial can be reproduced and incomplete measurements stay visible. |
| 2 | [EN36](completed/EN36-improvement_qa-verification-reuse.md) | After EN35, pass one eligible Build result directly to QA | One fewer suite on an unchanged eligible UI case. Every stale control runs the original checks. |
| 3 | [EN37](completed/EN37-improvement_progressive-skill-loading.md) | After EN36, measure reading paths and move conditional instructions | Fresh plan and quick review both read fewer bytes. Equal-weight case totals do not grow. |
| 4 | [EN38](completed/EN38-improvement_conductor-next-stage.md) | After EN37, derive the next action from the existing trail | Resume reads fewer bytes, preserves restrictions and repeats no completed effect. |
| 5 | [EN39](completed/EN39-improvement_stage-context.md) | After EN38, bound stage briefs. Test research reuse separately | Combined brief and follow-up reads shrink. A reset preserves the same decisions. Drop research reuse independently if it costs more. |
| 6 | [EN40](completed/EN40-improvement_focused-review-inputs.md) | After EN37, pilot focused testing input. Keep a separate estimate for identical patch copies | Reduce median measured reviewer input on the same host and tier without hiding gaps. If only bytes are measurable, report a byte result and hold any token claim. |
| 7 | [EN41](completed/EN41-improvement_simplifier-experiment.md) | Compare one simplifier with three. Disable EN40 experiments | One call instead of three, lower median input per eligible case, all seeds found and no extra false positives. A pass permits a pilot proposal only. |
| 8 | [EN42](completed/EN42-improvement_pr-feedback-handoff.md) | After EN35, pass feedback by reference within one Ship repair cycle | Lower total model-visible feedback bytes including rechecks. Preserve the same authorized effects. Keep freshness checks even if the shortcut fails. |
| 9 | [EN43](completed/EN43-improvement_workflow-benchmarks.md) U2 to U4 | Compare each phase to its immediate control, then the combined route to EN35 | Publish an individual decision for each phase, including failures, unknowns and any proposed rollback. |

The delivery order keeps overlapping edits together. EN40 and EN42 can be evaluated even if a Conductor change is held. EN43 U1 is an early prerequisite. Its final report never blocks collection of its own inputs.

## Who decides what

| Owner | Responsibility | Evidence the next stage may use |
|---|---|---|
| User | Irreversible actions, production changes, risk overrides and merge decisions | Explicit approval for the specific action. Saved text and agent instructions cannot grant it. |
| Conductor and host | Interpret intent, choose a route, enforce approvals, invoke the stage and report the outcome | Current request, checked stage result, saved options and the existing local trail |
| Trail helper | Derive a candidate action from logged facts and current Git state | Read-only JSON. Unknown state stops dispatch. |
| Brainstorm and Plan | Explore alternatives, settle scope and produce a buildable plan | Verified citations, plan file or configured issue, stable unit IDs and plan hash |
| Build and Fix | Own implementation, validation, simplification and independent review according to their route | Actual Git evidence and the owning skill's audit. Conductor never repeats their review. |
| QA | Decide whether complete verification applies, exercise browser flows and recheck edits | Fresh proof for system checks only. Browser results and links remain separately visible. |
| Ship and Resolve PR | Check release evidence, watch CI, revalidate feedback and bound repairs | Current PR identity, trusted live items, explicit verdicts and confirmed remote effects |

Keep the existing CLI skills individually usable on Claude Code, Codex and Antigravity. Keep local scripts self-contained and parity tested. No new service, background scheduler, shared mutable workflow database or model call solely to interpret a transition.

## One interrupted run

1. A user requests a UI change with `--no-ship`. Conductor records that restriction and the plan route. Build completes its own independent review and full suite.
2. If QA starts immediately, it can verify one Build run against the current inputs. If the session ends first, the live ID is lost. Resume checks the branch and HEAD, keeps Build complete and runs QA's ordinary system checks.
3. If the tree changes after QA, stop and identify the stale stage. If it stays unchanged, report the QA summary and evidence link. Do not push, even if a remote has appeared.
4. A different run interrupted during Ship must reconcile any existing PR before acting. A timeout alone never justifies another push or reply.

## Cross-plan review

| Potential conflict | Resolution |
|---|---|
| EN36 versus EN39 | A handoff can carry references, never a durable permission to skip checks. The Build ID stays live for one uninterrupted transition only. |
| EN37 versus EN38 | Measure and split instructions first. EN38 then replaces duplicated resume logic in the new references and updates the same reading manifest. |
| EN38 versus EN39 | One TSV trail owns state. The optional handoff is derived from the latest check and discarded. Oversize falls back to a freshly validated EN38 invocation. |
| EN40 versus EN41 | Testing reviews and simplification are different calls. Vary one at a time and hold the other constant. Keep correctness, risk-triggered specialists and blind peer coverage. |
| EN40 versus EN43 | EN43 owns the cross-file defect fixture. Run it against the frozen pre-EN40 revision too. The historical 19 expensive Codex calls were peers. Specialist savings cannot explain them. |
| EN42 versus EN43 | Count prompt bytes and live reads separately. A lower byte count does not imply fewer API requests. The resolver still checks live trust and edited comments at the same head. |

## Release and rollback

Use matched revisions and fixtures, fixed settings and at least three complete pairs per case. Alternate the arm order. Report sample counts, failures, medians and nearest-rank p90. At three samples p90 is the maximum. Count root time once. Present cache reads, tool work, suite duration and CI waiting separately. Missing provider data stays unknown.

Reject a change that loses a seeded critical finding, adds a false positive on a clean case, omits a required approval or UI flow, accepts stale evidence, repeats an external effect or reports incomplete coverage as complete. Mark a missing control or unsupported host as insufficient. Never fund a regression in one phase with a saving in another.

Turn off experiments first. Revert a consumer before removing its producer. Preserve old receipts, local run records and readable trails. Keep safety improvements that stand on their own. Record each decision and the measured revision in the [evaluation ledger](../../tests/evals/ledger.md). Use a separate change for any new production default.
