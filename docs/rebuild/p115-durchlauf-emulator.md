# P115: Die App einmal ganz durchgespielt

Stand 23.12.2026. P113 hatte die Datenschicht gegen einen echten Server geprüft. Jetzt lief die
ganze App: auf einem Android-Emulator (Pixel 8), mit echten Konten, gegen eine Supabase auf diesem
Rechner. Gespielt wurde wie von einem Menschen, mit rund 250 Bildschirmfotos.

## In Kürze

Der Weg eines neuen Nutzers funktioniert von vorn bis hinten: registrieren, Mail bestätigen,
sammeln, rätseln, einkaufen, eine eigene Geschichte schreiben und veröffentlichen. Kein Absturz,
keine Flutter-Ausnahme im Protokoll und kein abgeschnittenes Layout, auch nicht bei großer Schrift.

Fünf Fehler sind behoben. Der wichtigste hätte dich beim ersten echten Konto getroffen: nach
„Jetzt registrieren“ stand die Antwort oberhalb des sichtbaren Bereichs. Weder „Wir haben dir eine
E-Mail geschickt“ noch ein Fehler war zu sehen, es wirkte, als täte der Knopf nichts.

Vor dem ersten echten Konto solltest du drei Dinge wissen:

- Die Mails kommen auf Englisch, solange niemand im Supabase-Projekt eigene Vorlagen einträgt (J111).
- Der Link in der Bestätigungsmail öffnet die Seite, die im Projekt als „Site URL“ steht. Lokal war
  das eine Adresse, hinter der nichts läuft. Bestätigt ist das Konto trotzdem. Der Punkt steht schon
  auf Dairens Liste.
- Geht die Mail verloren, gibt es in der App keinen Knopf für eine neue (J112).

## Behoben

| Nr. | Schwere | Was passierte | Jetzt |
|---|---|---|---|
| E-325 | hoch | Registrierung: Erfolg und Fehler standen über dem sichtbaren Bereich. Auf kleinen Bildschirmen galt das auch für Anmeldung und neues Passwort. | Die Seite rollt zur Meldung, auch beim zweiten gleichen Fehler. |
| E-326 | mittel | Nach einem Kauf oder Kleiderwechsel im Kiosk ließ sich die Vitrine nicht speichern, umgekehrt genauso. Angezeigt wurde „Hast du gerade Netz?“, obwohl Netz da war. Ursache: beide teilen sich auf dem Server eine Fassungsnummer. | Die App liest den Stand neu und versucht es einmal wieder. Hat ein anderes Gerät dieselbe Auswahl geändert, gewinnt weiter der Server. |
| E-327 | mittel | Die Zurück-Taste schloss aus Deckel, Inhaltsverzeichnis und Leseseite die ganze App. | Sie blättert Stufe für Stufe zurück ins Regal. |
| E-328 | gering | „Melden“ war ohne gewählten Grund voll rot und tat beim Tippen nichts. | Der Knopf ist blass, bis ein Grund gewählt ist. |
| E-329 | mittel | Nach dem Schließen einer Seite in einem Tab verließ die Zurück-Taste in einem anderen Tab die App, obwohl dort noch etwas offen war. | Android fragt immer zuerst die App. Dafür entfällt auf der untersten Ebene die Vorschau, mit der neuere Android-Versionen beim Zurückwischen den Startbildschirm zeigt. |

Jeder dieser Fehler hat einen Test, der ohne die Korrektur rot ist. Alle fünf sind danach am Emulator
noch einmal nachgespielt, E-325 dort nur auf der Registrierung. Anmeldung und neues Passwort auf
kleinem Bildschirm prüft nur der Test.

## Offen

