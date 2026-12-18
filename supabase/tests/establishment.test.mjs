// The four stages, and the establishment through stage 3: every post the
// fleet has, and the check that every task has someone to do it.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { newFleet } from "./helpers.mjs";

let fleet;
let admin;

before(async () => {
  fleet = await newFleet();
  admin = fleet.as(await fleet.person("1", "Admin", { roles: ["admin"] }));
});
after(() => fleet.close());

test("there are four stages, and nothing is counted beyond the fourth", async () => {
  const beyond = await fleet.one(
    `select (select count(*)::int from public.positions where opens_at_stage > 4) as positions,
            (select count(*)::int from public.units where opens_at_stage > 4) as units,
            (select count(*)::int from public.areas where planned_stage > 4) as areas,
            (select count(*)::int from public.fleet_roles where exists_from_stage > 4) as roles`,
  );
  assert.deepEqual(beyond, { positions: 0, units: 0, areas: 0, roles: 0 });

  await assert.rejects(admin.query("update public.fleet_settings set current_stage = 5"), /current_stage_check/);
  await assert.rejects(admin.query("update public.units set opens_at_stage = 5 where name = 'Escort One'"), /opens_at_stage_check/);
  await assert.rejects(admin.query("update public.positions set opens_at_stage = 5 where title = 'Planner'"), /opens_at_stage_check/);
  await assert.rejects(admin.query("update public.fleet_roles set exists_from_stage = 5 where slug = 'analyst'"), /exists_from_stage_check/);
  await assert.rejects(admin.query("update public.event_types set opens_at_stage = 5 where key = 'landing'"), /opens_at_stage_check/);
  assert.equal(await admin.changed("update public.fleet_settings set current_stage = 4"), 1);
  await fleet.setStage(1);

  // The Army opens at stage 3 and the Marines at stage 4.
  const planned = Object.fromEntries((await fleet.rows("select slug, planned_stage from public.areas where planned_stage is not null")).map((row) => [row.slug, row.planned_stage]));
  assert.deepEqual(planned, { lift: 3, infantry: 3, "fleet-support": 3, boarding: 4, reconnaissance: 4 });
});

test("the establishment has 74 posts, opening stage by stage", async () => {
  const byStage = await fleet.rows(
    `select app.position_opens_at(p.id) as stage, count(*)::int as posts, count(*) filter (where p.kind = 'primary')::int as "primary"
     from public.positions p group by 1 order by 1`,
  );
  assert.deepEqual(byStage, [
    { stage: 1, posts: 13, primary: 11 },
    { stage: 2, posts: 27, primary: 27 },
    { stage: 3, posts: 30, primary: 23 },
    { stage: 4, posts: 4, primary: 1 },
  ]);
});

test("the bands are the framework's: Operator, Lead, Chief and department Officer", async () => {
  const band = async (slug) =>
    (
      await fleet.rows(
        `select distinct p.min_grade || ' to ' || p.max_grade as band from public.positions p
         join public.fleet_roles r on r.id = p.role_id where r.slug = $1 order by 1`,
        [slug],
      )
    ).map((row) => row.band);
  for (const operator of ["gunner", "engineer", "medic", "signaller", "pilot", "navigator", "sensor-operator", "analyst", "deck-crew", "cargo-handler", "security"]) {
    assert.deepEqual(await band(operator), ["E2 to E4"], operator);
  }
  for (const lead of ["lead-gunner", "lead-engineer", "lead-medic", "lead-signaller", "lead-deck-crew", "lead-security", "fire-controller", "air-controller", "boatswain", "quartermaster"]) {
    assert.deepEqual(await band(lead), ["E4 to E6"], lead);
  }
  // The grade scale stops at E7, so a Chief's band does too.
  for (const chief of ["chief-engineer", "coxswain"]) assert.deepEqual(await band(chief), ["E6 to E7"], chief);
  for (const officer of ["gunnery-officer", "engineering-officer", "medical-officer", "signals-officer", "officer-of-the-watch", "flight-commander"]) {
    assert.deepEqual(await band(officer), ["O1 to O3"], officer);
  }
  // The flagship's helm is a senior rating's seat, the one exception.
  assert.deepEqual(await band("helm"), ["E2 to E4", "E4 to E6"]);
  // The second in command sits one grade below the commander's band.
  assert.deepEqual(await band("fleet-executive-officer"), ["O3 to O9"]);
});

