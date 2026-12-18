import "server-only";
import { cache } from "react";
import { getSession, isServing, type Member } from "@/lib/member";
import type { Lookup, MatrixPart, MatrixRole, MatrixTask, PartKey, PhaseKey, Speciality } from "@/lib/matrix-rules";
import { createClient } from "@/lib/supabase/server";

/**
 * The responsibility matrix, read as the member asking. The database sends
 * the situations and the standing tasks to the serving fleet and to nobody
 * else, so a visitor's role page has none of it.
 *
 * An admin keeps all of it under Structure. The rules for reading it, such
 * as who carries a role that does not exist yet, are in `lib/matrix-rules.ts`.
 */

export type MatrixType = {
  key: string;
  name: string;
  family: string;
  aim: string;
  opensAtStage: number;
  needs: string;
  minimumForce: string;
  typicalForce: string;
  planning: "planned" | "reactive" | "either";
  contact: string;
  notes: string;
  /** How many tasks its module has. None means the type runs on the spine alone for now. */
  tasks: number;
};

export type Situation = {
  slug: string;
  name: string;
  whatYouSee: string;
  calledBy: string | null;
  ownedBy: string | null;
  notes: string;
  tasks: number;
};

export type MatrixData = {
  member: Member;
  /** The fleet's stage today. */
  stage: number;
  lookup: Lookup;
  /** The roles in the matrix's order, staff duties it does not name left out. */
  roles: MatrixRole[];
  types: MatrixType[];
  situations: Situation[];
  tasks: MatrixTask[];
};

export type Matrix = { state: "no-database" } | { state: "signed-out" } | { state: "no-record" } | { state: "outside" } | ({ state: "ready" } & MatrixData);

type Row = Record<string, unknown>;
type Client = NonNullable<Awaited<ReturnType<typeof createClient>>>;
const PAGE = 1000;

/** Every row of a table, a thousand at a time: the matrix has more parts than one answer holds. */
async function every(supabase: Client, table: string, columns: string): Promise<Row[]> {
  const rows: Row[] = [];
  for (let from = 0; from < 20 * PAGE; from += PAGE) {
    const { data, error } = await supabase.from(table).select(columns).order("id", { ascending: true }).range(from, from + PAGE - 1);
    if (error) throw new Error(`The matrix could not be read: ${error.message}`);
    rows.push(...((data ?? []) as unknown as Row[]));
    if ((data ?? []).length < PAGE) break;
  }
  return rows;
}

