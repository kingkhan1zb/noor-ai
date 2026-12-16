-- Noor AI — teacher assignments and halaqah (study circles).
-- Run in the Supabase SQL editor (or `supabase db push` if using the CLI).
-- Depends on: 002_study_documents.sql (halaqah progress reads study_documents).
-- 004_family_and_backups.sql is not required: assignments trust the teacher id
-- on the row, and the app only offers linked students in the picker.

-- ── 1. Teacher assignments ──────────────────────────────────────────────────
-- A teacher assigns work to a student; both sides discuss it in a thread.

create table if not exists public.assignments (
  id uuid primary key default gen_random_uuid(),
  teacher_id uuid not null references auth.users (id) on delete cascade,
  student_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  detail text not null default '',
  refs jsonb not null default '[]'::jsonb,
  status text not null default 'assigned'
    check (status in ('assigned', 'in_progress', 'done')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (teacher_id <> student_id)
);

create index if not exists assignments_teacher_idx
  on public.assignments (teacher_id);
create index if not exists assignments_student_idx
  on public.assignments (student_id);

create table if not exists public.assignment_comments (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid not null references public.assignments (id) on delete cascade,
  author_id uuid not null references auth.users (id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now()
);

create index if not exists assignment_comments_assignment_idx
  on public.assignment_comments (assignment_id, created_at);

alter table public.assignments enable row level security;
alter table public.assignment_comments enable row level security;

grant select, insert, update, delete on public.assignments to authenticated;
grant select, insert, update, delete on public.assignment_comments to authenticated;

-- The teacher owns the row; the student only ever sees rows addressed to them.
drop policy if exists "assignments participant select" on public.assignments;
create policy "assignments participant select"
  on public.assignments for select to authenticated
  using (teacher_id = auth.uid() or student_id = auth.uid());

drop policy if exists "assignments teacher insert" on public.assignments;
create policy "assignments teacher insert"
  on public.assignments for insert to authenticated
  with check (teacher_id = auth.uid());

drop policy if exists "assignments teacher update" on public.assignments;
create policy "assignments teacher update"
  on public.assignments for update to authenticated
  using (teacher_id = auth.uid())
  with check (teacher_id = auth.uid());

drop policy if exists "assignments student update" on public.assignments;
create policy "assignments student update"
  on public.assignments for update to authenticated
  using (student_id = auth.uid())
  with check (student_id = auth.uid());

drop policy if exists "assignments teacher delete" on public.assignments;
create policy "assignments teacher delete"
  on public.assignments for delete to authenticated
  using (teacher_id = auth.uid());

-- RLS cannot compare OLD and NEW, so this trigger keeps students to `status`
-- only (title, detail, refs, participants and created_at stay put) and
-- refreshes updated_at on every edit.
create or replace function public.assignments_guard_update()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
begin
  if auth.uid() = old.student_id and auth.uid() <> old.teacher_id then
    if new.title is distinct from old.title
      or new.detail is distinct from old.detail
      or new.refs is distinct from old.refs
      or new.teacher_id is distinct from old.teacher_id
      or new.student_id is distinct from old.student_id
      or new.created_at is distinct from old.created_at then
      raise exception 'Students may only change the status';
    end if;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists assignments_guard_update on public.assignments;
create trigger assignments_guard_update
  before update on public.assignments
  for each row execute function public.assignments_guard_update();

-- Comments: both sides of the assignment can read and write; authors may
-- edit or delete only their own comment.
drop policy if exists "assignment comments participant select" on public.assignment_comments;
create policy "assignment comments participant select"
  on public.assignment_comments for select to authenticated
  using (
    exists (
      select 1 from public.assignments a
      where a.id = assignment_comments.assignment_id
        and (a.teacher_id = auth.uid() or a.student_id = auth.uid())
    )
  );

drop policy if exists "assignment comments participant insert" on public.assignment_comments;
create policy "assignment comments participant insert"
  on public.assignment_comments for insert to authenticated
  with check (
    author_id = auth.uid()
    and exists (
      select 1 from public.assignments a
      where a.id = assignment_comments.assignment_id
        and (a.teacher_id = auth.uid() or a.student_id = auth.uid())
    )
  );

drop policy if exists "assignment comments author update" on public.assignment_comments;
create policy "assignment comments author update"
  on public.assignment_comments for update to authenticated
  using (author_id = auth.uid())
  with check (author_id = auth.uid());

drop policy if exists "assignment comments author delete" on public.assignment_comments;
create policy "assignment comments author delete"
  on public.assignment_comments for delete to authenticated
  using (author_id = auth.uid());

-- ── 2. Halaqah (study circles) ──────────────────────────────────────────────
-- A circle has an owner, an invite code and an optional shared goal. Members
-- join with the code; progress is aggregated without exposing raw documents.

create table if not exists public.halaqahs (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  owner_id uuid not null references auth.users (id) on delete cascade,
  invite_code text not null unique,
  goal_verses integer not null default 0 check (goal_verses >= 0),
  start_date date,
  end_date date,
  created_at timestamptz not null default now()
);

create table if not exists public.halaqah_members (
  halaqah_id uuid not null references public.halaqahs (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  primary key (halaqah_id, user_id)
);

create index if not exists halaqah_members_user_idx
  on public.halaqah_members (user_id);

alter table public.halaqahs enable row level security;
alter table public.halaqah_members enable row level security;

grant select, insert, update, delete on public.halaqahs to authenticated;
grant select, delete on public.halaqah_members to authenticated;

-- Is the caller a member of this circle? Security definer so the membership
-- policy can consult halaqah_members without recursing into itself.
create or replace function public.is_halaqah_member(target uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.halaqah_members m
    where m.halaqah_id = target
      and m.user_id = auth.uid()
  );
$$;

revoke all on function public.is_halaqah_member(uuid) from public;
grant execute on function public.is_halaqah_member(uuid) to authenticated;

drop policy if exists "halaqahs member select" on public.halaqahs;
create policy "halaqahs member select"
  on public.halaqahs for select to authenticated
  using (owner_id = auth.uid() or public.is_halaqah_member(id));

drop policy if exists "halaqahs owner insert" on public.halaqahs;
create policy "halaqahs owner insert"
  on public.halaqahs for insert to authenticated
  with check (owner_id = auth.uid());

drop policy if exists "halaqahs owner update" on public.halaqahs;
create policy "halaqahs owner update"
  on public.halaqahs for update to authenticated
  using (owner_id = auth.uid())
  with check (owner_id = auth.uid());

drop policy if exists "halaqahs owner delete" on public.halaqahs;
create policy "halaqahs owner delete"
  on public.halaqahs for delete to authenticated
  using (owner_id = auth.uid());

-- Members see their own row and everyone else in the same circle.
drop policy if exists "halaqah members member select" on public.halaqah_members;
create policy "halaqah members member select"
  on public.halaqah_members for select to authenticated
  using (user_id = auth.uid() or public.is_halaqah_member(halaqah_id));

-- Anyone may leave; the owner may remove members.
drop policy if exists "halaqah members leave or owner delete" on public.halaqah_members;
create policy "halaqah members leave or owner delete"
  on public.halaqah_members for delete to authenticated
  using (
    user_id = auth.uid()
    or exists (
      select 1 from public.halaqahs h
      where h.id = halaqah_members.halaqah_id
        and h.owner_id = auth.uid()
    )
  );

-- Creating a circle makes the creator its first member (and bypasses RLS,
-- since there is deliberately no client-side insert policy on members).
create or replace function public.halaqah_owner_membership()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.halaqah_members (halaqah_id, user_id, role)
  values (new.id, new.owner_id, 'owner')
  on conflict (halaqah_id, user_id) do update set role = 'owner';
  return new;
end;
$$;

revoke all on function public.halaqah_owner_membership() from public;

drop trigger if exists halaqahs_owner_membership on public.halaqahs;
create trigger halaqahs_owner_membership
  after insert on public.halaqahs
  for each row execute function public.halaqah_owner_membership();

-- Join with an invite code. Definer so callers cannot list other circles or
-- probe codes, and so the membership insert needs no client policy.
create or replace function public.join_halaqah(code text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  caller uuid := auth.uid();
  circle public.halaqahs;
begin
  if caller is null then
    raise exception 'Sign in required';
  end if;

  select * into circle
  from public.halaqahs h
  where h.invite_code = upper(trim(code))
  limit 1;

  if circle.id is null then
    raise exception 'No circle uses that code';
  end if;

  insert into public.halaqah_members (halaqah_id, user_id, role)
  values (circle.id, caller, 'member')
  on conflict (halaqah_id, user_id) do nothing;

  return circle.id;
end;
$$;

revoke all on function public.join_halaqah(text) from public;
grant execute on function public.join_halaqah(text) to authenticated;

-- Per-member aggregate for the leaderboard and the group goal bar. The caller
-- must be a member; raw study documents never leave this function.
create or replace function public.halaqah_progress(halaqah_id uuid)
returns table (user_id uuid, verses_read bigint, last_active timestamptz)
language sql
security definer
set search_path = public
stable
as $$
  select
    m.user_id,
    coalesce(
      sum(
        case
          when d.collection = 'readingLog'
            then greatest(0, coalesce((d.data ->> 'verses')::int, 0))
          else 0
        end
      ),
      0
    )::bigint as verses_read,
    max(d.updated_at) as last_active
  from public.halaqah_members m
  left join public.study_documents d on d.uid = m.user_id
  where m.halaqah_id = $1
    and public.is_halaqah_member($1)
  group by m.user_id;
$$;

revoke all on function public.halaqah_progress(uuid) from public;
grant execute on function public.halaqah_progress(uuid) to authenticated;