test("the reserved words: a Lead comes first in a title, and Chief is a rung of a trade", async () => {
  const names = (await fleet.rows("select slug, name from public.fleet_roles where slug = any($1) order by 1", [["chief-signaller", "fleet-medical-officer", "fleet-signals-officer", "lead-deck-crew", "lead-security"]])).map((row) => row.name);
  assert.deepEqual(names, ["Chief Signaller", "Fleet Medical Officer", "Fleet Signals Officer", "Lead Deck Crew", "Lead Security"]);
  const old = await fleet.one("select count(*)::int as n from public.fleet_roles where slug = any($1)", [["chief-of-signals", "chief-medical-officer", "chief-signals-officer", "deck-chief", "security-lead"]]);
  assert.equal(old.n, 0);
});

test("a post named for a speciality asks for it", async () => {
  const asks = await fleet.rows(
    `select regexp_replace(p.title, ' \\d+$', '') as title, q.code, count(*)::int as posts
     from public.positions p
     join public.position_qualifications pq on pq.position_id = p.id
     join public.qualifications q on q.id = pq.qualification_id and q.speciality_of_role_id = p.role_id
     group by 1, 2 order by 1`,
  );
  assert.deepEqual(asks, [
    { title: "Gunner (Remote)", code: "remote-gunner", posts: 2 },
    { title: "Gunner (Turret)", code: "turret-gunner", posts: 7 },
    { title: "Pilot (Fighter)", code: "fighter-pilot", posts: 3 },
  ]);
});

test("the Fleet Executive Officer commands the flagship until her own Commanding Officer's post opens", async () => {
  const chain = await fleet.rows(
    `select r.slug, r.exists_from_stage as stage, f.slug as carried_by from public.fleet_roles r
     left join public.fleet_roles f on f.id = r.fallback_role_id
     where r.slug in ('commanding-officer', 'executive-officer') order by 1`,
  );
  assert.deepEqual(chain, [
    { slug: "commanding-officer", stage: 3, carried_by: "fleet-executive-officer" },
    { slug: "executive-officer", stage: 3, carried_by: "commanding-officer" },
  ]);
});

// At a stage, a task's part falls to the first role up the chain of who
// carries whom that exists by then. It has a home if that role has a post
// open at the stage. The roles named are the ones the parts fell to.
const homeless = (stage) =>
  fleet.rows(
    `with recursive tasks as (
       select k.id, coalesce(k.needed_from_stage, t.opens_at_stage, 1) as stage
       from public.standing_tasks k left join public.event_types t on t.id = k.event_type_id
     ),
     walk as (
       select p.id as part, p.task_id, p.role_id as named, p.role_id as role, 0 as steps
       from public.standing_task_parts p join tasks k on k.id = p.task_id and k.stage <= $1
       union all
       select w.part, w.task_id, w.named, r.fallback_role_id, w.steps + 1
       from walk w join public.fleet_roles r on r.id = w.role
       where r.exists_from_stage > $1 and r.fallback_role_id is not null and w.steps < 20
     ),
     landed as (
       select distinct on (part) part, task_id, named, role from walk order by part, steps desc
     )
     select carrier.slug as role, count(distinct l.task_id)::int as tasks
     from landed l
     join public.fleet_roles carrier on carrier.id = l.role
     where carrier.exists_from_stage > $1
        or not exists (
          select 1 from public.positions post where post.role_id = carrier.id and app.position_opens_at(post.id) <= $1
        )
     group by 1 order by 1`,
    [stage],
  );

test("at stages 1 and 2 every part of every task has a post to do it", async () => {
  assert.deepEqual(await homeless(1), []);
  assert.deepEqual(await homeless(2), []);
});

test("at stage 3 the only parts without a post are the three staff roles that wait for the garrison week", async () => {
  assert.deepEqual(
    (await homeless(3)).map((row) => row.role),
    ["chief-instructor", "head-of-logistics", "task-force-operations-officer"],
  );
});
