-- Datenbank für سياحة (Etappe 2). Wird mit dem Supabase-Konto eingespielt.
-- Regeln: Fahrer tragen Fahrzeuge ein, Verwaltung prüft; abgelaufene
-- Lizenz sperrt das Fahrzeug; Fahrer bieten mit eigenem Preis, die App
-- schlägt die Provision auf; Agentur wählt ein Angebot.

create type user_role as enum ('customer', 'driver', 'admin');
create type vehicle_class as enum ('limousine', 'familyVan', 'van16', 'minibus', 'bus');
create type review_status as enum ('pending', 'approved', 'rejected');
create type request_status as enum ('open', 'booked', 'cancelled');
create type offer_status as enum ('pending', 'accepted', 'rejected');

create table settings (
  id boolean primary key default true check (id),
  commission_percent numeric not null default 12,
  -- Handynummern, die sich als Verwaltung anmelden dürfen.
  -- Eintragen mit: update settings set admin_phones = '{01xxxxxxxxx}';
  admin_phones text[] not null default '{}'
);
insert into settings default values;

create table profiles (
  id uuid primary key references auth.users on delete cascade,
  role user_role not null,
  name text not null,
  phone text not null,
  company_name text,
  created_at timestamptz not null default now()
);

create table vehicles (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null references profiles on delete cascade,
  class vehicle_class not null,
  model text not null,
  plate text not null,
  year int not null check (year between 1990 and 2100),
  license_expires date not null,
  license_photo text,              -- Pfad im Speicher (Foto der Lizenz)
  review review_status not null default 'pending',
  reject_reason text,
  created_at timestamptz not null default now()
);

-- Fahrzeug darf arbeiten: freigegeben und Lizenz nicht abgelaufen.
create function vehicle_can_work(v vehicles) returns boolean
language sql stable set search_path = public as $$
  select v.review = 'approved' and v.license_expires >= current_date
$$;

-- Fahrer dürfen den Prüfstatus nicht selbst ändern.
-- Neue Lizenz: zurück in die Prüfung.
create function on_vehicle_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select role from profiles where id = auth.uid()) is distinct from 'admin' then
    new.driver_id := old.driver_id;
    if new.license_expires is distinct from old.license_expires
       or new.license_photo is distinct from old.license_photo then
      new.review := 'pending';
      new.reject_reason := null;
    else
      new.review := old.review;
      new.reject_reason := old.reject_reason;
    end if;
  end if;
  return new;
end $$;
create trigger vehicles_license_change before update on vehicles
  for each row execute function on_vehicle_update();

create table requests (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references profiles on delete cascade,
  city text not null,
  from_place text not null,
  to_place text not null,
  pickup_at timestamptz not null,
  passengers int not null check (passengers > 0),
  class vehicle_class not null,
  notes text not null default '',
  status request_status not null default 'open',
  created_at timestamptz not null default now()
);

create table offers (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references requests on delete cascade,
  driver_id uuid not null references profiles on delete cascade,
  vehicle_id uuid not null references vehicles on delete cascade,
  driver_price int not null check (driver_price > 0),
  commission_percent numeric not null,
  customer_price int not null,
  status offer_status not null default 'pending',
  created_at timestamptz not null default now(),
  unique (request_id, driver_id)
);

-- Provision beim Anlegen festschreiben; nur gültige Fahrzeuge.
create function on_offer_insert() returns trigger
language plpgsql security definer set search_path = public as $$
declare v vehicles; pct numeric;
begin
  select * into v from vehicles where id = new.vehicle_id;
  if v.driver_id <> new.driver_id or not vehicle_can_work(v) then
    raise exception 'vehicle not allowed';
  end if;
  select commission_percent into pct from settings;
  new.commission_percent := pct;
  new.customer_price := round(new.driver_price * (100 + pct) / 100);
  new.status := 'pending';
  return new;
end $$;
create trigger offers_insert before insert on offers
  for each row execute function on_offer_insert();

create table ratings (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null unique references requests on delete cascade,
  driver_id uuid not null references profiles on delete cascade,
  customer_id uuid not null references profiles on delete cascade,
  stars int not null check (stars between 1 and 5),
  comment text,
  created_at timestamptz not null default now()
);

create view driver_ratings with (security_invoker = true) as
  select driver_id, avg(stars)::numeric(3,2) as average, count(*) as count
  from ratings group by driver_id;

-- Angebot annehmen: eines angenommen, die anderen abgelehnt, Anfrage gebucht.
create function accept_offer(offer_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare o offers;
begin
  select * into o from offers where id = offer_id;
  if not exists (
    select 1 from requests
    where id = o.request_id and customer_id = auth.uid() and status = 'open'
  ) then
    raise exception 'not allowed';
  end if;
  update offers set status = case when id = offer_id then 'accepted'::offer_status
                                  else 'rejected'::offer_status end
    where request_id = o.request_id;
  update requests set status = 'booked' where id = o.request_id;
end $$;

-- Zugriffsregeln
-- Hilfsfunktionen umgehen die Regeln gezielt, damit sich die Regeln von
-- requests und offers nicht gegenseitig endlos aufrufen.
create function my_role() returns user_role
language sql stable security definer set search_path = public as $$
  select role from profiles where id = auth.uid()
$$;

create function is_my_request(rid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from requests where id = rid and customer_id = auth.uid())
$$;

create function i_offered_on(rid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from offers where request_id = rid and driver_id = auth.uid())
$$;

create function vehicle_in_my_offers(vid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from offers o join requests r on r.id = o.request_id
    where o.vehicle_id = vid and r.customer_id = auth.uid()
  )
$$;

alter table profiles enable row level security;
alter table vehicles enable row level security;
alter table requests enable row level security;
alter table offers enable row level security;
alter table ratings enable row level security;
alter table settings enable row level security;

create policy "settings lesen" on settings for select using (true);

create policy "Profile lesen" on profiles for select using (auth.uid() is not null);
create policy "eigenes Profil anlegen" on profiles for insert
  with check (id = auth.uid() and (role <> 'admin'
    or phone = any (select unnest(admin_phones) from settings)));
create policy "eigenes Profil ändern" on profiles for update
  using (id = auth.uid())
  with check (id = auth.uid() and (role <> 'admin'
    or phone = any (select unnest(admin_phones) from settings)));

create policy "Fahrzeuge lesen" on vehicles for select
  using (driver_id = auth.uid() or my_role() = 'admin'
         or vehicle_in_my_offers(id));
create policy "Fahrer: Fahrzeug anlegen" on vehicles for insert
  with check (driver_id = auth.uid() and review = 'pending');
create policy "Fahrzeug ändern" on vehicles for update
  using (driver_id = auth.uid() or my_role() = 'admin');

create policy "Anfragen lesen" on requests for select
  using (customer_id = auth.uid()
         or (my_role() = 'driver' and status = 'open')
         or i_offered_on(id)
         or my_role() = 'admin');
create policy "Agentur: Anfrage anlegen" on requests for insert
  with check (customer_id = auth.uid() and status = 'open');
create policy "Agentur: Anfrage ändern" on requests for update
  using (customer_id = auth.uid()) with check (customer_id = auth.uid());

create policy "Fahrer: Angebot senden" on offers for insert
  with check (driver_id = auth.uid() and my_role() = 'driver');
create policy "Angebote lesen" on offers for select
  using (driver_id = auth.uid() or is_my_request(request_id)
         or my_role() = 'admin');

create policy "Bewertungen lesen" on ratings for select using (true);
create policy "Agentur bewertet" on ratings for insert
  with check (customer_id = auth.uid() and is_my_request(request_id));
