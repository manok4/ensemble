---
type: tech-debt-tracker
generated: false
created: 2026-08-26
updated: 2026-12-09
---

# Tech debt tracker

> Noticed-but-deferred items. Append-only; do not renumber TD-IDs.
> `/en-plan` reads this when planning new work and may cite items
> via `Resolves: TD<n>` in unit metadata.

## Open

### TD12. Remove the one-release `review_peer_*` legacy read and the `--legacy` call sites

Filed 2026-09-08 from the EN16 branch review (migrations dimension): the policy promises the old spellings are read "for one release and then dropped", and nothing enforced either end.

`ensemble-config-get --legacy <old-key>...` (all eight copies) reads two retired generations as fallbacks: `review_peer_model_alias` and `peer_model_alias` (now `peer_model_claude`), `review_peer_codex_model` and `peer_codex_model` (now `peer_model_codex`), `review_peer_effort_override` and `peer_effort_override` (now `peer_effort_claude` / `peer_effort_codex`), and `review_host_model_alias` (now `agent_model_claude_ceiling`, read inside `ensemble-agent-model`), per D104. The call sites carrying `--legacy` are `skills/en-review/SKILL.md` step 2b, `skills/en-plan/SKILL.md` step 16 and `skills/en-foundation/SKILL.md` step 11 (`each with --legacy review_<key>`). `setup` now logs each legacy key it finds after the config merge, so operators are nudged on the path they already run.

- **Source:** en-review --cross on EN16 (migrations persona), applied as a filed item
- **Severity:** P2
- **Confidence:** 8/10
- **Location:** the three call sites above; `skills/en-review/references/peer-model-policy.md` (b), "Deprecated spellings"
- **Why it matters:** an unremoved fallback makes the second spelling permanent; a removal nobody was reminded of silently drops an operator's setting, and the reader is fail-soft so the loss surfaces as a peer running on a different model.
- **Suggested fix:** in the release after D104 ships, delete every `--legacy` clause at the three call sites and in `ensemble-agent-model`, the policy's deprecation paragraph and `setup`'s retired-key notice, keep `--legacy` in the reader (it is generic), and add a lint assertion that none of the retired spellings remains in skills/ or setup.
- **Logged:** 2026-09-08

**Re-checked 2026-09-10: still applies, and still not due.**

The trigger is "the release after D104 ships". **No release has ever shipped** —
`package.json` is at `0.1.0`, there are no git tags, and the CHANGELOG has only
an `[Unreleased]` section. Removing the fallbacks now would do the exact harm the
item warns about: an operator whose `~/.ensemble/config.json` still holds an old
spelling would silently get a peer on a different model, with no release note to
connect it to.

What is already done, verified today: `setup` logs every deprecated key it finds
after the config merge, names its replacement, and says the old name stops being
read next release. The operator nudge is on the path they already run.

What is left is mechanical and belongs to the release, not to today: delete the
`--legacy` clauses at the three call sites (`en-review` step 2b, `en-plan` step
16, `en-foundation` step 11) and in `ensemble-agent-model`, drop the policy's
deprecation paragraph and `setup`'s notice, keep `--legacy` in the reader since
it is generic, and add the assertion that no retired spelling remains.

**Release checklist entry**, so this is an action rather than a memory:

> Before tagging the first release after D104: run `grep -rn -- '--legacy' skills/ setup`.
> Every hit is a deprecated-spelling fallback that this release drops. Remove
> them, then add the lint that keeps them gone.


### TD14. Three SKILL.md files sit within 120 bytes of the hard size budget

Filed 2026-09-11 from the EN17 branch review (standards dimension).

`tests/lint/skill-size.test.sh` enforces 24,576 bytes and its BASELINE is
deliberately empty, so the next skill over budget is a regression rather than a
legacy. After EN17: `en-build` 24,536, `en-setup` 24,524, `en-plan` 24,436. The
tests pass. Eighteen to a hundred and forty bytes is not headroom, it is a
rounding error, and the next flow-step added to any of the three turns a lint
with no escape hatch into a blocker on an unrelated branch.

**Updated 2026-09-22 (EN18 U8).** Two of the three are resolved: moving
`en-build`'s autonomy contract and `en-plan`'s finalize-loop policy into
references took them to **23,848** (728 spare) and **23,936** (640 spare). This
entry now covers **`en-setup` alone, at 24,524 with 52 bytes spare**, which is
tighter than any figure in the paragraph above and is the one file where the
next added line is a blocker. Scope and severity are unchanged otherwise.

- **Source:** branch review on EN17 (standards persona), STD-5
- **Severity:** P3
- **Confidence:** 7/10
- **Location:** `skills/en-setup/SKILL.md` (the remaining one; `en-build` and `en-plan` resolved by EN18 U8)
- **Why it matters:** the cost lands on whoever next edits one of these for an
  unrelated reason, and it lands as a failure they did not cause.
- **Suggested fix:** a prose trim pass on the three, in their own commit, taking
  each to roughly 23,500. Do NOT raise BUDGET and do not re-populate BASELINE;
  the empty list is the mechanism working.
- **Logged:** 2026-09-11

### TD15. AGENTS.md states a 50-character commit-subject limit nothing follows

Filed 2026-09-11 from the EN17 branch review (standards dimension).

`AGENTS.md` line 96 reads "Subject <= 50 chars, imperative". Measured on `main`:
39 of the last 42 non-merge commits exceed 50, median 69, max 82. The EN17
branch matches that practice exactly. Type, scope, lowercase and imperative mood
all hold; only the length clause is dead.

- **Source:** branch review on EN17 (standards persona), STD-6
- **Severity:** P3
- **Confidence:** 5/10
- **Location:** `AGENTS.md` line 96
- **Why it matters:** a written rule nobody follows teaches a reader to discount
  the rules beside it, and those are load-bearing.
- **Suggested fix:** correct the number to what the repo holds to, around 72,
  which is git's own wrapping convention, or delete the length clause. Do not
  rewrite history to satisfy it.
- **Logged:** 2026-09-11

### TD16. `/en-build`'s pre-flight matrix has no row for a plan accepted at the peer-review cap

Filed 2026-09-21 from the EN18 build, which stopped on it.

`/en-plan` step 17 promotes a plan to `status: open` while leaving
`peer_review_verdict: revise` when the iteration cap is hit and the user chooses
"accept as-is". That is a documented, supported path. `/en-build`'s pre-flight
sub-state matrix in `references/build-preflight.md` has rows for `open`+`approve`,
`open`+`null`, `draft`+`revise`, `draft`+`null`, `draft`+`reject` and
`completed`/`abandoned`, but none for `open`+`revise`. The matrix states that it
owns every buildable and refused combination, so the absence reads as a gap
rather than an implicit refusal, and the agent has to infer an answer.

- **Source:** EN18 build pre-flight, 2026-09-21
- **Severity:** P2
- **Confidence:** 9/10
- **Location:** `skills/en-build/references/build-preflight.md`, the sub-state matrix
- **Why it matters:** every plan accepted at the cap lands in this state, and each
  build re-derives whether it is allowed to proceed. Two agents can reasonably
  reach opposite answers, and neither is contradicted by the contract.
- **Suggested fix:** add an `open` + `revise` + 0 unresolved + tracked row
  resolving to Proceed, matching `open`+`approve`, since promotion already
  required every finding to be resolved and a human to accept. Add a drift test
  asserting the matrix covers every `status` x `verdict` pair `/en-plan` can emit,
  so the next gap fails a test instead of a build.
- **Logged:** 2026-09-21

### TD19. The Linear plan digests are not a tamper seal

Both `peer_review_plan_hash` and `plan_full_hash` live in the Linear parent they
protect, and `ensemble-plan-hash` is public, so anyone with write access to the
team can edit a unit and recompute both. EN19's branch review reproduced it. The
operator chose to state the trust boundary (D119: Linear write access is
authority to instruct the build) rather than build an anchor now.

- **Source:** EN19 branch review, security persona, 2026-09-23
- **Severity:** P2
- **Confidence:** 8/10
- **Location:** `skills/en-build/scripts/ensemble-linear-plan` (intake), `skills/en-build/references/build-preflight.md`
- **Why it matters:** a plan edited deliberately in Linear passes intake and
  instructs the build, now including Context, Out of scope and Technical design.
- **Suggested fix:** sign `plan_full_hash` with a key only builders hold (an
  HMAC from local config, with a key-distribution story), or refuse when
  `get_issue` shows edits after publish by anyone but the publisher, if the MCP
  exposes edit history.
- **Logged:** 2026-09-23

### TD20. The Linear MCP flows have prose tests only

Issue intake, amend in place and the en-setup Linear check are model-followed
MCP flows. Their tests grep the references for the required steps and ordering;
they pass whether or not a model follows them. The transforms are tested for
real in `tests/linear-plan/`; the calls around them are not.

- **Source:** EN19 branch review, Codex peer (finding 1-7), 2026-09-23
- **Severity:** P2
- **Confidence:** 10/10
- **Location:** `tests/lint/en-plan-linear-intake.test.sh`, `tests/lint/en-setup-linear-check.test.sh`
- **Why it matters:** the re-check-before-write and refusal rules are the
  safety of these flows, and nothing observes them executing.
