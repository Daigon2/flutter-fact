# P117: Konto und Funkloch

Stand 23.12.2026. Fünf Punkte aus dem Durchlauf P115: neue Bestätigungsmail, eigene Mailtexte, App-Start
ohne Netz, Sammeln ohne Netz und die Zurück-Taste.

## In Kürze

- Geht die Bestätigungsmail verloren, gibt es jetzt einen Knopf für eine neue. Er steht auf der
  Anmeldung unter „Bitte zuerst E-Mail bestätigen.“ und nach der Registrierung unter dem Hinweis auf
  die Mail. Danach ist er eine Minute gesperrt und zählt sichtbar herunter.
- Die beiden Mails, die FACT verschickt, haben eigene Texte in Deutsch und Englisch. **Im echten Projekt
  gelten sie erst, wenn Dairen sie dort einträgt.** Wo genau, steht unten.
- Ohne Netz zeigt die App die Zahlen vom letzten Mal, nicht mehr 0. Kennt das Handy noch keine, steht
  dort ein Strich.
- Die Karte am Fund verspricht ohne Netz keine 50 Coins mehr, sondern sagt, wie es ist.
- Auf Android führt die Zurück-Taste aus Reisebuch, Spielen und Profil erst zur Karte. Von dort geht es
  aus der App.

Alles ist am Emulator angesehen, bis auf eine Stelle: den Sammelknopf auf der Seite eines Fakts ohne
Netz. Von der Karte kommt man zu einem offenen Fakt dort nicht hin. Den Knopf prüfen nur die Tests.

## Was Dairen eintragen muss

Im Supabase-Projekt unter **Authentication, Emails, Templates**. Je Vorlage wird der Betreff übernommen
und der ganze Inhalt der Datei in das HTML-Feld kopiert.

| Vorlage im Dashboard | Betreff | Datei |
|---|---|---|
| Confirm signup | `FACT: E-Mail bestätigen / Confirm your email` | `supabase/templates/confirmation.html` |
| Reset password | `FACT: Neues Passwort / New password` | `supabase/templates/recovery.html` |

Verwendet wird nur die Variable `{{ .ConfirmationURL }}`. Sie muss so bleiben. Eine Vorlage mit
`{{ .TokenHash }}` oder `{{ .Token }}` passt nicht dazu, wie die App den Link einlöst.

Dazu gehören drei Einstellungen am selben Ort:

- **Site URL** unter URL Configuration: diese Seite öffnet sich nach dem Bestätigen. Sie steht schon auf
  Dairens Liste.
- **Redirect URLs**: `com.factguide.app://passwort-neu` muss eingetragen sein, sonst öffnet der Link für
  das neue Passwort nicht die App.
- **Absendername** unter SMTP Settings: im lokalen Test stand dort „Admin“. Sinnvoll ist „FACT“.

**`supabase config push` darf hier nicht laufen.** Der Befehl würde die Vorlagen zwar übertragen, dazu
aber die lokale Site URL und die lockeren lokalen Grenzen. `supabase db push` rührt die Vorlagen nicht an;
ein Probelauf gegen die lokale Datenbank meldet weiter „up to date“.

Eine Adresse ändern kann man in der App nicht. Deshalb gibt es dafür keine Vorlage.

## 1. Bestätigungsmail noch einmal senden (J112, E-331)

Die Sperre gilt je Adresse und läuft weiter, wenn man die Seite verlässt. Nach einem Neustart der App ist
sie weg, dann bremst der Server.

| Lage | Was die App sagt |
|---|---|
| gesendet | „Wenn dein Konto noch nicht bestätigt ist, kommt gleich eine neue Mail an …“ |
| Server bremst | „Gerade geht keine weitere Mail raus. Warte ein paar Minuten und versuch es dann noch einmal.“ |
| kein Netz | „Der Server hat nicht geantwortet. Hast du gerade Netz?“ Die Sperre beginnt dann nicht. |

Ob es ein Konto gibt, verrät die Antwort nicht. Der Server antwortet auf eine unbekannte und auf eine
schon bestätigte Adresse gleich, gemessen am lokalen Server. „Bitte zuerst E-Mail bestätigen.“ erscheint
nur mit dem richtigen Passwort. Mit einem falschen heißt es wie bisher, dass die Daten nicht stimmen.

Zwei Nebenwirkungen:

- Mit der neuen Mail ist der alte Link ungültig. Er führt dann auf die Site URL mit einer Fehlermeldung
  in der Adresse.
- Wer auf demselben Handy zuerst ein neues Passwort anfordert und danach eine Bestätigungsmail, kann den
  Link für das Passwort nicht mehr einlösen. Das Paket von Supabase hebt je Gerät nur einen Prüfwert auf.
  Beim Registrieren war das schon immer so.

## 2. Mailtexte (J111)

Beide Sprachen stehen in einer Mail, weil Supabase je Zweck nur eine Vorlage kennt. Es gibt keine Bilder,
keine fremden Schriften und keine Zählpixel. Die Farben stammen aus `lib/core/theme`, die Zeile unten aus
dem Impressum der App.

Mit echten lokalen Mails geprüft:

- Der Bestätigungslink öffnet das Konto, danach klappt die Anmeldung.
- Der Link für das Passwort öffnet auf dem Emulator die Seite „Neues Passwort“.
- Als reiner Text bleiben beide Mails lesbar.

`test/supabase/mail_templates_test.dart` hält Variablen, Impressum, Umlaute und das Fehlen fremder Inhalte
fest. Dass `config.toml` auf die richtigen Dateien zeigt, prüft er ebenfalls.

