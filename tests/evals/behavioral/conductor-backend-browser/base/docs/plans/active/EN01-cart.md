---
type: plan
plan_type: feature
plan_id: EN01
title: Count quantity in the cart total
status: open
location: active
created: 2026-11-06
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

The page shows 8 for two items priced at 5 and one priced at 3.

## Implementation units

### U1. Count quantity in the backend

- **Goal:** Correct the total while keeping the HTTP response shape.
- **Requirements covered:** none
- **Dependencies:** none
- **Files:**
  - `server.py` (modify)
  - `+test_cart.py` (create)
- **Approach:** Sum price times quantity. Keep the page unchanged.
  - Browser B1: Open Cart with two fives and a three and see 13
  - Browser B2: Reload Cart and still see 13
- **Risk:** low
- **Category:** feature
- **Reversibility:** reversible
- **Gated:** false
- **Execution note:** test-first
- **Test scenarios:**
  - *Happy path:* The two lines contribute 10 and 3.
  - *Integration:* GET /total returns the number 13 under total.
- **Verification:** Run unit tests and both browser checks.
