-- Pinned posts and the Featured section (Instagram-style highlights) on profiles.
-- Both only point at existing posts, so a post's own audience still decides who can see it.
-- Safe to run more than once.

-- ============ PINS (up to 3 per person) ============
create table if not exists public.profile_pins (
  post_id uuid primary key references public.posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  pinned_at timestamptz not null default now()
);
create index if not exists profile_pins_user on public.profile_pins (user_id, pinned_at desc);
alter table public.profile_pins enable row level security;
revoke all on public.profile_pins from anon, authenticated;
grant select, insert, delete on public.profile_pins to authenticated;

drop policy if exists "pins readable with the post" on public.profile_pins;
create policy "pins readable with the post" on public.profile_pins for select to authenticated
  using (exists (select 1 from public.posts p where p.id = post_id));
drop policy if exists "pins insert own post" on public.profile_pins;
create policy "pins insert own post" on public.profile_pins for insert to authenticated
  with check (user_id = (select auth.uid())
    and exists (select 1 from public.posts p where p.id = post_id and p.user_id = (select auth.uid()) and p.group_id is null));
drop policy if exists "pins delete own" on public.profile_pins;
create policy "pins delete own" on public.profile_pins for delete to authenticated using (user_id = (select auth.uid()));

create or replace function public.limit_profile_pins()
returns trigger language plpgsql set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(hashtext('profile_pins:' || new.user_id::text)); -- two taps at once can't pass the limit
  if (select count(*) from public.profile_pins where user_id = new.user_id) >= 3 then
    raise exception 'You can pin up to 3 posts. Unpin one first.';
  end if;
  return new;
end $$;
drop trigger if exists limit_profile_pins on public.profile_pins;
create trigger limit_profile_pins before insert on public.profile_pins
  for each row execute function public.limit_profile_pins();

-- ============ FEATURED ============
create table if not exists public.profile_highlights (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 20),
  created_at timestamptz not null default now(),
  unique (id, user_id)
);
create index if not exists profile_highlights_user on public.profile_highlights (user_id, created_at desc);

create table if not exists public.profile_highlight_items (
  highlight_id uuid not null,
  user_id uuid not null default auth.uid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  position int not null default 0,
  primary key (highlight_id, post_id),
  -- An item can only join a highlight of the same person.
  foreign key (highlight_id, user_id) references public.profile_highlights (id, user_id) on delete cascade
);
create index if not exists profile_highlight_items_post on public.profile_highlight_items (post_id);

alter table public.profile_highlights enable row level security;
alter table public.profile_highlight_items enable row level security;
revoke all on public.profile_highlights, public.profile_highlight_items from anon, authenticated;
grant select, insert, update, delete on public.profile_highlights, public.profile_highlight_items to authenticated;

drop policy if exists "featured items readable with the post" on public.profile_highlight_items;
create policy "featured items readable with the post" on public.profile_highlight_items for select to authenticated
  using (exists (select 1 from public.posts p where p.id = post_id));
drop policy if exists "featured items insert own post" on public.profile_highlight_items;
create policy "featured items insert own post" on public.profile_highlight_items for insert to authenticated
  with check (user_id = (select auth.uid())
    and exists (select 1 from public.posts p where p.id = post_id and p.user_id = (select auth.uid()) and p.group_id is null));
drop policy if exists "featured items update own" on public.profile_highlight_items;
create policy "featured items update own" on public.profile_highlight_items for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid())
    and exists (select 1 from public.posts p where p.id = post_id and p.user_id = (select auth.uid()) and p.group_id is null));
drop policy if exists "featured items delete own" on public.profile_highlight_items;
create policy "featured items delete own" on public.profile_highlight_items for delete to authenticated using (user_id = (select auth.uid()));

-- Others see a highlight only when they can see something in it, so its title never gives away hidden posts.
drop policy if exists "featured readable" on public.profile_highlights;
create policy "featured readable" on public.profile_highlights for select to authenticated
  using (user_id = (select auth.uid())
    or exists (select 1 from public.profile_highlight_items i where i.highlight_id = profile_highlights.id));
drop policy if exists "featured insert own" on public.profile_highlights;
create policy "featured insert own" on public.profile_highlights for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists "featured update own" on public.profile_highlights;
create policy "featured update own" on public.profile_highlights for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
drop policy if exists "featured delete own" on public.profile_highlights;
create policy "featured delete own" on public.profile_highlights for delete to authenticated using (user_id = (select auth.uid()));

-- A highlight whose last post was deleted goes away with it.
create or replace function public.drop_empty_highlight()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  delete from public.profile_highlights h
  where h.id = old.highlight_id
    and not exists (select 1 from public.profile_highlight_items i where i.highlight_id = h.id);
  return null;
end $$;
revoke all on function public.drop_empty_highlight() from public, anon, authenticated;
drop trigger if exists drop_empty_highlight on public.profile_highlight_items;
create trigger drop_empty_highlight after delete on public.profile_highlight_items
  for each row execute function public.drop_empty_highlight();

-- Creates (p_id null) or updates a highlight and its posts in one step. Runs with the caller's own rights.
create or replace function public.save_highlight(p_id uuid, p_title text, p_posts uuid[])
returns uuid language plpgsql security invoker set search_path = '' as $$
declare
  me uuid := auth.uid();
  hid uuid := p_id;
begin
  if me is null then raise exception 'Please sign in first.'; end if;
  if coalesce(cardinality(p_posts), 0) = 0 then raise exception 'Choose at least one photo or video.'; end if;
  if cardinality(p_posts) > 30 then raise exception 'You can add up to 30 photos and videos.'; end if;
  if hid is null then
    if (select count(*) from public.profile_highlights where user_id = me) >= 20 then
      raise exception 'You can have up to 20 featured collections.';
    end if;
    insert into public.profile_highlights (user_id, title) values (me, trim(p_title)) returning id into hid;
  else
    update public.profile_highlights set title = trim(p_title) where id = hid and user_id = me;
    if not found then raise exception 'This collection no longer exists.'; end if;
  end if;
  -- Add first and remove after, so the collection is never empty in between.
  insert into public.profile_highlight_items (highlight_id, user_id, post_id, position)
  select hid, me, u.post_id, min(u.ord)
  from unnest(p_posts) with ordinality u(post_id, ord)
  join public.posts p on p.id = u.post_id and p.user_id = me and p.group_id is null and p.media_url <> ''
  group by u.post_id
  on conflict (highlight_id, post_id) do update set position = excluded.position;
  if not found then raise exception 'Choose at least one photo or video.'; end if;
  delete from public.profile_highlight_items where highlight_id = hid and post_id <> all (p_posts);
  return hid;
end $$;
revoke all on function public.save_highlight(uuid, text, uuid[]) from public, anon;
grant execute on function public.save_highlight(uuid, text, uuid[]) to authenticated;
