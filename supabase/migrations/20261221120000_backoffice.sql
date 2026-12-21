-- Backoffice (21.12.2026)
-- 1. Verwaltung auf mehreren Geräten gleichzeitig (Handy und Web).
--    Jedes Gerät braucht die Verwaltungs-PIN, die Freigabe gilt 30 Tage.
-- 2. Nutzer sperren (nach Telefonnummer).
-- 3. Auswertungen für die Verwaltung: Übersicht, Anfragen, Nutzer,
--    ablaufende Lizenzen, Bewertungen und Probleme, Einstellungen.

-- 1. Freigabe läuft nach 30 Tagen ab ------------------------------------

create or replace function admin_is_unlocked() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from admin_unlocked
                  where user_id = auth.uid()
                    and unlocked_at > now() - interval '30 days')
$$;

-- Verwaltungsrolle zählt nur mit gültiger Freigabe.
create or replace function my_role() returns user_role
language sql stable security definer set search_path = public as $$
  select case
           when p.role = 'admin' and not exists (
             select 1 from admin_unlocked u
              where u.user_id = p.id
                and u.unlocked_at > now() - interval '30 days')
           then null
           else p.role
         end
    from profiles p where p.id = auth.uid()
$$;

-- Verwaltungskonto wird nicht mehr verschoben, sondern pro Gerät angelegt.
create or replace function claim_profile(p_phone text, p_role user_role)
returns boolean
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  prev profiles;
  found_any boolean := false;
begin
  if me is null then raise exception 'not signed in'; end if;
  if not phone_ok(p_phone) then raise exception 'code required'; end if;
  if p_role <> 'admin' and exists (select 1 from blocked_phones where phone = p_phone) then
    raise exception 'blocked';
  end if;
  if p_role = 'admin' then
    if not (is_admin_phone(p_phone) and admin_is_unlocked()) then
      raise exception 'pin required';
    end if;
    select * into prev from profiles
     where phone = p_phone and role = 'admin' and id <> me
     order by created_at desc limit 1;
    if prev.id is null then return false; end if;
    insert into profiles (id, role, name, phone)
      values (me, 'admin', prev.name, prev.phone)
      on conflict (id) do nothing;
    return true;
  end if;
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

-- 2. Sperren ------------------------------------------------------------

create table if not exists blocked_phones (
  phone text primary key,
  reason text,
  blocked_at timestamptz not null default now()
);
alter table blocked_phones enable row level security;  -- nur über Funktionen

create or replace function i_am_blocked() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from blocked_phones b
                   join profiles p on p.phone = b.phone
                  where p.id = auth.uid() and p.role <> 'admin')
$$;
revoke execute on function i_am_blocked() from public, anon;
grant execute on function i_am_blocked() to authenticated;

create or replace function stop_blocked() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_table_name = 'profiles' then
    if new.role <> 'admin'
       and exists (select 1 from blocked_phones where phone = new.phone) then
      raise exception 'blocked';
    end if;
  elsif i_am_blocked() then
    raise exception 'blocked';
  end if;
  return new;
end $$;

drop trigger if exists profiles_blocked on profiles;
create trigger profiles_blocked before insert on profiles
  for each row execute function stop_blocked();
drop trigger if exists requests_blocked on requests;
create trigger requests_blocked before insert on requests
  for each row execute function stop_blocked();
drop trigger if exists offers_blocked on offers;
create trigger offers_blocked before insert on offers
  for each row execute function stop_blocked();
drop trigger if exists vehicles_blocked on vehicles;
create trigger vehicles_blocked before insert on vehicles
  for each row execute function stop_blocked();
drop trigger if exists chauffeurs_blocked on chauffeurs;
create trigger chauffeurs_blocked before insert on chauffeurs
  for each row execute function stop_blocked();

-- 3. Verwaltung ---------------------------------------------------------

create or replace function require_admin() returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if my_role() is distinct from 'admin' then raise exception 'not admin'; end if;
end $$;
revoke execute on function require_admin() from public, anon;

-- Freigabe noch gültig? (App fragt sonst erneut nach der PIN.)
create or replace function admin_session_ok() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(my_role() = 'admin', false)
$$;
revoke execute on function admin_session_ok() from public, anon;
grant execute on function admin_session_ok() to authenticated;