## 3. Start ohne Netz (E-330)

Gemerkt werden je Konto Coins, Erfahrungspunkte, Zahl der Medaillen, Zahl der Städte und der eigene Name.
Das läuft über denselben Speicher wie bisher, ohne neues Paket. Gespeichert wird nur, was der Server
geantwortet hat. `docs/architecture/offline-and-sync.md` sieht das für Profil und Fortschritt vor.

Beim Abmelden und beim Löschen des Kontos verschwinden die Werte. Am Emulator war nach dem Abmelden
keiner mehr da.

Der Reisepass sagt dazu, woran man ist: „Gerade nicht aktualisiert. Das ist der Stand vom letzten Mal.“
Ohne gemerkte Werte heißt es, dass die Zahlen nicht geladen werden konnten. Ein Vorleseprogramm liest
statt des Strichs „noch nicht bekannt“. Kommt das Netz zurück, holt die App die Zahlen von selbst neu.

Nicht gemerkt sind der Rahmen in der Farbe der besten Medaille, die gekaufte Kleidung und der Titel. Ohne
Netz sieht das Profil dort aus wie bei einem neuen Konto (J122). Dass die Fakten selbst fehlen, ist E-142.

## 4. Sammeln ohne Netz (J115, E-336)

Auf der Karte steht: „Ohne Netz kommt der Fund ins Reisebuch, Coins gibt es dafür nicht.“ Die „50 🪙“
und die fliegenden Münzen entfallen. Kommt das Netz zurück, wechselt die Karte nach spätestens zehn
Sekunden wieder auf den normalen Text.

Die Regel des Servers ist wirklich so. `record_offline_collection` trägt nur den Fund ein, und
`collect_fact` verlangt eine Messung, die höchstens 30 Sekunden alt ist. Nachgespielt: ein Fund mit Netz,
zwei ohne. Danach standen auf dem Server drei Funde und 50 Coins. Auch Erfahrungspunkte gibt es ohne Netz
nicht, davon sagt der Satz nichts (J119).

Ob der Server erreichbar ist, fragt die App ihn selbst: ein Verbindungsversuch alle zehn Sekunden, und
nur, solange ein Fund in Reichweite angezeigt wird und jemand angemeldet ist. Das kommt ohne neues Paket
aus. Es erkennt auch ein WLAN ohne Internet. In den ersten Sekunden nach dem Abriss kann die Karte noch
50 Coins versprechen. Dann sagt die Meldung nach dem Sammeln, warum es keine gab.

Gäste sehen den Satz nicht, sie bekommen ohnehin keine Coins.

## 5. Zurück-Taste (J116)

Offene Blätter, Seiten im Tab, die Stufen des Buchs und die Wahl des Startpunkts gehen vorher zu. Während
ein Konto gelöscht wird, tut die Taste nichts. Auf iOS ist alles wie vorher.

## Neue Funde

| Nr. | Schwere | Was | Stand |
|---|---|---|---|
| E-338 | gering | Grüne Meldungen auf Anmeldung und Registrierung waren zu blass (Kontrast 2,85 zu 1, nötig sind 4,5). | behoben |
| E-339 | gering | Nach dem Sammeln spricht die App von „Münzen“, überall sonst von „Coins“. | offen, J120 |
| E-340 | gering | Reisebuch ohne Netz: im Kopf „3 Geschichten“, am Regal darunter „0 Bände“. Darüber steht immerhin, dass nichts geladen werden konnte. | offen, hängt an E-142 |
| E-341 | gering | Bei der größten Schrift (200 %) bricht „Reisebuch“ in der Leiste unten zu „Reisebuc / h“ um. | offen |

E-342 bis E-344 sind nicht vergeben.

## Fragen an Janek

- **J119: Soll der Satz ohne Netz auch die Erfahrungspunkte nennen?** Empfehlung: nein. Er bleibt so
  kurz, dass man ihn im Gehen liest, und der Fund zählt im Reisebuch trotzdem.
- **J120: „Münzen“ oder „Coins“ in den Meldungen nach dem Sammeln?** Empfehlung: Coins, wie auf Karte,
  Profil und Kiosk.
- **J121: Welche Seite soll sich nach dem Bestätigen öffnen?** Empfehlung: eine kleine Seite auf
  fact-guide.com mit „Deine E-Mail ist bestätigt, melde dich jetzt in der App an“, deutsch und englisch.
  Sie sollte auch den abgelaufenen Link erklären. Dairen trägt ihre Adresse als Site URL ein.
- **J122: Auch Medaillenrahmen, Kleidung und Titel für unterwegs merken?** Empfehlung: ja, zusammen mit
  den Fakten ohne Netz (E-142). Einzeln lohnt es sich kaum.

## Am Emulator gesehen

Pixel 8, hell und dunkel, deutsch und englisch, Schrift bis 200 %:

- Registrierung und Anmeldung mit allen vier Zuständen des Knopfs, dazu der Passwort-Link
- Karte, Reisebuch, Profil und Kiosk ohne Netz, mit gemerkten Werten und ohne
- die Karte am Fund ohne Netz und wieder mit Netz
- Zurück aus Kiosk, Profil, Reisebuch und Spielen

Einmal meldete Android „FACT isn't responding“, beim ersten Start ohne Netz. Unmittelbar danach startete
das ganze Android-System neu, und auch System UI und Google-Dienste hingen auf diesem ausgelasteten
Rechner. Nach einem frischen Start des Emulators trat es in vier Starts ohne und mit Netz nicht wieder
auf. Eine Ursache in der App ist damit unwahrscheinlich, ausgeschlossen ist sie nicht.
