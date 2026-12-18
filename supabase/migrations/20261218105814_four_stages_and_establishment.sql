-- Four stages, and the establishment through stage 3
--
-- The positions and roles framework, approved on 17 December 2026, sets one
-- scale of four stages in place of the roadmap's nine: stage 1 to 16 members,
-- stage 2 to 60, stage 3 to 250 and stage 4 to 1,500. The matrix's Launch,
-- Stage 2, Stage 3 and Fleet were already those four. What the first order of
-- battle counted on the roadmap's scale is moved onto it here.
--
-- The establishment draft of 17 December is then applied: every post the
-- fleet has through stage 3, with the framework's bands. An Operator is E2 to
-- E4, a Lead E4 to E6, a Chief E6 and up, a department Officer O1 to O3, and
-- a command takes its band from the people commanded. The grade scale stops
-- at E7, so a Chief's band is E6 to E7 until E8 exists.
--
-- Decided on 18 December: the Fleet Executive Officer commands the flagship
-- until her own Commanding Officer's post opens, and so carries that role's
-- tasks until then.
--
-- Every statement that touches a record the site already had finds it by its
-- name or address and does nothing if an admin has since changed or removed it.
-- The draft's rows are held in a temporary table that goes when the migration
-- commits, so it must be run as one transaction.

-- ---------------------------------------------------------------------------
-- The scale: four stages
-- ---------------------------------------------------------------------------

-- Anything the roadmap had beyond stage 4 opens at stage 4.
update public.positions set opens_at_stage = 4 where opens_at_stage > 4;
update public.units set opens_at_stage = 4 where opens_at_stage > 4;
update public.fleet_settings set current_stage = 4 where current_stage > 4;
update public.fleet_roles set exists_from_stage = 4 where exists_from_stage > 4;
update public.qualifications set exists_from_stage = 4 where exists_from_stage > 4;
update public.event_types set opens_at_stage = 4 where opens_at_stage > 4;
update public.standing_tasks set needed_from_stage = 4 where needed_from_stage > 4;

-- The areas with no posts yet. The Army opens at stage 3 and the Marines at
-- stage 4; what supports each opens with it.
update public.areas a set planned_stage = v.stage
from (values ('lift', 3), ('infantry', 3), ('fleet-support', 3), ('boarding', 4), ('reconnaissance', 4)) as v (slug, stage)
where a.slug = v.slug and a.planned_stage is not null;
update public.areas set planned_stage = 4 where planned_stage > 4;

alter table public.fleet_settings drop constraint fleet_settings_current_stage_check,
  add constraint fleet_settings_current_stage_check check (current_stage between 1 and 4);
alter table public.units drop constraint units_opens_at_stage_check,
  add constraint units_opens_at_stage_check check (opens_at_stage between 1 and 4);
alter table public.positions drop constraint positions_opens_at_stage_check,
  add constraint positions_opens_at_stage_check check (opens_at_stage between 1 and 4);
alter table public.areas drop constraint areas_planned_stage_check,
  add constraint areas_planned_stage_check check (planned_stage between 1 and 4);
alter table public.fleet_roles drop constraint fleet_roles_exists_from_stage_check,
  add constraint fleet_roles_exists_from_stage_check check (exists_from_stage between 1 and 4);
alter table public.qualifications drop constraint qualifications_exists_from_stage_check,
  add constraint qualifications_exists_from_stage_check check (exists_from_stage between 1 and 4);
alter table public.event_types drop constraint event_types_opens_at_stage_check,
  add constraint event_types_opens_at_stage_check check (opens_at_stage between 1 and 4);
alter table public.standing_tasks drop constraint standing_tasks_needed_from_stage_check,
  add constraint standing_tasks_needed_from_stage_check check (needed_from_stage between 1 and 4);

-- ---------------------------------------------------------------------------
-- Roles: the reserved words, and who carries what
-- ---------------------------------------------------------------------------

-- "Chief" is a rung of a trade's ladder and "Lead" comes first in a title, so
-- the fleet's senior officers of a trade are Fleet officers and a section's
-- leader is a Lead. The old addresses forward on the site.
update public.fleet_roles r set slug = v.slug, name = v.name
from (values
  ('chief-medical-officer', 'fleet-medical-officer', 'Fleet Medical Officer'),
  ('chief-signals-officer', 'fleet-signals-officer', 'Fleet Signals Officer'),
  ('chief-of-signals', 'chief-signaller', 'Chief Signaller'),
  ('security-lead', 'lead-security', 'Lead Security'),
  ('deck-chief', 'lead-deck-crew', 'Lead Deck Crew')
) as v (old, slug, name)
where r.slug = v.old and not exists (select 1 from public.fleet_roles other where other.slug = v.slug or other.name = v.name);


