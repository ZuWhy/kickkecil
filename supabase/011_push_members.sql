-- Senarai ahli family yang ada notifikasi aktif (untuk tunjuk 🔔/🔕 dalam Tetapan)
create or replace function public.push_members(fid uuid)
returns setof uuid language sql stable security definer set search_path=public as $$
  select distinct s.user_id from push_subscriptions s
  join family_members m on m.user_id=s.user_id and m.family_id=fid
  where public.is_member(fid);
$$;
revoke all on function public.push_members(uuid) from public, anon;
grant execute on function public.push_members(uuid) to authenticated;
