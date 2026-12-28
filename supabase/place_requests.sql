-- New places from travelers. A post tagged with a place that is not in the catalog creates one
-- request; an admin approves it into Explore or declines it. Safe to run again.

alter table public.posts add column if not exists location_address text check (char_length(location_address) <= 300);
alter table public.posts add column if not exists location_lat double precision check (location_lat between -90 and 90);
alter table public.posts add column if not exists location_lng double precision check (location_lng between -180 and 180);

create table if not exists public.place_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete set null,   -- first traveler who tagged it
  name text not null,
  country text not null,
  address text not null default '',
  lat double precision,
  lng double precision,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  place_id text references public.places(id) on delete set null,    -- set when approved
  review_note text,
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now()
);
create unique index if not exists place_requests_name on public.place_requests (lower(name), lower(country));
alter table public.posts add column if not exists place_request_id uuid references public.place_requests(id) on delete set null;
create index if not exists posts_place_request on public.posts(place_request_id);

alter table public.place_requests enable row level security;
revoke all on public.place_requests from anon, authenticated;
grant select on public.place_requests to authenticated;   -- written only by the functions below
drop policy if exists "own requests or admin" on public.place_requests;
create policy "own requests or admin" on public.place_requests for select to authenticated using (user_id = auth.uid() or is_admin());

-- Links a new post to its place or request. Private and group posts never create a request.
create or replace function public.link_post_place() returns trigger language plpgsql security definer set search_path to 'public' as $$
declare r place_requests; found_place text;
begin
  new.place_request_id := null;   -- never taken from the app
  if new.place_id is not null or new.location_name is null or new.location_country is null then return new; end if;
  new.location_name := btrim(new.location_name);
  new.location_country := btrim(new.location_country);

  select id into found_place from places
    where lower(name) = lower(new.location_name) and lower(country) = lower(new.location_country) order by popularity desc nulls last limit 1;
  if found_place is not null then new.place_id := found_place; return new; end if;

  if new.audience = 'private' or new.group_id is not null then return new; end if;

  insert into place_requests (user_id, name, country, address, lat, lng)
    values (new.user_id, new.location_name, new.location_country, coalesce(new.location_address, ''), new.location_lat, new.location_lng)
    on conflict (lower(name), lower(country)) do nothing returning * into r;
  if r.id is not null then
    insert into notifications (user_id, kind, title, body, actor_id, target_type, target_id)
      select a.user_id, 'place', 'New place request', r.name || ', ' || r.country, new.user_id, 'place_request', r.id::text from app_admins a;
  else
    select * into r from place_requests where lower(name) = lower(new.location_name) and lower(country) = lower(new.location_country);
    -- approved before, maybe under a corrected name
    if r.status = 'approved' and r.place_id is not null then new.place_id := r.place_id; end if;
  end if;
  new.place_request_id := r.id;
  return new;
end $$;
drop trigger if exists link_post_place on public.posts;
create trigger link_post_place before insert on public.posts for each row execute function public.link_post_place();

-- Approve: adds the place to Explore and tags every waiting post with it. Decline: posts keep the typed name.
create or replace function public.review_place_request(req uuid, approve boolean, note text default null,
  p_name text default null, p_country text default null, p_location text default null, p_category text default null,
  p_continent text default null, p_photo_post uuid default null, p_about text default null)
returns text language plpgsql security definer set search_path to 'public' as $$
declare r place_requests; pid text; photo text; v_name text; v_country text;
begin
  if not is_admin() then raise exception 'not allowed'; end if;
  select * into r from place_requests where id = req for update;
  if r.id is null then raise exception 'request not found'; end if;
  if r.status <> 'pending' then raise exception 'already reviewed'; end if;

  if approve then
    v_name := coalesce(nullif(btrim(p_name), ''), r.name);
    v_country := coalesce(nullif(btrim(p_country), ''), r.country);
    if p_category is null or p_category not in ('Heritage', 'Nature', 'Mountains', 'Beach', 'Lakes', 'City', 'Camp') then raise exception 'choose a category'; end if;
    -- the corrected name may already be in the catalog
    select id into pid from places where lower(name) = lower(v_name) and lower(country) = lower(v_country) order by popularity desc nulls last limit 1;
    if pid is null then
      -- only a public photo from a post waiting on this very request
      select media_url into photo from posts
        where id = p_photo_post and place_request_id = r.id and audience = 'public' and not is_video and media_url <> '';
      pid := 'user-' || replace(r.id::text, '-', '');
      insert into places (id, name, location, country, category, hub, about, address, lat, lng, maps_url, image_url, continent, popularity)
        values (pid, v_name, coalesce(nullif(btrim(p_location), ''), v_country), v_country, p_category, v_name, left(btrim(coalesce(p_about, '')), 2000), nullif(r.address, ''), r.lat, r.lng,
          case when r.lat is not null and r.lng is not null then 'https://www.google.com/maps/search/?api=1&query=' || r.lat || ',' || r.lng end,
          photo, p_continent, 1);
    end if;
    update posts set place_id = pid where place_request_id = r.id and place_id is null;
  end if;

  update place_requests set status = case when approve then 'approved' else 'rejected' end, place_id = pid,
    review_note = note, reviewed_by = auth.uid(), reviewed_at = now() where id = r.id;

  insert into notifications (user_id, kind, title, body, actor_id, target_type, target_id)
    select distinct p.user_id, 'place',
      case when approve then 'Your place is on Explore' else 'Place not added to Explore' end,
      case when approve then v_name || ' was added. Thanks for sharing it!' else r.name || ': ' || coalesce(nullif(btrim(note), ''), 'Your post still shows the place name.') end,
      auth.uid(), 'place', pid
    from posts p where p.place_request_id = r.id;
  return pid;
end $$;
revoke all on function public.link_post_place() from public, anon, authenticated;
revoke all on function public.review_place_request(uuid, boolean, text, text, text, text, text, text, uuid, text) from public, anon;
grant execute on function public.review_place_request(uuid, boolean, text, text, text, text, text, text, uuid, text) to authenticated;

-- Places travelers typed in before this existed.
insert into public.place_requests (user_id, name, country, created_at)
  select distinct on (lower(btrim(location_name)), lower(btrim(location_country))) user_id, btrim(location_name), btrim(location_country), created_at
  from public.posts where place_id is null and location_name is not null and location_country is not null and audience <> 'private' and group_id is null
  order by lower(btrim(location_name)), lower(btrim(location_country)), created_at
  on conflict (lower(name), lower(country)) do nothing;
update public.posts p set place_request_id = r.id from public.place_requests r
  where p.place_request_id is null and p.place_id is null and p.audience <> 'private' and p.group_id is null
    and lower(btrim(p.location_name)) = lower(r.name) and lower(btrim(p.location_country)) = lower(r.country);
