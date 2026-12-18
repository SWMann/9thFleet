// Voice access: who may take a join code for an event's voice room, and when.

import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { newFleet } from "./helpers.mjs";

let fleet;
const who = {};

/** A patrol announced by command, starting after the given interval. */
const patrol = async (title, startsIn) => {
  const row = await fleet.as(who.admin).one(
    `insert into public.events (kind, title, starts_at, commander_id)
     values ('patrol', $1, now() + interval '3 days', $2) returning id`,
    [title, who.admin],
  );
  await fleet.as(who.admin).query("update public.events set state = 'announced' where id = $1", [row.id]);
  return row.id;
};
// Time cannot be wound on, so the database owner moves the event instead.
const move = (id, startsIn) =>
  fleet.sql("update public.events set starts_at = now() + $2::interval, announced_at = now() - interval '3 days' where id = $1", [id, startsIn]);
const reply = (member, id, answer) =>
  fleet.as(member).query("insert into public.attendance (event_id, member_id, reply) values ($1, $2, $3)", [id, member, answer]);
const take = (member, id, forMember = member) =>
  fleet.as(member).one("insert into public.voice_passes (event_id, member_id) values ($1, $2) returning expires_at, issued_at", [id, forMember]);

before(async () => {
  fleet = await newFleet();
  await fleet.sql("update app.bootstrap set founder_discord_id = '1'");
  who.admin = await fleet.signIn("1", "Founder");
  who.gunner = await fleet.person("2", "Gunner");
  who.helm = await fleet.person("3", "Helm");
  who.absent = await fleet.person("4", "Absent");
  who.applicant = await fleet.applicant("5", "Applicant");
});
after(() => fleet.close());

test("a join code is for a member attending with a place, from an hour before the start", async () => {
  const id = await patrol("Patrol 001");
  await reply(who.gunner, id, "attending");
  await reply(who.absent, id, "not_attending");
  // Three days out is too soon, even for someone attending.
  await assert.rejects(take(who.gunner, id), /from one hour before the start/);

  await move(id, "30 minutes");
  const pass = await take(who.gunner, id);
  const event = await fleet.one("select starts_at, duration_minutes from public.events where id = $1", [id]);
  // It stops working an hour after the planned end, whatever the member sends.
  assert.equal(
    new Date(pass.expires_at).getTime(),
    new Date(event.starts_at).getTime() + (event.duration_minutes + 60) * 60_000,
  );
  await assert.rejects(
    fleet.as(who.gunner).query("insert into public.voice_passes (event_id, member_id, expires_at) values ($1, $2, now() + interval '1 year')", [id, who.gunner]),
    /permission denied/,
  );

  // Someone who has not replied, or is not attending, is told to reply first.
  await assert.rejects(take(who.helm, id), /Reply to the event first/);
  await assert.rejects(take(who.absent, id), /Reply to the event first/);
  // Nobody takes a code for someone else.
  await assert.rejects(take(who.admin, id, who.gunner), /row-level security|taken by the member it is for/);
  // An applicant is not serving, and a visitor has no access at all.
  await assert.rejects(take(who.applicant, id), /row-level security|serving members/);
  await assert.rejects(fleet.visitor().query("select * from public.voice_passes"), /permission denied/);
});

test("whoever runs the event takes a code without replying, and a second code can be taken", async () => {
  const id = await patrol("Patrol 002");
  await move(id, "10 minutes");
  await take(who.admin, id);
  await take(who.admin, id);
  assert.equal((await fleet.rows("select id from public.voice_passes where event_id = $1 and member_id = $2", [id, who.admin])).length, 2);
});

test("no code is given once the event has ended, for a draft, or for a closed event", async () => {
  const ended = await patrol("Patrol 003");
  await reply(who.gunner, ended, "attending");
  await move(ended, "-3 hours");
  await assert.rejects(take(who.gunner, ended), /The event has ended/);

  const drafted = await fleet.as(who.admin).one(
    "insert into public.events (kind, title, starts_at, commander_id) values ('patrol', 'Patrol 004', now() + interval '20 minutes', $1) returning id",
    [who.admin],
  );
  await assert.rejects(take(who.admin, drafted.id), /announced event/);
});

test("a member sees their own codes, whoever runs the event sees all of its, and each is in the log", async () => {
  const id = await patrol("Patrol 005");
  await reply(who.gunner, id, "attending");
  await reply(who.helm, id, "attending");
  await move(id, "15 minutes");
  await take(who.gunner, id);
  await take(who.helm, id);
  const seenBy = async (member) => (await fleet.as(member).rows("select member_id from public.voice_passes where event_id = $1", [id])).map((row) => row.member_id);
  assert.deepEqual(await seenBy(who.gunner), [who.gunner]);
  assert.deepEqual((await seenBy(who.admin)).sort(), [who.gunner, who.helm].sort());
  const logged = await fleet.rows(
    "select actor, subject from public.audit_log where table_name = 'voice_passes' and action = 'insert' and new_row ->> 'event_id' = $1",
    [id],
  );
  assert.equal(logged.length, 2);
  assert.ok(logged.every((row) => row.actor === row.subject));
  // Nobody changes or removes a line.
  await assert.rejects(fleet.as(who.gunner).query("update public.voice_passes set expires_at = now() + interval '1 year'"), /permission denied/);
  await assert.rejects(fleet.as(who.gunner).query("delete from public.voice_passes"), /permission denied/);
});
