# Persona dispatch (en-review)

How `/en-review` decides which reviewer agents fire and how their findings are synthesized.

**One agent, parameterized per dimension.** Every dimension is reviewed by a
`dimension-reviewer` instance whose prompt carries that dimension's name, focus
and any heuristics that matched. Seven separate agent definitions used to exist;
only 18–19% of each was unique, and the shared remainder now lives in
`references/peer-contract.md`. The dimensions below are what a reviewer is told
to look at, not the name of an agent to spawn.

## Always-on (4)

Fire on every `en-review` invocation regardless of diff content:

| Dimension | Tier | Focus |
|---|---|---|
| `correctness` | ceiling | Logic errors, edge cases, state bugs, error propagation, off-by-one |
| `testing` | evidence | Coverage gaps, weak assertions, brittle tests, missing categories. `references/good-tests.md` is the shared definition of what a test is worth, anti-patterns and tells included; `/en-build` writes against the same file. |
| `maintainability` | evidence | Coupling, complexity, naming, dead code, abstraction debt |
| `standards` | evidence | CLAUDE.md / AGENTS.md compliance, file naming, frontmatter, IDs, paths |

## Conditional (3) — fire when diff matches

Decide via diff content scan before dispatching:

| Dimension | Tier | Fires when diff touches |
|---|---|---|
| `security` | ceiling | Auth code, public endpoints, user-input handling, secret/token handling, permissions, CORS, CSP, cookie config |
| `performance` | evidence | DB queries (raw SQL, ORM call patterns), hot paths (request handlers, render loops), async/concurrency, caching, large data transforms |
| `migrations` | ceiling | Schema migration files, backfill scripts, data-isolation changes, multi-tenancy boundary changes |

## Which model each dimension runs on

**The Tier column is the policy.** A dimension whose miss ships a bug or a breach
(`correctness`, `security`, `migrations`) runs at the `ceiling` tier; one that
checks against a stated rule or a visible pattern (`testing`, `maintainability`,
`standards`, `performance`) runs at `evidence`. Before 2026-10 every dimension ran
at the ceiling, which was 95% of 3,922 reviewer calls in the usage review.

Resolve once per tier, before the batch, and pass the result on each call:

```bash
eval "$($SKILL_DIR/scripts/ensemble-agent-model --agent dimension-reviewer --host "$HOST" \
  --agent-file "$SKILL_DIR/agents/dimension-reviewer.md" --tier ceiling)"; MODEL_CEILING=$AGENT_MODEL
eval "$($SKILL_DIR/scripts/ensemble-agent-model --agent dimension-reviewer --host "$HOST" \
  --agent-file "$SKILL_DIR/agents/dimension-reviewer.md" --tier evidence)"; MODEL_EVIDENCE=$AGENT_MODEL
```

The operator still decides: `agent_model_claude_<tier>` sets each tier, and
`agent_model_override_dimension-reviewer_claude` pins every dimension to one
model. **Never discard the resolver's stderr.** It exits 2 only on a caller bug
(a missing `--agent-file`, an unknown flag); when it does, print its error line
in the run summary as `host_model_error:` and dispatch with the tier's own alias
(`opus` for ceiling, `sonnet` for evidence), never bare. A call that hid that
error behind `2>/dev/null` ran every reviewer at the file's tier, unnoticed.

On Codex the agent's TOML that `./setup` renders is the default (D103), and each
dispatch passes the resolver's model when it is non-empty, so
`agent_model_codex_<tier>` reaches each dimension.

## Detection heuristics

**A keyword names a concept, not a substring.** Read each hit the way `references/diff-signal-detection.md` says: `max_tokens` is not a credential, and a word only in a comment is no signal. A hit whose meaning is unclear still fires.

`security`:
- File path matches `**/auth/**`, `**/permissions/**`, `**/oauth/**`, `**/session/**`
- Diff content matches: `cookie`, `token`, `password`, `secret`, `bcrypt`, `jwt`, `csrf`, `cors`, `Authorization:`, `req.user`, `req.headers`, `process.env.[A-Z_]+_SECRET`
- File path matches `**/api/**`, `**/routes/**`, `**/handlers/**` AND function signature suggests public endpoint
- Migration touches a `roles`, `permissions`, `users.password*`, `sessions`, `api_keys` table
- An LLM SDK import (`openai`, `anthropic`, `@anthropic-ai/`, `langchain`) or a prompt template
- A change to `package.json`, a lockfile, `requirements*.txt`, `pyproject.toml` or `go.mod`
- `rm`, `unlink`, `rmtree`, `rmSync` or `fs.rm` with a non-literal path argument
- Diff content matches `webhook`, `upload`, `multipart`, `redirect`, or personal-data fields sent to a tracking or logging call (`email`, `phone`, `address` inside `track(`, `identify(`, `log`)

