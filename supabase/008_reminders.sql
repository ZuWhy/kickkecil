-- Fasa 2: peringatan push berjadual
alter table public.families add column if not exists remind_feed boolean not null default true;
alter table public.families add column if not exists feed_gap_min int not null default 180;
alter table public.families add column if not exists remind_appt boolean not null default true;
alter table public.families add column if not exists kick_rem time;
alter table public.families add column if not exists quiet_on boolean not null default false;
alter table public.families add column if not exists quiet_start time not null default '00:00';
alter table public.families add column if not exists quiet_end time not null default '06:00';
alter table public.families add column if not exists tz text not null default 'Asia/Kuala_Lumpur';
grant select (remind_feed, feed_gap_min, remind_appt, kick_rem, quiet_on, quiet_start, quiet_end, tz) on public.families to authenticated;
grant update (remind_feed, feed_gap_min, remind_appt, kick_rem, quiet_on, quiet_start, quiet_end, tz) on public.families to authenticated;

-- log supaya peringatan tak berulang (hanya server)
create table if not exists public.reminder_log (
  family_id uuid not null references public.families(id) on delete cascade,
  key text not null,
  sent_at timestamptz not null default now(),
  primary key (family_id, key)
);
alter table public.reminder_log enable row level security;
revoke all on public.reminder_log from anon, authenticated;

-- rahsia untuk panggilan cron (dijana dalam database, tiada siapa perlu taip)
insert into public.app_secrets (name, value)
values ('cron', jsonb_build_object('secret', encode(gen_random_bytes(24), 'hex')))
on conflict (name) do nothing;

-- jadual setiap 5 minit
create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;
do $$ begin
  perform cron.unschedule('kickkecil-reminders');
exception when others then null; end $$;
select cron.schedule('kickkecil-reminders', '*/5 * * * *', $job$
  select net.http_post(
    url := 'https://kkaoqzggqbkppnifvizm.supabase.co/functions/v1/reminders',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-cron-secret',
               (select value->>'secret' from public.app_secrets where name = 'cron')),
    body := '{}'::jsonb,
    timeout_milliseconds := 25000
  );
$job$);
