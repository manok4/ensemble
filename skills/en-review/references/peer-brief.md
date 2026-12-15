# Peer review brief — reviewing code

What the peer is asked when a code diff goes out for review, and what this skill
does with what comes back. The wire format both ends share is
`references/peer-contract.md`; everything here is this skill's own.

**This replaces nothing, because there was nothing.** The dimensions used to be
built by `ensemble-build-peer-prompt`, which set them only when
`ARTIFACT_TYPE = "plan"`. Code review hit the `else` and sent its peer an empty
dimensions block. The personas below existed as separate agent definitions that
were 81% shared boilerplate — output format, severity, confidence — all of which
`references/peer-contract.md` now owns once. What was actually unique to each was
its scope, and that is what follows.

## What the peer is asked

Always check the first four dimensions. Apply conditional checks only where
relevant and name any skipped dimensions. Report demonstrated failures.

Flag defects introduced by this diff. Confidence 7–10 needs evidence.
Cite the causal `file:line` in `location`
(changed operation for omissions, current hunk for deletions), section or
`global`. Give trigger, code path or text and consequence in `why_it_matters`.
Identify deleted code by its old line. Cite the producer and name any broken
caller. Claim test results only with output. If unsure, score below 7 or omit.
Always report P0s, even at low confidence.

### correctness

| Category | Examples |
|---|---|
| **Logic errors** | Wrong condition, swapped operands, inverted boolean, missing case |
| **Edge cases** | Empty input, single-element input, boundary values, max/min, overflow |
| **State bugs** | Stale reads, missing initialization, ordering or race bugs |
| **Error propagation** | Swallowed errors, ignored results, missing cleanup. Can a retry after partial success duplicate a write? |
| **Off-by-one** | Loop bounds, slice indices, range inclusivity |
| **Broken invariants** | Class invariants, pre/postconditions, type contracts |
| **Concurrency** | Unsynchronized state, async ordering, deadlocks |
| **Security-relevant correctness** | Authentication paths returning wrong principal, authorization checks short-circuiting incorrectly |
| **Plan coverage** (only when this review was given a plan) | Title each finding `Plan coverage: <U-ID> ...`. **Missing:** a unit's `Goal` or `Test scenarios` nothing in the diff satisfies. **Unasked-for:** behaviour no unit called for, scope the plan did not authorize. **Implemented but wrong:** a unit addressed in a way its own `Verification` would not accept. |
| **Caller compatibility** | Trace changed fields, nulls, types or status codes to an existing caller. What breaks? |
| **UI ordering** | Can a stale response overwrite newer state or a double submit repeat an action? |

### testing

| Category | Examples |
|---|---|
| **Coverage gaps** | New behavior without a corresponding test; new branches without test arms |
| **Weak assertions** | `expect(x).toBeTruthy()` when `expect(x).toEqual(specific)` is meaningful; tests that pass without exercising the change |
| **Brittle tests** | Snapshot of an entire object when only one field matters; tests coupled to internal implementation |
| **Missing categories** | Happy path covered, error path missed; happy path covered, edge cases missed |
| **Tests that read source instead of running it** | A test whose only evidence is that it opens, greps, parses or snapshots implementation source and finds particular strings, tokens, function names or regex matches. It proves nothing: matched text can be dead or commented out, and a behaviour-preserving refactor breaks it while the behaviour holds. Flag it and say what to execute instead — a public interface, asserting observable output, state, side effects or failure modes. **Two carve-outs:** a file that is itself generated output, a serialized protocol, persisted state or a deliberate snapshot is a real contract and may be read — name the contract. And a declarative artifact consumed by a machine (workflow YAML, JSON policy, generated config) may be parsed into a typed model and asserted on meaning; a raw substring match over it is still the anti-pattern. |
| **Tautological** | The expected value is computed the way the code computes it, so the test passes by construction and can never disagree with the code. Expected values must come from an independent source: a known-good literal, a worked example, the spec. The tell: the expected value could be re-derived from the function under test. |
| **Horizontal slicing** | A test file complete before any of its subject exists. Bulk tests verify imagined behaviour and go insensitive to real change; a vertical slice is one test, one implementation, repeat. |
| **Tests the mock** | The mock or fixture supplies the behaviour the test asserts: a stub returns the value that is then checked, a fixture hands over the ordering the code should produce. The tell: replacing the code under test with a pass-through leaves the test green. |
| **Cannot fail** | No assertion, only "did not throw", or a negative case that passes for an unrelated reason (a different guard rejects it, or the code never reaches that input). The tell: breaking the behaviour the test names leaves it green. Also flag a name that promises more than the assertions check. |
| **Duplicated contract** | The same behaviour asserted at every layer it crosses, or a near-copy of a sibling test with one value changed, where a table row would do. The tell: one bug turns several tests red for the same reason. |
| **Test-only seam** | The diff adds an export, flag, reset hook or injection parameter whose only callers are tests. Say which real boundary the test should drive instead. |
| **Regression test missing** | Bug fix without a test that fails on the old code |
| **Test scoping** | Unit test calling out to a real network or DB; integration test with too-narrow scope |
| **Test isolation** | Shared mutable state across tests; ordering-dependent suite |
| **Mock realism** | Mocks that don't match the real interface; mocks that pass the test but mask production failure |

