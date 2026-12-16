-- Ahli keluarga boleh diberi kebenaran edit (tambah & ubah sahaja) oleh suami/isteri
alter table public.family_members add column if not exists can_edit boolean not null default false;

create or replace function public.can_edit_fam(fid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from family_members where family_id = fid and user_id = auth.uid()
                 and (role in ('owner','parent') or can_edit));
$$;

-- ahli tak boleh ubah peranan/kebenaran sendiri; hanya nama paparan
revoke update on public.family_members from authenticated;
grant update (display_name) on public.family_members to authenticated;

create or replace function public.set_can_edit(fid uuid, uid uuid, val boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_parent(fid) then raise exception 'not allowed'; end if;
  update family_members set can_edit = val where family_id = fid and user_id = uid and role = 'family';
end $$;
revoke all on function public.set_can_edit(uuid,uuid,boolean) from public, anon;
grant execute on function public.set_can_edit(uuid,uuid,boolean) to authenticated;

drop policy if exists kick_insert on public.kick_sessions;
create policy kick_insert on public.kick_sessions for insert with check (public.can_edit_fam(family_id));
drop policy if exists kick_update on public.kick_sessions;
create policy kick_update on public.kick_sessions for update using (public.can_edit_fam(family_id)) with check (public.can_edit_fam(family_id));

drop policy if exists ev_insert on public.baby_events;
create policy ev_insert on public.baby_events for insert with check (public.can_edit_fam(family_id));
drop policy if exists ev_update on public.baby_events;
create policy ev_update on public.baby_events for update using (public.can_edit_fam(family_id)) with check (public.can_edit_fam(family_id));

drop policy if exists it_insert on public.family_items;
create policy it_insert on public.family_items for insert with check (public.can_edit_fam(family_id));
drop policy if exists it_update on public.family_items;
create policy it_update on public.family_items for update using (public.can_edit_fam(family_id)) with check (public.can_edit_fam(family_id));
