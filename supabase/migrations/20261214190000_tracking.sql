-- Live-Verfolgung einer gebuchten Fahrt.
-- Der Anbieter holt einen Link mit Geheimcode und schickt ihn per WhatsApp
-- an den Fahrer. Der Fahrer öffnet ihn im Browser (ohne Konto), tippt
-- „بدء الرحلة“; sein Standort wird nur während der Fahrt gesendet.
-- Die Agentur sieht die letzte Position.

-- Geheimcode getrennt, ohne Leserechte für Nutzer.
create table trip_tokens (
  request_id uuid primary key references requests on delete cascade,
  token uuid not null unique default gen_random_uuid()
);
alter table trip_tokens enable row level security;

create table trip_tracking (
  request_id uuid primary key references requests on delete cascade,
  started_at timestamptz,
  ended_at timestamptz,
  lat double precision,
  lng double precision,
  updated_at timestamptz
);

alter table trip_tracking enable row level security;
-- Agentur und Anbieter sehen die Position.
create policy "Position lesen" on trip_tracking for select
  using (is_my_request(request_id) or my_role() = 'admin'
         or exists (select 1 from offers o where o.request_id = trip_tracking.request_id
                    and o.driver_id = auth.uid() and o.status = 'accepted'));
grant select on trip_tracking to authenticated;

-- Anbieter: Link-Code für seine angenommene Fahrt.
create function tracking_link(p_request uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare t uuid;
begin
  if not exists (select 1 from offers where request_id = p_request
                 and driver_id = auth.uid() and status = 'accepted') then
    raise exception 'not allowed';
  end if;
  insert into trip_tokens (request_id) values (p_request)
    on conflict (request_id) do nothing;
  insert into trip_tracking (request_id) values (p_request)
    on conflict (request_id) do nothing;
  select token into t from trip_tokens where request_id = p_request;
  return t;
end $$;

-- Fahrer-Seite (ohne Konto, nur mit Code).
create function track_info(p_token uuid) returns json
language sql stable security definer set search_path = public as $$
  select json_build_object(
    'from', r.from_place, 'to', r.to_place, 'pickup_at', r.pickup_at,
    'started', t.started_at is not null, 'ended', t.ended_at is not null)
  from trip_tokens k join trip_tracking t on t.request_id = k.request_id
  join requests r on r.id = k.request_id
  where k.token = p_token
$$;

create function track_update(p_token uuid, p_lat double precision,
                             p_lng double precision, p_end boolean default false)
returns void language plpgsql security definer set search_path = public as $$
begin
  update trip_tracking set
    started_at = coalesce(started_at, now()),
    ended_at = case when p_end then now() else null end,
    lat = coalesce(p_lat, lat), lng = coalesce(p_lng, lng),
    updated_at = now()
  where request_id = (select request_id from trip_tokens where token = p_token);
  if not found then raise exception 'unknown'; end if;
end $$;

revoke execute on function tracking_link(uuid) from public, anon;
grant execute on function tracking_link(uuid) to authenticated;
grant execute on function track_info(uuid), track_update(uuid, double precision, double precision, boolean) to anon, authenticated;

alter publication supabase_realtime add table trip_tracking;
