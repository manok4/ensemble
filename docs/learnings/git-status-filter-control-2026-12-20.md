---
title: A size change can hide a Git filter write
applies_when: Testing whether a read-only Git command can execute a clean filter
date: 2026-12-20
tags: [git, filters, testing]
related: []
status: active
---

# A size change can hide a Git filter write

Change a tracked file without changing its byte count when testing whether
`git status` can trigger a clean filter. In the EN55 scratch checkout,
appending a line made Git report the file as dirty without invoking the
filter. Replacing `strip` with `lower` made the same command run the filter
and write its marker, even with `GIT_OPTIONAL_LOCKS=0`. Check that the
unprotected command actually creates the marker in a disposable checkout
before trusting its absence as evidence that a reader is safe.
