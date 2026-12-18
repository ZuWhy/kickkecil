-- App versi lama (dalam telefon yang belum kemas kini) hantar rekod harian dengan id sendiri.
-- Pengawal ini satukan rekod itu ke rekod harian dikongsi (id d_<family>_<tarikh>) dan tidak simpan salinan berasingan.
create or replace function public.kick_day_merge() returns trigger
language plpgsql security definer set search_path=public as $$
declare nine bigint; rid text;
begin
  if new.id like 'd\_%' or new.hours <> 12 then return new; end if;
  nine := (extract(epoch from (date_trunc('day', to_timestamp(new.start_ms/1000.0) at time zone 'Asia/Kuala_Lumpur') + interval '9 hours') at time zone 'Asia/Kuala_Lumpur') * 1000)::bigint;
  if new.start_ms <> nine then return new; end if;
  rid := 'd_' || new.family_id || '_' || to_char(to_timestamp(new.start_ms/1000.0) at time zone 'Asia/Kuala_Lumpur', 'YYYYMMDD');
  insert into kick_sessions (id, family_id, start_ms, end_ms, target, hours, count, reach_ms, auto, status, created_by)
  values (rid, new.family_id, new.start_ms, new.end_ms, new.target, 12, new.count,
          case when new.count >= new.target then coalesce(new.reach_ms, new.end_ms - new.start_ms) end, 0,
          case when new.count >= new.target then 'ok' else 'live' end, new.created_by)
  on conflict (id) do update set
    count    = greatest(kick_sessions.count, excluded.count),
    end_ms   = greatest(kick_sessions.end_ms, excluded.end_ms),
    reach_ms = case when greatest(kick_sessions.count, excluded.count) >= kick_sessions.target
                    then coalesce(kick_sessions.reach_ms, excluded.reach_ms, excluded.end_ms - kick_sessions.start_ms) end,
    status   = case when greatest(kick_sessions.count, excluded.count) >= kick_sessions.target then 'ok' else 'live' end;
  return null; -- jangan simpan salinan berasingan
end $$;
drop trigger if exists kick_day_merge on public.kick_sessions;
create trigger kick_day_merge before insert or update on public.kick_sessions
  for each row execute function public.kick_day_merge();

-- Satukan rekod lama yang sudah ada, kemudian buang salinannya
do $$
declare r kick_sessions; rid text;
begin
  for r in select * from kick_sessions where id not like 'd\_%' and hours = 12
           and start_ms = (extract(epoch from (date_trunc('day', to_timestamp(start_ms/1000.0) at time zone 'Asia/Kuala_Lumpur') + interval '9 hours') at time zone 'Asia/Kuala_Lumpur') * 1000)::bigint
  loop
    rid := 'd_' || r.family_id || '_' || to_char(to_timestamp(r.start_ms/1000.0) at time zone 'Asia/Kuala_Lumpur', 'YYYYMMDD');
    insert into kick_sessions (id, family_id, start_ms, end_ms, target, hours, count, reach_ms, auto, status, created_by)
    values (rid, r.family_id, r.start_ms, r.end_ms, r.target, 12, r.count,
            case when r.count >= r.target then coalesce(r.reach_ms, r.end_ms - r.start_ms) end, 0,
            case when r.count >= r.target then 'ok' else 'live' end, r.created_by)
    on conflict (id) do update set
      count    = greatest(kick_sessions.count, excluded.count),
      end_ms   = greatest(kick_sessions.end_ms, excluded.end_ms),
      reach_ms = case when greatest(kick_sessions.count, excluded.count) >= kick_sessions.target
                      then coalesce(kick_sessions.reach_ms, excluded.reach_ms, excluded.end_ms - kick_sessions.start_ms) end,
      status   = case when greatest(kick_sessions.count, excluded.count) >= kick_sessions.target then 'ok' else 'live' end;
    delete from kick_sessions where id = r.id;
  end loop;
end $$;
select left(id,4)||'…'||right(id,6) id, count, status, hours,
  to_char(to_timestamp(end_ms/1000) at time zone 'Asia/Kuala_Lumpur','HH24:MI') akhir from kick_sessions order by start_ms, id;
