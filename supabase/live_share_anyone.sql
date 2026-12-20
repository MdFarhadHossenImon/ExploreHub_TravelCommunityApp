-- Live location: share with anyone, not only buddies.
--  * include_buddies: all your buddies can see it (the old behaviour, still the default).
--  * live_share_viewers: any ExploreHub user you picked can see it too.
--  * share_token: a private link for people without the app (family, friends). Anyone with the
--    link sees your position until the sharing time ends or you stop.

alter table public.live_locations add column if not exists include_buddies boolean not null default true;
alter table public.live_locations add column if not exists share_token uuid;
create unique index if not exists live_locations_token on public.live_locations(share_token) where share_token is not null;

create table if not exists public.live_share_viewers (
  owner_id uuid not null references auth.users(id) on delete cascade,
  viewer_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (owner_id, viewer_id),
  check (owner_id <> viewer_id)
);
alter table public.live_share_viewers enable row level security;
grant select, delete on public.live_share_viewers to authenticated;
drop policy if exists "live viewers read" on public.live_share_viewers;
create policy "live viewers read" on public.live_share_viewers for select using (owner_id = auth.uid() or viewer_id = auth.uid());
drop policy if exists "live viewers leave" on public.live_share_viewers;
create policy "live viewers leave" on public.live_share_viewers for delete using (owner_id = auth.uid() or viewer_id = auth.uid());

drop policy if exists "live loc read" on public.live_locations;
create policy "live loc read" on public.live_locations for select using (
  user_id = auth.uid()
  or (sharing_until > now() and (
        (include_buddies and exists (select 1 from public.buddies b where b.user_id = auth.uid() and b.buddy_id = live_locations.user_id))
     or exists (select 1 from public.live_share_viewers v where v.owner_id = live_locations.user_id and v.viewer_id = auth.uid())
  ))
);

-- Choose who sees your live location. Newly added people get a notification.
create or replace function public.set_live_audience(p_buddies boolean, p_viewers uuid[])
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); who text; active boolean;
begin
  if me is null then raise exception 'Sign in first'; end if;
  p_viewers := coalesce(p_viewers, '{}');
  if cardinality(p_viewers) > 50 then raise exception 'Pick up to 50 people'; end if;
  update live_locations set include_buddies = coalesce(p_buddies, true) where user_id = me;
  select sharing_until > now() into active from live_locations where user_id = me;
  select coalesce(nullif(trim(name), ''), 'A traveler') into who from profiles where id = me;
  if coalesce(active, false) then
    insert into notifications(user_id, kind, title, body, actor_id, target_type, target_id)
    select v, 'live', who || ' is sharing live location with you', 'Tap to see where they are.', me, 'live', me::text
    from unnest(p_viewers) v
    where v <> me and not exists (select 1 from live_share_viewers x where x.owner_id = me and x.viewer_id = v)
      and exists (select 1 from profiles p where p.id = v);
  end if;
  delete from live_share_viewers where owner_id = me and not (viewer_id = any(p_viewers));
  insert into live_share_viewers(owner_id, viewer_id)
  select me, v from unnest(p_viewers) v where v <> me and exists (select 1 from profiles p where p.id = v)
  on conflict do nothing;
end $$;

-- Your current audience: whether buddies see it and who else.
create or replace function public.my_live_audience()
returns table(include_buddies boolean, viewers uuid[], share_token uuid)
language sql stable security definer set search_path = public as $$
  select coalesce(l.include_buddies, true),
         coalesce((select array_agg(v.viewer_id) from live_share_viewers v where v.owner_id = auth.uid()), '{}'),
         case when l.sharing_until > now() then l.share_token end
  from (select 1) one left join live_locations l on l.user_id = auth.uid();
$$;

-- A private link for people without the app. A new link each time; the old one stops working.
create or replace function public.live_link()
returns uuid language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); t uuid := gen_random_uuid();
begin
  if me is null then raise exception 'Sign in first'; end if;
  update live_locations set share_token = t where user_id = me and sharing_until > now();
  if not found then raise exception 'Start sharing your live location first'; end if;
  return t;
end $$;

create or replace function public.stop_live_link()
returns void language sql security definer set search_path = public as $$
  update live_locations set share_token = null where user_id = auth.uid();
$$;

-- What the link shows: name, photo and position while sharing is on. Nothing once it ends.
create or replace function public.live_by_token(p_token uuid)
returns table(name text, avatar_url text, lat double precision, lng double precision, accuracy double precision, updated_at timestamptz, sharing_until timestamptz)
language sql stable security definer set search_path = public as $$
  select coalesce(nullif(trim(p.name), ''), 'Traveler'), p.avatar_url, l.lat, l.lng, l.accuracy, l.updated_at, l.sharing_until
  from live_locations l join profiles p on p.id = l.user_id
  where p_token is not null and l.share_token = p_token and l.sharing_until > now();
$$;

revoke all on function public.set_live_audience(boolean, uuid[]) from public, anon;
revoke all on function public.my_live_audience() from public, anon;
revoke all on function public.live_link() from public, anon;
revoke all on function public.stop_live_link() from public, anon;
grant execute on function public.set_live_audience(boolean, uuid[]) to authenticated;
grant execute on function public.my_live_audience() to authenticated;
grant execute on function public.live_link() to authenticated;
grant execute on function public.stop_live_link() to authenticated;
grant execute on function public.live_by_token(uuid) to anon, authenticated;
