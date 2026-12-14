# What each watch state means

`ensemble-ship-watch` blocks until the PR reaches a state worth acting on, then
returns `SHIP_WATCH_STATE` with its evidence. This is the mapping from that
state to what `/en-ship`'s watch step does with it.

`checks-settled` means every check has a conclusion, **not** that they passed. A
red check is a settled state the caller repairs; reporting "not clean" as a
non-zero exit would make an ordinary CI failure indistinguishable from an
inability to look at the PR at all, which is the defect this whole path exists
to avoid.

`checks-settled` also waits for review bots that are not status checks. Once
the checks settle, the watch reads the PR's comments for a known bot's state
marker and keeps polling, under the same timeout and heartbeat, while that
marker reports a review running on the head. The bots it knows are the
`REVIEW_BOTS` list in the script; today that is the ChatGPT Codex connector's
`codex-review-state:v1` marker. A marker counts only from the bot's own
account (REST `user.type` is `Bot` and the login is exactly
`chatgpt-codex-connector[bot]`), only as the first marker in its comment, and
only for a review whose `commit_sha` prefixes the head. One such comment
reporting a review running is enough to keep waiting.
`SHIP_WATCH_REVIEW_BOTS_PENDING` names any review still running when the watch
returns.

| `SHIP_WATCH_STATE` | Exit | What this step does |
|---|---|---|
| `checks-settled`, reason `checks-green` | 0 | Fetch findings once (below). No findings → exit `clean`. |
| `checks-settled`, reason `checks-failed` | 0 | A red check is settled, not an error: repair it. `SHIP_WATCH_FAILED_NAMES` names which. |
| `merged` / `closed` | 0 | Exit `settled-externally`, **after the open-findings sweep below**. |
| `head-moved` | 0 | **Cancel a stale tick**: this tick's CI results are dead, because they describe a commit that is no longer the head. Discard them and re-run the watch. |
| `doctor-failed` / `gh-error` | 1 | Exit `blocked`, quoting `SHIP_WATCH_REASON` and `SHIP_WATCH_DETAIL`. No repair attempted. |
| `timeout` | 2 | Exit `escalated`, naming what was still pending: checks, and any review in `SHIP_WATCH_REVIEW_BOTS_PENDING`. |

## Fetching the findings

`scripts/get-pr-comments` returns the complete, paginated set: unresolved
inline review threads, review-submission bodies, and top-level PR comments.
`gh pr view --json comments` alone misses the first two, which would mark a PR
clean while findings are still open.

## What a delegate may do on en-ship's behalf

Being invoked by the watch loop is not itself authorization. `/en-resolve-pr`
acts under the scope this run holds, bounded both ways.

| | |
|---|---|
| **Permitted** | fix, commit, push, reply, resolve threads, on this PR's head |
| **Excluded** | merge, rebase, force-push, approving checks, any branch update this loop did not ask for |

It **may narrow** that scope, deferring an item as `needs-human`, and **never
widen** it. If resolving something would require an excluded action, it comes
back as `needs-human` instead of being done. Reject a result that performed an
excluded action rather than accepting the work and noting the breach.

## Private feedback handoff

Keep the complete successful response in private temporary storage for this cycle. Stop on an incomplete live read. For immediate same-session feedback repair, put the trusted actionable IDs in a private JSON array and run `scripts/ensemble-feedback-snapshot save --host HOST --repo OWNER/REPO --pr N --head SHA --cycle N --ids FILE` with the response on stdin. Bind to the GitHub host and verified remote head. Pass only the returned token to the synchronous resolver as `--feedback-token TOKEN` alongside `--orchestrated`. Never forward it to a new session or cycle. On save failure use ordinary resolution. In a finally step, including handled interruptions, run `scripts/ensemble-feedback-snapshot drop TOKEN` for this cycle and remove the raw response and ID file. Never log bodies or tokens.
