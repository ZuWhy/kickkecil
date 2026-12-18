-- Butang "Reset semua rekod" dalam Tetapan: hanya ibu bapa (owner/parent) boleh guna.
-- Family, ahli, maklumat baby dan tetapan kekal.
create or replace function public.reset_family_records(fid uuid)
returns void language plpgsql security definer set search_path=public as $$
begin
  if not public.is_parent(fid) then raise exception 'not allowed'; end if;
  update families set data_reset_at = now() where id = fid;
  delete from kick_sessions where family_id = fid;
  delete from baby_events   where family_id = fid;
  delete from family_items  where family_id = fid;
  delete from alerts        where family_id = fid;
  delete from reminder_log  where family_id = fid;
end $$;
revoke all on function public.reset_family_records(uuid) from public, anon;
grant execute on function public.reset_family_records(uuid) to authenticated;
