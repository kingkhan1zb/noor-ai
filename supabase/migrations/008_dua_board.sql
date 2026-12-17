-- Noor AI — dua request board.
-- Run in the Supabase SQL editor (or `supabase db push` if using the CLI).
-- Additive only: new tables, functions and triggers; no existing table changes.
-- Depends on: auth (Supabase).

-- ── Tables ──────────────────────────────────────────────────────────────────

create table if not exists public.dua_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references auth.users (id) on delete cascade,
  body text not null check (char_length(body) between 3 and 280),
  anonymous boolean not null default false,
  status text not null default 'visible' check (status in ('visible', 'hidden')),
  ameen_count integer not null default 0 check (ameen_count >= 0),
  created_at timestamptz not null default now()
);

create index if not exists dua_posts_created_idx
  on public.dua_posts (created_at desc);
create index if not exists dua_posts_author_idx
  on public.dua_posts (author_id);

create table if not exists public.dua_ameens (
  post_id uuid not null references public.dua_posts (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create table if not exists public.dua_reports (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.dua_posts (id) on delete cascade,
  reporter_id uuid not null references auth.users (id) on delete cascade,
  reason text not null default '' check (char_length(reason) <= 200),
  resolved boolean not null default false,
  created_at timestamptz not null default now(),
  unique (post_id, reporter_id)
);

create index if not exists dua_reports_post_idx
  on public.dua_reports (post_id) where not resolved;

create table if not exists public.dua_blocks (
  blocker_id uuid not null references auth.users (id) on delete cascade,
  blocked_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

create table if not exists public.dua_moderators (
  user_id uuid primary key references auth.users (id) on delete cascade,
  added_at timestamptz not null default now()
);

alter table public.dua_posts enable row level security;
alter table public.dua_ameens enable row level security;
alter table public.dua_reports enable row level security;
alter table public.dua_blocks enable row level security;
alter table public.dua_moderators enable row level security;

-- Writes go through the functions below; clients only read and post.
grant select, insert, delete on public.dua_posts to authenticated;
grant select on public.dua_ameens to authenticated;
grant select, insert on public.dua_reports to authenticated;
grant select, insert, delete on public.dua_blocks to authenticated;
grant select on public.dua_moderators to authenticated;

-- ── Helpers ────────────────────────────────────────────────────────────────

create or replace function public.dua_is_blocked(target uuid)
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.dua_blocks b
    where b.blocker_id = auth.uid()
      and b.blocked_id = target
  );
$$;

create or replace function public.dua_is_moderator()
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.dua_moderators m
    where m.user_id = auth.uid()
  );
$$;

revoke all on function public.dua_is_blocked(uuid) from public;
revoke all on function public.dua_is_moderator() from public;
grant execute on function public.dua_is_blocked(uuid) to authenticated;
grant execute on function public.dua_is_moderator() to authenticated;

-- ── RLS ────────────────────────────────────────────────────────────────────

drop policy if exists "dua posts visible select" on public.dua_posts;
create policy "dua posts visible select"
  on public.dua_posts for select to authenticated
  using (
    (status = 'visible' and not public.dua_is_blocked(author_id))
    or author_id = auth.uid()
    or public.dua_is_moderator()
  );

drop policy if exists "dua posts author insert" on public.dua_posts;
create policy "dua posts author insert"
  on public.dua_posts for insert to authenticated
  with check (author_id = auth.uid());

drop policy if exists "dua posts author or moderator delete" on public.dua_posts;
create policy "dua posts author or moderator delete"
  on public.dua_posts for delete to authenticated
  using (author_id = auth.uid() or public.dua_is_moderator());

drop policy if exists "dua ameens own select" on public.dua_ameens;
create policy "dua ameens own select"
  on public.dua_ameens for select to authenticated
  using (user_id = auth.uid());

drop policy if exists "dua reports reporter insert" on public.dua_reports;
create policy "dua reports reporter insert"
  on public.dua_reports for insert to authenticated
  with check (reporter_id = auth.uid());

drop policy if exists "dua reports reporter or moderator select" on public.dua_reports;
create policy "dua reports reporter or moderator select"
  on public.dua_reports for select to authenticated
  using (reporter_id = auth.uid() or public.dua_is_moderator());

drop policy if exists "dua blocks own" on public.dua_blocks;
create policy "dua blocks own"
  on public.dua_blocks for select to authenticated
  using (blocker_id = auth.uid());

drop policy if exists "dua blocks own insert" on public.dua_blocks;
create policy "dua blocks own insert"
  on public.dua_blocks for insert to authenticated
  with check (blocker_id = auth.uid());

drop policy if exists "dua blocks own delete" on public.dua_blocks;
create policy "dua blocks own delete"
  on public.dua_blocks for delete to authenticated
  using (blocker_id = auth.uid());

drop policy if exists "dua moderators own select" on public.dua_moderators;
create policy "dua moderators own select"
  on public.dua_moderators for select to authenticated
  using (user_id = auth.uid());

-- ── Post guard: visible status, zero count, daily limit ───────────────────

create or replace function public.dua_posts_guard_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Sign in required';
  end if;
  if (
    select count(*) from public.dua_posts p
    where p.author_id = auth.uid()
      and p.created_at > now() - interval '1 day'
  ) >= 5 then
    raise exception 'Daily post limit reached';
  end if;
  new.status := 'visible';
  new.ameen_count := 0;
  return new;
end;
$$;

revoke all on function public.dua_posts_guard_insert() from public;

drop trigger if exists dua_posts_guard_insert on public.dua_posts;
create trigger dua_posts_guard_insert
  before insert on public.dua_posts
  for each row execute function public.dua_posts_guard_insert();

-- ── Ameen ─────────────────────────────────────────────────────────────────

create or replace function public.toggle_dua_ameen(p_post uuid)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  target public.dua_posts;
  total integer;
begin
  if auth.uid() is null then
    raise exception 'Sign in required';
  end if;
  select * into target from public.dua_posts where id = p_post and status = 'visible';
  if target.id is null then
    raise exception 'Post not found';
  end if;
  if public.dua_is_blocked(target.author_id) then
    raise exception 'Post not available';
  end if;
  if exists (
    select 1 from public.dua_ameens a
    where a.post_id = p_post and a.user_id = auth.uid()
  ) then
    delete from public.dua_ameens
    where post_id = p_post and user_id = auth.uid();
    update public.dua_posts
       set ameen_count = greatest(0, ameen_count - 1)
     where id = p_post
     returning ameen_count into total;
  else
    insert into public.dua_ameens (post_id, user_id)
    values (p_post, auth.uid());
    update public.dua_posts
       set ameen_count = ameen_count + 1
     where id = p_post
     returning ameen_count into total;
  end if;
  return coalesce(total, 0);
end;
$$;

-- ── Report ────────────────────────────────────────────────────────────────

create or replace function public.report_dua_post(p_post uuid, p_reason text default '')
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Sign in required';
  end if;
  if not exists (select 1 from public.dua_posts where id = p_post) then
    raise exception 'Post not found';
  end if;
  insert into public.dua_reports (post_id, reporter_id, reason)
  values (p_post, auth.uid(), left(coalesce(p_reason, ''), 200))
  on conflict (post_id, reporter_id) do nothing;
  -- Three open reports hide the post until a moderator reviews it.
  if (
    select count(*) from public.dua_reports r
    where r.post_id = p_post and not r.resolved
  ) >= 3 then
    update public.dua_posts set status = 'hidden' where id = p_post;
  end if;
end;
$$;

-- ── Moderation ────────────────────────────────────────────────────────────

create or replace function public.set_dua_status(p_post uuid, p_status text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.dua_is_moderator() then
    raise exception 'Only moderators can do that';
  end if;
  if p_status not in ('visible', 'hidden') then
    raise exception 'Invalid status';
  end if;
  update public.dua_posts set status = p_status where id = p_post;
  if p_status = 'visible' then
    update public.dua_reports set resolved = true where post_id = p_post;
  end if;
end;
$$;

revoke all on function public.toggle_dua_ameen(uuid) from public;
revoke all on function public.report_dua_post(uuid, text) from public;
revoke all on function public.set_dua_status(uuid, text) from public;
grant execute on function public.toggle_dua_ameen(uuid) to authenticated;
grant execute on function public.report_dua_post(uuid, text) to authenticated;
grant execute on function public.set_dua_status(uuid, text) to authenticated;

-- ── Realtime (optional live board) ────────────────────────────────────────

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'dua_posts'
    ) then
      execute 'alter publication supabase_realtime add table public.dua_posts';
    end if;
  end if;
end $$;
