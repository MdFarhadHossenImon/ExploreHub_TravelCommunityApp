-- Photos (screenshots) in the feedback form.
-- The bucket is private: screenshots can show chats or personal details, so only the sender and admins can open them.
alter table public.app_feedback add column if not exists photos text[] not null default '{}';

do $$ begin
  alter table public.app_feedback add constraint app_feedback_photos_max check (cardinality(photos) <= 5);
exception when duplicate_object then null; end $$;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('feedback-media', 'feedback-media', false, 10485760, array['image/jpeg','image/png','image/webp','image/gif'])
on conflict (id) do nothing;

-- Files are stored as "<user id>/<time>.<ext>".
drop policy if exists "feedback photos upload own" on storage.objects;
create policy "feedback photos upload own" on storage.objects for insert to authenticated
  with check (bucket_id = 'feedback-media' and (storage.foldername(name))[1] = (select auth.uid())::text);

drop policy if exists "feedback photos read own or admin" on storage.objects;
create policy "feedback photos read own or admin" on storage.objects for select to authenticated
  using (bucket_id = 'feedback-media' and ((storage.foldername(name))[1] = (select auth.uid())::text or public.is_admin()));
