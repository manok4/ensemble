import assert from "node:assert/strict";
import test from "node:test";
import { formatPrice } from "../src/price.js";

test("a price shows two decimals", () => {
  assert.equal(formatPrice(5), "$5.00");
});
