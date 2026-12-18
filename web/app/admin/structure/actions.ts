"use server";

import { refresh } from "next/cache";
import { redirect } from "next/navigation";
import { refused, turnedDown, type Attempt } from "@/lib/activity";
import { explainRefusal } from "@/lib/refusals";
import { parts as matrixParts } from "@/lib/matrix-rules";
import { GRADES, sheetOf, type FieldSpec, type Sheet } from "@/lib/structure";
import { createClient } from "@/lib/supabase/server";
import { withoutMentions } from "@/lib/rich/markdown";

/**
 * What an admin can do to the fleet's structure. Nothing here decides who may
 * do it. The database does: only an admin's changes get through, a role keeps
 * to its kind, a post that has been held stays, a type of event that has events
 * stays, and every change is logged.
 * Each action sends the change and passes on the database's answer.
 */

/** What a form is told. When a save is turned down, it gets back what was typed, so nothing is lost. */
export type EditResult = {
  ok: boolean;
  message: string;
  values?: Record<string, string>;
  /** When the answer was given. A form draws itself afresh for each answer, so its lists show what is now true. */
  stamp?: number;
};

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const SLUG = /^[a-z0-9]+(-[a-z0-9]+)*$/;
const NOT_CONNECTED: EditResult = { ok: false, message: "This site is not connected to the database yet." };
const NOT_THIS_PAGE = "That is not something this page can do.";
const ADMINS_ONLY = "Nothing was changed. Only an admin keeps the fleet's structure.";

type Value = string | number | boolean | string[] | null;
type DatabaseError = { code?: string; message: string };

/** The database client and the signed-in person's id, or a redirect to sign-in. */
async function signedIn() {
  const supabase = await createClient();
  if (!supabase) return null;
  const { data: claims } = await supabase.auth.getClaims();
  const id = claims?.claims?.sub;
  if (!id) redirect("/sign-in");
  return { supabase, id };
}
type Session = NonNullable<Awaited<ReturnType<typeof signedIn>>>;

const said = async (session: Session, action: Attempt, shown: string): Promise<EditResult> => ({
  ok: false,
  message: await refused(session.supabase, action, shown),
});
const failed = async (session: Session, action: Attempt, error: DatabaseError, shown: string): Promise<EditResult> => ({
  ok: false,
  message: await turnedDown(session.supabase, action, error, shown),
});

/** What to tell the admin when the database says no. */
function explain(sheet: Sheet, error: DatabaseError): string {
  if (error.code === "23505") return sheet.taken ?? `Another ${sheet.one} already has that name or address.`;
  // Something still points at the record. PostgreSQL 18 gives a refusal to remove its own code.
  if (error.code === "23503" || error.code === "23001") return sheet.inUse;
  if (error.code === "42501" && /row-level security|permission denied/.test(error.message)) return ADMINS_ONLY;
  return explainRefusal(error, `The ${sheet.one} could not be saved. Check each field and try again.`);
}

