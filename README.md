# Ensemble

> Skills for Claude Code, Codex and Antigravity CLI that take a request to a reviewed pull request. One agent writes the change, a different model reviews it, and every decision lands in your repo.

Ensemble is for one person building software with AI agents. Describe what you want to `/en-conductor`. It picks the route, plans if the work needs a plan, builds, tests and reviews, then opens a PR for you to merge. You can also run any stage yourself.

It exists because agent-driven work goes wrong in three ways that are easy to miss:

- **Docs drift.** The code moves on and the next agent works from stale context.
- **Lessons vanish.** A fix or a decision lives in a chat nobody will reopen.
- **One model checks its own work.** Its blind spots ship with the code.

[Conductor](#start-with-en-conductor) · [Run stages yourself](#run-the-stages-yourself) · [Checks](#what-gets-checked) · [Installation](#installation) · [Project setup](#set-up-a-project) · [Skills](#skill-catalog) · [Agents](#agent-catalog) · [Configuration](#configuration)

## Quick start

```bash
git clone https://github.com/manok4/ensemble.git ~/.ensemble-source
cd ~/.ensemble-source && ./setup
```

Then, in an agent session inside your project:

```text
/en-setup
/en-conductor "Add CSV export to the reports page"
```

`/en-setup` runs once per repo. After that, `/en-conductor` is the command to remember.

## Start with `/en-conductor`

It takes free text, a design doc path, or a Linear issue identifier such as `ENG-123`.

```mermaid
flowchart TD
    R["/en-conductor request"] --> C{"Does it need a plan?"}
    C -->|no| F["/en-fix<br/>diagnose, change, review, verify, ship"]
    C -->|yes| P["/en-plan"]
    P --> B["/en-build<br/>units, simplify, peer review, verify, full test suite"]
    B --> L["/en-learn<br/>when the run taught something"]
    L --> S["/en-ship<br/>open the PR, watch CI and reviews"]
    F --> PR["PR ready for review"]
    S --> PR
    PR --> M["You merge"]
    F -.->|"turns out to need a plan"| P
```

**Size does not decide the route.** A rename across eight files goes to `/en-fix`. A two-line change to token refresh gets a plan. Work needs a plan when any of these holds:

- There is an open decision you should settle before code is written.
- It touches a risk surface: auth, payments, migrations, external contracts or destructive data.
- It has parts that must land in order, or that a reviewer could judge apart.
- It will take more than one session.
- It starts from a design doc.

Two requests end early on purpose. A request to explore goes to `/en-brainstorm`, and a new product goes to `/en-foundation`. Each run ends by naming the next command.

**It decides what can be undone and asks about what cannot.** Conductor settles reversible calls itself, product and preference calls included, then lists each one in its report with the alternative. It stops for:

- an irreversible action, such as deleting data outside the repo or publishing a package
- a destructive or production-changing unit, which needs your typed or explicit confirmation
- a risk surface on the fix route, which only your own words can lift
- a P0 finding, or a check that failed or could not run

It never merges, never passes `--auto-merge`, and never starts `/en-loop`.

| Flag | Effect |
|---|---|
| `--plan <path>` | Skip planning and build this plan |
| `--no-ship` | Stop before Ship. Nothing is pushed |
| `--no-watch` | Open the PR without watching CI and reviews |
| `--resume` | Continue the last open or stopped run |

Each run keeps a trail under the git directory, so `--resume` still works after a closed session. Conductor works without a remote too. It then finishes with a local branch.

## Run the stages yourself

Every stage works on its own. For planned work:

```text
/en-plan "Add SSO via Okta"
/en-build docs/plans/active/EN03-feature_sso-okta.md
/en-ship
```

- `/en-build` already includes the simplify pass, the cross-agent review, a check of the change in the running product, the full test suite and the learning checkpoint. You don't run those separately.
- Each branch is verified once. A fresh agent that can't edit code runs the change, and `/en-ship` reads the result. It stops when a check failed or could not run, and your own words can accept anything but a failure. `/en-setup` can write a recipe that tells the agent how to start your app. Run `/en-qa` yourself when you want more depth.
- `/en-ship` opens the PR, then watches it. It repairs failing checks and trusted review comments through `/en-resolve-pr`, for up to 2 repair cycles by default. It merges only if you pass `--auto-merge`.

For a bug, or any change with nothing to settle first:

```text
/en-fix "CSV export crashes when a report has no headers"
```

`/en-fix` calls `/en-debug` to find the cause, writes a test that fails, makes the change, gets it reviewed and ships it. It stops and points to `/en-plan` if the work turns out to need one. To get a diagnosis with no change, run `/en-debug`.

Some other useful entry points:

| You want to | Run |
|---|---|
| Think through options first | `/en-brainstorm "<idea>"` |
| Review the current branch | `/en-review` |
| Get a second opinion on any file, ref or branch | `/en-review --peer <path-or-ref>` |
| Address comments on an open PR | `/en-resolve-pr` |
| Bring an old plan into Ensemble | `/en-plan --from-legacy <path>` |
| Keep an agent working overnight | `/en-loop` |
| Cut a bloated test suite | `/en-test-audit` |

## What gets checked

Where a skipped step would matter, a script enforces it rather than a sentence in a prompt. These are the checks between a change and its PR.

| Check | What it does |
|---|---|
| Cross-agent review | Codex reviews Claude Code's work, Claude reviews Codex's, and an Antigravity session uses Claude, then Codex. The peer returns findings and never edits. With one CLI installed, a fresh instance of it reviews and the report says so. |
| Review depth | A script reads the diff and sets the tier. See below. |
| Test-first proof | `/en-fix` records the new test failing on the unfixed code. It won't ship without that record unless the change preserves behaviour. |
| Verification receipt | Lint, typecheck and test results are tied to the exact content they ran on. A later stage reuses a valid receipt and reruns everything if the code changed. The one exception is a failed suite whose fix touched only test files: the build reruns those files alone, and the receipt says so. |
| Browser coverage | Plans and fixes list the user-visible results a browser must show. A missing browser, a skipped flow or stale evidence blocks the ship. |
| Build audit | Every plan unit must be covered by a recorded review and simplify pass, or the build doesn't hand off to ship. |
| Secret scan | `/en-ship` scans every outgoing commit, including messages, before each push. |
| Quality floor | `/en-ship` stops on a deleted or skipped test, a silenced checker or a lowered coverage threshold. You can allow one by giving a reason, which goes in the commit. |

Review tiers apply to `/en-review` and `/en-fix`. `/en-build` always runs the host reviewers and the peer.

| Tier | When | Who reviews |
|---|---|---|
| `quick` | Under 50 lines, 10 files or fewer, no risk signal | Host reviewers, reduced set |
| `standard` | 50 to 300 lines, 10 files or fewer, no risk signal | Cross-agent peer |
| `full` | Over 300 lines, over 10 files, or any risk signal | Host reviewers and peer |

## Principles

The full text is in [§1 Strategy](./docs/foundation.md#1-strategy) of the foundation. In `/en-review`, the peer checks each change against it. Your own project can have one too, through `/en-foundation --strategy`.

1. **The repo is the system of record.** Decisions and lessons live in `docs/`, plans there or in Linear.
2. **The writer never reviews its own work.** A skipped or degraded review is named in the report.
3. **A rule is a script, a lint or a test.** Stronger wording is not enforcement.
4. **Skills are self-contained and lean.** Each carries every file it uses.
5. **You make the irreversible calls.** The one exception is `/en-sweep`, which merges its own doc-only PRs after review and checks pass.
6. **Evidence stays on your machines.** There is no telemetry.
7. **Quality, then speed, then cost.**

## Installation

You need `git` and at least one of `claude`, `codex` or `agy` (Antigravity CLI). Install both `claude` and `codex` if you can, since that is what gives you cross-agent review. `gh` is needed for PRs, and `jq` and `python3` are used by many of the checks.

### Path 1: clone and run `./setup` (preferred)

```bash
git clone https://github.com/manok4/ensemble.git ~/.ensemble-source
cd ~/.ensemble-source && ./setup
```

`./setup` finds which hosts you have and links the skills and agents into each. On Windows it copies them. It doesn't touch any project.

| Flag | Effect |
|---|---|
| `--host claude\|codex\|antigravity\|both\|all\|auto` | Choose hosts. `both` is Claude Code and Codex, `all` adds Antigravity |
| `--symlink` / `--copy` | Force one install method |
| `--verify-only` | Check dependencies and the install, change nothing |

To update, run `git pull && ./setup` in `~/.ensemble-source`.

### Path 2: Claude Code marketplace

```text
/plugin marketplace add manok4/ensemble
/plugin install ensemble@ensemble
```

This covers Claude Code only. Use Path 1 if you also want Codex or Antigravity sessions.

### Check the install

```bash
~/.ensemble-source/scripts/check-health            # run inside a project
~/.ensemble-source/scripts/check-health --models   # the model and effort each agent resolves to
```

### Host differences

| | Claude Code | Codex | Antigravity CLI |
|---|---|---|---|
| Default peer | Codex | Claude | Claude, then Codex |
| `/en-guardrail` | Bash and database MCP tools, once you install the hook | No hook | `run_command` only, installed by `./setup` |
| `/en-conductor` stages | Fresh subagents where possible | In session | In session |

Antigravity reads only the first 24,000 bytes of a skill, so `/en-build`, `/en-plan`, `/en-setup` and `/en-ship` lose their closing sections there. That is tracked as TD51 in the [tech debt tracker](./docs/plans/tech-debt-tracker.md).

## Set up a project

Run `/en-setup` in the repo. It detects which of three states you're in and is safe to run again.

### New project

There is nothing to scaffold yet, so `/en-setup` points you to the two skills that decide what you're building:

```text
/en-brainstorm "a multi-tenant analytics dashboard"
/en-foundation
/en-conductor --plan docs/plans/active/AN01-feature_project-setup.md
```

`/en-foundation` asks about the product, users, stack and architecture. It writes `docs/foundation.md`, `docs/architecture.md`, `AGENTS.md`, `CLAUDE.md` and a first plan that sets up the repo. It also asks for a short prefix for plan IDs, `AN` in this example.

### Existing project

`/en-setup` asks its questions in one round, then runs to the end. It:

- creates the `docs/` skeleton, a seeded glossary at `docs/CONTEXT.md`, and a local copy of `bin/ensemble-lint`
- creates `AGENTS.md` and `CLAUDE.md`, or merges into the ones you have
- records how your project maps a change to its tests, so later runs don't default to the whole suite
- offers to archive plans written in another format, without deleting them
- offers the guardrail hook, a doc-lint PR check, a `REVIEW.md`, the `gnhf` CLI for `/en-loop`, and the Claude Code Review action

Then run `/en-foundation --retrofit` to write the foundation from the code you already have, or go straight to `/en-conductor`.

### Already set up

`/en-setup` runs diagnostics, marks each check 🟢, 🟡 or 🔴, and offers repairs.

### Optional integrations

- **Claude Code Review action.** Claude reviews every PR in CI. See the [setup guide](./docs/integrations/anthropic-code-review-action.md).
- **Codex review.** Codex Cloud or a self-hosted action. See the [setup guide](./docs/integrations/codex-code-review-action.md).
- **Scheduled doc cleanup.** `/en-sweep` runs weekly by default from a dedicated Mac, through launchd and Codex. `/en-setup` prints the commands to run there.
- **Linear.** Set `plan_store: linear` and `linear_team`. `/en-plan` then publishes each reviewed plan as a parent issue with one sub-issue per unit, and `/en-build ENG-123` builds from it. In this mode planned work starts from an issue, so give `/en-conductor` the identifier. It needs the Linear MCP server.

---

## Picking work back up

Ask "catch me up" on the current branch or name a plan, issue or PR, for example
`/en-catch-up #192`. The skill checks the original goal against current code,
then recommends Continue, Revise or Drop. When evidence is missing it says
Unknown and names the next check. It never changes the branch or resumes work.
Use `/en-conductor --resume` when you want to continue a matching run.

## Skill catalog

19 skills total: 9 lifecycle, 10 orthogonal. All prefixed `en-`. Numbering follows
[§5.1 of the foundation](./docs/foundation.md#51-skill-summary).

Five are manual-invoke only, so an agent can't start them for you: `/en-conductor`, `/en-loop`, `/en-setup`, `/en-sweep` and `/en-test-audit`.

### Lifecycle skills (9)

| # | Skill | Purpose |
|---|---|---|
| 1 | `/en-brainstorm` | Explore an idea through questions and 2 to 3 approaches, with a recommendation and a devil's-advocate pass. Writes a design doc to `docs/designs/`. Can start from a Linear issue. |
| 2 | `/en-foundation` | Write or retrofit `docs/foundation.md`, `docs/architecture.md`, `AGENTS.md` and `CLAUDE.md`, with a peer review of the draft. `--strategy` writes the principles that reviews check changes against. |
| 3 | `/en-plan` | Turn a request into a peer-reviewed plan of numbered units, each with files, tests and risk. Offers `/en-fix` when nothing needs a plan. Has `--resume` and `--from-legacy`. |
| 4 | `/en-build` | Build a plan unit by unit on a feature branch, testing and committing each one. Then one simplify pass, one cross-agent review, one verification in the running product, the full suite, an audit and the learning checkpoint. Destructive and production-changing units always wait for you. |
| 5 | `/en-review` | Review the branch at the depth a script sets, covering correctness, testing, maintainability and standards. Adds security, performance and migrations when the diff calls for them. Also reviews any file, ref or branch. |
| 6 | `/en-qa` | Use the changed product as a user would, in a browser when the change shows there. `/en-build` and `/en-fix` call it once per branch, and a verified branch isn't tested again. Run by hand, each bug gets a fix, a regression test and a commit. Keeps a local video of each flow when the browser driver can record. |
| 7 | `/en-learn` | Record a term, a decision or a solved problem, but only when the code can't tell you and it would change a future choice. Sends a correction to a lint or a test when one can hold it. Modes: `--refresh`, `--lint`, `--migrate`, `--enforce-audit`. |
| 8 | `/en-ship` | Check, commit, push and open the PR, then watch CI and reviews and repair what it can. Can run on a cheaper model you choose. `--auto-merge` is off by default, and `--preflight` runs the checks alone. |
| 9 | `/en-resolve-pr` | Work through PR review comments: give each one of six verdicts, fix, reply and resolve. Judgement calls come back to you. |

### Orthogonal skills (10)

| # | Skill | Purpose |
|---|---|---|
| 10 | `/en-debug` | Find the root cause of a bug from logs, a trace ID or the code. Returns `file:line`, a verdict and a confidence score. Never edits code. |
| 11 | `/en-sweep` | Find doc drift on a schedule, fix it in doc-only PRs, and log code problems as tech debt. Skips a repo with no new commits. |
| 12 | `/en-guardrail` | Prompt before destructive commands such as recursive `rm`, `DROP TABLE`, force-push and `terraform destroy`. Runs as a hook on every command once installed. Only you can turn it off, by exporting `ENSEMBLE_GUARDRAIL_BYPASS=on` before you start the session. |
| 13 | `/en-setup` | Set up Ensemble in a project, or diagnose an existing setup. |
| 14 | `/en-loop` | Work toward an objective unattended, one tested commit at a time, until a stop condition you can check. A peer reviews at checkpoints. Wraps the `gnhf` CLI and never merges. |
| 15 | `/en-conductor` | Take one request through the right skills to a ready-for-review PR. Resumable, and never merges. See [above](#start-with-en-conductor). |
| 16 | `/en-simplify` | Simplify recent changes for reuse, quality and efficiency without changing behaviour. `/en-build` runs it once per build. |
| 17 | `/en-test-audit` | Remove tests that cost more than they protect. Records evidence for every deletion, proves moved or repaired tests can still fail, and has a peer check for lost coverage. Never pushes or merges. |
| 18 | `/en-fix` | Take one change that needs no plan, of any size, from request to PR: diagnosis for a bug, a test-first change, review, verification, then `/en-ship`. |
| 19 | `/en-catch-up` | Check whether a task still needs work and suggest one next step. Read-only. |

Each skill's `SKILL.md` under [`skills/`](./skills/) is the contract it executes, with its flags and failure handling. [§5 of the foundation](./docs/foundation.md#5-skill-catalog) has the design reasoning.

---

## Agent catalog

8 agent definitions. Skills orchestrate and agents specialize. No agent invokes
another agent. Each skill carries its own copy of the agents it dispatches, in
its `agents/` directory.

| Agent | Role | Dispatched by |
|---|---|---|
| `dimension-reviewer` | Reviews a diff along one dimension: correctness, testing, maintainability, standards, security, performance or migrations. | `/en-review` |
| `repo-research` | Finds patterns, conventions, file paths and prior art in the codebase. | `/en-plan`, `/en-foundation`, `/en-sweep`, `/en-debug` |
| `learnings-research` | Finds past learnings, decisions and terms that bear on a task, with citations. | `/en-plan`, `/en-review`, `/en-learn` |
| `web-research` | Reads library docs through Context7 and searches for best practice. | `/en-plan`, `/en-brainstorm` |
| `repo-fact-lookup` | Answers specific questions about what the repo contains, and checks claims that something is absent, by quoting it. | `/en-brainstorm` |
| `code-simplifier` | Reviews a diff for reuse, quality or efficiency and proposes edits. The calling skill applies them. | `/en-simplify` |
| `test-lane-auditor` | Judges every test in one part of a suite against the retention bar, with evidence. | `/en-test-audit` |
| `verifier` | Runs a finished change in the real product and reports each check with evidence. | `/en-qa` |

None of them edits your code. See [§6 of the foundation](./docs/foundation.md#6-agent-catalog) for the rules they follow.

---

## Repository layout

```text
ensemble/
├── skills/                        # 19 skills (en-*)
│   └── en-plan/                   # the usual shape:
│       ├── SKILL.md               #   the flow, 26KB at most
│       ├── CONTRACT.md            #   what other skills may rely on (callable skills only)
│       ├── references/            #   instructions read only when a step needs them
│       ├── agents/                #   its own copies of the agents it dispatches
│       └── scripts/               #   its own copies of the scripts it runs
├── bin/                           # ensemble-lint, ensemble-metrics
├── scripts/                       # check-health
├── setup                          # machine install
├── docs/                          # foundation, plans, learnings, designs, reviews
├── tests/                         # test suite, parity checks and evals
├── hooks/                         # plugin hooks file, empty on purpose
├── .claude-plugin/                # Claude Code plugin manifest
└── .codex-plugin/                 # Codex plugin manifest
```

## Working on a skill

**Edit the file where it lives.** A skill owns everything in its directory and never reads a path above itself. When two skills need the same file, each has its own copy. Change every copy in the same commit, because `tests/parity/` fails when pinned copies drift. One example is `references/peer-contract.md`, the format peers use to return findings. Each skill's `peer-brief.md` differs on purpose.

To add a file, put it in the skill and name it in the step that uses it:

```markdown
Read `references/my-new-reference.md` before classifying.
```

There is no manifest. `tests/lint/skill-payload.test.sh` works out what a skill carries from the skill's own text. It fails on a file nothing reaches, or a path that doesn't resolve. A path counts when it is backticked, a markdown link, or inside a fence. Bare prose doesn't count.

---

## Configuration

Every key is optional. There are two files:

- `~/.ensemble/config.json` is for the whole machine. `./setup` creates it.
- `.ensemble/config.local.yaml` is for one repo. It is gitignored and wins where both files are read.

Peer and agent settings usually belong in the machine file:

```json
{
  "peer_mode_override": "auto",
  "peer_for_claude": "codex",
  "peer_model_claude": "sonnet",
  "ship_model_claude": "sonnet",
  "ship_effort_claude": "medium",
  "agent_model_claude_retrieval": "haiku"
}
```

- `peer_mode_override` and `peer_for_<host>` are read from this file only.
- `peer_model_<peer>` and `peer_effort_<peer>` set the reviewer.
- `ship_model_<host>` and `ship_effort_<host>` set what `/en-ship` runs on.
- `agent_model_<host>_<tier>` sets the bundled agents, by tier: `retrieval`, `evidence` or `ceiling`. Rerun `./setup` after changing an agent model or effort.

Repo settings:

```yaml
plan_store: local            # local | linear
qa_driver: auto              # auto | host | playwright

review:
  confidence_threshold: 7    # findings below this are reported apart, never filed

ship:
  watch_max_cycles: 2        # repair attempts after the PR opens

observability:               # where /en-debug reads logs
  log_source: file
  log_path: ./logs/app.jsonl

sweep:
  schedule: weekly
  auto_merge_enabled: true
```

The [config template](./skills/en-setup/references/templates/config-local-example.yaml) lists and explains every key.

### Metrics

Skills record timing and outcomes as they run. Records stay under `.git/ensemble/` and `~/.ensemble/analytics/`. Set `metrics.enabled: false` to record nothing.

From an Ensemble checkout, `bin/ensemble-metrics` prints seven read-only reports. `--peer-value` shows whether the peer finds things the host missed, and `--time` shows what each skill costs to run. `--help` lists the rest.

---

## Documentation

- [Foundation](./docs/foundation.md): strategy, requirements, architecture and every design decision.
- [Shipped plans](./docs/generated/plan-index.md): what changed and when. Use this as the changelog.
- [Vocabulary](./docs/CONTEXT.md): what plan, unit, peer and similar words mean here.
- [Learnings](./docs/learnings/index.md): solved problems worth knowing before you change something.
- [AGENTS.md](./AGENTS.md): the map for agents working on this repo.

## Tests

```bash
./tests/select-for.sh <changed paths>   # while iterating
./tests/run.sh                          # the full suite, before you commit
```

CI runs the tests a PR can affect, and the full suite on `main`. The evals in `tests/evals/` that drive real agent sessions run on demand only.

## Status

Every skill and agent listed above ships today. Ensemble has no tagged releases, so installs track `main`. Plans in progress sit in `docs/plans/active/`, and shipped ones are in [`docs/plans/completed/`](./docs/plans/completed/).

## License

[MIT](./LICENSE)
