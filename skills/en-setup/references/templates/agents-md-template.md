# Template — `AGENTS.md`

Used by `/en-foundation` and `/en-setup` to seed the project-level `AGENTS.md` (host-agnostic pointer map).

> **Strict rules:**
> - Target ≤ 100 lines body (~150 hard ceiling — soft P2 lint at >150).
> - Host-agnostic. Read by Claude Code, Codex, and any other agent.
> - Map, not encyclopedia. Every section points to a deeper source of truth in `docs/`.
> - Never inline content that belongs in `foundation.md`, `architecture.md`, or `learnings/`.

## Substitution variables

| Variable | Source |
|---|---|
| `{{PROJECT_NAME}}` | `foundation.md` `project:` |
| `{{ONE_LINE_PURPOSE}}` | `foundation.md` Section 1 (Strategy), first sentence of the identity opener |
| `{{TODAY}}` | `YYYY-MM-DD` at generation time |
| `{{BUILD_CMD}}` | Detected from project (e.g., `bun build`, `npm run build`); `<unset>` if not found |
| `{{TEST_CMD}}` | Detected from project; `<unset>` if not found |
| `{{LINT_CMD}}` | Detected from project; `<unset>` if not found |
| `{{TYPECHECK_CMD}}` | Detected from project; `<unset>` if not found |
| `{{DEV_CMD}}` | Detected from project; `<unset>` if not found |
| `{{LANG}}` | Detected from project (e.g., `TypeScript`, `Python`, `Rust`) |

## Template body

```markdown
---
project: {{PROJECT_NAME}}
type: agent-map
host: any
created: {{TODAY}}
updated: {{TODAY}}
target_length_lines: 100
---

# {{PROJECT_NAME}} — agent map

> {{ONE_LINE_PURPOSE}}

This file is the **canonical project map**. Any agent (Codex, Claude Code, others) should read it first to orient. Deeper sources of truth live in `docs/`. Keep this file short — point to where the answer lives, don't inline it.

## Project shape

- **Language:** {{LANG}}
- **Build:** `{{BUILD_CMD}}`
- **Test:** `{{TEST_CMD}}`
- **Lint:** `{{LINT_CMD}}`
- **Typecheck:** `{{TYPECHECK_CMD}}`
- **Dev server:** `{{DEV_CMD}}`

## Where things live

| Topic | Source of truth |
|---|---|
| Product vision, requirements, decisions | [`docs/foundation.md`](./docs/foundation.md) |
| Strategy: what the project owns, refuses, and how a change is judged | [`docs/foundation.md`](./docs/foundation.md) §1 (ST-IDs) |
| Current architecture (components, layers, data flows) | [`docs/architecture.md`](./docs/architecture.md) |
| In-flight feature plans | [`docs/plans/active/`](./docs/plans/active/) |
| Shipped feature plans (living documentation) | [`docs/plans/completed/`](./docs/plans/completed/) |
| Tracked technical debt | [`docs/plans/tech-debt-tracker.md`](./docs/plans/tech-debt-tracker.md) |
| Domain vocabulary — what words mean here | [`docs/CONTEXT.md`](./docs/CONTEXT.md) |
| Decisions and the rules they create | [`docs/decisions/`](./docs/decisions/) |
| Solved problems whose lesson outlives the fix | [`docs/learnings/`](./docs/learnings/) — start at [`index.md`](./docs/learnings/index.md) |
| Brainstorm / design exploration | [`docs/designs/`](./docs/designs/) |

## Conventions

- **Repo-relative paths only** in artifacts. No absolute paths (`/Users/...`, `C:\...`).
- **Stable IDs:** `ST<N>` for strategy principles, `R<N>` for foundation requirements, `U<N>` for plan units (never renumbered), `FR<NN>` for plan filenames, `TD<N>` for tracked debt.
- **Conventional commits:** `<type>(<scope>): <subject>` — types: `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`, `perf`. Subject ≤ 50 chars, imperative.
- **Doc-as-source-of-truth:** if a decision isn't in `docs/`, the agent can't see it. Capture it via `/en-learn capture` before moving on.

## Test impact

*Optional. Omit the whole section when the project's tests sit beside their
sources; `/en-ship` falls back to a filename heuristic, which is correct for
that layout and useless for any other.*

Either give a command, which wins outright:

```yaml
test_changed_command: "pytest --picked --parent-branch={base}"
```

`{base}` is the base of the change being verified: `HEAD` for one unit's
uncommitted work in `/en-build`, the branch's base for a checkpoint or for
`/en-ship`. `{files}` is the changed paths. Hardcode `origin/main` instead and
every unit gate re-tests the whole branch; one project paid a median 204s per
unit for that. The same two values reach the command's environment as
`ENSEMBLE_TEST_BASE` and `ENSEMBLE_CHANGED_FILES`, for a wrapper script that
scopes itself rather than take a placeholder.

Or map source prefixes to test prefixes:

```yaml
test_impact:
  backend/app/services/: backend/tests/services/
  backend/app/api/routes/: backend/tests/api/routes/
  frontend/src/: frontend/tests/
