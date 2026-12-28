# Writing a repo's verification recipe

The recipe is `.claude/skills/verify/SKILL.md` in the repo itself. `/en-qa --verify` hands
it to an agent that has never seen the repo, so it has to answer "how do I run this and
tell whether my change works?" without a search. Never write one without a yes, and never
change one that exists: report what is wrong with it and stop. A monorepo may keep one
per package, and the nearest to the changed file is read first.

## Draft it

Start from `references/templates/verify-recipe-template.md`. Fill it from the repo's own scripts, its
`AGENTS.md`, and any learning about running the app. Keep the six headings and the
`disable-model-invocation: true` line: without that line Claude Code runs a skill with this
name before every commit. Keep it short enough to read in one go.

- **Isolate it.** The stack must not reach production data, a paid service or a customer.
  Many `.env` files point at a real database, so give the processes an environment built
  for the purpose rather than the developer's own.
- **Its own ports.** A port that already answers may be serving another checkout.
- **Secrets by name only.** Write `$QA_PASSWORD`, never what it holds.
- **Scripts when a command is long.** A `start` and a `stop` script sit beside the
  recipe. `start` is safe to run twice, exits 0 only once the product answers, and prints
  `url=`, `log=` and `worktree=`. `stop` ends only what `start` began.

Then run every step once, in order, and keep only what worked.

## Try it on a planted bug

A recipe its author can follow is not yet one a stranger can. Do this once per recipe, when
it is written, and never during a build.

1. In a scratch worktree, undo the app code of one recent fix and do not commit. When no
   recent fix suits, break one visible behaviour.
2. Dispatch a fresh general-purpose agent with the recipe's path and the behaviour the
   product should have. Do not say that a bug was planted. Tell it not to read the git
   history, the diff or the status, and to say where the recipe was wrong or unclear.
3. It passes when the agent reports that behaviour as failed, and the agent's own checks
   pass once the code is restored.
4. Fix what the agent found in the recipe. Remove the scratch worktree.

A miss, a trial that could not run, or a check that stays red on restored code means the
recipe is a draft. Offer it as one, with the reason, and never report it as working.
