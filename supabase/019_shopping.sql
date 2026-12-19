-- Senarai barang untuk dibeli (tab Ibu > Beli)
alter table public.family_items drop constraint if exists family_items_kind_check;
alter table public.family_items add constraint family_items_kind_check check (kind in ('bag','appt','contraction','shop'));
-- Masukkan senarai Zuhairi & Ainna ke family "Keluarga" (sekali sahaja; tidak tindih kalau sudah ada)
insert into public.family_items (id, family_id, kind, cat, title, done, sort, data)
select v.* from public.families f cross join lateral (values
(f.id||':shop:'||0, f.id, 'shop', 'baby', 'Baju baby newborn', false, 0, '{"urls": []}'::jsonb),
(f.id||':shop:'||1, f.id, 'shop', 'baby', 'Sarung tangan & kaki', false, 1, '{"urls": []}'::jsonb),
(f.id||':shop:'||2, f.id, 'shop', 'baby', 'Swaddle', false, 2, '{"urls": []}'::jsonb),
(f.id||':shop:'||3, f.id, 'shop', 'baby', 'Sapu tangan baby', false, 3, '{"urls": []}'::jsonb),
(f.id||':shop:'||4, f.id, 'shop', 'baby', 'Barut baby', false, 4, '{"urls": []}'::jsonb),
(f.id||':shop:'||5, f.id, 'shop', 'baby', 'Rompers baby', false, 5, '{"urls": []}'::jsonb),
(f.id||':shop:'||6, f.id, 'shop', 'baby', 'Topi baby', false, 6, '{"urls": []}'::jsonb),
(f.id||':shop:'||7, f.id, 'shop', 'baby', 'Botol susu', false, 7, '{"urls": []}'::jsonb),
(f.id||':shop:'||8, f.id, 'shop', 'baby', 'Susu newborn', false, 8, '{"urls": []}'::jsonb),
(f.id||':shop:'||9, f.id, 'shop', 'baby', 'Tuala', false, 9, '{"urls": []}'::jsonb),
(f.id||':shop:'||10, f.id, 'shop', 'baby', 'Sepit kuku', false, 10, '{"urls": []}'::jsonb),
(f.id||':shop:'||11, f.id, 'shop', 'baby', 'Sikat', false, 11, '{"urls": []}'::jsonb),
(f.id||':shop:'||12, f.id, 'shop', 'baby', 'Cotton bud', false, 12, '{"urls": []}'::jsonb),
(f.id||':shop:'||13, f.id, 'shop', 'baby', 'Kapas lap tali pusat', false, 13, '{"urls": []}'::jsonb),
(f.id||':shop:'||14, f.id, 'shop', 'baby', 'Minyak telon baby', false, 14, '{"urls": []}'::jsonb),
(f.id||':shop:'||15, f.id, 'shop', 'baby', 'Sabun baju baby', false, 15, '{"urls": []}'::jsonb),
(f.id||':shop:'||16, f.id, 'shop', 'baby', 'Pampers newborn (beli satu pack besar je, nanti dah habis beli size S)', false, 16, '{"urls": []}'::jsonb),
(f.id||':shop:'||17, f.id, 'shop', 'baby', 'Baby wipes', false, 17, '{"urls": ["https://my.shp.ee/NrnyvSks", "https://my.shp.ee/vCZXsyuy"]}'::jsonb),
(f.id||':shop:'||18, f.id, 'shop', 'baby', 'Hanger baby', false, 18, '{"urls": []}'::jsonb),
(f.id||':shop:'||19, f.id, 'shop', 'big', 'Almari baju baby', false, 19, '{"urls": []}'::jsonb),
(f.id||':shop:'||20, f.id, 'shop', 'big', 'Carseat', true, 20, '{"urls": []}'::jsonb),
(f.id||':shop:'||21, f.id, 'shop', 'big', 'Stroller + infant carrier', true, 21, '{"urls": []}'::jsonb),
(f.id||':shop:'||22, f.id, 'shop', 'big', 'Carrier', true, 22, '{"urls": []}'::jsonb),
(f.id||':shop:'||23, f.id, 'shop', 'big', 'Bottle washer + sterilizer', false, 23, '{"urls": ["https://my.shp.ee/wcVPtHEm"]}'::jsonb),
(f.id||':shop:'||24, f.id, 'shop', 'big', 'Baby cot', false, 24, '{"urls": ["https://my.shp.ee/67boeTmz"]}'::jsonb),
(f.id||':shop:'||25, f.id, 'shop', 'big', 'Baby bath tub', false, 25, '{"urls": ["https://my.shp.ee/bmNvEFey"]}'::jsonb),
(f.id||':shop:'||26, f.id, 'shop', 'big', 'Tilam baby', false, 26, '{"urls": []}'::jsonb),
(f.id||':shop:'||27, f.id, 'shop', 'big', 'Ampai baby', false, 27, '{"urls": []}'::jsonb),
(f.id||':shop:'||28, f.id, 'shop', 'big', 'Pampers dustbin', false, 28, '{"urls": []}'::jsonb),
(f.id||':shop:'||29, f.id, 'shop', 'big', 'Bag baby', false, 29, '{"urls": []}'::jsonb),
(f.id||':shop:'||30, f.id, 'shop', 'mum', 'Pump susu manual', false, 30, '{"urls": ["https://my.shp.ee/KKouKYEv"]}'::jsonb),
(f.id||':shop:'||31, f.id, 'shop', 'mum', 'Bengkong', false, 31, '{"urls": []}'::jsonb),
(f.id||':shop:'||32, f.id, 'shop', 'mum', 'Kain batik', false, 32, '{"urls": []}'::jsonb),
(f.id||':shop:'||33, f.id, 'shop', 'mum', 'Pad maternity (as of now, 20pcs blood pad jenis pampers)', true, 33, '{"urls": []}'::jsonb),
(f.id||':shop:'||34, f.id, 'shop', 'mum', 'Pad maternity normal', false, 34, '{"urls": []}'::jsonb),
(f.id||':shop:'||35, f.id, 'shop', 'mum', 'Minyak panas', false, 35, '{"urls": []}'::jsonb),
(f.id||':shop:'||36, f.id, 'shop', 'mum', 'Stokin', false, 36, '{"urls": []}'::jsonb),
(f.id||':shop:'||37, f.id, 'shop', 'mum', 'Bra nursing', false, 37, '{"urls": []}'::jsonb),
(f.id||':shop:'||38, f.id, 'shop', 'mum', 'Krim nipple crack', false, 38, '{"urls": []}'::jsonb),
(f.id||':shop:'||39, f.id, 'shop', 'mum', 'Hydrogen krim untuk luka', false, 39, '{"urls": []}'::jsonb),
(f.id||':shop:'||40, f.id, 'shop', 'mum', 'Ubat cuci luka', true, 40, '{"urls": []}'::jsonb),
(f.id||':shop:'||41, f.id, 'shop', 'mum', 'Kapas buat cuci air luka', false, 41, '{"urls": []}'::jsonb),
(f.id||':shop:'||42, f.id, 'shop', 'mum', 'Kipas keringkan luka', false, 42, '{"urls": []}'::jsonb),
(f.id||':shop:'||43, f.id, 'shop', 'mum', 'Nursing pad', true, 43, '{"urls": []}'::jsonb),
(f.id||':shop:'||44, f.id, 'shop', 'mum', 'Colostrum collector set', false, 44, '{"urls": []}'::jsonb),
(f.id||':shop:'||45, f.id, 'shop', 'mum', 'Nursing pillow', false, 45, '{"urls": []}'::jsonb)
) as v(id, family_id, kind, cat, title, done, sort, data)
where f.name = 'Keluarga'
on conflict (id) do nothing;
notify pgrst, 'reload schema';
select cat, count(*) jumlah, count(*) filter (where done) dah_beli from public.family_items where kind='shop' group by cat order by cat;
