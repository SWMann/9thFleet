import assert from "node:assert/strict";
import { test } from "node:test";
import { chartAt, postsOpenAt } from "./front-count";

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

test("the chart holds only the units open at the stage, each with its own open primary posts", () => {
  const named = units.map((unit) => ({ ...unit, name: unit.id, kind: unit.id }));
  const atOne = chartAt(1, named, posts);
  assert.equal(atOne.length, 1);
  assert.equal(atOne[0].name, "fleet");
  assert.equal(atOne[0].posts, 1);
  assert.deepEqual(atOne[0].under, [], "the bridge waits for its ship, which opens at stage 2");
  const atTwo = chartAt(2, named, posts);
  assert.equal(atTwo[0].under[0].name, "ship");
  assert.equal(atTwo[0].under[0].posts, 0);
  assert.equal(atTwo[0].under[0].under[0].posts, 1);
});
