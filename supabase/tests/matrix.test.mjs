// The responsibility matrix: roles with a stage and a fallback, specialities
// as qualifications on a base role, event types with what each needs,
// situations, and the standing tasks with who has a part in each. The serving
// fleet reads it and an admin keeps it.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { newFleet } from "./helpers.mjs";

let fleet;
const who = {};

const denied = (attempt) => assert.rejects(attempt, /row-level security|permission denied/);
const roleOf = (slug) => fleet.one("select * from public.fleet_roles where slug = $1", [slug]);
const qualification = async (code) => (await fleet.one("select id from public.qualifications where code = $1", [code])).id;

before(async () => {
  fleet = await newFleet();
  await fleet.sql("update app.bootstrap set founder_discord_id = '1'");
  who.admin = await fleet.signIn("1", "Founder");
  who.staff = await fleet.person("2", "Staff", { roles: ["staff"] });
  who.command = await fleet.person("3", "Command", { roles: ["command"] });
  who.member = await fleet.person("4", "Member");
  who.recruit = await fleet.person("5", "Recruit", { status: "recruit" });
  who.applicant = await fleet.applicant("6", "Applicant");
});
after(() => fleet.close());

test("the matrix's 58 roles each have an echelon, a stage and, until that stage, a role that carries them", async () => {
  const roles = await fleet.rows("select slug, exists_from_stage, fallback_role_id, rate from public.fleet_roles where echelon <> ''");
  assert.equal(roles.length, 58);
  for (const role of roles) {
    assert.ok(role.rate !== "", `${role.slug} is an officer's, a rating's or either`);
    assert.equal(role.fallback_role_id === null, role.exists_from_stage === 1, `${role.slug} has a fallback only if it opens later`);
  }
  // Every chain reaches a role that exists at launch.
  const lost = await fleet.rows(
    `with recursive chain as (
       select id as start, id, exists_from_stage, fallback_role_id, 0 as depth from public.fleet_roles where echelon <> ''
       union all
       select chain.start, r.id, r.exists_from_stage, r.fallback_role_id, chain.depth + 1
       from chain join public.fleet_roles r on r.id = chain.fallback_role_id where chain.depth < 10
     )
     select start from chain group by start having min(exists_from_stage) > 1`,
  );
  assert.deepEqual(lost, []);

  // A renamed role keeps its posts, and they take its name with their numbers.
  const helm = await roleOf("helm");
  assert.equal(helm.name, "Helm");
  assert.equal(await roleOf("helmsman"), undefined);
  assert.deepEqual(
    (await fleet.rows("select p.title from public.positions p where p.role_id = $1 order by 1", [helm.id])).map((row) => row.title),
    ["Helm", "Helm"],
  );
  assert.equal((await roleOf("lead-security")).exists_from_stage, 3);
  // Master-at-Arms is the matrix's own: the department's chief, with no posts yet.
  const chief = await roleOf("master-at-arms");
  assert.equal(chief.exists_from_stage, 4);
  assert.equal((await fleet.one("select count(*)::int as n from public.positions where role_id = $1", [chief.id])).n, 0);
  // The staff duties the matrix does not name are left as they were.
  assert.equal((await roleOf("recruiter")).echelon, "");
});

test("the chain of who carries a role's tasks cannot run in a circle", async () => {
  const admin = fleet.as(who.admin);
  const gunner = await fleet.roleId("gunner");
  await assert.rejects(admin.query("update public.fleet_roles set fallback_role_id = $1 where slug = 'gunner'", [await fleet.roleId("chief-gunner")]), /cannot run in a circle/);
  await assert.rejects(admin.query("update public.fleet_roles set fallback_role_id = id where slug = 'medic'"), /cannot run in a circle/);
  assert.equal((await fleet.one("select fallback_role_id from public.fleet_roles where id = $1", [gunner])).fallback_role_id, null);
});

test("a speciality is a qualification on its base role", async () => {
  const specialities = await fleet.as(who.member).rows(
    `select q.code, r.slug as role, q.exists_from_stage from public.qualifications q
     join public.fleet_roles r on r.id = q.speciality_of_role_id order by r.slug, q.code`,
  );
  assert.deepEqual(
    specialities.map((line) => `${line.role}: ${line.code}`),
    [
      "gunner: loader", "gunner: point-defence-gunner", "gunner: remote-gunner", "gunner: torpedo-operator", "gunner: turret-gunner",
      "medic: field-medic", "medic: sar-medic",
      "pilot: dropship-pilot", "pilot: fighter-pilot", "pilot: medevac-pilot", "pilot: scout-pilot", "pilot: strike-pilot", "pilot: transport-pilot",
    ],
  );
  // None is a role.
  assert.equal((await fleet.one("select count(*)::int as n from public.fleet_roles where slug in ('torpedo-operator', 'fighter-pilot', 'sar-medic')")).n, 0);
  // A stage is a speciality's to have.
  await assert.rejects(fleet.as(who.admin).query("update public.qualifications set exists_from_stage = 2 where code = 'induction'"), /qualifications_stage_is_a_specialitys/);
  // Command still sets what a course requires, and nothing else about it.
  await assert.rejects(
    fleet.as(who.command).query("update public.qualifications set speciality_of_role_id = null where code = 'loader'"),
    /Command sets what a course requires/,
  );
});

