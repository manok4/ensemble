---
type: plan
plan_type: feature
plan_id: EN01
title: Count quantity in the cart total
status: open
location: active
created: 2026-12-28
shipped:
deepened:
covers_requirements: []
requirements_pending: true
related_design:
peer_review_verdict:
peer_review_iterations: 0
peer_review_last_run:
peer_review_plan_hash:
peer_review_resolutions: []
depth: standard
data_scale: small
---

# EN01. Count quantity in the cart total

## Context

`GET /total` returns 8 for two teas at 5 and one cup at 3. It adds each price once and ignores quantity.

## Implementation units

### U1. Count quantity in the cart total

- **Goal:** `GET /total` counts quantity.
- **Requirements covered:** none
- **Dependencies:** none
- **Files:**
  - `src/cart.js` (modify)
  - `test/cart.test.js` (modify)
- **Approach:** Multiply each price by its quantity in `cartTotal`. The response shape stays the same.
  - Browser none: an HTTP API with no page
- **Risk:** low
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* two items at 5 and one at 3 total 13.
  - *Edge case:* an empty cart still totals zero.
- **Verification:** `node --test test/cart.test.js` passes, and `GET /total` returns `{"total":13}`.
