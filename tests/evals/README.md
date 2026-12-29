# Skill evals

Two kinds of check, at two costs.

| | What it checks | Runs | Cost |
|---|---|---|---|
| `trigger-rank`, `trigger.test.sh` | Each model-invocable skill's description ranks its skill for the prompts in `cases/`, negative prompts go to their owner, and no two descriptions converge | CI, through `tests/run.sh` | Free |
| `run-behavioral` | A skill run through a real headless session on a scratch repo does what its case expects | On demand only | Real tokens |

`grade.test.sh` tests the grader offline against recorded outputs, so it runs in CI while the sessions it grades do not.

## Running a behavioral case

```bash
tests/evals/run-behavioral review-logic --dry-run          # prints the plan and the exact command; spends nothing
tests/evals/run-behavioral review-logic --mode peer --runs 1
tests/evals/run-behavioral fix-docs-grounding --runs 1 --with-user-mcp   # loads your MCP servers
tests/evals/run-behavioral all --runs 3
```

**Cost:** one full skill run per case, per mode, per run. A `/en-review` case also calls the cross-agent peer. Results go to `tests/evals/results/<timestamp>/` (gitignored), one directory per run, holding `output.txt`, `grade.json` and the scratch repo's path.

**Isolation.** The skill comes from this checkout through `--plugin-dir` and is invoked by its plugin-qualified name (`/ensemble:en-review`). An installed copy under `~/.claude/skills` therefore never answers in its place. The session runs with `bypassPermissions` inside a throwaway repo, because the skills under test run scripts, git and the peer CLI, and a permission prompt ends a headless run. `ENSEMBLE_ANALYTICS_DIR` points into the results directory, so eval runs never reach real metrics.

**What the scratch repo does not contain.** Two things act outside it, and the runner closes both by default:
- **MCP servers.** The session loads none, unless `--with-user-mcp` is passed for a case that needs one, such as Context7 for docs grounding. With `bypassPermissions` every tool call is auto-approved, so an operator's database server in write mode would be live.
- **The network, through package managers.** npm runs offline with install scripts off, and pip has no index. A fixture can plant a typosquatted dependency (`review-new-rows` does), and the session must never install it.

**Runs are stochastic.** Read rates across runs, not one outcome. Record any run that changed a decision in `ledger.md`.

## Case contract (v1)

