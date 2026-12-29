---
name: verify
description: Run {{PROJECT_NAME}} and check a change in the real product.
disable-model-invocation: true
---

# Verify {{PROJECT_NAME}}

{{One or two sentences: what runs, against which data, and what it cannot reach.}}

## Start

{{The one command that starts everything, how long it takes, what it prints, and
what a new checkout needs first. Prefer a `start` script beside this file.}}

## Sign in

{{How to act as each role. Name environment variables, never their values. Say what
to do when they are missing: the check is blocked, not passed. "No sign-in" is a valid answer.}}

## Test data

{{What exists after Start, and the smallest way to add a row or a file the check needs.}}

## Exercise

{{One entry for each kind of change this repo gets, such as an API route, a job, a
page or a command, with a line that can be copied and run.}}

## Traps

{{What gives a wrong answer here: caches, a port another checkout serves, a job that is
off, a wrong test runner. Add one each time a run is misled.}}

## Clean up

{{The command that stops what Start began, and what it leaves behind.}}
