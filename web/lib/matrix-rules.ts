/**
 * The responsibility matrix: who does, supervises, leads, is consulted on and
 * is told of each standing task of an operation night.
 *
 * A task is written for the full-size fleet. It names roles, never people, and
 * a role that does not exist yet at the fleet's stage is carried by another:
 * the chain on each role runs down to one that exists at launch. A speciality
 * is a qualification on a base role (a Torpedo Operator is a Gunner who holds
 * it), and until its own stage its tasks are the base role's.
 *
 * Nothing here reads the database, so it is tested without one. See
 * `lib/matrix.ts` for the reading.
 */

export type PartKey = "does" | "supervises_command" | "supervises_technical" | "leads" | "consulted" | "informed";

export const parts: { key: PartKey; name: string; about: string; single: boolean }[] = [
  { key: "does", name: "Does", about: "The role whose hands do the task.", single: true },
  { key: "supervises_command", name: "Supervises (command)", about: "The role in the unit's chain that checks it is done, and done properly.", single: true },
  { key: "supervises_technical", name: "Supervises (technical)", about: "The trade's senior, who sets the standard and can correct the work without being in the chain of command.", single: true },
  { key: "leads", name: "Leads", about: "The role that answers for the outcome up the chain.", single: true },
  { key: "consulted", name: "Consulted", about: "Roles asked before or while it is done.", single: false },
  { key: "informed", name: "Informed", about: "Roles told once it is done or decided.", single: false },
];
export const partOf = (key: string) => parts.find((part) => part.key === key) ?? null;

export type PhaseKey = "planning" | "muster" | "underway" | "recovery" | "after" | "drill";
export const phases: { key: PhaseKey; name: string }[] = [
  { key: "planning", name: "Planning" },
  { key: "muster", name: "Muster and brief" },
  { key: "underway", name: "Underway" },
  { key: "recovery", name: "Recovery" },
  { key: "after", name: "After" },
  { key: "drill", name: "Drill" },
];
export const phaseName = (key: string) => phases.find((phase) => phase.key === key)?.name ?? key;

export const echelons: { key: string; name: string }[] = [
  { key: "fleet", name: "Fleet" },
  { key: "task_force", name: "Task force" },
  { key: "air_group", name: "Air group" },
  { key: "ship", name: "Ship" },
  { key: "section", name: "Section" },
  { key: "individual", name: "Individual" },
];
export const echelonName = (key: string) => echelons.find((echelon) => echelon.key === key)?.name ?? "";

export const rates: { key: string; name: string }[] = [
  { key: "officer", name: "An officer's" },
  { key: "rating", name: "A rating's" },
  { key: "either", name: "An officer's or a rating's" },
];

export const audiences: { key: string; name: string }[] = [
  { key: "whole_force", name: "Whole force" },
  { key: "ships_company", name: "Ship's company" },
];
export const audienceName = (key: string) => audiences.find((audience) => audience.key === key)?.name ?? "";

/** The matrix's four sizes of fleet. The fleet's own stages run on past the fourth. */
export const matrixStages: { stage: number; name: string; size: string }[] = [
  { stage: 1, name: "Launch", size: "The Fleet Commander, the XO and the first applicants" },
  { stage: 2, name: "Stage 2", size: "About 16 members" },
  { stage: 3, name: "Stage 3", size: "About 60 members" },
  { stage: 4, name: "Fleet", size: "Hundreds, across time zones" },
];
/** A fleet stage as one of the matrix's four: 4 and above read alike. */
export const matrixStage = (stage: number) => Math.min(Math.max(Math.trunc(stage) || 1, 1), 4);
export const matrixStageName = (stage: number) => matrixStages[matrixStage(stage) - 1].name;

export type MatrixRole = {
  id: string;
  slug: string;
  name: string;
  /** Its area's address, for a link to its page. */
  area: string;
  existsFromStage: number;
  fallbackId: string | null;
};
export type Speciality = { id: string; name: string; roleId: string; existsFromStage: number };

/** A role, or a speciality of one, as a task names it or as it resolves. */
export type Holder = { roleId: string; specialityId: string | null };
export const sameHolder = (a: Holder | null, b: Holder | null) => a?.roleId === b?.roleId && (a?.specialityId ?? null) === (b?.specialityId ?? null);

export type MatrixPart = Holder & { part: PartKey };
export type MatrixTask = {
  id: string;
  /** The type whose module it belongs to, or the situation whose drill. Neither for the spine. */
  typeKey: string | null;
  situationSlug: string | null;
  phase: PhaseKey;
  echelon: string;
  task: string;
  neededFromStage: number | null;
  audience: string;
  notes: string;
  order: number;
  parts: MatrixPart[];
};

