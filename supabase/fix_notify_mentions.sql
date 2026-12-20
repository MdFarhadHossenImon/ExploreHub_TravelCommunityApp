-- Fix: creating a post failed with 'record "new" has no field "body"'.
-- The mentions trigger runs on posts (caption) and comments (body); fields are read through jsonb
-- so each table only needs its own column. Applied live as migration fix_notify_mentions_posts.
create or replace function public.notify_mentions()
returns trigger language plpgsql security definer set search_path to 'public' as $function$
declare who text; target uuid; post uuid; txt text; is_post boolean := tg_table_name = 'posts'; r jsonb := to_jsonb(new);
begin
  txt := case when is_post then r->>'caption' else r->>'body' end;
  if txt is null or position('@[' in txt) = 0 then return new; end if;
  post := case when is_post then (r->>'id')::uuid else (r->>'post_id')::uuid end;
  select name into who from public.profiles where id = new.user_id;
  for target in
    select distinct m[1]::uuid from regexp_matches(txt, '@\[[^\]]+\]\(([0-9a-fA-F-]{36})\)', 'g') as m limit 10
  loop
    if target <> new.user_id and exists (select 1 from public.profiles where id = target) then
      insert into public.notifications (user_id, kind, title, body, actor_id, target_type, target_id)
      values (target, 'mention',
              coalesce(who, 'Someone') || case when is_post then ' mentioned you in a post' else ' mentioned you in a comment' end,
              left(regexp_replace(txt, '@\[([^\]]+)\]\([^)]+\)', '@\1', 'g'), 120), new.user_id, 'post', post::text);
    end if;
  end loop;
  return new;
end $function$;
