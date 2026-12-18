-- Langkah 2: padam SEMUA rekod family "Zuhairi & Ainna". Family, ahli, maklumat baby dan tetapan kekal.
do $$
declare f uuid;
begin
  select id into f from public.families where name = 'Zuhairi & Ainna';
  if f is null then raise exception 'family tidak dijumpai'; end if;
  update public.families set data_reset_at = now() where id = f;
  delete from public.kick_sessions where family_id = f;
  delete from public.baby_events   where family_id = f;
  delete from public.family_items  where family_id = f;
  delete from public.alerts        where family_id = f;
  delete from public.reminder_log  where family_id = f;
end $$;
select
  (select count(*) from public.families where name='Zuhairi & Ainna') as family_kekal,
  (select count(*) from public.family_members m join public.families f on f.id=m.family_id where f.name='Zuhairi & Ainna') as ahli_kekal,
  (select count(*) from public.kick_sessions k join public.families f on f.id=k.family_id where f.name='Zuhairi & Ainna') as tendangan,
  (select count(*) from public.baby_events e join public.families f on f.id=e.family_id where f.name='Zuhairi & Ainna') as baby,
  (select count(*) from public.family_items i join public.families f on f.id=i.family_id where f.name='Zuhairi & Ainna') as item,
  (select count(*) from public.alerts a join public.families f on f.id=a.family_id where f.name='Zuhairi & Ainna') as sos;
