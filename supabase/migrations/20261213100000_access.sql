-- Zugriffsrechte: neue Supabase-Projekte geben Tabellen nicht automatisch frei.
grant usage on schema public to authenticated;
grant select on public.settings, public.driver_ratings to authenticated;
grant select, insert, update on public.profiles, public.vehicles, public.requests to authenticated;
grant select, insert on public.offers, public.ratings to authenticated;
grant usage on type public.user_role, public.vehicle_class, public.review_status, public.request_status, public.offer_status to authenticated;

-- Hilfsfunktionen nur für angemeldete Nutzer, Trigger-Funktionen für niemanden direkt.
revoke execute on function public.accept_offer(uuid), public.i_offered_on(uuid), public.is_my_request(uuid), public.my_role(), public.vehicle_in_my_offers(uuid), public.on_offer_insert(), public.on_vehicle_update(), public.vehicle_can_work(public.vehicles) from public, anon;
revoke execute on function public.on_offer_insert(), public.on_vehicle_update() from authenticated;
grant execute on function public.accept_offer(uuid), public.i_offered_on(uuid), public.is_my_request(uuid), public.my_role(), public.vehicle_in_my_offers(uuid), public.vehicle_can_work(public.vehicles) to authenticated;
