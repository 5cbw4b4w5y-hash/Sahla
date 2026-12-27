-- Push: der Edge Function „push“ fehlten die Rechte auf ihre Tabellen, und
-- ein Gerät ließ sich nicht auf ein anderes Konto umschreiben (RLS).

grant select, update on push_queue to service_role;
grant select, delete on push_tokens to service_role;

-- Dieses Gerät gehört ab jetzt dem angemeldeten Nutzer, auch wenn vorher
-- jemand anderes darauf angemeldet war.
create function register_push_token(p_token text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if p_token is null or length(p_token) not between 20 and 4096 then
    raise exception 'bad token';
  end if;
  insert into push_tokens (token, user_id) values (p_token, auth.uid())
  on conflict (token) do update
    set user_id = excluded.user_id, updated_at = now();
end $$;
revoke execute on function register_push_token(text) from public, anon;
grant execute on function register_push_token(text) to authenticated;
