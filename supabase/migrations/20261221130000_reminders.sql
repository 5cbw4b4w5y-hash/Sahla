-- Erinnerungen per Push (Sherif 21.12.2026)
-- * Fahrt: einen Tag vorher und zwei Stunden vorher, an Agentur und Anbieter.
-- * 15 Minuten vor Abholung noch nicht gestartet: Erinnerung an den Anbieter.
-- * Gebuchte Fahrt liegt nach Ablauf von Lizenz oder Führerschein: Hinweis
--   an den Anbieter (einmal pro Ablaufdatum).
-- * Lizenz und Führerschein: 30 Tage, 7 Tage und 1 Tag vor Ablauf sowie am
--   Ablauftag, an den Anbieter. Die Verwaltung sieht dieselbe Liste im
--   Backoffice.
-- Läuft alle 15 Minuten über pg_cron. Jede Erinnerung geht nur einmal raus.

create extension if not exists pg_cron;

create table if not exists reminders_sent (
  ref uuid not null,
  kind text not null,
  sent_at timestamptz not null default now(),
  primary key (ref, kind)
);
alter table reminders_sent enable row level security;  -- kein Zugriff von außen

create or replace function send_reminders() returns int
language plpgsql security definer set search_path = public as $$
declare
  n int := 0;
  r record;
  t text;
  days int;
  title text;
  body text;
