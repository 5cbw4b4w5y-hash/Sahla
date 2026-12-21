-- Kontakt erst nach Zahlung (Sherif, 21.12.2026).
-- Jeder Anbieter pflegt seine Fahrzeuge und Fahrer. Im Angebot wählt er
-- Fahrzeug und Fahrer. Die Agentur sieht Name und Telefon des Fahrers erst,
-- wenn ihre Zahlung bestätigt ist; der Anbieter sieht dann auch die Nummer
-- der Agentur. Vorher sind Telefonnummern für andere Nutzer gesperrt.

-- 1. Telefonnummern in profiles nicht mehr für alle lesbar.
--    Spaltenrechte: alles außer phone. Die eigene Nummer kommt über
--    my_profile(), fremde Nummern nur über contact_phones() und
--    trip_contact(). Hinweis: Mit Spaltenrechten scheitert ein Upsert
--    (insert ... on conflict) auf profiles; die App nutzt update, sonst insert.
revoke select on profiles from authenticated, anon;
grant select (id, role, name, company_name, created_at, services)
  on profiles to authenticated;

create function my_profile() returns profiles
language sql stable security definer set search_path = public as $$
  select * from profiles where id = auth.uid()
$$;
revoke execute on function my_profile() from public, anon;
grant execute on function my_profile() to authenticated;

-- Zahlung bestätigt für eine Fahrt zwischen mir und p (in beide Richtungen).
create function paid_contact_with(p uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from payments
     where status = 'confirmed'
       and ((customer_id = auth.uid() and driver_id = p)
         or (driver_id = auth.uid() and customer_id = p)))
$$;
revoke execute on function paid_contact_with(uuid) from public, anon;
grant execute on function paid_contact_with(uuid) to authenticated;

-- Telefonnummern zu mehreren Profilen (z.B. Liste der Zahlungen).
-- Nummer nur für sich selbst, Verwaltung oder nach bestätigter Zahlung,
-- sonst null.
create function contact_phones(p_ids uuid[]) returns table (id uuid, phone text)
language sql stable security definer set search_path = public as $$
  select p.id, case when p.id = auth.uid() or my_role() = 'admin'
                         or paid_contact_with(p.id)
                    then p.phone end
    from profiles p where p.id = any (p_ids)
$$;
revoke execute on function contact_phones(uuid[]) from public, anon;
grant execute on function contact_phones(uuid[]) to authenticated;

-- 2. Fahrzeug oder Fahrer nach der Buchung tauschen (Sherif, 21.12.2026).
--    Erlaubt bis zum Start der Fahrt, nur mit eigenen, geprüften und am
--    Fahrttag gültigen Fahrzeugen und Fahrern. Gleiche oder größere
--    Fahrzeugklasse (Upgrade ja, Downgrade nein). Jeder Tausch wird
--    gespeichert und die Agentur bekommt eine Nachricht.

-- Rang der Klassen: Limousine < Familien-Van < 16-Sitzer < Kleinbus < Bus.
create function class_rank(c vehicle_class) returns int
language sql immutable as $$
  select array_position(enum_range(null::vehicle_class), c)
$$;

create table offer_changes (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references requests on delete cascade,
  offer_id uuid not null references offers on delete cascade,
  old_vehicle_id uuid references vehicles on delete set null,
  new_vehicle_id uuid references vehicles on delete set null,
  old_chauffeur_id uuid references chauffeurs on delete set null,
  new_chauffeur_id uuid references chauffeurs on delete set null,
  reason text not null,
  changed_by uuid references profiles on delete set null,
  changed_at timestamptz not null default now()
);
alter table offer_changes enable row level security;
create policy "Tausch lesen" on offer_changes for select
  using (my_role() = 'admin' or exists (
    select 1 from offers o join requests r on r.id = o.request_id
     where o.id = offer_id
       and (o.driver_id = auth.uid() or r.customer_id = auth.uid())));
grant select on offer_changes to authenticated;

create function change_offer(
  p_request uuid, p_vehicle uuid, p_chauffeur uuid, p_reason text)
returns void language plpgsql security definer set search_path = public as $$
declare
  r requests; o offers; v vehicles; ch chauffeurs; old_v vehicles;
  wanted vehicle_class;
begin
  select * into r from requests where id = p_request;
  select * into o from offers where request_id = p_request and status = 'accepted';
  if r.id is null or o.id is null or o.driver_id <> auth.uid()
     or r.status <> 'booked' then
    raise exception 'not allowed';
  end if;
  if exists (select 1 from trip_tracking
              where request_id = p_request and started_at is not null) then
    raise exception 'trip already started';
  end if;
  if coalesce(trim(p_reason), '') = '' then
    raise exception 'reason required';
  end if;
  if p_vehicle is not distinct from o.vehicle_id
     and p_chauffeur is not distinct from o.chauffeur_id then
    return;
  end if;

  if r.service = 'transport' then
    select * into v from vehicles where id = p_vehicle;
    select * into old_v from vehicles where id = o.vehicle_id;
    wanted := coalesce(r.class, old_v.class);
    if v.id is null or v.driver_id <> auth.uid() or v.review <> 'approved'
       or v.license_expires < r.pickup_at::date then
      raise exception 'vehicle not allowed';
    end if;
    -- Upgrade erlaubt, Downgrade nicht: gegenüber Anfrage und bisherigem Fahrzeug.
    if class_rank(v.class) < class_rank(wanted)
       or class_rank(v.class) < class_rank(old_v.class) then
      raise exception 'downgrade not allowed';
    end if;
    select * into ch from chauffeurs where id = p_chauffeur;
    if ch.id is null or ch.provider_id <> auth.uid() or ch.review <> 'approved'
       or ch.license_expires < r.pickup_at::date
       or grade_level(ch.license_grade) < required_level(v.class) then
      raise exception 'chauffeur not allowed for this vehicle';
    end if;
  end if;

  insert into offer_changes (request_id, offer_id, old_vehicle_id, new_vehicle_id,
      old_chauffeur_id, new_chauffeur_id, reason, changed_by)
    values (p_request, o.id, o.vehicle_id, p_vehicle, o.chauffeur_id,
      p_chauffeur, trim(p_reason), auth.uid());
  update offers set vehicle_id = p_vehicle, chauffeur_id = p_chauffeur
   where id = o.id;

  begin
    perform push_send(array[r.customer_id], 'تغيير في الرحلة',
      'تم تغيير السيارة أو السائق لرحلة ' || r.from_place || ' إلى ' || r.to_place);
  exception when others then null;  -- Nachricht ist kein Grund zum Abbruch
  end;