```

Two more keys, both optional, both read by `ensemble-test-select` and
`ensemble-unit-verify`:

```yaml
test_full_seconds: 230
lint_changed_command: "eslint {files}"
test_paths_command: "pytest {tests}"
```

`test_full_seconds` is the measured wall time of the whole suite. When it is at
or under five minutes, `/en-build` runs the suite at a phase boundary instead of
approximating one, because a cheap suite finds the tests no path heuristic can:
the ones that anchor on file content rather than on a filename. Measure it, do
not budget it, and re-measure when the suite gets slow.

`lint_changed_command` is the incremental form of the `Lint:` command. `{files}`
is replaced with the changed paths, space separated, and the check is skipped
when nothing changed.

`test_paths_command` is how the map and heuristic tiers run when
`<test command> <paths>` is not the right shape for the runner. `{tests}` is
replaced with the selected test paths. Declare it when the runner takes a
pattern or a flag rather than a list; leave it out when it takes paths.

This lives here rather than in `.ensemble/config.local.yaml` because it must be
shared with the team and with CI, and `config.local.yaml` is gitignored.

## Working with this project

- **Work with an open decision, a risk surface or ordered parts** → `/en-plan`
- **Check whether to resume a task** → `/en-catch-up [target]`
- **Implement a plan** → `/en-build <plan-path>`
- **Bug fix or improvement that needs no plan** → `/en-fix <request>`
- **Review code** → `/en-review`
- **End-to-end test in browser** → `/en-qa`
- **Capture a learning after a fix** → `/en-learn capture`
- **Ad-hoc peer review** → `/en-review --peer <path-or-ref>`
- **Diagnose project setup** → `/en-setup`

## Notes for Claude Code users

See [`CLAUDE.md`](./CLAUDE.md) for slash-command preferences, skill priorities, and Claude-specific guidance for this project. (Codex users can ignore that file.)

## Operating philosophy

The repo is the system of record. Maps are short; encyclopedias are long. Failure means a missing capability, not "try harder" — see `docs/foundation.md` §17 for the principles.
```

## Notes on generation

- When the project has no `foundation.md` yet (State 2 retrofit), substitute `{{ONE_LINE_PURPOSE}}` with `<TODO: run /en-foundation to seed this>`.
- When commands aren't detected, leave the value as `<unset>` rather than guessing.
- The `host: any` frontmatter is critical — it's how `bin/ensemble-lint` knows this file is the host-agnostic map.

## Append-merge mode (State 2b/2c/2d)

When an existing `AGENTS.md` is present, `/en-setup` does **not** overwrite it. Instead:

1. Parse existing content.
2. Check for the presence of an Ensemble pointer index (heuristic: a "Where things live" section, or any link to `docs/foundation.md`).
3. If absent → append the **"Where things live" + "Working with this project" + "Notes for Claude Code users"** sections as a new section block (heading: `## Ensemble pointer map`).
4. If present → no-op. The user already has Ensemble integration.
5. Never modify existing user content.

See `references/templates/agents-md-merge-rules.md` for the full append-merge logic.
