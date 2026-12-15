-- Push-Benachrichtigungen (Firebase) und „Konto löschen“.
--
-- Ablauf Push: Trigger schreiben eine Zeile in push_queue und rufen die
-- Edge Function „push“ mit deren id auf (pg_net). Die Funktion liest die
-- Zeile mit dem Service-Schlüssel, schickt an alle Geräte der Empfänger
-- und markiert sie als gesendet. Der Firebase-Schlüssel liegt im Vault
-- unter dem Namen 'fcm_service_account'.

create extension if not exists pg_net;

create table push_tokens (
  token text primary key,
  user_id uuid not null references profiles on delete cascade,
  updated_at timestamptz not null default now()
);
alter table push_tokens enable row level security;
create policy "eigenes Gerät" on push_tokens for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update, delete on push_tokens to authenticated;

create table push_queue (
  id uuid primary key default gen_random_uuid(),
  user_ids uuid[] not null,
  title text not null,
  body text not null,
  sent_at timestamptz,
  created_at timestamptz not null default now()
);
alter table push_queue enable row level security;  -- nur Service-Schlüssel

create function push_send(p_users uuid[], p_title text, p_body text)
returns void language plpgsql security definer set search_path = public as $$
declare qid uuid;
begin
  if p_users is null or cardinality(p_users) = 0 then return; end if;
  insert into push_queue (user_ids, title, body)
  values (p_users, p_title, p_body) returning id into qid;
  perform net.http_post(
    url := 'https://cxbkxskzzoqqeaqhfkpl.supabase.co/functions/v1/push',
    body := jsonb_build_object('id', qid),
    headers := '{"Content-Type": "application/json"}'::jsonb
  );
exception when others then
  null;  -- Push darf nie eine Buchung verhindern
end $$;
revoke execute on function push_send(uuid[], text, text) from public, anon, authenticated;

create function push_admins() returns uuid[]
language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(id), '{}') from profiles where role = 'admin'
$$;
revoke execute on function push_admins() from public, anon, authenticated;

-- Schlüssel für die Edge Function (nur Service-Rolle).
create function fcm_service_account() returns text
language sql stable security definer set search_path = public, vault as $$
  select decrypted_secret from vault.decrypted_secrets
   where name = 'fcm_service_account' limit 1
$$;
revoke execute on function fcm_service_account() from public, anon, authenticated;
grant execute on function fcm_service_account() to service_role;

-- Neue Anfrage: Fahrer mit passender, gültiger Klasse.
create function push_on_request() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform push_send(
    (select coalesce(array_agg(distinct v.driver_id), '{}') from vehicles v
      where v.class = new.class and vehicle_can_work(v)),
    'طلب جديد', new.from_place || ' إلى ' || new.to_place);
  return new;
end $$;
create trigger push_request after insert on requests
  for each row execute function push_on_request();

-- Neues Angebot: Agentur. Angebot angenommen: Fahrer.
create function push_on_offer() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    perform push_send(
      array[(select customer_id from requests where id = new.request_id)],
      'عرض جديد', 'وصل عرض جديد على طلبك');
  elsif new.status = 'accepted' and old.status <> 'accepted' then
    perform push_send(array[new.driver_id], 'تم قبول عرضك',
      'تم حجز الرحلة. أرسل رابط الرحلة للسائق.');
  end if;
  return new;
end $$;
create trigger push_offer after insert or update of status on offers
  for each row execute function push_on_offer();

-- Zahlung gemeldet, Problem gemeldet: Verwaltung. Ausgezahlt: Fahrer.
create function push_on_payment() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'reported' and old.status <> 'reported' then
    perform push_send(push_admins(), 'دفع جديد', 'شركة أبلغت عن دفع مبلغ');
  end if;
  if new.issue is not null and old.issue is null then
    perform push_send(push_admins(), 'مشكلة في رحلة', new.issue);
  end if;
  if new.paid_out_at is not null and old.paid_out_at is null then
    perform push_send(array[new.driver_id], 'تم التحويل',
      'تم تحويل مستحقاتك عن الرحلة');
  end if;
  return new;
end $$;
create trigger push_payment after update on payments
  for each row execute function push_on_payment();

-- Fahrzeug oder Fahrer zur Prüfung: Verwaltung. Ergebnis: Anbieter.
create function push_on_review() returns trigger
language plpgsql security definer set search_path = public as $$
declare owner uuid; what text;
begin
  if tg_table_name = 'vehicles' then
    owner := new.driver_id; what := 'السيارة';
  else
    owner := new.provider_id; what := 'السائق';
  end if;
  if new.review = 'pending'
     and (tg_op = 'INSERT' or old.review is distinct from 'pending') then
    perform push_send(push_admins(), 'مراجعة جديدة', what || ' تحتاج مراجعة');
  elsif tg_op = 'UPDATE' and new.review is distinct from old.review then
    if new.review = 'approved' then
      perform push_send(array[owner], 'تمت الموافقة', 'تمت الموافقة على ' || what);
    elsif new.review = 'rejected' then
      perform push_send(array[owner], 'مرفوض',
        'لم تتم الموافقة على ' || what || coalesce(': ' || new.reject_reason, ''));
    end if;
  end if;
  return new;
end $$;
create trigger push_vehicle after insert or update of review on vehicles
  for each row execute function push_on_review();
create trigger push_chauffeur after insert or update of review on chauffeurs
  for each row execute function push_on_review();

-- Konto löschen (Pflicht im Play Store). Nicht möglich, solange eine
-- gebuchte Fahrt bevorsteht oder Geld noch nicht abgeschlossen ist.
create policy "Lizenzfoto löschen" on storage.objects for delete to authenticated
  using (bucket_id = 'licenses'
         and (storage.foldername(name))[1] = auth.uid()::text);

create function delete_my_account(p_check_only boolean default false) returns text
language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'not signed in'; end if;
  if exists (
    select 1 from requests r
     where r.status = 'booked' and r.pickup_at > now()
       and (r.customer_id = me or exists (
         select 1 from offers o where o.request_id = r.id
            and o.driver_id = me and o.status = 'accepted'))) then
    return 'trips';
  end if;
  if exists (
    select 1 from payments
     where (customer_id = me or driver_id = me)
       and status <> 'due' and paid_out_at is null) then
    return 'payments';
  end if;
  if p_check_only then return 'ok'; end if;
  delete from profiles where id = me;  -- löscht alles Abhängige mit
  begin
    delete from auth.users where id = me;
  exception when others then
    null;  -- ohne Profil bleibt nur eine leere anonyme Anmeldung
  end;
  return 'ok';
end $$;
revoke execute on function delete_my_account(boolean) from public, anon;
grant execute on function delete_my_account(boolean) to authenticated;
