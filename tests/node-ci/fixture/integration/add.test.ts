import assert from "node:assert/strict";
import { test } from "node:test";
import { add } from "../src/add.ts";

test("add works across the module boundary", () => {
  assert.equal(add(40, 2), 42);
});
