# Resume

`--resume` reads `ensemble-conductor-trail latest` and exits with a message on `no-open-run`. Flags given with `--resume` are refused, so a `--no-ship` run cannot lose its restriction. A trail with no `decision route options` row stops the run and says to pass the flags on a new `/en-conductor`: never read a missing row as no flags.

It calls `resume --metrics-ledger`, opening a metrics run the way step 4 does, then reads the route from the last `decision route plan` row or else the `start` row, the flags from the `decision route options` row, and the plan path from the `plan` stage row's evidence. A stage counts as finished only on a `stage` row whose `what` is `ok` or `skipped`. Then check the code still matches what those rows describe:

- **The last finished stage is `build`, `qa`, `learn` or `ship`:** its `branch` and `head` must equal the current branch and `HEAD`. If either differs, stop and name both, because earlier Build or QA results may no longer describe the code. The report names `/en-review` and `/en-ship` as the way forward by hand.
- **The last finished stage is `plan`:** its `head` must be an ancestor of `HEAD`, since Build commits and may create the branch. If it is not, stop and name both.
- **The fix route with commits past the default branch:** stop, because a fresh `/en-fix` would re-triage committed work. Name its own continuation: `/en-review --mode headless`, then `/en-ship`.

Then continue at the first unfinished stage, re-invoking the skill: `/en-build`'s unit loop records finished units as already satisfied, and `/en-ship` updates an existing PR. A `stopped` run resumes the same way. Use the Stages table in SKILL.md. Never pass an immediate QA receipt on resume.
