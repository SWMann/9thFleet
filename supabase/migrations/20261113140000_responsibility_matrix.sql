-- The responsibility matrix, on the site
--
-- The Fleet Commander's workbook says, task by task, who does each thing on
-- an operation night, who supervises it, who leads it and who is consulted
-- and told. Its posts become the fleet's roles, its operation types the
-- site's event types, and its situations and tasks are new records an admin
-- keeps under Structure.
--
--   Roles. Each gains the echelon it sits at, whether it is an officer's or a
--   rating's, the stage it exists from, and the role that carries its tasks
--   until then. Roles the site already had are renamed to the matrix's names
--   and keep their posts; the rest are added.
--   Specialities. A Torpedo Operator is a Gunner with particular kit, so a
--   speciality is a qualification that names its base role, not a role.
--   Areas. The matrix's twelve categories are the areas of work.
--   Event types. Each gains its family, aim, the stage it opens at, what it
--   needs and its minimum and typical force.
--   Situations. What can land on any operation, who calls it and who owns it.
--   Standing tasks. The spine every operation shares, a module for each type
--   and a drill for each situation, each with its parts: does, supervises
--   (command and technical), leads, consulted, informed.
--
-- The stages are the fleet's own: the matrix's Launch, Stage 2, Stage 3 and
-- Fleet are stages 1, 2, 3 and 4 and above.
--
-- The serving fleet reads situations and tasks. A visitor does not.
--
-- Every statement that touches a record the site already had finds it by its
-- address and does nothing if an admin has since changed or removed it.
--
-- The workbook's rows are held in temporary tables that go when the migration
-- commits, so it must be run as one transaction, as the tool that applies
-- migrations runs it.

-- ---------------------------------------------------------------------------
-- Areas: the matrix's twelve categories
-- ---------------------------------------------------------------------------

update public.areas a set slug = v.slug, name = v.name, about = case when a.about = v.was then v.about else a.about end
from (values
  ('command', 'naval-command', 'Naval Command',
   'The commanders and their deputies, from the Fleet Commander to the commanding officer of a ship.',
   'The commanders and their deputies, from the Fleet Commander to the commanding officer of a ship.'),
  ('signals', 'signaller', 'Signaller',
   'The Signaller is the control station of the command net and keeps its log.',
   'The signallers who control the nets and keep their logs. A cross-branch trade: its people sit in the chain of the unit they serve.'),
  ('helm', 'support', 'Support',
   'The flagship''s helm is an enlisted Helmsman. The Navigator is the backup helm and also works sensors and route planning.',
   'The watch on the bridge and the hands who keep a ship working: helm, navigation, sensors, the Officer of the Watch, the Coxswain and the Boatswain''s cargo handlers.'),
  ('ship-security', 'security', 'Security',
   'The flagship''s Master-at-Arms. From stage 5 the Marines post a ship security detachment aboard.',
   'A ship''s security section, which repels boarders and boards under the Navy until the Marines open. From stage 5 the Marines post a ship security detachment aboard.'),
  ('fighters', 'pilot', 'Pilot',
   'The pilots of the air wing. A full flight is 12 aircraft in three sections of four, and the flight lead flies as one of them.',
   'The pilots of the air wing and those who lead them. A full flight is 12 aircraft in three sections of four, and the Flight Leader flies as one of them.'),
  ('staff-duties', 'staff', 'Staff',
   'Part-time staff jobs held as well as a post, such as recruiter, instructor and planner. A duty carries no rank.',
   'Part-time staff jobs held as well as a post, such as recruiter, instructor and planner. A duty carries no rank.')
) as v (old, slug, name, was, about)
where a.slug = v.old and not exists (select 1 from public.areas other where other.slug = v.slug);

update public.areas set name = 'Flight Deck' where slug = 'flight-deck' and name = 'Flight deck';
update public.areas set about = 'The gunners at a ship''s turrets and remote weapons stations, in sections under a Lead Gunner.'
where slug = 'gunnery' and about = 'The gunners at a ship''s turrets and remote weapons stations, led on the flagship by the Gunnery Chief.';
update public.areas set about = 'The Deck Chief and the deck crew of the flagship.'
where slug = 'flight-deck' and about = 'The Flight Deck Chief and the deck hands of the flagship.';
update public.areas set about = 'A ship''s medics. A cross-branch trade: its people sit in the chain of the unit they serve.'
where slug = 'medical' and about = 'The flagship''s Medic. The medical chain is set out in a later volume of the manual.';

insert into public.areas (slug, name, domain, picture, about, reading, sort_order)
select v.slug, v.name, v.domain, v.picture, v.about, '{}'::text[], v.sort
from (values
  ('naval-command', 'Naval Command', 'command', 'areaCommand', 'The commanders and their deputies, from the Fleet Commander to the commanding officer of a ship.', 1),
  ('signaller', 'Signaller', 'command', 'areaSignals', 'The signallers who control the nets and keep their logs. A cross-branch trade: its people sit in the chain of the unit they serve.', 2),
  ('support', 'Support', 'ship', 'areaHelm', 'The watch on the bridge and the hands who keep a ship working: helm, navigation, sensors, the Officer of the Watch, the Coxswain and the Boatswain''s cargo handlers.', 3),
  ('gunnery', 'Gunnery', 'ship', 'areaGunnery', 'The gunners at a ship''s turrets and remote weapons stations, in sections under a Lead Gunner.', 4),
  ('engineering', 'Engineering', 'ship', 'areaEngineering', 'A ship''s engineers.', 5),
  ('medical', 'Medical', 'ship', 'areaMedical', 'A ship''s medics. A cross-branch trade: its people sit in the chain of the unit they serve.', 6),
  ('flight-deck', 'Flight Deck', 'ship', 'areaDeck', 'The Deck Chief and the deck crew of the flagship.', 7),
  ('security', 'Security', 'ship', 'areaSecurity', 'A ship''s security section, which repels boarders and boards under the Navy until the Marines open.', 8),
  ('pilot', 'Pilot', 'flight', 'areaFighters', 'The pilots of the air wing and those who lead them.', 9),
  ('staff', 'Staff', 'staff', 'areaStaff', 'Part-time staff jobs held as well as a post, such as recruiter, instructor and planner. A duty carries no rank.', 15),
  ('intelligence', 'Intelligence', 'staff', 'areaRecon', 'The intelligence officers and analysts who keep the hostile list and the picture of each operation. A cross-branch trade.', 16),
  ('logistics', 'Logistics', 'support', 'areaSupport', 'The bank, stores and resupply. A cross-branch trade: its people sit in the chain of the unit they serve.', 17)
) as v (slug, name, domain, picture, about, sort)
where not exists (select 1 from public.areas a where a.slug = v.slug or a.name = v.name);

-- ---------------------------------------------------------------------------
-- Roles: where each sits, when it exists and who carries it until then
-- ---------------------------------------------------------------------------

alter table public.fleet_roles
  -- Where the role sits: the fleet, a task force, an air group, a ship, a section, or one person.
  add column echelon text not null default '' check (echelon in ('', 'fleet', 'task_force', 'air_group', 'ship', 'section', 'individual')),
  -- Whether an officer or a rating holds it.
  add column rate text not null default '' check (rate in ('', 'officer', 'rating', 'either')),
  -- The stage the role first appears on the order of battle.
  add column exists_from_stage smallint not null default 1 check (exists_from_stage between 1 and 9),
  -- The role that carries its tasks until then.
  add column fallback_role_id uuid references public.fleet_roles (id) on delete set null,
  add constraint fleet_roles_not_own_fallback check (fallback_role_id <> id);
create index fleet_roles_fallback_idx on public.fleet_roles (fallback_role_id) where fallback_role_id is not null;

-- The roles the site had, by the matrix's names. A renamed role keeps its
-- posts, its page and where it leads.
update public.fleet_roles r set slug = v.slug, name = v.name, summary = case when r.summary = v.was then v.summary else r.summary end
from (values
  ('helmsman', 'helm', 'Helm',
   'At the helm of a ship. On the flagship the Helmsman is enlisted, and is backed up by the Navigator.',
   'At the helm of a ship. On the flagship the Helm is a rating, and is backed up by the Navigator.'),
  ('tactical-officer', 'officer-of-the-watch', 'Officer of the Watch',
   'Second on the flagship''s succession list. Answers to the Executive Officer.',
   'Has the watch on the bridge. Second on the flagship''s succession list, and answers to the Executive Officer.'),
  ('chief-of-the-boat', 'coxswain', 'Coxswain',
   'The commanding officer''s senior enlisted adviser, and third on the flagship''s succession list.',
   'The ship''s senior rating and the commanding officer''s adviser on her people. Third on the flagship''s succession list.'),
  ('gunnery-chief', 'lead-gunner', 'Lead Gunner', 'Leads the flagship''s gunners.', 'Leads a section of gunners.'),
  ('senior-engineer', 'lead-engineer', 'Lead Engineer', '', ''),
  ('flight-deck-chief', 'deck-chief', 'Deck Chief', 'Leads the flagship''s flight deck.', 'Leads the flight deck''s crew.'),
  ('deck-hand', 'deck-crew', 'Deck Crew', '', ''),
  ('master-at-arms', 'security-lead', 'Security Lead',
   'Ship security on the flagship. From stage 5 the Marines post a security detachment aboard.',
   'Leads a ship''s security section. From stage 5 the Marines post a security detachment aboard.'),
  ('flight-lead', 'flight-leader', 'Flight Leader', 'Leads a flight, and flies as one of its aircraft.', 'Leads a flight, and flies as one of its aircraft.'),
  ('fighter-pilot', 'pilot', 'Pilot',
   'A line pilot of the air wing. Senior pilots lead sections of four.',
   'A line pilot of the air wing. Senior pilots lead sections of four. What a pilot flies is a speciality, held as a qualification.')
) as v (old, slug, name, was, summary)
where r.slug = v.old and not exists (select 1 from public.fleet_roles other where other.slug = v.slug or other.name = v.name);

-- Their posts take the new names, numbers kept: Deck Hand 2 is Deck Crew 2.
-- A Fighter Pilot stays one by title: the post says what its holder flies.
update public.positions p set title = v.title || coalesce(substring(p.title from ' \d+$'), '')
from (values
  ('Helmsman', 'Helm', 'helm'),
  ('Tactical Officer', 'Officer of the Watch', 'officer-of-the-watch'),
  ('Chief of the Boat', 'Coxswain', 'coxswain'),
  ('Gunnery Chief', 'Lead Gunner', 'lead-gunner'),
  ('Senior Engineer', 'Lead Engineer', 'lead-engineer'),
  ('Flight Deck Chief', 'Deck Chief', 'deck-chief'),
  ('Deck Hand', 'Deck Crew', 'deck-crew'),
  ('Master-at-Arms', 'Security Lead', 'security-lead'),
  ('Flight Lead', 'Flight Leader', 'flight-leader')
) as v (old, title, role)
join public.fleet_roles r on r.slug = v.role
where p.role_id = r.id and regexp_replace(p.title, ' \d+$', '') = v.old
  and not exists (
    select 1 from public.positions other
    where other.unit_id = p.unit_id and other.title = v.title || coalesce(substring(p.title from ' \d+$'), '')
  );