begin
  -- Fahrten
  for r in
    select q.id, q.customer_id, o.driver_id, q.from_place, q.to_place,
           q.pickup_at,
           to_char(q.pickup_at at time zone 'Africa/Cairo', 'HH24:MI') as hhmi,
           q.pickup_at - now() as left_
      from requests q
      join offers o on o.request_id = q.id and o.status = 'accepted'
     where q.status = 'booked'
       and q.pickup_at > now()
       and q.pickup_at <= now() + interval '24 hours'
  loop
    if r.left_ <= interval '2 hours' then
      t := 'trip-2h';
      title := 'موعد الرحلة قريب';
      body := 'الاستلام اليوم الساعة ' || r.hhmi || ' من ' || r.from_place || '.';
    else
      t := 'trip-1d';
      title := 'تذكير برحلة الغد';
      body := r.from_place || ' إلى ' || r.to_place || '، الاستلام الساعة '
              || r.hhmi || '.';
    end if;
    insert into reminders_sent (ref, kind) values (r.id, t)
      on conflict do nothing;
    if found then
      -- Wer die 2-Stunden-Erinnerung bekommt, braucht die vom Vortag nicht mehr.
      if t = 'trip-2h' then
        insert into reminders_sent (ref, kind) values (r.id, 'trip-1d')
          on conflict do nothing;
      end if;
      perform push_send(array[r.customer_id, r.driver_id], title, body);
      n := n + 1;
    end if;
  end loop;

  -- 15 Minuten vor Abholung noch nicht gestartet
  for r in
    select q.id, o.driver_id,
           to_char(q.pickup_at at time zone 'Africa/Cairo', 'HH24:MI') as hhmi,
           q.from_place
      from requests q
      join offers o on o.request_id = q.id and o.status = 'accepted'
      left join trip_tracking k on k.request_id = q.id
     where q.status = 'booked'
       and q.pickup_at > now() - interval '30 minutes'
       and q.pickup_at <= now() + interval '15 minutes'
       and k.started_at is null
  loop
    insert into reminders_sent (ref, kind) values (r.id, 'trip-start')
      on conflict do nothing;
    if found then
      perform push_send(array[r.driver_id], 'الرحلة لم تبدأ بعد',
        'الاستلام الساعة ' || r.hhmi || ' من ' || r.from_place
        || '. على السائق الضغط على بدء الرحلة في الرابط.');
      n := n + 1;
    end if;
  end loop;

  -- Gebuchte Fahrt nach Ablauf von Lizenz oder Führerschein
  for r in
    select q.id, o.driver_id, q.from_place,
           to_char(q.pickup_at at time zone 'Africa/Cairo', 'DD/MM') as day,
           v.license_expires as v_exp, c.license_expires as c_exp,
           (v.license_expires < (q.pickup_at at time zone 'Africa/Cairo')::date) as v_bad,
           (c.license_expires < (q.pickup_at at time zone 'Africa/Cairo')::date) as c_bad
      from requests q
      join offers o on o.request_id = q.id and o.status = 'accepted'
      left join vehicles v on v.id = o.vehicle_id
      left join chauffeurs c on c.id = o.chauffeur_id
     where q.status = 'booked' and q.pickup_at > now()
       and (v.license_expires < (q.pickup_at at time zone 'Africa/Cairo')::date
            or c.license_expires < (q.pickup_at at time zone 'Africa/Cairo')::date)
  loop
    t := 'exp-' || coalesce(r.v_exp::text, '') || '-' || coalesce(r.c_exp::text, '');
    insert into reminders_sent (ref, kind) values (r.id, t) on conflict do nothing;
    if found then
      perform push_send(array[r.driver_id],
        case when coalesce(r.v_bad, false) then 'ترخيص السيارة' else 'رخصة القيادة' end,
        'رحلة يوم ' || r.day || ' من ' || r.from_place || ' بعد انتهاء '
        || case when coalesce(r.v_bad, false) then 'ترخيص السيارة' else 'رخصة السائق' end
        || '. جدد قبل الرحلة أو غيّر السيارة أو السائق.');
      n := n + 1;
    end if;
  end loop;

  -- Fahrzeuglizenzen
  for r in
    select v.id, v.driver_id as owner, v.model || ' ' || v.plate as what,
           v.license_expires, v.license_expires - current_date as d
      from vehicles v
     where v.review = 'approved'
       and v.license_expires - current_date in (30, 7, 1, 0)
  loop
    t := 'lic-' || r.d || '-' || r.license_expires;
    days := r.d;
    title := 'ترخيص السيارة';
    body := case days
      when 0 then 'ترخيص ' || r.what || ' ينتهي اليوم. ارفع الترخيص الجديد حتى لا تتوقف السيارة.'
      when 1 then 'ترخيص ' || r.what || ' ينتهي غداً. ارفع الترخيص الجديد من التطبيق.'
      when 7 then 'ترخيص ' || r.what || ' ينتهي بعد أسبوع.'
      else 'ترخيص ' || r.what || ' ينتهي بعد شهر.'
    end;
    insert into reminders_sent (ref, kind) values (r.id, t) on conflict do nothing;
    if found then
      perform push_send(array[r.owner], title, body);
      n := n + 1;
    end if;
  end loop;

  -- Führerscheine
  for r in
    select c.id, c.provider_id as owner, c.name as what,
           c.license_expires, c.license_expires - current_date as d
      from chauffeurs c
     where c.review = 'approved'
       and c.license_expires - current_date in (30, 7, 1, 0)
  loop
    t := 'lic-' || r.d || '-' || r.license_expires;
    days := r.d;
    title := 'رخصة القيادة';
    body := case days
      when 0 then 'رخصة ' || r.what || ' تنتهي اليوم. ارفع الرخصة الجديدة من التطبيق.'
      when 1 then 'رخصة ' || r.what || ' تنتهي غداً. ارفع الرخصة الجديدة من التطبيق.'
      when 7 then 'رخصة ' || r.what || ' تنتهي بعد أسبوع.'
      else 'رخصة ' || r.what || ' تنتهي بعد شهر.'
    end;
    insert into reminders_sent (ref, kind) values (r.id, t) on conflict do nothing;
    if found then
      perform push_send(array[r.owner], title, body);
      n := n + 1;
    end if;
  end loop;

  return n;
end $$;
revoke execute on function send_reminders() from public, anon, authenticated;

select cron.unschedule('siyaha-reminders')
 where exists (select 1 from cron.job where jobname = 'siyaha-reminders');
select cron.schedule('siyaha-reminders', '*/15 * * * *', 'select public.send_reminders()');
