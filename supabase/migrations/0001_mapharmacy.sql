create table public.pharmacies (
  id text primary key, name text not null, address text not null, phone text not null,
  latitude double precision not null, longitude double precision not null,
  opens_at int not null check (opens_at between 0 and 24), closes_at int not null check (closes_at between 0 and 24),
  offers_delivery boolean not null default false, on_duty boolean not null default false,
  is_example boolean not null default false
);
create table public.medicines (
  id text primary key, name text not null, dosage text not null, form text not null,
  needs_prescription boolean not null default false, category text not null
);
-- Jamais de quantité de stock : seulement une disponibilité.
create table public.offers (
  pharmacy_id text not null references public.pharmacies on delete cascade,
  medicine_id text not null references public.medicines on delete cascade,
  price int not null check (price >= 0), available boolean not null default true,
  updated_at timestamptz not null default now(), primary key (pharmacy_id, medicine_id)
);
create table public.tips (id text primary key, title text not null, text text not null, icon text not null);
create table public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  pharmacy_id text not null references public.pharmacies, medicine_id text not null references public.medicines,
  price int not null default 0, delivery_fee int not null default 0,
  payment text not null check (payment in ('orangeMoney','mtnMomo','cash')),
  latitude double precision not null, longitude double precision not null,
  note text not null default '' check (char_length(note) <= 500),
  prescription_path text, delivery_code text not null default '', status text not null default 'pending',
  created_at timestamptz not null default now()
);
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  pharmacy_id text not null references public.pharmacies,
  text text not null check (char_length(text) between 1 and 1000),
  kind text not null default 'text' check (kind in ('text','prescription')),
  from_pharmacy boolean not null default false, prescription_path text,
  created_at timestamptz not null default now()
);
create index orders_user on public.orders (user_id, created_at desc);
create index messages_user on public.messages (user_id, created_at);

-- Le prix, les frais, le code et le statut viennent du serveur, jamais du téléphone.
create function public.prepare_order() returns trigger language plpgsql security definer set search_path = public as $$
declare o offers; p pharmacies; m medicines; km double precision;
begin
  select * into o from offers where pharmacy_id = new.pharmacy_id and medicine_id = new.medicine_id;
  if o.pharmacy_id is null or not o.available then raise exception 'Ce produit n''est plus disponible dans cette pharmacie.'; end if;
  select * into p from pharmacies where id = new.pharmacy_id;
  select * into m from medicines where id = new.medicine_id;
  if not p.offers_delivery then raise exception 'Cette pharmacie ne livre pas.'; end if;
  if m.needs_prescription and coalesce(new.prescription_path, '') = '' then raise exception 'Ce produit demande une photo d''ordonnance.'; end if;
  if new.prescription_path is not null and split_part(new.prescription_path, '/', 1) <> new.user_id::text then raise exception 'Ordonnance non reconnue.'; end if;
  km := 6371 * 2 * asin(sqrt(power(sin(radians(new.latitude - p.latitude) / 2), 2)
        + cos(radians(p.latitude)) * cos(radians(new.latitude)) * power(sin(radians(new.longitude - p.longitude) / 2), 2)));
  if km > 40 then raise exception 'Cette adresse est trop loin de la pharmacie pour une livraison.'; end if;
  new.price := o.price;
  new.delivery_fee := (ceil((4000 + km * 1500) / 500.0) * 500)::int;
  new.delivery_code := lpad((floor(random() * 9000) + 1000)::int::text, 4, '0');
  new.status := 'pending';
  new.created_at := now();
  return new;
end $$;
create trigger prepare_order before insert on public.orders for each row execute function public.prepare_order();

alter table public.pharmacies enable row level security;
alter table public.medicines enable row level security;
alter table public.offers enable row level security;
alter table public.tips enable row level security;
alter table public.orders enable row level security;
alter table public.messages enable row level security;
create policy read_all on public.pharmacies for select using (true);
create policy read_all on public.medicines for select using (true);
create policy read_all on public.offers for select using (true);
create policy read_all on public.tips for select using (true);
create policy own_read on public.orders for select to authenticated using (user_id = auth.uid());
create policy own_add on public.orders for insert to authenticated with check (user_id = auth.uid());
create policy own_read on public.messages for select to authenticated using (user_id = auth.uid());
create policy own_add on public.messages for insert to authenticated with check (
  user_id = auth.uid() and from_pharmacy = false
  and (prescription_path is null or split_part(prescription_path, '/', 1) = auth.uid()::text));