-- A ship's own Commanding Officer and Executive Officer first have posts at
-- stage 3. Until then the Fleet Executive Officer commands the flagship, and
-- an Executive Officer's work falls to whoever commands the ship.
update public.fleet_roles r set exists_from_stage = 3, fallback_role_id = f.id
from public.fleet_roles f
where r.slug = 'commanding-officer' and f.slug = 'fleet-executive-officer';
update public.fleet_roles r set exists_from_stage = 3, fallback_role_id = f.id
from public.fleet_roles f
where r.slug = 'executive-officer' and f.slug = 'commanding-officer';

-- Rungs open from the bottom: the Chief Engineer follows the Lead Engineer.
update public.fleet_roles set exists_from_stage = 3 where slug = 'chief-engineer' and exists_from_stage = 4;
-- Training evolutions run from launch, and so do Instructors.
update public.fleet_roles set exists_from_stage = 1, fallback_role_id = null where slug = 'instructor' and exists_from_stage = 2;
-- Task force staff are secondary duties at stage 3.
update public.fleet_roles set kind = 'duty'
where slug = 'task-force-intelligence-officer' and kind = 'primary'
  and not exists (select 1 from public.positions p where p.role_id = fleet_roles.id);

-- ---------------------------------------------------------------------------
-- Units: what opens sooner
-- ---------------------------------------------------------------------------

-- A Flight opens at launch to hold the first Pilot. The flagship's flight
-- deck and security open with the rest of her at stage 2.
update public.units set opens_at_stage = 1 where name = 'A Flight' and opens_at_stage = 3;
update public.units u set opens_at_stage = 2
from public.units ship
where u.parent_id = ship.id and ship.name = 'UEES Nexus' and u.name in ('Flight Deck', 'Security') and u.opens_at_stage = 3;

-- ---------------------------------------------------------------------------
-- Posts: the establishment through stage 3
-- ---------------------------------------------------------------------------

