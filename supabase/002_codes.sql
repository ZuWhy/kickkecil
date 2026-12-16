-- Sembunyikan kod jemputan dari jadual families; ambil melalui fungsi ikut peranan
revoke select on public.families from authenticated;
grant select (id, name, created_by, created_at) on public.families to authenticated;

create or replace function public.family_codes(fid uuid)
returns table(parent_code text, family_code text)
language plpgsql stable security definer set search_path = public as $$
begin
  if public.is_parent(fid) then
    return query select f.parent_code, f.family_code from families f where f.id = fid;
  elsif public.is_member(fid) then
    return query select null::text, f.family_code from families f where f.id = fid;
  end if;
end $$;
revoke all on function public.family_codes(uuid) from public, anon;
grant execute on function public.family_codes(uuid) to authenticated;
