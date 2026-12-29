import assert from "node:assert/strict";
import test from "node:test";
import { inStock } from "../src/stock.js";

test("an unknown item is out of stock", () => {
  assert.equal(inStock({ Tea: 2 }, "Cup", 1), false);
});

test("the last items can still be bought", () => {
  assert.equal(inStock({ Tea: 2 }, "Tea", 2), true);
});
