-- Sicherheit (15.12.2026): Verwaltung nur mit PIN.
-- Vorher konnte jeder, der die Verwaltungsnummer kennt, sich mit ihr als
-- Verwaltung anmelden oder das Konto übernehmen. Die Nummer war zudem für
-- jeden angemeldeten Nutzer in settings lesbar.
--
-- Nach dem Ausführen einmal die PIN setzen (mindestens 6 Ziffern):
--   select set_admin_pin('DEINE-PIN');

create extension if not exists pgcrypto with schema extensions;

-- 1. Verwaltungsnummern nicht mehr lesbar.
revoke select on settings from authenticated, anon;
grant select (commission_percent, pay_instapay, pay_wallet, require_code)
  on settings to authenticated;

create function is_admin_phone(p_phone text) returns boolean
language sql stable security definer set search_path = public as $$
  select p_phone = any (select unnest(admin_phones) from settings)
$$;
revoke execute on function is_admin_phone(text) from public, anon;
grant execute on function is_admin_phone(text) to authenticated;

-- 2. PIN (nur als Hash) und freigeschaltete Anmeldungen.
create table admin_pin (
  id int primary key default 1 check (id = 1),
  pin_hash text not null
);
alter table admin_pin enable row level security;  -- kein Zugriff von außen

create table admin_unlocked (
  user_id uuid primary key,
  unlocked_at timestamptz not null default now()
);
alter table admin_unlocked enable row level security;

create table admin_pin_fails (at timestamptz not null default now());
alter table admin_pin_fails enable row level security;

-- Nur im SQL-Editor aufrufbar (nicht aus der App).
create function set_admin_pin(p_pin text) returns void
language plpgsql security definer set search_path = public, extensions as $$
begin
  if p_pin !~ '^[0-9]{6,}$' then raise exception 'PIN: mindestens 6 Ziffern'; end if;
  insert into admin_pin (id, pin_hash) values (1, crypt(p_pin, gen_salt('bf')))
  on conflict (id) do update set pin_hash = excluded.pin_hash;
  delete from admin_unlocked;
end $$;
revoke execute on function set_admin_pin(text) from public, anon, authenticated;

-- Höchstens 10 falsche Versuche pro Stunde insgesamt, dann Sperre.
create function admin_unlock(p_pin text) returns boolean
language plpgsql security definer set search_path = public, extensions as $$
declare h text;
begin
  if auth.uid() is null then return false; end if;
  if (select count(*) from admin_pin_fails where at > now() - interval '1 hour') >= 10 then
    return false;
  end if;
  select pin_hash into h from admin_pin where id = 1;
  if h is null or crypt(p_pin, h) <> h then
    insert into admin_pin_fails default values;
    return false;
  end if;
  insert into admin_unlocked (user_id) values (auth.uid())
  on conflict (user_id) do update set unlocked_at = now();
  return true;
end $$;
revoke execute on function admin_unlock(text) from public, anon;
grant execute on function admin_unlock(text) to authenticated;

create function admin_is_unlocked() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from admin_unlocked where user_id = auth.uid())
$$;
revoke execute on function admin_is_unlocked() from public, anon;
grant execute on function admin_is_unlocked() to authenticated;

-- 3. Verwaltungsrolle nur mit Nummer UND PIN.
drop policy "eigenes Profil anlegen" on profiles;
drop policy "eigenes Profil ändern" on profiles;
create policy "eigenes Profil anlegen" on profiles for insert
  with check (id = auth.uid() and (role <> 'admin'
    or (is_admin_phone(phone) and admin_is_unlocked())));
create policy "eigenes Profil ändern" on profiles for update
  using (id = auth.uid())
  with check (id = auth.uid() and (role <> 'admin'
    or (is_admin_phone(phone) and admin_is_unlocked())));

-- Übernahme eines Verwaltungskontos (claim_profile, login_with_phone)
-- ebenfalls nur mit PIN. Prüfung im Trigger, damit beide Wege gedeckt sind.
create function check_admin_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.role = 'admin'
     and (tg_op = 'INSERT' or old.role is distinct from 'admin'
          or old.id is distinct from new.id)
     and not exists (select 1 from admin_unlocked where user_id = new.id) then
    raise exception 'pin required';
  end if;
  return new;
end $$;
create trigger profiles_admin_check before insert or update on profiles
  for each row execute function check_admin_profile();

create or replace function login_with_phone(p_phone text) returns user_role
language plpgsql security definer set search_path = public as $$
declare r user_role;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if not phone_ok(p_phone) then raise exception 'code required'; end if;
  select role into r from profiles
   where phone = p_phone order by created_at desc limit 1;
  if r is null then return null; end if;
  if r = 'admin' and not admin_is_unlocked() then
    raise exception 'pin required';
  end if;
  perform claim_profile(p_phone, r);
  return r;
end $$;
