-- Langkah 1: tanda reset data family + pengadang rekod lama (tiada data dipadam di sini)
alter table public.families add column if not exists data_reset_at timestamptz;
grant select (data_reset_at) on public.families to authenticated;

-- Rekod tendangan yang tamat sebelum reset (salinan lama dalam telefon) diabaikan secara senyap
create or replace function public.kick_skip_before_reset() returns trigger
language plpgsql security definer set search_path=public as $$
declare r timestamptz;
begin
  select data_reset_at into r from families where id = new.family_id;
  if r is not null and coalesce(new.end_ms, new.start_ms) < (extract(epoch from r) * 1000) then
    return null;
  end if;
  return new;
end $$;
drop trigger if exists kick_skip_before_reset on public.kick_sessions;
create trigger kick_skip_before_reset before insert or update on public.kick_sessions
  for each row execute function public.kick_skip_before_reset();