| Nr. | Schwere | Was passiert | Vorschlag |
|---|---|---|---|
| E-330 | mittel | App-Start ohne Netz mit angemeldetem Konto: „0 Coins“, „0 Medaillen“, „0 Städte“, leerer Name. Das Konto hatte 100 Coins. Mit Netz stimmt alles von selbst wieder. Dass dann auch die Fakten fehlen, ist E-142. | Den letzten bekannten Stand auf dem Gerät halten, sonst einen Strich zeigen statt einer Null. |
| E-331 | mittel | Bestätigungsmail erneut senden gibt es nicht. Die Anmeldung sagt nur „Bitte bestätige zuerst deine E-Mail“. | J112 |
| E-332 | gering bis mittel | Ort suchen beim Schreiben einer Geschichte: solange das Suchfeld aktiv ist, bleibt „Diesen Ort nehmen“ weg, auch wenn man die Karte antippt oder schiebt. Nur der Pfeil ‹ hilft. | Ein Tipp auf die Karte schließt die Suche. Nicht angefasst, dort arbeitete parallel jemand anderes. |
| E-333 | gering | „Meine Geschichten“ im Reisebuch zeigt „Wird geprüft“, bis die Liste neu lädt. Ein Tab-Wechsel reicht nicht. Die Detailseite zeigt den richtigen Stand schon. | Beim Öffnen des Reisebuchs neu laden. |
| E-334 | gering | Nach dem Überarbeiten steht die zurückgegebene Fassung als eigene Zeile neben der angenommenen. | Alte Fassung ausblenden, sobald es eine neue gibt. |
| E-335 | gering | Buchdeckel: die Kachel „Seit“ zeigt immer einen Strich. Die App speichert kein Datum, der Server kennt es. | J114 |
| E-336 | gering | Ohne Netz gesammelt: die Karte verspricht 50 Coins, gutgeschrieben wird später nichts, und niemand sagt es. Dass es keine gibt, ist Regel des Servers. | J115 |
| E-337 | gering | Kleinigkeiten, siehe unten. | sammeln und zusammen erledigen |
| E-248 | gering | Am Gerät bestätigt: das ⓘ der Karte ist auf jeder Karte unten rechts halb abgeschnitten, auch auf den Store-Bildern. | Rand über `attributionButtonMargins` setzen. |

Zu E-337 gehören:

- Rätsel auf Englisch: „Difficulty: easy“, gewählt hatte man „Visitor“.
- „▶Stop 1“ ohne Abstand.
- Die Nummer „№ 7“ wird vom Regalbrett angeschnitten.
- „GÖTTING…“ auf dem Buchrücken bei der größten Schrift.
- „263 M“ in Großbuchstaben, gemeint sind Meter.
- „→ look“ in alten Rätseltexten.
- Funde eines Gasts zählen im Profil, in den Medaillen nicht.
- Wer als Gast melden will, bekommt einen Hinweis ohne Knopf zur Anmeldung.
- Blockiert man einen Verfasser, zählt der Kopf des Reisebuchs anders als das Buch.

## Was gespielt wurde

„ok“ heißt: am Emulator getan und das Bild angesehen.

| Schritt | Probiert | Gesehen | Stand |
|---|---|---|---|
| 1 Gast | Start, Einführung, Karte der Teststadt, Faktenseite, Rätsel, Geschichte des Tages | alles lesbar, Wege zurück vorhanden. Die Rangliste bleibt Gästen verborgen. | ok |
| 2 Konto ohne Bestätigung | Name, Alter, Zustimmung, abmelden | Konto sofort offen | ok |
| 2 Konto mit Bestätigung | Mail aus dem lokalen Postfach, Link, Anmeldung vor und nach dem Link, schon vergebene Adresse | klare Meldungen, E-321 wirkt | ok nach E-325 |
| 2 Passwort | falsches Passwort, „Passwort vergessen“, neues gesetzt, damit angemeldet | klappt, der Link öffnet die App | ok |
| 3 Sammeln | gesetzter Standort, zu weit weg, zweimal, Coins, Level, Reisebuch, merken | zu weit weg zeigt Entfernung und Weg, nichts wird doppelt gezählt | ok |
| 3 Falsche Uhr | die Uhr des Emulators ging 49 Sekunden nach | der Server lehnt ab, die App sagt warum | ok |
| 4 Spielen | Rätsel mit Hinweis, falsch, richtig, Sperre für 24 Stunden, Geschichte des Tages | Coins und Sperre stimmen | ok |
| 4 Kiosk und Medaillen | Kauf, anziehen, Vitrine, Rangliste, Spielerkarte | Figur und Karte zeigen das Gekaufte | ok nach E-326 |
| 5 Schreiben | Ort suchen und auf der Karte wählen, Text, Quelle, einreichen | Entwurf übersteht das Beenden der App | ok, E-332 offen |
| 5 Redaktion | mit Hinweis zurück, überarbeitet, angenommen, 50 Coins, Name aus und wieder an | der Hinweis kommt samt Umlauten an | ok, E-333 und E-334 offen |
| 5 Zweites Konto | Geschichte gefunden und gesammelt, gemeldet, Verfasser blockiert und freigegeben | blockierte Geschichte verschwindet von Karte und Buch | ok nach E-328 |
| 6 Ohne Netz | Flugmodus beim Einreichen und beim Sammeln, danach wieder online | richtige Meldung, Entwurf bleibt, Fund wird nachgetragen | ok, E-336 offen |
| 6 Beenden und neu starten | mittendrin beendet, auch ohne Netz gestartet | geht dort weiter, ohne Netz stehen Nullen | E-330 offen |
| 6 Ansichten | Englisch, dunkel, Schrift „Groß“ plus Systemschrift 1,3 auf zwölf Seiten | kein Überlauf, keine rohen Schlüssel | ok |

