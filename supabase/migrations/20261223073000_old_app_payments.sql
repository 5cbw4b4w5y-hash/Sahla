-- Übergang für App-Versionen vor dem 21.12.2026, Ergänzung zu old_app_profiles.
-- Sie lesen mit jeder Zahlung auch profiles.phone des Anbieters. Seit der
-- Sperre der Spalte scheitert das (403), auch wenn es keine Zahlung gibt, und
-- die Seite العروض zeigt nur „حدث خطأ“.
--
-- /payments läuft deshalb auch unter own_profile: Die Abfrage geht durch,
-- fremde Profile (Name, Nummer) kommen leer zurück. Nur die Verwaltung zeigt
-- diese Namen an, und sie sieht weiter alle Zeilen.
--
-- Zurücknehmen zusammen mit old_app_profiles.
create or replace function public.before_request() returns void
language plpgsql set search_path = '' as $$
begin
  if current_setting('request.path', true) in ('/profiles', '/payments')
     and current_user = 'authenticated' then
    perform set_config('role', 'own_profile', true);
  end if;
end $$;
