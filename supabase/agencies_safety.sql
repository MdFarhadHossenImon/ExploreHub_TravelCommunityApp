-- Travel agencies (verified by an admin), their tour packages, trip booking requests,
-- and traveler safety ratings for places (with a separate score for women).

-- ---------- agencies ----------
create table if not exists public.agencies (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null unique references public.profiles(id) on delete cascade,
  name text not null check (char_length(name) between 2 and 80),
  about text not null default '',
  base text not null default '',            -- city / country
  areas text not null default '',           -- where they run trips
  phone text not null,
  email text not null default '',
  website text not null default '',
  license_no text not null default '',      -- trade licence / tourism board registration
  logo_url text,
  women_led boolean not null default false,       -- owned or run by women
  women_only_tours boolean not null default false, -- runs trips only for women
  female_guides boolean not null default false,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  review_note text,
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.agencies enable row level security;
drop policy if exists "approved agencies are public" on public.agencies;
create policy "approved agencies are public" on public.agencies for select using (status = 'approved' or owner_id = auth.uid() or is_admin());
drop policy if exists "owner applies" on public.agencies;
create policy "owner applies" on public.agencies for insert with check (owner_id = auth.uid() and status = 'pending' and reviewed_by is null);
drop policy if exists "owner edits" on public.agencies;
create policy "owner edits" on public.agencies for update using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists "owner removes" on public.agencies;
create policy "owner removes" on public.agencies for delete using (owner_id = auth.uid());

-- Owners can't approve themselves: status and review fields only change through review_agency().
create or replace function public.agencies_guard() returns trigger language plpgsql set search_path to 'public' as $$
begin
  -- Only app users are limited; the dashboard / service role and admins can change the status.
  if current_user not in ('authenticated', 'anon') or is_admin() then return new; end if;
  if new.status is distinct from old.status or new.reviewed_by is distinct from old.reviewed_by or new.reviewed_at is distinct from old.reviewed_at then
    -- an owner may only send a rejected application back for review
    if not (old.status = 'rejected' and new.status = 'pending') then
      new.status := old.status; new.reviewed_by := old.reviewed_by; new.reviewed_at := old.reviewed_at;
    end if;
  end if;
  return new;
end $$;
drop trigger if exists agencies_guard on public.agencies;
create trigger agencies_guard before update on public.agencies for each row execute function public.agencies_guard();

create or replace function public.review_agency(agency uuid, approve boolean, note text default null)
returns void language plpgsql security definer set search_path to 'public' as $$
declare a agencies;
begin
  if not is_admin() then raise exception 'not allowed'; end if;
  update agencies set status = case when approve then 'approved' else 'rejected' end, review_note = note, reviewed_by = auth.uid(), reviewed_at = now()
    where id = agency returning * into a;
  if a.id is null then raise exception 'agency not found'; end if;
  insert into notifications (user_id, kind, title, body, actor_id, target_type, target_id)
  values (a.owner_id, 'app',
          case when approve then 'Your agency is verified' else 'Agency verification not approved' end,
          case when approve then a.name || ' now shows the Verified agency badge. Add your tour packages so travelers can book.' else coalesce(note, 'Please check your details and apply again.') end,
          auth.uid(), 'agency', a.id::text);
end $$;

-- ---------- tour packages ----------
create table if not exists public.agency_tours (
  id uuid primary key default gen_random_uuid(),
  agency_id uuid not null references public.agencies(id) on delete cascade,
  title text not null check (char_length(title) between 3 and 120),
  place_id text,                            -- ExploreHub place, if any
  destination text not null default '',
  days int not null default 1 check (days between 1 and 60),
  price numeric not null default 0 check (price >= 0),   -- per person, USD (shown in taka)
  start_dates date[] not null default '{}',
  max_people int not null default 12 check (max_people between 1 and 500),
  women_only boolean not null default false,
  meeting_point text not null default '',
  itinerary text[] not null default '{}',   -- one line per day
  includes text[] not null default '{}',
  excludes text[] not null default '{}',
  cancellation text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists agency_tours_agency on public.agency_tours(agency_id);
create index if not exists agency_tours_place on public.agency_tours(place_id);
alter table public.agency_tours enable row level security;
drop policy if exists "tours of approved agencies are public" on public.agency_tours;
create policy "tours of approved agencies are public" on public.agency_tours for select using (
  exists (select 1 from agencies a where a.id = agency_id and (a.status = 'approved' or a.owner_id = auth.uid() or is_admin())));
drop policy if exists "approved owner manages tours" on public.agency_tours;
create policy "approved owner manages tours" on public.agency_tours for all using (
  exists (select 1 from agencies a where a.id = agency_id and a.owner_id = auth.uid()))
  with check (exists (select 1 from agencies a where a.id = agency_id and a.owner_id = auth.uid() and a.status = 'approved'));

-- ---------- booking requests ----------
alter table public.bookings drop constraint if exists bookings_status_check;
alter table public.bookings add constraint bookings_status_check check (status in ('Requested', 'Upcoming', 'Completed', 'Cancelled'));

create table if not exists public.tour_bookings (
  id uuid primary key default gen_random_uuid(),
  tour_id uuid not null references public.agency_tours(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  start_date date not null,
  people int not null default 1 check (people between 1 and 50),
  phone text not null,
  note text not null default '',
  total numeric not null default 0,
  status text not null default 'requested' check (status in ('requested', 'confirmed', 'declined', 'cancelled')),
  agency_note text,
  booking_id uuid references public.bookings(id) on delete set null,
  created_at timestamptz not null default now()
);
create index if not exists tour_bookings_tour on public.tour_bookings(tour_id);
alter table public.tour_bookings enable row level security;
drop policy if exists "traveler or agency reads" on public.tour_bookings;
create policy "traveler or agency reads" on public.tour_bookings for select using (
  user_id = auth.uid() or exists (select 1 from agency_tours t join agencies a on a.id = t.agency_id where t.id = tour_id and a.owner_id = auth.uid()));
-- No insert / update policies: requests go through request_tour(), answers through answer_tour_booking().

-- Book: checks the tour, works out the total, adds it to My bookings and tells the agency.
create or replace function public.request_tour(tour uuid, start_on date, people int, phone text, note text default '')
returns uuid language plpgsql security definer set search_path to 'public' as $$
#variable_conflict use_variable
declare t agency_tours; a agencies; b uuid; tb uuid;
begin
  if auth.uid() is null then raise exception 'Please sign in first'; end if;
  select * into t from agency_tours where id = tour and active;
  if t.id is null then raise exception 'This trip is no longer available'; end if;
  select * into a from agencies where id = t.agency_id and status = 'approved';
  if a.id is null then raise exception 'This agency is not verified'; end if;
  if a.owner_id = auth.uid() then raise exception 'You cannot book your own trip'; end if;
  if people < 1 or people > t.max_people then raise exception 'Choose between 1 and % people', t.max_people; end if;
  if start_on < current_date then raise exception 'Choose a future date'; end if;
  if coalesce(trim(phone), '') = '' then raise exception 'Add a phone number so the agency can reach you'; end if;
  insert into bookings (user_id, title, location, type, seed, ref, amount, start_date, end_date, status)
  values (auth.uid(), t.title, coalesce(nullif(t.destination, ''), a.base), 'tour', coalesce(t.place_id, 'tour'),
          'TR' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)), t.price * people, start_on, start_on + (t.days - 1), 'Requested')
  returning id into b;
  insert into tour_bookings (tour_id, user_id, start_date, people, phone, note, total, booking_id)
  values (t.id, auth.uid(), start_on, people, trim(phone), coalesce(note, ''), t.price * people, b)
  returning id into tb;
  insert into notifications (user_id, kind, title, body, actor_id, target_type, target_id)
  values (a.owner_id, 'app', 'New trip booking request',
          (select coalesce(name, 'A traveler') from profiles where id = auth.uid()) || ' wants to book ' || t.title || ' for ' || people || ' on ' || to_char(start_on, 'DD Mon YYYY') || '.',
          auth.uid(), 'tour_booking', tb::text);
  return tb;
end $$;

-- Agency confirms or declines; the traveler's booking and notifications follow.
create or replace function public.answer_tour_booking(req uuid, confirm boolean, note text default null)
returns void language plpgsql security definer set search_path to 'public' as $$
#variable_conflict use_variable
declare r tour_bookings; t agency_tours;
begin
  select * into r from tour_bookings where id = req;
  select * into t from agency_tours where id = r.tour_id;
  if r.id is null or not exists (select 1 from agencies a where a.id = t.agency_id and a.owner_id = auth.uid()) then raise exception 'not allowed'; end if;
  if r.status = 'cancelled' then raise exception 'The traveler cancelled this request'; end if;
  update tour_bookings set status = case when confirm then 'confirmed' else 'declined' end, agency_note = note where id = req;
  update bookings set status = case when confirm then 'Upcoming' else 'Cancelled' end where id = r.booking_id;
  insert into notifications (user_id, kind, title, body, actor_id, target_type, target_id)
  values (r.user_id, 'app', case when confirm then 'Trip booking confirmed' else 'Trip booking declined' end,
          t.title || case when confirm then ' is confirmed for ' || to_char(r.start_date, 'DD Mon YYYY') || '.' else ' could not be booked.' end || coalesce(' ' || note, ''),
          auth.uid(), 'tour_booking', r.id::text);
end $$;

-- Traveler cancels their own request.
create or replace function public.cancel_tour_booking(req uuid)
returns void language plpgsql security definer set search_path to 'public' as $$
declare r tour_bookings;
begin
  select * into r from tour_bookings where id = req and user_id = auth.uid();
  if r.id is null then raise exception 'not allowed'; end if;
  update tour_bookings set status = 'cancelled' where id = req;
  update bookings set status = 'Cancelled' where id = r.booking_id;
end $$;

-- ---------- place safety ----------
create table if not exists public.place_safety (
  place_id text not null,
  user_id uuid not null references public.profiles(id) on delete cascade,
  overall int not null check (overall between 1 and 5),
  women int check (women between 1 and 5),     -- how safe it felt for women
  night int check (night between 1 and 5),     -- after dark
  tags text[] not null default '{}',
  note text not null default '' check (char_length(note) <= 500),
  updated_at timestamptz not null default now(),
  primary key (place_id, user_id)
);
alter table public.place_safety enable row level security;
-- Each person reads only their own rating; everyone sees the averages in place_safety_summary.
drop policy if exists "safety ratings are public" on public.place_safety;
drop policy if exists "read own rating" on public.place_safety;
create policy "read own rating" on public.place_safety for select using (user_id = auth.uid());
drop policy if exists "rate own" on public.place_safety;
create policy "rate own" on public.place_safety for insert with check (user_id = auth.uid());
drop policy if exists "edit own" on public.place_safety;
create policy "edit own" on public.place_safety for update using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists "delete own" on public.place_safety;
create policy "delete own" on public.place_safety for delete using (user_id = auth.uid());

-- Runs as the view owner so it can average everyone's ratings; it exposes only averages and tag counts.
create or replace view public.place_safety_summary as
select place_id,
       count(*)::int as ratings,
       round(avg(overall)::numeric, 1) as overall,
       round(avg(women)::numeric, 1) as women,
       count(women)::int as women_ratings,
       round(avg(night)::numeric, 1) as night,
       (select array_agg(tag order by n desc) from (select unnest(tags) tag, count(*) n from place_safety s2 where s2.place_id = s.place_id group by 1 order by 2 desc limit 6) x) as top_tags
from place_safety s
group by place_id;

grant select on public.place_safety_summary to anon, authenticated;
grant execute on function public.request_tour(uuid, date, int, text, text) to authenticated;
grant execute on function public.answer_tour_booking(uuid, boolean, text) to authenticated;
grant execute on function public.cancel_tour_booking(uuid) to authenticated;
grant execute on function public.review_agency(uuid, boolean, text) to authenticated;
