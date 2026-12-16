-- Maklumat baby dikongsi dalam keluarga
alter table public.families add column if not exists due_date date;
alter table public.families add column if not exists baby_name text;
grant select (due_date, baby_name) on public.families to authenticated;
revoke insert, update, delete on public.families from authenticated;
grant update (name, due_date, baby_name) on public.families to authenticated;
