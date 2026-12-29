---
name: verify
description: Run Ensemble's scripts, skills or installer and check a change in the real product.
disable-model-invocation: true
---

# Verify Ensemble

There is no app. The product is shell and Python scripts, the `SKILL.md` text that tells an
agent to run them, and `./setup`, which installs both. Work in a scratch folder, so nothing
reaches your real skills, metrics or repos.

## Start

From the root of this checkout. Shell state may not survive between commands, so repeat
these lines at the top of each one that needs them:

    ROOT=${ROOT:-$(git rev-parse --show-toplevel)}; W=${W:-$(mktemp -d)}; echo "ROOT=$ROOT W=$W"
    export ENSEMBLE_ANALYTICS_DIR="$W/analytics" ENSEMBLE_RUN_LEDGER="$W/run.jsonl"

Set both to the printed values in later commands. Inside `$W/repo`, an unset `ROOT` would
become the scratch repo. It needs `git`, `jq` and `python3`.

## Sign in

None. A live skill session (below) uses the `claude` login already on this machine.

## Test data

Most scripts read a Git repo. Make one with a base branch and a change:

    git init -q -b main "$W/repo" && cd "$W/repo"
    git config user.name t && git config user.email t@example.invalid
    mkdir -p src docs && echo one > src/app.py && echo one > docs/a.md
    git add -A && git commit -qm base && git update-ref refs/remotes/origin/main HEAD
    git switch -qc work && echo two > src/app.py && git commit -qam change

Then run a script by its full path, `"$ROOT/skills/<skill>/scripts/<name>"`, from there.

## Exercise

- **A script** in `skills/*/scripts/`, `bin/` or `scripts/`: run it on the scratch repo with
  the arguments the calling `SKILL.md` gives it. The comment at the top of the file states
  its usage and exit codes. Check one input it accepts and one it must refuse, and print `$?`.
- **A `SKILL.md`, reference or agent**: run the closest case in `tests/evals/behavioral/`.

      tests/evals/run-behavioral <case> --dry-run      # free, prints the command
      tests/evals/run-behavioral <case> --runs 1       # a real session, minutes and tokens

  With no close case, start a scratch repo and drive the skill from this checkout:
  `claude --plugin-dir "$ROOT" -p "/ensemble:<skill> <request>"`.
- **`setup`, an agent file or a hook**: install into a scratch home and read the result.
  Keep `--quiet`: without it `setup` calls each host CLI, and a signed-out `agy` opens a
  browser sign-in.

      mkdir -p "$W/home/.claude" "$W/home/.codex"
      HOME="$W/home" "$ROOT/setup" --host claude --copy --quiet

- **The guardrail**: pipe a tool call in, and read the decision.

      printf '{"tool_name":"Bash","tool_input":{"command":"rm -rf /"}}' | "$ROOT/skills/en-guardrail/bin/check-guardrail.sh"

## Traps

- `~/.claude/skills` is a different checkout. A bare `/en-*` command or a script under your
  home runs that one, not this branch. Use `$ROOT` paths and `--plugin-dir`.
- `tests/run.sh` passing is not an observation. The caller runs it.
- Some scripts keep state between calls, such as the conductor trail and the verification
  record. One wrong call spoils the next, so start each case in a new scratch repo, and
  take the calls that come first from the calling `SKILL.md`.
- A script copied into several skills must match in each. Run the copy in the skill that
  changed.
- `$?` after a pipe is the last command's. Capture the output first, then print `$?`.
- `setup` without `HOME="$W/home"` changes the real install.

## Clean up

    rm -rf "$W"
