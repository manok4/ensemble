# `/en-qa --verify`

One verification of a branch, for `/en-build`, `/en-fix`, `/en-resolve-pr`, `/en-loop` or a
person. A fresh agent runs the change and cannot edit it. This mode never runs lint,
typecheck or the suite, never fixes, and never asks. What would be a question becomes a
blocked check with its reason.

`CHECK` is `"$SKILL_DIR/scripts/ensemble-verify-check"`. Give every call the same
`--base REF`, and `--plan PATH` when there is one. `references/verify-check.md` states each
action. A refusal, exit 1 with `verify-check: <reason>`, is never worked round: fix what it
names, or report it. The caller has staged its reviewed work.

1. **`CHECK depth`.** On `none`, run `CHECK record` with `{"reason": "<the reason it printed>", "required": {}}`, print the last line below and stop.
2. **`CHECK verify`.** Exit 0 means earlier proof still holds, or the user accepted the gap. Print the last line and stop. Nothing starts. One exception: when a person, not a skill, asked for this run and `CHECK verdict` reads `overridden`, go on, because they want the check that never ran.
3. **`CHECK verdict`.** On `stale` no caller has said what the change reaches, and on `verified` the evidence that step 2 refused is gone, so in both run `CHECK record` with `{"reason": "<the changed paths>", "affected": "all"}`. Keep the `tree_hash` it printed.
4. **`CHECK begin`**, before the agent exists, so it cannot change the tree unseen. When it refuses because app code changed, as after a fix nobody recorded, run step 3's `record`, then `begin` again. Then make the run directory, `.test-output/qa/<UTC now as YYYYMMDDTHHMMSSZ>/`. If that name is taken, wait a second.
5. **Dispatch `verifier`** once, per `references/agent-dispatch.md`, with `HOST` set to `claude-code`, `codex` or `antigravity`, whichever runs you. Its brief holds `skill_dir`, `source` (the request or the plan path), `base`, `plan`, `depth`, `checks` (the open ones from `begin`), `recipes` (from `CHECK recipe`) and `run_dir`, plus any `--url` or `--driver` given. At `full` depth add the edge-case table from `SKILL.md`. Leave out the builder's account of the work and any belief that it works (ST2).
6. **Settle.** Render the page with `"$SKILL_DIR/scripts/ensemble-qa-evidence" page --run-dir <run-dir>`, then run `CHECK settle --page <run-dir>/index.html`. Exit 1 naming checks means the results are saved and some did not pass. When the ledger itself is refused, send the refusal to the same agent once so that it can finish its own ledger. Never write a row for it. A refusal that says the tree changed, or that no attempt is open, never goes back to it. After a second refusal the checks stay open and the verdict is `missing`.
7. **Report.** Pass on each `recipe_fix:` line as it came and edit nothing. The caller decides when to apply it. `CHECK verdict` must still print step 3's `tree_hash`. If it does not, the run changed the code: name the paths from `git diff --cached --name-only <that hash>`, print `verify: failed` and stop. Then print the verdict from `CHECK verdict` as the last line:

   `verify: <verdict>; checks: <p> pass, <f> fail, <b> blocked; runs: <n>; page: <path or none>`

   Above it, give the caller each check that did not pass, with the agent's steps to reproduce it.