-- The matrix's roles: slug, name, area, kind, echelon, rate, the stage each
-- exists from, who carries it until then, and its place in the list.
create temporary table matrix_roles (slug text, name text, area text, kind text, echelon text, rate text, stage smallint, fallback text, sort integer) on commit drop;
insert into matrix_roles values
  ('fleet-commander', 'Fleet Commander', 'naval-command', 'primary', 'fleet', 'officer', 1, null, 1),
  ('fleet-executive-officer', 'Fleet Executive Officer', 'naval-command', 'primary', 'fleet', 'officer', 1, null, 2),
  ('fleet-operations-officer', 'Fleet Operations Officer', 'staff', 'duty', 'fleet', 'officer', 4, 'fleet-executive-officer', 3),
  ('fleet-intelligence-officer', 'Fleet Intelligence Officer', 'intelligence', 'primary', 'fleet', 'officer', 4, 'task-force-intelligence-officer', 4),
  ('chief-signals-officer', 'Chief Signals Officer', 'signaller', 'primary', 'fleet', 'officer', 4, 'senior-signals-officer', 5),
  ('chief-medical-officer', 'Chief Medical Officer', 'medical', 'primary', 'fleet', 'officer', 4, 'senior-medical-officer', 6),
  ('head-of-logistics', 'Head of Logistics', 'logistics', 'primary', 'fleet', 'officer', 3, 'fleet-executive-officer', 7),
  ('fleet-duty-officer', 'Fleet Duty Officer', 'naval-command', 'duty', 'fleet', 'officer', 4, 'fleet-executive-officer', 8),
  ('chief-instructor', 'Chief Instructor', 'staff', 'duty', 'fleet', 'officer', 3, 'instructor', 9),
  ('task-force-commander', 'Task Force Commander', 'naval-command', 'primary', 'task_force', 'officer', 4, 'fleet-commander', 10),
  ('task-force-executive-officer', 'Task Force Executive Officer', 'naval-command', 'primary', 'task_force', 'officer', 4, 'fleet-executive-officer', 11),
  ('task-force-operations-officer', 'Task Force Operations Officer', 'staff', 'duty', 'task_force', 'officer', 3, 'fleet-executive-officer', 12),
  ('task-force-intelligence-officer', 'Task Force Intelligence Officer', 'intelligence', 'primary', 'task_force', 'officer', 3, 'fleet-executive-officer', 13),
  ('senior-signals-officer', 'Senior Signals Officer', 'signaller', 'primary', 'task_force', 'officer', 4, 'signals-officer', 14),
  ('senior-medical-officer', 'Senior Medical Officer', 'medical', 'primary', 'task_force', 'officer', 4, 'medical-officer', 15),
  ('task-force-logistics-officer', 'Task Force Logistics Officer', 'logistics', 'primary', 'task_force', 'officer', 4, 'head-of-logistics', 16),
  ('senior-flight-commander', 'Senior Flight Commander', 'pilot', 'primary', 'task_force', 'officer', 3, 'flight-commander', 17),
  ('escort-commander', 'Escort Commander', 'naval-command', 'primary', 'task_force', 'officer', 4, 'task-force-commander', 18),
  ('commanding-officer', 'Commanding Officer', 'naval-command', 'primary', 'ship', 'officer', 1, null, 19),
  ('executive-officer', 'Executive Officer', 'naval-command', 'primary', 'ship', 'officer', 1, null, 20),
  ('helm', 'Helm', 'support', 'primary', 'ship', 'rating', 1, null, 21),
  ('navigator', 'Navigator', 'support', 'primary', 'ship', 'rating', 2, 'helm', 22),
  ('sensor-operator', 'Sensor Operator', 'support', 'primary', 'ship', 'rating', 2, 'executive-officer', 23),
  ('quartermaster', 'Quartermaster', 'logistics', 'primary', 'ship', 'rating', 3, 'lead-engineer', 24),
  ('gunnery-officer', 'Gunnery Officer', 'gunnery', 'primary', 'ship', 'officer', 3, 'lead-gunner', 25),
  ('chief-gunner', 'Chief Gunner', 'gunnery', 'primary', 'ship', 'rating', 4, 'gunnery-officer', 26),
  ('lead-gunner', 'Lead Gunner', 'gunnery', 'primary', 'section', 'rating', 2, 'gunner', 27),
  ('gunner', 'Gunner', 'gunnery', 'primary', 'individual', 'rating', 1, null, 28),
  ('engineering-officer', 'Engineering Officer', 'engineering', 'primary', 'ship', 'officer', 3, 'lead-engineer', 29),
  ('lead-engineer', 'Lead Engineer', 'engineering', 'primary', 'section', 'rating', 2, 'engineer', 30),
  ('engineer', 'Engineer', 'engineering', 'primary', 'individual', 'rating', 1, null, 31),
  ('flight-deck-officer', 'Flight Deck Officer', 'flight-deck', 'primary', 'ship', 'officer', 4, 'deck-chief', 32),
  ('deck-chief', 'Deck Chief', 'flight-deck', 'primary', 'section', 'rating', 3, 'deck-crew', 33),
  ('deck-crew', 'Deck Crew', 'flight-deck', 'primary', 'individual', 'rating', 2, 'engineer', 34),
  ('flight-commander', 'Flight Commander', 'pilot', 'primary', 'air_group', 'officer', 2, 'commanding-officer', 35),
  ('flight-leader', 'Flight Leader', 'pilot', 'primary', 'section', 'officer', 3, 'flight-commander', 36),
  ('pilot', 'Pilot', 'pilot', 'primary', 'individual', 'rating', 1, null, 37),
  ('security-officer', 'Security Officer', 'security', 'primary', 'ship', 'officer', 4, 'security-lead', 38),
  ('security-lead', 'Security Lead', 'security', 'primary', 'section', 'rating', 3, 'security', 39),
  ('security', 'Security', 'security', 'primary', 'individual', 'rating', 2, 'gunner', 40),
  ('medical-officer', 'Medical Officer', 'medical', 'primary', 'ship', 'officer', 3, 'lead-medic', 41),
  ('chief-medic', 'Chief Medic', 'medical', 'primary', 'ship', 'rating', 4, 'medical-officer', 42),
  ('lead-medic', 'Lead Medic', 'medical', 'primary', 'section', 'rating', 2, 'medic', 43),
  ('medic', 'Medic', 'medical', 'primary', 'individual', 'rating', 1, null, 44),
  ('signals-officer', 'Signals Officer', 'signaller', 'primary', 'ship', 'officer', 3, 'executive-officer', 45),
  ('chief-of-signals', 'Chief of Signals', 'signaller', 'primary', 'ship', 'rating', 4, 'signals-officer', 46),
  ('lead-signaller', 'Lead Signaller', 'signaller', 'primary', 'section', 'rating', 2, 'signaller', 47),
  ('signaller', 'Signaller', 'signaller', 'primary', 'individual', 'rating', 1, null, 48),
  ('instructor', 'Instructor', 'staff', 'duty', 'individual', 'either', 2, 'fleet-commander', 49),
  ('officer-of-the-watch', 'Officer of the Watch', 'support', 'primary', 'ship', 'officer', 2, 'executive-officer', 50),
  ('coxswain', 'Coxswain', 'support', 'primary', 'ship', 'rating', 3, 'executive-officer', 51),
  ('boatswain', 'Boatswain', 'support', 'primary', 'section', 'rating', 3, 'cargo-handler', 52),
  ('cargo-handler', 'Cargo Handler', 'support', 'primary', 'individual', 'rating', 2, 'engineer', 53),
  ('fire-controller', 'Fire Controller', 'gunnery', 'primary', 'section', 'rating', 3, 'lead-gunner', 54),
  ('chief-engineer', 'Chief Engineer', 'engineering', 'primary', 'ship', 'rating', 4, 'engineering-officer', 55),
  ('air-controller', 'Air Controller', 'flight-deck', 'primary', 'ship', 'either', 3, 'sensor-operator', 56),
  ('master-at-arms', 'Master-at-Arms', 'security', 'primary', 'ship', 'rating', 4, 'security-lead', 57),
  ('analyst', 'Analyst', 'intelligence', 'primary', 'individual', 'rating', 2, 'task-force-intelligence-officer', 58);

insert into public.fleet_roles (slug, name, area_id, kind, sort_order)
select m.slug, m.name, a.id, m.kind::public.post_kind, m.sort
from matrix_roles m
join public.areas a on a.slug = m.area
where not exists (select 1 from public.fleet_roles r where r.slug = m.slug or r.name = m.name);

update public.fleet_roles r
set area_id = a.id, echelon = m.echelon, rate = m.rate, exists_from_stage = m.stage, sort_order = m.sort, fallback_role_id = f.id
from matrix_roles m
join public.areas a on a.slug = m.area
left join public.fleet_roles f on f.slug = m.fallback
where r.slug = m.slug;

-- The staff duties the matrix does not name follow its roles in the list.
update public.fleet_roles r set sort_order = r.sort_order + 100
where r.kind = 'duty' and not exists (select 1 from matrix_roles m where m.slug = r.slug);

-- A role cannot change kind under its posts, its steps cannot run in a
-- circle, and neither can the chain of who carries its tasks.
create or replace function app.check_fleet_role() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  step uuid := new.next_role_id;
  steps integer := 0;
begin
  if tg_op = 'UPDATE' and new.kind is distinct from old.kind
     and exists (select 1 from public.positions where role_id = new.id) then
    raise exception 'This role has positions. Move them to another role before changing its kind.'
      using errcode = '23514';
  end if;

  while step is not null and steps < 50 loop
    if step = new.id then
      raise exception 'A role cannot lead back to itself.' using errcode = '23514';
    end if;
    select next_role_id into step from public.fleet_roles where id = step;
    steps := steps + 1;
  end loop;

  step := new.fallback_role_id;
  steps := 0;
  while step is not null and steps < 50 loop
    if step = new.id then
      raise exception 'The roles that carry one another''s tasks cannot run in a circle.' using errcode = '23514';
    end if;
    select fallback_role_id into step from public.fleet_roles where id = step;
    steps := steps + 1;
  end loop;
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Specialities: qualifications on a base role
-- ---------------------------------------------------------------------------

alter table public.qualifications
  -- For a speciality: the role it is a speciality of. A Torpedo Operator is a Gunner who holds it.
  add column speciality_of_role_id uuid references public.fleet_roles (id) on delete restrict,
  -- The stage the speciality is first told apart. Until then its tasks are the base role's.
  add column exists_from_stage smallint check (exists_from_stage between 1 and 9),
  add constraint qualifications_stage_is_a_specialitys check (exists_from_stage is null or speciality_of_role_id is not null);
create index qualifications_speciality_idx on public.qualifications (speciality_of_role_id) where speciality_of_role_id is not null;

insert into public.qualifications (code, name, description, speciality_of_role_id, exists_from_stage)
select v.code, v.name, v.description, r.id, v.stage
from (values
  ('turret-gunner', 'Turret Gunner', 'gunner', 2, 'A speciality of the Gunner role, held as a qualification by those who do it.'),
  ('remote-gunner', 'Remote Gunner', 'gunner', 2, 'A speciality of the Gunner role, held as a qualification by those who do it.'),
  ('point-defence-gunner', 'Point-Defence Gunner', 'gunner', 2, 'A speciality of the Gunner role, held as a qualification by those who do it.'),
  ('torpedo-operator', 'Torpedo Operator', 'gunner', 2, 'A speciality of the Gunner role, held as a qualification by those who do it.'),
  ('loader', 'Loader', 'gunner', 2, 'A speciality of the Gunner role, held as a qualification by those who do it.'),
  ('fighter-pilot', 'Fighter Pilot', 'pilot', 2, 'A speciality of the Pilot role, held as a qualification by those who do it.'),
  ('strike-pilot', 'Strike Pilot', 'pilot', 3, 'A speciality of the Pilot role, held as a qualification by those who do it.'),
  ('scout-pilot', 'Scout Pilot', 'pilot', 2, 'A speciality of the Pilot role, held as a qualification by those who do it.'),
  ('dropship-pilot', 'Dropship Pilot', 'pilot', 3, 'A speciality of the Pilot role, held as a qualification by those who do it.'),
  ('medevac-pilot', 'Medevac Pilot', 'pilot', 2, 'A speciality of the Pilot role, held as a qualification by those who do it.'),
  ('transport-pilot', 'Transport Pilot', 'pilot', 2, 'A speciality of the Pilot role, held as a qualification by those who do it.'),
  ('field-medic', 'Field Medic', 'medic', 2, 'A speciality of the Medic role, held as a qualification by those who do it.'),
  ('sar-medic', 'SAR Medic', 'medic', 2, 'A speciality of the Medic role, held as a qualification by those who do it.')
) as v (code, name, role, stage, description)
join public.fleet_roles r on r.slug = v.role
where not exists (select 1 from public.qualifications q where q.code = v.code);

-- ---------------------------------------------------------------------------
-- Event types: what each is for, when it opens and what it needs
-- ---------------------------------------------------------------------------

alter table public.event_types
  -- Presence and response, Offensive, Protective or Enabling.
  add column family text not null default '' check (char_length(family) <= 40),
  add column aim text not null default '' check (char_length(aim) <= 200),
  -- The stage the type first runs. Every task of its module takes it.
  add column opens_at_stage smallint not null default 1 check (opens_at_stage between 1 and 9),
  -- What must be there before one can run: a second ship, a medic. Empty for nothing.
  add column needs text not null default '' check (char_length(needs) <= 120),
  -- The least it can sail with, and what it is planned around.
  add column minimum_force text not null default '' check (char_length(minimum_force) <= 120),
  add column typical_force text not null default '' check (char_length(typical_force) <= 120),
  add column planning text not null default 'planned' check (planning in ('planned', 'reactive', 'either')),
  add column contact text not null default '' check (char_length(contact) <= 40),
  add column notes text not null default '' check (char_length(notes) <= 300);

create temporary table matrix_types (key text, name text, family text, aim text, stage smallint, needs text, minimum_force text, typical_force text, planning text, contact text, notes text, sort integer) on commit drop;
insert into matrix_types values
  ('patrol', 'Patrol', 'Presence and response', 'Fly a route through known piracy spots and respond to what is found', 1, '', 'One flight or one ship', 'One ship and her air group', 'planned', 'Possible', 'Variants: area, trade lane, picket on a jump point or station', 1),
  ('response', 'Quick reaction', 'Presence and response', 'Sortie to a piracy report marked happening now', 1, 'Someone declared at readiness', 'One flight', 'One ship or a flight', 'reactive', 'Likely', 'Launched by whoever is on; the report line feeds it', 2),
  ('sweep', 'Sweep', 'Offensive', 'Clear a site or region of a known hostile presence', 1, 'An intelligence picture', 'One ship with air', 'A task force', 'planned', 'Expected', 'Often the first night of an initiative', 3),
  ('escort', 'Escort', 'Protective', 'Take a convoy or industrial traffic safely from A to B', 1, 'An escorted party', 'One ship or one flight', 'An escort group', 'planned', 'Possible', 'Own logistics runs, or a partner org', 4),
  ('search_and_rescue', 'Search and rescue', 'Protective', 'Find and recover downed crew, a lost ship, stranded members or civilians', 1, 'A medic', 'One flight with a medic', 'A flight, a ship with a medical bay', 'either', 'Possible', 'Medical-led; Specialist Medic for SAR when one exists', 5),
  ('training', 'Training evolution', 'Enabling', 'Teach lessons from the syllabus using any type as the scenario', 1, 'An instructor', 'An instructor and two', 'A ship''s company', 'planned', 'None (scripted)', 'Run by instructors, who draft training events', 6),
  ('strike', 'Strike', 'Offensive', 'Deliberate attack on a known hostile asset: a capital ship or a base', 3, 'A second ship', 'Two ships with air', 'A task force', 'planned', 'Expected', 'The fleet action', 7),
  ('interdiction', 'Interdiction', 'Offensive', 'Hold a chokepoint; stop, search and enforce the rules of engagement', 3, 'A second ship and a boarding party', 'Two ships: picket and blocker', 'A task force with a boarding party', 'planned', 'Likely', '', 8),
  ('seizure', 'Seizure', 'Offensive', 'Board and take a ship or station as the main act', 3, 'A boarding party of four', 'A boarding party and a carrier', 'A ship with a security section', 'planned', 'Expected', 'Navy Security now; Marines when they open', 9),
  ('show_of_force', 'Show of force', 'Presence and response', 'Be seen at a location, in public channels too; deter and recruit', 2, '', 'One ship', 'A ship and her air group', 'planned', 'Unlikely', '', 10),
  ('defence', 'Defence', 'Protective', 'Respond to an attack on the fleet''s own anchorage, ship or asset', 2, 'An asset to defend', 'Whoever is on', 'A ship and her air group', 'reactive', 'Expected', '', 11),
  ('reconnaissance', 'Reconnaissance', 'Enabling', 'Observe a location or an org without engaging; feed the hostile list', 2, '', 'One flight or a scout ship', 'A flight', 'planned', 'Avoided', '', 12),
  ('logistics_run', 'Logistics run', 'Enabling', 'Resupply, salvage, mining under guard, moving hulls', 2, 'The bank', 'One hauler and one escort', 'Haulers and an escort flight', 'planned', 'Unlikely', 'Bank-funded', 13),
  ('arranged_engagement', 'Arranged engagement', 'Offensive', 'A battle agreed with another org', 3, 'An agreement with the other org', 'A task force', 'A task force', 'planned', 'Certain', 'Competitive PvP', 14),
  ('ground_assault', 'Ground assault', 'Offensive', 'Take or hold an outpost or bunker on the ground', 4, 'The Army open', 'A platoon with transport', 'A company with dropships', 'planned', 'Expected', 'Army; or earlier if the Army opens first', 15),
  ('landing', 'Landing', 'Offensive', 'Dropships put troops onto a ship, station or surface under cover', 4, 'The Marines or Army open', 'A dropship, a boarding party and cover', 'A task force with an air wing and troops', 'planned', 'Expected', 'Navy with Marines or Army', 16);

