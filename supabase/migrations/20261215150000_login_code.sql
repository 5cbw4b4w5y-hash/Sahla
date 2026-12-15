-- Bestätigungscode per WhatsApp beim Anmelden.
-- request_code legt einen 6-stelligen Code an und ruft die Edge Function
-- „otp“ auf, die ihn über die WhatsApp Cloud API (Vorlage siyaha_code)
-- verschickt. verify_code bestätigt die Nummer für die aktuelle Anmeldung.
-- Solange settings.require_code = false ist, läuft alles wie bisher.

alter table settings add column if not exists require_code boolean not null default false;

create table otp_codes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  phone text not null,
  code text not null,
  attempts int not null default 0,
  expires_at timestamptz not null default now() + interval '10 minutes',
  sent_at timestamptz,
  created_at timestamptz not null default now()
);
alter table otp_codes enable row level security;  -- nur Service-Schlüssel

create table phone_verified (
  user_id uuid not null,
  phone text not null,
  verified_at timestamptz not null default now(),
  primary key (user_id, phone)
);
alter table phone_verified enable row level security;

create function phone_ok(p_phone text) returns boolean
language sql stable security definer set search_path = public as $$
  select not (select require_code from settings)
      or exists (select 1 from phone_verified
                  where user_id = auth.uid() and phone = p_phone
                    and verified_at > now() - interval '1 hour')
$$;

-- Code anfordern: höchstens einer pro Minute und 5 pro Stunde je Nummer.
create function request_code(p_phone text) returns text
language plpgsql security definer set search_path = public as $$
declare qid uuid;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if p_phone !~ '^01[0125][0-9]{8}$' then return 'phone'; end if;
  if exists (select 1 from otp_codes where phone = p_phone
              and created_at > now() - interval '1 minute') then
    return 'wait';
  end if;
  if (select count(*) from otp_codes where phone = p_phone
       and created_at > now() - interval '1 hour') >= 5 then
    return 'limit';
  end if;
  insert into otp_codes (user_id, phone, code)
  values (auth.uid(), p_phone, lpad((floor(random() * 1000000))::int::text, 6, '0'))
  returning id into qid;
  perform net.http_post(
    url := 'https://cxbkxskzzoqqeaqhfkpl.supabase.co/functions/v1/otp',
    body := jsonb_build_object('id', qid),
    headers := '{"Content-Type": "application/json"}'::jsonb
  );
  return 'sent';
end $$;
revoke execute on function request_code(text) from public, anon;
grant execute on function request_code(text) to authenticated;

-- Code prüfen: 5 Versuche, 10 Minuten gültig.
create function verify_code(p_phone text, p_code text) returns boolean
language plpgsql security definer set search_path = public as $$
declare c otp_codes;
begin
  select * into c from otp_codes
   where phone = p_phone and user_id = auth.uid() and expires_at > now()
   order by created_at desc limit 1;
  if c.id is null or c.attempts >= 5 then return false; end if;
  if c.code <> trim(p_code) then
    update otp_codes set attempts = attempts + 1 where id = c.id;
    return false;
  end if;
  delete from otp_codes where phone = p_phone;
  insert into phone_verified (user_id, phone) values (auth.uid(), p_phone)
  on conflict (user_id, phone) do update set verified_at = now();
  return true;
end $$;
revoke execute on function verify_code(text, text) from public, anon;
grant execute on function verify_code(text, text) to authenticated;

-- WhatsApp-Zugang für die Edge Function (nur Service-Rolle).
create function whatsapp_config() returns jsonb
language sql stable security definer set search_path = public, vault as $$
  select decrypted_secret::jsonb from vault.decrypted_secrets
   where name = 'whatsapp_config' limit 1
$$;
revoke execute on function whatsapp_config() from public, anon, authenticated;
grant execute on function whatsapp_config() to service_role;

-- Ohne bestätigte Nummer: kein Profil mit dieser Nummer, keine Übernahme.
create function check_profile_phone() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if current_setting('siyaha.claiming', true) = 'on' then return new; end if;
  if (tg_op = 'INSERT' or new.phone is distinct from old.phone)
     and not phone_ok(new.phone) then
    raise exception 'code required';
  end if;
  return new;
end $$;
create trigger profiles_phone_check before insert or update of phone on profiles
  for each row execute function check_profile_phone();

create or replace function login_with_phone(p_phone text) returns user_role
language plpgsql security definer set search_path = public as $$
declare r user_role;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if not phone_ok(p_phone) then raise exception 'code required'; end if;
  select role into r from profiles
   where phone = p_phone order by created_at desc limit 1;
  if r is null then return null; end if;
  perform claim_profile(p_phone, r);
  return r;
end $$;

-- Übernahme alter Daten nur mit bestätigter Nummer.
create or replace function claim_profile(p_phone text, p_role user_role) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  prev profiles;
  found_any boolean := false;
begin
  if me is null then raise exception 'not signed in'; end if;
  if not phone_ok(p_phone) then raise exception 'code required'; end if;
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

-- Für die App: muss ein Code geschickt werden?
create function code_required() returns boolean
language sql stable security definer set search_path = public as $$
  select require_code from settings
$$;
grant execute on function code_required() to anon, authenticated;