test("the event types carry what the matrix says of each", async () => {
  const strike = await fleet.as(who.member).one("select family, opens_at_stage, needs, minimum_force, planning, contact from public.event_types where key = 'strike'");
  assert.deepEqual(strike, { family: "Offensive", opens_at_stage: 3, needs: "A second ship", minimum_force: "Two ships with air", planning: "planned", contact: "Expected" });
  assert.equal((await fleet.one("select needs from public.event_types where key = 'patrol'")).needs, "");
  assert.equal((await fleet.one("select planning from public.event_types where key = 'search_and_rescue'")).planning, "either");
  // Six run at launch, as the Fleet Commander decided.
  const launch = await fleet.rows("select key from public.event_types where opens_at_stage = 1 and family <> '' order by sort_order");
  assert.deepEqual(launch.map((type) => type.key), ["patrol", "response", "sweep", "escort", "search_and_rescue", "training"]);
});

test("there are 16 situations and 169 tasks: a spine, a module for eight types and a drill for each situation", async () => {
  const counts = await fleet.one(
    `select (select count(*)::int from public.situations) as situations,
            (select count(*)::int from public.standing_tasks) as tasks,
            (select count(*)::int from public.standing_tasks where event_type_id is null and situation_id is null) as spine,
            (select count(distinct event_type_id)::int from public.standing_tasks) as modules,
            (select count(distinct situation_id)::int from public.standing_tasks) as drills,
            (select count(*)::int from public.standing_task_parts) as parts`,
  );
  assert.deepEqual(counts, { situations: 16, tasks: 169, spine: 64, modules: 8, drills: 16, parts: 925 });

  // Every task has one role that does it and one that leads it.
  const without = await fleet.rows(
    `select t.sort_order from public.standing_tasks t
     where (select count(*) from public.standing_task_parts p where p.task_id = t.id and p.part = 'does') <> 1
        or (select count(*) from public.standing_task_parts p where p.task_id = t.id and p.part = 'leads') <> 1`,
  );
  assert.deepEqual(without, []);
  // A type's task takes its type's stage, so it holds none of its own.
  assert.equal((await fleet.one("select count(*)::int as n from public.standing_tasks where event_type_id is not null and needed_from_stage is not null")).n, 0);
  assert.equal((await fleet.one("select count(*)::int as n from public.standing_tasks where event_type_id is null and needed_from_stage is null")).n, 0);

  // The workbook's own example: treating a casualty.
  const parts = await fleet.rows(
    `select p.part, r.slug, q.code from public.standing_task_parts p
     join public.standing_tasks t on t.id = p.task_id join public.situations s on s.id = t.situation_id
     join public.fleet_roles r on r.id = p.role_id left join public.qualifications q on q.id = p.qualification_id
     where s.slug = 'casualty' and t.task like 'Treat where they fall%' order by p.part`,
  );
  assert.deepEqual(
    parts.map((line) => `${line.part}: ${line.slug}`),
    ["does: medic", "informed: executive-officer", "leads: lead-medic", "supervises_command: lead-medic", "supervises_technical: chief-medic"],
  );
  // A part can name a speciality of its role.
  const medevac = await fleet.rows(
    `select r.slug, q.code from public.standing_task_parts p join public.fleet_roles r on r.id = p.role_id
     join public.qualifications q on q.id = p.qualification_id where p.part = 'does' and q.code = 'medevac-pilot'`,
  );
  assert.equal(medevac.length, 3);
  assert.ok(medevac.every((line) => line.slug === "pilot"));
  assert.equal((await fleet.one("select count(*)::int as n from public.standing_tasks where informed_audience = 'whole_force'")).n, 23);
});

test("the serving fleet and staff read the matrix, and nobody outside does", async () => {
  for (const table of ["situations", "standing_tasks", "standing_task_parts"]) {
    await assert.rejects(fleet.visitor().query(`select * from public.${table}`), /permission denied/, table);
    assert.deepEqual(await fleet.as(who.applicant).rows(`select id from public.${table}`), [], table);
    for (const reader of [who.recruit, who.member, who.staff, who.command, who.admin]) {
      assert.ok((await fleet.as(reader).rows(`select id from public.${table}`)).length >= 16, table);
    }
  }
  // A visitor still reads the roles, with the stage each exists from.
  assert.equal((await fleet.visitor().one("select exists_from_stage from public.fleet_roles where slug = 'navigator'")).exists_from_stage, 2);
});