-- A response to a report is the matrix's quick reaction. Its events keep their type.
update public.event_types t set name = 'Quick reaction'
where t.key = 'response' and t.name = 'Response' and not exists (select 1 from public.event_types other where other.name = 'Quick reaction');

insert into public.event_types (key, name, sort_order)
select m.key, m.name, m.sort
from matrix_types m
where not exists (select 1 from public.event_types t where t.key = m.key or t.name = m.name);

update public.event_types t
set family = m.family, aim = m.aim, opens_at_stage = m.stage, needs = m.needs, minimum_force = m.minimum_force,
    typical_force = m.typical_force, planning = m.planning, contact = m.contact, notes = m.notes, sort_order = m.sort
from matrix_types m
where t.key = m.key;

-- A type the matrix does not name follows those it does.
update public.event_types t set sort_order = t.sort_order + 100
where not exists (select 1 from matrix_types m where m.key = t.key);

-- ---------------------------------------------------------------------------
-- Situations
-- ---------------------------------------------------------------------------

create table public.situations (
  id uuid primary key default gen_random_uuid(),
  -- Its address on the site: /operations/situations/hostile-contact.
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and char_length(slug) <= 60),
  name text not null unique check (char_length(name) between 2 and 60),
  what_you_see text not null default '' check (char_length(what_you_see) <= 200),
  -- The role that says it on the net first, and the role that runs the drill until it is over.
  called_by_role_id uuid references public.fleet_roles (id) on delete set null,
  owned_by_role_id uuid references public.fleet_roles (id) on delete set null,
  notes text not null default '' check (char_length(notes) <= 300),
  sort_order integer not null default 0
);
create index situations_called_by_idx on public.situations (called_by_role_id) where called_by_role_id is not null;
create index situations_owned_by_idx on public.situations (owned_by_role_id) where owned_by_role_id is not null;

insert into public.situations (slug, name, what_you_see, called_by_role_id, owned_by_role_id, notes, sort_order)
select v.slug, v.name, v.what_you_see, c.id, o.id, v.notes, v.sort
from (values
  ('unknown-contact', 'Unknown contact', 'A ship or group not yet identified', 'sensor-operator', 'task-force-commander', '', 1),
  ('hostile-contact', 'Hostile contact', 'A confirmed hostile within reach, or fire taken', 'commanding-officer', 'task-force-commander', 'The engagement itself', 2),
  ('surrender', 'Surrender', 'A challenged ship complies', 'commanding-officer', 'commanding-officer', '', 3),
  ('boarders-aboard', 'Boarders aboard', 'Hostile players inside the ship', 'security-lead', 'security-lead', '', 4),
  ('boarding-a-hostile-ship', 'Boarding a hostile ship', 'The decision to board', 'commanding-officer', 'security-lead', 'Marines when they open', 5),
  ('casualty', 'Casualty', 'A member down', 'medic', 'lead-medic', 'Primarily respawn; the medical chain where present', 6),
  ('ship-lost', 'Ship lost', 'A hull destroyed', 'commanding-officer', 'task-force-executive-officer', '', 7),
  ('crew-adrift', 'Crew adrift', 'An ejected pilot or crew in space', 'flight-commander', 'flight-commander', '', 8),
  ('component-failure-or-out-of-fuel-and-ammunition', 'Component failure or out of fuel and ammunition', 'A ship that cannot fight or move', 'engineering-officer', 'commanding-officer', '', 9),
  ('commander-drops-out', 'Commander drops out', 'A commander disconnects or leaves', 'task-force-executive-officer', 'task-force-executive-officer', 'Uses the step-up chain named in planning', 10),
  ('server-crash-or-mass-disconnect', 'Server crash or mass disconnect', 'Half the force vanishes', 'task-force-executive-officer', 'task-force-commander', '', 11),
  ('voice-app-down', 'Voice app down', 'The nets fail', 'signals-officer', 'task-force-executive-officer', 'Fallback order: Discord voice, then in-game VOIP', 12),
  ('accidental-crimestat', 'Accidental crimestat', 'A member gains a crimestat', 'commanding-officer', 'task-force-commander', '', 13),
  ('friendly-fire', 'Friendly fire', 'Fire on own force', 'gunnery-officer', 'commanding-officer', 'Conduct follow-up after the operation', 14),
  ('third-party', 'Third party', 'Civilians or another org arrive', 'signaller', 'task-force-commander', '', 15),
  ('report-during-the-operation', 'Report during the operation', 'A piracy report marked happening now', 'fleet-duty-officer', 'fleet-duty-officer', 'Push notice planned on the site', 16)
) as v (slug, name, what_you_see, called_by, owned_by, notes, sort)
left join public.fleet_roles c on c.slug = v.called_by
left join public.fleet_roles o on o.slug = v.owned_by;

-- ---------------------------------------------------------------------------
-- Standing tasks
-- ---------------------------------------------------------------------------

create table public.standing_tasks (
  id uuid primary key default gen_random_uuid(),
  -- With neither, the task is part of the spine every operation shares. With
  -- a type, it is part of that type's module. With a situation, of its drill.
  event_type_id uuid references public.event_types (id) on delete cascade,
  situation_id uuid references public.situations (id) on delete cascade,
  phase text not null check (phase in ('planning', 'muster', 'underway', 'recovery', 'after', 'drill')),
  echelon text not null check (echelon in ('fleet', 'task_force', 'air_group', 'ship', 'section', 'individual')),
  task text not null check (char_length(task) between 2 and 300 and task !~ '(^\s|\s$)'),
  -- The first stage the task exists. Left empty, a type's task takes its
  -- type's stage and any other exists from the start.
  needed_from_stage smallint check (needed_from_stage between 1 and 9),
  -- Told as well as the roles named: the whole force, or the ship's company.
  informed_audience text not null default '' check (informed_audience in ('', 'whole_force', 'ships_company')),
  notes text not null default '' check (char_length(notes) <= 300),
  sort_order integer not null default 0,
  constraint standing_tasks_one_home check (event_type_id is null or situation_id is null),
  -- A drill is a situation's, and happens wherever the situation arises.
  constraint standing_tasks_drill_is_a_situations check ((situation_id is not null) = (phase = 'drill'))
);
create index standing_tasks_type_idx on public.standing_tasks (event_type_id) where event_type_id is not null;
create index standing_tasks_situation_idx on public.standing_tasks (situation_id) where situation_id is not null;

-- Who has a part in a task. One role does it, one supervises in the chain of
-- command, one supervises the trade, one leads; several are consulted and
-- several informed. A part may name a speciality of its role.
create table public.standing_task_parts (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.standing_tasks (id) on delete cascade,
  part text not null check (part in ('does', 'supervises_command', 'supervises_technical', 'leads', 'consulted', 'informed')),
  role_id uuid not null references public.fleet_roles (id) on delete restrict,
  qualification_id uuid references public.qualifications (id) on delete restrict,
  unique nulls not distinct (task_id, part, role_id, qualification_id)
);
create unique index standing_task_parts_one_each on public.standing_task_parts (task_id, part)
  where part in ('does', 'supervises_command', 'supervises_technical', 'leads');
create index standing_task_parts_role_idx on public.standing_task_parts (role_id);
create index standing_task_parts_qualification_idx on public.standing_task_parts (qualification_id) where qualification_id is not null;

-- A part stays with its task, and a speciality it names is its own role's.
create function app.guard_task_part() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.task_id is distinct from old.task_id then
    raise exception 'A part cannot be moved to another task.' using errcode = '42501';
  end if;
  if new.qualification_id is not null and not exists (
    select 1 from public.qualifications q where q.id = new.qualification_id and q.speciality_of_role_id = new.role_id
  ) then
    raise exception 'A part names a speciality of its own role.' using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger standing_task_parts_guard before insert or update on public.standing_task_parts
  for each row execute function app.guard_task_part();

-- A speciality that tasks name keeps its role.
create function app.guard_speciality() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if new.speciality_of_role_id is distinct from old.speciality_of_role_id
     and exists (select 1 from public.standing_task_parts p where p.qualification_id = new.id) then
    raise exception 'Tasks name this speciality. Take it off them before moving it to another role.' using errcode = '23514';
  end if;
  return new;
end;
$$;
create trigger qualifications_speciality_guard before update of speciality_of_role_id on public.qualifications
  for each row execute function app.guard_speciality();

