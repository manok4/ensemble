---
type: learning-index
generated: true
generator: en-learn
updated: 2026-12-28
total_entries: 7
---

# Learnings — index

> Auto-maintained by `en-learn`. Do not hand-edit.

## Terms

_(no entries yet)_

## Decisions

_(no entries yet)_

## Solutions

- [A second round of findings inside the first round's fixes is a design signal](repeated-review-rejects-are-a-design-signal-2026-09-11.md) — when round N's findings sit inside round N-1's fixes, the design is generating them
- [A gate over a git file listing passes silently when the listing fails](empty-git-listing-passes-every-gate-2026-09-26.md) — an empty listing reads as nothing to check (`""` is not a pathspec, `.` is), and a valid one can be narrower than the batch: list against the merge-base, `--no-renames`, from the repo root
- [A live-test control that contradicts the agent's own instructions never fires](live-control-that-contradicts-the-agent-never-fires-2026-10-30.md) — a control the model refuses stays green; use a natural edit or a neutral agent body, and see it go red
- [A Codex child that mistypes its workdir looks like a sandbox limit](codex-child-mistyped-workdir-reads-as-a-sandbox-limit-2026-11-10.md) — read the rollout's paths before concluding a child cannot exec; keep long absolute paths out of child messages
- [An agent CLI can accept a permission rule or tool name and silently ignore it](agent-cli-accepted-config-is-not-enforced-2026-12-09.md) — agy accepted search_web and invoke_subagent deny rules and grep_search agent tools without enforcing them, and read `{}` as deny; prove each rule with a live run with and without it
- [A size change can hide a Git filter write](git-status-filter-control-2026-12-20.md). Testing whether a read-only Git command can execute a clean filter, use a same-size edit.
- [A replay that writes its own inputs agrees with itself](replay-that-writes-its-own-inputs-agrees-with-itself-2026-12-28.md) — take each value from the script that produces it, and give every list two entries