`performance`:
- File path matches `**/queries/**`, `**/db/**`, `**/repository/**`
- Diff content matches: ORM patterns (`.findMany`, `.findFirst`, `.where`, `JOIN`, `eager`, `include`, raw `SELECT`)
- Diff content suggests N+1 (loop with `await` calling a query)
- File path matches `**/handlers/**` for known hot-path routes
- Diff adds caching layer (Redis, in-memory, CDN config)

`migrations`:
- File path matches `**/migrations/**`, `**/db/migrations/**`, `**/migration_*.sql`
- Diff adds/removes columns, tables, indexes, constraints
- File contains `ALTER TABLE`, `DROP COLUMN`, `ADD COLUMN`, `CREATE TABLE`, `CREATE INDEX`
- File path matches `**/seeds/**`, `**/backfills/**`

## Conservative dispatch

When in doubt, **fire** the conditional agent. Cost is bounded (a focused remit, and `performance` runs at the evidence tier); missing a security finding is high.

The exception: don't fire a conditional agent on a doc-only diff. If `git diff --name-only` shows only `docs/` paths or `*.md` files, skip all three conditional reviewers.

## Reviewer context

**A reviewer's context is its prompt, the files it names and the project. The build session is not part of it.** The reviewer judges the change without the reasoning that produced it (D141).

Fresh does not mean under-informed. Step 5 writes the run directory's inputs. On a branch-diff target the patch is the set the tier classified, the working tree and untracked files included, so a receipt never records a review of changes no reviewer saw. Drop both `':(exclude)'"$PLAN"` with no plan:

```bash
git diff "$(git merge-base <base> HEAD)" -- . ':(exclude)'"$PLAN" > "$RUN_DIR/diff.patch"
git ls-files -z --others --exclude-standard -- . ':(exclude)'"$PLAN" | xargs -0 -I{} git diff --no-index /dev/null {} >> "$RUN_DIR/diff.patch"
awk 'NR==1&&/^---$/{f=1;next} f{if(/^---$/)f=0;next} /^## /{s=($0=="## Iteration log")} !s' "$PLAN" > "$RUN_DIR/plan.md"
git log --format='%h %s%n%b' <base>..HEAD | grep -vE '^(Verdict|review-verdict|simplify-verdict):' > "$RUN_DIR/commits.txt"
```

The plan's frontmatter and iteration log go, and the plan file stays out of the patch, so no earlier verdict reaches a reviewer through it. Its `## Decisions, assumptions & risks` section stays, because it explains why code looks the way it does, and a reviewer may still challenge it. With no plan there is no `plan.md`. Commit messages and the plan are the author's claims, not evidence.

- **Each `dimension-reviewer` prompt** names those paths under `plan` and `commits`, and carries `goal`.
- **The peer** gets the same copy through `--plan-file`, except on the verification pass and the lite brief.
- **The goal** comes from the plan's or the request's own words. It states what the change is for, never a verdict such as "simple fix" or "tests pass".

Only the testing experiment and offline comparison use `ensemble-review-index --base REF --patch PATH [--plan PATH]` from the skill's scripts. Run from the repo root with the exact excluded plan path. Exit 0 indexes all patch bytes as [start,end). Exit 2 restores full input. Exit 1 means a failed read or listing, so stop the experiment as incomplete. Never index ordinary reviews.

## Parallel dispatch (personas AND the peer, one batch)

All persona agents fire **in parallel** — single message, multiple `Agent` tool calls — **and the cross-agent peer subprocess launches in the same batch**. Aggregation waits for all to return.

**Each prompt carries its dimension's rows from `references/peer-brief.md`**, under `rows:`, so host reviewers and the peer review against one checklist. Extract the section with this command, `<dimension>` replaced:

```bash
awk '/^### <dimension>/{f=1;print;next} f&&/^##/{exit} f' "$SKILL_DIR/references/peer-brief.md"
```

Empty output means the brief has no section for that dimension: pass the one-line focus alone, as before.

In Claude Code:

```
Agent({ subagent_type: "dimension-reviewer", model: MODEL_CEILING,  prompt: "dimension: correctness ..." })
Agent({ subagent_type: "dimension-reviewer", model: MODEL_EVIDENCE, prompt: "dimension: testing ..." })
Agent({ subagent_type: "dimension-reviewer", model: MODEL_EVIDENCE, prompt: "dimension: maintainability ..." })
Agent({ subagent_type: "dimension-reviewer", model: MODEL_EVIDENCE, prompt: "dimension: standards ..." })
Agent({ subagent_type: "dimension-reviewer", model: MODEL_CEILING,  prompt: "dimension: security ..." })  // if matched
// Plus learnings-research in the same parallel batch
Agent({ subagent_type: "learnings-research", ... })
// Plus the cross-agent peer, concurrently — NOT serialized after the roster:
$SKILL_DIR/scripts/ensemble-peer-invoke --peer-cmd "$PEER_CMD" ...
```

In Codex, one call per dimension, in a batch:

```
spawn_agent({ agent_type: "dimension-reviewer", fork_turns: "none", model: $AGENT_MODEL, message: "dimension: correctness ..." })
```

`fork_turns: "none"` keeps the child out of this session: without it, a child recited a word from its parent on a live Codex 0.165 run. Omit `model` when `$AGENT_MODEL` is empty. A refused model retries once without `model` and is named in the run summary. A CLI whose `spawn_agent` has no `fork_turns` still runs, and the summary says `host_context: inherited`.

**Why the peer belongs in this batch.** It is **blind** to the persona findings (see the Outside Voice section), so it consumes nothing the roster produces and there is no ordering dependency. Serializing it would add its full latency to every review for no benefit — `peer_timeout_seconds` defaults to 600, so a serial peer is the difference between a review bounded by the slowest persona and one bounded by persona + peer.

The concurrency is therefore **licensed by the blind-peer invariant**, not by convenience. Any change that feeds persona findings to the peer must re-serialize this batch.

**Peer failure inside the batch** does not discard persona results. The peer's own degradation path (one bounded retry) is handled by `$SKILL_DIR/scripts/ensemble-peer-invoke` and recorded in `peer_decision.reason`; already-returned persona findings are still synthesized and reported. A review whose peer failed is a review with `peer: "off"` and a recorded reason, never a failed review.

**The fresh-session rerun.** A `peer-failed:*` pass reruns once as a new process of the host's own CLI, so a peer outage does not stop a ship. Rebuild the prompt with `--peer-mode single-agent-fallback`, and launch it with `ensemble_peer_start --job-dir <run-dir>/peer-rerun` using the host's values from `references/host-detect.md`: on Claude Code `claude -p`, `--output-format json`, `--max-turns 1`; on Codex `codex exec`, `--json`, no turn flag. Collect it with the same `ensemble_peer_wait` slices and ceilings as step 9. Re-resolve `$PEER_MODEL` and `$PEER_EFFORT` through `ensemble-peer-flags` for that command, and keep the access mode. If it fails too, the peer is off and step 9's Peer off rule applies.

## Synthesis

After all personas return:

1. **Validate each response** — must parse as JSON, must follow `references/finding-schema.md`. Drop malformed responses with a stderr log; don't fail the whole review. A response with `"status": "incomplete"` is a failed persona, not a clean one: drop it and name the persona and its `unreadable` paths in the summary, as for a timeout.
2. **Collect findings** — flatten into one list with the persona attribution preserved (`finding.persona = "correctness"`) and the originating side tagged (`finding.source = "host"`).
3. **Dedup within the host set** — findings with the same `location` AND title-similarity ≥ 0.7 are duplicates. Keep the highest-severity, highest-confidence variant; merge `personas` field.
4. **Boost confidence on same-source overlap** — if two personas independently surfaced the same finding, boost confidence by +1 (capped at 10). Note this is *same-stack* agreement; cross-source agreement is weighted higher (see Two-source reconciliation).
5. **Severity reordering** — sort by severity (P0 → P3), then confidence (high → low), then persona priority (`correctness` > `security` > `testing` > `standards` > `maintainability` > `performance` > `migrations`).

## Two-source reconciliation (EN11)

When the peer runs (the default — see the peer-decision step in `/en-review`), the host set and the peer set are reconciled into **reconciliation records** rather than flattened into one pool. A single `source` field cannot express a corroborated pair, so the record carries provenance for both sides:

```json
{"bucket": "corroborated | peer-only | host-only | conflicting",
 "sources": ["host", "peer"],
 "canonical": { "<the finding presented to the user>" },
 "contributing": [{"source": "host", "finding_id": "..."},
                  {"source": "peer", "finding_id": "..."}],
 "confidence": 9,
 "conflict": false}
```

### Record fields

| Field | Required | Meaning |
|---|---|---|
| `findings[].source` | yes when a peer ran | `host` or `peer`. Which side produced this raw finding. Omit when no peer ran (all findings are host). |
| `reconciliation[].bucket` | yes | `corroborated` \| `peer-only` \| `host-only` \| `conflicting` |
| `reconciliation[].sources` | yes | Array of contributing sides. `["host","peer"]` for corroborated and conflicting; a single-element array otherwise. **An array, not the scalar `source`**: a corroborated record represents both sides and a scalar cannot express that. |
| `reconciliation[].canonical` | yes | The finding object presented to the user. Selected highest-severity, then highest-confidence, then host-source. |
| `reconciliation[].contributing` | yes | `[{source, finding_id}]` for every raw finding folded into this record. Summing these across all records MUST equal the raw finding count (the partition invariant). |
| `reconciliation[].confidence` | yes | Post-boost confidence: `+2` for cross-source corroboration, `+1` for same-source overlap, capped at 10. |
| `reconciliation[].conflict` | yes | `true` only for the `conflicting` bucket. Conflicting records are **never auto-applied**. |

The envelope also carries `peer_decision`, defined in `references/peer-contract.md` and echoed verbatim from the invoke helper so callers never re-derive it. (This table lived in the shared finding-schema until 2026-09-04; nothing outside `/en-review` produces or parses these fields, so it moved to the one carrier that does.)

### One global algorithm (so the buckets partition)

Conflict and corroboration are two stages of a **single pass over one shared consumption pool**, in a fixed order:

1. **Conflict stage first.** Within each `location`, enumerate cross-source pairs whose claims are **contradictory**, ordered by ascending `(host finding_id, peer finding_id)`. Greedily allocate each pair to a `conflicting` record, **consuming both members**. Conflict runs first because a contradiction is the more consequential classification and must not be masked by a similarity match.
2. **Corroboration stage on the remainder.** Among findings not consumed in stage 1, order cross-source candidate pairs within a `location` by descending title-similarity (`>= 0.7` — the same predicate as host-set dedup, not a second matcher), greedily match **one-to-one**, and consume both members.
3. **Singles.** Every finding still unconsumed becomes a `host-only` or `peer-only` record.

Ties break on ascending `finding_id` at every stage, so identical input yields identical buckets across runs. `canonical` selection is highest-severity, then highest-confidence, then the host-source member.