/** One field's value from the form, or what is wrong with it. */
function read(field: FieldSpec, formData: FormData): { value: Value } | { problem: string } {
  const raw = formData.get(field.key);
  const text = typeof raw === "string" ? raw.replace(/\r\n/g, "\n").trim() : "";
  const missing = { problem: `Fill in "${field.label}".` };

  switch (field.kind) {
    case "text": {
      const value = text.replace(/\s+/g, " ");
      if (value === "") return field.required ? missing : { value: "" };
      if (value.length > field.max) return { problem: `Keep "${field.label}" under ${field.max} characters.` };
      return { value };
    }
    case "slug": {
      if (text === "") return missing;
      if (text.length > (field.max ?? 60)) return { problem: `Keep "${field.label}" under ${field.max ?? 60} characters.` };
      if (!SLUG.test(text)) {
        return { problem: `"${field.label}" is lower-case letters and numbers, with hyphens between words: fire-control.` };
      }
      return { value: text };
    }
    case "long": {
      if (text === "") return field.required ? missing : { value: "" };
      if (text.length > field.max) return { problem: `Keep "${field.label}" under ${field.max.toLocaleString("en-GB")} characters.` };
      // These descriptions are on pages visitors read, and are kept where anyone can read them. A member
      // who is named in one is kept as their name alone, not as a pointer to their record.
      return { value: field.rich ? withoutMentions(text) : text };
    }
    case "lines": {
      const lines = text
        .split("\n")
        .map((line) => line.trim().replace(/^\/?(manual\/)?/, ""))
        .filter(Boolean);
      if (lines.length > field.most) return { problem: `Keep "${field.label}" to ${field.most} lines.` };
      const odd = lines.find((line) => !/^[a-z0-9-]+\/[a-z0-9-]+$/.test(line));
      if (odd) return { problem: `"${odd}" is not a section of the manual. Write each as volume/section, such as command/orders.` };
      return { value: lines };
    }
    case "number": {
      if (text === "") return field.required ? missing : { value: null };
      const value = Number(text);
      if (!Number.isInteger(value) || value < field.min || value > field.max) {
        return { problem: `"${field.label}" is a whole number from ${field.min} to ${field.max}.` };
      }
      return { value };
    }
    case "choice": {
      if (text === "") return field.required ? missing : { value: field.blank ? "" : null };
      if (!field.options.some((option) => option.value === text)) return { problem: `Choose "${field.label}" from the list.` };
      return { value: text };
    }
    case "record": {
      if (text === "") return field.required ? { problem: `Choose "${field.label}".` } : { value: null };
      if (!UUID.test(text)) return { problem: `Choose "${field.label}" from the list.` };
      return { value: text };
    }
    case "yes-no":
      return { value: raw === "on" };
  }
}

/** Two values as one text each, so a number, a list and nothing compare as the form sees them. */
const same = (a: unknown, b: unknown) => {
  const text = (value: unknown) => (value === null || value === undefined ? "" : Array.isArray(value) ? value.join("\n") : String(value));
  return text(a) === text(b);
};

/** Add a record, or change one. Only the fields that differ are sent, so the log shows what changed. */
export async function saveRecord(_previous: EditResult, formData: FormData): Promise<EditResult> {
  const session = await signedIn();
  if (!session) return NOT_CONNECTED;
  const result = await save(session, formData);
  const stamp = Date.now();
  if (result.ok) return { ...result, stamp };
  const values: Record<string, string> = {};
  for (const [key, value] of formData.entries()) {
    if (typeof value === "string" && !key.startsWith("$")) values[key] = value;
  }
  return { ...result, values, stamp };
}