create or replace function admin_overview() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform require_admin();
  return jsonb_build_object(
    'vehicles_pending', (select count(*) from vehicles where review = 'pending'),
    'chauffeurs_pending', (select count(*) from chauffeurs where review = 'pending'),
    'payments_reported', (select count(*) from payments where status = 'reported'),
    'payouts_open', (select count(*) from payments
                      where status = 'confirmed' and paid_out_at is null),
    'issues_open', (select count(*) from payments
                     where issue is not null and paid_out_at is null),
    'requests_open', (select count(*) from requests
                       where status = 'open' and pickup_at > now()),
    'trips_today', (select count(*) from requests
                     where status = 'booked'
                       and (pickup_at at time zone 'Africa/Cairo')::date
                         = (now() at time zone 'Africa/Cairo')::date),
    'trips_upcoming', (select count(*) from requests
                        where status = 'booked' and pickup_at > now()),
    'customers', (select count(*) from profiles where role = 'customer'),
    'drivers', (select count(*) from profiles where role = 'driver'),
    'blocked', (select count(*) from blocked_phones),
    'expiring', (select count(*) from vehicles
                  where review = 'approved'
                    and license_expires <= current_date + 30)
              + (select count(*) from chauffeurs
                  where review = 'approved'
                    and license_expires <= current_date + 30),
    'revenue_month', (select coalesce(sum(amount - driver_amount), 0) from payments
                       where status = 'confirmed'
                         and confirmed_at >= date_trunc('month', now())),
    'volume_month', (select coalesce(sum(amount), 0) from payments
                      where status = 'confirmed'
                        and confirmed_at >= date_trunc('month', now()))
  );
end $$;
revoke execute on function admin_overview() from public, anon;
grant execute on function admin_overview() to authenticated;

create or replace function admin_requests() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform require_admin();
  return coalesce((
    select jsonb_agg(x order by x->>'pickup_at' desc)
      from (
        select jsonb_build_object(
          'id', r.id,
          'city', r.city,
          'from', r.from_place,
          'to', r.to_place,
          'pickup_at', r.pickup_at,
          'passengers', r.passengers,
          'class', r.class,
          'service', r.service,
          'status', r.status,
          'created_at', r.created_at,
          'customer', c.name,
          'customer_phone', c.phone,
          'offers', (select count(*) from offers o where o.request_id = r.id),
          'driver', d.name,
          'driver_phone', d.phone,
          'customer_price', a.customer_price,
          'driver_price', a.driver_price,
          'payment', p.status,
          'paid_out', p.paid_out_at is not null,
          'issue', p.issue,
          'stars', (select stars from ratings t where t.request_id = r.id)
        ) x
          from requests r
          left join profiles c on c.id = r.customer_id
          left join offers a on a.request_id = r.id and a.status = 'accepted'
          left join profiles d on d.id = a.driver_id
          left join payments p on p.request_id = r.id
         order by r.pickup_at desc
         limit 500
      ) s
  ), '[]'::jsonb);
end $$;
revoke execute on function admin_requests() from public, anon;
grant execute on function admin_requests() to authenticated;

create or replace function admin_users() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform require_admin();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', p.id,
      'role', p.role,
      'name', p.name,
      'phone', p.phone,
      'company', p.company_name,
      'created_at', p.created_at,
      'blocked', b.phone is not null,
      'block_reason', b.reason,
      'requests', (select count(*) from requests r where r.customer_id = p.id),
      'vehicles', (select count(*) from vehicles v where v.driver_id = p.id),
      'trips', (select count(*) from offers o
                 where o.driver_id = p.id and o.status = 'accepted'),
      'rating', (select round(avg(stars)::numeric, 1) from ratings t
                  where t.driver_id = p.id),
      'ratings', (select count(*) from ratings t where t.driver_id = p.id)
    ) order by p.created_at desc)
      from profiles p
      left join blocked_phones b on b.phone = p.phone
     where p.role <> 'admin'
  ), '[]'::jsonb);
end $$;
revoke execute on function admin_users() from public, anon;
grant execute on function admin_users() to authenticated;

create or replace function admin_set_blocked(p_phone text, p_blocked boolean,
                                             p_reason text default null)
returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_admin();
  if p_blocked then
    if is_admin_phone(p_phone) then raise exception 'admin phone'; end if;
    insert into blocked_phones (phone, reason) values (p_phone, nullif(trim(p_reason), ''))
    on conflict (phone) do update set reason = excluded.reason, blocked_at = now();
  else
    delete from blocked_phones where phone = p_phone;
  end if;
end $$;
revoke execute on function admin_set_blocked(text, boolean, text) from public, anon;
grant execute on function admin_set_blocked(text, boolean, text) to authenticated;

