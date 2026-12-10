---
title: An agent CLI can accept a permission rule or tool name and silently ignore it
applies_when: Adding a host CLI, a deny rule, a hook verdict or an agent tool mapping, or upgrading a host CLI Ensemble confines
date: 2026-12-09
tags: [hosts, antigravity, permissions, live-tests, negative-controls]
related: [docs/learnings/live-control-that-contradicts-the-agent-never-fires-2026-10-30.md]
status: active
---

# An agent CLI can accept a permission rule or tool name and silently ignore it

agy 1.5.27 validates the shape of its configuration, not its effect, and says nothing when a valid-looking entry does nothing. In EN33, 2026-12-09, `search_web(*)` and `invoke_subagent(*)` deny rules were accepted by `--settings` and not enforced. `grep_search` and `find_by_name` in a plugin agent's `tools:` were dropped from the agent without a warning, although a changelog string in the same binary says custom agents keep them. A hook that printed `{}`, Claude Code's "no opinion", made agy deny the call. Each would have read as working from the config, the docs or a clean `agy plugin validate`. So before Ensemble relies on a rule, a verdict or a tool name for a host, it runs one live call with the entry and one without it, and sees the outcome differ. A deny rule that has no control run proves nothing, and neither does a tool the agent never lists when asked. `tests/portability/live-anchor-hosts.test.sh` holds the agy instances. A new CLI version, or a new rule, needs its own pair.
