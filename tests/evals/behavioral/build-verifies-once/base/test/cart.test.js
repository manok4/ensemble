import assert from "node:assert/strict";
import test from "node:test";
import { cartTotal } from "../src/cart.js";

test("an empty cart totals zero", () => {
  assert.equal(cartTotal([]), 0);
});

test("single items add up", () => {
  assert.equal(cartTotal([{ price: 5, quantity: 1 }, { price: 3, quantity: 1 }]), 8);
});
