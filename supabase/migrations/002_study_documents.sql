-- Noor AI — study data in Supabase Postgres.
-- Run in the Supabase SQL editor (or `supabase db push` if using the CLI).
--
-- One row per (user, collection, document), where `collection` mirrors the
-- former Firestore collection names (bookmarks, hifzPlans, users, ...) and
-- `data` holds the same JSON payload the models already serialise.
-- RLS scopes every row to its owner: uid = auth.uid().

create table if not exists public.study_documents (
  uid uuid not null references auth.users (id) on delete cascade,
  collection text not null,
  doc_id text not null,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now(),
  primary key (uid, collection, doc_id)
);

create index if not exists study_documents_uid_idx
  on public.study_documents (uid);

alter table public.study_documents enable row level security;

drop policy if exists "study owner select" on public.study_documents;
create policy "study owner select"
  on public.study_documents for select to authenticated
  using (uid = auth.uid());

drop policy if exists "study owner insert" on public.study_documents;
create policy "study owner insert"
  on public.study_documents for insert to authenticated
  with check (uid = auth.uid());

drop policy if exists "study owner update" on public.study_documents;
create policy "study owner update"
  on public.study_documents for update to authenticated
  using (uid = auth.uid())
  with check (uid = auth.uid());

drop policy if exists "study owner delete" on public.study_documents;
create policy "study owner delete"
  on public.study_documents for delete to authenticated
  using (uid = auth.uid());
