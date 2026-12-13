-- Persönliche Daten der Fahrer getrennt von profiles, weil profiles
-- für alle Angemeldeten lesbar ist. Nur Fahrer selbst und Verwaltung.
create table driver_details (
  driver_id uuid primary key references profiles on delete cascade,
  national_id text not null check (national_id ~ '^[23][0-9]{13}$'),
  updated_at timestamptz not null default now()
);
alter table driver_details enable row level security;
create policy "eigene Daten" on driver_details for all
  using (driver_id = auth.uid()) with check (driver_id = auth.uid());
create policy "Verwaltung liest" on driver_details for select
  using (my_role() = 'admin');
grant select, insert, update on driver_details to authenticated;

comment on column profiles.company_name is 'Nur Fahrer: Firma, auf die die Lizenz läuft';
