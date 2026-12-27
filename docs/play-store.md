# Play Store: Stand der Vorbereitung

- Push-Benachrichtigungen: Datenbank und Edge Function `push` laufen (27.12.2026).
  Firebase im Cloud-Projekt siyaha-play, Dienstkonto `push-sender` im Vault
  (`fcm_service_account`). Zustellung auf einem echten Handy noch prüfen.
- Bestätigungscode per WhatsApp: App, Datenbank und Edge Function `otp` fertig,
  `settings.require_code` noch aus. Fehlt: Meta-Zugang im Vault
  (`whatsapp_config`), Edge Function deployen (verify_jwt aus), Vorlage `siyaha_code`.
- Datenschutz: `web/privacy.html`, Kontakt ahmed.abdo.marketing@gmail.com.
- Konto löschen: Konto-Menü oben in der App, Datenbankfunktion `delete_my_account`.
- Icon: Standort-Pin mit Pyramide (adaptiv, monochrom, Benachrichtigung, Web).
- Testprotokoll für den Antrag bei Google: Claude Doc „سياحة: Testprotokoll“.
- Sicherheit: Verwaltungs-PIN und persönliche PIN sind seit 18.12.2026 in der Datenbank.
- App Bundle für Google: Workflow `play.yml` (manuell), Datei im Release `play`.
