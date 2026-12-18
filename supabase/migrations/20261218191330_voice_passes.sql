-- Voice access: a member takes a join code for an event's voice room from the
-- event's page. The database decides who may take one and when, and keeps a
-- line for each code given out. The site then signs the code with the voice
-- service's key, which never reaches the database or the browser.
--
-- The rules:
--   the event is announced;
--   the member is attending with a place, or runs the event;
--   a code can be taken from an hour before the start until the event ends;
--   a code stops working an hour after the event's planned end.

create table public.voice_passes (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  member_id uuid not null references public.members (id) on delete cascade,
  issued_at timestamptz not null default now(),
  expires_at timestamptz not null
);
create index voice_passes_event_idx on public.voice_passes (event_id, member_id);
create index voice_passes_member_idx on public.voice_passes (member_id);

create function app.guard_voice_pass() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  event public.events%rowtype;
  ends timestamptz;
begin
  select * into event from public.events e where e.id = new.event_id;
  if not found then
    raise exception 'That event does not exist.' using errcode = '42501';
  end if;
  ends := event.starts_at + make_interval(mins => event.duration_minutes);
  new.issued_at := now();
  new.expires_at := ends + interval '1 hour';
  if app.is_trusted_context() then
    return new;
  end if;
  -- Refused first, so that nothing below can tell an outsider anything.
  if not app.is_serving() then
    raise exception 'Voice access is for serving members.' using errcode = '42501';
  end if;
  if new.member_id is distinct from me then
    raise exception 'A join code is taken by the member it is for.' using errcode = '42501';
  end if;
  if event.state <> 'announced' then
    raise exception 'Join codes are given for an announced event that has not closed.' using errcode = '42501';
  end if;
  if not app.runs_event(new.event_id) and not exists (
    select 1 from public.attendance a
    where a.event_id = new.event_id and a.member_id = me and a.reply = 'attending' and a.place = 'in'
  ) then
    raise exception 'Join codes are for members attending with a place. Reply to the event first.' using errcode = '42501';
  end if;
  if now() < event.starts_at - interval '1 hour' then
    raise exception 'Join codes are given from one hour before the start.' using errcode = '42501';
  end if;
  if now() > ends then
    raise exception 'The event has ended, so its voice room is closed.' using errcode = '42501';
  end if;
  return new;
end;
$$;

create trigger voice_passes_guard before insert on public.voice_passes
  for each row execute function app.guard_voice_pass();
create trigger voice_passes_audit after insert or delete on public.voice_passes
  for each row execute function app.audit();

alter table public.voice_passes enable row level security;

grant select on public.voice_passes to authenticated;
grant insert (event_id, member_id) on public.voice_passes to authenticated;
grant all on public.voice_passes to service_role;

create policy "See your own join codes, or all of an event's as staff or whoever runs it" on public.voice_passes
  for select to authenticated
  using ((select app.is_serving()) and (member_id = (select auth.uid()) or (select app.is_staff()) or app.runs_event(event_id)));
create policy "Take a join code for yourself" on public.voice_passes
  for insert to authenticated
  with check ((select app.is_serving()) and member_id = (select auth.uid()));
