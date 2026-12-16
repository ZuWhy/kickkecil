-- 1) Buang ahli: pemilik boleh buang sesiapa (kecuali diri sendiri); ibu bapa boleh buang ahli keluarga; tiada siapa boleh buang pemilik
create or replace function public.is_owner(fid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from family_members where family_id = fid and user_id = auth.uid() and role = 'owner');
$$;
drop policy if exists mem_parent_delete on public.family_members;
drop policy if exists mem_delete on public.family_members;
create policy mem_delete on public.family_members for delete using (
  role <> 'owner' and (
    user_id = auth.uid()
    or (role = 'family' and public.is_parent(family_id))
    or (role = 'parent' and public.is_owner(family_id))
  )
);

-- 2) Kecemasan (SOS)
create table if not exists public.alerts (
  id uuid primary key default gen_random_uuid(),
  family_id uuid not null references public.families(id) on delete cascade,
  kind text not null check (kind in ('labor','water','bleed','call','other')),
  lat double precision,
  lng double precision,
  created_by uuid references auth.users(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  ack_by uuid[] not null default '{}',
  resolved_at timestamptz
);
create index if not exists alerts_family_created on public.alerts (family_id, created_at desc);
alter table public.alerts enable row level security;
drop policy if exists al_read on public.alerts;
create policy al_read on public.alerts for select using (public.is_member(family_id));
drop policy if exists al_insert on public.alerts;
create policy al_insert on public.alerts for insert with check (public.is_member(family_id) and created_by = auth.uid());
drop policy if exists al_resolve on public.alerts;
create policy al_resolve on public.alerts for update using (public.is_parent(family_id) or created_by = auth.uid()) with check (public.is_member(family_id));
grant select, insert, update on public.alerts to authenticated;

create or replace function public.ack_alert(aid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update alerts set ack_by = array(select distinct x from unnest(ack_by || auth.uid()) as x)
   where id = aid and public.is_member(family_id);
end $$;
revoke all on function public.ack_alert(uuid) from public, anon;
grant execute on function public.ack_alert(uuid) to authenticated;

-- 3) Langganan push (setiap telefon)
create table if not exists public.push_subscriptions (
  endpoint text primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  p256dh text not null,
  auth text not null,
  created_at timestamptz not null default now()
);
alter table public.push_subscriptions enable row level security;
drop policy if exists ps_own on public.push_subscriptions;
create policy ps_own on public.push_subscriptions for all using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update, delete on public.push_subscriptions to authenticated;

-- 4) Rahsia server (kunci VAPID) - tiada akses untuk pengguna, hanya server function
create table if not exists public.app_secrets (name text primary key, value jsonb not null);
alter table public.app_secrets enable row level security;
revoke all on public.app_secrets from anon, authenticated;

do $$ begin
  alter publication supabase_realtime add table public.alerts;
exception when duplicate_object then null; end $$;