test("only an admin keeps the situations, the tasks and their parts, and every change is logged", async () => {
  const gunner = await fleet.roleId("gunner");
  const medic = await fleet.roleId("medic");
  const spine = (await fleet.one("select id from public.standing_tasks where event_type_id is null and situation_id is null order by sort_order limit 1")).id;
  for (const actor of [who.member, who.staff, who.command]) {
    const outsider = fleet.as(actor);
    await denied(outsider.query("insert into public.situations (slug, name) values ('mutiny', 'Mutiny')"));
    await denied(outsider.query("insert into public.standing_tasks (phase, echelon, task) values ('underway', 'ship', 'Keep watch')"));
    await denied(outsider.query("insert into public.standing_task_parts (task_id, part, role_id) values ($1, 'consulted', $2)", [spine, gunner]));
    assert.equal(await outsider.changed("update public.standing_tasks set notes = 'Anything'"), 0);
    assert.equal(await outsider.changed("delete from public.standing_task_parts"), 0);
    assert.equal(await outsider.changed("delete from public.situations"), 0);
  }

  const admin = fleet.as(who.admin);
  const fire = await admin.one("insert into public.situations (slug, name, what_you_see, owned_by_role_id) values ('fire', 'Fire aboard', 'Smoke', $1) returning id", [gunner]);
  // A drill is a situation's, and nothing else is.
  await assert.rejects(admin.query("insert into public.standing_tasks (phase, echelon, task) values ('drill', 'ship', 'Fight the fire')"), /standing_tasks_drill_is_a_situations/);
  await assert.rejects(
    admin.query("insert into public.standing_tasks (situation_id, phase, echelon, task) values ($1, 'underway', 'ship', 'Fight the fire')", [fire.id]),
    /standing_tasks_drill_is_a_situations/,
  );
  const patrol = (await fleet.one("select id from public.event_types where key = 'patrol'")).id;
  await assert.rejects(
    admin.query("insert into public.standing_tasks (situation_id, event_type_id, phase, echelon, task) values ($1, $2, 'drill', 'ship', 'Fight the fire')", [fire.id, patrol]),
    /standing_tasks_one_home/,
  );
  const task = await admin.one("insert into public.standing_tasks (situation_id, phase, echelon, task, needed_from_stage) values ($1, 'drill', 'ship', 'Fight the fire', 1) returning id", [fire.id]);

  await admin.query("insert into public.standing_task_parts (task_id, part, role_id) values ($1, 'does', $2)", [task.id, gunner]);
  // One role does a task; several may be consulted, each once.
  await assert.rejects(admin.query("insert into public.standing_task_parts (task_id, part, role_id) values ($1, 'does', $2)", [task.id, medic]), /standing_task_parts_one_each/);
  await admin.query("insert into public.standing_task_parts (task_id, part, role_id) values ($1, 'consulted', $2)", [task.id, medic]);
  await assert.rejects(admin.query("insert into public.standing_task_parts (task_id, part, role_id) values ($1, 'consulted', $2)", [task.id, medic]), /duplicate key/);
  // A speciality is named with its own role.
  const loader = await qualification("loader");
  await assert.rejects(
    admin.query("insert into public.standing_task_parts (task_id, part, role_id, qualification_id) values ($1, 'informed', $2, $3)", [task.id, medic, loader]),
    /A part names a speciality of its own role/,
  );
  await admin.query("insert into public.standing_task_parts (task_id, part, role_id, qualification_id) values ($1, 'informed', $2, $3)", [task.id, gunner, loader]);
  await assert.rejects(admin.query("update public.standing_task_parts set task_id = $2 where task_id = $1", [task.id, spine]), /cannot be moved to another task/);
  // A speciality that tasks name keeps its role, and a role that tasks name stays.
  await assert.rejects(admin.query("update public.qualifications set speciality_of_role_id = $1 where id = $2", [medic, loader]), /Tasks name this speciality/);
  await assert.rejects(admin.query("delete from public.fleet_roles where slug = 'analyst'"), /foreign key/);

  // Removing a situation takes its drill and the drill's parts with it.
  await admin.query("delete from public.situations where id = $1", [fire.id]);
  assert.equal((await fleet.one("select count(*)::int as n from public.standing_task_parts where task_id = $1", [task.id])).n, 0);

  const logged = await fleet.rows(
    `select table_name, action from public.audit_log
     where actor = $1 and table_name in ('situations', 'standing_tasks', 'standing_task_parts') group by 1, 2 order by 1, 2`,
    [who.admin],
  );
  assert.deepEqual(
    logged.map((line) => `${line.table_name} ${line.action}`),
    ["situations delete", "situations insert", "standing_task_parts delete", "standing_task_parts insert", "standing_tasks delete", "standing_tasks insert"],
  );
});
