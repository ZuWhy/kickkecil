-- Peranan 'family' = tengok sahaja. Hanya owner/parent boleh tambah atau ubah.
drop policy if exists kick_insert on public.kick_sessions;
create policy kick_insert on public.kick_sessions for insert with check (public.is_parent(family_id));
drop policy if exists kick_update on public.kick_sessions;
create policy kick_update on public.kick_sessions for update using (public.is_parent(family_id)) with check (public.is_parent(family_id));

drop policy if exists ev_insert on public.baby_events;
create policy ev_insert on public.baby_events for insert with check (public.is_parent(family_id));
drop policy if exists ev_update on public.baby_events;
create policy ev_update on public.baby_events for update using (public.is_parent(family_id)) with check (public.is_parent(family_id));

drop policy if exists it_insert on public.family_items;
create policy it_insert on public.family_items for insert with check (public.is_parent(family_id));
drop policy if exists it_update on public.family_items;
create policy it_update on public.family_items for update using (public.is_parent(family_id)) with check (public.is_parent(family_id));

-- Kod jemputan hanya untuk ibu bapa
create or replace function public.family_codes(fid uuid)
returns table(parent_code text, family_code text)
language plpgsql stable security definer set search_path = public as $$
begin
  if public.is_parent(fid) then
    return query select f.parent_code, f.family_code from families f where f.id = fid;
  end if;
end $$;
