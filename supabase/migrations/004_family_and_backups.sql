-- Noor AI — family/teacher links and private cloud backups.
-- Run in the Supabase SQL editor (or `supabase db push` if using the CLI).
-- Depends on: 001_storage_buckets.sql, 002_study_documents.sql.

-- ── 1. Private `backups` bucket ─────────────────────────────────────────────
-- Every object lives under `<auth.uid()>/backups/…`; the policies below enforce
-- that prefix. JSON only, 5 MB per snapshot.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('backups', 'backups', false, 5242880, array['application/json'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "backups owner select" on storage.objects;
create policy "backups owner select"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'backups'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "backups owner insert" on storage.objects;
create policy "backups owner insert"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'backups'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "backups owner update" on storage.objects;
create policy "backups owner update"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'backups'
    and (storage.foldername(name))[1] = auth.uid()::text
  )
  with check (
    bucket_id = 'backups'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

drop policy if exists "backups owner delete" on storage.objects;
create policy "backups owner delete"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'backups'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

-- ── 2. family_links ─────────────────────────────────────────────────────────
-- A teacher invites a student by email; the student accepts or declines.
-- Both sides only ever see the rows they belong to.

-- gen_random_uuid() is part of PostgreSQL 13+ core, no extension needed.
create table if not exists public.family_links (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references auth.users (id) on delete cascade,
  student_id uuid not null references auth.users (id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  unique (teacher_id, student_id),
  check (teacher_id <> student_id)
);

create index if not exists family_links_teacher_idx
  on public.family_links (teacher_id);
create index if not exists family_links_student_idx
  on public.family_links (student_id);

alter table public.family_links enable row level security;

-- Both participants can read their own rows.
drop policy if exists "family links participant select" on public.family_links;
create policy "family links participant select"
  on public.family_links for select to authenticated
  using (teacher_id = auth.uid() or student_id = auth.uid());

-- A teacher can create a pending invite (the RPC below is the normal path).
drop policy if exists "family links teacher insert" on public.family_links;
create policy "family links teacher insert"
  on public.family_links for insert to authenticated
  with check (teacher_id = auth.uid() and status = 'pending');

-- The student answers an invite. The teacher cannot flip the status.
drop policy if exists "family links student update" on public.family_links;
create policy "family links student update"
  on public.family_links for update to authenticated
  using (student_id = auth.uid())
  with check (student_id = auth.uid() and status in ('accepted', 'declined'));

-- Either side can unlink; the teacher can also cancel a pending invite.
drop policy if exists "family links participant delete" on public.family_links;
create policy "family links participant delete"
  on public.family_links for delete to authenticated
  using (teacher_id = auth.uid() or student_id = auth.uid());

-- Invite by email without exposing auth.users: the security-definer function
-- resolves the address and inserts the row on the caller's behalf.
create or replace function public.invite_student(email text)
returns public.family_links
language plpgsql
security definer
set search_path = public
as $$
declare
  caller uuid := auth.uid();
  target_uid uuid;
  link public.family_links;
begin
  if caller is null then
    raise exception 'Sign in required';
  end if;

  select u.id into target_uid
  from auth.users u
  where lower(u.email) = lower(invite_student.email)
  limit 1;

  if target_uid is null then
    raise exception 'No account uses that email';
  end if;
  if target_uid = caller then
    raise exception 'You cannot invite yourself';
  end if;

  insert into public.family_links (teacher_id, student_id, status)
  values (caller, target_uid, 'pending')
  on conflict (teacher_id, student_id) do update
    set status = 'pending'
  returning * into link;

  return link;
end;
$$;

revoke all on function public.invite_student(text) from public;
grant execute on function public.invite_student(text) to authenticated;

-- ── 3. Read-only teacher access to an accepted student's study data ────────
-- Additive to the owner policies in 002: the teacher can SELECT, never write.

drop policy if exists "study teacher select" on public.study_documents;
create policy "study teacher select"
  on public.study_documents for select to authenticated
  using (
    exists (
      select 1 from public.family_links l
      where l.teacher_id = auth.uid()
        and l.student_id = study_documents.uid
        and l.status = 'accepted'
    )
  );