-- The matrix's tasks, numbered as the workbook has them: the type's code or
-- the situation's address, the phase, the echelon, the task, the stage it is
-- needed from, who is told besides, and a note.
create temporary table matrix_tasks (number integer, type text, situation text, phase text, echelon text, task text, stage smallint, audience text, notes text) on commit drop;
insert into matrix_tasks values
  (1, null, null, 'planning', 'fleet', 'Set the fleet''s priorities for the period: region, threats, which types of operation', 1, '', 'Published in routine orders from stage 2'),
  (2, null, null, 'planning', 'fleet', 'Keep the hostile list and the piracy reports current; pass what bears on the operation', 1, '', 'Hostile list and report line are live on the site'),
  (3, null, null, 'planning', 'task_force', 'Choose the operation''s type and aim from the priorities and the reports', 1, '', 'The type''s module adds its own planning rows'),
  (4, null, null, 'planning', 'task_force', 'Draft the operation on the site: orders in five paragraphs, the plan, timings', 1, '', 'Command drafts any event'),
  (5, null, null, 'planning', 'task_force', 'Build the intelligence picture for the operation', 1, '', ''),
  (6, null, null, 'planning', 'task_force', 'Choose the force against the type''s minimum and typical force', 1, '', 'Minimum force per type is on the Operation types tab'),
  (7, null, null, 'planning', 'ship', 'Set the ship''s crew template, and any variant, for this operation', 1, '', 'A captain may request slight changes'),
  (8, null, null, 'planning', 'task_force', 'Allocate unit tasks and set their access levels', 1, '', 'Four access levels on the site'),
  (9, null, null, 'planning', 'task_force', 'Write the rules of engagement and weapons-release authority for the operation', 1, '', 'Release sits with each ship''s CO unless the orders say otherwise'),
  (10, null, null, 'planning', 'task_force', 'Plan the nets: command net, each ship''s crew nets, air net, deck net, medical net', 1, '', 'Until a Signals Officer exists the XO owns the procedure'),
  (11, null, null, 'planning', 'air_group', 'Plan the air: launch sequence, flights, escort and strike tasks', 2, '', 'One Flight Commander per air group, one senior for the operation'),
  (12, null, null, 'planning', 'task_force', 'Plan the medical chain: where casualties go, who treats, whether a medical ship sails', 2, '', ''),
  (13, null, null, 'planning', 'task_force', 'Logistics for the night: fuel, ammunition, repair, spare ships, a bank request if needed', 1, '', ''),
  (14, null, null, 'planning', 'task_force', 'Name the step-up chain: who takes over if a commander drops out', 1, '', 'Used by the Commander drops out drill'),
  (15, null, null, 'planning', 'fleet', 'Approve the operation and publish it', 1, 'whole_force', 'Approvals on the site; Discord announcement; calendar file'),
  (16, null, null, 'planning', 'ship', 'Confirm attendance; the roll closes 24 hours before the start', 1, '', 'Members reply attending or not'),
  (17, null, null, 'planning', 'ship', 'Fill open posts and arrange stand-ins; command appoints the key positions', 1, '', 'Volunteers for most posts; leaders appointed by command'),
  (18, null, null, 'planning', 'fleet', 'Deconflict with other operations and time zones', 4, '', 'Only once more than one operation runs at a time'),
  (19, null, null, 'muster', 'ship', 'Open the voice nets and check every member is on the right net', 1, '', ''),
  (20, null, null, 'muster', 'ship', 'Take the roll against the manning; report present, absent and stand-ins', 1, '', 'Attendance returns on the site'),
  (21, null, null, 'muster', 'ship', 'Re-man on the night: move people into empty posts', 1, '', ''),
  (22, null, null, 'muster', 'task_force', 'Report the force''s strength; decide to sail, scale down or cancel', 1, '', 'Check against the type''s minimum force'),
  (23, null, null, 'muster', 'task_force', 'Give the operation brief: situation, mission, execution, service support, command and signals', 1, 'whole_force', ''),
  (24, null, null, 'muster', 'ship', 'Give the ship''s brief: her task, her crew''s posts, her nets', 1, 'ships_company', ''),
  (25, null, null, 'muster', 'air_group', 'Give the air brief: flights, call signs, launch and recovery, rules of engagement for pilots', 2, '', ''),
  (26, null, null, 'muster', 'task_force', 'Rehearse: talk the force through the key moments and the what-ifs', 1, 'whole_force', 'A talk-through, not a dry run'),
  (27, null, null, 'muster', 'section', 'Section briefs: each lead confirms their people''s jobs and net', 1, '', 'One row stands for every section'),
  (28, null, null, 'muster', 'ship', 'Pre-sail checks: fuelled, armed, repaired, components fitted, stores aboard', 1, '', ''),
  (29, null, null, 'muster', 'ship', 'Load and secure cargo and stores; tractor-beam work', 2, '', ''),
  (30, null, null, 'muster', 'ship', 'Report ready to sail up to the task force', 1, '', ''),
  (31, null, null, 'muster', 'air_group', 'Ready the fighters: fuelled, armed, pilots in cockpits; deck net up', 2, '', ''),
  (32, null, null, 'muster', 'ship', 'Bridge watch closes up: helm, navigator, sensors, bridge signaller', 1, '', 'The Officer of the Watch runs the bridge so the CO can command; the XO until one exists'),
  (33, null, null, 'muster', 'task_force', 'Comms check across every net; confirm call signs and timings', 1, '', ''),
  (34, null, null, 'muster', 'task_force', 'Order the force underway', 1, '', ''),
  (35, null, null, 'underway', 'ship', 'Navigate the ship on the ordered route and timings', 1, '', ''),
  (36, null, null, 'underway', 'task_force', 'Keep the force in formation and on timings; order changes of course', 3, '', 'More than one ship from stage 3'),
  (37, null, null, 'underway', 'task_force', 'Station the escorts and screen the capital ships', 3, '', ''),
  (38, null, null, 'underway', 'ship', 'Watch sensors; report contacts to the bridge and the command net', 1, '', 'A contact starts the Unknown contact drill'),
  (39, null, null, 'underway', 'air_group', 'Launch and station the combat air patrol', 2, '', ''),
  (40, null, null, 'underway', 'ship', 'Control the air picture from the bridge: vector the patrol onto contacts, warn of threats', 2, '', 'The Sensor Operator''s job until an Air Controller exists'),
  (41, null, null, 'underway', 'air_group', 'Control launch and recovery on the deck net', 2, '', 'Pilots tune to the deck net while awaiting permission'),
  (42, null, null, 'underway', 'task_force', 'Run the command net: discipline, relays, logging the key moments', 1, '', ''),
  (43, null, null, 'underway', 'ship', 'Keep the ship''s systems running: power, shields, components, repairs under way', 1, '', ''),
  (44, null, null, 'underway', 'task_force', 'Update the intelligence picture as the night goes; adjust the plan', 1, '', ''),
  (45, null, null, 'underway', 'ship', 'Report the ship''s state at each phase and on request: damage, casualties, ammunition, fuel', 1, '', ''),
  (46, null, null, 'recovery', 'task_force', 'Order recovery: regroup point, order of recovery, who covers', 1, '', ''),
  (47, null, null, 'recovery', 'air_group', 'Recover the fighters: approach, land, rearm and refuel', 2, '', ''),
  (48, null, null, 'recovery', 'ship', 'Head count and casualty state after the action', 1, '', ''),
  (49, null, null, 'recovery', 'ship', 'Repairs under way; ammunition and fuel state for the next task', 1, '', ''),
  (50, null, null, 'recovery', 'task_force', 'Replace losses: respawned crew rejoin, spare ships brought up', 1, '', 'Primarily respawn'),
  (51, null, null, 'recovery', 'task_force', 'Decide the next task or the return to base', 1, 'whole_force', ''),
  (52, null, null, 'recovery', 'ship', 'Return transit and berthing; secure the ship', 1, '', ''),
  (53, null, null, 'recovery', 'task_force', 'Stand the force down; close nets in order; release members', 1, 'whole_force', ''),
  (54, null, null, 'after', 'ship', 'Hot debrief on the net: what happened, what went wrong, in ten minutes', 1, 'ships_company', ''),
  (55, null, null, 'after', 'ship', 'File the attendance return', 1, '', 'On the site; feeds the activity minimum'),
  (56, null, null, 'after', 'task_force', 'Write the after-action report: outcome, losses, mentions, lessons', 1, '', 'A lessons log across events is planned'),
  (57, null, null, 'after', 'ship', 'Ship''s own report into the task force''s: damage, losses, crew performance, notes for the template', 3, '', 'One ship until stage 3'),
  (58, null, null, 'after', 'fleet', 'Update the hostile list and the piracy reports from what happened', 1, '', ''),
  (59, null, null, 'after', 'fleet', 'Review the operation at command: approve the report; decisions for routine orders', 1, 'whole_force', 'The command board from stage 3'),
  (60, null, null, 'after', 'section', 'Record lessons and training notes per section: who needs what practice', 2, '', 'Training records; one row stands for every section'),
  (61, null, null, 'after', 'ship', 'Raise commendations and mentions; raise conduct concerns through the chain', 1, '', 'Medals and a conduct panel later'),
  (62, null, null, 'after', 'fleet', 'Pay out from the bank or replace losses where the doctrine allows', 3, '', '10 million a week limit'),
  (63, null, null, 'after', 'fleet', 'Hand over to the next time zone: what is live, what is pending', 4, '', ''),
  (64, null, null, 'after', 'fleet', 'Publish a sanitised dispatch for the public front page', 3, '', 'Public dispatches planned for January'),
  (65, 'patrol', null, 'planning', 'task_force', 'Choose the route and the known spots to visit; timings per leg; what to do at each', null, '', ''),
  (66, 'patrol', null, 'planning', 'task_force', 'Set what counts as a contact report on this patrol and how it is logged', null, '', ''),
  (67, 'patrol', null, 'underway', 'ship', 'Fly the route leg by leg; check each spot before moving on', null, '', ''),
  (68, 'patrol', null, 'underway', 'ship', 'Observe and report activity at each spot, hostile or not; log it for the hostile list', null, '', ''),
  (69, 'patrol', null, 'underway', 'task_force', 'Monitor public channels and the request line on patrol; relay calls to command', null, '', ''),
  (70, 'patrol', null, 'underway', 'task_force', 'Decide at each report: investigate, divert or carry on', null, '', ''),
  (71, 'patrol', null, 'after', 'task_force', 'Patrol report: spots visited, activity seen, contacts; into the intelligence picture', null, '', ''),
  (72, 'response', null, 'planning', 'task_force', 'Declare a quick reaction force for the period: who, which ship or flight, the launch standard', null, 'whole_force', 'At launch, whoever is on'),
  (73, 'response', null, 'underway', 'fleet', 'Receive and verify the report: where, who, how many, how old', null, '', 'The report line, marked happening now'),
  (74, 'response', null, 'underway', 'fleet', 'Decide to launch, and with what', null, '', ''),
  (75, 'response', null, 'underway', 'ship', 'Launch within the standard: short brief on the net, go', null, '', ''),
  (76, 'response', null, 'underway', 'ship', 'Arrive, assess, act under the rules of engagement; report back', null, '', ''),
  (77, 'response', null, 'after', 'fleet', 'Close the report on the site: outcome; whether the reporter was helped', null, '', ''),
  (78, 'sweep', null, 'planning', 'task_force', 'Define the area or site and what clear means', null, '', ''),
  (79, 'sweep', null, 'planning', 'task_force', 'Pattern of search: sectors, order, who takes which', null, '', ''),
  (80, 'sweep', null, 'underway', 'air_group', 'Scout ahead of the force; report what is at each site before the force arrives', null, '', ''),
  (81, 'sweep', null, 'underway', 'ship', 'Search sector by sector; call each sector clear or contact', null, '', ''),
  (82, 'sweep', null, 'underway', 'task_force', 'Hold a cleared sector with a picket while the rest is searched', null, '', ''),
  (83, 'sweep', null, 'underway', 'task_force', 'On contact, run the hostile contact drill; return to the pattern once clear', null, 'whole_force', 'See Situation: Hostile contact'),
  (84, 'sweep', null, 'after', 'task_force', 'Declare the area clear; set follow-up patrols', null, 'whole_force', ''),
  (85, 'escort', null, 'planning', 'task_force', 'Agree route, timings, convoy composition and the escort''s responsibility with the escorted party', null, '', ''),
  (86, 'escort', null, 'planning', 'task_force', 'Set the screen: escort positions round the convoy; contact and jump procedure', null, '', ''),
  (87, 'escort', null, 'underway', 'task_force', 'Marshal the convoy; comms check with the escorted ships', null, '', ''),
  (88, 'escort', null, 'underway', 'ship', 'Keep station on the convoy; match speed; jump in sequence', null, '', ''),
  (89, 'escort', null, 'underway', 'task_force', 'On contact: interpose, engage or detach to deal; convoy continues or holds', null, 'whole_force', ''),
  (90, 'escort', null, 'underway', 'task_force', 'Hand over at the destination; confirm the convoy''s safe arrival', null, '', ''),
  (91, 'escort', null, 'after', 'task_force', 'Escort report; feedback to the escorted party', null, '', ''),
  (92, 'search_and_rescue', null, 'underway', 'fleet', 'Take the request: who is missing, last known position, time, what ship', null, '', 'Reactive, or planned when a member is known to be stranded'),
  (93, 'search_and_rescue', null, 'planning', 'task_force', 'Plan the search: area, pattern, who searches, a medic aboard', null, '', ''),
  (94, 'search_and_rescue', null, 'underway', 'air_group', 'Search the pattern; report finds', null, '', ''),
  (95, 'search_and_rescue', null, 'underway', 'air_group', 'Recover the survivor: approach, secure the area, pick up', null, '', ''),
  (96, 'search_and_rescue', null, 'underway', 'ship', 'Treat and move to a medical bed', null, '', ''),
  (97, 'search_and_rescue', null, 'underway', 'ship', 'Recover or scuttle the lost ship', null, '', ''),
  (98, 'search_and_rescue', null, 'after', 'task_force', 'Report the rescue; close the request', null, '', ''),
  (99, 'training', null, 'planning', 'fleet', 'Choose the lessons to teach and the scenario type', null, '', 'Instructors draft training events'),
  (100, 'training', null, 'planning', 'fleet', 'Draft the training event on the site; set the opposing force if any', null, 'whole_force', ''),
  (101, 'training', null, 'muster', 'task_force', 'Brief the aim, the lessons, safety and how the serial runs', null, 'whole_force', ''),
  (102, 'training', null, 'underway', 'task_force', 'Run the serial; pause, correct, run again', null, '', ''),
  (103, 'training', null, 'underway', 'task_force', 'Play the opposing force as scripted', null, '', 'The opposing force is set on the event'),
  (104, 'training', null, 'after', 'fleet', 'Sign off lessons passed on the training records; note who needs more', null, '', 'Training records are live'),
  (105, 'training', null, 'after', 'fleet', 'Award a qualification once every lesson is passed', null, '', ''),
  (106, 'strike', null, 'planning', 'task_force', 'Build the target picture: the asset, its defences, patterns, escape routes', null, '', ''),
  (107, 'strike', null, 'planning', 'task_force', 'Plan the attack: approach, timing, fire plan, air tasks, withdrawal, abort criteria', null, '', ''),
  (108, 'strike', null, 'muster', 'task_force', 'Rehearse the attack in detail: timings, call signs, the abort word', null, 'whole_force', ''),
  (109, 'strike', null, 'underway', 'task_force', 'Approach unseen; hold at the start line; final check and go', null, '', ''),
  (110, 'strike', null, 'underway', 'task_force', 'Execute: coordinated fire on the target; strikes and escort as tasked', null, 'whole_force', 'Ship-level rows are in Situation: Hostile contact'),
  (111, 'strike', null, 'underway', 'air_group', 'Strike run: torpedoes and bombs on the target as tasked', null, '', ''),
  (112, 'strike', null, 'underway', 'task_force', 'Assess the damage; re-attack or withdraw', null, '', ''),
  (113, 'strike', null, 'after', 'task_force', 'Battle damage report into the hostile list and the after-action report', null, '', ''),
  (114, 'interdiction', null, 'planning', 'task_force', 'Choose the chokepoint and the stop-and-search procedure under the rules of engagement', null, '', ''),
  (115, 'interdiction', null, 'underway', 'task_force', 'Establish the cordon: picket, blocking ship, boarding party ready', null, '', ''),
  (116, 'interdiction', null, 'underway', 'ship', 'Hail, stop and identify traffic; check against the hostile list', null, '', ''),
  (117, 'interdiction', null, 'underway', 'ship', 'Board and search suspects; release or detain', null, '', 'See Situation: Boarding a hostile ship'),
  (118, 'interdiction', null, 'underway', 'air_group', 'Pursue runners within the set limits', null, '', ''),
  (119, 'interdiction', null, 'after', 'task_force', 'Interdiction log: stopped, searched, detained, released', null, '', ''),
  (120, null, 'unknown-contact', 'drill', 'ship', 'Detect and report the contact: bearing, range, type, number', 1, '', ''),
  (121, null, 'unknown-contact', 'drill', 'task_force', 'Identify against the hostile list and databased individuals', 1, '', ''),
  (122, null, 'unknown-contact', 'drill', 'ship', 'Challenge: hail, order to stop and surrender', 1, '', 'Rules of engagement'),
  (123, null, 'unknown-contact', 'drill', 'task_force', 'Decide: hostile, suspect or neutral, and what follows', 1, 'whole_force', ''),
  (124, null, 'hostile-contact', 'drill', 'task_force', 'Decide to engage; give the force the target and the scheme of manoeuvre', 1, 'whole_force', ''),
  (125, null, 'hostile-contact', 'drill', 'ship', 'Release weapons for the ship', 1, '', 'The CO unless the orders say otherwise'),
  (126, null, 'hostile-contact', 'drill', 'ship', 'Manoeuvre the ship: bring arcs to bear, keep station', 1, '', ''),
  (127, null, 'hostile-contact', 'drill', 'ship', 'Direct the ship''s fire: targets by priority, sector allocation', 1, '', 'The Fire Controller sits the fire-control station; the Lead Gunner until one exists'),
  (128, null, 'hostile-contact', 'drill', 'section', 'Engage in the allotted sector; report hits, misses and ammunition state', 1, '', ''),
  (129, null, 'hostile-contact', 'drill', 'ship', 'Point defence: engage fighters and missiles threatening the ship', 2, '', ''),
  (130, null, 'hostile-contact', 'drill', 'ship', 'Torpedo and missile engagement on the CO''s order', 1, '', ''),
  (131, null, 'hostile-contact', 'drill', 'ship', 'Load and ready the tubes; report tubes ready', 2, '', ''),
  (132, null, 'hostile-contact', 'drill', 'air_group', 'Fight the air battle: intercept, escort, strike as tasked', 2, '', ''),
  (133, null, 'hostile-contact', 'drill', 'task_force', 'Coordinate the force''s air across ships; hand targets between air groups', 3, '', ''),
  (134, null, 'hostile-contact', 'drill', 'task_force', 'Decide to press, break off or withdraw', 1, 'whole_force', ''),
  (135, null, 'hostile-contact', 'drill', 'task_force', 'Keep the log of the engagement: times, contacts, orders, losses', 1, '', 'Feeds the after-action report'),
  (136, null, 'surrender', 'drill', 'ship', 'Accept the surrender: order the ship to hold and power down weapons; keep it covered', 1, '', ''),
  (137, null, 'surrender', 'drill', 'ship', 'Board, search and take the crew into custody, or release them', 2, '', 'See Boarding a hostile ship'),
  (138, null, 'boarders-aboard', 'drill', 'ship', 'Call boarders; seal bulkheads; secure the bridge and engineering', 1, '', ''),
  (139, null, 'boarders-aboard', 'drill', 'ship', 'Fight the boarders; clear the ship compartment by compartment', 1, '', 'Gunners double as security at launch'),
  (140, null, 'boarders-aboard', 'drill', 'ship', 'Keep the ship fighting while boarded: power, shields, helm', 1, '', ''),
  (141, null, 'boarding-a-hostile-ship', 'drill', 'ship', 'Breach, clear, seize or scuttle', 2, '', 'Marines when they open'),
  (142, null, 'boarding-a-hostile-ship', 'drill', 'ship', 'Prisoners, loot and the seized hull', 2, '', ''),
  (143, null, 'boarding-a-hostile-ship', 'drill', 'ship', 'Treat casualties on the boarded ship and bring them back', 2, '', ''),
  (144, null, 'casualty', 'drill', 'ship', 'Treat where they fall; move to the medical bay', 1, '', ''),
  (145, null, 'casualty', 'drill', 'task_force', 'Medical chain across the force: evacuate to the medical ship or bed', 2, '', ''),
  (146, null, 'casualty', 'drill', 'ship', 'Respawn and rejoin: where to respawn, who brings them back', 1, '', 'Primarily respawn'),
  (147, null, 'ship-lost', 'drill', 'ship', 'Report the loss and the crew''s state to the task force', 1, '', ''),
  (148, null, 'ship-lost', 'drill', 'task_force', 'Regroup the crew at the respawn point; bring up a spare ship or redistribute them', 1, '', ''),
  (149, null, 'ship-lost', 'drill', 'task_force', 'Decide whether the operation continues without the ship', 1, 'whole_force', ''),
  (150, null, 'crew-adrift', 'drill', 'air_group', 'Mark the position; detail a flight to recover', 2, '', ''),
  (151, null, 'crew-adrift', 'drill', 'air_group', 'Recover under cover; treat if needed', 2, '', ''),
  (152, null, 'component-failure-or-out-of-fuel-and-ammunition', 'drill', 'ship', 'Damage control: reroute power, repair components, fight fires, seal breaches', 1, '', ''),
  (153, null, 'component-failure-or-out-of-fuel-and-ammunition', 'drill', 'ship', 'Report the limitation; decide to fight on, resupply or withdraw', 1, '', ''),
  (154, null, 'component-failure-or-out-of-fuel-and-ammunition', 'drill', 'task_force', 'Resupply from a spare ship or a station; cover the resupply', 2, '', ''),
  (155, null, 'commander-drops-out', 'drill', 'task_force', 'The named next in the chain announces on the net that they have command', 1, 'whole_force', 'Step-up chain named in planning'),
  (156, null, 'commander-drops-out', 'drill', 'ship', 'Fill the gap the step-up leaves, down the chain', 1, '', ''),
  (157, null, 'commander-drops-out', 'drill', 'fleet', 'Record the change for the after-action report and the member''s record', 1, '', ''),
  (158, null, 'server-crash-or-mass-disconnect', 'drill', 'task_force', 'Call the crash on the command net; set the rally point and the regroup time', 1, 'whole_force', ''),
  (159, null, 'server-crash-or-mass-disconnect', 'drill', 'ship', 'Regroup at the rally point; re-man and report', 1, '', ''),
  (160, null, 'server-crash-or-mass-disconnect', 'drill', 'task_force', 'Decide to resume, shorten or call it off', 1, 'whole_force', ''),
  (161, null, 'voice-app-down', 'drill', 'task_force', 'Call the fallback: Discord voice, then in-game VOIP, in the set order', 1, 'whole_force', 'Own voice solution is a launch requirement'),
  (162, null, 'voice-app-down', 'drill', 'ship', 'Re-establish the nets on the fallback; comms check', 1, '', ''),
  (163, null, 'accidental-crimestat', 'drill', 'ship', 'Stop; report the crimestat and how it was gained', 1, '', ''),
  (164, null, 'accidental-crimestat', 'drill', 'task_force', 'Decide: clear it now, carry on, or withdraw that ship', 1, '', ''),
  (165, null, 'friendly-fire', 'drill', 'ship', 'Call cease fire on every net; confirm the target', 1, '', ''),
  (166, null, 'friendly-fire', 'drill', 'task_force', 'Report the incident; conduct follow-up after the operation', 1, '', 'Conduct panel later'),
  (167, null, 'third-party', 'drill', 'task_force', 'Assess the intent of civilians or another org; hail them', 1, '', ''),
  (168, null, 'third-party', 'drill', 'task_force', 'De-conflict, or engage only under the rules of engagement', 1, 'whole_force', ''),
  (169, null, 'report-during-the-operation', 'drill', 'fleet', 'Take a report marked happening now; decide whether to divert the force', 1, '', '');