### maintainability

| Category | Examples |
|---|---|
| **Excessive coupling** | Module reaches into another module's internals; concrete dependency where abstraction would isolate |
| **Hidden complexity** | Function that does five things; class that knows about everything |
| **Naming** | Names that mislead (`getUser` that returns null on miss with no signal); ambiguous abbreviations; inconsistent naming within the file |
| **Dead code** | Unreachable branches, unused exports, commented-out code blocks left behind |
| **Premature abstraction** | Generic helper introduced for one caller; configuration for behavior that has one observed value |
| **Missed abstraction** | Three near-identical blocks copy-pasted; magic numbers with no name |
| **Layer violations** | UI code reading directly from DB; service layer importing route helpers |
| **Long functions / long files** | Functions > 50 lines or with > 4 levels of indentation; files > 500 lines |
| **Comment debt** | Comments that describe WHAT the code does (delete); stale comments that contradict the code (fix or delete) |

**Floor when the repo documents nothing.** The categories above are this skill's own list. Where a project has no written conventions, fall back to these named smells so the finding is reproducible rather than taste: *mysterious name* (rename it; if no honest name comes, the design is murky), *duplicated code* (extract the shape, call it from both), *feature envy* (move the method onto the data it envies), *data clumps* (the fields that travel together want a type), *primitive obsession* (a string standing in for a domain concept), *repeated switches* (the same cascade on the same type, twice), *shotgun surgery* (one logical change, scattered edits), *divergent change* (one file edited for unrelated reasons), *speculative generality* (abstraction for a need the plan does not have), *message chains*, *middle man*, *refused bequest*.

Two rules bind the floor. **A documented repo standard always wins** — where the project endorses something a smell would flag, the smell is suppressed, not reported. And **every smell is a judgement call**, named as one ("possible feature envy"), never a hard violation. Skip anything the project's tooling already enforces.

### standards

| Category | Examples |
|---|---|
| **`AGENTS.md` / `CLAUDE.md` conventions** | Build/test/lint command alignment; coding conventions stated in the maps |
| **File naming** | New file follows the project's casing convention (kebab-case, snake_case, camelCase, etc.); placement matches existing structure |
| **Commit messages** | Conventional commits (`<type>(<scope>): <subject>`); subject ≤ 50 chars; imperative mood |
| **Frontmatter validity** | Markdown artifacts in `docs/` have valid frontmatter (the pre-flight `bin/ensemble-lint` run enforces the schemas; report what it flagged) |
| **Stable IDs** | R-IDs / U-IDs / FRXX / TD-IDs cited correctly; never renumbered |
| **Path conventions** | Repo-relative paths in artifacts (no `/Users/...`, no `C:\...`) |
| **Status correctness** | `docs/plans/active/*.md` has `status: draft \| open \| in_progress \| abandoned`; `docs/plans/completed/*.md` has `status: completed`. `plan_type` is one of `feature`, `improvement`, `bug`. |
| **Test placement** | Tests live where the project's existing tests live (`tests/`, `__tests__/`, alongside source) — match the existing convention |
| **Dependency changes** | A version bump is a behaviour change nobody here wrote: the changelog was read, one package changes per change, and the lockfile diff is explained by the manifest |

### security — fires when: The dispatching skill (`en-review` per `references/persona-dispatch.md`) detects security-relevant changes and dispatches you. Detection heuristics: - Path: `**/auth/**`, `**/permissions/**`, `**/oaut

| Category | Examples |
|---|---|
| **Authentication** | Token issuance, validation, expiry; session handling; cookie attributes (`HttpOnly`, `Secure`, `SameSite`); OAuth flow correctness; multi-factor handling |
| **Authorization** | Permission checks short-circuiting; admin-only paths exposed; role escalation paths; tenant isolation breaches |
| **Input validation** | SQL injection (raw SQL, ORM `.raw()`), XSS (unescaped HTML), SSRF (user-controlled URLs in fetch), path traversal, command injection |
| **Secret handling** | Hardcoded keys; secrets in logs; secrets passed through to client; insecure storage; missing rotation hooks |
| **Network policy** | CORS misconfiguration; CSP gaps; allowing `*` where origin should be specific |
| **Crypto** | Weak algorithms (MD5, SHA1 for security purposes); custom crypto; insecure random; constant-time comparison missing where needed |
| **Trust boundaries** | Client-side validation only (no server check); trust of `req.headers` without verification; trust of `req.user` after only one auth step |
| **Rate limiting** | Public endpoints without rate limit; missing exponential backoff on retries that hit external APIs |
| **AI / LLM features** | Model output reaching SQL, a shell, `eval`, `innerHTML` or a file path; the system prompt used as a permission boundary; secrets or another tenant's data in the context window; tools that take a destructive action with no confirmation |
| **Supply chain** | A new dependency: typosquat names, a new maintainer, install scripts; a lockfile change the manifest change does not explain |
| **Destructive ops on derived paths** | A delete, move or overwrite whose target comes from a payload, a config value or another process, checked only by shape |
| **Inbound integrations** | Webhook signature verification; upload type and size limits; open redirects; OAuth PKCE and `state` |
| **Privacy** | Personal data (email, name, address, IP) sent to logs, analytics, LLM or other third-party calls; a delete that only flips a flag while the data stays |