-- Lizenzen und Führerscheine, die bald ablaufen oder abgelaufen sind.
create or replace function admin_expiring(p_days int default 30) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform require_admin();
  return coalesce((
    select jsonb_agg(x order by x->>'expires')
      from (
        select jsonb_build_object(
          'kind', 'vehicle', 'id', v.id,
          'title', v.model || ' ' || v.year || ' · ' || v.plate,
          'expires', v.license_expires,
          'owner', p.name, 'owner_phone', p.phone) x
          from vehicles v join profiles p on p.id = v.driver_id
         where v.review = 'approved'
           and v.license_expires <= current_date + p_days
        union all
        select jsonb_build_object(
          'kind', 'chauffeur', 'id', c.id,
          'title', c.name || ' · ' || c.phone,
          'expires', c.license_expires,
          'owner', p.name, 'owner_phone', p.phone)
          from chauffeurs c join profiles p on p.id = c.provider_id
         where c.review = 'approved'
           and c.license_expires <= current_date + p_days
      ) s
  ), '[]'::jsonb);
end $$;
revoke execute on function admin_expiring(int) from public, anon;
grant execute on function admin_expiring(int) to authenticated;

-- Bewertungen und gemeldete Probleme, neueste zuerst.
create or replace function admin_feedback() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform require_admin();
  return jsonb_build_object(
    'issues', coalesce((
      select jsonb_agg(jsonb_build_object(
        'request_id', p.request_id,
        'text', p.issue,
        'at', p.issue_at,
        'paid_out', p.paid_out_at is not null,
        'customer', c.name, 'customer_phone', c.phone,
        'driver', d.name, 'driver_phone', d.phone,
        'route', r.from_place || ' - ' || r.to_place,
        'pickup_at', r.pickup_at
      ) order by p.issue_at desc)
        from payments p
        join requests r on r.id = p.request_id
        left join profiles c on c.id = p.customer_id
        left join profiles d on d.id = p.driver_id
       where p.issue is not null), '[]'::jsonb),
    'ratings', coalesce((
      select jsonb_agg(jsonb_build_object(
        'request_id', t.request_id,
        'stars', t.stars,
        'comment', t.comment,
        'at', t.created_at,
        'customer', c.name,
        'driver', d.name, 'driver_phone', d.phone,
        'route', r.from_place || ' - ' || r.to_place
      ) order by t.created_at desc)
        from ratings t
        join requests r on r.id = t.request_id
        left join profiles c on c.id = t.customer_id
        left join profiles d on d.id = t.driver_id), '[]'::jsonb)
  );
end $$;
revoke execute on function admin_feedback() from public, anon;
grant execute on function admin_feedback() to authenticated;

-- Problem erledigt: Auszahlung wieder freigeben.
create or replace function admin_clear_issue(p_request uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_admin();
  update payments set issue = null, issue_at = null where request_id = p_request;
end $$;
revoke execute on function admin_clear_issue(uuid) from public, anon;
grant execute on function admin_clear_issue(uuid) to authenticated;

create or replace function admin_settings() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform require_admin();
  return (select jsonb_build_object(
    'commission_percent', s.commission_percent,
    'pay_instapay', s.pay_instapay,
    'pay_wallet', s.pay_wallet,
    'require_code', s.require_code,
    'admin_devices', (select count(*) from admin_unlocked
                       where unlocked_at > now() - interval '30 days'))
    from settings s);
end $$;
revoke execute on function admin_settings() from public, anon;
grant execute on function admin_settings() to authenticated;

create or replace function admin_save_settings(p_commission numeric,
                                               p_instapay text, p_wallet text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_admin();
  if p_commission < 0 or p_commission > 50 then raise exception 'commission'; end if;
  update settings set commission_percent = p_commission,
                      pay_instapay = nullif(trim(p_instapay), ''),
                      pay_wallet = nullif(trim(p_wallet), '');
end $$;
revoke execute on function admin_save_settings(numeric, text, text) from public, anon;
grant execute on function admin_save_settings(numeric, text, text) to authenticated;

-- Alle anderen Verwaltungsgeräte abmelden (z. B. Handy verloren).
create or replace function admin_lock_other_devices() returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  perform require_admin();
  delete from admin_unlocked where user_id <> auth.uid();
  get diagnostics n = row_count;
  return n;
end $$;
revoke execute on function admin_lock_other_devices() from public, anon;
grant execute on function admin_lock_other_devices() to authenticated;