insert into public.standing_tasks (event_type_id, situation_id, phase, echelon, task, needed_from_stage, informed_audience, notes, sort_order)
select t.id, s.id, m.phase, m.echelon, m.task, m.stage, m.audience, m.notes, m.number
from matrix_tasks m
left join public.event_types t on t.key = m.type
left join public.situations s on s.slug = m.situation
-- A module whose type an admin has since removed is left out.
where (m.type is null or t.id is not null)
order by m.number;

-- Each task's parts: the task's number, the part, the role, and its speciality if it names one.
create temporary table matrix_parts (number integer, part text, role text, speciality text) on commit drop;
insert into matrix_parts values
  (1, 'does', 'fleet-commander', null),
  (1, 'leads', 'fleet-commander', null),
  (1, 'consulted', 'fleet-executive-officer', null),
  (1, 'consulted', 'fleet-intelligence-officer', null),
  (1, 'consulted', 'fleet-operations-officer', null),
  (1, 'informed', 'task-force-commander', null),
  (1, 'informed', 'head-of-logistics', null),
  (2, 'does', 'analyst', null),
  (2, 'supervises_command', 'fleet-intelligence-officer', null),
  (2, 'leads', 'fleet-intelligence-officer', null),
  (2, 'consulted', 'task-force-intelligence-officer', null),
  (2, 'informed', 'task-force-commander', null),
  (3, 'does', 'task-force-commander', null),
  (3, 'supervises_command', 'fleet-commander', null),
  (3, 'leads', 'task-force-commander', null),
  (3, 'consulted', 'task-force-operations-officer', null),
  (3, 'consulted', 'task-force-intelligence-officer', null),
  (3, 'informed', 'fleet-executive-officer', null),
  (4, 'does', 'task-force-operations-officer', null),
  (4, 'supervises_command', 'task-force-commander', null),
  (4, 'leads', 'task-force-commander', null),
  (4, 'consulted', 'task-force-intelligence-officer', null),
  (4, 'consulted', 'senior-flight-commander', null),
  (4, 'informed', 'fleet-executive-officer', null),
  (5, 'does', 'task-force-intelligence-officer', null),
  (5, 'supervises_command', 'task-force-executive-officer', null),
  (5, 'supervises_technical', 'fleet-intelligence-officer', null),
  (5, 'leads', 'task-force-intelligence-officer', null),
  (5, 'consulted', 'fleet-intelligence-officer', null),
  (5, 'informed', 'task-force-commander', null),
  (5, 'informed', 'commanding-officer', null),
  (6, 'does', 'task-force-operations-officer', null),
  (6, 'supervises_command', 'task-force-commander', null),
  (6, 'leads', 'task-force-commander', null),
  (6, 'consulted', 'commanding-officer', null),
  (6, 'consulted', 'senior-flight-commander', null),
  (6, 'consulted', 'task-force-logistics-officer', null),
  (6, 'informed', 'fleet-commander', null),
  (7, 'does', 'executive-officer', null),
  (7, 'supervises_command', 'commanding-officer', null),
  (7, 'leads', 'commanding-officer', null),
  (7, 'consulted', 'gunnery-officer', null),
  (7, 'consulted', 'engineering-officer', null),
  (7, 'consulted', 'flight-commander', null),
  (7, 'informed', 'task-force-operations-officer', null),
  (8, 'does', 'task-force-operations-officer', null),
  (8, 'supervises_command', 'task-force-commander', null),
  (8, 'leads', 'task-force-commander', null),
  (8, 'consulted', 'commanding-officer', null),
  (8, 'informed', 'executive-officer', null),
  (9, 'does', 'task-force-operations-officer', null),
  (9, 'supervises_command', 'task-force-commander', null),
  (9, 'leads', 'task-force-commander', null),
  (9, 'consulted', 'fleet-commander', null),
  (9, 'consulted', 'commanding-officer', null),
  (9, 'informed', 'senior-flight-commander', null),
  (9, 'informed', 'gunnery-officer', null),
  (10, 'does', 'senior-signals-officer', null),
  (10, 'supervises_command', 'task-force-executive-officer', null),
  (10, 'supervises_technical', 'chief-signals-officer', null),
  (10, 'leads', 'senior-signals-officer', null),
  (10, 'consulted', 'signals-officer', null),
  (10, 'consulted', 'senior-flight-commander', null),
  (10, 'informed', 'commanding-officer', null),
  (10, 'informed', 'flight-commander', null),
  (11, 'does', 'senior-flight-commander', null),
  (11, 'supervises_command', 'task-force-commander', null),
  (11, 'leads', 'senior-flight-commander', null),
  (11, 'consulted', 'flight-commander', null),
  (11, 'consulted', 'flight-deck-officer', null),
  (11, 'informed', 'commanding-officer', null),
  (11, 'informed', 'task-force-operations-officer', null),
  (12, 'does', 'senior-medical-officer', null),
  (12, 'supervises_command', 'task-force-executive-officer', null),
  (12, 'supervises_technical', 'chief-medical-officer', null),
  (12, 'leads', 'senior-medical-officer', null),
  (12, 'consulted', 'medical-officer', null),
  (12, 'informed', 'task-force-commander', null),
  (12, 'informed', 'commanding-officer', null),
  (13, 'does', 'task-force-logistics-officer', null),
  (13, 'supervises_command', 'task-force-executive-officer', null),
  (13, 'supervises_technical', 'head-of-logistics', null),
  (13, 'leads', 'task-force-logistics-officer', null),
  (13, 'consulted', 'quartermaster', null),
  (13, 'consulted', 'engineering-officer', null),
  (13, 'informed', 'task-force-commander', null),
  (14, 'does', 'task-force-executive-officer', null),
  (14, 'supervises_command', 'task-force-commander', null),
  (14, 'leads', 'task-force-commander', null),
  (14, 'consulted', 'commanding-officer', null),
  (14, 'informed', 'executive-officer', null),
  (15, 'does', 'fleet-commander', null),
  (15, 'leads', 'fleet-commander', null),
  (15, 'consulted', 'fleet-executive-officer', null),
  (15, 'informed', 'task-force-commander', null),
  (16, 'does', 'executive-officer', null),
  (16, 'supervises_command', 'commanding-officer', null),
  (16, 'leads', 'task-force-executive-officer', null),
  (16, 'informed', 'task-force-operations-officer', null),
  (17, 'does', 'executive-officer', null),
  (17, 'supervises_command', 'commanding-officer', null),
  (17, 'leads', 'commanding-officer', null),
  (17, 'consulted', 'coxswain', null),
  (17, 'consulted', 'gunnery-officer', null),
  (17, 'consulted', 'engineering-officer', null),
  (17, 'consulted', 'flight-commander', null),
  (17, 'consulted', 'lead-medic', null),
  (17, 'informed', 'task-force-executive-officer', null),
  (18, 'does', 'fleet-duty-officer', null),
  (18, 'supervises_command', 'fleet-executive-officer', null),
  (18, 'leads', 'fleet-operations-officer', null),
  (18, 'consulted', 'task-force-commander', null),
  (18, 'informed', 'fleet-commander', null),
  (19, 'does', 'signaller', null),
  (19, 'supervises_command', 'lead-signaller', null),
  (19, 'supervises_technical', 'chief-of-signals', null),
  (19, 'leads', 'signals-officer', null),
  (19, 'informed', 'executive-officer', null),
  (20, 'does', 'executive-officer', null),
  (20, 'supervises_command', 'commanding-officer', null),
  (20, 'leads', 'executive-officer', null),
  (20, 'consulted', 'lead-gunner', null),
  (20, 'consulted', 'lead-engineer', null),
  (20, 'consulted', 'flight-commander', null),
  (20, 'informed', 'task-force-executive-officer', null),
  (21, 'does', 'executive-officer', null),
  (21, 'supervises_command', 'commanding-officer', null),
  (21, 'leads', 'commanding-officer', null),
  (21, 'consulted', 'coxswain', null),
  (21, 'consulted', 'lead-gunner', null),
  (21, 'consulted', 'lead-engineer', null),
  (21, 'consulted', 'lead-medic', null),
  (21, 'informed', 'task-force-executive-officer', null),
  (22, 'does', 'task-force-executive-officer', null),
  (22, 'supervises_command', 'task-force-commander', null),
  (22, 'leads', 'task-force-commander', null),
  (22, 'consulted', 'commanding-officer', null),
  (22, 'consulted', 'senior-flight-commander', null),
  (22, 'informed', 'fleet-commander', null),
  (23, 'does', 'task-force-commander', null),
  (23, 'leads', 'task-force-commander', null),
  (23, 'consulted', 'task-force-intelligence-officer', null),
  (23, 'consulted', 'senior-signals-officer', null),
  (24, 'does', 'commanding-officer', null),
  (24, 'supervises_command', 'task-force-commander', null),
  (24, 'leads', 'commanding-officer', null),
  (24, 'consulted', 'executive-officer', null),
  (25, 'does', 'flight-commander', null),
  (25, 'supervises_command', 'senior-flight-commander', null),
  (25, 'leads', 'senior-flight-commander', null),
  (25, 'consulted', 'flight-deck-officer', null),
  (25, 'informed', 'pilot', null),
  (25, 'informed', 'flight-leader', null),
  (26, 'does', 'task-force-operations-officer', null),
  (26, 'supervises_command', 'task-force-commander', null),
  (26, 'leads', 'task-force-commander', null),
  (26, 'consulted', 'commanding-officer', null),
  (26, 'consulted', 'senior-flight-commander', null),
  (27, 'does', 'lead-gunner', null),
  (27, 'supervises_command', 'gunnery-officer', null),
  (27, 'leads', 'lead-gunner', null),
  (27, 'informed', 'gunner', null),
  (28, 'does', 'engineer', null),
  (28, 'supervises_command', 'lead-engineer', null),
  (28, 'supervises_technical', 'chief-engineer', null),
  (28, 'leads', 'engineering-officer', null),
  (28, 'consulted', 'quartermaster', null),
  (28, 'consulted', 'boatswain', null),
  (28, 'informed', 'executive-officer', null),
  (29, 'does', 'cargo-handler', null),
  (29, 'supervises_command', 'boatswain', null),
  (29, 'leads', 'executive-officer', null),
  (29, 'consulted', 'quartermaster', null),
  (29, 'informed', 'commanding-officer', null),
  (30, 'does', 'executive-officer', null),
  (30, 'supervises_command', 'commanding-officer', null),
  (30, 'leads', 'commanding-officer', null),
  (30, 'informed', 'task-force-commander', null),
  (31, 'does', 'deck-crew', null),
  (31, 'supervises_command', 'deck-chief', null),
  (31, 'supervises_technical', 'flight-deck-officer', null),
  (31, 'leads', 'flight-deck-officer', null),
  (31, 'consulted', 'flight-commander', null),
  (31, 'informed', 'commanding-officer', null),
  (32, 'does', 'officer-of-the-watch', null),
  (32, 'supervises_command', 'executive-officer', null),
  (32, 'leads', 'executive-officer', null),
  (32, 'consulted', 'helm', null),
  (32, 'consulted', 'navigator', null),
  (32, 'consulted', 'sensor-operator', null),
  (32, 'informed', 'commanding-officer', null),
  (33, 'does', 'lead-signaller', null),
  (33, 'supervises_command', 'signals-officer', null),
  (33, 'supervises_technical', 'senior-signals-officer', null),
  (33, 'leads', 'senior-signals-officer', null),
  (33, 'informed', 'task-force-commander', null),
  (33, 'informed', 'commanding-officer', null),
  (34, 'does', 'task-force-commander', null),
  (34, 'leads', 'task-force-commander', null),
  (34, 'informed', 'commanding-officer', null),
  (34, 'informed', 'senior-flight-commander', null),
  (34, 'informed', 'fleet-duty-officer', null),
  (35, 'does', 'helm', null),
  (35, 'supervises_command', 'officer-of-the-watch', null),
  (35, 'leads', 'commanding-officer', null),
  (35, 'consulted', 'navigator', null),
  (36, 'does', 'task-force-commander', null),
  (36, 'leads', 'task-force-commander', null),
  (36, 'consulted', 'commanding-officer', null),
  (36, 'informed', 'escort-commander', null),
  (36, 'informed', 'senior-flight-commander', null),
  (37, 'does', 'escort-commander', null),
  (37, 'supervises_command', 'task-force-commander', null),
  (37, 'leads', 'escort-commander', null),
  (37, 'consulted', 'commanding-officer', null),
  (37, 'informed', 'senior-flight-commander', null),
  (38, 'does', 'sensor-operator', null),
  (38, 'supervises_command', 'officer-of-the-watch', null),
  (38, 'leads', 'executive-officer', null),
  (38, 'informed', 'commanding-officer', null),
  (38, 'informed', 'task-force-commander', null),
  (39, 'does', 'pilot', 'fighter-pilot'),
  (39, 'supervises_command', 'flight-leader', null),
  (39, 'leads', 'flight-commander', null),
  (39, 'consulted', 'deck-chief', null),
  (39, 'consulted', 'air-controller', null),
  (39, 'consulted', 'senior-flight-commander', null),
  (39, 'informed', 'commanding-officer', null),
  (40, 'does', 'air-controller', null),
  (40, 'supervises_command', 'executive-officer', null),
  (40, 'leads', 'executive-officer', null),
  (40, 'consulted', 'sensor-operator', null),
  (40, 'consulted', 'flight-commander', null),
  (40, 'informed', 'commanding-officer', null),
  (40, 'informed', 'senior-flight-commander', null),
  (41, 'does', 'deck-chief', null),
  (41, 'supervises_command', 'flight-deck-officer', null),
  (41, 'leads', 'flight-deck-officer', null),
  (41, 'consulted', 'flight-commander', null),
  (41, 'informed', 'executive-officer', null),
  (42, 'does', 'signaller', null),
  (42, 'supervises_command', 'lead-signaller', null),
  (42, 'supervises_technical', 'senior-signals-officer', null),
  (42, 'leads', 'senior-signals-officer', null),
  (42, 'informed', 'task-force-commander', null),
  (43, 'does', 'engineer', null),
  (43, 'supervises_command', 'lead-engineer', null),
  (43, 'supervises_technical', 'chief-engineer', null),
  (43, 'leads', 'engineering-officer', null),
  (43, 'informed', 'executive-officer', null),
  (44, 'does', 'task-force-intelligence-officer', null),
  (44, 'supervises_command', 'task-force-executive-officer', null),
  (44, 'supervises_technical', 'fleet-intelligence-officer', null),
  (44, 'leads', 'task-force-commander', null),
  (44, 'consulted', 'senior-flight-commander', null),
  (44, 'informed', 'commanding-officer', null),
  (45, 'does', 'executive-officer', null),
  (45, 'supervises_command', 'commanding-officer', null),
  (45, 'leads', 'commanding-officer', null),
  (45, 'consulted', 'engineering-officer', null),
  (45, 'consulted', 'gunnery-officer', null),
  (45, 'consulted', 'lead-medic', null),
  (45, 'informed', 'task-force-commander', null),
  (46, 'does', 'task-force-commander', null),
  (46, 'leads', 'task-force-commander', null),
  (46, 'consulted', 'senior-flight-commander', null),
  (46, 'consulted', 'escort-commander', null),
  (46, 'informed', 'commanding-officer', null),
  (47, 'does', 'deck-crew', null),
  (47, 'supervises_command', 'deck-chief', null),
  (47, 'supervises_technical', 'flight-deck-officer', null),
  (47, 'leads', 'flight-deck-officer', null),
  (47, 'consulted', 'flight-commander', null),
  (47, 'informed', 'executive-officer', null),
  (48, 'does', 'executive-officer', null),
  (48, 'supervises_command', 'commanding-officer', null),
  (48, 'leads', 'executive-officer', null),
  (48, 'consulted', 'lead-medic', null),
  (48, 'consulted', 'lead-gunner', null),
  (48, 'consulted', 'lead-engineer', null),
  (48, 'informed', 'task-force-executive-officer', null),
  (49, 'does', 'engineer', null),
  (49, 'supervises_command', 'lead-engineer', null),
  (49, 'supervises_technical', 'chief-engineer', null),
  (49, 'leads', 'engineering-officer', null),
  (49, 'consulted', 'quartermaster', null),
  (49, 'informed', 'commanding-officer', null),
  (50, 'does', 'task-force-logistics-officer', null),
  (50, 'supervises_command', 'task-force-executive-officer', null),
  (50, 'leads', 'task-force-executive-officer', null),
  (50, 'consulted', 'commanding-officer', null),
  (50, 'consulted', 'pilot', 'transport-pilot'),
  (50, 'informed', 'task-force-commander', null),
  (51, 'does', 'task-force-commander', null),
  (51, 'leads', 'task-force-commander', null),
  (51, 'consulted', 'commanding-officer', null),
  (51, 'consulted', 'task-force-intelligence-officer', null),
  (51, 'informed', 'fleet-duty-officer', null),
  (52, 'does', 'helm', null),
  (52, 'supervises_command', 'officer-of-the-watch', null),
  (52, 'leads', 'commanding-officer', null),
  (52, 'consulted', 'navigator', null),
  (52, 'informed', 'task-force-commander', null),
  (53, 'does', 'task-force-executive-officer', null),
  (53, 'supervises_command', 'task-force-commander', null),
  (53, 'leads', 'task-force-commander', null),
  (53, 'consulted', 'senior-signals-officer', null),
  (54, 'does', 'commanding-officer', null),
  (54, 'supervises_command', 'task-force-commander', null),
  (54, 'leads', 'task-force-commander', null),
  (54, 'consulted', 'executive-officer', null),
  (54, 'consulted', 'flight-commander', null),
  (55, 'does', 'executive-officer', null),
  (55, 'supervises_command', 'commanding-officer', null),
  (55, 'leads', 'executive-officer', null),
  (55, 'informed', 'task-force-executive-officer', null),
  (55, 'informed', 'fleet-executive-officer', null),
  (56, 'does', 'task-force-operations-officer', null),
  (56, 'supervises_command', 'task-force-commander', null),
  (56, 'leads', 'task-force-commander', null),
  (56, 'consulted', 'commanding-officer', null),
  (56, 'consulted', 'senior-flight-commander', null),
  (56, 'consulted', 'task-force-intelligence-officer', null),
  (56, 'informed', 'fleet-commander', null),
  (56, 'informed', 'fleet-executive-officer', null),
  (57, 'does', 'executive-officer', null),
  (57, 'supervises_command', 'commanding-officer', null),
  (57, 'leads', 'commanding-officer', null),
  (57, 'consulted', 'gunnery-officer', null),
  (57, 'consulted', 'engineering-officer', null),
  (57, 'consulted', 'lead-medic', null),
  (57, 'informed', 'task-force-operations-officer', null),
  (58, 'does', 'analyst', null),
  (58, 'supervises_command', 'fleet-intelligence-officer', null),
  (58, 'leads', 'fleet-intelligence-officer', null),
  (58, 'consulted', 'task-force-intelligence-officer', null),
  (58, 'informed', 'fleet-commander', null),
  (59, 'does', 'fleet-commander', null),
  (59, 'leads', 'fleet-commander', null),
  (59, 'consulted', 'fleet-executive-officer', null),
  (59, 'consulted', 'task-force-commander', null),
  (60, 'does', 'lead-gunner', null),
  (60, 'supervises_command', 'gunnery-officer', null),
  (60, 'supervises_technical', 'chief-gunner', null),
  (60, 'leads', 'gunnery-officer', null),
  (60, 'informed', 'executive-officer', null),
  (60, 'informed', 'coxswain', null),
  (61, 'does', 'commanding-officer', null),
  (61, 'supervises_command', 'task-force-commander', null),
  (61, 'leads', 'task-force-commander', null),
  (61, 'consulted', 'executive-officer', null),
  (61, 'consulted', 'coxswain', null),
  (61, 'consulted', 'master-at-arms', null),
  (61, 'consulted', 'lead-gunner', null),
  (61, 'consulted', 'lead-engineer', null),
  (61, 'consulted', 'lead-medic', null),
  (61, 'informed', 'fleet-executive-officer', null),
  (62, 'does', 'head-of-logistics', null),
  (62, 'supervises_command', 'fleet-executive-officer', null),
  (62, 'leads', 'head-of-logistics', null),
  (62, 'consulted', 'task-force-logistics-officer', null),
  (62, 'informed', 'fleet-commander', null),
  (63, 'does', 'fleet-duty-officer', null),
  (63, 'supervises_command', 'fleet-executive-officer', null),
  (63, 'leads', 'fleet-operations-officer', null),
  (63, 'consulted', 'task-force-commander', null),
  (63, 'informed', 'fleet-commander', null),
  (64, 'does', 'fleet-executive-officer', null),
  (64, 'supervises_command', 'fleet-commander', null),
  (64, 'leads', 'fleet-executive-officer', null),
  (64, 'consulted', 'task-force-commander', null),
  (65, 'does', 'task-force-operations-officer', null),
  (65, 'supervises_command', 'task-force-commander', null),
  (65, 'leads', 'task-force-commander', null),
  (65, 'consulted', 'task-force-intelligence-officer', null),
  (65, 'informed', 'commanding-officer', null),
  (66, 'does', 'senior-signals-officer', null),
  (66, 'supervises_command', 'task-force-executive-officer', null),
  (66, 'leads', 'task-force-commander', null),
  (66, 'consulted', 'task-force-intelligence-officer', null),
  (66, 'informed', 'signaller', null),
  (67, 'does', 'helm', null),
  (67, 'supervises_command', 'officer-of-the-watch', null),
  (67, 'leads', 'commanding-officer', null),
  (67, 'consulted', 'navigator', null),
  (67, 'informed', 'task-force-commander', null),
  (68, 'does', 'sensor-operator', null),
  (68, 'supervises_command', 'executive-officer', null),
  (68, 'leads', 'task-force-intelligence-officer', null),
  (68, 'informed', 'task-force-commander', null),
  (68, 'informed', 'commanding-officer', null),
  (69, 'does', 'signaller', null),
  (69, 'supervises_command', 'lead-signaller', null),
  (69, 'leads', 'task-force-commander', null),
  (69, 'consulted', 'task-force-intelligence-officer', null),
  (69, 'informed', 'fleet-duty-officer', null),
  (70, 'does', 'task-force-commander', null),
  (70, 'leads', 'task-force-commander', null),
  (70, 'consulted', 'commanding-officer', null),
  (70, 'consulted', 'task-force-intelligence-officer', null),
  (70, 'informed', 'fleet-duty-officer', null),
  (71, 'does', 'task-force-intelligence-officer', null),
  (71, 'supervises_command', 'task-force-executive-officer', null),
  (71, 'supervises_technical', 'fleet-intelligence-officer', null),
  (71, 'leads', 'task-force-commander', null),
  (71, 'consulted', 'commanding-officer', null),
  (71, 'consulted', 'analyst', null),
  (71, 'informed', 'fleet-intelligence-officer', null),
  (72, 'does', 'task-force-executive-officer', null),
  (72, 'supervises_command', 'task-force-commander', null),
  (72, 'leads', 'task-force-commander', null),
  (72, 'consulted', 'flight-commander', null),
  (72, 'consulted', 'commanding-officer', null),
  (72, 'informed', 'fleet-duty-officer', null),
  (73, 'does', 'fleet-duty-officer', null),
  (73, 'supervises_command', 'fleet-executive-officer', null),
  (73, 'leads', 'fleet-duty-officer', null),
  (73, 'consulted', 'fleet-intelligence-officer', null),
  (73, 'informed', 'task-force-commander', null),
  (74, 'does', 'fleet-duty-officer', null),
  (74, 'supervises_command', 'fleet-executive-officer', null),
  (74, 'leads', 'task-force-commander', null),
  (74, 'consulted', 'commanding-officer', null),
  (74, 'consulted', 'flight-commander', null),
  (74, 'informed', 'fleet-commander', null),
  (75, 'does', 'commanding-officer', null),
  (75, 'supervises_command', 'task-force-commander', null),
  (75, 'leads', 'task-force-commander', null),
  (75, 'consulted', 'flight-commander', null),
  (75, 'informed', 'fleet-duty-officer', null),
  (76, 'does', 'commanding-officer', null),
  (76, 'supervises_command', 'task-force-commander', null),
  (76, 'leads', 'task-force-commander', null),
  (76, 'consulted', 'task-force-intelligence-officer', null),
  (76, 'informed', 'fleet-duty-officer', null),
  (77, 'does', 'analyst', null),
  (77, 'supervises_command', 'fleet-intelligence-officer', null),
  (77, 'leads', 'fleet-duty-officer', null),
  (77, 'consulted', 'task-force-commander', null),
  (77, 'informed', 'fleet-commander', null),
  (78, 'does', 'task-force-commander', null),
  (78, 'supervises_command', 'fleet-commander', null),
  (78, 'leads', 'task-force-commander', null),
  (78, 'consulted', 'task-force-intelligence-officer', null),
  (78, 'consulted', 'task-force-operations-officer', null),
  (78, 'informed', 'commanding-officer', null),
  (79, 'does', 'task-force-operations-officer', null),
  (79, 'supervises_command', 'task-force-commander', null),
  (79, 'leads', 'task-force-commander', null),
  (79, 'consulted', 'commanding-officer', null),
  (79, 'consulted', 'senior-flight-commander', null),
  (79, 'informed', 'escort-commander', null),
  (80, 'does', 'pilot', 'scout-pilot'),
  (80, 'supervises_command', 'flight-leader', null),
  (80, 'leads', 'flight-commander', null),
  (80, 'consulted', 'task-force-intelligence-officer', null),
  (80, 'informed', 'task-force-commander', null),
  (81, 'does', 'commanding-officer', null),
  (81, 'supervises_command', 'task-force-commander', null),
  (81, 'leads', 'task-force-commander', null),
  (81, 'consulted', 'sensor-operator', null),
  (81, 'consulted', 'flight-commander', null),
  (81, 'informed', 'escort-commander', null),
  (82, 'does', 'flight-commander', null),
  (82, 'supervises_command', 'senior-flight-commander', null),
  (82, 'leads', 'escort-commander', null),
  (82, 'consulted', 'commanding-officer', null),
  (82, 'informed', 'task-force-commander', null),
  (83, 'does', 'task-force-commander', null),
  (83, 'leads', 'task-force-commander', null),
  (83, 'consulted', 'commanding-officer', null),
  (83, 'consulted', 'senior-flight-commander', null),
  (84, 'does', 'task-force-commander', null),
  (84, 'supervises_command', 'fleet-commander', null),
  (84, 'leads', 'fleet-commander', null),
  (84, 'consulted', 'task-force-intelligence-officer', null),
  (84, 'informed', 'fleet-operations-officer', null),
  (85, 'does', 'task-force-operations-officer', null),
  (85, 'supervises_command', 'task-force-commander', null),
  (85, 'leads', 'task-force-commander', null),
  (85, 'consulted', 'task-force-logistics-officer', null),
  (85, 'consulted', 'escort-commander', null),
  (85, 'informed', 'commanding-officer', null),
  (86, 'does', 'escort-commander', null),
  (86, 'supervises_command', 'task-force-commander', null),
  (86, 'leads', 'escort-commander', null),
  (86, 'consulted', 'senior-flight-commander', null),
  (86, 'consulted', 'commanding-officer', null),
  (86, 'informed', 'flight-commander', null),
  (87, 'does', 'signaller', null),
  (87, 'supervises_command', 'lead-signaller', null),
  (87, 'leads', 'escort-commander', null),
  (87, 'informed', 'task-force-commander', null),
  (88, 'does', 'helm', null),
  (88, 'supervises_command', 'officer-of-the-watch', null),
  (88, 'leads', 'commanding-officer', null),
  (88, 'consulted', 'navigator', null),
  (88, 'informed', 'escort-commander', null),
  (89, 'does', 'escort-commander', null),
  (89, 'supervises_command', 'task-force-commander', null),
  (89, 'leads', 'task-force-commander', null),
  (89, 'consulted', 'commanding-officer', null),
  (89, 'consulted', 'senior-flight-commander', null),
  (90, 'does', 'escort-commander', null),
  (90, 'supervises_command', 'task-force-commander', null),
  (90, 'leads', 'task-force-commander', null),
  (90, 'informed', 'fleet-duty-officer', null),
  (90, 'informed', 'task-force-logistics-officer', null),
  (91, 'does', 'task-force-operations-officer', null),
  (91, 'supervises_command', 'task-force-commander', null),
  (91, 'leads', 'task-force-commander', null),
  (91, 'consulted', 'escort-commander', null),
  (91, 'informed', 'fleet-executive-officer', null),
  (92, 'does', 'signaller', null),
  (92, 'supervises_command', 'lead-signaller', null),
  (92, 'leads', 'fleet-duty-officer', null),
  (92, 'consulted', 'fleet-intelligence-officer', null),
  (92, 'informed', 'task-force-commander', null),
  (93, 'does', 'task-force-operations-officer', null),
  (93, 'supervises_command', 'task-force-commander', null),
  (93, 'leads', 'task-force-commander', null),
  (93, 'consulted', 'senior-medical-officer', null),
  (93, 'consulted', 'senior-flight-commander', null),
  (93, 'informed', 'commanding-officer', null),
  (94, 'does', 'pilot', null),
  (94, 'supervises_command', 'flight-leader', null),
  (94, 'leads', 'flight-commander', null),
  (94, 'consulted', 'sensor-operator', null),
  (94, 'informed', 'task-force-commander', null),
  (95, 'does', 'pilot', 'medevac-pilot'),
  (95, 'supervises_command', 'flight-leader', null),
  (95, 'leads', 'flight-commander', null),
  (95, 'consulted', 'medic', 'sar-medic'),
  (95, 'consulted', 'security-lead', null),
  (95, 'informed', 'task-force-commander', null),
  (96, 'does', 'medic', 'sar-medic'),
  (96, 'supervises_command', 'lead-medic', null),
  (96, 'supervises_technical', 'medical-officer', null),
  (96, 'leads', 'lead-medic', null),
  (96, 'informed', 'commanding-officer', null),
  (97, 'does', 'engineer', null),
  (97, 'supervises_command', 'lead-engineer', null),
  (97, 'leads', 'commanding-officer', null),
  (97, 'consulted', 'quartermaster', null),
  (97, 'consulted', 'boatswain', null),
  (97, 'informed', 'task-force-commander', null),
  (98, 'does', 'task-force-operations-officer', null),
  (98, 'supervises_command', 'task-force-commander', null),
  (98, 'leads', 'task-force-commander', null),
  (98, 'consulted', 'lead-medic', null),
  (98, 'informed', 'fleet-duty-officer', null),
  (99, 'does', 'instructor', null),
  (99, 'supervises_command', 'chief-instructor', null),
  (99, 'leads', 'chief-instructor', null),
  (99, 'consulted', 'task-force-operations-officer', null),
  (99, 'informed', 'fleet-executive-officer', null),
  (100, 'does', 'instructor', null),
  (100, 'supervises_command', 'chief-instructor', null),
  (100, 'leads', 'chief-instructor', null),
  (101, 'does', 'instructor', null),
  (101, 'supervises_command', 'chief-instructor', null),
  (101, 'leads', 'instructor', null),
  (102, 'does', 'instructor', null),
  (102, 'supervises_technical', 'chief-instructor', null),
  (102, 'leads', 'instructor', null),
  (102, 'consulted', 'commanding-officer', null),
  (103, 'does', 'pilot', null),
  (103, 'supervises_command', 'flight-leader', null),
  (103, 'leads', 'instructor', null),
  (104, 'does', 'instructor', null),
  (104, 'supervises_command', 'chief-instructor', null),
  (104, 'leads', 'chief-instructor', null),
  (104, 'informed', 'executive-officer', null),
  (105, 'does', 'instructor', null),
  (105, 'supervises_command', 'chief-instructor', null),
  (105, 'leads', 'chief-instructor', null),
  (105, 'informed', 'fleet-executive-officer', null),
  (105, 'informed', 'commanding-officer', null),
  (106, 'does', 'task-force-intelligence-officer', null),
  (106, 'supervises_command', 'task-force-executive-officer', null),
  (106, 'supervises_technical', 'fleet-intelligence-officer', null),
  (106, 'leads', 'task-force-commander', null),
  (106, 'consulted', 'fleet-intelligence-officer', null),
  (106, 'informed', 'task-force-operations-officer', null),
  (107, 'does', 'task-force-operations-officer', null),
  (107, 'supervises_command', 'task-force-commander', null),
  (107, 'leads', 'task-force-commander', null),
  (107, 'consulted', 'senior-flight-commander', null),
  (107, 'consulted', 'escort-commander', null),
  (107, 'consulted', 'gunnery-officer', null),
  (107, 'informed', 'fleet-commander', null),
  (108, 'does', 'task-force-operations-officer', null),
  (108, 'supervises_command', 'task-force-commander', null),
  (108, 'leads', 'task-force-commander', null),
  (108, 'consulted', 'commanding-officer', null),
  (108, 'consulted', 'senior-flight-commander', null),
  (109, 'does', 'task-force-commander', null),
  (109, 'supervises_command', 'fleet-commander', null),
  (109, 'leads', 'task-force-commander', null),
  (109, 'consulted', 'commanding-officer', null),
  (109, 'consulted', 'senior-flight-commander', null),
  (109, 'informed', 'fleet-duty-officer', null),
  (110, 'does', 'gunnery-officer', null),
  (110, 'supervises_command', 'commanding-officer', null),
  (110, 'leads', 'task-force-commander', null),
  (110, 'consulted', 'senior-flight-commander', null),
  (110, 'consulted', 'escort-commander', null),
  (111, 'does', 'pilot', 'strike-pilot'),
  (111, 'supervises_command', 'flight-leader', null),
  (111, 'leads', 'flight-commander', null),
  (111, 'consulted', 'senior-flight-commander', null),
  (111, 'informed', 'task-force-commander', null),
  (112, 'does', 'task-force-commander', null),
  (112, 'leads', 'task-force-commander', null),
  (112, 'consulted', 'task-force-intelligence-officer', null),
  (112, 'consulted', 'senior-flight-commander', null),
  (112, 'informed', 'fleet-duty-officer', null),
  (113, 'does', 'task-force-intelligence-officer', null),
  (113, 'supervises_command', 'task-force-executive-officer', null),
  (113, 'supervises_technical', 'fleet-intelligence-officer', null),
  (113, 'leads', 'task-force-commander', null),
  (113, 'consulted', 'commanding-officer', null),
  (113, 'informed', 'fleet-intelligence-officer', null),
  (114, 'does', 'task-force-operations-officer', null),
  (114, 'supervises_command', 'task-force-commander', null),
  (114, 'leads', 'task-force-commander', null),
  (114, 'consulted', 'fleet-commander', null),
  (114, 'consulted', 'task-force-intelligence-officer', null),
  (114, 'informed', 'commanding-officer', null),
  (115, 'does', 'escort-commander', null),
  (115, 'supervises_command', 'task-force-commander', null),
  (115, 'leads', 'task-force-commander', null),
  (115, 'consulted', 'commanding-officer', null),
  (115, 'consulted', 'security-lead', null),
  (115, 'informed', 'senior-flight-commander', null),
  (116, 'does', 'signaller', null),
  (116, 'supervises_command', 'executive-officer', null),
  (116, 'supervises_technical', 'signals-officer', null),
  (116, 'leads', 'commanding-officer', null),
  (116, 'consulted', 'task-force-intelligence-officer', null),
  (116, 'informed', 'task-force-commander', null),
  (117, 'does', 'security', null),
  (117, 'supervises_command', 'security-lead', null),
  (117, 'supervises_technical', 'security-officer', null),
  (117, 'leads', 'commanding-officer', null),
  (117, 'consulted', 'medic', 'field-medic'),
  (117, 'informed', 'task-force-commander', null),
  (118, 'does', 'pilot', null),
  (118, 'supervises_command', 'flight-leader', null),
  (118, 'leads', 'flight-commander', null),
  (118, 'consulted', 'senior-flight-commander', null),
  (118, 'informed', 'task-force-commander', null),
  (119, 'does', 'task-force-intelligence-officer', null),
  (119, 'supervises_command', 'task-force-executive-officer', null),
  (119, 'leads', 'task-force-commander', null),
  (119, 'consulted', 'signaller', null),
  (119, 'informed', 'fleet-intelligence-officer', null),
  (120, 'does', 'sensor-operator', null),
  (120, 'supervises_command', 'executive-officer', null),
  (120, 'leads', 'executive-officer', null),
  (120, 'informed', 'commanding-officer', null),
  (120, 'informed', 'task-force-commander', null),
  (121, 'does', 'task-force-intelligence-officer', null),
  (121, 'supervises_command', 'task-force-executive-officer', null),
  (121, 'leads', 'task-force-commander', null),
  (121, 'consulted', 'signaller', null),
  (121, 'informed', 'commanding-officer', null),
  (122, 'does', 'signaller', null),
  (122, 'supervises_command', 'executive-officer', null),
  (122, 'supervises_technical', 'signals-officer', null),
  (122, 'leads', 'commanding-officer', null),
  (122, 'consulted', 'task-force-intelligence-officer', null),
  (122, 'informed', 'task-force-commander', null),
  (123, 'does', 'task-force-commander', null),
  (123, 'leads', 'task-force-commander', null),
  (123, 'consulted', 'commanding-officer', null),
  (123, 'consulted', 'task-force-intelligence-officer', null),
  (123, 'informed', 'fleet-duty-officer', null),
  (124, 'does', 'task-force-commander', null),
  (124, 'leads', 'task-force-commander', null),
  (124, 'consulted', 'commanding-officer', null),
  (124, 'consulted', 'senior-flight-commander', null),
  (124, 'consulted', 'escort-commander', null),
  (124, 'informed', 'fleet-duty-officer', null),
  (125, 'does', 'commanding-officer', null),
  (125, 'supervises_command', 'task-force-commander', null),
  (125, 'leads', 'commanding-officer', null),
  (125, 'consulted', 'gunnery-officer', null),
  (125, 'informed', 'task-force-commander', null),
  (126, 'does', 'helm', null),
  (126, 'supervises_command', 'officer-of-the-watch', null),
  (126, 'leads', 'commanding-officer', null),
  (126, 'consulted', 'gunnery-officer', null),
  (126, 'consulted', 'navigator', null),
  (126, 'informed', 'task-force-commander', null),
  (127, 'does', 'fire-controller', null),
  (127, 'supervises_command', 'gunnery-officer', null),
  (127, 'leads', 'gunnery-officer', null),
  (127, 'consulted', 'sensor-operator', null),
  (127, 'informed', 'commanding-officer', null),
  (128, 'does', 'gunner', null),
  (128, 'supervises_command', 'lead-gunner', null),
  (128, 'supervises_technical', 'chief-gunner', null),
  (128, 'leads', 'lead-gunner', null),
  (128, 'informed', 'gunnery-officer', null),
  (129, 'does', 'gunner', 'point-defence-gunner'),
  (129, 'supervises_command', 'lead-gunner', null),
  (129, 'leads', 'fire-controller', null),
  (129, 'informed', 'gunnery-officer', null),
  (130, 'does', 'gunner', 'torpedo-operator'),
  (130, 'supervises_command', 'lead-gunner', null),
  (130, 'supervises_technical', 'gunnery-officer', null),
  (130, 'leads', 'commanding-officer', null),
  (130, 'consulted', 'fire-controller', null),
  (130, 'informed', 'task-force-commander', null),
  (131, 'does', 'gunner', 'loader'),
  (131, 'supervises_command', 'gunner', 'torpedo-operator'),
  (131, 'leads', 'lead-gunner', null),
  (131, 'informed', 'fire-controller', null),
  (132, 'does', 'pilot', null),
  (132, 'supervises_command', 'flight-leader', null),
  (132, 'leads', 'flight-commander', null),
  (132, 'consulted', 'air-controller', null),
  (132, 'consulted', 'senior-flight-commander', null),
  (132, 'informed', 'task-force-commander', null),
  (132, 'informed', 'commanding-officer', null),
  (133, 'does', 'senior-flight-commander', null),
  (133, 'supervises_command', 'task-force-commander', null),
  (133, 'leads', 'senior-flight-commander', null),
  (133, 'consulted', 'flight-commander', null),
  (133, 'informed', 'escort-commander', null),
  (134, 'does', 'task-force-commander', null),
  (134, 'leads', 'task-force-commander', null),
  (134, 'consulted', 'commanding-officer', null),
  (134, 'consulted', 'senior-flight-commander', null),
  (134, 'consulted', 'escort-commander', null),
  (134, 'informed', 'fleet-duty-officer', null),
  (135, 'does', 'signaller', null),
  (135, 'supervises_command', 'lead-signaller', null),
  (135, 'supervises_technical', 'senior-signals-officer', null),
  (135, 'leads', 'task-force-executive-officer', null),
  (135, 'informed', 'task-force-commander', null),
  (136, 'does', 'commanding-officer', null),
  (136, 'supervises_command', 'task-force-commander', null),
  (136, 'leads', 'commanding-officer', null),
  (136, 'consulted', 'gunnery-officer', null),
  (136, 'informed', 'task-force-commander', null),
  (137, 'does', 'security', null),
  (137, 'supervises_command', 'security-lead', null),
  (137, 'supervises_technical', 'security-officer', null),
  (137, 'leads', 'commanding-officer', null),
  (137, 'consulted', 'medic', 'field-medic'),
  (137, 'consulted', 'task-force-intelligence-officer', null),
  (137, 'informed', 'task-force-commander', null),
  (138, 'does', 'security', null),
  (138, 'supervises_command', 'security-lead', null),
  (138, 'supervises_technical', 'security-officer', null),
  (138, 'leads', 'security-lead', null),
  (138, 'consulted', 'executive-officer', null),
  (138, 'informed', 'commanding-officer', null),
  (139, 'does', 'security', null),
  (139, 'supervises_command', 'security-lead', null),
  (139, 'supervises_technical', 'master-at-arms', null),
  (139, 'leads', 'security-lead', null),
  (139, 'consulted', 'lead-gunner', null),
  (139, 'informed', 'commanding-officer', null),
  (140, 'does', 'engineer', null),
  (140, 'supervises_command', 'lead-engineer', null),
  (140, 'leads', 'commanding-officer', null),
  (140, 'consulted', 'helm', null),
  (140, 'informed', 'task-force-commander', null),
  (141, 'does', 'security', null),
  (141, 'supervises_command', 'security-lead', null),
  (141, 'supervises_technical', 'security-officer', null),
  (141, 'leads', 'security-lead', null),
  (141, 'consulted', 'commanding-officer', null),
  (141, 'consulted', 'medic', null),
  (141, 'informed', 'task-force-commander', null),
  (142, 'does', 'security', null),
  (142, 'supervises_command', 'security-lead', null),
  (142, 'leads', 'commanding-officer', null),
  (142, 'consulted', 'quartermaster', null),
  (142, 'consulted', 'boatswain', null),
  (142, 'consulted', 'task-force-intelligence-officer', null),
  (142, 'informed', 'task-force-commander', null),
  (143, 'does', 'medic', 'field-medic'),
  (143, 'supervises_command', 'lead-medic', null),
  (143, 'leads', 'lead-medic', null),
  (143, 'consulted', 'security-lead', null),
  (143, 'informed', 'executive-officer', null),
  (144, 'does', 'medic', null),
  (144, 'supervises_command', 'lead-medic', null),
  (144, 'supervises_technical', 'chief-medic', null),
  (144, 'leads', 'lead-medic', null),
  (144, 'informed', 'executive-officer', null),
  (145, 'does', 'pilot', 'medevac-pilot'),
  (145, 'supervises_command', 'flight-leader', null),
  (145, 'supervises_technical', 'senior-medical-officer', null),
  (145, 'leads', 'senior-medical-officer', null),
  (145, 'consulted', 'commanding-officer', null),
  (145, 'consulted', 'lead-medic', null),
  (145, 'informed', 'task-force-commander', null),
  (146, 'does', 'executive-officer', null),
  (146, 'supervises_command', 'commanding-officer', null),
  (146, 'leads', 'executive-officer', null),
  (146, 'consulted', 'task-force-logistics-officer', null),
  (146, 'informed', 'task-force-commander', null),
  (147, 'does', 'commanding-officer', null),
  (147, 'supervises_command', 'task-force-commander', null),
  (147, 'leads', 'commanding-officer', null),
  (147, 'consulted', 'executive-officer', null),
  (147, 'informed', 'task-force-commander', null),
  (147, 'informed', 'fleet-duty-officer', null),
  (148, 'does', 'task-force-logistics-officer', null),
  (148, 'supervises_command', 'task-force-executive-officer', null),
  (148, 'leads', 'task-force-executive-officer', null),
  (148, 'consulted', 'commanding-officer', null),
  (148, 'consulted', 'quartermaster', null),
  (148, 'informed', 'task-force-commander', null),
  (149, 'does', 'task-force-commander', null),
  (149, 'supervises_command', 'fleet-commander', null),
  (149, 'leads', 'task-force-commander', null),
  (149, 'consulted', 'commanding-officer', null),
  (149, 'consulted', 'senior-flight-commander', null),
  (150, 'does', 'flight-commander', null),
  (150, 'supervises_command', 'senior-flight-commander', null),
  (150, 'leads', 'flight-commander', null),
  (150, 'consulted', 'lead-medic', null),
  (150, 'informed', 'task-force-commander', null),
  (151, 'does', 'pilot', 'medevac-pilot'),
  (151, 'supervises_command', 'flight-leader', null),
  (151, 'leads', 'flight-commander', null),
  (151, 'consulted', 'medic', 'sar-medic'),
  (151, 'informed', 'commanding-officer', null),
  (152, 'does', 'engineer', null),
  (152, 'supervises_command', 'lead-engineer', null),
  (152, 'supervises_technical', 'chief-engineer', null),
  (152, 'leads', 'engineering-officer', null),
  (152, 'informed', 'commanding-officer', null),
  (153, 'does', 'commanding-officer', null),
  (153, 'supervises_command', 'task-force-commander', null),
  (153, 'leads', 'task-force-commander', null),
  (153, 'consulted', 'engineering-officer', null),
  (153, 'consulted', 'task-force-logistics-officer', null),
  (153, 'informed', 'escort-commander', null),
  (154, 'does', 'task-force-logistics-officer', null),
  (154, 'supervises_command', 'task-force-executive-officer', null),
  (154, 'leads', 'task-force-commander', null),
  (154, 'consulted', 'commanding-officer', null),
  (154, 'consulted', 'escort-commander', null),
  (154, 'informed', 'fleet-duty-officer', null),
  (155, 'does', 'task-force-executive-officer', null),
  (155, 'leads', 'task-force-executive-officer', null),
  (155, 'informed', 'fleet-duty-officer', null),
  (156, 'does', 'executive-officer', null),
  (156, 'supervises_command', 'commanding-officer', null),
  (156, 'leads', 'commanding-officer', null),
  (156, 'consulted', 'coxswain', null),
  (156, 'consulted', 'lead-gunner', null),
  (156, 'consulted', 'lead-engineer', null),
  (156, 'informed', 'task-force-commander', null),
  (157, 'does', 'signaller', null),
  (157, 'supervises_command', 'lead-signaller', null),
  (157, 'leads', 'task-force-executive-officer', null),
  (157, 'informed', 'fleet-executive-officer', null),
  (158, 'does', 'task-force-executive-officer', null),
  (158, 'supervises_command', 'task-force-commander', null),
  (158, 'leads', 'task-force-commander', null),
  (158, 'consulted', 'signals-officer', null),
  (159, 'does', 'executive-officer', null),
  (159, 'supervises_command', 'commanding-officer', null),
  (159, 'leads', 'commanding-officer', null),
  (159, 'informed', 'task-force-commander', null),
  (160, 'does', 'task-force-commander', null),
  (160, 'leads', 'task-force-commander', null),
  (160, 'consulted', 'commanding-officer', null),
  (160, 'consulted', 'senior-flight-commander', null),
  (160, 'informed', 'fleet-duty-officer', null),
  (161, 'does', 'signals-officer', null),
  (161, 'supervises_command', 'task-force-executive-officer', null),
  (161, 'supervises_technical', 'senior-signals-officer', null),
  (161, 'leads', 'task-force-executive-officer', null),
  (161, 'consulted', 'senior-signals-officer', null),
  (162, 'does', 'signaller', null),
  (162, 'supervises_command', 'lead-signaller', null),
  (162, 'supervises_technical', 'signals-officer', null),
  (162, 'leads', 'signals-officer', null),
  (162, 'informed', 'commanding-officer', null),
  (163, 'does', 'commanding-officer', null),
  (163, 'supervises_command', 'task-force-commander', null),
  (163, 'leads', 'commanding-officer', null),
  (163, 'consulted', 'executive-officer', null),
  (163, 'informed', 'task-force-commander', null),
  (164, 'does', 'task-force-commander', null),
  (164, 'leads', 'task-force-commander', null),
  (164, 'consulted', 'commanding-officer', null),
  (164, 'consulted', 'task-force-intelligence-officer', null),
  (164, 'informed', 'fleet-duty-officer', null),
  (165, 'does', 'gunnery-officer', null),
  (165, 'supervises_command', 'commanding-officer', null),
  (165, 'leads', 'commanding-officer', null),
  (165, 'consulted', 'sensor-operator', null),
  (165, 'informed', 'task-force-commander', null),
  (166, 'does', 'commanding-officer', null),
  (166, 'supervises_command', 'task-force-commander', null),
  (166, 'leads', 'task-force-commander', null),
  (166, 'consulted', 'executive-officer', null),
  (166, 'consulted', 'master-at-arms', null),
  (166, 'informed', 'fleet-executive-officer', null),
  (167, 'does', 'signaller', null),
  (167, 'supervises_command', 'executive-officer', null),
  (167, 'leads', 'task-force-commander', null),
  (167, 'consulted', 'task-force-intelligence-officer', null),
  (167, 'informed', 'commanding-officer', null),
  (168, 'does', 'task-force-commander', null),
  (168, 'leads', 'task-force-commander', null),
  (168, 'consulted', 'commanding-officer', null),
  (168, 'consulted', 'senior-flight-commander', null),
  (168, 'informed', 'fleet-duty-officer', null),
  (169, 'does', 'fleet-duty-officer', null),
  (169, 'supervises_command', 'fleet-executive-officer', null),
  (169, 'leads', 'fleet-duty-officer', null),
  (169, 'consulted', 'task-force-commander', null),
  (169, 'consulted', 'fleet-intelligence-officer', null),
  (169, 'informed', 'fleet-commander', null);

