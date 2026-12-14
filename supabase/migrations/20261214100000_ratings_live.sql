-- Etappe 3: Bewertung per Funktion, Live-Hinweise.

-- Bewerten nur über rate_trip: Fahrer kommt aus dem angenommenen Angebot,
-- erst nach der Abholzeit, einmal je Fahrt.
alter policy "Agentur bewertet" on ratings with check (false);

create or replace function rate_trip(p_request uuid, p_stars int) returns void
language plpgsql security definer set search_path = public as $$
declare
  r requests;
  d uuid;
begin
  if p_stars not between 1 and 5 then
    raise exception 'stars must be 1..5';
  end if;
  select * into r from requests where id = p_request;
  if r.id is null or r.customer_id <> auth.uid() or r.status <> 'booked'
     or r.pickup_at > now() then
    raise exception 'trip cannot be rated';
  end if;
  select driver_id into d from offers
    where request_id = p_request and status = 'accepted';
  insert into ratings (request_id, driver_id, customer_id, stars)
    values (p_request, d, auth.uid(), p_stars);
end $$;

revoke execute on function rate_trip(uuid, int) from public, anon;
grant execute on function rate_trip(uuid, int) to authenticated;

-- Live-Hinweise in der App (Zugriffsregeln gelten auch hier).
alter publication supabase_realtime add table requests, offers, vehicles;