async function save(session: Session, formData: FormData): Promise<EditResult> {
  const sheet = sheetOf(String(formData.get("sheet") ?? ""));
  const id = String(formData.get("id") ?? "");
  if (!sheet || (id !== "" && !UUID.test(id))) return said(session, "structure.save", NOT_THIS_PAGE);

  const record: Record<string, Value> = {};
  for (const field of sheet.fields) {
    if (field.onlyWhenNew && id !== "") continue;
    const found = read(field, formData);
    if ("problem" in found) return { ok: false, message: found.problem };
    record[field.key] = found.value;
  }

  if (sheet.key === "posts") {
    // A post takes its kind from its role, so the two can never disagree.
    const role = await session.supabase.from("fleet_roles").select("kind").eq("id", String(record.role_id)).maybeSingle();
    if (role.error) return failed(session, "structure.save", role.error, "The role could not be read. Try again.");
    if (!role.data) return { ok: false, message: "Choose a role from the list." };
    record.kind = role.data.kind;
    if (role.data.kind === "primary") {
      if (!record.nominal_grade || !record.min_grade || !record.max_grade) {
        return { ok: false, message: "A primary post needs its usual, lowest and highest grades." };
      }
      const place = (grade: Value) => GRADES.indexOf(String(grade));
      if (place(record.min_grade) > place(record.nominal_grade) || place(record.nominal_grade) > place(record.max_grade)) {
        return { ok: false, message: "The usual grade sits between the lowest and the highest." };
      }
    } else {
      record.nominal_grade = null;
      record.max_grade = null;
      record.is_entry = false;
    }
  }
  if (sheet.key === "roles" && id !== "" && record.fallback_role_id === id) {
    return { ok: false, message: "A role cannot carry its own tasks until it exists. Choose another, or none." };
  }
  if (sheet.key === "qualifications" && record.exists_from_stage !== null && record.exists_from_stage !== undefined && !record.speciality_of_role_id) {
    return { ok: false, message: "Only a speciality is told apart from a stage. Say which role it is a speciality of, or leave the stage empty." };
  }
  if (sheet.key === "tasks") {
    if (record.event_type_id && record.situation_id) return { ok: false, message: "A task is of one type or of one situation, not both." };
    if (Boolean(record.situation_id) !== (record.phase === "drill")) {
      return { ok: false, message: "A situation's task has the phase Drill, and no other task does." };
    }
  }
  if ((sheet.key === "units" && record.parent_id === id) || (sheet.key === "roles" && record.next_role_id === id)) {
    return { ok: false, message: sheet.key === "units" ? "A unit cannot be under itself." : "A role cannot lead to itself." };
  }

  if (id === "") {
    const { error } = await session.supabase.from(sheet.table).insert(record);
    if (error) return failed(session, "structure.save", error, explain(sheet, error));
    refresh();
    return { ok: true, message: "Added." };
  }

  const current = await session.supabase.from(sheet.table).select("*").eq("id", id).maybeSingle();
  if (current.error) return failed(session, "structure.save", current.error, `The ${sheet.one} could not be read. Try again.`);
  if (!current.data) return said(session, "structure.save", `That ${sheet.one} is no longer there.`);
  const changes: Record<string, Value> = {};
  for (const [key, value] of Object.entries(record)) {
    if (!same((current.data as Record<string, unknown>)[key], value)) changes[key] = value;
  }
  if (Object.keys(changes).length === 0) return { ok: true, message: "Nothing was changed." };

  const { data, error } = await session.supabase.from(sheet.table).update(changes).eq("id", id).select("id");
  if (error) return failed(session, "structure.save", error, explain(sheet, error));
  if (!data || data.length === 0) return said(session, "structure.save", ADMINS_ONLY);
  refresh();
  return { ok: true, message: "Saved." };
}

/** Remove a record. The database refuses while anything still hangs from it. */
export async function removeRecord(_previous: EditResult, formData: FormData): Promise<EditResult> {
  const session = await signedIn();
  if (!session) return NOT_CONNECTED;
  const sheet = sheetOf(String(formData.get("sheet") ?? ""));
  const id = String(formData.get("id") ?? "");
  if (!sheet || !UUID.test(id)) return said(session, "structure.remove", NOT_THIS_PAGE);

  const { data, error } = await session.supabase.from(sheet.table).delete().eq("id", id).select("id");
  if (error) return failed(session, "structure.remove", error, explain(sheet, error));
  if (!data || data.length === 0) return said(session, "structure.remove", ADMINS_ONLY);
  refresh();
  return { ok: true, message: "Removed." };
}

