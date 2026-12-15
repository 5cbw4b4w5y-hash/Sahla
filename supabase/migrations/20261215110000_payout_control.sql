-- Kontrolle vor der Auszahlung (Sherif, 15.12.2026):
-- Der tatsächliche Fahrer tippt über seinen Link Start und Ende, der Weg
-- wird gespeichert. 24 Stunden nach dem Ende ist die Auszahlung frei,
-- außer die Agentur meldet ein Problem.

create table trip_points (
  id bigserial primary key,
  request_id uuid not null references requests on delete cascade,
  lat double precision not null,
  lng double precision not null,
  at timestamptz not null default now()
);
create index on trip_points (request_id, at);
alter table trip_points enable row level security;
create policy "Weg lesen" on trip_points for select
  using (is_my_request(request_id) or my_role() = 'admin');
grant select on trip_points to authenticated;

-- Jede Position zusätzlich als Punkt des Wegs speichern.
create or replace function track_update(p_token uuid, p_lat double precision,
                             p_lng double precision, p_end boolean default false)
returns void language plpgsql security definer set search_path = public as $$
declare rid uuid;
begin
  select request_id into rid from trip_tokens where token = p_token;
  if rid is null then raise exception 'unknown'; end if;
  update trip_tracking set
    started_at = coalesce(started_at, now()),
    ended_at = case when p_end then now() else null end,
    lat = coalesce(p_lat, lat), lng = coalesce(p_lng, lng),
    updated_at = now()
  where request_id = rid;
  if p_lat is not null and p_lng is not null then
    insert into trip_points (request_id, lat, lng) values (rid, p_lat, p_lng);
  end if;
end $$;

-- Problem melden: Agentur, solange nicht ausgezahlt.
alter table payments
  add column if not exists issue text,
  add column if not exists issue_at timestamptz;

create function report_issue(p_request uuid, p_text text) returns void
language plpgsql security definer set search_path = public as $$
begin
  update payments set issue = coalesce(nullif(trim(p_text), ''), 'مشكلة'),
         issue_at = now()
   where request_id = p_request and customer_id = auth.uid()
     and paid_out_at is null;
  if not found then raise exception 'not allowed'; end if;
end $$;
revoke execute on function report_issue(uuid, text) from public, anon;
grant execute on function report_issue(uuid, text) to authenticated;
