-- Etappe 3: Fotos der Fahrzeuglizenz im privaten Speicher „licenses“.
-- Pfad: <fahrer-id>/<fahrzeug-id>-<zeit>.jpg
insert into storage.buckets (id, name, public, file_size_limit)
values ('licenses', 'licenses', false, 5242880)
on conflict (id) do nothing;

create policy "Lizenzfoto hochladen" on storage.objects for insert to authenticated
  with check (bucket_id = 'licenses'
              and (storage.foldername(name))[1] = auth.uid()::text);

create policy "Lizenzfoto lesen" on storage.objects for select to authenticated
  using (bucket_id = 'licenses'
         and ((storage.foldername(name))[1] = auth.uid()::text
              or public.my_role() = 'admin'));
