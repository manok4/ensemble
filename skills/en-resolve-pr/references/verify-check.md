# The verification record

`ensemble-verify-check` decides how deep a branch must be verified, stores one result per check, and says whether earlier proof still holds. Every skill that asks "is this branch verified?" asks it, so no two can disagree. The record is local to the worktree, under `ensemble/verify/` in the Git directory. Never edit or delete it by hand.

Run it from the repo root as `"$SKILL_DIR/scripts/ensemble-verify-check" ACTION --base REF`, with the same target ref throughout, normally `origin/<base>`. Without `--base` it uses `origin/HEAD`. For a planned branch pass `--plan PATH`, the repo-relative plan or its Linear copy. It exits 0 on success, 1 with `verify-check: <reason>` when refused, and 2 on bad usage.

**Stage reviewed work first, new files included.** The helper reads the index. An unstaged edit to a tracked file is refused, and an untracked file is outside the proof.

## Checks

A check is an ID and the result it must show, taken from the plan or the request and never from the output under test. `B<N>` is seen in a browser. `C<N>` is anything else: an API call, a job, a command. When there are C checks, one starts with `Break: ` and tries to break the change.

## Depth

| Depth | When | What runs |
|---|---|---|
| `none` | only inert paths changed | nothing |
| `targeted` | any other path, no B check | each C check |
| `browser` | at least one B check | those flows, plus any C check |
| `full` | a `high` or `destructive` plan unit, an auth or payments path, or four or more B checks | the above, plus `/en-qa`'s edge cases |

Inert paths are test folders and test files, `.github/`, `.claude/skills/verify/`, and prose at the repo root or under `docs/`. Everything else is app code, including a prompt or a `SKILL.md`.

## Actions

| Action | What it does |
|---|---|
| `depth` | Prints the depth, the reason and the app paths. |
| `record` | Reads JSON on stdin: `{"reason": "...", "required": {"B1": "Cart shows $13", "C1": "Break: ..."}}`. Adds checks and keeps earlier results. After app code changes it also needs `"affected": ["C1"]`, or `"all"` when unsure: those run again and the rest are carried. At least one must run. It prints the new depth. |
| `begin` | Opens an attempt and reopens each failed or blocked check. It creates the record from the plan when there is none. |
| `ready` | Notes the time the app answered. |
| `settle --page PATH` | Reads the run's `flows.json` and stores a result per open check. Exit 1 when any check did not pass, after saving them all. |
| `verdict` | Prints one line of JSON and always exits 0. |
| `verify` | Exits 0 only for `verified`, `not-applicable` and `overridden`. |
| `verify --freeze`, `verify --push` | Bind the accepted tree after the last commit, then check it immediately before every push. |
| `override --words TEXT` | Accepts blocked checks in the user's own words. `--unverified` accepts a `missing` or `stale` result. A check that failed on this code cannot be accepted, even once reopened. A check added later ends the override. |
| `holds --from TREE --to TREE` | Exits 0 when only inert paths differ. |
| `recipe` | Prints the repo's verification recipes that apply, nearest first, or `none`. |

## The ledger rows

`settle` reads `.test-output/qa/<run-id>/flows.json`, in a run directory made after `begin`. Each open check needs a row with its `id`, the same `expected` text, and an `outcome`:

- `Pass` needs `observed`, and either `expected_value` equal to it or a `comparison` that explains the match.
- `Fail` needs `observed` and a `reason`.
- `Skip` means the check could not run. It needs a `reason` and reads as blocked, never as a pass.

Pass and Fail also need the evidence: a `screenshots` image taken during the run and saved in its directory for a B check, the `command` that was run for a C check. Keep the run directory until the branch has shipped.

## Verdict

The first match wins: `failed`, `overridden`, `missing` (nothing recorded, a check still open, or a plan's check never recorded), `stale` (app code changed since, or a tracked file has an unstaged edit), `blocked`, then `verified`, or `not-applicable` when nothing needed checking. A moved base, a docs commit and a test commit keep the proof.