## Nicht probiert

- **iPhone.** Geht nur am Mac.
- **Anmelden mit Apple und Google.** Lokal nicht eingerichtet.
- **Fußweg und Ortssuche über unseren Server.** Die Edge Functions liefen lokal nicht. Gesehen ist
  nur, was die App ohne sie tut.
- **Echte Bewegung.** Der Standort war gesetzt, nicht gelaufen.
- **Ein echtes Handy.** Tempo und Akku sagt der Emulator nicht.

## Fragen

- **J111, Mails auf Deutsch?** Bestätigung und neues Passwort kommen mit den englischen Vorlagen von
  Supabase. Empfehlung: vor dem ersten fremden Konto eigene Vorlagen, deutsch und englisch in einer
  Mail, weil Supabase je Zweck nur eine Vorlage kennt.
- **J112, Knopf „Mail noch einmal senden“?** Empfehlung: ja, auf der Anmeldung unter der Meldung
  „Bitte bestätige zuerst deine E-Mail“, mit einer Minute Sperre.
- **J113, „Coins“ oder „Münzen“?** Auf Deutsch steht beides, im Rätsel sogar auf einer Seite.
  Empfehlung: überall „Coins“, so heißen sie im Kiosk und auf der Karte.
- **J114, Kachel „Seit“ auf dem Buchdeckel?** Empfehlung: weglassen, bis die App das Datum kennt. Ein
  Strich sieht nach Fehler aus.
- **J115, Hinweis beim Sammeln ohne Netz?** Empfehlung: ein Satz auf der Karte, etwa „Ohne Netz
  kommt der Fund ins Reisebuch, Coins gibt es dafür nicht.“
- **J116, Zurück-Taste auf Reisebuch, Spielen und Profil?** Sie schließt auf der untersten Ebene die
  App. Viele Apps gehen erst zum ersten Tab. Empfehlung: erst zur Karte, dann aus der App.

## Unverschlüsselte Verbindung zum lokalen Server

Der lokale Server spricht nur `http`. An den Android-Dateien war dafür nichts zu ändern: die
Netzanfragen der App laufen über Dart, und Dart fragt Androids Sperre für Klartext nicht ab. Die
Grenze zieht `lib/services/supabase/supabase_config.dart`. Erlaubt ist `http` nur im Debug-Build und
nur zu `10.0.2.2`, `127.0.0.1` und `localhost`. Zwei Tests in `supabase_config_test.dart` halten das
fest, einer davon ausdrücklich für den Release. In `android/app/src` steht weder
`usesCleartextTraffic` noch eine `networkSecurityConfig`.

## Zum Nachspielen

- `supabase start`, dann `supabase db reset`. Adresse und publizierbaren Schlüssel nennt
  `supabase status`, übergeben werden sie mit `--dart-define`.
- Der Emulator erreicht diesen Rechner unter `10.0.2.2`.
- Standort setzen: `adb emu geo fix <Länge> <Breite>`. Vorher die Uhr des Emulators prüfen: der Server
  nimmt nur Messungen, die höchstens 30 Sekunden alt sind.
- Bestätigungspflicht: `enable_confirmations = true` in einer Kopie von `supabase/config.toml`, nie in
  der Datei selbst. Die Mails liegen unter `http://127.0.0.1:54324`.
- Der Emulator startete auf diesem Rechner nur mit `-gpu host`.