**Partition invariant (assert it, don't assume it):** every raw finding contributes to **exactly one** reconciliation record. A finding is never both corroborated and conflicting, and none is dropped. The total count of `contributing[]` entries across all records MUST equal the count of raw findings.

**Worked example.** At `src/auth.ts:42` the host surfaced `H1` ("token compared with ==") and `H2` ("missing null guard"); the peer surfaced `P1` ("timing-unsafe token comparison") and `P2` ("null guard here is unreachable, remove it"). `H2`/`P2` contradict each other (add vs remove) and are allocated first as `conflicting`, consuming both. `H1`/`P1` then match on similarity and become `corroborated`. Nothing is left over. Had `P2` been absent, `H2` would have fallen through to `host-only`.

### Bucket semantics

| Bucket | Meaning | Handling |
|---|---|---|
| `corroborated` | Host AND peer independently found it | Rank first; confidence **+2** (capped at 10) |
| `peer-only` | Only the cross-agent peer found it | Surface prominently — empirically where the value has been (EN09's 6 parser bypasses, EN10's 4 findings were all peer-only) |
| `host-only` | Only the host personas found it | Normal ranking; skews to standards/testing/maintainability where project context beats fresh eyes |
| `conflicting` | Same `location`, incompatible claims | Surface **both**, `conflict: true`, **never auto-applied** |

**Why cross-source agreement outranks same-source.** Two host personas agreeing are the same model with correlated blind spots; host and peer agreeing are independent architectures. Hence `+2` across sources versus `+1` within.

**Conflict detection is independent of the similarity predicate.** Two findings at one `location` whose claims are incompatible are frequently *dissimilar* in title (as in the worked example above), so keying conflict off the `>= 0.7` corroboration predicate would systematically miss them. Conflict is evaluated on contradictory assertions at a shared `location` regardless of similarity.

## Output envelope

The synthesis layer emits one envelope. **`references/review-report.md` owns its shape**; do not restate it here, and do not infer it from the finding schema alone, which carries only the base fields.

Aggregate `verdict` is the most-severe of the personas:
- Any persona returns `reject` → aggregate is `reject`.
- Any persona returns `revise` and none returns `reject` → aggregate is `revise`.
- All return `approve` → aggregate is `approve`.

## Outside Voice: BLIND (EN11)

The cross-agent peer runs on `standard` and `full` (see the peer-decision step in `/en-review` for the mode and availability scoping). It produces a second finding set, tagged `source: "peer"`, which reconciles with the host set per Two-source reconciliation above.

**Blind-peer invariant.** The peer reads:

- The diff.
- The project context and goal.
- The plan.

It does **NOT** read the host persona findings. This is a deliberate, load-bearing invariant, not an omission:

- **Independence is what makes overlap mean anything.** Anchoring the peer on host findings turns independent discovery into confirmation, and the `corroborated` bucket would then measure suggestibility rather than agreement.
- **It licenses concurrent dispatch.** Because the peer needs nothing from the persona batch, `/en-review` fires it in the *same* parallel batch as the personas instead of serializing after it.

An earlier version of this file described the peer as receiving the host roster's output for confirmation. That behavior was never implemented: `$SKILL_DIR/scripts/ensemble-build-peer-prompt` has no flag for it and `/en-review` never passed them. The **implementation was right and the prose was wrong**, so the prose was corrected rather than the feature built.

Any future change that feeds persona findings to the peer must also re-serialize step 8 and re-derive the corroboration weighting, because both depend on this invariant.

## Cost characteristics

| Agent | Approximate token cost |
|---|---|
| `correctness` | 3K–10K |
| `testing` | 2K–8K |
| `maintainability` | 3K–10K |
| `standards` | 2K–6K |
| `security` | 3K–10K (only when fires) |
| `performance` | 3K–10K (only when fires) |
| `migrations` | 3K–8K (only when fires) |
| `learnings-research` | 2K–8K |

Total for an average diff: ~15K–40K. Keep diffs reviewable per-unit (per-unit is preferred to per-PR-of-15-units) so each round stays small.

## Lite roster (`--lite`)

When a run is at lite depth under `--host` or `--cross`, on a bare `quick` run or `--lite` on a `quick` diff, dispatch a reduced roster instead of the full panel (under `--peer` the same depth hands the peer `references/peer-brief-lite.md`):

- **Roster:** `correctness` + `standards`. Skip `testing`, `maintainability`, `learnings`, and every conditional persona.
- **Fail closed:** on `standard` or `full`, or when a conditional persona raised the tier, run the **full roster**. `--lite` is advisory; `ensemble-review-tier` decides.
- **Verification pass:** with no peer in this run, step 12a re-dispatches `correctness` with the previous-review context.
- **Outcome line (EN08):** the gate's decision is reported by the mandatory `lite_gate:` line in en-review's summary (`applied` / `overridden (<reasons>)` / `not-requested`) — never a silent override.

## Mutation boundary (EN08)

Whatever the mode, **en-review must not implement findings outside the mode-permitted, announced, and recorded `applied_fixes[]` set** — wholesale implementation of findings is a contract violation. The permitted set is frozen BEFORE any edit (two-phase protocol, see en-review step 12); `applied_fixes[]` derives from the actual before-vs-after tree delta; a P0 finding halts all automatic mutation until severity.md's P0 pause-and-ask occurs. Review reports and applies bounded fixes; implementing belongs to `/en-build` / `/en-resolve-pr`.

## Failure protocol

| Failure | Behavior |
|---|---|
| One persona times out | Drop its findings; note in summary; continue |
| One persona returns `incomplete` | Drop; name the persona and its unreadable paths in the summary; no retry (a retry cannot make a missing file readable) |
| One persona returns malformed JSON | Drop; retry once with "respond with valid JSON only"; if it fails again, drop |
| All personas fail | `verdict: error`; surface to user; do not commit |
| Diff is too large to fit in one persona's context | Split by file; run persona per file; merge findings (rare; bound by per-unit discipline) |