/** Set what a role or a post needs: which qualifications, and which an acting holder is let off. */
export async function saveNeeds(_previous: EditResult, formData: FormData): Promise<EditResult> {
  const session = await signedIn();
  if (!session) return NOT_CONNECTED;
  const sheet = sheetOf(String(formData.get("sheet") ?? ""));
  const id = String(formData.get("id") ?? "");
  if (!sheet?.needs || !UUID.test(id)) return said(session, "structure.needs", NOT_THIS_PAGE);
  const { table, column } = sheet.needs;

  const wanted = formData.getAll("need").filter((value): value is string => typeof value === "string" && UUID.test(value));
  const waived = new Set(formData.getAll("waived").filter((value): value is string => typeof value === "string"));

  const current = await session.supabase.from(table).select("qualification_id, waived_when_acting").eq(column, id);
  if (current.error) return failed(session, "structure.needs", current.error, "What it needs could not be read. Try again.");
  const held = new Map((current.data ?? []).map((row) => [row.qualification_id as string, row.waived_when_acting === true]));

  let changed = 0;
  for (const [qualification] of held) {
    if (wanted.includes(qualification)) continue;
    const { data, error } = await session.supabase.from(table).delete().eq(column, id).eq("qualification_id", qualification).select("qualification_id");
    if (error) return failed(session, "structure.needs", error, explain(sheet, error));
    if (!data || data.length === 0) return said(session, "structure.needs", ADMINS_ONLY);
    changed += 1;
  }
  for (const qualification of wanted) {
    const letOff = waived.has(qualification);
    if (!held.has(qualification)) {
      const { error } = await session.supabase.from(table).insert({ [column]: id, qualification_id: qualification, waived_when_acting: letOff });
      if (error) return failed(session, "structure.needs", error, explain(sheet, error));
      changed += 1;
    } else if (held.get(qualification) !== letOff) {
      const { data, error } = await session.supabase
        .from(table)
        .update({ waived_when_acting: letOff })
        .eq(column, id)
        .eq("qualification_id", qualification)
        .select("qualification_id");
      if (error) return failed(session, "structure.needs", error, explain(sheet, error));
      if (!data || data.length === 0) return said(session, "structure.needs", ADMINS_ONLY);
      changed += 1;
    }
  }
  if (changed === 0) return { ok: true, message: "Nothing was changed." };
  refresh();
  return { ok: true, message: "Saved." };
}

/**
 * Set who has a part in a standing task. Each part is given as names, a role's
 * or a speciality's, as the workbook writes them. Only what differs is sent.
 */
export async function saveParts(_previous: EditResult, formData: FormData): Promise<EditResult> {
  const session = await signedIn();
  if (!session) return NOT_CONNECTED;
  const result = await setParts(session, formData);
  const stamp = Date.now();
  if (result.ok) return { ...result, stamp };
  const values: Record<string, string> = {};
  for (const part of matrixParts) values[part.key] = String(formData.get(part.key) ?? "");
  return { ...result, values, stamp };
}

async function setParts(session: Session, formData: FormData): Promise<EditResult> {
  const sheet = sheetOf(String(formData.get("sheet") ?? ""));
  const id = String(formData.get("id") ?? "");
  if (!sheet?.parts || !UUID.test(id)) return said(session, "structure.parts", NOT_THIS_PAGE);

  const [roles, specialities, current] = await Promise.all([
    session.supabase.from("fleet_roles").select("id, name"),
    session.supabase.from("qualifications").select("id, name, speciality_of_role_id"),
    session.supabase.from("standing_task_parts").select("id, part, role_id, qualification_id").eq("task_id", id),
  ]);
  const unread = roles.error ?? specialities.error ?? current.error;
  if (unread) return failed(session, "structure.parts", unread, "The task's parts could not be read. Try again.");
  const lower = (name: string) => name.toLowerCase().replace(/\s+/g, " ").trim();
  const holder = new Map<string, { role_id: string; qualification_id: string | null }>();
  for (const row of roles.data ?? []) holder.set(lower(row.name as string), { role_id: row.id as string, qualification_id: null });
  // A speciality's name wins over a role of the same name: it is the narrower of the two.
  for (const row of (specialities.data ?? []).filter((entry) => entry.speciality_of_role_id)) holder.set(lower(row.name as string), { role_id: row.speciality_of_role_id as string, qualification_id: row.id as string });

  const key = (part: string, row: { role_id: unknown; qualification_id: unknown }) => `${part}|${row.role_id}|${row.qualification_id ?? ""}`;
  const wanted = new Map<string, { part: string; role_id: string; qualification_id: string | null }>();
  for (const part of matrixParts) {
    const raw = formData.get(part.key);
    const names = (typeof raw === "string" ? raw : "").split(";").map((name) => name.trim()).filter(Boolean);
    if (names.length === 0 && (part.key === "does" || part.key === "leads")) return { ok: false, message: `Say who is under "${part.name}". Every task has one role that does it and one that leads it.` };
    if (part.single && names.length > 1) return { ok: false, message: `"${part.name}" is one role. Put the others under Consulted or Informed.` };
    for (const name of names) {
      const found = holder.get(lower(name));
      if (!found) return { ok: false, message: `"${name}" is not a role or a speciality. Write it as its page names it.` };
      wanted.set(key(part.key, found), { part: part.key, ...found });
    }
  }

  const held = new Map((current.data ?? []).map((row) => [key(row.part as string, row), row.id as string]));
  let changed = 0;
  // What goes is taken off first, so a part that holds one role can be given another.
  for (const [line, partId] of held) {
    if (wanted.has(line)) continue;
    const { data, error } = await session.supabase.from("standing_task_parts").delete().eq("id", partId).select("id");
    if (error) return failed(session, "structure.parts", error, explain(sheet, error));
    if (!data || data.length === 0) return said(session, "structure.parts", ADMINS_ONLY);
    changed += 1;
  }
  for (const [line, part] of wanted) {
    if (held.has(line)) continue;
    const { error } = await session.supabase.from("standing_task_parts").insert({ task_id: id, ...part });
    if (error) return failed(session, "structure.parts", error, explain(sheet, error));
    changed += 1;
  }
  if (changed === 0) return { ok: true, message: "Nothing was changed." };
  refresh();
  return { ok: true, message: "Saved." };
}