export const getMatrix = cache(async (): Promise<Matrix> => {
  const session = await getSession();
  if (session.state !== "member") return { state: session.state };
  if (!isServing(session.member)) return { state: "outside" };
  const supabase = await createClient();
  if (!supabase) return { state: "no-database" };

  const [settings, areas, roles, qualifications, types, situations, tasks, partRows] = await Promise.all([
    supabase.from("fleet_settings").select("current_stage").maybeSingle(),
    supabase.from("areas").select("id, slug"),
    supabase.from("fleet_roles").select("id, slug, name, area_id, echelon, exists_from_stage, fallback_role_id, sort_order"),
    supabase.from("qualifications").select("id, name, speciality_of_role_id, exists_from_stage"),
    supabase
      .from("event_types")
      .select("id, key, name, family, aim, opens_at_stage, needs, minimum_force, typical_force, planning, contact, notes, sort_order"),
    supabase.from("situations").select("id, slug, name, what_you_see, called_by_role_id, owned_by_role_id, notes, sort_order"),
    supabase.from("standing_tasks").select("id, event_type_id, situation_id, phase, echelon, task, needed_from_stage, informed_audience, notes, sort_order"),
    every(supabase, "standing_task_parts", "id, task_id, part, role_id, qualification_id"),
  ]);
  for (const result of [settings, areas, roles, qualifications, types, situations, tasks]) {
    if (result.error) throw new Error(`The matrix could not be read: ${result.error.message}`);
  }

  const areaSlug = new Map(((areas.data ?? []) as Row[]).map((row) => [row.id as string, row.slug as string]));
  const roleRows = ((roles.data ?? []) as Row[]).sort((a, b) => Number(a.sort_order) - Number(b.sort_order) || String(a.name).localeCompare(String(b.name)));
  const everyRole = roleRows.map(
    (row): MatrixRole & { inMatrix: boolean } => ({
      id: row.id as string,
      slug: row.slug as string,
      name: row.name as string,
      area: areaSlug.get(row.area_id as string) ?? "",
      existsFromStage: Number(row.exists_from_stage ?? 1),
      fallbackId: (row.fallback_role_id as string | null) ?? null,
      inMatrix: (row.echelon as string) !== "",
    }),
  );
  const lookup: Lookup = {
    roles: new Map(everyRole.map((role) => [role.id, role])),
    specialities: new Map(
      // A speciality is a qualification that names its role. The rest are courses, and no concern of the matrix.
      ((qualifications.data ?? []) as Row[]).filter((row) => row.speciality_of_role_id).map((row): [string, Speciality] => [
        row.id as string,
        { id: row.id as string, name: row.name as string, roleId: row.speciality_of_role_id as string, existsFromStage: Number(row.exists_from_stage ?? 1) },
      ]),
    ),
  };

  const typeRows = ((types.data ?? []) as Row[]).sort((a, b) => Number(a.sort_order) - Number(b.sort_order) || String(a.name).localeCompare(String(b.name)));
  const typeKey = new Map(typeRows.map((row) => [row.id as string, row.key as string]));
  const situationRows = ((situations.data ?? []) as Row[]).sort((a, b) => Number(a.sort_order) - Number(b.sort_order) || String(a.name).localeCompare(String(b.name)));
  const situationSlug = new Map(situationRows.map((row) => [row.id as string, row.slug as string]));

  const partsOf = new Map<string, MatrixPart[]>();
  for (const row of partRows) {
    const list = partsOf.get(row.task_id as string) ?? [];
    list.push({ part: row.part as PartKey, roleId: row.role_id as string, specialityId: (row.qualification_id as string | null) ?? null });
    partsOf.set(row.task_id as string, list);
  }
  const built = ((tasks.data ?? []) as Row[])
    .map(
      (row): MatrixTask => ({
        id: row.id as string,
        typeKey: row.event_type_id ? (typeKey.get(row.event_type_id as string) ?? null) : null,
        situationSlug: row.situation_id ? (situationSlug.get(row.situation_id as string) ?? null) : null,
        phase: row.phase as PhaseKey,
        echelon: row.echelon as string,
        task: row.task as string,
        neededFromStage: row.needed_from_stage === null ? null : Number(row.needed_from_stage),
        audience: (row.informed_audience as string) ?? "",
        notes: (row.notes as string) ?? "",
        order: Number(row.sort_order ?? 0),
        parts: partsOf.get(row.id as string) ?? [],
      }),
    )
    .sort((a, b) => a.order - b.order || a.task.localeCompare(b.task));
  const count = (test: (task: MatrixTask) => boolean) => built.filter(test).length;

  return {
    state: "ready",
    member: session.member,
    stage: settings.data?.current_stage ?? 1,
    lookup,
    roles: everyRole.filter((role) => role.inMatrix),
    types: typeRows.map((row) => ({
      key: row.key as string,
      name: row.name as string,
      family: (row.family as string) ?? "",
      aim: (row.aim as string) ?? "",
      opensAtStage: Number(row.opens_at_stage ?? 1),
      needs: (row.needs as string) ?? "",
      minimumForce: (row.minimum_force as string) ?? "",
      typicalForce: (row.typical_force as string) ?? "",
      planning: (row.planning as MatrixType["planning"]) ?? "planned",
      contact: (row.contact as string) ?? "",
      notes: (row.notes as string) ?? "",
      tasks: count((task) => task.typeKey === row.key),
    })),
    situations: situationRows.map((row) => ({
      slug: row.slug as string,
      name: row.name as string,
      whatYouSee: (row.what_you_see as string) ?? "",
      calledBy: (row.called_by_role_id as string | null) ?? null,
      ownedBy: (row.owned_by_role_id as string | null) ?? null,
      notes: (row.notes as string) ?? "",
      tasks: count((task) => task.situationSlug === row.slug),
    })),
    tasks: built,
  };
});

/** The matrix for a page that is not about it, such as a role's: null for anyone the database would send nothing. */
export async function getMatrixIfServing(): Promise<MatrixData | null> {
  const matrix = await getMatrix();
  return matrix.state === "ready" ? matrix : null;
}

/** The stage a page should show: the one asked for in its address if it is one of the matrix's four, else the fleet's own. */
export function shownStage(asked: string | undefined, fleetStage: number): number {
  const wanted = Number(asked);
  return Number.isInteger(wanted) && wanted >= 1 && wanted <= 4 ? wanted : Math.min(fleetStage, 4);
}

/**
 * What it takes to put names to an event's tasks: the role of every post,
 * the roles by name (an event's own extra posts name theirs), and who of
 * those taking part holds which speciality.
 */
export type NightKey = { postRole: Map<string, string>; roleByName: Map<string, string>; holds: Map<string, Set<string>> };

export async function readNightKey(lookup: Lookup, memberIds: string[]): Promise<NightKey> {
  const empty: NightKey = { postRole: new Map(), roleByName: new Map(), holds: new Map() };
  const supabase = await createClient();
  if (!supabase) return empty;
  const specialities = [...lookup.specialities.keys()];
  const people = [...new Set(memberIds)];
  const posts = await every(supabase, "positions", "id, role_id");
  // Who holds a speciality, asked a hundred people at a time so the address never grows too long to send.
  const awards: Row[] = [];
  for (let from = 0; specialities.length > 0 && from < people.length; from += 100) {
    const { data, error } = await supabase
      .from("qualification_awards")
      .select("member_id, qualification_id")
      .in("qualification_id", specialities)
      .in("member_id", people.slice(from, from + 100));
    if (error) throw new Error(`The matrix could not be read: ${error.message}`);
    awards.push(...((data ?? []) as Row[]));
  }
  const holds = new Map<string, Set<string>>();
  for (const row of awards) {
    const list = holds.get(row.member_id as string) ?? new Set<string>();
    list.add(row.qualification_id as string);
    holds.set(row.member_id as string, list);
  }
  return {
    postRole: new Map(posts.map((row) => [row.id as string, row.role_id as string])),
    roleByName: new Map([...lookup.roles.values()].map((role) => [role.name, role.id])),
    holds,
  };
}
