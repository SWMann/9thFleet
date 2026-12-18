import assert from "node:assert/strict";
import { test } from "node:test";
import { postsOpenAt } from "./front-count";

const units = [
  { id: "fleet", parent_id: null, opens_at_stage: 1 },
  { id: "ship", parent_id: "fleet", opens_at_stage: 2 },
  { id: "bridge", parent_id: "ship", opens_at_stage: 1 },
];
const posts = [
  { unit_id: "fleet", kind: "primary", opens_at_stage: 1 },
  { unit_id: "fleet", kind: "duty", opens_at_stage: 1 },
  { unit_id: "bridge", kind: "primary", opens_at_stage: 1 },
  { unit_id: "ship", kind: "primary", opens_at_stage: 3 },
];

test("a post opens no sooner than the units above it, and duties are not counted", () => {
  assert.equal(postsOpenAt(1, units, posts), 1);
  assert.equal(postsOpenAt(2, units, posts), 2);
  assert.equal(postsOpenAt(3, units, posts), 3);
});
