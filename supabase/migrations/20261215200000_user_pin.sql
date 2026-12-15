-- Sicherheit (Sherif 15.12.2026: „Ja, beide“).
-- 1. Persönliche PIN (4 Ziffern) je Handynummer, bis der WhatsApp-Code
--    läuft. Wer sich mit einer Nummer anmeldet, die schon eine PIN hat,
--    muss sie eingeben. Nach 5 Fehlversuchen 15 Minuten Sperre.
--    PIN vergessen: Verwaltung löscht sie im SQL-Editor:
--      delete from user_pins where phone = '01xxxxxxxxx';
-- 2. Namen und Nummern anderer Nutzer nur für Geschäftspartner sichtbar.
-- Voraussetzung: datenbank-sicherheit-pin.sql ist ausgeführt.

create table user_pins (
  phone text primary key,
  pin_hash text not null,
  fails int not null default 0,
  locked_until timestamptz,
  updated_at timestamptz not null default now()
);
alter table user_pins enable row level security;  -- kein Zugriff von außen

create function has_pin(p_phone text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from user_pins where phone = p_phone)
$$;
revoke execute on function has_pin(text) from public, anon;
grant execute on function has_pin(text) to authenticated;

-- PIN prüfen; bei Erfolg gilt die Nummer für diese Anmeldung als bestätigt.
create function verify_pin(p_phone text, p_pin text) returns text
language plpgsql security definer set search_path = public, extensions as $$
declare u user_pins;
begin
  if auth.uid() is null then return 'wrong'; end if;
  select * into u from user_pins where phone = p_phone;
  if u.phone is null then return 'none'; end if;
  if u.locked_until is not null and u.locked_until > now() then
    return 'locked';
  end if;
  if crypt(p_pin, u.pin_hash) <> u.pin_hash then
    update user_pins set fails = fails + 1,
      locked_until = case when fails + 1 >= 5
                          then now() + interval '15 minutes' end
     where phone = p_phone;
    return 'wrong';
  end if;
  update user_pins set fails = 0, locked_until = null where phone = p_phone;
  insert into phone_verified (user_id, phone) values (auth.uid(), p_phone)
  on conflict (user_id, phone) do update set verified_at = now();
  return 'ok';
end $$;
revoke execute on function verify_pin(text, text) from public, anon;
grant execute on function verify_pin(text, text) to authenticated;

-- Eigene PIN setzen: erstmals frei, ändern nur nach bestätigter Nummer.
create function set_my_pin(p_pin text) returns boolean
language plpgsql security definer set search_path = public, extensions as $$
declare ph text;
begin
  if p_pin !~ '^[0-9]{4}$' then return false; end if;
  select phone into ph from profiles where id = auth.uid();
  if ph is null then return false; end if;
  if exists (select 1 from user_pins where phone = ph)
     and not exists (select 1 from phone_verified where user_id = auth.uid()
                      and phone = ph and verified_at > now() - interval '1 hour') then
    return false;
  end if;
  insert into user_pins (phone, pin_hash) values (ph, crypt(p_pin, gen_salt('bf')))
  on conflict (phone) do update set pin_hash = excluded.pin_hash, fails = 0,
    locked_until = null, updated_at = now();
  return true;
end $$;
revoke execute on function set_my_pin(text) from public, anon;
grant execute on function set_my_pin(text) to authenticated;

-- Nummer gilt als bestätigt: per Code/PIN in der letzten Stunde, oder
-- (ohne Code-Pflicht) wenn die Nummer noch keine PIN hat.
create or replace function phone_ok(p_phone text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from phone_verified
                  where user_id = auth.uid() and phone = p_phone
                    and verified_at > now() - interval '1 hour')
      or (not (select require_code from settings)
          and not exists (select 1 from user_pins where phone = p_phone))
$$;

-- Konto löschen entfernt auch die PIN.
create function on_profile_delete() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from profiles where phone = old.phone and id <> old.id)
     and current_setting('siyaha.claiming', true) is distinct from 'on' then
    delete from user_pins where phone = old.phone;
  end if;
  return old;
end $$;
create trigger profiles_delete_pin after delete on profiles
  for each row execute function on_profile_delete();

-- 2. Sichtbarkeit: eigenes Profil, Verwaltung, oder geschäftlich verbunden
--    (Angebot/Buchung zwischen beiden, oder offene Anfrage für Fahrer).
create function profile_visible(p uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p = auth.uid()
      or my_role() = 'admin'
      or exists (select 1 from offers o join requests r on r.id = o.request_id
                  where (o.driver_id = auth.uid() and r.customer_id = p)
                     or (r.customer_id = auth.uid() and o.driver_id = p))
      or (my_role() = 'driver' and exists (
            select 1 from requests r where r.customer_id = p and r.status = 'open'))
$$;
revoke execute on function profile_visible(uuid) from public, anon;
grant execute on function profile_visible(uuid) to authenticated;

drop policy "Profile lesen" on profiles;
create policy "Profile lesen" on profiles for select using (profile_visible(id));