insert into public.standing_task_parts (task_id, part, role_id, qualification_id)
select k.id, m.part, r.id, q.id
from matrix_parts m
join public.standing_tasks k on k.sort_order = m.number
join public.fleet_roles r on r.slug = m.role
left join public.qualifications q on q.code = m.speciality and q.speciality_of_role_id = r.id;

-- ---------------------------------------------------------------------------
-- Audit log
-- ---------------------------------------------------------------------------

create trigger situations_audit after insert or update or delete on public.situations
  for each row execute function app.audit();
create trigger standing_tasks_audit after insert or update or delete on public.standing_tasks
  for each row execute function app.audit();
create trigger standing_task_parts_audit after insert or update or delete on public.standing_task_parts
  for each row execute function app.audit();

-- ---------------------------------------------------------------------------
-- Privileges: nothing by default, then only what each rule needs
-- ---------------------------------------------------------------------------

grant all on public.situations, public.standing_tasks, public.standing_task_parts to service_role;

grant select on public.situations, public.standing_tasks, public.standing_task_parts to authenticated;

-- Only an admin's rule lets these through.
grant insert, update, delete on public.situations, public.standing_tasks, public.standing_task_parts to authenticated;

-- ---------------------------------------------------------------------------
-- Access rules
-- ---------------------------------------------------------------------------

