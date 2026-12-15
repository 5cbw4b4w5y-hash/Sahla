-- Grundlage für weitere Dienste (Sherif 15.12.2026), z. B. Reiseführer.
-- Jede Anfrage hat eine Dienstart. Fahrzeugklasse und Fahrzeug sind nur
-- beim Transport Pflicht. Anbieter haben eine Liste ihrer Dienste.
-- Bestehende Daten werden zu „transport“, für Nutzer ändert sich nichts.

create type service_kind as enum ('transport', 'guide');
grant usage on type service_kind to authenticated;

alter table requests add column service service_kind not null default 'transport';
alter table requests add column details jsonb not null default '{}';
alter table requests alter column class drop not null;
alter table requests add constraint requests_transport_class
  check (service <> 'transport' or class is not null);

alter table profiles add column services service_kind[] not null default '{transport}';

alter table offers alter column vehicle_id drop not null;

-- Angebot: beim Transport ein gültiges eigenes Fahrzeug der angefragten
-- Klasse, bei anderen Diensten kein Fahrzeug.
create or replace function on_offer_insert() returns trigger
language plpgsql security definer set search_path = public as $$
declare v vehicles; r requests; pct numeric;
begin
  select * into r from requests where id = new.request_id;
  if r.service = 'transport' then
    select * into v from vehicles where id = new.vehicle_id;
    if v.id is null or v.driver_id <> new.driver_id or not vehicle_can_work(v)
       or v.class <> r.class then
      raise exception 'vehicle not allowed';
    end if;
  elsif new.vehicle_id is not null then
    raise exception 'no vehicle for this service';
  end if;
  select commission_percent into pct from settings;
  new.commission_percent := pct;
  new.customer_price := round(new.driver_price * (100 + pct) / 100);
  new.status := 'pending';
  return new;
end $$;

-- Führerschein-Prüfung nur beim Transport.
create or replace function check_offer_chauffeur() returns trigger
language plpgsql security definer set search_path = public as $$
declare ch chauffeurs; cls vehicle_class;
begin
  if (select service from requests where id = new.request_id) <> 'transport' then
    return new;
  end if;
  select * into ch from chauffeurs where id = new.chauffeur_id;
  select class into cls from vehicles where id = new.vehicle_id;
  if ch.id is null or ch.provider_id <> new.driver_id or ch.review <> 'approved'
     or ch.license_expires < current_date
     or grade_level(ch.license_grade) < required_level(cls) then
    raise exception 'chauffeur not allowed for this vehicle';
  end if;
  return new;
end $$;

-- Push bei neuer Anfrage: Transport an passende Fahrzeuge, sonst an alle
-- Anbieter dieses Dienstes.
create or replace function push_on_request() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.service = 'transport' then
    perform push_send(
      (select coalesce(array_agg(distinct v.driver_id), '{}') from vehicles v
        where v.class = new.class and vehicle_can_work(v)),
      'طلب جديد', new.from_place || ' إلى ' || new.to_place);
  else
    perform push_send(
      (select coalesce(array_agg(id), '{}') from profiles
        where role = 'driver' and new.service = any (services)),
      'طلب جديد', new.from_place || ' إلى ' || new.to_place);
  end if;
  return new;
end $$;
