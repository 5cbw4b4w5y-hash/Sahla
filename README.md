# سياحة (Siyaha)

Buchungs-App für Touristentransport in Ägypten: Tour Operator stellen eine Anfrage
für Limousine, Mikrobus, Minibus oder großen Bus, Fahrer schicken Angebote mit
ihrem Preis, der Kunde wählt nach Fahrzeug und Bewertung. Start in Luxor, später Assuan, Hurghada, Kairo und Sharm El Sheikh.

Die App ist auf Arabisch (von rechts nach links) und startet nur für Android.

<img src="docs/screenshots/start.png" width="240"> <img src="docs/screenshots/kunde.png" width="240"> <img src="docs/screenshots/angebote.png" width="240">

## Stand

Etappe 2 von 5: Anfragen, Angebote, Fahrzeuge (Daten vorerst nur im Handy, mit Beispieldaten).

- Anmeldung mit Name und Handynummer (SMS-Code folgt mit Supabase)
- Reiseagentur: Anfrage stellen (Strecke, Termin, Personen, Fahrzeugklasse), Angebote mit Preis, Bewertung und Fahrzeug vergleichen, eines wählen
- Fahrer: Fahrzeug mit Lizenz-Ablaufdatum eintragen, passende Anfragen sehen, Angebot mit eigenem Preis senden (App schlägt 12 % Provision auf)
- Abgelaufene Lizenz sperrt das Fahrzeug, bis die neue Lizenz eingetragen und geprüft ist
- Verwaltung (langes Drücken auf das Logo): Fahrzeuge prüfen und freigeben oder ablehnen
- Datenbank-Aufbau für Supabase: `supabase/migrations/`
- Farben (Metallisches Cyan), alle an einer Stelle: `lib/theme/app_colors.dart`

## Die App auf dem Android-Handy ausprobieren (ohne etwas zu installieren)

Fester Download-Link für Tester, ohne GitHub-Konto (immer die neueste Version):
https://github.com/5cbw4b4w5y-hash/Sahla/releases/download/testversion/siyaha.apk

Oder über GitHub selbst:

GitHub baut die App bei jeder Änderung automatisch.

1. Auf GitHub im Repository oben auf **Actions** tippen.
2. Den obersten Lauf mit grünem Haken öffnen.
3. Ganz unten bei **Artifacts** auf `siyaha-android-apk` tippen. Es lädt eine ZIP-Datei.
4. ZIP auf dem Handy öffnen, `app-release.apk` antippen und installieren.
   Android fragt einmal, ob Installationen aus dieser Quelle erlaubt sind: zulassen.

## Die App im Browser ausprobieren (auch iPhone)

Web-Version: https://5cbw4b4w5y-hash.github.io/Sahla/

Einmalig nötig: auf GitHub unter **Settings > Pages** bei „Source“ **GitHub Actions** wählen.

## Aufbau des Codes

| Ordner | Inhalt |
| --- | --- |
| `lib/main.dart` | Startpunkt der App |
| `lib/app.dart` | Sprache Arabisch, Richtung rechts nach links, Aussehen |
| `lib/theme/` | Farben und Schriftgrößen |
| `lib/data/` | Städte und Fahrzeugarten |
| `lib/screens/` | Die Bildschirme |
| `lib/widgets/` | Kleine wiederverwendbare Bausteine |
| `test/` | Automatische Tests |
| `.github/workflows/android.yml` | Automatischer Bau der Android-App |

## Für Entwickler

Flutter 3.50.3 (stable).

```bash
flutter pub get
flutter analyze
flutter test
flutter run            # auf angeschlossenem Android-Handy
flutter build apk      # APK-Datei bauen
```

Paket-ID: `com.sahla.app` (vor der ersten Veröffentlichung im Play Store endgültig festlegen).

## Stand 15.12.2026

- Etappe 3: Bewertung, Live-Hinweise, Bezahlung per InstaPay, Lizenzfoto,
  Fahrer mit Führerschein, Live-Karte (Fahrer-Seite `web/fahrt.html`).
- Updates kommen über Shorebird ohne Neuinstallation, solange sich nichts
  an Android selbst ändert.
- Wer sich mit derselben Nummer neu anmeldet, behält seine Daten
  (Testphase ohne SMS-Code, `claim_profile`).
