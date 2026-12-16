-- Gambar baby: disimpan dalam Supabase Storage (bucket peribadi 'baby'), folder ikut family_id
alter table public.families add column if not exists photo_path text;
grant select (photo_path) on public.families to authenticated;
grant update (photo_path) on public.families to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('baby', 'baby', false, 3145728, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

drop policy if exists baby_read on storage.objects;
create policy baby_read on storage.objects for select to authenticated
  using (bucket_id = 'baby' and public.is_member(((storage.foldername(name))[1])::uuid));
drop policy if exists baby_insert on storage.objects;
create policy baby_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'baby' and public.is_parent(((storage.foldername(name))[1])::uuid));
drop policy if exists baby_update on storage.objects;
create policy baby_update on storage.objects for update to authenticated
  using (bucket_id = 'baby' and public.is_parent(((storage.foldername(name))[1])::uuid));
drop policy if exists baby_delete on storage.objects;
create policy baby_delete on storage.objects for delete to authenticated
  using (bucket_id = 'baby' and public.is_parent(((storage.foldername(name))[1])::uuid));