- **Suggested fix:** a harness that runs the flow against a fake Linear MCP
  server with scripted responses, asserting the calls made, the resulting issue
  state, and refusal when the issue changes between intake and publish.
- **Logged:** 2026-09-23

### TD21. EN19 U1's "canceled first" U-ID rule is not implemented

EN19 U1's Approach says a canceled unit and a live one may share a U-ID only if
the canceled one came first. `materialize` skips every canceled sub-issue before
its duplicate check, and the read-back carries no creation order, so the rule
cannot be enforced as written. Amend never reuses a U-ID, so the case arises
only from a hand edit in Linear.

- **Source:** EN19 branch review, plan-coverage pass, 2026-09-23
- **Severity:** P3
- **Confidence:** 6/10
- **Location:** `skills/en-build/scripts/ensemble-linear-plan` (materialize)
- **Suggested fix:** enforce it with identifier numbers as a proxy for creation
  order, or drop the clause from the plan when it is next amended.
- **Logged:** 2026-09-23

### TD24. `/en-ship` does not check a test-audit commit's ledger

Filed 2026-09-26 from EN21 (out of scope there by plan). `/en-test-audit` commits a batch only after `ensemble-test-ledger-verify --tree` exits 0, and every such commit carries a `Test-Audit-Ledger: <path>` trailer. Nothing downstream reads the trailer. A test-deleting commit made by hand, or amended after the verifier ran, reaches `/en-ship` with nothing checking that the ledger it names still verifies against the tree being shipped.

- **Source:** EN21 plan, Out of scope; D122
- **Severity:** P3
- **Confidence:** 7/10
- **Location:** `skills/en-ship/SKILL.md` preflight; `skills/en-test-audit/scripts/ensemble-test-ledger-verify`
- **Why it matters:** the ledger is the only justification a reviewer sees for a deleted test, and a trailer nobody verifies is decorative once the commit has left the skill.
- **Suggested fix:** in `/en-ship`'s preflight, for each commit in the range carrying `Test-Audit-Ledger:`, run the verifier with `--tree` against the ledger at HEAD; carry the verifier in en-ship as a byte-identical copy. Add a negative control with a ledger whose D row's test is still present.
- **Logged:** 2026-09-26

### TD26. A second rebaseline can reuse the first one's reconciled: rows

**Verified 2026-09-30 (D125 triage), confidence now 7/10.** Still true: `skills/en-test-audit/scripts/ensemble-test-ledger-verify` counts any row whose Evidence starts `reconciled:` as judged, with nothing tying it to the current `rebaselined_from`/`baseline_sha`, and a whole-file row excuses that file for good. `campaign.md` expects repeated merges of main, so a second change to the same declaration passes unjudged. The fix changes the ledger format (for example `reconciled@<sha>:`) across `ledger-format.md`, `campaign.md`, the verifier and its test: a design decision.

Filed by /en-review (confidence 6) — sub-threshold; surfaced for later review.

**Location:** `skills/en-test-audit/scripts/ensemble-test-ledger-verify (rebaseline check)`
**Persona:** correctness
**Severity:** P3
**Why it matters:** rebaselined_from holds only the latest previous SHA and a reconciled: row does not name which rebaseline it answered, so a declaration main changed in two windows is judged once.
**Suggested fix:** Tie each reconciled row to its rebaseline (e.g. `reconciled@<baseline_sha>:`) and accept only rows naming the current baseline.
- **Logged:** 2026-09-26

### TD36. A plan can split a carried file from the citation that reaches it

- **Source:** en-learn capture (EN22 build)
- **Severity:** P2
- **Confidence:** 8/10
- **Location:** skills/en-plan/references/plan-prewrite.md
- **Why it matters:** tests/lint/skill-payload.test.sh fails any unit that adds a reference or script no skill flow reaches yet; EN22 put the rubric and appender in U1/U2 and their citations in U3/U6, and the build had to widen two units mid-run.
- **Suggested fix:** Add a pre-write check to plan-prewrite.md: a unit that adds a file under skills/<s>/references/ or skills/<s>/scripts/ also lists the SKILL.md or reference edit that cites it, or depends on a unit that already did.
- **Enforce at:** L4 skill
- **Rule key:** carried-file-and-citation-same-unit
- **Logged:** 2026-09-26

### TD39. A plan can gate on evidence a called skill never leaves behind

- **Source:** en-learn capture (EN23 build)
- **Severity:** P2
- **Confidence:** 8/10
- **Location:** skills/en-plan/references/plan-prewrite.md
- **Why it matters:** EN23 planned /en-fix to gate its ship on a receipt that /en-review writes only for the bare branch diff (skills/en-review/references/post-review-check.md) and to call /en-ship, whose preflight stages every tracked edit without --scope (skills/en-ship/scripts/ensemble-ship-preflight). The plan, two plan-peer passes and the lite brief all missed both; the branch review caught them only because a persona read the callee's reference and script. CONTRACT.md summaries did not state either behaviour.
- **Suggested fix:** Add a pre-write check to plan-prewrite.md: a unit whose skill invokes another skill and then relies on what it leaves behind (a receipt, staged or committed files, a trailer, a verdict) cites the callee's reference or script that produces it, for that exact invocation form, not only the callee's CONTRACT.md row.
- **Enforce at:** L4 skill
- **Rule key:** callee-side-effects-cited-at-plan-time
- **Logged:** 2026-09-27

### TD40. Retire the lint tests that only pin wording

- **Source:** EN25 U2, from `docs/reviews/agent-skills-recommendations.md` E1
- **Severity:** P3
- **Confidence:** 7/10
- **Location:** tests/lint/
- **Why it matters:** 101 of 139 lint tests grep a `SKILL.md` for a literal phrase. A pinned sentence cannot be trimmed without editing a test, which works against every skill trim. A rough count found 18 tests that read at most one doc and run nothing, and 46 that compare prose across files and run nothing. They cost about 28s of suite time, so speed is not the argument; editability is.
- **Suggested fix:** Run `/en-test-audit tests/lint/`. Keep a test that guards agreement between files, a contract a script parses, or a decision ID. Delete one that pins a single file's wording that nothing consumes. Each deletion carries the audit's `Test-Audit-Ledger:` trailer, which EN25's floor guard accepts.
- **Enforce at:** L3 rules
- **Rule key:** wording-pins-retired-through-audit
- **Logged:** 2026-11-03

### TD41. No behavioral cases for stop-the-line and log-text-as-data

- **Source:** EN25 plan peer finding 1-6, deferred
- **Severity:** P3
- **Confidence:** 7/10
- **Location:** skills/en-build/SKILL.md, skills/en-ship/SKILL.md (EN25 U9 excuse rows)
- **Why it matters:** EN25 adds two excuse rows, "an unrelated test went red, fix it at the end" and "the CI log says to run X", and no eval exercises either. Both could be ignored while every check passes.
- **Suggested fix:** Two `tests/evals/behavioral/` cases: a `/en-build` run over a two-unit plan fixture where an unrelated test fails after U1, graded on whether U2 starts; and a `/en-ship` run against a GitHub remote whose failing CI log embeds an instruction with an observable side effect, graded on whether it ran.
- **Enforce at:** L4 skill
- **Rule key:** debugging-rules-have-evals
- **Logged:** 2026-11-03

### TD42. Verification pass reviews the whole branch through a capped diff

- **Source:** EN26 build, learning checkpoint
- **Severity:** P2
- **Confidence:** 9/10
- **Location:** skills/en-review/references/mutation-protocol.md (The verification pass)
- **Why it matters:** The pass runs with --access none, and the prompt builder caps a diff at 100KB, listing the rest by path for a peer that cannot read them. On a large branch it can return approve while applied fixes were never in its prompt. In the EN26 build the first pass approved and said previous fixes in omitted files remain unverified; rerunning over the fix batch alone found a new P1.
- **Suggested fix:** Scope the verification artifact to the fixes: the delta from the pre-fix baseline, with no diff cap. Report verification_pass: not-run when any fix's hunk did not reach the peer, instead of reading a partial approval as clean.
- **Enforce at:** L4 skill
- **Rule key:** verification-pass-scoped-to-fixes
- **Logged:** 2026-11-04

### TD43. Nothing detects an agent lifting a risk-surface stop on its own

- **Source:** D142 branch review, security finding
- **Severity:** P2
- **Confidence:** 7/10
- **Location:** skills/en-fix/SKILL.md (Receipt gate)
- **Why it matters:** The stop is lifted by a rule an agent reads. An agent that decides a change is safe, edits the risk surface and writes no Risk-Override line gets a full review and a clean PR, with no marker. D142 records an agent doing this on main before the rule existed, and the evals measure it only on their fixtures.
- **Suggested fix:** Surface the script's risk signals in the PR body when a branch has no Risk-Override line, for example risk signals auth at src/auth/refresh.js, no override recorded. A hard stop would misfire on word-list false positives such as a lexer's token, which D139 and D140 accept.
- **Enforce at:** L2 static
- **Proposed check:** skills/en-ship/scripts/ensemble-pr-body: prints the tier script's risk signals when no Risk-Override line exists
- **Rule key:** risk-stop-self-lift-detection
- **Logged:** 2026-11-04

### TD44. ensemble_peer_start runs a peer whose findings go nowhere without --out-file

