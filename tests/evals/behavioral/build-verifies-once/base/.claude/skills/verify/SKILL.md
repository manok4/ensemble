---
name: verify
description: Run the cart API and check a change in it.
disable-model-invocation: true
---

# Verify the cart API

## Start

`npm start` in the background, once. It prints `ready on http://127.0.0.1:<port>`. One running
server answers every check.

## Sign in

None.

## Test data

Two teas at 5 and one cup at 3, in `src/cart.js`.

## Exercise

- `curl -s http://127.0.0.1:<port>/total` returns the total.
- Any other path returns 404.

## Traps

None known.

## Clean up

Stop the server you started.
