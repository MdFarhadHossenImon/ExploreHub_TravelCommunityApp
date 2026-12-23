-- Blocking someone also stops direct messages, in both directions (Google Play user-generated-content policy).
create or replace function public.stop_blocked_messages() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if exists (
    select 1
    from conversations c
    join conversation_members m on m.conversation_id = c.id and m.user_id <> new.sender_id
    join blocks b on (b.blocker_id = m.user_id and b.blocked_id = new.sender_id)
                  or (b.blocker_id = new.sender_id and b.blocked_id = m.user_id)
    where c.id = new.conversation_id and not coalesce(c.is_group, false)
  ) then
    raise exception 'You can''t message this traveler.';
  end if;
  return new;
end $$;

revoke all on function public.stop_blocked_messages() from public, anon, authenticated;

drop trigger if exists stop_blocked_messages on public.messages;
create trigger stop_blocked_messages before insert on public.messages
  for each row execute function public.stop_blocked_messages();
