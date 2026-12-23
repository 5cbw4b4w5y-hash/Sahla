# Datensicherung

Jede Nacht um 01:30 UTC sichert `.github/workflows/backup.yml` die Schemas
`public`, `auth` und `storage` sowie alle Fotos (Lizenzen, Fahrzeuge)
verschlüsselt als Artefakt (30 Tage).

Öffnen, mit der Signaturdatei `siyaha-test.jks`:

```sh
key=$(sha256sum siyaha-test.jks | cut -d' ' -f1)
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass "pass:$key" \
  -in siyaha-JJJJ-MM-TT.sql.gz.enc | gunzip > sicherung.sql
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass "pass:$key" \
  -in siyaha-JJJJ-MM-TT.fotos.tar.enc | tar -x   # fotos/<Bucket>/<Pfad>
```

Ohne die Signaturdatei lässt sich keine Sicherung öffnen.

Vor dem Einspielen in ein leeres Postgres 17 müssen die Rollen `anon`,
`authenticated`, `service_role` und `own_profile` sowie das Schema `extensions`
angelegt sein, siehe den Schritt „Zur Probe wiederherstellen“ im Workflow.
