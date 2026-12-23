-- Übergang für App-Versionen vor dem 21.12.2026 (z.B. Google Play 101).
-- Sie lesen beim Start alle Spalten des eigenen Profils (select=*). Seit der
-- Sperre von profiles.phone scheitert das, und die App öffnet nicht.
--
-- Direkte Aufrufe von /profiles laufen deshalb unter einer eigenen Rolle:
-- alle Spalten, aber nur die eigene Zeile (Verwaltung: alle). Alle anderen
-- Wege bleiben, wie sie sind: fremde Telefonnummern sind weiter gesperrt.
--
-- Seit 23.12. gilt das auch für /payments (20261223073000_old_app_payments.sql).
--
-- Rückgängig, wenn niemand mehr die alte Version nutzt:
--   alter role authenticator reset pgrst.db_pre_request;
--   notify pgrst, 'reload config';

do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'own_profile') then
    create role own_profile nologin inherit;
  end if;
end $$;
grant authenticated to own_profile;
grant own_profile to authenticator;
grant select on public.profiles to own_profile;

-- Einschränkend: gilt zusätzlich zu "Profile lesen" und nur für diese Rolle.
create policy "nur eigenes Profil" on public.profiles
  as restrictive for select to own_profile
  using (id = auth.uid() or public.my_role() = 'admin');

-- Läuft vor jeder Anfrage an die Datenbank-API.
create function public.before_request() returns void
language plpgsql set search_path = '' as $$
begin
  if current_setting('request.path', true) = '/profiles'
     and current_user = 'authenticated' then
    perform set_config('role', 'own_profile', true);
  end if;
end $$;
revoke execute on function public.before_request() from public;
grant execute on function public.before_request()
  to anon, authenticated, service_role;

alter role authenticator set pgrst.db_pre_request = 'public.before_request';
notify pgrst, 'reload config';