-- The draft, post by post: its unit, its title, the title it had (empty for a
-- new post), its role, its usual grade and band (empty for a duty, whose low
-- grade is the least a member needs), whether it is an entry post, the stage
-- it opens at, its place in its unit, and a speciality it asks for.
create temporary table establishment (
  unit text, title text, was text, role text, nominal text, low text, high text,
  entry boolean, stage smallint, sort integer, speciality text
) on commit drop;
insert into establishment values
  ('Fleet Command', 'Fleet Commander', 'Fleet Commander', 'fleet-commander', 'O10', 'O4', 'O10', false, 1, 1, null),
  ('Fleet Command', 'Fleet Executive Officer', null, 'fleet-executive-officer', 'O9', 'O3', 'O9', false, 1, 2, null),

  ('Fleet Staff', 'Recruiter', 'Recruiter', 'recruiter', null, 'E4', null, false, 1, 1, null),
  ('Fleet Staff', 'Instructor', 'Instructor', 'instructor', null, null, null, false, 1, 2, null),
  ('Fleet Staff', 'Head of Personnel and Recruiting', 'Head of Personnel and Recruiting', 'head-of-personnel-and-recruiting', null, null, null, false, 3, 3, null),
  ('Fleet Staff', 'Commandant, Training School', 'Commandant, Training School', 'commandant-training-school', null, null, null, false, 3, 4, null),
  ('Fleet Staff', 'Head of Operations and Planning', 'Head of Operations and Planning', 'head-of-operations-and-planning', null, null, null, false, 3, 5, null),
  ('Fleet Staff', 'Head of Logistics and Medical', 'Head of Logistics and Medical', 'head-of-logistics-and-medical', null, null, null, false, 3, 6, null),
  ('Fleet Staff', 'Staff Clerk', 'Staff Clerk', 'staff-clerk', null, 'E3', null, false, 3, 7, null),
  ('Fleet Staff', 'Conduct Panel Member', 'Conduct Panel Member', 'conduct-panel-member', null, 'E6', null, false, 3, 8, null),
  ('Fleet Staff', 'Task Force Intelligence Officer', null, 'task-force-intelligence-officer', null, 'O1', null, false, 3, 9, null),
  ('Fleet Staff', 'Planner', 'Planner', 'planner', null, 'E5', null, false, 4, 10, null),
  ('Fleet Staff', 'Head of Systems', 'Head of Systems', 'head-of-systems', null, null, null, false, 4, 11, null),
  ('Fleet Staff', 'Developer', 'Developer', 'developer', null, null, null, false, 4, 12, null),

  ('Task Force Jericho', 'Senior Flight Commander', null, 'senior-flight-commander', 'O4', 'O3', 'O5', false, 3, 1, null),

  ('Training Ship', 'Helm', 'Helm', 'helm', 'E2', 'E2', 'E4', true, 1, 1, null),
  ('Training Ship', 'Engineer', 'Engineer', 'engineer', 'E2', 'E2', 'E4', true, 1, 2, null),
  ('Training Ship', 'Gunner 1', 'Gunner 1', 'gunner', 'E2', 'E2', 'E4', true, 1, 3, null),
  ('Training Ship', 'Gunner 2', 'Gunner 2', 'gunner', 'E2', 'E2', 'E4', true, 1, 4, null),
  ('Training Ship', 'Gunner 3', 'Gunner 3', 'gunner', 'E2', 'E2', 'E4', true, 1, 5, null),
  ('Training Ship', 'Gunner 4', 'Gunner 4', 'gunner', 'E2', 'E2', 'E4', true, 1, 6, null),
  ('Training Ship', 'Signaller', null, 'signaller', 'E2', 'E2', 'E4', true, 1, 7, null),
  ('Training Ship', 'Medic', null, 'medic', 'E2', 'E2', 'E4', true, 1, 8, null),

  ('A Flight', 'Flight Commander', null, 'flight-commander', 'O2', 'O1', 'O3', false, 2, 1, null),
  ('A Flight', 'Flight Leader', 'Flight Leader', 'flight-leader', 'O2', 'O1', 'O3', false, 3, 2, null),
  ('A Flight', 'Pilot 1', null, 'pilot', 'E2', 'E2', 'E4', true, 1, 3, null),
  ('A Flight', 'Pilot (Fighter) 2', 'Fighter Pilot 2', 'pilot', 'E2', 'E2', 'E4', true, 2, 4, 'fighter-pilot'),
  ('A Flight', 'Pilot (Fighter) 3', 'Fighter Pilot 3', 'pilot', 'E2', 'E2', 'E4', true, 2, 5, 'fighter-pilot'),
  ('A Flight', 'Pilot (Fighter) 4', 'Fighter Pilot 4', 'pilot', 'E2', 'E2', 'E4', true, 2, 6, 'fighter-pilot'),

  ('Bridge', 'Commanding Officer', 'Commanding Officer', 'commanding-officer', 'O4', 'O3', 'O5', false, 4, 1, null),
  ('Bridge', 'Executive Officer', 'Executive Officer', 'executive-officer', 'O3', 'O2', 'O4', false, 3, 2, null),
  ('Bridge', 'Officer of the Watch', 'Officer of the Watch', 'officer-of-the-watch', 'O2', 'O1', 'O3', false, 2, 3, null),
  ('Bridge', 'Signals Officer', null, 'signals-officer', 'O2', 'O1', 'O3', false, 3, 4, null),
  ('Bridge', 'Coxswain', 'Coxswain', 'coxswain', 'E6', 'E6', 'E7', false, 3, 5, null),
  -- The flagship's helm is a senior rating's seat: an exception to the Operator band.
  ('Bridge', 'Helm', 'Helm', 'helm', 'E5', 'E4', 'E6', false, 2, 6, null),
  ('Bridge', 'Navigator', 'Navigator', 'navigator', 'E2', 'E2', 'E4', true, 2, 7, null),
  ('Bridge', 'Lead Signaller', null, 'lead-signaller', 'E5', 'E4', 'E6', false, 2, 8, null),
  ('Bridge', 'Signaller', 'Signaller', 'signaller', 'E2', 'E2', 'E4', false, 2, 9, null),
  ('Bridge', 'Sensor Operator', null, 'sensor-operator', 'E2', 'E2', 'E4', true, 2, 10, null),
  ('Bridge', 'Analyst', null, 'analyst', 'E2', 'E2', 'E4', true, 2, 11, null),

  ('Gunnery', 'Gunnery Officer', null, 'gunnery-officer', 'O2', 'O1', 'O3', false, 3, 1, null),
  ('Gunnery', 'Fire Controller', null, 'fire-controller', 'E5', 'E4', 'E6', false, 3, 2, null),
  ('Gunnery', 'Lead Gunner', 'Lead Gunner', 'lead-gunner', 'E5', 'E4', 'E6', false, 2, 3, null),
  ('Gunnery', 'Gunner (Turret) 1', 'Turret Gunner 1', 'gunner', 'E2', 'E2', 'E4', true, 2, 4, 'turret-gunner'),
  ('Gunnery', 'Gunner (Turret) 2', 'Turret Gunner 2', 'gunner', 'E2', 'E2', 'E4', true, 2, 5, 'turret-gunner'),
  ('Gunnery', 'Gunner (Turret) 3', 'Turret Gunner 3', 'gunner', 'E2', 'E2', 'E4', true, 2, 6, 'turret-gunner'),
  ('Gunnery', 'Gunner (Turret) 4', 'Turret Gunner 4', 'gunner', 'E2', 'E2', 'E4', true, 2, 7, 'turret-gunner'),
  ('Gunnery', 'Gunner (Turret) 5', 'Turret Gunner 5', 'gunner', 'E2', 'E2', 'E4', true, 2, 8, 'turret-gunner'),
  ('Gunnery', 'Gunner (Turret) 6', 'Turret Gunner 6', 'gunner', 'E2', 'E2', 'E4', true, 2, 9, 'turret-gunner'),
  ('Gunnery', 'Gunner (Turret) 7', 'Turret Gunner 7', 'gunner', 'E2', 'E2', 'E4', true, 2, 10, 'turret-gunner'),
  ('Gunnery', 'Gunner (Remote) 1', 'Remote Weapons Operator 1', 'gunner', 'E2', 'E2', 'E4', true, 3, 11, 'remote-gunner'),
  ('Gunnery', 'Gunner (Remote) 2', 'Remote Weapons Operator 2', 'gunner', 'E2', 'E2', 'E4', true, 3, 12, 'remote-gunner'),

  ('Engineering', 'Engineering Officer', null, 'engineering-officer', 'O2', 'O1', 'O3', false, 3, 1, null),
  ('Engineering', 'Chief Engineer', 'Chief Engineer', 'chief-engineer', 'E6', 'E6', 'E7', false, 3, 2, null),
  ('Engineering', 'Lead Engineer', 'Lead Engineer', 'lead-engineer', 'E5', 'E4', 'E6', false, 2, 3, null),
  ('Engineering', 'Engineer 1', 'Engineer 1', 'engineer', 'E2', 'E2', 'E4', true, 2, 4, null),
  ('Engineering', 'Engineer 2', 'Engineer 2', 'engineer', 'E2', 'E2', 'E4', true, 3, 5, null),

  ('Medical', 'Medical Officer', null, 'medical-officer', 'O2', 'O1', 'O3', false, 3, 1, null),
  ('Medical', 'Lead Medic', null, 'lead-medic', 'E5', 'E4', 'E6', false, 2, 2, null),
  ('Medical', 'Medic', 'Medic', 'medic', 'E2', 'E2', 'E4', false, 2, 3, null),

  ('Flight Deck', 'Lead Deck Crew', 'Deck Chief', 'lead-deck-crew', 'E5', 'E4', 'E6', false, 3, 1, null),
  ('Flight Deck', 'Air Controller', null, 'air-controller', 'E5', 'E4', 'E6', false, 3, 2, null),
  ('Flight Deck', 'Boatswain', null, 'boatswain', 'E5', 'E4', 'E6', false, 3, 3, null),
  ('Flight Deck', 'Quartermaster', null, 'quartermaster', 'E5', 'E4', 'E6', false, 3, 4, null),
  ('Flight Deck', 'Deck Crew', 'Deck Crew', 'deck-crew', 'E2', 'E2', 'E4', true, 2, 5, null),
  ('Flight Deck', 'Cargo Handler', null, 'cargo-handler', 'E2', 'E2', 'E4', true, 2, 6, null),

  ('Security', 'Lead Security', 'Security Lead', 'lead-security', 'E5', 'E4', 'E6', false, 3, 1, null),
  ('Security', 'Security 1', null, 'security', 'E2', 'E2', 'E4', true, 2, 2, null),
  ('Security', 'Security 2', null, 'security', 'E2', 'E2', 'E4', true, 2, 3, null),

  ('Escort One', 'Commanding Officer', 'Commanding Officer', 'commanding-officer', 'O2', 'O1', 'O3', false, 3, 1, null),
  ('Escort One', 'Engineer', 'Engineer', 'engineer', 'E2', 'E2', 'E4', false, 3, 2, null),
  ('Escort One', 'Gunner 1', 'Gunner 1', 'gunner', 'E2', 'E2', 'E4', true, 3, 3, null),
  ('Escort One', 'Gunner 2', 'Gunner 2', 'gunner', 'E2', 'E2', 'E4', true, 3, 4, null),
  ('Escort One', 'Gunner 3', 'Gunner 3', 'gunner', 'E2', 'E2', 'E4', true, 3, 5, null);