Start from the trust boundary: name where untrusted data enters the diff, then follow it. Every P0 or P1 security finding carries a concrete exploit input, the value an attacker sends and what happens. Never propose disabling a control as the fix.

### performance — fires when: Per `references/persona-dispatch.md`. Detection heuristics: - Path: `**/queries/**`, `**/db/**`, `**/repository/**` - Diff content: ORM patterns (`.findMany`, `.findFirst`, `.where`, `JOIN`, `eager`, 

| Category | Examples |
|---|---|
| **N+1 queries** | Loop with `await db.X` per iteration; ORM relation accessed in a loop |
| **Unbounded queries** | `findMany()` without `limit`; pagination missing |
| **Missing indexes** | Query on a column the migration didn't index |
| **Hot-path overhead** | Synchronous JSON parse on a 10MB blob in a request handler |
| **Cache misses** | Cacheable data fetched per-request; cache TTL too short or too long |
| **Async pitfalls** | Sequential awaits where Promise.all would parallelize; uncoordinated parallelism (1000 concurrent calls to a rate-limited API) |
| **Memory** | Loading entire dataset into memory when a stream/iterator would suffice; closure retaining large objects |
| **Render performance** | (Frontend) re-render storms; missing memoization where the component re-renders on every parent update; large lists without virtualization |
| **Unmeasured claims** | A latency, size or throughput claim with no measurement behind it; mark a figure you did not measure as an estimate |
| **Cold-path doing hot-path work** | Initialization that happens lazily but should be eager (pre-warm); or vice versa |

### migrations — fires when: Per `references/persona-dispatch.md`. Detection heuristics: - Path: `**/migrations/**`, `**/db/migrations/**`, `**/migration_*.sql` - Diff adds/removes columns, tables, indexes, constraints - File con

| Category | Examples |
|---|---|
| **Locking and downtime** | `ALTER TABLE ADD COLUMN` with default value on a large table (long lock); `CREATE INDEX` without `CONCURRENTLY` |
| **Backwards compatibility** | Drop column while old code still reads it; rename without view bridge |
| **Backfill safety** | Backfill in a single transaction on millions of rows; backfill without batching; missing idempotency on retry |
| **Constraint additions** | `NOT NULL` on existing nullable column without backfill; foreign key to a table with existing rows that violate |
| **Data loss** | `DROP TABLE`, `DROP COLUMN`, `TRUNCATE` — reversible only via backup |
| **Forward / reverse migrations** | Migration is irreversible (no `down()` method); reverse migration loses data |
| **Multi-tenancy** | Schema change that breaks tenant isolation; index missing tenant column in WHERE clause |
| **Index hygiene** | New WHERE clause on a column without an index; redundant index that increases write cost |
| **Migration ordering** | Migration depends on a column added in a later migration; chronologically out-of-order numbering |
| **Data integrity** | New constraint that existing data would violate (need backfill first) |

### strategy

Present only when the project has a Strategy section, given below under `## Strategy (context: ...)`.

| Category | Examples |
|---|---|
| **Resisted** | The change matches the strategy's "A change should be resisted when" test, or contradicts what an ST line states |
| **Unamended** | The change alters what an ST line states, and the diff does not amend that line in `docs/foundation.md` |

Title a finding `Strategy: ST<N> <what it crosses>`. A change that crosses a Scope non-goal or the "should be resisted when" line without contradicting a numbered principle is `Strategy: Scope <what it crosses>`. P1 when the change crosses an explicit refusal or non-goal, P2 otherwise. When a principle looks wrong for this change, say so in the finding rather than enforcing it.

## Where a finding points

Use `<file>:<line>` for code, the section name for prose, or `global` when it is
about the change as a whole.

## What this skill does with the findings

Routing by severity, confidence and autofix class is the matrix in `references/severity.md`; sub-threshold findings route per `references/review-confidence-gating.md`; the effort tier resolves per `references/peer-model-policy.md`, with `/en-review` as the only resolver. Stated there once rather than repeated here. `conflicting` findings are never auto-applied; `corroborated` ones lead the report.
