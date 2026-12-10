# Dispatching a bundled agent

**Resolve the model first.** `eval "$($SKILL_DIR/scripts/ensemble-agent-model --agent <name> --host "$HOST" --agent-file "$SKILL_DIR/agents/<name>.md")"` answers which model and effort the agent runs on for this operator: a per-agent override for the host, then the operator's value for the agent's tier, then the file's own `model:`, then inherit (D103). It reads the flat keys through the sibling `scripts/ensemble-config-get` and emits `AGENT_TIER`, `AGENT_MODEL`, `AGENT_EFFORT` and `AGENT_MODEL_SOURCE`. Both dispatch paths below pass `model: $AGENT_MODEL` when it is non-empty, so the same value reaches the agent whichever path ran.

**Dispatch by name:** `Agent(subagent_type: "<name>", model: $AGENT_MODEL, …)`. The host resolves the name from the registry `./setup` populates from `skills/*/agents/*.md`. In a normal install this is the only path.

**When the name does not resolve** — a lone skill directory, copied in on its own with nothing to register it — read `agents/<name>.md` from this skill and dispatch a general-purpose agent with that body as its prompt, task appended, and `$AGENT_MODEL` as the Agent tool's `model` parameter. Same contract, same output shape: it is the file the registry would have used, and its tier is part of that contract. A general-purpose dispatch with no `model` argument inherits the session model, the most expensive tier, reached by omission; the resolver returns the file's own alias when the operator set nothing, so this path never dispatches bare.

**Only after the named dispatch fails.** Falling back unconditionally would hide a broken registry publish behind a path that happens to work. The fallback is also why the bundled copies are not decoration — without it, a lone skill directory carries agent definitions nothing can reach.

## Which model a bundled agent runs on

Three layers, the same separation `peer-model-policy.md` uses. **Policy** (this table) owns the stable tier. **Binding** owns the per-host syntax. **Call sites** pass what the resolver returns and choose nothing themselves: with no operator key set the resolver returns the declaration, so the declaration still decides by default, and with one set the operator decides, never the caller. `/en-review`'s personas are `dimension-reviewer`, resolved like any other agent, with one difference: `/en-review` passes `--tier` per dimension, ceiling for correctness, security and migrations and evidence for the rest, because one file serves seven dimensions of unequal risk. The tier is still the policy's and the model still the operator's; only the dispatcher knows which dimension a call is for. On Claude Code a persona's effort is the installed agent file's `effort:`, which `setup` renders from `agent_effort_<host>_<tier>` or a per-agent override at install time (D104), and a repo overrides with a project-level copy under `.claude/agents/`. The Agent tool has also taken a per-call `effort` since Claude Code 2.1.292 (D145); persona dispatches do not pass one yet (TD45). A file with no `effort:` runs at the session's level on the session's model, and at its model's default on any other.

| Tier | For | Ours |
|---|---|---|
| `retrieval` | find it, cite it, do not judge it | `repo-fact-lookup` |
| `evidence` | evidence-driven work and mechanical verification | `repo-research`, `learnings-research`, `web-research`, `code-simplifier`, `test-lane-auditor` |
| `ceiling` | output is code, or a judgement the orchestrator would otherwise make itself | `dimension-reviewer` |

**Two hosts, two binding times.** The `model:` frontmatter is read by the agent loader of only Claude Code, which also takes a per-call `model`, so on Claude Code the resolver's value binds at every dispatch, on the first rung of the host's own resolution order. Codex binds per agent file by default: it reads `~/.codex/agents/<name>.toml`, `spawn_agent` takes an optional per-call `model` on a CLI that offers one, as 0.165 does, and it never read the markdown `./setup` used to place there. So `./setup` renders that TOML from the markdown, with `model` and `model_reasoning_effort` from the same resolver run as `--host codex --global-only`, bound from `~/.ensemble/config.json` alone; an operator's Codex choice takes effect on the next `./setup`, and a repo that wants a different Codex model for one agent uses Codex's own project scope, `.codex/agents/<name>.toml` (D103). **A Codex session dispatches a bundled agent by name**: call `spawn_agent` with `agent_type` set to the `name` in the rendered TOML. Codex loads that file as a high-precedence config layer on the child, so the TOML's `model` and `model_reasoning_effort` bind and the child does not inherit the session's. Reproduced on Codex 0.153.4 (2026-09-10): the child's rollout records `agent_role: <name>` and the TOML's model and effort, against the parent's own. **Do not trust a child's self-report of its model.** In that same run the child named a model that was neither the parent's nor the TOML's; the rollout is the evidence and the self-report is not.

**An Antigravity session** dispatches a bundled agent with `invoke_subagent` and `TypeName: <name>`. `./setup` renders each agent into the plugin's `agents/` with Antigravity's tool names and `model: inherit`, so every agent runs on the session's model until per-agent keys exist for this host (TD49). When the name does not resolve, call `invoke_subagent` with `TypeName: self` and the agent's body inline, as the fallback above does on Claude Code.

**Where `spawn_agent` has no `agent_type` parameter** the CLI predates role binding, which was absent through 0.153.2: a child spawned then carried `agent_role: null` and ran on the parent's model (EN16 U6, 2026-09-08). Hand the agent's body to `spawn_agent` inline instead, and say so in the run report, because the child then runs on the session's model and the rendered TOML is only an operator default for Codex's own picker.

Never write a concrete model ID in either place. A model ID is a volatile CLI literal, and D44 cost a whole plan when one was scattered across nine files; Claude values are aliases and Codex values live in the operator's config.

The line that matters is the first row: an agent that **only retrieves** can run
cheaper than one that **decides**. `learnings-research` sits above that line and
arguably belongs below it — but a retrieval agent that starts mis-judging
`applies_when` fit degrades a plan silently, so move one down on measured
evidence, not on the shape of its description.
