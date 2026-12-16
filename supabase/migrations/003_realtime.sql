-- Noor AI — realtime study sync.
-- Run in the Supabase SQL editor (or `supabase db push` if using the CLI).
--
-- Adds `public.study_documents` to the `supabase_realtime` publication so
-- signed-in devices receive INSERT/UPDATE/DELETE events for their own rows.
-- Realtime honours the existing RLS policies (002_study_documents.sql), so a
-- subscriber only sees rows where uid = auth.uid().
--
-- Idempotent: safe to run more than once, and a no-op when the publication
-- already contains the table (or does not exist).

do $$
begin
  if exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) and not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'study_documents'
  ) then
    execute 'alter publication supabase_realtime add table public.study_documents';
  end if;
end $$;
