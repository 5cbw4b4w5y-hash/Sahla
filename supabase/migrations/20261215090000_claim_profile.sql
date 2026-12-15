-- Wieder anmelden mit derselben Handynummer: Testphase ohne SMS-Code.
-- Meldet sich jemand mit Nummer und Rolle an, die es schon gibt (z. B. nach
-- Abmelden oder neuem Handy), übernimmt das neue Konto alle Daten des alten.
-- Mit SMS/WhatsApp-Code vor dem echten Start ersetzen.

-- Trigger dürfen beim Übernehmen die Besitzer-Spalte ändern.
create or replace function on_vehicle_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('siyaha.claiming', true) = 'on' then return new; end if;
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

create or replace function on_chauffeur_update() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('siyaha.claiming', true) = 'on' then return new; end if;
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

create function claim_profile(p_phone text, p_role user_role) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  prev profiles;
  found_any boolean := false;
begin
  if me is null then raise exception 'not signed in'; end if;
  perform set_config('siyaha.claiming', 'on', true);
  for prev in select * from profiles
             where phone = p_phone and role = p_role and id <> me
             order by created_at loop
    found_any := true;
    insert into profiles (id, role, name, phone, company_name)
      values (me, prev.role, prev.name, prev.phone, prev.company_name)
      on conflict (id) do nothing;
    update vehicles set driver_id = me where driver_id = prev.id;
    update chauffeurs set provider_id = me where provider_id = prev.id;
    update requests set customer_id = me where customer_id = prev.id;
    update offers set driver_id = me where driver_id = prev.id;
    update payments set customer_id = me where customer_id = prev.id;
    update payments set driver_id = me where driver_id = prev.id;
    update ratings set customer_id = me where customer_id = prev.id;
    update ratings set driver_id = me where driver_id = prev.id;
    if exists (select 1 from driver_details where driver_id = me) then
      delete from driver_details where driver_id = prev.id;
    else
      update driver_details set driver_id = me where driver_id = prev.id;
    end if;
    delete from profiles where id = prev.id;
  end loop;
  perform set_config('siyaha.claiming', 'off', true);
  return found_any;
end $$;

revoke execute on function claim_profile(text, user_role) from public, anon;
grant execute on function claim_profile(text, user_role) to authenticated;
