-- Wieder anmelden nur mit der Handynummer (Testphase ohne SMS-Code).
-- Findet das letzte Konto mit dieser Nummer, übernimmt dessen Daten
-- (claim_profile) und gibt die Rolle zurück; null = Nummer unbekannt.
create function login_with_phone(p_phone text) returns user_role
language plpgsql security definer set search_path = public as $$
declare r user_role;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  select role into r from profiles
   where phone = p_phone order by created_at desc limit 1;
  if r is null then return null; end if;
  perform claim_profile(p_phone, r);
  return r;
end $$;

revoke execute on function login_with_phone(text) from public, anon;
grant execute on function login_with_phone(text) to authenticated;