const SERVICES = ["navy", "army", "marines"] as const;

/** Change what a grade usually does, and what each service calls it. */
export async function saveGrade(_previous: EditResult, formData: FormData): Promise<EditResult> {
  const session = await signedIn();
  if (!session) return NOT_CONNECTED;
  const code = String(formData.get("code") ?? "");
  if (!GRADES.includes(code)) return said(session, "ranks.save", NOT_THIS_PAGE);

  const text = (key: string) => String(formData.get(key) ?? "").replace(/\s+/g, " ").trim();
  const typical = text("typical_position");
  if (typical === "" || typical.length > 80) return { ok: false, message: "Say what the grade usually does, in under 80 characters." };
  const names = Object.fromEntries(SERVICES.map((service) => [service, text(service)])) as Record<(typeof SERVICES)[number], string>;
  for (const service of SERVICES) {
    if (names[service] === "" || names[service].length > 40) return { ok: false, message: "Give each service a rank name of under 40 characters." };
  }

  const [grade, ranks] = await Promise.all([
    session.supabase.from("grades").select("typical_position").eq("code", code).maybeSingle(),
    session.supabase.from("ranks").select("service, name").eq("grade_code", code),
  ]);
  if (grade.error || ranks.error) return failed(session, "ranks.save", (grade.error ?? ranks.error)!, "The grade could not be read. Try again.");

  let changed = 0;
  if (grade.data && grade.data.typical_position !== typical) {
    const { data, error } = await session.supabase.from("grades").update({ typical_position: typical }).eq("code", code).select("code");
    if (error) return failed(session, "ranks.save", error, explainRefusal(error, "The grade could not be saved. Try again."));
    if (!data || data.length === 0) return said(session, "ranks.save", ADMINS_ONLY);
    changed += 1;
  }
  for (const service of SERVICES) {
    const held = (ranks.data ?? []).find((rank) => rank.service === service)?.name;
    if (held === names[service]) continue;
    const { data, error } = await session.supabase
      .from("ranks")
      .update({ name: names[service] })
      .eq("grade_code", code)
      .eq("service", service)
      .select("grade_code");
    if (error) return failed(session, "ranks.save", error, explainRefusal(error, "The rank name could not be saved. Try again."));
    if (!data || data.length === 0) return said(session, "ranks.save", ADMINS_ONLY);
    changed += 1;
  }
  if (changed === 0) return { ok: true, message: "Nothing was changed." };
  refresh();
  return { ok: true, message: "Saved." };
}
