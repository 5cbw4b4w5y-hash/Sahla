-- Fahrer (Personen) mit Führerschein. Ein Anbieter legt sie einmal an und
-- kann selbst fahren (is_self). Pro Angebot wird gewählt, wer fährt.
-- Stufen: private < third < second < first (Berufsführerschein).

create table chauffeurs (
  id uuid primary key default gen_random_uuid(),
  provider_id uuid not null references profiles on delete cascade,
  name text not null,
  phone text not null,
  is_self boolean not null default false,
  license_grade text not null
    check (license_grade in ('private', 'third', 'second', 'first')),
  license_expires date not null,
  license_photo text,
  review review_status not null default 'pending',
  reject_reason text,
  created_at timestamptz not null default now()
);

alter table chauffeurs enable row level security;
create policy "Fahrer lesen" on chauffeurs for select
  using (provider_id = auth.uid() or my_role() = 'admin');
create policy "Fahrer anlegen" on chauffeurs for insert
  with check (provider_id = auth.uid() and review = 'pending');
create policy "Fahrer ändern" on chauffeurs for update
  using (provider_id = auth.uid() or my_role() = 'admin');
grant select, insert, update on chauffeurs to authenticated;

-- Anbieter dürfen nicht selbst freigeben; neuer Führerschein = neue Prüfung.
create function on_chauffeur_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (select role from profiles where id = auth.uid()) is distinct from 'admin' then
    new.provider_id := old.provider_id;
    if new.license_expires is distinct from old.license_expires
       or new.license_photo is distinct from old.license_photo
       or new.license_grade is distinct from old.license_grade then
      new.review := 'pending';
      new.reject_reason := null;
    else
      new.review := old.review;
      new.reject_reason := old.reject_reason;
    end if;
  end if;
  return new;
end $$;
create trigger chauffeurs_license_change before update on chauffeurs
  for each row execute function on_chauffeur_update();
revoke execute on function on_chauffeur_update() from public, anon, authenticated;

-- Mindeststufe je Fahrzeugklasse.
create function grade_level(g text) returns int
language sql immutable as $$
  select case g when 'first' then 3 when 'second' then 2 when 'third' then 1 else 0 end
$$;
create function required_level(c vehicle_class) returns int
language sql immutable as $$
  select case c when 'bus' then 3 when 'minibus' then 2 else 1 end
$$;

-- Angebot: wer fährt. Nur eigener, geprüfter Fahrer mit gültigem,
-- passendem Führerschein.
alter table offers add column chauffeur_id uuid references chauffeurs;

create function check_offer_chauffeur() returns trigger
language plpgsql security definer set search_path = public as $$
declare ch chauffeurs; cls vehicle_class;
begin
  select * into ch from chauffeurs where id = new.chauffeur_id;
  select class into cls from vehicles where id = new.vehicle_id;
  if ch.id is null or ch.provider_id <> new.driver_id or ch.review <> 'approved'
     or ch.license_expires < current_date
     or grade_level(ch.license_grade) < required_level(cls) then
    raise exception 'chauffeur not allowed for this vehicle';
  end if;
  return new;
end $$;
create trigger offers_check_chauffeur before insert on offers
  for each row execute function check_offer_chauffeur();
revoke execute on function check_offer_chauffeur() from public, anon, authenticated;

alter publication supabase_realtime add table chauffeurs;
