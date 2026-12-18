-- Owner padam family sendiri. Ahli, rekod, SOS dan item ikut dipadam (on delete cascade).
create or replace function public.delete_family(fid uuid)
returns void language plpgsql security definer set search_path=public as $$
begin
  if not public.is_owner(fid) then raise exception 'not allowed'; end if;
  delete from families where id = fid;
end $$;
revoke all on function public.delete_family(uuid) from public, anon;
grant execute on function public.delete_family(uuid) to authenticated;