end $$;
revoke execute on function change_offer(uuid, uuid, uuid, text) from public, anon;
grant execute on function change_offer(uuid, uuid, uuid, text) to authenticated;

-- 3. Kontakt einer gebuchten Fahrt.
--    Agentur: wer fährt (Name, Telefon), Fahrzeug, Kennzeichen, Anbieter.
--    Anbieter: Name und Telefon der Agentur.
--    Vor bestätigter Zahlung: nur paid = false, keine Daten.
create function trip_contact(p_request uuid) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  r requests; o offers; pay payments; ch chauffeurs; v vehicles;
  prov profiles; cust profiles; chg jsonb;
begin
  select * into r from requests where id = p_request;
  select * into o from offers where request_id = p_request and status = 'accepted';
  if r.id is null or o.id is null then return null; end if;
  if auth.uid() is distinct from r.customer_id
     and auth.uid() is distinct from o.driver_id
     and my_role() is distinct from 'admin' then
    return null;
  end if;
  -- Letzter Tausch von Fahrzeug oder Fahrer (für beide Seiten sichtbar).
  select jsonb_build_object('reason', reason, 'at', changed_at) into chg
    from offer_changes where request_id = p_request
   order by changed_at desc limit 1;
  select * into pay from payments where request_id = p_request;
  if pay.status is distinct from 'confirmed' then
    return jsonb_build_object('paid', false, 'last_change', chg);
  end if;

  if auth.uid() = o.driver_id then
    select * into cust from profiles where id = r.customer_id;
    return jsonb_build_object(
      'paid', true,
      'customer_name', cust.name,
      'customer_phone', cust.phone,
      'last_change', chg);
  end if;

  select * into ch from chauffeurs where id = o.chauffeur_id;
  select * into v from vehicles where id = o.vehicle_id;
  select * into prov from profiles where id = o.driver_id;
  return jsonb_build_object(
    'paid', true,
    'chauffeur_name', coalesce(ch.name, prov.name),
    'chauffeur_phone', coalesce(ch.phone, prov.phone),
    'provider_name', coalesce(nullif(prov.company_name, ''), prov.name),
    'provider_phone', prov.phone,
    'vehicle_model', v.model,
    'vehicle_year', v.year,
    'plate', v.plate,
    'last_change', chg);
end $$;
revoke execute on function trip_contact(uuid) from public, anon;
grant execute on function trip_contact(uuid) to authenticated;

-- 4. Fahrzeugangaben bei der Registrierung (Sherif, 21.12.2026).
--    Pflicht in der App: Klasse, Modell, Baujahr, Farbe, Kennzeichen,
--    Halter laut Lizenz, Ablaufdatum, Lizenzfoto.
--    Freiwillig: Sitzplätze laut Lizenz, Fahrgestellnummer.
--    Alte Fahrzeuge behalten leere Felder, deshalb hier ohne not null.
alter table vehicles
  add column if not exists color text,
  add column if not exists owner_name text,
  add column if not exists seats int check (seats between 1 and 80),
  add column if not exists chassis_no text;
-- Ein Fahrgestell nur einmal in der App.
create unique index if not exists vehicles_chassis_unique
  on vehicles (upper(chassis_no)) where chassis_no is not null and chassis_no <> '';

-- 5. Fotos des Fahrzeugs (Sherif, 21.12.2026): Agenturen sehen Zustand und
--    Sauberkeit. Reihenfolge laut Anleitung in der App:
--    1 vorne schräg, 2 hinten schräg, 3 vorne innen, 4 Fahrgastraum,
--    5 Gepäckraum (freiwillig). Pfade im Speicher „vehicle-photos“:
--    <anbieter-id>/<fahrzeug-id>-<nr>-<zeit>.jpg
alter table vehicles add column if not exists photos text[] not null default '{}';

insert into storage.buckets (id, name, public, file_size_limit)
values ('vehicle-photos', 'vehicle-photos', false, 5242880)
on conflict (id) do nothing;

create policy "Fahrzeugfoto hochladen" on storage.objects for insert to authenticated
  with check (bucket_id = 'vehicle-photos'
              and (storage.foldername(name))[1] = auth.uid()::text);
-- Lesen: alle Angemeldeten (Agenturen vergleichen Angebote).
create policy "Fahrzeugfoto lesen" on storage.objects for select to authenticated
  using (bucket_id = 'vehicle-photos');
