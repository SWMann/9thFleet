-- The seven courses the fleet needs at launch: a base qualification for each of
-- the six trades open at stage 1, and the instructor qualification, which the
-- syllabus already holds. Each base course is drafted from its role card's
-- "Qualified means" line, for command to edit under Fleet admin, Training.

insert into public.qualifications (code, name, description) values
  ('base-helm',      'Base Helm',      'Flies the ship from the helm: start-up, leaving and entering a hangar or dock, holding station and laying the main gun.'),
  ('base-engineer',  'Base Engineer',  'Keeps the ship running: power states, fuses, fire, component repair and where the spares are.'),
  ('base-gunner',    'Base Gunner',    'Mans a turret under fire control: closing up, weapons states, engaging the target called and reporting ammunition.'),
  ('base-signaller', 'Base Signaller', 'Works the ship''s nets: controlling a busy net, relaying between nets, hailing a contact and keeping a timed log.'),
  ('base-medic',     'Base Medic',     'Runs the medical bay: beds stocked, respawns set, casualties treated to return to duty and reported in the set format.'),
  ('base-pilot',     'Base Pilot',     'Flies from the deck: launch and recovery by the deck procedure, formation, and the net by the voice procedure.');

-- Each trade builds on branch training. The signaller's builds on Net controller,
-- and each speciality builds on the base qualification of its trade.
update public.qualifications q set requires_qualification_id = r.id
from (values
  ('base-helm', 'navy-crew'),
  ('base-engineer', 'navy-crew'),
  ('base-gunner', 'navy-crew'),
  ('base-signaller', 'net-controller'),
  ('base-medic', 'navy-crew'),
  ('base-pilot', 'navy-crew')
) as v (code, requires)
join public.qualifications r on r.code = v.requires
where q.code = v.code;

update public.qualifications q set requires_qualification_id = base.id
from public.fleet_roles r
join public.qualifications base on base.code = 'base-' || r.slug
where q.speciality_of_role_id = r.id and q.requires_qualification_id is null;

insert into public.lessons (qualification_id, sort_order, name, description)
select q.id, v.n, v.name, v.description
from (values
  ('base-helm', 1, 'Start-up and checks', 'The start-up checklist run unprompted, and reporting the ship ready.'),
  ('base-helm', 2, 'Hangars and docks', 'Leaving and entering a hangar or a dock without damage, on the controller''s calls.'),
  ('base-helm', 3, 'Holding station', 'Keeping a set station on another ship through turns and changes of speed.'),
  ('base-helm', 4, 'Helm orders and the main gun', 'Answering helm orders, and bringing the main gun onto a target the Fire Controller calls.'),
  ('base-helm', 5, 'Assessed passage', 'Start-up, departure, station-keeping and return, assessed by an instructor.'),
  ('base-engineer', 1, 'Power states', 'Setting the power state the bridge orders, and reporting it set.'),
  ('base-engineer', 2, 'Fuses and components', 'Finding and replacing a blown fuse, and repairing a damaged component with the right tool and spares.'),
  ('base-engineer', 3, 'Fire', 'Putting out a fire, and reporting it out.'),
  ('base-engineer', 4, 'Spares and stowage', 'Where every spare is stowed, and what to check before sailing.'),
  ('base-engineer', 5, 'Assessed damage drill', 'A damage drill worked from the first report to the ship ready again, assessed by an instructor.'),
  ('base-gunner', 1, 'Closing up', 'Reaching the turret and reporting ready within the close-up time.'),
  ('base-gunner', 2, 'Weapons states and release', 'The weapons states, and never firing before release.'),
  ('base-gunner', 3, 'Engaging the target called', 'Taking a target indication, engaging that target and no other, and ceasing fire at once on the call.'),
  ('base-gunner', 4, 'Ammunition and reports', 'Reporting ammunition, stoppages and damage in the set form.'),
  ('base-gunner', 5, 'Assessed shoot', 'A shoot under fire control from close-up to cease fire, assessed by an instructor.'),
  ('base-signaller', 1, 'A busy net', 'Controlling a busy net by the voice procedure without losing a message.'),
  ('base-signaller', 2, 'Relays', 'Relaying an order between two nets word for word.'),
  ('base-signaller', 3, 'Hailing a contact', 'Hailing a contact by the script, and reporting the answer.'),
  ('base-signaller', 4, 'The timed log', 'Keeping a timed log that the after-action report can be written from.'),
  ('base-signaller', 5, 'Assessed watch', 'A watch on the ship''s nets through an exercise, assessed by an instructor.'),
  ('base-medic', 1, 'Before sailing', 'The beds stocked, and every member''s respawn set.'),
  ('base-medic', 2, 'Treating a casualty', 'Assessing and treating a casualty to the point of return to duty.'),
  ('base-medic', 3, 'Casualty reports', 'Reporting casualties in the set format, and keeping the count.'),
  ('base-medic', 4, 'The medical bay in action', 'Taking several casualties in order of need, and saying when the bay is full.'),
  ('base-medic', 5, 'Assessed casualty drill', 'A casualty drill from the first report to the return to duty, assessed by an instructor.'),
  ('base-pilot', 1, 'The deck procedure', 'Launching and recovering by the deck procedure, on the controller''s calls.'),
  ('base-pilot', 2, 'Formation', 'Joining, holding and leaving a formation.'),
  ('base-pilot', 3, 'The net in flight', 'Answering on the net by the voice procedure while flying.'),
  ('base-pilot', 4, 'Emergencies', 'What to do and what to say when the ship is damaged, lost or out of fuel.'),
  ('base-pilot', 5, 'Assessed sortie', 'A sortie from launch to recovery, assessed by an instructor.')
) as v (code, n, name, description)
join public.qualifications q on q.code = v.code;
