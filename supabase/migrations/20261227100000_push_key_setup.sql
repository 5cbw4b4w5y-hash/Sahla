-- Einmalige Übergabe des Firebase-Schlüssels an den Vault (nur
-- Service-Rolle, nur wenn noch keiner da ist).
create function set_fcm_service_account(p_json text) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from vault.secrets where name = 'fcm_service_account') then
    return false;
  end if;
  perform vault.create_secret(p_json, 'fcm_service_account');
  return true;
end $$;
revoke execute on function set_fcm_service_account(text) from public, anon, authenticated;
grant execute on function set_fcm_service_account(text) to service_role;
