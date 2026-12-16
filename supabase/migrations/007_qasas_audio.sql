-- Noor AI — Qasas-ul-Anbiya narration bucket.
-- Run in the Supabase SQL editor (or `supabase db push` if using the CLI).
-- Additive: creates one public-read bucket for human narration files. No
-- table is changed. Files are uploaded by the maintainer through the dashboard
-- or a service role; clients have no write policy.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'qasas-audio',
  'qasas-audio',
  true,
  52428800,
  array['audio/mpeg', 'audio/mp4', 'audio/aac', 'audio/ogg']
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Public read needs no select policy, but keep an explicit one for
-- authenticated clients so the intent is documented.
drop policy if exists "qasas audio public read" on storage.objects;
create policy "qasas audio public read"
  on storage.objects for select to authenticated
  using (bucket_id = 'qasas-audio');

-- Deliberately no insert/update/delete policy: narration is reviewed and
-- uploaded by the maintainer, never by the app.