alter table public.situations enable row level security;
alter table public.standing_tasks enable row level security;
alter table public.standing_task_parts enable row level security;

create policy "The fleet reads the situations" on public.situations
  for select to authenticated using ((select app.is_serving()) or (select app.is_staff()));
create policy "Admins add situations" on public.situations
  for insert to authenticated with check ((select app.has_role('admin')));
create policy "Admins change situations" on public.situations
  for update to authenticated
  using ((select app.has_role('admin'))) with check ((select app.has_role('admin')));
create policy "Admins remove situations" on public.situations
  for delete to authenticated using ((select app.has_role('admin')));

create policy "The fleet reads the standing tasks" on public.standing_tasks
  for select to authenticated using ((select app.is_serving()) or (select app.is_staff()));
create policy "Admins add standing tasks" on public.standing_tasks
  for insert to authenticated with check ((select app.has_role('admin')));
create policy "Admins change standing tasks" on public.standing_tasks
  for update to authenticated
  using ((select app.has_role('admin'))) with check ((select app.has_role('admin')));
create policy "Admins remove standing tasks" on public.standing_tasks
  for delete to authenticated using ((select app.has_role('admin')));

create policy "The fleet reads who has a part in each task" on public.standing_task_parts
  for select to authenticated using ((select app.is_serving()) or (select app.is_staff()));
create policy "Admins add parts" on public.standing_task_parts
  for insert to authenticated with check ((select app.has_role('admin')));
create policy "Admins change parts" on public.standing_task_parts
  for update to authenticated
  using ((select app.has_role('admin'))) with check ((select app.has_role('admin')));
create policy "Admins remove parts" on public.standing_task_parts
  for delete to authenticated using ((select app.has_role('admin')));
