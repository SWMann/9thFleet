import assert from "node:assert/strict";
import { test } from "node:test";
import {
  byPhase,
  carrierAt,
  holderAt,
  holderName,
  matrixStage,
  resolveParts,
  taskStage,
  tasksOfRole,
  type Lookup,
  type MatrixRole,
  type MatrixTask,
  type Speciality,
} from "./matrix-rules";

// The workbook's own example, and a little more: the medics, the gunners and the security chain.
const role = (id: string, existsFromStage: number, fallbackId: string | null = null): MatrixRole => ({ id, slug: id, name: id.replace(/-/g, " "), area: "area", existsFromStage, fallbackId });
const roles = [
  role("medic", 1),
  role("lead-medic", 2, "medic"),
  role("medical-officer", 3, "lead-medic"),
  role("chief-medic", 4, "medical-officer"),
  role("gunner", 1),
  role("security", 2, "gunner"),
  role("security-lead", 3, "security"),
  role("pilot", 1),
  role("lost", 3, "nowhere"),
];
const specialities: Speciality[] = [
  { id: "medevac", name: "Medevac Pilot", roleId: "pilot", existsFromStage: 2 },
  { id: "sar", name: "SAR Medic", roleId: "medic", existsFromStage: 2 },
];
const lookup: Lookup = { roles: new Map(roles.map((entry) => [entry.id, entry])), specialities: new Map(specialities.map((entry) => [entry.id, entry])) };

const task = (id: string, fields: Partial<MatrixTask>): MatrixTask => ({
  id,
  typeKey: null,
  situationSlug: null,
  phase: "underway",
  echelon: "ship",
  task: id,
  neededFromStage: 1,
  audience: "",
  notes: "",
  order: 0,
  parts: [],
  ...fields,
});
const treat = task("treat", {
  situationSlug: "casualty",
  phase: "drill",
  parts: [
    { part: "does", roleId: "medic", specialityId: null },
    { part: "supervises_command", roleId: "lead-medic", specialityId: null },
    { part: "supervises_technical", roleId: "chief-medic", specialityId: null },
    { part: "leads", roleId: "lead-medic", specialityId: null },
  ],
});
const evacuate = task("evacuate", {
  situationSlug: "casualty",
  phase: "drill",
  neededFromStage: 2,
  parts: [
    { part: "does", roleId: "pilot", specialityId: "medevac" },
    { part: "leads", roleId: "medical-officer", specialityId: null },
    { part: "consulted", roleId: "medic", specialityId: "sar" },
  ],
});
const strike = task("strike", { typeKey: "strike", neededFromStage: null, phase: "planning", parts: [{ part: "does", roleId: "gunner", specialityId: null }] });

test("a role that does not exist yet is carried by the next of its chain that does", () => {
  assert.equal(carrierAt(lookup.roles, "chief-medic", 1), "medic");
  assert.equal(carrierAt(lookup.roles, "chief-medic", 2), "lead-medic");
  assert.equal(carrierAt(lookup.roles, "chief-medic", 3), "medical-officer");
  assert.equal(carrierAt(lookup.roles, "chief-medic", 4), "chief-medic");
  assert.equal(carrierAt(lookup.roles, "security-lead", 1), "gunner");
  // The fleet's stages run past the matrix's four, and read as the fourth.
  assert.equal(carrierAt(lookup.roles, "chief-medic", 9), "chief-medic");
  assert.equal(matrixStage(7), 4);
  assert.equal(matrixStage(0), 1);
  // A chain that never reaches a role that exists gives nobody.
  assert.equal(carrierAt(lookup.roles, "lost", 1), null);
  assert.equal(carrierAt(lookup.roles, "gone", 1), null);
});

test("the workbook's example: at launch the Medic leads their own work, and at stage 2 a Lead Medic takes it", () => {
  const at = (stage: number) => Object.fromEntries(resolveParts(lookup, treat, stage).map((part) => [part.part, part.held?.roleId]));
  assert.deepEqual(at(1), { does: "medic", supervises_command: "medic", supervises_technical: "medic", leads: "medic" });
  assert.deepEqual(at(2), { does: "medic", supervises_command: "lead-medic", supervises_technical: "lead-medic", leads: "lead-medic" });
  assert.deepEqual(at(4), { does: "medic", supervises_command: "lead-medic", supervises_technical: "chief-medic", leads: "lead-medic" });
});

test("a speciality is its base role until its own stage", () => {
  assert.deepEqual(holderAt(lookup, { roleId: "pilot", specialityId: "medevac" }, 1), { roleId: "pilot", specialityId: null });
  assert.deepEqual(holderAt(lookup, { roleId: "pilot", specialityId: "medevac" }, 2), { roleId: "pilot", specialityId: "medevac" });
  assert.equal(holderName(lookup, { roleId: "pilot", specialityId: "medevac" }), "Medevac Pilot");
  assert.equal(holderName(lookup, { roleId: "pilot", specialityId: null }), "pilot");
  assert.equal(holderName(lookup, { roleId: "gone", specialityId: null }), "A role since removed");
});

test("a type's task takes its type's stage, and any other its own", () => {
  const opens = (key: string) => ({ strike: 3 })[key];
  assert.equal(taskStage(strike, opens), 3);
  assert.equal(taskStage(evacuate, opens), 2);
  assert.equal(taskStage(task("bare", { neededFromStage: null }), opens), 1);
});

test("a role's tasks are its own and those it carries, at the stage asked about", () => {
  const opens = (key: string) => ({ strike: 3 })[key];
  const all = [treat, evacuate, strike];
  const of = (roleId: string, stage: number) =>
    tasksOfRole(lookup, all, roleId, stage, opens).map((line) => `${line.task.id}: ${line.parts.map((part) => `${part.part}${part.own ? "" : ` for ${part.carriedFor?.roleId}`}`).join(", ")}`);
  // At launch the Medic does the work and carries every part above it. The stage 2 task does not exist yet.
  assert.deepEqual(of("medic", 1), ["treat: does, supervises_command for lead-medic, supervises_technical for chief-medic, leads for lead-medic"]);
  // At stage 2 the Lead Medic has its own parts, carries the chief's, and leads the evacuation for the officer.
  assert.deepEqual(of("lead-medic", 2), ["treat: supervises_command, supervises_technical for chief-medic, leads", "evacuate: leads for medical-officer"]);
  assert.deepEqual(of("medic", 2), ["treat: does", "evacuate: consulted"]);
  // A role's own tasks are listed before it exists, so its page says what it will do.
  assert.deepEqual(of("chief-medic", 2), ["treat: supervises_technical"]);
  // A type's task waits for its type.
  assert.deepEqual(of("gunner", 2), []);
  assert.deepEqual(of("gunner", 3), ["strike: does"]);
});

test("tasks are read in the order a night runs", () => {
  const groups = byPhase([{ task: treat }, { task: task("b", { phase: "planning", order: 2 }) }, { task: task("a", { phase: "planning", order: 1 }) }]);
  assert.deepEqual(groups.map((group) => `${group.name}: ${group.lines.map((line) => line.task.id).join(", ")}`), ["Planning: a, b", "Drill: treat"]);
});
