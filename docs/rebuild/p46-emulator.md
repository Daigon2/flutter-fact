# P46 Erster Durchlauf am Android-Emulator

Stand 16.12.2026. Virtuelles Pixel 8 (AVD `Pixel_8`, Android 17, 1080 x 2400),
Debug-Build gegen eine lokale Supabase mit dem Seed aus dem Repo. Die echte
Datenbank war nicht beteiligt. Gefunden wurden 20 Fehler, E-109 bis E-128 in
`REBUILD_STATUS.md`, 17 davon sind behoben.

Zwei davon hätte kein Test gezeigt und jeder Nutzer bemerkt: „Weg zeigen“ beendete
die App (E-109), und wer die App mitten in einer Jagd schloss, konnte danach nie
wieder sammeln (E-119).

## 1. Was gelaufen ist

„Geprüft“ heißt: am Bildschirm gesehen und das Protokoll ohne Ausnahme. Wo eine
Datenbank-Zeile dazugehört, steht sie dabei.

| Schritt | Ergebnis |
|---|---|
| Erster Start, Splash, Startbildschirm | geprüft; Sprache folgt jetzt dem Gerät (E-123), Uhr lesbar (E-110) |
| Als Gast, Tutorial | geprüft; beim ersten Start 3 Schritte, aus dem Profil 4 (J37); Löcher treffen ihr Ziel (E-111, E-117) |
| Standort-Karte und Systemdialog | geprüft, erlauben und ablehnen; „Standort aus“ führt zurück zur Karte (E-113). Nach einer Ablehnung im Systemdialog geht es direkt in die Einstellungen |
| Karte, Ballons, Stadtname, Städte-Blatt, Stadt-Intro | geprüft; vor der ersten Ortung steht „München“ da |
| Level- und Münz-Blase | geprüft |
| Ballon antippen, „Weg zeigen“ | geprüft nach E-109: Linie erscheint. Es ist Luftlinie, den Fußweg bringt P41 |
| Hinlaufen von 60 auf 10 m | geprüft: automatisch gesammelt, Enthüllung, Akte mit „Vorlesen“ |
| Weggehen über 28 m und zurück (J9) | geprüft |
| Registrieren, Name, Heimatstadt, Mail bestätigen, anmelden | geprüft; `app.profiles` und `app.account_preferences` stimmen. Vor der Bestätigung: „Bitte zuerst E-Mail bestätigen.“ |
| Falsches Passwort, Anmelden ohne Netz | geprüft, je eine verständliche Meldung |
| Gast-Funde ins Konto | geprüft: als `offline_note`, ohne Münzen |
| Sammeln mit Konto | geprüft: `online_discovery`, 50 Münzen, 10 XP, 10 Punkte; die Karte zeigt 50. Ging erst, als die Uhr stimmte (E-120) |
| Reisebuch, Kapitel, Lesemodus | geprüft (E-116, E-118, E-121); Deckel schwer lesbar (E-128) |
| Rangliste, Spielerkarte, Sichtbarkeit | geprüft, Schalter wirkt in der Datenbank |
| Schnitzeljagd: Einstellen, Startpunkt, Pille, Hinweise, Pause, Abbruch | geprüft (E-114, E-115, E-119, E-122) |
| Englisch, große Schrift | geprüft auf den Hauptbildschirmen, kein Überlauf gemeldet (E-125) |
| Abmelden | geprüft; Sitzung auf dem Server weg, App auf dem Startbildschirm |
| Konto löschen ohne Netz | geprüft: „Dein Konto besteht noch“, in der Datenbank unverändert |
| Konto löschen | geprüft: vorher Treffer in 17 von 97 Tabellen (`auth`, `app`, `private`, `public`, `storage`), danach in keiner. Auch am Gerät ist nichts Kontobezogenes übrig |
| Zurück-Taste | geprüft: schließt Akte, Blätter und Anmeldung; auf einem Tab verlässt sie die App |
| Drehen | war erlaubt und unbrauchbar, jetzt Hochformat (E-124) |
| Kleiner Bildschirm (720 x 1280, 360 dp breit) | geprüft, kein Überlauf gemeldet. Die Standort-Karte liegt dort unter Level und Kompass, der Text bleibt frei |

## 2. Was nicht ging

- **Merken:** den Knopf gab es noch nicht, seit P09c ist er da. Für die Prüfung beim Löschen stand
  eine von Hand angelegte Zeile in `app.saved_facts`.
