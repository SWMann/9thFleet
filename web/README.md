# 9th Fleet website

The fleet's site. The public pages say what the fleet is, what it expects, and how joining works.
Members and applicants sign in with Discord and see their own record. It is a
[Next.js](https://nextjs.org) app deployed on Vercel.

## Run it

You need [Node.js](https://nodejs.org) 22 or newer.

```
cd web
npm install
npm run dev
```

Then open http://localhost:3000.

## Check it

| Command | What it checks |
| --- | --- |
| `npm run typecheck` | Types |
| `npm run lint` | Code style and common mistakes |
| `npm run build` | That every page builds |
| `npm test` | Rules that need no browser. The format of formatted text: what is written reads back the same, and nothing that could run is kept. The service record: lengths of time, time at a rank across posts, and what each change of status and grade is called. The responsibility matrix: who carries a role that does not exist yet, and which tasks are a role's at each stage |
| `npm run e2e` | The whole site in a real browser: signing in, the member pages, applying and the staff pages. Run `npm run build` first |

GitHub runs all five on every push that touches `web/` or the database migrations.

The browser tests do not touch Discord or the live database. They need a browser:
`npx playwright-core install chromium`. There are two, and they use different stand-ins for Supabase:

| Test | Stand-in | What it is for |
| --- | --- | --- |
| `e2e/sign-in.mjs` | `e2e/mock-supabase.mjs`, which answers from memory | Sign-in, cookies, redirects, the member's record, the order of battle and what is sent to be counted |
| `e2e/recruiting.mjs` | `e2e/supabase-with-database.mjs`, which runs the real migrations in an in-memory PostgreSQL | The ranks, roles and manual pages, applying, the staff pages, operations, the admin pages and the logs, against the database's real rules |

Write new tests the second way. A refusal in that test is the database's own refusal, so the test
fails if the site and the rules ever disagree. The stand-in understands only the kinds of query the
site makes today and refuses anything else, so a new kind of query shows up as a failed test.

## Sign-in

| Address | What it does |
| --- | --- |
| `/sign-in` | The button that sends you to Discord |
| `/auth/discord` | Where the button posts. It answers with a redirect to Discord |
| `/auth/callback` | Where Discord sends you back. It turns Discord's one-time code into a session |
| `/profile` | Your record: status, service, rank, post, your names, and for a serving member the qualifications they hold and the times they were mentioned |
| `/order-of-battle` | Every unit and post, who holds each, what is vacant and what opens later. For the serving fleet |
| `/operations` | Training and operation nights: the orders, the roll, stand-ins, the attendance return and the after-action report. For the serving fleet. Command drafts events, and instructors draft the types open to them. An event can be copied, and can repeat weekly. Its force is chosen from a chart of the order of battle, which draws each unit with its symbol or picture, its posts and who fills them, and adds up what the units added bring. It says who it is open to, how many places it has and what it needs to go ahead. Its orders carry a plan: objectives, tasks, a timeline in the reader's own time, ships, a comms plan, reading, and numbered amendments that those attending acknowledge. An event can teach a qualification, which an instructor signs off for those who pass. Its report records how each objective turned out, losses and mentions. A type of event can need command's approval before it is announced. Command can set an opposing force against an event, which the side being exercised cannot see. A member can take one event away as a calendar file, and an announcement can be posted to Discord. An event's page and its editor are tabs of cards, and the address says which tab is shown. Each unit taking part has a task, and a level says who reads it: everyone, the unit, its leaders or its commander |
| `/apply` | The application form, and the state of your application once it is sent |
| `/staff/applications` | For staff: the applications, their answers, interview notes and the decision. An admin opens and closes recruitment here |
| `/admin` | For the people who run the fleet: its figures. See Admin pages below |
| `/ranks` | Every grade and its rank name in each service, read from the database. Open to everyone |
| `/roles` | The areas of work, the roles in each, and a page for each role: what it is, what it does, what it needs, where it leads and the ships it is found on. Read from the database, where an admin keeps them. Open to everyone. It never shows who holds a post |
| `/manual` | The fleet manual: the doctrine volumes that have been reviewed, section by section. Open to everyone |
| `/credits` | Who took each picture on the site, and its licence |
| `/privacy` | What the site records about visitors, members, people who send a piracy report and players the fleet names, who can read it and how to have it removed. Change it whenever the logging, the sign-in, the report line or the hostile list changes |
| `/routine-orders` | Routine orders: numbered, dated notices from command to the serving fleet, each drafted by the site from the fleet's record and issued by command. Members mark each issue as read. See Routine orders below |
| `/training` | The syllabus: each qualification as a course of lessons, with the reader's own progress. An instructor signs lessons off and awards qualifications from here; command edits the syllabus at `/admin/training`. See Training records below |
| `/ships` | The fleet board: the register summed by model, with what is ready, in claim and not, the seats aboard what is ready, and who owns what; narrowed by kind, by role and to what is ready. Each row leads to `/ships/models/<slug>`, the model's page: what it is and does, how it is crewed, and the fleet's hulls of it. `/ships/models` lists every model by kind. Members manage their own hulls on their record's Ships tab; command manages any at `/admin/ships`. See The ship register below |
| `/piracy` | The public report line: anyone may tell the fleet about piracy, without signing in. It says plainly that it is not an emergency line. Command reads the reports at `/admin/piracy`. See The piracy report line below |
| `/calendar/<key>.ics` | A member's calendar feed, for a calendar app. The key in the address is the member's own, made by the database; no session. See Four small things below |
| `/profile/record.pdf` | The signed-in member's own service record as a PDF |
| `/operations/lessons` | The lessons log: what every after-action report says to keep and to change, latest first, for the serving fleet |
| `/operations/matrix` | Who does what: the types of operation, the situations, and the spine of tasks every operation shares, each task with the role that does it, supervises it, leads it and is consulted and told. `/operations/types/<key>` is one type and its own tasks; `/operations/situations/<slug>` is one situation and its drill. For the serving fleet. See The responsibility matrix below |
| `/admin/returns` | The monthly strength and readiness returns the database records on the first of each month. Command |
| `/visit` | Not a page. A public page posts its address here once it has been read, to be counted |
| `/menu` | The menu as a page, for a browser that is not running scripts |

How it is kept safe:

- **The database decides.** The site holds no secret key. It acts as the signed-in person, and the
  database's own rules decide what they can see and change. See [`supabase/`](../supabase/README.md).
- **The session is in cookies that scripts cannot read.** Only the server talks to the database.
- **Every page and action checks the session again.** `proxy.ts` sends signed-out visitors to
  sign-in, but that is a convenience, not the lock.
- **Two more cookies hold no secret, and scripts can read them.** `nf_signed_in` tells the menu to
  offer "Your record" instead of "Sign in". `nf_tier` tells it whether to offer the admin pages. It
  lasts ten minutes, so a new role shows in the menu within ten minutes. Both are hints. Neither
  opens anything.
- **Leaving the site is done with a plain form and a plain redirect.** A Server Action that
  redirects to another site leaves the page's router pointing there, and in Safari the button then
  stops working after Back. Use a route handler for anything that sends the visitor elsewhere.

The site finds the database through two settings, which the Supabase integration on Vercel provides:
`NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`. Both are public values. To
run against the database on your own computer, copy `.env.example` to `.env.local` and fill them in.

One more setting is optional, and it is a secret: `DISCORD_ANNOUNCE_WEBHOOK`, the address of a
webhook on the Discord channel where events are announced. Anyone who has it can post to that
channel, so it is set in the Vercel project and nowhere else. It never goes in this repository, in a
file that is committed, or in a variable whose name starts with `NEXT_PUBLIC_`. With it set, the
site posts once when an event is announced: the type, the title, the date and time, and a link. The
orders stay behind sign-in. Without it, nothing is posted. If Discord does not answer, the event is
still announced and whoever announced it is told to tell the fleet themselves.

Three more are optional and belong together: `LIVEKIT_URL`, `LIVEKIT_API_KEY` and
`LIVEKIT_API_SECRET`, the address and key of the voice service the fleet's voice app connects to.
The secret can make a join code for any room, so like the webhook it is set in the Vercel project
and nowhere else, and never under a name that starts with `NEXT_PUBLIC_`. With all three set, a
member attending an announced event with a place, and whoever runs it, can take a join code on the
event's page from one hour before the start until its planned end. The database decides who may
take one and keeps a line for each (`voice_passes`); the site signs the code and shows it once. A
code opens that event's room only, and stops working an hour after the planned end. Without the
settings, the page says the operation commander will send the codes, made by hand as in
`voice/README.md`.

Two things are set in the Supabase dashboard, under Authentication:

1. **Sign In / Providers.** Discord is switched on, with the Discord application's Client ID and
   Client Secret. The secret is typed in there and nowhere else.
2. **URL Configuration.** The Site URL is this site's address, and the same address followed by
   `/auth/callback` is in the list of Redirect URLs. Supabase refuses to send anyone back to an
   address that is not listed.

## Admin pages

The figures of the fleet, for the people who run it. A role decides which pages the site offers:

| Page | Who it is for | What it shows |
| --- | --- | --- |
| `/admin` | Staff, command and admins | Active strength against the stage, posts filled, and a list of what needs attention |
| `/admin/people` | Staff, command and admins | Everyone on the books, by status, service and grade, with qualifications and attendance. A name opens that member's service record, at `/admin/people/<id>` |
| `/admin/recruiting` | Staff, command and admins | How far applications get, how long decisions take, and which are still open |
| `/admin/operations` | Command and admins | Every event, turnout, late reports, and attendance member by member |
| `/admin/piracy` | Command and admins | The piracy reports sent through the public form: those that wait, and those handled or dismissed |
| `/admin/structure` | Admins | The editors: areas, roles, units, posts, qualifications, event types, and ranks and grades. See Editors below |
| `/admin/logs` | Admins | Everything that has happened: changes to records, sign-ins and sign-outs, anything refused or failed, and how often each public page is read |

An admin holds every role, so sees all of them. A role only counts while its holder is serving.

- **The tiers are in `lib/admin.ts`,** with every figure. The pages only lay the figures out.
- **The tiers are what the site offers, not the lock.** Every figure is read as the signed-in
  person, so the database's rules decide which rows come back.
- **The figures are counted from whole tables.** That suits a fleet of hundreds. Supabase returns at
  most a thousand rows to one request, so past that the counting moves into the database.
- **The charts are plain HTML,** in `components/admin/Charts.tsx`. Each is a table or a list, so it
  reads the same without its bars. Every bar of a chart is one blue, because gold is for things to
  press and green, amber and red are for states. The colours were checked for contrast and for
  colour-blind readers against the site's dark panels. Check any new colour the same way.

## The service record

A member's history, on the second tab of `/profile` for the member and at `/admin/people/<id>` for
staff, command and admins.

| Part | What it shows |
| --- | --- |
| Time served | How long in the post held now and at the rank held now, and events attended in the last 30 and 90 days |
| Posts held | Every post and duty, the rank it was held at, from when to when, and for how long |
| Standing and promotions | The day of each change of status, and of each change of grade made in a post |
| Events attended | Each event the member was on the return of, and whether they were present |
| Earned | Qualifications and mentions |

- **The rules are in `lib/record.ts`,** which reads nothing and is tested on its own by `npm test`.
  `lib/service-record.ts` reads the rows and `components/record/ServiceRecord.tsx` lays them out,
  the same for the member and for staff.
- **Time at a rank carries across posts.** A move to another post at the same grade, fewer than 30
  days after leaving the last, does not start the count again, because the database keeps a grade
  that long. An acting grade is not kept between posts, and it and the same grade held outright are
  counted apart.
- **The database decides who reads it.** A member is sent their own lines and staff are sent
  anyone's. A page that asked for someone else's would be sent none of their history: no post that
  was left, no day a status or grade changed, and no attendance.
- **What command wrote on an appointment** is shown to staff, and the database sends it to nobody
  else, the member included. It is read from `assignment_notes`, not from the appointment.
- **Lines are taken in the order the database wrote them,** whatever day each is dated, and no
  change is shown before the one it followed or outside the days its post was held.

## The hostile list

`/hostiles`, for the serving fleet. It is the list the rules of engagement point at: who may be
engaged, and who is only to be reported.

| Tab | Who sees it | What it holds |
| --- | --- | --- |
| Hostile | Everyone serving | Declared hostile organisations and individuals on the list today |
| Watch | Everyone serving | Names to report on contact and not engage |
| Put forward | Everyone serving | The form, and the reader's own names that wait. Command sees every name that waits, with the buttons to list or decline it |
| Past | Command, and whoever put a name forward | What was declined, lifted or has lapsed, with what command answered |

- **The rules are the database's.** `app/hostiles/actions.ts` sends each change and passes on the
  answer. `lib/hostile-form.ts` checks a form's fields first, reads nothing, and is tested by
  `npm test`.
- **Only the evidence is linked.** Evidence is kept as web addresses, one to a line. Each is
  checked when it is written, by the database, and again before it is drawn. A link opens in a new
  tab, passes nothing to the site it goes to, and is labelled with the whole of that site's name.
- **A link in what happened is read, not followed.** The action turns it into its words with its
  address after them, and the page draws it that way even if one was written straight to the
  database. A link cannot then say one place and lead to another.
- **Command is told on the admin overview** when a name waits for a decision, and when an entry
  will lapse within 14 days.
- **It is a members' page,** so it is in `MEMBER_PAGES` in `lib/supabase/proxy.ts` and in the
  matcher in `proxy.ts`. A new members' page goes in both.

## Routine orders

`/routine-orders`, for the serving fleet. Volume 2 has them weekly from stage 2, with the command
board's decisions published in the next issue.

- **The site drafts, command issues.** Command opens a draft and the database sets the period it
  records: from the end of the last issue to that moment, or for the first issue from the day the
  fleet's record began, or four weeks back if that is later. `draftFromRecord` in
  `lib/routine-orders.ts` then reads the record of that period and `composeRoutineOrders` in
  `lib/orders-form.ts` writes it into the draft as formatted text: appointments at the rank the
  post was taken up at, promotions, qualifications, who joined and left, operations held and
  ahead, names declared hostile or placed on watch, and strength, under free sections for
  command's own words, decisions and standing orders. Command edits the whole thing in the
  formatted-text editor and issues it.
- **What is in the period is what was recorded in it.** Where the database keeps the time a line
  was recorded (appointments, promotions, awards, changes of status), a line dated on the day of
  the last issue but recorded after it goes in the next. Where it keeps only the day (a post
  left), a line dated that day is listed again rather than missed. An event is listed under the
  issue for the period it started in, with its attendance once the return is made and "attendance
  return to come" until then. A lifted hostile-list entry is read by command and whoever put the
  name forward, so it is not published.
- **The draft fits the limit.** Each section lists `SECTION_LIMIT` lines at most and then says how
  many more there were and where to read them; if the whole draft would still overrun
  `BODY_LIMIT`, every section is cut further, down to a handful of lines.
- **The number, the date and the period are the database's.** An issue is numbered when it is
  issued, and never taken back. Command may correct its words afterwards, and the page says when
  that happened: the database moves `updated_at` only when the title or the orders change, so
  issuing and a save that changes nothing are not corrections. One draft at a time; a draft can be
  discarded.
- **Each member is named the way the editor names them,** as a mention kept by id, so a name still
  reads correctly after a rename. The rank in the label is the rank on the day of drafting, which
  is what a record should say. A name is written on one line whatever it holds, so a list stays a
  list. When a member's record is deleted, every issue that named them says "a former member".
- **Who has read it.** A member marks an issue as read, for themselves, once. Command sees who
  has and who has not. The list page counts the serving readers of the latest `COUNTED_ISSUES`
  issues only, reading the marks a page at a time, since they outgrow one reply as the issues
  mount up; an issue's own page counts them for any issue. A member is told of an unread issue at
  the top of their record and of the operations page. The admin overview tells command when a
  draft is waiting and when the next issue is due.
- **It is a members' page,** so it is in `MEMBER_PAGES` in `lib/supabase/proxy.ts` and in the
  matcher in `proxy.ts`.

## Training records

`/training`, for the serving fleet. Each qualification is a course of lessons, drafted from the
doctrine and edited by command at `/admin/training`.

- **A lesson is signed off by an instructor, in their own name, never their own,** at a training
  evolution or one to one. At an event that teaches a course, the event's Report tab lists each
  member who was there with the course's lessons beside them, and an "Award it" box for anyone
  who has now passed every lesson; the database checks the roll as it does for an award. One to
  one, the instructor chooses a member at `/training#sign-off` and ticks the lessons. A course
  that requires another waits for it; `lib/training.ts` reads the syllabus and the passes, and
  `app/training/actions.ts` does the signing.
- **The award is a separate step.** Once every lesson is passed the member appears under
  "Awaiting the award" for every instructor, and on the admin overview, and an instructor awards
  the qualification. The database checks the course's prerequisite on the award as on the
  lessons. A course with no lessons is awarded on the instructor's word alone. A commission is
  the commissioning board's decision, which an instructor who is also command records.
- **A sign-off is withdrawn by the instructor who gave it,** until the qualification is awarded.
  After that only the award can be taken back, by staff, as before, and taking it back takes the
  course's passes with it: the member trains again. A pass whose instructor's record has been
  deleted can be withdrawn by nobody through the site; the SQL editor can.
- **Who sees what.** A member sees their own passes, on `/training` and under "In training" on
  their record; instructors, staff and command see everyone's, and staff see a member's courses
  in progress on their record page. The syllabus itself is for the serving fleet and staff.
- **Command edits the syllabus:** the lessons of each course, their order and what each course
  requires first. A lesson someone has passed cannot be removed, only renamed or moved. The
  qualifications themselves are still an admin's, under Structure.
- **It is a members' page,** so it is in `MEMBER_PAGES` in `lib/supabase/proxy.ts` and in the
  matcher in `proxy.ts`.

## The ship register and readiness

For the serving fleet. Ships are member-owned for now, so the register is each member's own
hulls, which the fleet can see; command may register a hull for anyone or as the fleet's, and
correct any entry.

- **The fleet board** (`/ships`) is the register summed by model, read-only: hulls, how many are
  ready, in claim and not, the seats aboard what is ready (by the standard template), and the
  owners. Chips narrow it by kind, by role and to what is ready (`?kind=`, `?role=`, `?ready=1`);
  `lib/ships-board.ts` sums and narrows, with tests. Above it, the tiles count by kind and a line
  counts seats aboard what is ready against how many are serving. A model nobody owns is not on
  the board.
- **Models.** Every hull is one of the ship models an admin keeps under Structure (`ship_models`:
  name, maker, kind, crew, whether it can be flown yet). The seed list is the hulls that could be
  flown when it was written, with crew sizes from the game's own specifications; command adds what
  it lacks. Nobody registers a model marked not flyable. `/ships/models` lists them by kind,
  narrowed by role; `/ships/models/<slug>` is one model's page: what it is and does, its crew
  templates, and the fleet's hulls of it.
- **Roles.** A kind says what a model is; its roles say what it does for the fleet, and a model
  may have several, one of them primary (`ship_roles`, an admin's sheet under Structure, seeded
  with eleven; `ship_model_roles`, command's, from the model's section of `/admin/ships`). The
  seed classifies every model once for command to correct. The database keeps exactly one primary
  per model: the first role given is it, a new primary steps the old down, and taking the primary
  away hands it to the first of the rest.
- **Crew templates** (`/admin/ships`, command). Each model has a standard template and may have
  variants. A template is a crew as a captain would brief it: departments of command's own
  choosing (`crew_template_groups`), and stations, each a role of the order of battle with a
  count, a name of its own where the role alone is vague (Turret gunner and Remote weapons
  operator are both Gunner stations), how many of it are needed to sail (the minimum watch bill),
  a line on what it does aboard this model, and a stand-in (another station of the same template
  that covers it when empty). A template says where it comes from: a section of the manual, or who
  approved a variant. The seed gives the Idris its 25 in seven departments with Volume 1's eight to
  sail and the Navigator as the backup helm, the corvettes and gunships their escort crews, and
  single-seat fighters a pilot. Command edits a template on one screen (`TemplateEditor.tsx`,
  which sends the whole crew; `lib/crew-form.ts` reads and checks it, with tests; `saveCrew` in
  `app/ships/actions.ts` works out what changed), and copies any template into a model as a new
  variant. `lib/ships.ts` reads them. The model's page shows the crew by department with the
  seats and the watch bill, and tells the reader which stations they could fill: they hold a post
  of the role, they hold the qualifications a post of it asks for, what they would still need, or
  the role is filled by appointment alone (`CrewTemplateView.tsx`, `fitFor` in `lib/ships.ts`).
- **Your ships.** A member's own hulls are on their record under a Ships tab
  (`app/profile/YourShips.tsx`): the register form, and each hull with its marks, Change and
  Remove. Command has the fleet's own hulls, a form to register for anyone, and every serving
  member's hulls by owner with the same tools at `/admin/ships` (a hull whose owner is not
  serving is kept but not shown, as on the board). The hull card is
  `components/ships/HullCard.tsx`.
- **Standing readiness.** An owner marks each ship ready, not ready or in claim; the database
  dates the mark. In claim means lost with a claim pending: it counts as not ready everywhere and
  ends only when the owner, or command, marks the hull again, ready or not ready; the three marks
  are one choice. A change to the hull's details (the Change form) leaves its claim standing.
  A ship marked not ready or in claim is withdrawn from every
  event it was offered for whose roll is still open; where the roll has closed, the offer stands
  and the event's Ships tab shows the ship as down, so that whoever runs it knows. A hull whose
  owner has left the serving fleet is left off the register and its counts until they are back.
- **Per event.** The plan's Ships part names what the event needs by model and count
  (`event_ships.model_id`, `count`; the `ship` text is filled from the model and follows a
  rename). A line typed as words before the list existed keeps them until a model is chosen. On
  an announced event, an owner who is attending offers the ready ships they will bring from the
  Ships tab, until the roll closes; command offers the fleet's hulls whether or not they are
  attending themselves. The tab shows offered against wanted, counted by model, with a model's
  offered hulls shared out across the plan lines that name it; the seats aboard what is offered
  by station, against how many of those attending can fill it (they hold a post of that role, or
  the qualifications a post of it asks for); and the member's own ready ships to offer. Someone
  no longer attending brings nothing of their own. The admin overview tells command when a roll
  has closed short of a hull the plan needs. The reads that grow with the fleet (the hulls, the
  notes, attendees' awards and posts) are paged, as the routine orders' marks are.
- **A note on a ship** is the owner's and command's. The log records that one was written, not
  what it said.
- **It is a members' page,** so it is in `MEMBER_PAGES` in `lib/supabase/proxy.ts` and in the
  matcher in `proxy.ts`.

## The responsibility matrix

For the serving fleet. The Fleet Commander's workbook of who does what on an operation night is
kept in the database, where an admin edits it under Structure. Nothing is written twice: a night
is the spine every operation shares, the module of its type, and whichever drills it throws up.

- **Roles.** The matrix's posts are the fleet's roles. Each says where it sits (fleet, task force,
  air group, ship, section, individual), whether an officer or a rating holds it, the stage it
  exists from, and the role that carries its tasks until then; chains run down to a role that
  exists at launch. These are on the role's public page. The matrix's Launch, Stage 2, Stage 3 and
  Fleet are the fleet's stages 1, 2, 3 and 4 and above.
- **Specialities.** A Torpedo Operator is a Gunner with particular kit, so a speciality is a
  qualification that names its base role (`qualifications.speciality_of_role_id`), not a role. A
  task may name one; until the speciality's own stage its tasks are the base role's. The training
  page lists specialities apart, and command writes their lessons like any course's.
- **Event types** carry what the matrix says of each: family, aim, the stage it opens at, what it
  needs, its minimum and typical force. The stage is told to the reader and does not stop anyone
  drafting a type sooner.
- **Situations** (`situations`): what can land on any operation, who calls it on the net and who
  owns it.
- **Standing tasks** (`standing_tasks`, with `standing_task_parts`). A task belongs to the spine,
  to one type's module or to one situation's drill, has a phase and an echelon, and names the
  role in each part: does, supervises (command), supervises (technical), leads, consulted,
  informed. "Standing" tells them from the tasks command writes for each unit of one event.
- **Reading it.** `lib/matrix-rules.ts` holds the rules, with tests: who carries a role at a
  stage, what a task resolves to, and which tasks are a role's. `lib/matrix.ts` reads the records
  as the member asking. Each page shows the fleet as it stands today, and its chips show it at
  each of the matrix's four sizes (`?stage=`).
- **A role's page** gains "On an operation night" for a serving reader: what the role does,
  supervises and leads today, including what it carries for a role that does not exist yet. A
  visitor is sent none of it, because the database sends the tasks to the serving fleet alone.
- **A model's page** says, for each station, how many tasks its role does or leads.
- **An event's page** has a Who does what tab: the spine and the module of the event's type, each
  part resolved to the role that holds it today and then to whoever is in a post of that role on
  the roll, a stand-in included. A post that exists and is empty is shown as unfilled, and is not
  passed up the chain: that is a matter for the stand-in rules. A draft has no roll, so it shows
  each post's holder as the plan.
- **Keeping it.** Under Structure an admin edits Situations and Standing tasks. Who has a part in
  a task is typed as the workbook writes it: role or speciality names, several separated by a
  semicolon and a space.
- **Old addresses.** The matrix's names replaced some of the first ones (Helmsman is Helm, the
  Fighters area is Pilot). `lib/moved.ts` sends a link to an old role or area address on to the
  new one.

## Four small things

- **The calendar feed.** A serving member makes themselves a calendar address on their record
  page (`FeedBox` in `app/profile/`), and subscribes to it from Google Calendar, Apple Calendar or
  Outlook. The address is `/calendar/<key>.ics`; the key is the database's (`calendar_keys`), 64
  hex characters, and a new one is made on request, which stops the old one. A calendar app has
  no session, so the route (`app/calendar/[key]/route.ts`) reads as nobody, with the key in an
  `x-feed-key` header, from the `calendar_feed` view, which reads as the database and sends only
  what the key earns: the announced events of the last 90 days and ahead, with the owner's own
  reply, and nothing at all for a key it does not know or whose owner has left. `lib/calendar.ts`
  writes the file; the per-event download at `/operations/<id>/calendar` uses the same writer.
  The feed is not in `MEMBER_PAGES` or the proxy matcher: it must work signed out.
- **The record as a PDF.** `/profile/record.pdf` (`app/profile/record.pdf/route.ts`) renders the
  signed-in member's own record with `@react-pdf/renderer` (`lib/record-pdf.tsx`), laid out like
  the record page: time served, posts held, standing and promotions, events attended,
  qualifications, courses in training, mentions. Text only, in the renderer's built-in fonts. The
  package is left external to the server bundle (`serverExternalPackages` in `next.config.ts`).
- **The lessons log.** `/operations/lessons` (`lib/lessons.ts`) gathers each after-action
  report's "what to keep" and "what to change" across every event, latest first, narrowed by
  event type. Nothing new is written: the report already holds them.
- **Monthly returns.** `/admin/returns` (`lib/returns.ts`) lists `fleet_returns`, which the
  database writes on the first of each month; see the database README.
- **Secondary duties have terms.** A duty runs three months from the day it began or was last
  renewed (`dutyTermEnds` in `lib/record.ts`). The record pages show each duty's term; the admin
  overview lists a term ending within a fortnight or ended; command renews a duty from the
  member's page under Fleet admin (`RenewDutyForm`), which is the site's first write to an
  appointment. Appointments themselves are still made in the SQL editor.

## The piracy report line

`/piracy` is the fleet's public request line. Anyone may send a report without signing in: their
handle in the game, where and when it happened, who did it if they know, what was done, and web
addresses of a screenshot or a clip. A report can be marked as happening now.

- **It is not an emergency line, and the page says so first.** Nobody is sent a message when a
  report arrives. Command is told on the admin overview and at the top of the operations page, so
  learns of one the next time one of them opens either.
- **Command alone reads a report,** at `/admin/piracy`. From one, command starts a hostile-list
  entry or drafts a Response event, marks the report handled or dismisses it with a word of what
  came of it, reopens it, or deletes it.
- **A stranger's words stay plain words.** A report is shown as the text that was typed: nothing
  in it is formatting or a link. Only the web addresses given as evidence are linked, each checked
  and labelled with its real site, as on the hostile list. When command starts an entry from a
  report, `fromPlainText` in `lib/rich/markdown.ts` writes the words so that the editor reads
  none of them as formatting.
- **Who sent a report stays with command, unless command passes it on.** The hostile list and an
  announced event are read by the whole serving fleet. So an entry or an event started from a
  report is filled in with what happened and where, and not with the sender's handle. The
  sender's own words and links are filled in, for command to rewrite: a link to the sender's own
  channel shows who they are, and the form says so to both of them.
- **A sender's address is never stored. A mark is, for a day.** `lib/piracy-sender.ts` works out a
  mark of four characters from the sender's network address and the day, and the action sends it
  with the report. The database never keeps the mark with a report. It keeps the mark, the day and
  a count in a table of its own, and deletes earlier days' marks whenever a report arrives. About
  65,000 addresses share each mark, and a sender's mark changes every day. There is no secret in
  it: someone with the database who suspects an address can test it against a day's marks.
- **The line has limits, and the database keeps them:** five reports a day from one sender, and
  ten an hour and thirty a day from everyone together. Reports are counted one at a time, so a
  burst cannot slip past. A hidden field that no person reaches catches a robot that fills in
  every field: it is told its report went, and nothing is sent.
- **The limit on one sender only binds the form, and the line can be held shut.** The database key
  in the page is public, as it must be, so someone can send reports to the database directly and
  choose their own mark. The limit on everyone together still holds them, but ten junk reports an
  hour keep the line full for as long as they are sent. Command sees the junk and deletes it,
  which frees the line. If it becomes a habit, the form needs a gate the site does not have yet.
- **Everyone behind one address shares a mark.** People on one network are one sender to the
  line, so the refusal says five reports have come "from your connection". Where the host sets no
  address at all, which Vercel always does, every sender would share one mark.
- **A report is read for twelve months.** After that the database sends it to nobody, command
  included, and deletes it the next time the line is used: when a report arrives, or command
  marks one. Deleting a report takes its words out of the log of changes too. An entry on the
  hostile list that was started from it stays, with whatever words command kept. `KEEP_MONTHS`
  in `lib/piracy-form.ts` is the number the pages say, and the migration holds the rule.
- **A stranger's words are not posted to Discord as a link.** A place may become an event's title.
  `lib/discord-text.ts` takes apart anything Discord would read as formatting, a mention or a
  link before an announcement is posted, and the form refuses a web address as a place.
- **The form's checks are in `lib/piracy-form.ts`,** which reads nothing and is tested by
  `npm test`. The database makes the same checks for itself.

## Editors

An admin keeps the fleet's structure on the site, at `/admin/structure`. Nothing about a role, an
area, a unit or a post is written in the code.

| Editor | What it keeps |
| --- | --- |
| Areas | The areas of work on the roles pages: name, address, group, picture, description and what to read |
| Roles | What each kind of work is: its summary, what it does, what it needs, what to read and the role it leads to; and its place in the matrix: where it sits, the stage it exists from and the role that carries its tasks until then |
| Units | The formations, ships and departments, each under the one above |
| Posts | The places in each unit: title, role, grades, whether a new member can be given it, and what it needs on top of its role |
| Qualifications | What members earn in training, and which of them is a speciality of a role |
| Event types | The kinds of night the fleet runs: who may draft each, its usual length and weapons state, its own names for the five sections of its orders, and what the matrix says of it: family, aim, the stage it opens at, what it needs and its minimum and typical force |
| Situations | What can land on any operation, who calls it on the net and who owns it |
| Standing tasks | The matrix's tasks: the spine, each type's module and each situation's drill, with who has a part in each |
| Ranks and grades | What each service calls a grade, and what a member at that grade usually does |

- **A role is a record of its own.** Gunner is one role, on every ship. A post is one place for that
  work and has a role, so the role's page lists the ships it is found on.
- **Each editor is a sheet in `lib/structure.ts`:** a table and a list of fields. One editor,
  `app/admin/structure/Editor.tsx`, draws every sheet from its list. To make another column
  editable, add a field to its sheet. To make another kind of record editable, add a sheet, and a
  migration for its table, its rules and its `app.audit()` trigger.
- **Only the fields that changed are sent,** so the log shows what changed and a save that changes
  nothing writes no line.
- **The database has the last word.** Only an admin's changes get through. A post takes its kind
  from its role. A role keeps its kind while it has posts, and its steps cannot run in a circle. A
  post that someone has held cannot be removed, and neither can a type of event that has events. The
  18 grades, their codes and their order are fixed.
- **A picture is chosen from the ones the site has.** A new picture still has to be added to
  `lib/pictures.ts` with its credit.

## Formatted text

The long text fields take formatting: an event's orders, tasks, amendments, report and opposing-force
plan, application answers, interview notes, and the short descriptions in the editors. A field's
words are kept as Markdown in the same column that held plain text, so nothing written before had
to change.

- **The format** is in `lib/rich/format.ts`. It is a small Markdown with three things of the fleet's
  own: a mention of a member, unit or post, a call-out box, and a time in UTC that each reader also
  sees in their own time. It has no pictures, no HTML, no tables and no code blocks.
- **Reading and writing it** is `lib/rich/markdown.ts`. Whatever is not part of the format is kept as
  the words that were typed. An address that is not a page of this site, a web page or an email
  address is never kept as a link.
- **Reading never fails.** Text nested deeper than anyone writes by hand, or anything else the reader
  stumbles on, is read as its plain words. Lists and quotes inside one another are kept to six deep.
- **Showing it** is `components/rich/Rich.tsx`. Every element on the page is one that file chose to
  draw. Nothing a writer typed is ever put on the page as HTML. Use `Rich` for a block of text and
  `RichLine` for text that sits in a line of the page, such as a role's summary. Where formatting
  cannot be shown, such as a log line or a page's description, use `plainText`.
- **Editing it** is `components/rich/RichField.tsx`. It starts as the plain field, which works with
  no scripts, and the editor takes its place once it has loaded. The plain field stays in the form
  and is kept in step, so a form's action reads the same thing either way. Give it `line` for a
  short description: bold, italic and links, and nothing that makes a block.
- **The editor never costs a field its words.** If it cannot show every word the field held, or
  fails, it steps aside and the plain field carries on. A field that is only looked at is left
  exactly as it was stored. The conversion to and from the editor's own document is
  `lib/rich/doc.ts`.
- **What an editor offers on a page**, beyond formatting, comes from `RichSourcesProvider`: who can
  be named with @, and what the / menu can drop in. A page with no provider offers formatting only.
  Mentions are offered on members' pages and never on a page a visitor can read. Where a page
  gives `Rich` the serving members, someone named is shown by the fleet's record of their name,
  whatever was typed.

A field kept as a list, one thing to a line, stays plain: a role's duties, what a unit brings, and
what to read.

To give another field formatting: use `RichField` in its form, show its text with `Rich` or
`RichLine`, and add its column to `FORMATTED` in `lib/logs.ts`.

## Logging

Everything that goes into the site is written down, and admins read it on one page, `/admin/logs`.
It is drawn from three places in the database:

| What | Where it is kept | Who writes it |
| --- | --- | --- |
| Every change to a record, with the row before and after | `audit_log` | The database, from a trigger on each table |
| Sign-ins, sign-outs, and anything refused or failed | `activity_log` | The site, as the person it is about. See `lib/activity.ts` |
| How many times each public page was read each day | `page_views` | The database, each time a page posts to `/visit` |

When you add something:

- **A new table** gets the `app.audit()` trigger in its migration, and its words in `describeChange`
  in `lib/logs.ts`. Until it has words it still shows, plainly.
- **A new action** needs nothing for the changes it makes. For the times it is turned down, give it a
  name in `attemptNames` in `lib/activity.ts`, then use `turnedDown` when the database answers with
  an error and `refused` when a change matched no row. A form that only needs correcting, such as a
  missing answer, is not logged.
- **A new page for a role** that no link offers to anyone else logs whoever reaches it anyway. The
  admin pages do this in `gate` in `lib/admin.ts`.
- **A new public page** is counted once its first part is in the list in `lib/visits.ts` and in
  `app.count_page_view` in the database. Keep the two in step. Member pages are never counted.

What is deliberately not kept: a visitor's address or browser, any cookie for counting, and which
pages a member reads. Page counts leave out robots that say what they are and browsers that ask not
to be tracked.

## Change the words

| To change | Edit |
| --- | --- |
| The fleet's name, flagship or the date recruitment opens | `lib/site.ts` |
| The front page | `app/page.tsx` |
| The standards page | `app/standards/page.tsx` |
| The ranks page | `app/ranks/`, and what it reads in `lib/ranks.ts`. The rank names themselves are in the database: change them at `/admin/structure/ranks` |
| A role's or an area's words, what a role needs and where it leads | On the site, at `/admin/structure` |
| How the roles pages are laid out | `app/roles/`, and what they read in `lib/roles.ts` |
| The groups the areas are filtered by, and what every member reads | `lib/areas.ts` |
| What an admin can edit, and each field's label and hint | `lib/structure.ts` |
| The fleet manual's words | The Markdown files in `content/manual/`. See Fleet manual below |
| The list of volumes, their state and the latest changes | `lib/manual.ts` |
| The joining page | `app/joining/page.tsx` |
| The sign-in page | `app/sign-in/page.tsx` |
| The order of battle page | `app/order-of-battle/page.tsx`, and what it reads in `lib/order-of-battle.ts` |
| The operations pages | `app/operations/`, and what they read in `lib/operations.ts` |
| Tabs on a page, and the cards inside them | `components/Tabs.tsx` and `components/Pane.tsx`. Every tab is on the page, and `?tab=` in the address says which is shown |
| How go or no-go is worked out, for the event's page and the admin pages | `lib/manning.ts` |
| What is posted to Discord when an event is announced | `lib/discord.ts` |
| The calendar file for one event | `app/operations/[id]/calendar/route.ts` |
| A unit's task, its levels and the words that say who reads it | `lib/tasks.ts`, and the forms in `app/operations/TaskForms.tsx`. The database decides who reads a task. The site only says it in words |
| The chart an event's force is chosen from | `app/operations/ForceChart.tsx`, with its sums in `lib/force.ts` and a symbol for each kind of unit in `components/UnitSymbol.tsx`. What a unit brings, and its picture, are kept by an admin at `/admin/structure/units` |
| The lists in an event's plan, and each one's fields | `planParts` in `lib/operations-form.ts`. One editor, `app/operations/PlanForms.tsx`, draws them all |
| The types of event | Nowhere in the code. An admin keeps them at `/admin/structure/event-types` |
| The weapons states, Volume 2's names for the order's five sections, and the event cycle | `lib/operations-form.ts` |
| The questions on the application form | `lib/application-form.ts` |
| The application page and the staff pages | `app/apply/` and `app/staff/applications/` |
| The member's record | `app/profile/page.tsx`, and what a member has earned in `lib/service-record.ts` |
| The admin pages | `app/admin/`, and the figures in `lib/admin.ts` |
| Which role opens which admin page | `lib/admin.ts` and the list of tabs in `components/admin/AdminHead.tsx` |
| How a line in the logs reads | `lib/logs.ts`, and the names of things people try in `lib/activity.ts` |
| The picture and colour of each type of log line | `lookIcons` in `app/admin/logs/page.tsx`, and the `log-kind-` colours in `app/globals.css`. The type's name is always written beside them |
| Formatted text: its format, how it is shown and how it is edited | `lib/rich/` and `components/rich/`. See Formatted text above |
| The site's icons, and the symbol for each kind of unit | `components/Icon.tsx` and `components/UnitSymbol.tsx`. An icon goes with words and never stands in for them |
| Routine orders | `app/routine-orders/`, the draft's wording in `lib/orders-form.ts`, and what is read for it in `lib/routine-orders.ts` |
| Training | `app/training/` and `app/admin/training/`, what is read in `lib/training.ts`, and the lesson form in `lib/training-form.ts` |
| Ships | `app/ships/` (the board and the model pages), `app/profile/YourShips.tsx`, `app/admin/ships/` (with the crew editor), `components/ships/` (the hull card and the crew view), what is read in `lib/ships.ts`, the board's sums in `lib/ships-board.ts`, the kinds in `lib/ship-kinds.ts`, the forms in `lib/ships-form.ts` and `lib/crew-form.ts`, and the Ships tab in `app/operations/[id]/page.tsx` |
| Calendar feed | `app/calendar/[key]/route.ts`, the file in `lib/calendar.ts`, the key in `lib/feed.ts` and `app/profile/FeedBox.tsx` |
| Record PDF | `app/profile/record.pdf/route.ts` and `lib/record-pdf.tsx` |
| Lessons log | `app/operations/lessons/` and `lib/lessons.ts` |
| Monthly returns | `app/admin/returns/` and `lib/returns.ts` |
| Duty terms | `dutyTermEnds` in `lib/record.ts`, the attention items in `lib/admin.ts`, and `app/admin/people/[id]/DutyTools.tsx` |
| The piracy report line | `app/piracy/` for the public form, `app/admin/piracy/` for command's page, and the checks, the limits' words and how long a report is kept in `lib/piracy-form.ts` |
| What the site says it records | `app/privacy/page.tsx` |
| The menu | `lib/menu.ts` |
| The pictures | `lib/pictures.ts`. See Pictures below |
| Colours and type | `app/globals.css` |

## Fleet manual

The manual is the doctrine, published volume by volume. Each published volume is one Markdown file
in `content/manual/`: a `#` title, an opening paragraph, then a `##` heading for each section and
`###` headings inside a section. Each section becomes a page, and its first sentence is shown as its
summary.

To publish a volume once the Fleet Commander has reviewed it:

1. Put its Markdown in `content/manual/`. Leave out the review notes, the byline and anything
   addressed to the reviewer: the manual speaks to every member.
2. In `lib/manual.ts`, set the volume's `state` to `reviewed`, set `dated`, and name the file.
3. Add a line to `changes` in the same file.

A volume marked `draft` gets a page that names it and shows none of its text. A `planned` volume has
no page. Links into the manual from elsewhere go through `sectionLink`, which stops the build if a
section has been renamed.

The roles pages group posts into areas with `lib/areas.ts`. A post that no rule there places lands
in "Other posts", so nothing is left off the site.

## Search engines

The site tells search engines to stay out until launch. On launch day, set the environment
variable `SITE_INDEXABLE` to `1` in the Vercel project and redeploy. The sign-in and member pages
stay closed to search engines after that.

## Design

A dark Navy page with gold for the things that matter, led by pictures: a picture across the top of
every page, with the words over it or beside it. The typeface is Titillium Web. The crest and the IX
roundel are drawn as outlines in `components/Crest.tsx`, so they need no font.

## Pictures

The pictures come from two places, and `lib/pictures.ts` lists every one with its source, its author
and its licence, and says which picture fills which place. `/credits` lists them all.

**Players' screenshots.** Star Citizen screenshots whose authors published them on Flickr under a
Creative Commons licence. The author is named in the corner of each picture, as the licences ask.
These can be cropped and sit behind a dark tint, so they are used for banners, tiles and the menu.

**The fan kit.** Wallpapers and the "Made by the Community" logo from Cloud Imperium's
[fan kit](https://robertsspaceindustries.com/en/fankit), used under its Fankit Agreement, which the
Fleet Commander accepted when he downloaded it. Its rules are stricter, and the site keeps them like
this:

- **A wallpaper is shown whole and as supplied.** It keeps its Star Citizen watermark, and is not
  cropped, tinted, faded, recoloured or flipped. Only its size changes. `Picture` and the style sheet
  do this for any picture whose `source` is `fankit`.
- **So a wallpaper only goes in a plain frame**, never behind words. The plain frames are `intro`,
  `work`, `route`, `officers` and `duty`.
- **The logo is in the footer of every page**, as supplied.
- **The agreement's notice is in the footer, word for word.** Do not reword it.
- **If the site's address changes, Cloud Imperium must be told**, at the address in the agreement.

To add or change a picture:

1. Put the file in `pictures/`, no wider than 1920 pixels.
2. Add it to `shots` in `lib/pictures.ts`: `shot(...)` for a player's screenshot with its author,
   title, page and licence, or `wallpaper(...)` for one from the fan kit.
3. Point a place in `pictures` at it. The credits page picks it up by itself.

Three rules for every picture, which are Cloud Imperium's for fan sites and the licences' for the
screenshots:

- **Only use a picture you may use.** That means your own screenshots, the fan kit under its
  agreement, or a picture whose licence allows it. Do not copy pictures from the RSI website or from
  other players without a licence.
- **No commercial use.** The licences bar it, and so does Cloud Imperium.
- **Keep both notices in the footer and the link to the official site.** The wording is Cloud
  Imperium's own.
