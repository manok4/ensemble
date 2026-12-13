# Fix outcomes

| Last line from `/en-fix` | What happens |
|---|---|
| `en-fix: shipped <pr-url> <exit-state>` | Confirm the PR, and apply Ship's exit-state meaning |
| `en-fix: ready <branch>` | Report the branch and that nothing was pushed. Name `/en-qa` as the next step when `needs_browser` is true for the branch diff |
| `en-fix: needs-plan clean <condition>` | Log `decision route plan '<condition>'`, which closes the Fix agent's run, then log the skip and recompute with `next --json`. An identifier under `plan_store: local` stops instead, per `references/route-linear-issue.md` |
| `en-fix: needs-plan edited <condition>` | Stop, name the condition, and say the edits are on the branch. Whether to keep them is the user's call |
| `en-fix: needs-decision <question>` | Classify it under `## Question policy`: answer it from something you can run or read, ask the user only when the answer commits an irreversible action, and otherwise decide it and log the `call`. With no question tool, an irreversible one stops the run with the question. Before redispatching, confirm `HEAD` and `git status --porcelain --untracked-files=no` match what they were when this line returned, or stop and name what changed. Log `decision fix redispatch '<question>: <answer>'`, which closes the returned agent's run. Repeat the dispatch checks and started marker. Redispatch with the original flags plus one `--decision '<question>: <answer>'` per answer so far. Stop after two redispatches |
| `en-fix: split <concern>; <concern>` | Stop and report each concern as its own `/en-conductor <concern>`. Do not run either one |
| `en-fix: stopped <reason>` | Report it verbatim |

**Log the Fix stage on every line that ends or reroutes it,** with that `en-fix:` line verbatim as its evidence: `ok` for `shipped` and `ready`, `skipped` for a `needs-plan clean` that reroutes, logged after its `decision route plan` row so an interrupted reroute still resumes on the plan route, and `failed` for the rest, a `needs-plan clean` that stops included. A `needs-decision` that redispatches logs no stage row. `finish` reads the outcome word and the redispatch count from these rows for the run's rollup.

**A risk stop is not this skill's to lift.** D142 needs the user's own words in the conversation that runs `/en-fix`, so the report tells them to run `/en-fix` directly and say so in their own words. After `needs-plan edited` it says to stash the edits first, because `/en-fix` refuses to start on tracked edits. On `shipped`, the report also names `/en-qa` when `needs_browser` is true for the branch diff, since `/en-fix` ships inside its own stage.
