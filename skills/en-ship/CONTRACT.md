# `/en-ship` — contract for calling skills

Owned by `en-ship`. Callers depend on this page, not on `SKILL.md`.

> Reached this page from EN12's plan? Its U10 file list named a different skill
> here. The call-graph check that unit introduced showed otherwise: nothing
> invoked that skill programmatically, while `en-flow`, now `en-conductor`, does invoke this one.
> The derived set is the source of truth, which is the point of deriving it.

## Accepted invocations

| Form | Caller |
|---|---|
| `/en-ship --in-agent [--no-watch]` | `en-conductor`, after a green build, from a Ship agent already on `ship_model_<host>` and `ship_effort_<host>`, and on that agent's in-session fallback rerun |
| `/en-ship [--no-watch]` | `en-conductor`, after a green build, where stages run in session; `/en-ship` places itself |
| `/en-ship [--no-watch] [--auto-merge]` | `en-fix`, after the change is verified and its receipt gate passes, on a tree that started clean; each flag only when the user gave it |
| `--auto-merge` | arms `gh pr merge --auto --squash`; default OFF |
| `--draft` · `--no-pr` · `--base <branch>` · `--reviewers <list>` | PR shape |
| `--no-watch` | open the PR and stop, skipping the watch loop |
| `--preflight` | run the checks (steps 1 through 8), write the receipt, print the preflight state; no commit, push or PR |
| `--in-agent` | already placed on its model and effort, whether or not the run is in a subagent: never dispatch (D144, D145) |
| `--interactive` | restore the stop-and-ask prompts for scope and plan completion |
| `--no-plan-completion-checkpoint` · `--no-test-on-changed` | skip one preflight step; each records that it was skipped |
| `--allow-secrets` | bypass the secret scan; use sparingly |

## Non-interactive guarantee

**Not guaranteed.** A failed pre-flight (lint, typecheck, targeted tests, secret
scan, merge-conflict check) stops and surfaces rather than shipping. A caller
must handle a stop, not assume a PR exists on return.

## Return

The PR URL plus pre-flight results. With `--preflight`, the preflight state and
the receipt, and no PR. On a stop, the failing check and its output.
Run in a subagent (`--in-agent`), a question it cannot ask ends the run with
the last line `en-ship: needs-input <question>`; the caller asks the user, or
stops and names `/en-ship` to run in session.
A branch with no usable verification stops with
`en-ship: needs-input verification <verdict>: <reason>`. Ship never runs it:
the caller runs `/en-qa --verify`, or passes back the user's own words that
accept the gap. A `failed` check cannot be accepted.
A caller must not treat a reported URL as a completed hand-off when the watch
loop is still running.

## Authority envelope

**This skill is the widest envelope in the toolkit: it pushes and opens PRs.**
That authority does not extend to its callers and cannot be widened by them. It
never force-pushes, never merges directly (auto-merge is armed, not performed),
and never pushes to the default branch without a confirmation typed at run
time. There is no flag for that, so a caller cannot pre-authorise it.
`--allow-secrets` requires an explicit flag precisely because it bypasses a
safety check.

## Cost bounds

The watch loop is bounded; `--no-watch` opts out entirely. The learning
checkpoint does **not** fire here — it belongs to `en-build` alone, so a caller
running both does not get two prompts.

## Recursion

Does not invoke a peer subprocess directly.