-- The posts the site had. A post keeps its holder, its history and whether it
-- is an entry post; it takes the draft's title, band, stage and place. One
-- whose title is taken in its unit already is left as it is.
update public.positions p
set title = e.title, nominal_grade = e.nominal, min_grade = e.low, max_grade = e.high,
    opens_at_stage = e.stage, sort_order = e.sort + 100
from establishment e
join public.units u on u.name = e.unit
where e.was is not null and p.unit_id = u.id and p.title = e.was
  and (e.title = e.was or not exists (select 1 from public.positions other where other.unit_id = u.id and other.title = e.title));
update public.positions p set sort_order = p.sort_order - 100
from establishment e
join public.units u on u.name = e.unit
where p.unit_id = u.id and p.title = e.title and p.sort_order > 100;

-- The new posts.
insert into public.positions (unit_id, title, kind, nominal_grade, min_grade, max_grade, is_entry, opens_at_stage, sort_order, role_id, is_leader)
select u.id, e.title, r.kind, e.nominal, e.low, e.high, e.entry, e.stage, e.sort, r.id,
  -- An officer or a senior rating leads, as the first order of battle had it.
  coalesce(g.band = 'officer' or (g.band = 'nco' and g.sort_order >= 6), false)
from establishment e
join public.units u on u.name = e.unit
join public.fleet_roles r on r.slug = e.role
left join public.grades g on g.code = e.nominal
where e.was is null
  and not exists (select 1 from public.positions p where p.unit_id = u.id and p.title = e.title);

