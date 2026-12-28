-- Video view counts, shown on the profile video grid.
-- A view = someone other than the author watched at least 2 seconds; one per person per video per day.
-- Safe to run more than once.

-- Who viewed what. No policies on purpose: only record_video_view() writes here and nobody can read it.
create table if not exists public.post_views (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  day date not null default current_date,
  primary key (post_id, user_id, day)
);
alter table public.post_views enable row level security;
revoke all on public.post_views from anon, authenticated;

-- The totals. Readable by whoever can see the post itself.
create table if not exists public.post_view_counts (
  post_id uuid primary key references public.posts(id) on delete cascade,
  views bigint not null default 0
);
alter table public.post_view_counts enable row level security;
revoke all on public.post_view_counts from anon, authenticated;
grant select on public.post_view_counts to authenticated;
drop policy if exists "view counts readable" on public.post_view_counts;
create policy "view counts readable" on public.post_view_counts for select to authenticated
  using (exists (select 1 from public.posts p where p.id = post_id));

create or replace function public.record_video_view(p_post uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
begin
  if me is null then return; end if;
  -- Same visibility rule as the posts table; the author's own plays don't count.
  if not exists (
    select 1 from posts p
    where p.id = p_post and p.is_video and p.user_id <> me
      and (p.audience = 'public' or (p.audience = 'buddies' and is_buddy(p.user_id)))
      and (p.group_id is null or is_group_member(p.group_id)
           or not (select g.private from groups g where g.id = p.group_id))
  ) then return; end if;
  insert into post_views (post_id, user_id) values (p_post, me) on conflict do nothing;
  if found then
    insert into post_view_counts (post_id, views) values (p_post, 1)
      on conflict (post_id) do update set views = post_view_counts.views + 1;
  end if;
end $$;
revoke all on function public.record_video_view(uuid) from public, anon;
grant execute on function public.record_video_view(uuid) to authenticated;
