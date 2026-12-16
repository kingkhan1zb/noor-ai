-- Noor AI — group Khatm: split the 30 paras among family or friends with live
-- progress.
-- Run in the Supabase SQL editor (or `supabase db push` if using the CLI).
-- Additive only: new tables and functions; no existing table is changed.
-- Depends on: auth (Supabase). No storage bucket is needed.

-- ── Tables ──────────────────────────────────────────────────────────────────

create table if not exists public.khatm_groups (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  invite_code text not null unique,
  created_at timestamptz not null default now(),
  completed_at timestamptz
);

create table if not exists public.khatm_members (
  group_id uuid not null references public.khatm_groups (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);

create index if not exists khatm_members_user_idx
  on public.khatm_members (user_id);

create table if not exists public.khatm_assignments (
  group_id uuid not null references public.khatm_groups (id) on delete cascade,
  para_no integer not null check (para_no between 1 and 30),
  user_id uuid references auth.users (id) on delete set null,
  status text not null default 'open'
    check (status in ('open', 'claimed', 'completed')),
  completed_at timestamptz,
  primary key (group_id, para_no)
);

create index if not exists khatm_assignments_user_idx
  on public.khatm_assignments (user_id);

alter table public.khatm_groups enable row level security;
alter table public.khatm_members enable row level security;
alter table public.khatm_assignments enable row level security;

-- Reads are open to members; every write goes through the functions below.
grant select, insert, update, delete on public.khatm_groups to authenticated;
grant select on public.khatm_members to authenticated;
grant select on public.khatm_assignments to authenticated;

-- ── Membership helpers (security definer to avoid RLS recursion) ───────────

create or replace function public.is_khatm_member(target uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.khatm_members m
    where m.group_id = target
      and m.user_id = auth.uid()
  );
$$;

create or replace function public.is_khatm_owner(target uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.khatm_groups g
    where g.id = target
      and g.owner_id = auth.uid()
  );
$$;

revoke all on function public.is_khatm_member(uuid) from public;
revoke all on function public.is_khatm_owner(uuid) from public;
grant execute on function public.is_khatm_member(uuid) to authenticated;
grant execute on function public.is_khatm_owner(uuid) to authenticated;

-- ── Row level security ─────────────────────────────────────────────────────

drop policy if exists "khatm groups member select" on public.khatm_groups;
create policy "khatm groups member select"
  on public.khatm_groups for select to authenticated
  using (owner_id = auth.uid() or public.is_khatm_member(id));

drop policy if exists "khatm groups owner insert" on public.khatm_groups;
create policy "khatm groups owner insert"
  on public.khatm_groups for insert to authenticated
  with check (owner_id = auth.uid());

drop policy if exists "khatm groups owner update" on public.khatm_groups;
create policy "khatm groups owner update"
  on public.khatm_groups for update to authenticated
  using (owner_id = auth.uid())
  with check (owner_id = auth.uid());

drop policy if exists "khatm groups owner delete" on public.khatm_groups;
create policy "khatm groups owner delete"
  on public.khatm_groups for delete to authenticated
  using (owner_id = auth.uid());

drop policy if exists "khatm members member select" on public.khatm_members;
create policy "khatm members member select"
  on public.khatm_members for select to authenticated
  using (user_id = auth.uid() or public.is_khatm_member(group_id));

drop policy if exists "khatm members leave or owner delete" on public.khatm_members;
create policy "khatm members leave or owner delete"
  on public.khatm_members for delete to authenticated
  using (user_id = auth.uid() or public.is_khatm_owner(group_id));

drop policy if exists "khatm assignments member select" on public.khatm_assignments;
create policy "khatm assignments member select"
  on public.khatm_assignments for select to authenticated
  using (public.is_khatm_member(group_id));

-- ── Seed: owner joins and the 30 paras are created with the group ──────────

create or replace function public.khatm_seed_group()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.khatm_members (group_id, user_id, role)
  values (new.id, new.owner_id, 'owner')
  on conflict (group_id, user_id) do update set role = 'owner';
  insert into public.khatm_assignments (group_id, para_no)
  select new.id, n from generate_series(1, 30) as n
  on conflict (group_id, para_no) do nothing;
  return new;
end;
$$;

revoke all on function public.khatm_seed_group() from public;

drop trigger if exists khatm_groups_seed on public.khatm_groups;
create trigger khatm_groups_seed
  after insert on public.khatm_groups
  for each row execute function public.khatm_seed_group();

-- ── Join with an invite code ────────────────────────────────────────────────

create or replace function public.join_khatm(code text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  target uuid;
  cleaned text := upper(regexp_replace(coalesce(code, ''), '[^A-Za-z0-9]', '', 'g'));
begin
  if auth.uid() is null then
    raise exception 'Sign in required';
  end if;
  select id into target from public.khatm_groups where invite_code = cleaned;
  if target is null then
    raise exception 'No khatm uses that code';
  end if;
  insert into public.khatm_members (group_id, user_id)
  values (target, auth.uid())
  on conflict (group_id, user_id) do nothing;
  return target;
end;
$$;

-- ── Para actions ───────────────────────────────────────────────────────────

create or replace function public.claim_khatm_para(p_group uuid, p_para integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_khatm_member(p_group) then
    raise exception 'Not a member';
  end if;
  update public.khatm_assignments
     set user_id = auth.uid(), status = 'claimed', completed_at = null
   where group_id = p_group
     and para_no = p_para
     and status <> 'completed'
     and (user_id is null or user_id = auth.uid());
  if not found then
    raise exception 'Para is not available';
  end if;
end;
$$;

create or replace function public.complete_khatm_para(p_group uuid, p_para integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.khatm_assignments
     set status = 'completed', completed_at = now()
   where group_id = p_group
     and para_no = p_para
     and user_id = auth.uid();
  if not found then
    raise exception 'Not your para';
  end if;
  if not exists (
    select 1 from public.khatm_assignments
    where group_id = p_group and status <> 'completed'
  ) then
    update public.khatm_groups
       set completed_at = coalesce(completed_at, now())
     where id = p_group;
  end if;
end;
$$;

create or replace function public.reopen_khatm_para(p_group uuid, p_para integer)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.khatm_assignments
     set status = 'claimed', completed_at = null
   where group_id = p_group
     and para_no = p_para
     and user_id = auth.uid();
  if not found then
    raise exception 'Not your para';
  end if;
  update public.khatm_groups set completed_at = null where id = p_group;
end;
$$;

-- Owner assigns (or with p_user null frees) one para.
create or replace function public.assign_khatm_para(
  p_group uuid,
  p_para integer,
  p_user uuid
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_khatm_owner(p_group) then
    raise exception 'Only the owner can assign';
  end if;
  if p_user is not null and not exists (
    select 1 from public.khatm_members
    where group_id = p_group and user_id = p_user
  ) then
    raise exception 'That user is not a member';
  end if;
  update public.khatm_assignments
     set user_id = p_user,
         status = case when p_user is null then 'open' else 'claimed' end,
         completed_at = null
   where group_id = p_group and para_no = p_para;
  update public.khatm_groups set completed_at = null where id = p_group;
end;
$$;

-- Owner splits all 30 paras round-robin over the members (join order).
create or replace function public.split_khatm_paras(p_group uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  members uuid[];
  member_count integer;
begin
  if not public.is_khatm_owner(p_group) then
    raise exception 'Only the owner can split';
  end if;
  select array_agg(user_id order by joined_at, user_id) into members
  from public.khatm_members
  where group_id = p_group;
  member_count := coalesce(array_length(members, 1), 0);
  if member_count = 0 then
    raise exception 'No members';
  end if;
  update public.khatm_assignments a
     set user_id = members[((a.para_no - 1) % member_count) + 1],
         status = 'claimed',
         completed_at = null
   where a.group_id = p_group;
  update public.khatm_groups set completed_at = null where id = p_group;
end;
$$;

-- Per-member progress for the live board.
create or replace function public.khatm_progress(p_group uuid)
returns table (member_id uuid, claimed_count bigint, completed_count bigint)
language sql
security definer
set search_path = public
stable
as $$
  select a.user_id,
         count(*) filter (where a.status = 'claimed'),
         count(*) filter (where a.status = 'completed')
  from public.khatm_assignments a
  where a.group_id = p_group
    and public.is_khatm_member(p_group)
  group by a.user_id;
$$;

revoke all on function public.join_khatm(text) from public;
revoke all on function public.claim_khatm_para(uuid, integer) from public;
revoke all on function public.complete_khatm_para(uuid, integer) from public;
revoke all on function public.reopen_khatm_para(uuid, integer) from public;
revoke all on function public.assign_khatm_para(uuid, integer, uuid) from public;
revoke all on function public.split_khatm_paras(uuid) from public;
revoke all on function public.khatm_progress(uuid) from public;

grant execute on function public.join_khatm(text) to authenticated;
grant execute on function public.claim_khatm_para(uuid, integer) to authenticated;
grant execute on function public.complete_khatm_para(uuid, integer) to authenticated;
grant execute on function public.reopen_khatm_para(uuid, integer) to authenticated;
grant execute on function public.assign_khatm_para(uuid, integer, uuid) to authenticated;
grant execute on function public.split_khatm_paras(uuid) to authenticated;
grant execute on function public.khatm_progress(uuid) to authenticated;

-- ── Realtime: live progress on the board ───────────────────────────────────

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'khatm_assignments'
    ) then
      execute 'alter publication supabase_realtime add table public.khatm_assignments';
    end if;
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'khatm_groups'
    ) then
      execute 'alter publication supabase_realtime add table public.khatm_groups';
    end if;
  end if;
end $$;