insert into storage.buckets (id, name, public) values ('prescriptions', 'prescriptions', false) on conflict (id) do nothing;
create policy rx_add on storage.objects for insert to authenticated with check (bucket_id = 'prescriptions' and (storage.foldername(name))[1] = auth.uid()::text);
create policy rx_read on storage.objects for select to authenticated using (bucket_id = 'prescriptions' and (storage.foldername(name))[1] = auth.uid()::text);
create policy rx_delete on storage.objects for delete to authenticated using (bucket_id = 'prescriptions' and (storage.foldername(name))[1] = auth.uid()::text);

create function public.delete_account() returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  delete from auth.users where id = auth.uid();
end $$;
revoke all on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;

-- Données d'exemple (numéros volontairement non joignables).
insert into public.pharmacies values
 ('ex1','Pharmacie Kipé Centre (exemple)','Route Le Prince, Kipé','+224 000 00 00 01',9.6105,-13.6450,8,22,true,false,true),
 ('ex2','Pharmacie Taouyah (exemple)','Carrefour Taouyah, Ratoma','+224 000 00 00 02',9.5762,-13.6553,7,21,true,false,true),
 ('ex3','Pharmacie de Nuit Cosa (exemple)','Cosa, Ratoma','+224 000 00 00 03',9.6255,-13.6200,0,24,true,true,true),
 ('ex4','Pharmacie Nongo (exemple)','Nongo, Ratoma','+224 000 00 00 04',9.6562,-13.6331,8,20,true,false,true),
 ('ex5','Pharmacie Bambéto (exemple)','Bambéto, Ratoma','+224 000 00 00 05',9.6005,-13.6228,8,21,false,false,true),
 ('ex6','Pharmacie Kaloum (exemple)','Avenue de la République, Kaloum','+224 000 00 00 06',9.5092,-13.7122,8,19,true,false,true);
insert into public.medicines values
 ('m01','Paracétamol','500 mg','Comprimés',false,'Médicaments'),
 ('m02','Ibuprofène','400 mg','Comprimés',false,'Médicaments'),
 ('m03','Amoxicilline','500 mg','Gélules',true,'Médicaments'),
 ('m04','Artéméther / Luméfantrine','20/120 mg','Comprimés',true,'Médicaments'),
 ('m05','Metformine','500 mg','Comprimés',true,'Médicaments'),
 ('m06','Sels de réhydratation (SRO)','sachet','Poudre',false,'Médicaments'),
 ('m07','Vitamine C','500 mg','Comprimés',false,'Parapharmacie'),
 ('m08','Gel hydroalcoolique','100 ml','Gel',false,'Parapharmacie'),
 ('m09','Crème hydratante','200 ml','Crème',false,'Parapharmacie'),
 ('m10','Tisane de citronnelle','20 sachets','Infusion',false,'Médecine naturelle'),
 ('m11','Lait infantile 1er âge','400 g','Poudre',false,'Bébé et maternité'),
 ('m12','Couches nouveau-né','paquet de 30','Couches',false,'Bébé et maternité');
insert into public.offers (pharmacy_id, medicine_id, price, available)
select p.id, m.id,
  (round((case m.id when 'm01' then 5000 when 'm02' then 12000 when 'm03' then 25000 when 'm04' then 35000 when 'm05' then 18000 when 'm06' then 3000
     when 'm07' then 8000 when 'm08' then 10000 when 'm09' then 22000 when 'm10' then 9000 when 'm11' then 85000 else 60000 end)
     * (0.92 + ((substr(p.id,3)::int + substr(m.id,2)::int) % 5) * 0.04) / 500.0) * 500)::int,
  (substr(p.id,3)::int + substr(m.id,2)::int) % 4 <> 0
from public.pharmacies p cross join public.medicines m;
insert into public.tips values
 ('t1','Diarrhée : bien s''hydrater','Buvez régulièrement des sels de réhydratation (SRO) dissous dans de l''eau propre. Si la diarrhée dure ou si un enfant est très fatigué, consultez sans attendre.','drop.fill'),
 ('t2','Antibiotiques : jamais sans ordonnance','Les antibiotiques ne se prennent que sur ordonnance, à la dose et pour la durée prescrites, même si vous vous sentez mieux.','cross.case.fill'),
 ('t3','Fièvre et paludisme','Une fièvre qui dure ou revient doit être contrôlée par un test. Demandez conseil à votre pharmacien ou à un médecin.','thermometer.medium'),
 ('t4','Bien conserver ses médicaments','À l''abri de la chaleur et de l''humidité, hors de portée des enfants. Vérifiez toujours la date de péremption.','archivebox.fill');
