---
type: design
created: 2026-12-19
topic: Should I pick this work back up?
status: accepted
related_plan: EN55
---

# Should I pick this work back up?

## Problem

I open a branch after a week away. Conductor knows I stopped before QA. In the meantime, a different PR may have solved the problem, or the code my change relies on may have moved. Before I spend another hour on the branch, I want to know whether the work is still worth doing.

The best part of [tstack's catch-up](https://github.com/t3dotgg/tstack/blob/main/skills/catch-up/SKILL.md) is the order of operations. It checks whether the problem still exists before explaining where the work stopped. I'd keep that order and its short answer.

## What the user would see

Suppose an old thread proposed preventing a second Build result from breaking a Conductor run. Here's the answer I'd want on 2026-12-19.

> **Drop the duplicate fix.** [PR #192](https://github.com/manok4/ensemble/pull/192) already prevents a second Build result from being recorded. The run can still move on to QA.
>
> Older runs that already contain a duplicate still stop. If recovering one of those was the goal, investigate that run separately.

That distinction is visible in the [regression cases](../../tests/en-conductor/ensemble-conductor-trail.test.sh#L495-L510). A matching PR title alone would miss it.

## Approaches considered

### A. Add a preview to Conductor

`/en-conductor --catch-up` could reuse the run reader in place. It's the smallest change for someone who always starts with Conductor. The latest run belongs to one worktree, though. A standalone fix, a plan opened on another machine or a PR someone sends me may have no matching run.

### B. Offer a separate read-only skill

`/en-catch-up` would work on the current task or a named plan, issue or PR. It could answer "catch me up" in a fresh session without starting Conductor. The cost is another skill to maintain and a copy of Conductor's run reader to keep in sync under [ST4](../foundation.md#st4-skills-are-self-contained-and-lean).

## Recommendation

Choose **B**. Keep it on demand. Someone who already knows what to do can go straight to the existing command. Assume the user wants advice about one piece of work. Leave inbox triage and automatic cleanup out of the first version.

1. **Identify the goal.** Prefer the named target. Otherwise match the current branch to its PR, plan or run. Use the original success condition, including any parts still outstanding. If two targets fit, ask which one. Never substitute the newest unrelated run.
2. **Check today's code.** Compare that goal with the current default branch. Check the PR's actual base too if different. Inspect the relevant behavior, tests and linked work. A closed PR can leave a bug open. An open replacement can be worth waiting for. A patch can apply cleanly after a caller has stopped using the function it changes.
3. **Check what can resume.** For a matching Conductor run, use its [read-only next decision](../../skills/en-conductor/scripts/ensemble-conductor-trail#L329-L337) and respect every stop. Otherwise read the plan, relevant commits and local edits. Check the live PR head, checks and review state when applicable. Mark unavailable facts **Unknown**.
4. **Answer in about 15 seconds of reading.** Lead with the recommendation and its evidence. Include the goal, what remains and one next action. Link the evidence instead of narrating the commit history.

| Recommendation | When to use it | Example next action |
|---|---|---|
| Continue | The goal still matters and the approach fits | Suggest `/en-conductor --resume` if the matching run permits it, or the first unfinished build unit for standalone work. |
| Revise | The goal still matters but a specific assumption broke | Name the smallest change to the approach and the plan or code it affects. |
| Drop | The full goal is satisfied or clearly obsolete | Cite the behavior that proves it. Leave the branch and PR untouched. |

If the evidence cannot support a recommendation, say what's unknown and give the one check that would resolve it. A failed lookup never justifies dropping work.

## Boundaries

The original skill treats a catch-up request as permission to act. Ensemble should stop after the answer. No run writes, branch changes, pushes, comments, closures or resource cleanup. Read remote state without changing the checkout or its refs. Keep no separate handoff file. The skill that eventually acts must recheck its own evidence and approvals, including [Ship's published branch rule](../../skills/en-ship/SKILL.md#L30).

## Devil's advocate

The easiest mistake is a confident recommendation about the wrong work. A run may be resumable while the goal is obsolete. The reverse is possible too. The goal may still matter while the run is unsafe to resume. Report those judgments separately. A stopped run never licenses a shortcut around [Conductor's recovery rules](../../skills/en-conductor/references/resume.md).

## Next step

Use `/en-plan` if we adopt this design. Test the recommendation against two versions of the example above, prevention and recovery. Also cover an interrupted standalone fix with dirty files, a cleanly applying patch whose caller disappeared, an unrelated latest run and unavailable remote evidence. Check that every case leaves local and remote state unchanged.