- **Jagd zu Ende spielen, Rätsel beantworten:** ging noch nicht, seit P21 geht es
  (`p21-raetsel.md`). Nach einem Neustart ist die Jagd weiter weg (E-65, P21b).
- **Passwort vergessen:** D5. **Datenschutzerklärung öffnen:** D6, das Wort schaltet
  bei der Registrierung nur das Kästchen um.
- **iPhone:** kein Mac. Das Hochformat dort prüft nur ein Test der Datei.
- **Anmelden mit Apple oder Google:** Knöpfe sind abgeschaltet.
- **München:** hat im Seed nur Entwürfe.

## 3. Aufgefallen, nicht geändert

- Der erste Versuch mit „Vorlesen“ blieb stumm, solange die deutsche Stimme auf dem
  Gerät noch nicht geladen war. Die App sagt nichts dazu.
- Das Bild im Stadt-Intro brauchte einmal etwa 20 Sekunden (Wikimedia, J20).
- Ein geschlossener Fakt bringt das Stadt-Intro zurück, das darunter noch offen war.
- „Testlaufc393“ wird beim Registrieren ohne Hinweis zu „testlaufc393“.
- „Starten“ in der Jagd-Einstellung berührt am Ende des Scrollens die Tab-Leiste.
- Der Startpunkt heißt auch auf Englisch „Altstadt / Marktplatz“.
- Die Schwierigkeit heißt beim Einstellen „Entdecker“ und in der Pause „mittel“.
- Blocksatz reißt im Lesemodus große Lücken, am stärksten in der ersten Zeile neben
  dem großen Anfangsbuchstaben.

## 4. Nur der Emulator

Nicht als Fehler gezählt: Die Uhr ging nach dem Aufwachen 50 Sekunden nach. Der
Speicher war fast voll, eine Neuinstallation ging nur nach vorherigem Entfernen.
`system_server` startete einmal neu, ohne Absturz unserer App.

## 5. Wiederholen

Nie mit `env.json`, die zeigt auf die echte Datenbank. Eigene Datei außerhalb des
Repos anlegen, mit denselben Schlüsseln wie `env.json`. Als Adresse kommt
`http://10.0.2.2:<API-Port>` hinein (so erreicht der Emulator den Rechner), als
Schlüssel der lokale aus `npx supabase@2.116.0 status`.

```bash
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
"$LOCALAPPDATA/Android/Sdk/emulator/emulator.exe" -avd Pixel_8 &
npx supabase@2.116.0 start          # braucht Auth, REST und Mailpit
npx supabase@2.116.0 db reset
/c/flutter-fresh/bin/flutter.bat build apk --debug \
  --target-platform android-x64 --dart-define-from-file=<lokale Datei>
"$ADB" install -r build/app/outputs/flutter-apk/app-debug.apk
"$ADB" shell "cmd alarm set-time $(date +%s)000"     # Uhr stellen, sonst E-120
"$ADB" emu geo fix 9.957118 51.535736                # 60 m südlich von Fakt 15
"$ADB" shell "svc wifi disable; svc data disable"    # ohne Netz, später enable
"$ADB" shell "wm size 720x1280; wm density 320"      # klein, später reset
```

Hinlaufen heißt: `geo fix` jede Sekunde mit einem guten Meter Abstand. Ein Sprung von
60 auf 10 m verwirft die App zu Recht als unglaubwürdig. Bestätigungsmails landen in
Mailpit, der Port steht in `supabase status`.

Für diesen Lauf lief eine eigene Kopie der lokalen Supabase mit anderen Ports und
eingeschalteter Mail-Bestätigung, damit nichts anderes gestört wurde. Die Ordner
`supabase/migrations` und `seed.sql` waren unverändert kopiert.

**Damit das überhaupt geht**, nimmt `supabase_config.dart` `http` an, aber nur im
Debug-Build und nur für `10.0.2.2`, `127.0.0.1` und `localhost`. In einem Release
gilt weiter ausschließlich `https`, ein Test hält das fest.

## 6. Was ein echtes Telefon braucht

Kompass und Mitdrehen der Karte, Vibration, echtes GPS in einer engen Straße (springt
es, sammelt es zu früh?), Akku und Wärme bei einer Stunde Laufen, Audio bei gesperrtem
Bildschirm, Ton über Kopfhörer, Lesbarkeit in der Sonne, Tempo auf einem günstigen
Gerät. Und alles auf dem iPhone.