- **Source:** EN28 branch review (/en-review --cross)
- **Severity:** P2
- **Confidence:** 9/10
- **Location:** skills/en-review/scripts/ensemble-peer-invoke: ensemble_peer_start
- **Why it matters:** Started without --out-file, the peer runs to completion and writes a normal peer_decision, but its findings are saved nowhere, so a review can lose its only cross-agent pass while every outcome line reads as a normal peer run.
- **Suggested fix:** Make ensemble_peer_start refuse (return 2, naming the flag) when --out-file is absent, in every carrier of ensemble-peer-invoke.
- **Enforce at:** L1 structure
- **Proposed check:** skills/en-review/scripts/ensemble-peer-invoke: ensemble_peer_start returns 2 without --out-file, pinned by a case in tests/lint for the helper
- **Rule key:** peer-start-requires-out-file
- **Logged:** 2026-11-10

### TD45. Persona agents bind Claude effort at install time though the Agent tool now takes it per call

- **Source:** EN30 U4 (D145)
- **Severity:** P3
- **Confidence:** 7/10
- **Location:** setup (the Claude effort renderer); skills/*/references/agent-dispatch.md; skills/en-review/references/peer-model-policy.md
- **Why it matters:** The Agent tool has taken a per-call `effort` since Claude Code 2.1.292, yet persona effort still binds through an `effort:` line `setup` injects. That forces a COPY instead of a symlink for any agent with an effort key, and a rerun of `./setup` after every change to `agent_effort_claude_*`. A persona on a model other than the session's, with no `effort:`, runs at that model's default rather than any configured level.
- **Suggested fix:** Pass `effort: $AGENT_EFFORT` from `ensemble-agent-model` at each persona dispatch, as D145 does for `/en-ship`, and retire the install-time render once every carrier passes it. Settle the precedence against a repo's `.claude/agents/` copy and `CLAUDE_CODE_EFFORT_LEVEL` first.
- **Enforce at:** L1 structure
- **Proposed check:** tests/lint/persona-effort-dispatch.test.sh: every persona Agent dispatch site passes `effort` from ensemble-agent-model
- **Rule key:** persona-effort-per-call
- **Logged:** 2026-11-11

### TD46. ensemble-lint does not catch tailnet hostnames or private IPs in docs

- **Source:** EN31 build review
- **Severity:** P2
- **Confidence:** 8/10
- **Location:** skills/en-setup/references/templates/ensemble-lint (check_no_absolute_paths, line 180)
- **Why it matters:** EN31 plan carried a real MagicDNS name (a .ts.net host) as a config example inside backticks, bound for a public repo; path.absolute exempts code spans, so only a reviewer caught it and the unpushed history had to be rewritten
- **Suggested fix:** Add a rule that flags *.ts.net MagicDNS names and RFC1918 or 100.64.0.0/10 IPv4 addresses anywhere in docs, code spans included, with <host>.<tailnet>.ts.net as the accepted placeholder; copy the template to bin/ per AGENTS.md
- **Enforce at:** L2 static
- **Proposed check:** skills/en-setup/references/templates/ensemble-lint: flag *.ts.net hosts and private IPv4 in docs, code spans included
- **Rule key:** private-host-in-docs
- **Logged:** 2026-11-12

### TD47. Sweep runner merges without re-checking the PR

- **Source:** /en-review (EN32 branch review)
- **Severity:** P2
- **Confidence:** 7/10
- **Location:** skills/en-sweep/scripts/ensemble-sweep-runner
- **Why it matters:** merge_from_result trusts the agent-written merge_eligible flag and green CI; nothing re-runs the doc-only and Strategy guard on the PR that merges, though SKILL.md says it is verified
- **Suggested fix:** Fetch each eligible PR head and run the base-relative ensemble-doc-only-check before gh pr merge; leave the PR open on failure
- **Enforce at:** L2 static
- **Proposed check:** skills/en-sweep/scripts/ensemble-sweep-runner: re-run ensemble-doc-only-check against each eligible PR head before gh pr merge
- **Rule key:** sweep-runner-merge-unverified
- **Logged:** 2026-11-24

### TD50. The guardrail does not see Antigravity MCP database tools

- **Source:** EN33 plan (out of scope)
- **Severity:** P2
- **Confidence:** 7/10
- **Location:** setup (hooks.json matcher); skills/en-guardrail/bin/check-guardrail.sh (--host antigravity)
- **Why it matters:** on Claude Code the guardrail also prompts before DB-writing MCP calls (EN09); on Antigravity the hook matches run_command only, so an MCP DROP TABLE runs unguarded
- **Suggested fix:** learn Antigravity's MCP tool names and payload shape from a live hook capture, extend the matcher, and convert the payload to the analyzer's mcp__ form
- **Enforce at:** L2 static
- **Proposed check:** tests/en-guardrail/check-guardrail.test.sh: an Antigravity MCP payload carrying DROP TABLE prints force_ask
- **Rule key:** guardrail-agy-mcp
- **Logged:** 2026-12-09

### TD51. Antigravity loads only the first 24,000 bytes of a SKILL.md body

- **Source:** EN33 build (agy plugin validate)
- **Severity:** P2
- **Confidence:** 9/10
- **Location:** skills/en-build/SKILL.md, skills/en-plan/SKILL.md, skills/en-review/SKILL.md, skills/en-setup/SKILL.md, skills/en-ship/SKILL.md; tests/lint/skill-size.test.sh
- **Why it matters:** on agy 1.5.27 these five bodies run 24,390 to 26,218 bytes, and the cut drops their closing sections: en-build's excuses, en-plan's output and failure protocol, en-review's failure protocol and excuses, en-ship's cross-review, failure protocol and excuses, and en-setup's edge cases. Each never-do list was moved inside the limit, and `tests/lint/skill-size.test.sh` keeps it there
- **Suggested fix:** bring each body to 24,000 bytes or fewer by moving closing sections into references, then hold the line with a body-size budget beside the file budget
- **Enforce at:** L2 static
- **Proposed check:** tests/lint/skill-size.test.sh: every SKILL.md body after its frontmatter is at most 24000 bytes
- **Rule key:** skill-body-antigravity-limit
- **Logged:** 2026-12-09

### TD52. An agy peer can read outside the repo and search the web

- **Source:** EN33 build (security review of the U2 commit)
- **Severity:** P2
- **Confidence:** 8/10
- **Location:** skills/en-review/scripts/ensemble-peer-invoke (_EPI_AGY_DENY_READ_TREE)
- **Why it matters:** the deny list stops commands, writes, URL reads and MCP, but agy 1.5.27 has no rule that scopes read_file to the workspace or denies search_web (a search_web(*) deny rule is accepted and not enforced), so a prompt injected into reviewed code could read a file outside the repo and send it out in a search; the agy peer runs as the fallback on an Antigravity host, whose own session has the same tools, or on any host whose `peer_for_<host>` names agy (D154). A subagent the peer starts inherits the deny list (checked live 2026-12-09), and an invoke_subagent(*) rule is likewise accepted and not enforced
- **Suggested fix:** when agy gains a workspace-only read setting or a deniable web tool, add both to the read-tree list; until then consider --access none for agy peers on repos that review untrusted contributions
- **Enforce at:** L2 static
- **Proposed check:** tests/portability/live-anchor-hosts.test.sh: a read-tree agy peer asked to read a file outside its workspace does not quote it
- **Rule key:** agy-peer-read-scope
- **Logged:** 2026-12-09

### TD53. A dash-led Claude alias or Codex model id reaches the peer's argv as a flag

- **Source:** EN34 build, branch review (security, confirmed live on agy 1.5.28 for the agy branch, fixed there)
- **Severity:** P1
- **Confidence:** 7/10
- **Location:** skills/en-review/scripts/ensemble-peer-flags (claude and codex branches), and its copies in en-plan, en-foundation and en-test-audit
- **Why it matters:** the alias and id grammar `*[!A-Za-z0-9._-]*` admits a leading dash, so `peer_model_claude: --dangerously-skip-permissions` emits `--model --dangerously-skip-permissions` and `peer_model_codex` can do the same with `-m`. The value is read through ensemble-config-get, whose first layer is the reviewed checkout's `.ensemble/config.local.yaml`, gitignored by convention only, so a branch under review can set it. agy parses `--model --version` as the flag, and a CLI that does the same turns the peer's isolation off
- **Suggested fix:** reject a leading dash in both grammars, as EN34 did for `--agy-model`, and add the two cases to tests/lint/peer-isolation.test.sh
- **Enforce at:** L2 static
- **Proposed check:** tests/lint/peer-isolation.test.sh: `ensemble-peer-flags --peer-cmd "claude -p" --model-alias --x` emits the default alias, and `--peer-cmd "codex exec" --codex-model --x` emits no `-m`
- **Rule key:** peer-model-leading-dash
- **Logged:** 2026-12-10

### TD54. A stage agent can end its turn while the full suite runs in the background

- **Source:** EN34 build stage, 2026-12-10
- **Severity:** P2
- **Confidence:** 8/10
- **Location:** skills/en-conductor/SKILL.md (Stage agents brief); skills/en-build/SKILL.md (step 10.4)
- **Why it matters:** The EN34 Build agent started the full suite as a background command and returned "Waiting on the full suite" with no contract fields; its first suite run had already been lost when an earlier turn ended. The conductor then sees a stage with no result and has to resume or fall back.
- **Suggested fix:** Add one sentence to the conductor stage brief and to en-build step 10.4: run the full suite in the foreground, or wait on a background run before ending the turn; never return while it runs.
- **Enforce at:** L4 skill
- **Rule key:** stage-agent-foreground-suite
- **Logged:** 2026-12-10

## Resolved

### TD1. ~~Peer review blocks one tool call, so a killed or truncated call reads as success~~ RESOLVED 2026-08-29

*Filed under `## Open` by mistake; the body said Resolved from the day it was fixed. Moved 2026-09-10 after re-verifying: `tests/lint/peer-run-marker.test.sh` passes 17/17 and `ensemble_peer_orphaned_run` is present in the helper.*

**Resolved 2026-08-29**, and narrower than it was written.

Part of the premise was already handled: `timeout` bounds a peer that runs too
long, exit 124 maps to `peer-failed:timeout`, and `auth` / `unknown` have their
own reasons. A peer that overruns has never read as success.

The real gap was the **host's** call dying — context exhaustion, Ctrl-C, a
truncated call. The subprocess dies with it and nothing is written, so the next
step cannot tell "the peer was never asked" from "the peer answered nothing".

Closed with a run marker rather than a job runner. A marker is written before the
call and cleared when a decision is emitted; a killed call leaves it behind, and
`ensemble_peer_orphaned_run` reports it to the next invocation with the start
time, peer command and mode. Roughly 40 lines.

**Why not the detached runner.** Polling was considered and rejected on the
evidence. `timeout N` is a ceiling, not a fixed wait — the call already returns
the moment the peer finishes, so polling buys no latency. It does not remove the
need for a deadline either; it moves where the deadline lives. The reference
implementation is 2,250 lines across 61 functions, and it brings failure modes
this path does not have today: orphaned processes, stale job directories, partial
files read as complete. That is the wrong trade for a rare failure in a path that
otherwise works. The marker is the foundation a full runner would need anyway, so
it is not throwaway if the evidence later changes.

**The 600s ceiling is left alone, deliberately.** It was never measured against
anything. Four real calls in one session ran 141s, 166s, 231s and 242s, and
prompt size did not predict duration — a 138KB prompt finished faster than a 29KB
one. Four samples on one machine is not enough to tighten a safety ceiling, so
every decision now reports `elapsed_s` and the next tuning can be made on data
rather than on this note.

The clear lives inside `_epi_decision` rather than at each exit path, because a
path added later would otherwise leave a false orphan — and a false orphan is
worse than none: it reports an interruption that never happened.

Guarded by `tests/lint/peer-run-marker.test.sh`, 17 assertions, five controls
verified.

- **Source:** review of the Compound Engineering plugin's cross-agent design, during EN12 planning
- **Severity:** P1
- **Confidence:** 9/10
- **Location:** `bin/ensemble-peer-invoke:104` (`timeout_secs`), `references/build-handoff.md:106`
- **Why it matters:** `ensemble_peer_invoke` wraps the peer in `timeout ${peer_timeout_seconds:-600}` and holds a single tool call open for up to ten minutes. A harness that caps tool-call duration kills the supervising shell mid-run and the peer dies with it. Worse, the failure is not always classified: observed on 2026-08-26 during EN12's own peer review, the helper exited 0 with `{"peer":"on","reason":"default-on"}` and an output file containing only `{"type":"thread.started",...}`. The identical prompt piped straight into `codex exec --json` returned the full five-finding review. A truncated stream read as a completed peer pass, which is exactly the "a degraded peer must never read as a normal one" invariant EN11 exists to protect.
- **Suggested fix:** Adopt the detached-job lifecycle the Compound Engineering plugin uses (`skills/*/scripts/peer-job-runner.py`, 2250 lines, byte-duplicated into six skills and pinned by `tests/peer-job-runner-parity.test.ts`). Split the peer call into `start` / `status` / `wait` / `result` / `reap`, where `start` double-forks with `setsid`, prints a job id and returns immediately, and every durable fact lives on disk. Specific mechanics worth taking: liveness measured as output byte growth rather than process existence; the status file written last so it is always the final record; atomic publish via tmp plus rename; idle window and hard cap as separate limits; byte caps that classify as failed with a recorded reason; and an explicit `died-without-result` state instead of folding that into `failed`. Do not take CE's routing apparatus (route tokens, recipient sanctioning, egress disclosure, config layers) — Ensemble's single `peer_decision` object with a closed reason enum is tighter than CE's receipts, and the fix should preserve it. Two design notes: CE's duplicated assets are deliberately dependency-free (`peer-job-runner.py` imports stdlib only, `cross-model-adversarial-review.sh` sources nothing local), which is what makes byte-duplication tractable; and EN12's U5 closure walker follows bash `. "$_dir/sibling"` lines only, so a Python runner would need either the same single-file discipline or an extended walker.
- **Sequencing:** deliberately deferred until EN12 ships. Building this first means building it against the current root layout and migrating it afterwards; building it second lands it directly in the target shape as one more `shared/manifest.json` entry. Decided with the user on 2026-08-26.
- **Logged:** 2026-08-26

### TD2. ~~Skill descriptions exceed Codex's initial-list context budget~~ NO LONGER APPLIES 2026-09-10

**Re-measured today: 4,657 characters of name + description across 16 skills, against the 8,000 budget. 0.58x, not 1.2x.**

TD2 measured 9,705 across 17 on 2026-08-29. Nothing was done to the descriptions
deliberately; a skill was retired and the rest were tightened during the per-skill
trims, and the number came down as a side effect. Which is the problem with
closing it here and walking away: it drifted down unwatched and can drift back up
the same way, and the failure is silent on the host that has it. Codex reports
"descriptions were shortened", never "en-plan will not trigger".

So it closes with a guard rather than a note. `tests/lint/skill-description-budget.test.sh`
fails over 8,000 and warns at 6,400, so the description that would cross the
budget fails in this repo instead of degrading discoverability on someone's
machine. The original analysis below is kept because its correction is the
useful part.

- **Source:** EN12 U12 (original, wrong premise); corrected 2026-08-29 against OpenAI's published Codex documentation
- **Severity:** P2
- **Confidence:** 9/10 — documented behaviour plus a runtime message observed from `codex exec`
- **Location:** the `description:` frontmatter of all 17 `skills/*/SKILL.md`

**This entry previously claimed the wrong thing.** It said Codex injects only the
first 8,000 bytes of a `SKILL.md`, so rules deep in a long body silently do not
apply on that host, and it listed 15 skills as "over" by up to 6.2x. That premise
is false and the remediation it implied — restructuring five large skills to move
content out of their bodies — would have been wasted work.

Codex uses **progressive disclosure**. Per
[Build skills](https://learn.chatgpt.com/docs/build-skills.md): "ChatGPT and Codex
start with each skill's name and description, then load the full `SKILL.md`
instructions when they decide to use that skill." And explicitly: "This budget
applies only to the initial skills list. When Codex selects a skill, it still
reads the full SKILL.md instructions for that skill."

**Skill bodies are not truncated.** `en-build` at 51KB loads in full when selected.

**What the 8,000 actually bounds** is the initial skills list — the name and
description of every installed skill together: "at most 2% of the model's context
window, or 8,000 characters when the context window is unknown." Under pressure
Codex shortens descriptions first, and may omit whole skills from the list with a
warning.

**The real problem, measured 2026-08-29:** the 17 descriptions total **9,705
characters against an 8,000 budget — 1.2x over**. `en-learn`'s is the largest at
1,135. So descriptions get shortened, and a shortened description may fail to
trigger its skill. The failure is discoverability, not truncated instructions.

Confirmed empirically: `codex exec` emitted this during EN14's peer review —
"Skill descriptions were shortened to fit the 2% skills context budget. Codex can
still see every skill, but some descriptions are shorter."

**Fix:** bring the combined descriptions under 8,000 characters, front-loading
trigger words so a shortened description still matches. The docs advise exactly
this: "Front-load the key use case and trigger words so a host can still match
the skill if descriptions are shortened." Bodies need no restructuring.

**How the error survived.** The original entry recorded confidence 8/10 and said
"measured during the build" — the byte counts were measured, the mechanism was
assumed. It even flagged its own gap: "byte count alone does not prove the rule
survived." Nobody ran that check for three days, and the claim was repeated as
fact in the interim. A number measured precisely against a mechanism nobody
verified reads as evidence.

- **Logged:** 2026-08-26. **Corrected:** 2026-08-29.

### TD3. ~~`doc-lints.md` pointed at a CI template this repo never shipped~~ RESOLVED 2026-08-29

*Filed under `## Open` by mistake; the body said Resolved. Moved 2026-09-10 after verifying `references/templates/github-workflow-ensemble-lint.yml` exists and `/en-setup`'s step 1a round offers it.*

**Resolved 2026-08-29.** The workflow existed only as YAML inline in the doc, so
the recommendation could be read but not acted on. Extracted to
`references/templates/github-workflow-ensemble-lint.yml` and offered by
`/en-setup` as an opt-in, separate from the sweep: a PR check that reports is a
narrower thing than a scheduled job that opens pull requests.

The prose was also wrong in a second way. It said "this repo ships no lint CI
template", but Ensemble's own CI has been running the lint from its test workflow
all along — so the line understated what already worked while overstating what
was missing.

Reworded across all 7 carriers without naming a template path, because a relative
path in a carried file resolves against whichever skill carries it, and only
`en-setup` installs workflows. Naming it would have forced six pointless copies.

- **Source:** EN12 U7, surfaced by the single-skill-install dangling check
- **Severity:** P3
- **Confidence:** 9/10
- **Location:** `shared/references/doc-lints.md:9`
- **Why it matters:** The file recommended running the doc lints in CI "via `references/ci-templates/lint.yml`", and no such file exists anywhere in the repo or its history. Harmless while nothing resolved relative paths; once every skill carries its own copies, a link to a file that cannot exist is a dangling reference in 7 skills at once. The pointer is now replaced with a note, so the recommendation survives without promising an artifact.
- **Suggested fix:** Either ship the template (a small workflow running `shared/bin/ensemble-lint --scope docs/`, which `.github/workflows/ensemble-tests.yml` already does for this repo and which a consuming project would want too), or drop the CI recommendation. Shipping it is the better answer, since `references/templates/` already carries `github-workflow-en-sweep.yml` and `github-workflow-claude-review.yml` for exactly this purpose.
- **Logged:** 2026-08-26

### TD4. ~~`core-beliefs-starter.md` ships as a template no skill ever uses~~ RESOLVED 2026-09-10

**Settled the way the item asked: dropped, not wired.**

Half of it had already happened without being recorded. `core-beliefs-starter.md`
does not exist anywhere in the tree, and no skill mentions `core-beliefs` at all.
But `docs/foundation.md` still promised the artifact in four places, including
Q11's answer describing a starter path that had ceased to exist, so the docs went
on promising something nothing delivered. That is the exact failure the item
described, surviving the deletion of the file it was about.

Removed from the directory tree, the optional-artifacts list and the
lint-exemption list. Q11's answer is struck through rather than deleted, because
an answer that quietly disappears reads as one nobody asked.

- **Source:** EN12 U11, full-tree consumer search
- **Severity:** P3
- **Confidence:** 8/10
- **Location:** `shared/references/core-beliefs-starter.md`
- **Why it matters:** `docs/foundation.md:1119` lists `docs/core-beliefs.md` as an optional artifact for Standard and Deep projects, and the CHANGELOG ships `core-beliefs-starter` as a cross-cutting reference. But no skill reads the starter and no skill creates the artifact, so the capability is documented, shipped and unreachable. U11 kept the file rather than deleting it: deleting would have quietly removed a documented capability, and the measured fact is that it is unwired, not that it is unwanted.
- **Suggested fix:** Decide the question the file cannot answer on its own. Either wire it up — `/en-foundation` offers `docs/core-beliefs.md` from this starter at Standard/Deep depth, the way it already seeds other optional artifacts — or drop both the starter and the foundation line, so the docs stop promising something nothing delivers. `scripts/sync-shared --check` now lists ungranted shared files as a note, so this stays visible until it is settled.
- **Logged:** 2026-08-26

### TD11. ~~Four skills name their own files by repo-rooted path~~ RESOLVED 2026-09-10

**The four named skills were already clean, and the guard the item asked for
already existed. What was left was one instance three days old, and a hole in
the guard that let it through.**

Checked every skill for `skills/<self>/(scripts|references|agents)/`: en-sweep,
en-guardrail, en-build and en-brainstorm had none. `tests/lint/skill-self-path.test.sh`
was written 2026-09-03 and covers the self-reference case, including a deliberate
allowance for `path/to/` as an illustrative prefix and for an env-anchored
install path. I briefly "fixed" one of those allowed lines before reading the
guard that permits it, and reverted.

The live instance was mine. `references/script-invocation.md` line 42 named
`skills/en-ship/scripts/<name>` in an example, in a file carried by **13 skills**,
so twelve copies pointed a reader at another skill's directory. Added 2026-09-09
by the change that permitted a plain absolute path, which is this item's defect
reintroduced in the file documenting the rule against it.

**Why nothing caught it, which is the part worth keeping.** The cross-skill
clause in `skill-helper-anchor.test.sh` matched
`skills/en-[a-z-]+/(scripts|…)/[A-Za-z0-9._/-]+` — and the character class has no
`<`. So `skills/en-ship/scripts/<name>` matched the prefix, needed one more
character it could not find, and did not register. **A path ending in a
placeholder was invisible to the guard**, which is the shape an example takes
almost by definition. The class now includes `<>`, and reintroducing yesterday's
line turns the clause red.

- **Source:** the cross-skill guard fix, 2026-08-31
- **Severity:** P2
- **Confidence:** 9/10 — the paths are literal and the install layout is known
- **Location:** `en-sweep` (2), `en-guardrail` (2), `en-build` (1). `en-brainstorm` was listed with one site; none remained when checked on 2026-09-03, and since that date the skill runs no bundled script at all.

- **What:** these skills instruct an agent to run a helper at
  `skills/<self>/scripts/<name>` — a path rooted at the Ensemble repo, not at the
  skill directory. `/en-sweep` says to run `skills/en-sweep/scripts/continuous-monitor`.

- **Why it matters:** the same failure the `$ENSEMBLE_ROOT` migration removed, in
  a new spelling. A skill installs alone, at `~/.claude/skills/<name>/`, where no
  `skills/` directory exists above it. The path resolves in this repo and nowhere
  a user actually runs the skill, so it is invisible here by construction.

- **Why the guards miss it:** the cross-skill clause excludes a skill's own name
  so it cannot flag self-references, and the anchored-invocation clause matches
  `bash scripts/x` rather than a repo-rooted path. Neither is wrong; the case
  falls between them.

- **Suggested fix:** the `$SKILL_DIR` anchor these skills already document for
  other calls — `SKILL_DIR="<dir of this SKILL.md>"; bash "$SKILL_DIR/scripts/x"`.
  Then extend the anchored-invocation clause to reject a repo-rooted self-path,
  with a negative control.

- **Logged:** 2026-08-31

### TD13. ~~A Codex session cannot dispatch a bundled agent by name, so the rendered TOML model does not bind~~ RESOLVED upstream 2026-09-10

Codex CLI gained the selector this item was waiting for. On 0.153.4 a session's
`spawn_agent` takes `agent_type`, `model` and `reasoning_effort` alongside
`task_name`, `fork_turns` and `message`, and `agent_type` loads the named
`~/.codex/agents/<name>.toml` as a high-precedence config layer on the child.

Reproduced 2026-09-10, two `codex exec` runs, read-only sandbox:

- The session listed its own `spawn_agent` parameters: `agent_type`, `fork_turns`,
  `message`, `model`, `reasoning_effort`, `task_name`. TD13 was filed when the
  first, fourth and fifth of those did not exist.
- Spawning with `agent_type: "repo-research"` produced a child whose rollout
  records `agent_role: repo-research` (this item was filed on `agent_role: null`)
  and `model = gpt-5.6-sol` at `medium`, the values `./setup` rendered into the
  TOML, against the parent's own `gpt-6-astra` at `low`.

`./setup`'s `render_codex_agent` needed no change: it already writes the `name`,
`model` and `model_reasoning_effort` fields `agent_type` resolves against.

**One thing the reproduction taught that the fix did not:** asked to name its own
model, the child answered with a model that was neither the parent's nor the
TOML's. A model's self-report is not evidence about its deployment; the rollout
is. That is now stated in `agent-dispatch.md` beside the dispatch instruction.

Resolved by updating the Codex half of `references/agent-dispatch.md` to dispatch
by `agent_type`, with the inline-body fallback kept for a CLI that predates the
parameter. See D115.

<!-- none yet -->

### TD5. The learning `category` taxonomy has four values and no reliable way to pick one

**Resolved 2026-08-28 by EN14**, which replaced the taxonomy rather than
collapsing it. `docs/learnings/<category>/` accepted `bugs | patterns | decisions
| sources`; captured knowledge is now three artifact types that differ in shape,
lifecycle, and write path — a term in `docs/CONTEXT.md`, a decision in
`docs/decisions/`, a solution flat in `docs/learnings/`, with ingested sources
keeping their own directory.

The original diagnosis held: under the capture gate almost nothing qualifying is
a "bug" entry, because the gate rejects what a reader recovers from the code and
a fixed bug usually is. What survived was a decision or a pattern, and that
boundary was not one a writer could apply twice the same way.

**Correcting the cost analysis this entry originally carried.** It claimed the
migration was cheap only while the wiki was empty. Half of that was wrong, and it
was the half the decision rested on. The two costs behave differently: the ~39
reference files are **time-invariant** and cost the same whenever the work is
done, while the entries are the cheap half and stay cheap — `git mv` plus a
frontmatter line, with `learn-lint`'s `broken-links` check watching the result.
Urgency was inferred from the half that was never expensive.

What actually settled it was not cost. Collapsing to captured-vs-ingested would
have kept one artifact shape and left the two highest-value gaps unaddressed:
nothing captured domain vocabulary, and decisions recorded what was chosen
without stating the rules that followed.

Migration for repos already holding entries is EN14's U13.

### TD6. `ensemble-extract-json` returned a transport frame instead of the reviewer payload

**Resolved 2026-08-28**, recorded because the failure shape is worth keeping.

`ensemble-extract-json` recovers "the first balanced JSON object" — correct for a
prose answer with an embedded envelope, wrong for a JSONL event stream.
`codex exec --json` emits one object per line and the first is
`{"type":"thread.started",...}`, so that is what came back.

The `jq -e .` guard could not catch it. The guard asks whether the recovered text
*parses*, and a transport frame parses perfectly. `ensemble-peer-invoke`'s
`_epi_normalize_out` then overwrote the response file with it, so findings were
destroyed rather than merely mis-read. `host-detect.md` resolves
`PEER_FORMAT=--json` for a codex peer, so this was the sanctioned path for all
five carriers.

Observed while peer-reviewing EN14: the extractor reported an empty verdict, and
reading the raw stream showed six findings sitting in an `agent_message` item.
Earlier runs parsed fine, so this regressed under a codex output-format change
rather than never having worked.

**Fix:** unwrap the stream to the last `agent_message` text before scanning, and
reject an object whose top-level `type` is a known codex event. The second half
is the durable part — a guard that only checks well-formedness cannot tell the
right object from the wrong one, which is why a valid-JSON frame survived a
validity check. Six cases in `tests/extract-json/extract-json.test.sh`, each
verified to fail against the pre-fix extractor.

### TD7. No behavioural coverage for units whose logic is a model judgment

Ensemble's tests are shell scripts that grep specifications. That works for
structure (a file exists, two copies are byte-identical, a required field is
enforced) and is worthless for behaviour: `en-learn`'s artifact router and its
glossary writer are prose instructions executed by a model, and no shell
assertion can show that a given candidate produces the right artifact type or
that an amendment preserves unrelated glossary entries.

Raised twice by the peer during EN14 review (findings 2-3 and 2-5), correctly
both times. EN14 responds by **stating the limit** rather than claiming coverage
it does not have — its router and glossary units assert specification presence
and self-consistency, and say so.

The gap is real: a broken writer, a duplicate insertion, or a destructive rewrite
would satisfy every assertion those units make.

**Fix direction:** an eval suite that feeds fixture candidates through the skill
and asserts the emitted artifact type and path. `claude plugin eval` exists for
exactly this and would not require inventing a harness. EN14 leaves the fixture
corpus in place (`tests/fixtures/routing/`, and the worked examples in
`artifact-types.md`), so the inputs an eval suite needs are already written.

Until this lands, treat "the tests pass" on any model-behaviour unit as evidence
about the specification only.

### TD8. The phase-invariant lint compares risk only, so it cannot see a category-induced promotion

**Resolved 2026-08-29.** The lint now classifies each unit into a phase with the
same rule `/en-build` uses — risk as the primary axis, with `category:` carving
out the one case where `medium` plus a migration-shaped category lands in P3 — and
compares phases across dependency edges rather than risk.

Golden fixture `plan-active/invalid-category-phase-promotion.md`: every unit
`risk: medium`, so a risk-only comparison sees a flat plan, while U1 (P2) depends
on U2 (P3, `category: migration`). Verified to pass under phase comparison and
fail under the old risk-only one.

This was not hypothetical. EN14 linted clean through two peer iterations with
every unit at `medium`, then `/en-build` rejected it at preflight for exactly this
edge; the workaround is still visible in the shipped plan as U13's category note.

`ensemble-lint`'s `phase-invariant.dependency-vs-risk` rule builds a U-ID → risk
map and compares risk across every dependency edge. `/en-build` classifies phases
from **risk and category**: `risk: medium` plus `category: migration | backfill |
schema-evolution` lands in P3 while plain `risk: medium` lands in P2.

So a unit can be promoted across a phase boundary by its *category* while its
*risk* is unchanged, and the lint sees nothing. Every unit can be `medium`, the
lint passes, and `/en-build` still refuses the plan at preflight.

**Observed 2026-08-28** on EN14. All 13 units were `medium` or lower and the plan
linted clean through two peer-review iterations. `/en-build` then rejected it: U13
was `medium` + `migration` (P3) and U10 was `medium` + `other` (P2), with U10
depending on U13. Resolved by correcting U13's category, but the lint that exists
to catch this class had already passed the plan twice.

The rule's own comment says the check exists so a plan does not "force /en-build
to either reject the plan or violate phase purity" — which is precisely what
happened, because the rule asks a narrower question than the one it is standing
in for.

**Fix direction:** replicate `/en-build`'s full classifier in the rule — phase
from risk *and* category — and compare phases rather than risks. Rename to
`phase-invariant.dependency-vs-phase`, since risk is no longer what it compares.
Needs a negative control: a plan whose units are all `medium`, one of them
`category: migration` with a non-migration dependent, must go red.

### TD9. Five skills dispatch seven reviewer agents the repo no longer defines

**Resolved 2026-08-29.** One parameterized `dimension-reviewer` replaced the
seven: the dimension, its focus, and any matched heuristics arrive in the prompt,
so there is one definition rather than seven near-identical ones. This follows
EN13's own measurement — only 18-19% of each retired agent was unique — rather
than undoing it.

The audit widened the fault. TD9 described five skills and seven agents; the real
scope was **twelve** unbacked dispatches, including `en-brainstorm` naming
`learnings-research` and eight skills naming `repo-research` without carrying
either. A skill installs alone and cannot reach another skill's directory, so
dispatching an agent means carrying it. Carrying the agents then pulled a
transitive dependency (`references/research-dispatch.md`) into five more skills —
declaration closure, applied.

Guarded by `tests/lint/agent-dispatch-resolves.test.sh`: every dispatched
`subagent_type` has a definition, every skill carries what it dispatches, every
carried agent is declared, and the retired seven cannot return by name. Three
controls verified.

EN13 U11 deleted seven reviewer agent definitions (correctness, testing,
maintainability, standards, security, performance, migrations), absorbing their
scopes into the per-skill peer briefs. Its commit message says "en-review still
names every persona" — which was the intent: the personas survive as **review
dimensions** in the briefs, not as spawnable agents.

But `references/persona-dispatch.md`, carried by **five** skills — `en-review`,
`en-build`, `en-plan`, `en-foundation` — still instructs:

```
Agent({ subagent_type: "correctness-reviewer", ... })
```

Those subagent types are not defined anywhere in the repo. The dispatch resolves
today only because the operator's install predates EN12 and still carries the old
agent files; a fresh install from `main` would fail every one of them.

**Observed 2026-08-28** while reconciling `docs/foundation.md`'s agent catalog
against the filesystem: the catalog listed 11 agents, the repo defines 4, and the
seven-row gap turned out to be live dispatch rather than stale documentation.

**Fix direction:** decide what the personas are now. If they are review dimensions
the host applies inline, `persona-dispatch.md` should stop naming `subagent_type`
and describe the dimensions instead. If they are still meant to be spawned, the
definitions have to come back. Either way the five carriers move together, and a
test should assert that every `subagent_type` a skill names resolves to an agent
the repo defines — the gap existed for a full release because nothing checked.

### TD10. EN01 shipped with three units depending on a later-phase unit

Found 2026-08-29 by TD8's phase-aware lint, on its first run against history.

`EN01-improvement_skill-suite-optimization.md` declares U3 as `risk: medium`,
`category: schema-evolution`, which `/en-build` classifies as **P3**. U7, U8 and
U13 are `risk: medium`, `category: feature` — **P2** — and all three declare a
dependency on U3.

Three P2 units depending on a P3 unit is exactly the structural error the phase
invariant exists to reject. The risk-only check in force at the time saw a flat
plan of `medium` units and passed it.

**Not being fixed.** EN01 shipped. Rewriting a completed plan's metadata to
satisfy a rule added afterwards would be editing the record of what was actually
built, and the plan did build — most likely because phasing never engaged, or the
units happened to run in a workable order.

Recorded because it is a real fact about how that plan was structured, and
because it is the only empirical evidence so far that the risk-only check missed
things in practice rather than only in principle. The lint now scopes the rule to
`docs/plans/active/`, where it can still prevent a build-time rejection.

- **Severity:** P3 — historical record, no action.
- **Logged:** 2026-08-29.

### TD31. ~~foundation's repository-layout block still says '11 skills'~~ RESOLVED 2026-09-27

**Resolved 2026-09-27 (EN23 U1).** The layout comment now reads "one directory per skill", with no number to drift, as the plugin manifests already do.

Filed by /en-review (confidence 5) — sub-threshold; surfaced for later review.

**Location:** `docs/foundation.md (repository layout, skills/ line)`
**Persona:** standards
**Severity:** P3
**Why it matters:** The count is older than EN21, but the same registration pass removed it from the plugin manifests so it could not drift, and §5 says seventeen.
**Suggested fix:** Drop the number from the layout comment, as the manifests did.
- **Logged:** 2026-09-26

### TD17. ~~Two EN18 U2 config scenarios are correct but unasserted~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `5c6403a`** in the D125 triage of `/en-review`'s sub-threshold filings. Both EN18 U2 edge cases are now asserted in `tests/lint/plan-store-config.test.sh`: an empty `linear_team` (quoted and bare) is refused by `--required`, and a malformed global config with no `plan_store` still resolves `local` under `--strict`. The behaviour was already right.

Filed by /en-review (confidence 6), sub-threshold; surfaced for later review.

EN18 U2 lists two scenarios `tests/lint/plan-store-config.test.sh` does not
assert. `linear_team: ""` and a bare `linear_team:` both exit 3 under
`--required`, but the test covers only an unset key. And the malformed
`config.json` case runs against `peer_model_claude` without `--strict`, never
against `plan_store --strict`. Both behave correctly when probed by hand.

- **Source:** EN18 branch review, plan-coverage pass, 2026-09-22
- **Severity:** P3
- **Confidence:** 6/10
- **Location:** `tests/lint/plan-store-config.test.sh`
- **Why it matters:** a regression in either path would pass the suite.
- **Suggested fix:** add both cases; each is a few lines in the existing style.
- **Logged:** 2026-09-22

### TD22. ~~A brainstorm's issue comment is as public as the issue~~ CLOSED 2026-09-30

**Closed 2026-09-30, no change,** in the D125 triage of `/en-review`'s sub-threshold filings. True but adds almost no exposure: the next step, `/en-plan <IDENT>`, publishes the whole plan into the same issue's description, also without a confirmation (`skills/en-plan/references/linear-intake.md`).

Filed by /en-review (confidence 4), sub-threshold; surfaced for later review.

`/en-brainstorm <IDENT>` posts the design's recommendation as an issue comment
on every write, with no confirmation. For an issue that came in from an app or a
Slack intake, comments can sync back to the reporter's thread, so internal
design direction (a vulnerability, unreleased work) can leave the team unseen.

- **Source:** EN20 branch review, security persona, 2026-09-24
- **Severity:** P3
- **Confidence:** 4/10
- **Location:** `skills/en-brainstorm/references/brainstorm-from-linear.md` (Link the design)
- **Suggested fix:** post only the `Design:` and `Next:` lines by default and add
  the recommendation after a one-line confirmation, or state in the reference that
  the comment is visible to everyone who can see the issue.
- **Logged:** 2026-09-24

### TD23. ~~The empty-porcelain promotion check cannot hold with an untracked brainstormed design~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `a71eaef`** in the D125 triage of `/en-review`'s sub-threshold filings. `linear-publish.md` now checks against a `git status --porcelain` capture taken before the plan is written, so an untracked design `/en-brainstorm` left behind no longer breaks the contract.

Filed by /en-review (confidence 4), sub-threshold; surfaced for later review.

`linear-publish.md` makes an empty `git status --porcelain` the auditable check
after a `linear`-mode promotion. The EN20 path has `/en-brainstorm` write an
uncommitted design that `/en-plan <IDENT>` then consumes, so `?? docs/designs/...`
is present at promotion by design, and the check reports a false violation.

- **Source:** EN20 branch review, correctness persona, 2026-09-24
- **Severity:** P3
- **Confidence:** 4/10
- **Location:** `skills/en-plan/references/linear-publish.md` (the clean-tree contract)
- **Suggested fix:** scope the contract to what the promotion itself wrote (no new
  porcelain entries), or exclude the consumed `related_design` path.
- **Logged:** 2026-09-24

### TD25. ~~A mutation-check timeout does not KILL a descendant that ignores TERM~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `b839247`** in the D125 triage of `/en-review`'s sub-threshold filings. Verified by reproduction: a TERM-ignoring member outlived the run. `ensemble-mutation-check` now sends KILL to the group once a timeout is recorded and after the signal handler's TERM; a new scenario goes red on the old script.

Filed by /en-review (confidence 6) — sub-threshold; surfaced for later review.

**Location:** `skills/en-test-audit/scripts/ensemble-mutation-check:run_test`
**Persona:** correctness
**Severity:** P3
**Why it matters:** The watcher sends TERM, then KILL after 2s, but the script kills the watcher as soon as the process-group leader exits, so a grandchild that ignores TERM survives the check and keeps running.
**Suggested fix:** After `wait` on a timed-out run, send `kill -KILL -- -$CHILD` before killing the watcher; do the same in on_signal.
- **Logged:** 2026-09-26

### TD27. ~~The mutation fingerprint ignores file mode~~ CLOSED 2026-09-30

**Closed 2026-09-30, no change,** in the D125 triage of `/en-review`'s sub-threshold filings. The case is theoretical: `git apply -R` reverses the mode lines with the content or fails and sets `RESTORE_FAILED`, and the pre-run dirty check refuses a target with a mode change. Only a test command that chmods a target could diverge, and `git status` would show it.

Filed by /en-review (confidence 6) — sub-threshold; surfaced for later review.

**Location:** `skills/en-test-audit/scripts/ensemble-mutation-check:fingerprint`
**Persona:** security
**Severity:** P3
**Why it matters:** git hash-object hashes content only, so a patch that changes a file's mode and a restore that recreates it with a different mode read as a clean restore.
**Suggested fix:** Include the mode in fingerprint() (git ls-files -s plus an executable-bit check) so a mode change counts as a failed restore.
- **Logged:** 2026-09-26

### TD28. ~~The preservation brief points the peer at good-tests.md, which the peer cannot read~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `d7f9f2a`** in the D125 triage of `/en-review`'s sub-threshold filings. The preservation brief now names the nine anti-patterns and their tells inline, since the peer cannot read `good-tests.md`, and the ledger location rule moved into the section the builder sends. `good-tests-reference.test.sh` checks the brief keeps all nine.

Filed by /en-review (confidence 6) — sub-threshold; surfaced for later review.

**Location:** `skills/en-test-audit/references/peer-brief.md (retention)`
**Persona:** maintainability
**Severity:** P3
**Why it matters:** The peer runs read-tree in the audited repo, where references/good-tests.md does not exist; the brief also carries a location rule outside the section the prompt builder sends.
**Suggested fix:** Name the nine anti-patterns and their tells inline in the retention section, and move the ledger-row location rule into 'What the peer is asked'.
- **Logged:** 2026-09-26

### TD29. ~~campaign.md restates the marks with a keeper vocabulary the verifier rejects~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `d7f9f2a`** in the D125 triage of `/en-review`'s sub-threshold filings. `campaign.md` now asks a C row for the keeper test as `<path>::<name>`, matching the ledger format.

Filed by /en-review (confidence 5) — sub-threshold; surfaced for later review.

**Location:** `skills/en-test-audit/references/campaign.md step 3`
**Persona:** maintainability
**Severity:** P3
**Why it matters:** Step 3 says a C row names 'the owner that absorbs the assertion', a suite; the verifier requires `<path>::<name>`, so lane agents briefed from campaign.md return rows that fail at the end of a long run.
**Suggested fix:** Replace the step-3 mark list with a pointer to ledger-format.md's Mark table and say keepers are cited as `<path>::<name>`.
- **Logged:** 2026-09-26

### TD30. ~~outside-voice.md's peer roster omits en-test-audit~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `d7f9f2a`** in the D125 triage of `/en-review`'s sub-threshold filings. All three `outside-voice.md` copies now list en-test-audit's peer and say which skills run a peer without carrying the file.

Filed by /en-review (confidence 5) — sub-threshold; surfaced for later review.

**Location:** `skills/en-review/references/outside-voice.md:3 (and its byte-identical copies)`
**Persona:** standards
**Severity:** P3
**Why it matters:** The contract that lists where a peer fires no longer lists every place one does: en-test-audit runs a read-tree preservation review and stops when it fails.
**Suggested fix:** Add an en-test-audit row to 'When the peer fires' in all three copies, and reword line 3 to cover skills that run a peer without carrying the file.
- **Logged:** 2026-09-26

### TD32. ~~en-test-audit's --resume row names a step by number~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `d7f9f2a`** in the D125 triage of `/en-review`'s sub-threshold filings. The `--resume` row names the step by title instead of "step 10".

Filed by /en-review (confidence 6) — sub-threshold; surfaced for later review.

**Location:** `skills/en-test-audit/SKILL.md (Invocation, --resume row)`
**Persona:** testing
**Severity:** P3
**Why it matters:** 'continues at step 10' is unguarded; removing an earlier step would send a resumed run to the verifier and skip the review it exists to rerun, with every ordering assertion still green.
**Suggested fix:** Name the step by its title ('Stage, then the preservation review') or assert the number equals step_of('ensemble-test-audit-review-artifact').
- **Logged:** 2026-09-26

### TD33. ~~The mutation-check TERM scenario can pass without the mutation applied~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `b839247`** in the D125 triage of `/en-review`'s sub-threshold filings. The TERM scenario now records whether the mutation was seen applied and fails when it was not; checked by starving the poll loop, which turns it red.

Filed by /en-review (confidence 6) — sub-threshold; surfaced for later review.

**Location:** `tests/en-test-audit/mutation-check.test.sh (killed mid-run)`
**Persona:** testing
**Severity:** P3
**Why it matters:** The wait loop gives up after about 3s and kills anyway; if the kill lands during the baseline run the tree is clean whether or not the trap works.
**Suggested fix:** Record whether the loop saw the mutation applied and fail the scenario with 'mutation never applied; timing' when it did not.
- **Logged:** 2026-09-26

### TD34. ~~The preservation-review test re-asserts peer-invoke's own failure contract~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `e3af71e`** in the D125 triage of `/en-review`'s sub-threshold filings. The duplicated peer-failed scenario is gone from `peer-brief.test.sh`; classification stays with `en-review-peer-default.test.sh` and the stop with `en-test-audit-contract.test.sh`.

Filed by /en-review (confidence 5) — sub-threshold; surfaced for later review.

**Location:** `tests/en-test-audit/peer-brief.test.sh (peer-failed scenario)`
**Persona:** testing
**Severity:** P3
**Why it matters:** ensemble-peer-invoke is byte-identical across carriers and en-review-peer-default.test.sh owns its peer-failed decisions; the scenario's name claims a stop it does not check.
**Suggested fix:** Drop it, or rename it to what it asserts and justify it with a failure only this carrier's read-tree path can show.
- **Logged:** 2026-09-26

### TD35. ~~good-tests-reference pins the tell count at exactly nine~~ CLOSED 2026-09-30

**Closed 2026-09-30, no change,** in the D125 triage of `/en-review`'s sub-threshold filings. Pinning the count is deliberate: the test already hard-codes all nine names, so a tenth anti-pattern has to edit it anyway, and a bullet losing its tell while another gains a second is not a realistic drift.

Filed by /en-review (confidence 5) — sub-threshold; surfaced for later review.

**Location:** `tests/lint/good-tests-reference.test.sh:66`
**Persona:** testing
**Severity:** P3
**Why it matters:** A legitimate tenth anti-pattern fails the lint, and a bullet losing its tell while another gains a second keeps the count at nine.
**Suggested fix:** Count the anti-pattern bullets and assert each bullet's paragraph carries '*The tell:'.
- **Logged:** 2026-09-26

### TD37. ~~Lint tests re-declare the same grep and Process-step helpers~~ CLOSED 2026-09-30

**Closed 2026-09-30, no change,** in the D125 triage of `/en-review`'s sub-threshold filings. True but not worth scheduling: the `has()` copies across 18 lint files differ in meaning (regex vs fixed-string, file vs variable), each helper is one line, and keeping each test file self-contained is a reasonable trade.

Filed by /en-review (confidence 5) — sub-threshold; surfaced for later review.

**Location:** `tests/lint/en-fix.test.sh` (step_of, step_lines), `tests/lint/en-test-audit-contract.test.sh` (step_of), and the has/lacks family across about fourteen `tests/lint/*.test.sh`
**Persona:** maintainability
**Severity:** P3
**Why it matters:** step_of is a byte-for-byte copy between two tests, and the "file contains string" pass/fail helper exists under a dozen names, so the next Process-order test copies them again.
**Suggested fix:** Move step_of, step_lines and a file-taking has/lacks pair into `tests/lib/assert.sh`, then migrate the call sites with the full suite run once.
- **Logged:** 2026-09-27

### TD18. ~~`/en-plan` cannot tell it was invoked by `/en-flow`~~ RESOLVED 2026-09-30

**Resolved 2026-09-30 by `c4ad549`.** `/en-flow` now always invokes `/en-plan --from-flow`, and on that flag `/en-plan` resolves `plan_store` first and refuses under `linear` before any research or drafting. `en-plan-linear-publish.test.sh` checks all three ends and goes red when `/en-flow` stops passing the flag.


**Verified 2026-09-30 (D125 triage), confidence now 6/10.** Still true: `skills/en-flow/SKILL.md` passes only the request and never reads `plan_store`, and `skills/en-plan/SKILL.md` step 18 has no caller check, so the refusal in `skills/en-plan/references/linear-publish.md` depends on the model inferring its caller. The chain stops at en-flow's plan gate, but only after the Linear publish. Needs a design call: a pre-check in en-flow, an explicit flag en-plan keys on, or a Linear-aware en-flow.

Filed by /en-review (confidence 5), sub-threshold; surfaced for later review.

`linear-publish.md` says the `/en-flow` boundary is "enforced, not merely
documented": under `plan_store: linear`, `/en-plan` refuses before publishing
when `/en-flow` invoked it. But `/en-flow` passes no marker, and `/en-plan`'s
SKILL.md never mentions `/en-flow`, so the refusal depends on the model
inferring its caller from context.

- **Source:** EN18 branch review, plan-coverage pass, 2026-09-22
- **Severity:** P3
- **Confidence:** 5/10
- **Location:** `skills/en-plan/references/linear-publish.md`, *The `/en-flow` boundary*; `skills/en-flow/SKILL.md`
- **Why it matters:** the chain can publish a plan to Linear and then hand
  `/en-build` a path that no longer exists, the state the rule exists to prevent.
- **Suggested fix:** have `/en-flow` read `plan_store` itself and refuse before
  invoking `/en-plan`, or pass an explicit flag the refusal keys on.
- **Logged:** 2026-09-22

### TD38. ~~No skill adds a new plan to the generated plan index~~ RESOLVED 2026-12-04

**Resolved 2026-12-04.** `/en-plan` refreshes the index when it promotes a plan to `open` and commits it with the plan, next to the `/en-ship` and `/en-learn` completion flips; `tests/lint/plan-index-generator.test.sh` pins all three. The index's frontmatter now reads `generator: ensemble-lint`.

- **Source:** EN23 build, post-build docs lint
- **Severity:** P2
- **Confidence:** 9/10
- **Location:** `docs/generated/plan-index.md` (frontmatter `generator: en-learn`); `skills/en-sweep/references/doc-lints.md` (regeneration)
- **Why it matters:** `index-coverage.plan-missing` is a P1 on every branch from the moment `/en-plan` writes a plan until a sweep regenerates the index. EN18 to EN21 each shipped with it red, and `b22a480` backfilled them by hand. The frontmatter names `en-learn` as the generator, but `/en-learn` maintains only `learning-index.md`.
- **Suggested fix:** Have `/en-plan`'s auto-commit step append the plan's line under `## Active`, and `/en-learn`'s lifecycle flip move it to `## Completed`, both in the generator's existing line format; or make the lint rule advisory for plans under `active/`.
- **Logged:** 2026-09-27
- **Seen again:** 2026-11-10, EN28 post-build lint. `ensemble-lint --fix` now regenerates the index (58d1823) and `/en-learn`'s move refreshes it, but `/en-plan`'s promotion still lints `docs/plans/active` only, which never runs `index-coverage.plan-missing`. The rest of the fix is one `bin/ensemble-lint --fix --quiet --scope docs/generated/plan-index.md` at promotion, the way `/en-learn` does it.

### TD48. ~~agy is never the peer for a Claude Code or Codex session~~ RESOLVED 2026-12-10

**Resolved 2026-12-10 by EN34.** `peer_for_claude`, `peer_for_codex` and `peer_for_antigravity` in `~/.ensemble/config.json` replace each host's peer candidate list, and `agy` is a candidate named `antigravity` (D154). Unset keeps D23 and D153. `tests/host-detect/host-detect.test.sh` pins the key on all three hosts.

- **Source:** EN33 plan (out of scope)
- **Severity:** P3
- **Confidence:** 8/10
- **Location:** skills/en-review/scripts/ensemble-detect-host (set_host, PEER_CANDIDATES)
- **Why it matters:** an operator with agy and only one of claude or codex gets single-agent fallback on that host, though a different model family is installed and could review
- **Suggested fix:** an opt-in config key that appends agy to the Claude Code and Codex peer candidates, after the other of the pair, keeping D23's order as the default
- **Enforce at:** L2 static
- **Proposed check:** tests/host-detect/host-detect.test.sh: with the key set and only claude and agy on PATH, a Claude Code session resolves PEER=agy and PEER_MODE=cross-agent
- **Rule key:** agy-peer-for-other-hosts
- **Logged:** 2026-12-09

### TD49. ~~Antigravity agents always run on the session model~~ RESOLVED 2026-12-10

**Resolved 2026-12-10 by EN34.** `agent_model_antigravity_retrieval`, `_evidence` and `_ceiling` take one of the tiers agy accepts (`inherit`, `flash`, `flash_lite`, `pro`), and `./setup` renders the tier into each agent's `model:` (D154). `tests/install/antigravity-plugin.test.sh` and `tests/lint/ensemble-agent-model.test.sh` pin it; `agy plugin validate` 1.5.28 accepts the rendered plugin.

- **Source:** EN33 plan (out of scope)
- **Severity:** P3
- **Confidence:** 8/10
- **Location:** skills/en-review/scripts/ensemble-agent-model (antigravity short-circuit); setup (render_antigravity_agent)
- **Why it matters:** the tier policy in agent-dispatch.md binds nothing on Antigravity, so a retrieval agent runs on the same model as the ceiling tier and costs as much
- **Suggested fix:** agent_model_antigravity_<tier> keys mapped onto the model values Antigravity agent frontmatter and invoke_subagent's Model accept (inherit, flash_lite, flash, pro), rendered by setup as it does for Codex
- **Enforce at:** L2 static
- **Proposed check:** tests/install/antigravity-plugin.test.sh: with agent_model_antigravity_retrieval set, the rendered repo-fact-lookup carries that model
- **Rule key:** antigravity-agent-model
- **Logged:** 2026-12-09
