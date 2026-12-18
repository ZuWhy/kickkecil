-- Satu kiraan harian dikongsi untuk satu family satu hari (9 pagi – 9 malam).
-- Setiap tekan menambah (atau tolak bila Buat asal) terus di server, jadi dua telefon tak menimpa satu sama lain.
create or replace function public.day_kick(fid uuid, rid text, s_ms bigint, now_ms bigint, delta int, tgt int)
returns public.kick_sessions language plpgsql security definer set search_path=public as $$
declare r kick_sessions; c int := greatest(delta, 0);
begin
  if not public.can_edit_fam(fid) then raise exception 'not allowed'; end if;
  if rid not like ('d_' || fid::text || '_%') then raise exception 'bad id'; end if;
  insert into kick_sessions (id, family_id, start_ms, end_ms, target, hours, count, reach_ms, auto, status)
  values (rid, fid, s_ms, now_ms, tgt, 12, c, case when c >= tgt then now_ms - s_ms end, 0, case when c >= tgt then 'ok' else 'live' end)
  on conflict (id) do update set
    count    = greatest(kick_sessions.count + delta, 0),
    end_ms   = now_ms,
    reach_ms = case
                 when kick_sessions.count + delta < kick_sessions.target then null
                 when kick_sessions.reach_ms is null then now_ms - kick_sessions.start_ms
                 else kick_sessions.reach_ms end,
    status   = case when kick_sessions.count + delta >= kick_sessions.target then 'ok' else 'live' end
  where kick_sessions.family_id = fid
  returning * into r;
  return r;
end $$;
revoke all on function public.day_kick(uuid,text,bigint,bigint,int,int) from public, anon;
grant execute on function public.day_kick(uuid,text,bigint,bigint,int,int) to authenticated;
notify pgrst, 'reload schema';
