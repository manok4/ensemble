# Resume

Flags given with `--resume` are refused. Run `next --json --resume` before appending anything. Stop on error, `stop` or changed identity. For `missing-options` start anew with explicit flags. For `committed-fix` or drift name `/en-review --mode headless` and `/en-ship`.

Match `latest` to the run ID. Read request and goal from the start row, then only required evidence, decisions and questions. Reconcile effects first. Verify the path from step 4's `resume --metrics-ledger`. Use step 5's `--resume` once.

Build verifies the work now, so the QA stage is retired and only an older trail holds one. A trail whose QA passed or was skipped goes on, and one that ended after Build goes to Learn. Ship refuses a branch with no verification record, so neither can skip the check.

When `next` names stage `qa`, that run cannot continue. Close it if it is open with `finish stopped qa 'retired stage'`. Its Build is finished, so name `/en-qa --verify` and then `/en-ship` for the same branch, or a new `/en-conductor` run.

For `unverified-qa`, stop. Reconcile any push or PR and check its head before further work. `/en-qa --verify` gives current evidence but cannot repair an old trail. Retire that run without editing it. Only start a new run after reconciling prior effects. Never repeat an uncertain push.