-- A Flight is commanded by its Flight Commander once that post opens.
update public.units u set commander_position_id = p.id
from public.positions p
where u.name = 'A Flight' and p.unit_id = u.id and p.title = 'Flight Commander';

-- What the new posts ask for. An entry post needs the recruit route finished.
insert into public.position_qualifications (position_id, qualification_id)
select p.id, q.id
from establishment e
join public.units u on u.name = e.unit
join public.positions p on p.unit_id = u.id and p.title = e.title
cross join public.qualifications q
where e.was is null and e.entry and q.code in ('radio-user', 'navy-crew')
on conflict do nothing;

-- An officer's post needs a commission, which an acting holder is let off.
insert into public.position_qualifications (position_id, qualification_id, waived_when_acting)
select p.id, q.id, true
from establishment e
join public.units u on u.name = e.unit
join public.positions p on p.unit_id = u.id and p.title = e.title
join public.grades g on g.code = e.nominal and g.band = 'officer'
cross join public.qualifications q
where e.was is null and q.code = 'commission'
on conflict do nothing;

-- A post named for a speciality asks for it.
insert into public.position_qualifications (position_id, qualification_id)
select p.id, q.id
from establishment e
join public.units u on u.name = e.unit
join public.positions p on p.unit_id = u.id and p.title = e.title
join public.qualifications q on q.code = e.speciality
on conflict do nothing;

-- Every Signaller post needs Net controller, the new one on the bridge included.
insert into public.position_qualifications (position_id, qualification_id)
select p.id, q.id
from public.positions p
join public.fleet_roles r on r.id = p.role_id
cross join public.qualifications q
where r.slug = 'signaller' and q.code = 'net-controller'
on conflict do nothing;
