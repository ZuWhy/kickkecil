-- KickKecil: skema database (Fasa 1)
create extension if not exists pgcrypto;

create table if not exists public.families (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Keluarga',
  parent_code text unique not null default upper(substr(encode(gen_random_bytes(6),'hex'),1,8)),
  family_code text unique not null default upper(substr(encode(gen_random_bytes(6),'hex'),1,8)),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.family_members (
  family_id uuid references public.families(id) on delete cascade,
  user_id uuid references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','parent','family')),
  display_name text,
  joined_at timestamptz not null default now(),
  primary key (family_id, user_id)
);

create table if not exists public.kick_sessions (
  id text primary key,
  family_id uuid not null references public.families(id) on delete cascade,
  start_ms bigint not null,
  end_ms bigint not null,
  target int not null,
  hours int not null default 2,
  count int not null,
  reach_ms bigint,
  auto int not null default 0,
  status text not null,
  created_by uuid references auth.users(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now()
);

create table if not exists public.baby_events (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  type text not null check (type in ('breast','bottle','pump','diaper','sleep')),
  start_at timestamptz not null,
  end_at timestamptz,
  data jsonb not null default '{}'::jsonb,
  note text,
  created_by uuid references auth.users(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now()
);
create index if not exists baby_events_family_start on public.baby_events (family_id, start_at desc);
create index if not exists kick_sessions_family_start on public.kick_sessions (family_id, start_ms desc);

-- helper: adakah pengguna ahli / ibu bapa
create or replace function public.is_member(fid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from family_members where family_id = fid and user_id = auth.uid());
$$;
create or replace function public.is_parent(fid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from family_members where family_id = fid and user_id = auth.uid() and role in ('owner','parent'));
$$;

alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.kick_sessions enable row level security;
alter table public.baby_events enable row level security;

drop policy if exists fam_read on public.families;
create policy fam_read on public.families for select using (public.is_member(id));
drop policy if exists fam_update on public.families;
create policy fam_update on public.families for update using (public.is_parent(id));

drop policy if exists mem_read on public.family_members;
create policy mem_read on public.family_members for select using (public.is_member(family_id));
drop policy if exists mem_self_update on public.family_members;
create policy mem_self_update on public.family_members for update using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists mem_parent_delete on public.family_members;
create policy mem_parent_delete on public.family_members for delete using (public.is_parent(family_id) or user_id = auth.uid());

drop policy if exists kick_read on public.kick_sessions;
create policy kick_read on public.kick_sessions for select using (public.is_member(family_id));
drop policy if exists kick_insert on public.kick_sessions;
create policy kick_insert on public.kick_sessions for insert with check (public.is_member(family_id));
drop policy if exists kick_update on public.kick_sessions;
create policy kick_update on public.kick_sessions for update using (public.is_member(family_id));
drop policy if exists kick_delete on public.kick_sessions;
create policy kick_delete on public.kick_sessions for delete using (public.is_parent(family_id));

drop policy if exists ev_read on public.baby_events;
create policy ev_read on public.baby_events for select using (public.is_member(family_id));
drop policy if exists ev_insert on public.baby_events;
create policy ev_insert on public.baby_events for insert with check (public.is_member(family_id));
drop policy if exists ev_update on public.baby_events;
create policy ev_update on public.baby_events for update using (public.is_member(family_id));
drop policy if exists ev_delete on public.baby_events;
create policy ev_delete on public.baby_events for delete using (public.is_parent(family_id));

-- buat keluarga baru (pencipta jadi owner)
create or replace function public.create_family(fname text, dname text)
returns public.families language plpgsql security definer set search_path = public as $$
declare f families;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  insert into families (name, created_by) values (coalesce(nullif(fname,''),'Keluarga'), auth.uid()) returning * into f;
  insert into family_members (family_id, user_id, role, display_name) values (f.id, auth.uid(), 'owner', dname);
  return f;
end $$;

-- sertai keluarga guna kod (kod ibu bapa atau kod family)
create or replace function public.join_family(code text, dname text)
returns uuid language plpgsql security definer set search_path = public as $$
declare f families; r text;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  select * into f from families where parent_code = upper(trim(code)) or family_code = upper(trim(code));
  if f.id is null then raise exception 'kod tidak sah'; end if;
  r := case when f.parent_code = upper(trim(code)) then 'parent' else 'family' end;
  insert into family_members (family_id, user_id, role, display_name) values (f.id, auth.uid(), r, dname)
    on conflict (family_id, user_id) do update set role = case when family_members.role = 'owner' then 'owner' when excluded.role = 'parent' then 'parent' else family_members.role end;
  return f.id;
end $$;

revoke all on function public.create_family(text,text) from public, anon;
revoke all on function public.join_family(text,text) from public, anon;
grant execute on function public.create_family(text,text) to authenticated;
grant execute on function public.join_family(text,text) to authenticated;

grant select, insert, update, delete on public.families, public.family_members, public.kick_sessions, public.baby_events to authenticated;

-- realtime untuk sync dua telefon
do $$ begin
  alter publication supabase_realtime add table public.kick_sessions, public.baby_events, public.family_members;
exception when duplicate_object then null; end $$;