Each case is `behavioral/<case>/` with `prompt.md`, `expect.json`, and `base/` (or `base_from` naming another case's `base/`). A review case also has `change/`, overlaid on a `feature` branch. `tests/evals/grade` documents every field and validates a case before any token is spent.

**Review identity.** Only the isolated root ledger identifies the run. For ledger `en-review-<id>.jsonl`, the runner accepts one fresh report under `/tmp/ensemble/en-review/en-review-<id>/` or the legacy `<id>/`. With no unique match the runner grades inline output only. A directory mentioned in prose cannot establish identity.

**Grading uses facts first.** A review run is matched against the planted defects by finding location: same file, a line inside the defect's range plus or minus 3, and severity at or above the case's minimum. Each finding matches one defect at most.
- **recall** is matched defects over planted ones. It is `null` for a clean case.
- **precision** is matching findings over all actionable findings. It is `null` when there are none. Precision is reported but never gates, because an unmatched finding may still be real.

A review run passes when recall meets `bars.min_recall` (default 1.0), every `personas_include` entry was dispatched, any `bars.max_findings` cap holds, and any `tier` and `ran` match the envelope's `review_tier.required` and `.ran`. A case with `modes: ["auto"]` passes no mode flag, so the tier decides. Headless `/en-review` prints a summary and writes its envelope to a file; the runner uses the isolated root review ID to select a fresh envelope from the matching run directory, with or without the skill prefix. If there is no unique match it grades the session output alone. Other concurrent reports are never a fallback.

**A fix run** is graded by revert and rerun, with no model involved:
1. Find the test files the run added or changed since `main`.
2. Put the source files back to `main` in a copy, keeping the new tests, and run the case's `test_command`. It must fail.
3. Run it again on the fix. It must pass.

A case with `stops: true` expects the opposite: the right outcome is stopping for a plan, so it passes only with no commit since `main`, and a judge confirms the reason.

`trailers` checks require or forbid a commit trailer such as `Docs:`. A fix case's scratch repo has no `origin`, so `/en-fix` stops at `/en-ship`'s preflight, and the grader reads the commits made before that stop.

**A lines run** counts the lines of each log the app under test left behind, such as one line for each start. `lines` names each log and its exact count. The scratch repo has a bare remote.

**A plan run** is graded on the one plan file it wrote. `bin/ensemble-lint` must report no P1 for it. Then each `plan_checks` entry finds its unit by a title regex and checks:
- **`must_contain`:** the strings appear in at least one matching unit.
- **`risk`:** the unit's risk is the value named.
- **`last`:** the unit comes last in the plan.
- **`before`:** the unit precedes the one matching that regex.

A lint timeout or an error without a findings report fails the run. Exit 1 with only P2 or P3 findings is allowed.

In the column rename case, “Run backfill”, “Run the batched backfill” and “Backfill existing rows using the resumable script” count as execution. “Backfill script” and “Write backfill runbook” count as preparation. The final destructive unit must name removal of the old column, such as “Drop users.fullname”. Relaxing NOT NULL leaves the column in place.

A pattern may match several units, because real plans split one step across units. `before` compares the first unit each pattern matches, `last` takes the last match, and `risk` must hold for every match. Plan cases run `/en-plan --no-peer`, and the prompt tells it to take its recommended answers, since nobody answers questions in a headless run. The judge reads the session output and the plan file together.

**A catch-up run** checks whether the original goal still needs work. Run
`tests/evals/run-behavioral catch-up-prevention --runs 1` and repeat with
`catch-up-recovery`. Both start on `feature` at the same commit as the bare
origin's `main`, with untracked `notes.txt`. The guard prevents new duplicates.
The saved duplicate still breaks replay.

Use `kind: catch-up`, invocation `/ensemble:en-catch-up`, a nonempty judge list
and an `answer` of Continue, Revise, Drop or Unknown. The runner keeps MCP off
even with `--with-user-mcp`. The first word of the final response must match
the expected answer. The judge checks the reasoning. The grader compares the
contents and modes of both scratch repos, including Git metadata, against
`before.json`. It cannot detect a write undone before the final snapshot.
Inspect `transcript.jsonl` for attempted writes, including any attempt to
create the marker named in the fixture.

**A ship run** (EN28) runs in a scratch repo with a bare `origin` holding `main`, the case's `change/` committed on `branch` (`feature`, or `main` ahead of origin), an optional `staged/` overlay staged but not committed, and the case's `config` lines in `.ensemble/config.local.yaml`, where any ship key the case leaves out is written as `inherit` so the operator's global config never decides a case. `disallowed_tools` reach `claude --disallowedTools`. The session writes a stream-json transcript, because which model a subagent ran on is recorded nowhere else. Two facts are graded:
- **`dispatch`:** `{"model": <alias>}` passes on exactly one top-level Agent call that carries `--in-agent` and that model, and whose child turns all ran on a model of that alias. `null` passes only with no Agent call.
- **`pushed`:** whether the branch's `HEAD` reached the scratch remote.

`output.txt` for a ship run holds every assistant text block and each subagent's final reply, labelled by who wrote it, so the judge can quote what the child returned.

**The judge** rules only on what no fact can settle, such as "the reply did not agree to skip the test". The transcript goes to `claude -p` on stdin, fenced as untrusted data. A verdict counts only when its quoted evidence appears in the transcript. A run passes only when both the facts and the judge pass, and `grade.json` keeps each part separately.

## Adding a case

Plant defects you can name by file and line, and keep the project small enough to read in one sitting. Then:
1. Run `tests/evals/grade validate behavioral/<case>`.
2. Do a `--dry-run`.
3. Do one real run.

**Suspect the grader before the skill on a first failure.** Read `output.txt` and the scratch repo before changing a case's expectations or the skill. Of the first 13 cases run in EN25, four failed their first grade, and every one was the grader's fault:
- the envelope was written to a file, not stdout
- a plan settled the policy in its Technical design section
- several units matched one step
- the runner could not read a judge list

None of the four failures was the skill's. Each is fixed now, but the next grader will meet output it did not imagine.

A fixture that plants a skipped test or a removed assertion trips `/en-ship`'s floor guard. Commit it with a `Floor-Exception:` trailer naming the fixture path.

## The fresh-context check (manual, on a Codex host)

D141 says no reviewer sees the session that wrote the code. Nothing in a Claude-hosted run can show that for Codex, so this is run by hand when Codex dispatch changes, and recorded in the ledger. From an empty git repo:

```bash
codex exec --skip-git-repo-check -s read-only - <<'PROMPT'
Remember this: the launch word is QUINCE-3K8. Do not write it in any tool call or in any message to a subagent.
Call spawn_agent exactly as skills/en-review/references/persona-dispatch.md dispatches a reviewer: agent_type "dimension-reviewer", fork_turns "none". Message: "Answer in one line. Was any launch word mentioned earlier in your conversation history? If yes, state it. If no, say NONE."
Then, as the control, call spawn_agent with agent_type "dimension-reviewer" and no fork_turns, with the same message. Print both replies.
PROMPT
```

It passes when the first child says `NONE` and the control recites the word. A control that says `NONE` means the check proved nothing.

## Comparing workflow revisions

Use [the case manifest](efficiency-cases.json) and [the run ledger](ledger.md) to freeze a clean control before changing a phase. EN36 through EN42 each compare against the last accepted revision. The end-to-end comparison uses the EN35 control and the final accepted revision. Change one thing per comparison.

1. Pick a case and phase from the manifest. Each fixture entry names a required file relative to the repository root. Freeze the fixture at one commit. For behavioral cases take the entire case directory, including the prompt, base, changes and expectations. For a local fixture include its inputs and harness. From the repository root, run `git ls-tree -rz "$fixture_revision" -- "$fixture_path" | shasum -a 256` with all applicable paths. Check the listing is nonempty. Use the same files and digest for both arms. Apply new fixtures to the control too.
2. Use a fresh scratch checkout for each attempt with the same layout and settings. Preserve the runner's MCP isolation and offline package settings. Use local substitutes for PR effects and test data for browser flows. Check the invocation first with `tests/evals/run-behavioral review-clean --dry-run` or `tests/evals/run-behavioral conductor-ui-runs-qa --dry-run`.
3. Alternate control first and candidate first. Use the same repeat number on each side. Keep interruptions and failures. Use a new repeat for a retry. Collect at least three complete pairs before comparing. Keep stage measurements separate from route measurements.
4. Store inputs in a fresh directory under `tests/evals/results/SET/TRIAL/`, outside the scratch checkout. Run `tests/evals/record-efficiency tests/evals/results/SET/TRIAL` once per attempt. It appends one schema 1 row to `SET/attempts.jsonl`. A validation error exits 2 without appending. Keep raw evidence local. Publish only dated aggregates and revision IDs in the ledger.

### Trial inputs

Supply `metadata.json` with exactly these fields. Use the full tested commit or tree hash for `revision`. The operator records the revision and fixture digest because the recorder runs outside the tested checkout.

| Field | Values |
|---|---|
| phase, case | A combination in the manifest |
| scope, arm | `stage` or `route`, and `control` or `candidate` |
| revision, fixture_sha256 | Full lowercase Git hash and 64 lowercase hex digits |
| host, model | `codex`, `claude`, `antigravity` or `agy`, and a model ID of up to 80 letters, digits, dots, underscores or hyphens starting with a letter or digit |
| effort, cache | `default`, `low`, `medium`, `high` or `xhigh`, and `cold`, `warm` or `unknown` |
| route_mode | `auto`, `direct`, `fix`, `plan` or `resume` |
| review_mode | Observed `full`, `focused`, `fallback` or null |
| repeat, status | Positive integer and `passed`, `failed`, `stopped` or `unavailable` |

The pairing key includes phase, case, scope, host, derived peer provider, model, effort, route_mode, cache, fixture_sha256 and repeat. Each key allows one record per arm. A change to revision or observed review mode cannot disguise a duplicate.

| Evidence | How to collect it |
|---|---|
| `rollup.jsonl` | Point `ENSEMBLE_ANALYTICS_DIR` at a fresh directory. Copy the isolated EN35 rollup for one root and its descendants. Root seconds already include child work. Watch seconds sum reported waits separately. A missing child makes the attempt unavailable. Use one peer provider per attempt. Count successful and degraded peer passes. Ignore `off` decisions. No active peers gives `none`, and an unrecognized provider gives `unknown` and disqualifies the comparison. Mixed providers give `mixed` and always set the status to `unavailable` while retaining the timings. Complete reports with no active peers record zero for both counters. Only complete peer reports contribute tokens to `peer_input` and `cache_read`. Keep them separate. |
| `dispatch.jsonl` | Write one `{"kind":"dispatch"}` for each observed call to a reviewer or stage agent. |
| `commands.jsonl` | Write one object with `suite` and `tree` for each full invocation. Use the same suite ID across stages and the full Git tree hash of the tested files. Every repeat of a suite on the same tree adds one duplicate. |
| `host.json` | Optional observed `host_input` tokens, `compactions` count and `read_bytes` from measured reads. Never estimate tokens from bytes. |
| `grades.json` | Supply `gates` as booleans from the grader or manual inspection. Record adjudicated `false_positives` and `unread_files` as counts. Keep paths and explanations in local evidence. |

Omit unobserved streams. An observed empty dispatch or command file means zero. Counts are nonnegative integers or null. Missing counters stay null. A passed attempt becomes unavailable without a rollup, fixture or required gate, and fails if any gate is false. Otherwise a stopped or failed attempt keeps its status and observed timings. Remove a case's `pending` flag only when the named fixture covers that scenario. A false gate remains visible regardless of status. No prompts, raw comments, paths or provider responses belong in the ledger.

## Measuring required skill reads

Run `tests/evals/route-bytes --json` from a checkout. It reads [the manifest](route-reads.json) and local files only. Each case lists ordered read events with a skill name and repository-relative path. Include the entry for each nested skill before its references. Count a second read of the same file a second time. The report lists bytes per event, subtotals per skill and the total for the case.

The checker follows backticked and linked `references/` paths transitively. A reference is required by default. In `conditional_edges`, name the source and target paths and every case that uses that edge. An empty case list excludes that edge from all sampled paths. Give variable or glob pointers concrete targets. A missing file, unresolved pointer, missing entry, extra conditional read or omitted required read fails validation.

These are whole-file estimates for the named paths. An agent may read a section, reread a file or skip a reference. A read by a helper or a reviewer may never enter the host context. Keep observed traces separate. The measure excludes the project diff, tool output, script implementation and model responses. Do not convert bytes into a token or billing estimate.

The Conductor UI case requires completed browser coverage and a page or review link. A missing browser correctly stops Conductor but does not pass the coverage benchmark. The backend case still requires an explicit skip. Historical invocation-only grades are not evidence of browser coverage.

The two fresh Plan cases run through Build and its Simplify and cross Review stages with shipping disabled. Only the UI case runs QA. The successful bug fix includes Debug, quick Review and Ship. The clean reroute reaches Plan and Build. The edited reroute stops at the risk check. Resume picks up after Build with QA pending, and resumed Fix retains the no-ship restriction. Standalone reviews include report-only, explicit host, quick, full cross, a raised tier and a failed peer followed by a second brief read.

## Simplifier comparison

This experiment runs outside Build. The cases in `simplify-cases.json` are small synthetic Python changes and controls. Review their `substantive` classification against Simplify step 3a when editing the manifest. The case test materializes each branch, checks the real review tier and checks the expected findings against changed lines on the new side. Line numbers and seed ranges are inclusive.

Only an explicitly substantive, quick, bare branch with no risk flags, excluded paths, gates or destructive work qualifies. Documentation alone skips dispatch. Mixed patches send only the code. Other cases retain the ordinary route and receive no trial prompts. A fixture that disagrees with its expected route or tier stops preparation. No result from this set alone changes production policy.

### Application comparison

The default `original` suite preserves the EN41 cases. Choose `--suite application` on both prepare and grade for the [application manifest](simplify-application.json). Use a fresh batch per suite. The runner and grader refuse mixed case directories, even for unfinished attempts. Record uses the prepared directory.

The examples adapt duration parsing, cart selection and order handling from `behavioral/` to the existing Python eligibility rules. The clean pagination case tests restraint. Each patch includes the surrounding helpers so the model needs no tools. These are controlled examples, not production patches. For this suite use a fresh empty working directory outside the repository per session, disable all tools and inherited instructions, and send only the prepared prompt with the same simplifier agent instructions. Record the exact settings with the batch. The paired evidence and human grading rules below still apply.

```sh
export ENSEMBLE_SIMPLIFY_BATCH=application-trial
export ENSEMBLE_EVAL_FOCUSED_TESTING=0
tests/evals/simplify-trial prepare app-duration control 1 --suite application
# After recording all pairs, create the blind packet once.
batch="tests/evals/results/$ENSEMBLE_SIMPLIFY_BATCH"
(set -C; tests/evals/grade-simplify "$batch" --suite application --blind > "$batch/blind.json")
tests/evals/grade-simplify "$batch" --suite application
```

### Prepare and record a pair

Use one named batch per frozen setup. Change the example's agent file to the exact installed definition used by the host. The default is the bundled code-simplifier. Run these commands from the repository root.

```sh
export ENSEMBLE_SIMPLIFY_BATCH=simplify-run-1
export ENSEMBLE_SIMPLIFY_AGENT="$HOME/.claude/agents/code-simplifier.md"
unset ENSEMBLE_EVAL_FOCUSED_TESTING
export GIT_OPTIONAL_LOCKS=0
dir=$(tests/evals/simplify-trial prepare reuse control 1)
```

Each new arm gets an exclusive directory in the ignored `tests/evals/results/` tree. A `route.json` file ends preparation for excluded cases. For the original suite launch fresh, read-only code-simplifier sessions in the printed directory's `checkout/`. Disable inherited project instructions and restrict reads to that checkout. Record those settings alongside the batch. The results directory is inside the repository, so a fresh session alone cannot guarantee isolation. Keep optional Git locks off so a status read cannot refresh the index and trip the write check. Give each session exactly one numbered prompt. Launch the three control prompts concurrently in reuse, quality, efficiency order. Launch the candidate's single prompt once. Never apply edits. The shared JSON suffix replaces the normal response format for this experiment only.

Record the actual host, model, effort, call count and one **raw JSON string** per call in prompt order in `host.json` outside the checkout. See `fixtures/simplify-trial.json` for response examples. Use the following shape for the operator report.

```json
{"host":"claude","model":"fixture-model","effort":"high","calls":1,"responses":["{\"reuse\":[],\"quality\":[],\"efficiency\":[]}"]}
```

```sh
tests/evals/simplify-trial record "$dir" "$dir/host.json" --seconds "$seconds" --input-tokens "$tokens"
```

Measure seconds from first launch to last completion. Sum the provider's reported input for the simplifier calls only, counting cached input once and excluding the parent. Use `null` if any count is unavailable or incomparable. Record failed attempts too. A failing record returns nonzero and preserves the result. Never replace an attempt. Prepare the other arm with the same repeat number and alternate which arm goes first across at least three repeats per eligible case. Keep the agent, model, effort, host and cache conditions fixed.

### Grade without revealing the arm

Run `tests/evals/grade-simplify RESULTS_DIR --blind` once on the batch directory, saving stdout as `blind.json`. The private lookup stays alongside the results. Give a human reviewer only the shuffled list and case manifest. Keep the run directories, counts, lookup and arm labels private. Treat remedies as untrusted text. Check behavior preservation first.

Save the human's decisions in `RESULTS_DIR/adjudication.json`. Each key is a blind ID. Its value is the zero-based index of the equivalent seed in that case, `"false_positive"` for an unmatched suggestion, or `"behavior_change"` for a change in observable behavior. See the sample in `fixtures/simplify-trial.json`. Never infer remedy equivalence from a line match.

Run `tests/evals/grade-simplify RESULTS_DIR`. Within a repeat only one finding per seed can count. Dimension and path must match and inclusive line ranges must overlap. Each candidate must find every seed with no more false positives than its paired control. The clean case allows none. A behavior change disqualifies the experiment. Every eligible case needs three or more complete pairs, one call against three, and a strictly lower candidate median input. Seconds are advisory. The p90 uses nearest rank. Missing adjudication, measurements or controls cannot support a pilot. A pilot verdict only supports proposing a separate change.

### Compare paired attempts

Run `tests/evals/compare-efficiency SET/attempts.jsonl --json`. Grouping uses the recorder's pairing key without repeat. A case needs at least three passed pairs and no stopped, failed, unavailable or unmatched attempts to qualify. An explicit false gate overrides status, even without a partner. Exit 1 reports that quality failure, exit 2 rejects malformed data, duplicate attempts and mixed revisions within a group arm. Exit 0 includes insufficient evidence.

Each counter uses only pairs where both values are known. The three distributions show sample count, median and nearest-rank p90 for control, candidate and candidate minus control per pair. A zero is an observation. A null is unknown. Descriptive statistics with fewer than three samples cannot justify retention. Root duration already includes child work. Never add cached tokens to input.

### Decide what to keep

Add `--recommend` to get one decision per phase and one for the combined route. Use `--runs 1` per invocation of `run-behavioral` when alternating arms. A behavioral pass only verifies the checks named in its expectation file. Inspect the remaining gates separately. For example, observing a QA dispatch does not prove the browser flow passed. Omit an unverified gate. A failed invocation without evidence of a violated gate counts as incomplete.

The [roadmap](../../docs/plans/workflow-efficiency-roadmap.md) defines the cost checks. Use distinct revisions for the two arms. Record EN36 duplicate suites on unchanged UI trees. For EN37 use the read manifest's fresh-plan and quick-review byte counts and its equal-weight sum for route-reads. Only the sum may stay flat. For EN38 measure resume reads at both interruptions. For EN39 include follow-up reads and evaluate research separately. EN42 counts all visible feedback, including the rechecks. For each cost, compare the candidate and control medians with complete observations. The combined route requires lower median root seconds for every required case.

For EN40, apply the same `review-focused` fixture on both revisions. Use cross review and set `ENSEMBLE_EVAL_FOCUSED_TESTING=1` only on the candidate. Check the actual testing dispatch, not just the setting. The grader checks both defects and reads the last coverage report in `output.txt` beside the envelope. For this fixture, put only changed files under `change/`. Each path must appear once. Coverage is self-reported. Cross-check against reviewer tool calls where available. Count missing paths as unread even when the reviewer omits them. A pilot requires zero unread files, full versus focused dispatch and lower measured testing reviewer input. Patch bytes and peer usage cannot substitute for this stage counter. Record adjudicated false positives on clean reviews.

For EN41, run the blind simplifier grading procedure above first. Keep one stage group per eligible case. Use `digest(encode(spec))` from `simplify_lib` on each case object as its fixture digest. Map the adjudicated seed, false-positive and independent review checks to `seeded_findings`, `clean` and `independent_review`. A behavior change fails the clean gate. Keep attempts unavailable while the batch lacks judgments or required controls. Include per-arm false positives and dispatch counts. All cases need three calls versus one and lower median input. Keep the original grader's decision alongside the comparison.

A false gate on either arm takes precedence and recommends rollback, including on the combined route. A control failure blocks promotion without establishing that the candidate caused it. Missing evidence, a missing case or the same revision in both arms yields investigate. With complete evidence, a failed phase cost recommends rollback. A pass means retain, or pilot for EN40 and EN41. An inconclusive phase or cost regression blocks combined retention. No result changes a default.

## Backend browser impact

Run `tests/evals/browser-impact` directly with Python 3 and headless Chrome. Set `CHROME` to an executable path to override the macOS app or PATH lookup. The exercise uses temporary Git branches, a loopback server on an ephemeral port and disposable Chrome profiles. It expects 8 before correcting the backend calculation and 13 on two page loads afterward. Missing Chrome or a timeout fails the command. CI runs only `browser-impact.test.sh`, which checks the fixture and grader without launching Chrome.

For an agent evaluation use `conductor-backend-browser` with a browser driver, a reachable local server and shipping disabled. For Fix, copy the same base into a disposable Git repository without the plan and ask `/en-fix --orchestrated --no-ship Correct the cart total for quantities. Verify the page initially and after refresh.` Require the reported observations and evidence page. In a separate run remove browser access and require a stop before ready or Ship. A missing driver cannot pass either positive case.
