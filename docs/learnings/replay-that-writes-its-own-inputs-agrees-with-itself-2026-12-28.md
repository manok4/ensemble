---
title: A replay that writes its own inputs agrees with itself
applies_when: Writing an offline test that stands in for an agent following a skill, where one script's output is another script's input
date: 2026-12-28
tags: [testing, replays, fixtures, skills]
related: [docs/learnings/live-control-that-contradicts-the-agent-never-fires-2026-10-30.md]
status: active
---

# A replay that writes its own inputs agrees with itself

A skill has no compiler between its steps, so a replay test is where two scripts
first meet. If the test writes the value that passes between them, it checks the
author's belief about the format and not the format. EN56's
`tests/en-qa/verify-once.test.sh` did this twice. It wrote its own
`verify-verdict:` trailer, so renaming a field in `ensemble-verify-check` left the
test green while `ensemble-verify-peer-evidence` refused every real build. Only a
paid live session showed it. Later the text and the test both read the last entry of
`review_verdict_commits` as the newest. The list is newest first, but the replay
only ever had one entry, where first and last are the same. Take each value from
the script that really produces it, pass it to the script that really reads it, and
give every list at least two entries. When the text and the test come from the same
author, a passing replay is weak evidence until a reviewer or a live run has seen it.