export type Lookup = { roles: Map<string, MatrixRole>; specialities: Map<string, Speciality> };

/** The role that carries a role's tasks at a stage: itself once it exists, else the next of its chain that does. */
export function carrierAt(roles: Map<string, MatrixRole>, roleId: string, stage: number): string | null {
  let at = roles.get(roleId);
  // The count guards against a chain that an edit has left running in a circle.
  for (let steps = 0; at && steps < 12; steps += 1) {
    if (at.existsFromStage <= stage) return at.id;
    at = at.fallbackId ? roles.get(at.fallbackId) : undefined;
  }
  return null;
}

/** Who holds what a task names, at a stage. Null when the chain never reaches a role that exists. */
export function holderAt(lookup: Lookup, named: Holder, stage: number): Holder | null {
  const speciality = named.specialityId ? lookup.specialities.get(named.specialityId) : undefined;
  const base = lookup.roles.get(named.roleId);
  if (speciality && base && base.existsFromStage <= stage && speciality.existsFromStage <= stage) return { roleId: base.id, specialityId: speciality.id };
  const carrier = carrierAt(lookup.roles, named.roleId, stage);
  return carrier ? { roleId: carrier, specialityId: null } : null;
}

/** What a holder is called: the speciality's name if it is one, else the role's. */
export function holderName(lookup: Lookup, holder: Holder): string {
  const speciality = holder.specialityId ? lookup.specialities.get(holder.specialityId) : undefined;
  return speciality?.name ?? lookup.roles.get(holder.roleId)?.name ?? "A role since removed";
}

/** The first stage a task exists: its type's for a module's task, else its own. */
export function taskStage(task: MatrixTask, typeOpensAt: (key: string) => number | undefined): number {
  if (task.typeKey) return typeOpensAt(task.typeKey) ?? 1;
  return task.neededFromStage ?? 1;
}

export type ResolvedPart = {
  part: PartKey;
  /** What the task names, for the full-size fleet. */
  named: Holder;
  /** Who holds it at the stage asked about. */
  held: Holder | null;
};

/** A task's parts in the matrix's order, each with who holds it at a stage. */
export function resolveParts(lookup: Lookup, task: MatrixTask, stage: number): ResolvedPart[] {
  const order = new Map(parts.map((part, index) => [part.key, index]));
  return task.parts
    .map((part) => ({ part: part.part, named: { roleId: part.roleId, specialityId: part.specialityId }, held: holderAt(lookup, part, stage) }))
    .sort(
      (a, b) =>
        (order.get(a.part) ?? 9) - (order.get(b.part) ?? 9) || holderName(lookup, a.named).localeCompare(holderName(lookup, b.named)),
    );
}

export type RoleTask = {
  task: MatrixTask;
  /** The parts the role has in it at the stage: its own, and those it carries for a role that does not exist yet. */
  parts: { part: PartKey; own: boolean; carriedFor: Holder | null }[];
};

/**
 * The tasks a role has a part in at a stage. A task that names the role is
 * its own even before the role exists; a task that names another is carried
 * while that other has yet to appear.
 */
export function tasksOfRole(lookup: Lookup, tasks: MatrixTask[], roleId: string, stage: number, typeOpensAt: (key: string) => number | undefined): RoleTask[] {
  const found: RoleTask[] = [];
  for (const task of tasks) {
    if (taskStage(task, typeOpensAt) > stage) continue;
    const mine: RoleTask["parts"] = [];
    for (const part of resolveParts(lookup, task, stage)) {
      const own = part.named.roleId === roleId;
      const carried = !own && part.held?.roleId === roleId;
      if (!own && !carried) continue;
      // Named twice in one part, as a role and as its speciality, is one line.
      if (mine.some((entry) => entry.part === part.part && entry.own === own && sameHolder(entry.carriedFor, carried ? part.named : null))) continue;
      mine.push({ part: part.part, own, carriedFor: carried ? part.named : null });
    }
    if (mine.length > 0) found.push({ task, parts: mine });
  }
  return found;
}

/** Tasks in the order a night runs: by phase, then as the matrix lists them. */
export function byPhase<T extends { task: MatrixTask }>(lines: T[]): { phase: PhaseKey; name: string; lines: T[] }[] {
  return phases
    .map((phase) => ({ phase: phase.key, name: phase.name, lines: lines.filter((line) => line.task.phase === phase.key).sort((a, b) => a.task.order - b.task.order) }))
    .filter((group) => group.lines.length > 0);
}
