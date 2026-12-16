-- Item keluarga: beg hospital, temujanji, kontraksi
create table if not exists public.family_items (
  id text primary key,
  family_id uuid not null references public.families(id) on delete cascade,
  kind text not null check (kind in ('bag','appt','contraction')),
  title text,
  cat text,
  done boolean not null default false,
  sort int not null default 0,
  start_at timestamptz,
  end_at timestamptz,
  data jsonb not null default '{}'::jsonb,
  created_by uuid references auth.users(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now()
);
create index if not exists family_items_family_kind on public.family_items (family_id, kind);
alter table public.family_items enable row level security;
drop policy if exists it_read on public.family_items;
create policy it_read on public.family_items for select using (public.is_member(family_id));
drop policy if exists it_insert on public.family_items;
create policy it_insert on public.family_items for insert with check (public.is_member(family_id));
drop policy if exists it_update on public.family_items;
create policy it_update on public.family_items for update using (public.is_member(family_id)) with check (public.is_member(family_id));
drop policy if exists it_delete on public.family_items;
create policy it_delete on public.family_items for delete using (public.is_parent(family_id));
grant select, insert, update, delete on public.family_items to authenticated;
do $$ begin
  alter publication supabase_realtime add table public.family_items;
exception when duplicate_object then null; end $$;
