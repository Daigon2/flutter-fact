# Übergabe

**Diese Datei zuerst lesen.** Sie sagt, wo der Neubau steht, wo die Arbeit
liegt und was zuletzt passiert ist. Sie bleibt unter 150 Zeilen; alles Weitere
steht in den Dokumenten der Tabelle.

| Frage | Dokument |
|---|---|
| Was als Nächstes gebaut wird | `docs/rebuild/queue.md` |
| Stand aller 50 Schritte, Server-Schnittstelle je Schritt | `docs/rebuild/steps.md` |
| Offene Fragen an Janek und Dairen | `docs/rebuild/fragen.md` |
| Entscheidungen, auch die vom 15.12.2026 | `docs/decisions/open-decisions.md`, `docs/decisions/adr/` |
| Belege, Messungen, Befundregister E-xx, Datenvertrags-Fallen | `REBUILD_STATUS.md` |
| Rechner, Befehle, Gates | `docs/operations/dev-setup.md`, `docs/engineering/quality-gates.md` |
| Die alte Übergabe mit dem ganzen Protokoll bis 04.09.2026 | `docs/protocol/2026-08-bis-12.md` |

## Stand

**Zuletzt aktualisiert:** 22.12.2026, nach P22 bis P24, P54, P56 bis P58, P17 bis P21b, P25, P59, dem Abgleich P55, P60 bis P66, P44a bis P44d, P67 bis P75, P77, P81, P89, P91 bis P94, P96, Go-live-Plan P80.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
- **E9: die PWA vom 25.10.2026 ist der Zielstand.** Ihre Oktober-Änderungen
  sind P26 bis P44; Kamera, Texte, Ballon-Tipp mit „Weg zeigen“, Hook,
  Ankunftsregeln, Spielfigur, Tab-Leiste, Tutorial, Startbild, GPS-Zustände,
  Akte, Audio, Anmeldung und Profil (P26 bis P40) sind nachgezogen. Der Link
  aus der Passwort-Mail wartet auf D5.
- **Die Datenbank ist Dairens Schema** (ADR-011). Live steht der Stand bis
  20261212; alle neueren Dateien in `supabase/migrations/` warten auf Dairens
  Prüfung und einen gemeinsamen Deploy (P91). Die Live-Datenbank ist leer.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c); das September-Schema und ADR-010 sind verworfen.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. Stand 22.12.2026: P72 bis P75, P77, P81, P89, **P91** bis P94 und P96 sind
gebaut. P91 macht den Datenbank-Stand einspielbar: Dairen prüft diesen einen PR
gegen eine frische Datenbank und spielt dann alles in einem Schritt ein. Als
Nächstes P95 (wartet auf Janeks Ja zum Download) und die Store-Pakete (Plan in
`docs/store/go-live.md`). Was Dairen tun muss, steht englisch in
`docs/handover/dairen-todo.md`; `AGENTS.md` führt sein Codex dorthin. Diese
Liste in jedem Paket mitpflegen. Janek hat am 21. und 22.12. J20, J30, J31,
J37 bis J39, J49 und J69 bis J77 entschieden: unter anderem Website
`www.fact-guide.com`, App-Kennung `com.factguide.app`, Sentry, Teilen, jeder
Fakt in jeder Sprache. Offen an Janek: J76 (Mailanbieter, Empfehlung Brevo),
J78 (Hinweis-Knopf), J79, J80 (Website-Seiten für geteilte Links), die Wortlaute J41, J42, J60, J66, J68, J72. **Der
wichtigste Termin ist T0**: Backend live mit Inhalten und Mailversand. Erst
danach kann der Pflichttest bei Google (12 Tester, 14 Tage) sinnvoll starten.

Eine Frage an Dairen prägt den Ablauf (`docs/rebuild/fragen.md`): D2, wie
Migrationen von `main` live kommen. Eine Teststadt gibt es in Produktion nicht
(Dairen, PR #72); getestet wird mit echten Pipeline-Fakten, die bei Bedarf
archiviert werden (J33, J74). Der Merge der Hook-Migration hat nichts
ausgespielt; bis D2 beantwortet ist, gilt jeder Datenbank-PR trotzdem so, als
ginge er beim Merge sofort live.

## Rechner einrichten

Kurzfassung, Einzelheiten in `docs/operations/dev-setup.md`:

- Flutter **3.44.1 / Dart 3.12.1** unter `C:\flutter-fresh\bin\`, seit
  15.12.2026 im Benutzer-PATH. Derselbe Stand steht in `.github/workflows/gates.yml`; wer ihn hebt,
  hebt ihn an beiden Stellen.
- Repository unter `C:\dev\flutter-fact`, nie aus OneDrive bauen.
- Supabase-Werte über `--dart-define-from-file=env.json`, die Datei nie
  committen.
- Docker Desktop ist installiert; nach der WSL-Installation einmal neu starten.
  Dann `npx supabase@2.116.0 db reset` und `… test db`.
- Android: `JAVA_TOOL_OPTIONS` mit `-Djdk.net.unixdomain.tmpdir=C:\gtmp`.
- Die Shell schreibt kein UTF-8 durch die Kommandozeile. Deutscher Text geht
  über eine Datei, nie über `python -c` oder Heredoc (siehe `CLAUDE.md`).

## Wie hier gearbeitet wird

- **Ein Paket je Sitzung, ein Pull Request je Paket.** Zweig
  `claude/<paket-kurzname>` von `main`, testgetrieben, Gates mit echten
  Exit-Codes, PR nach `main`, CI grün abwarten und lesen, dann
  merged Claude selbst (Regel 5 der Warteschlange).
- **Datenbank nur als Migration** in `supabase/migrations/`, auf Dairens Schema,
  mit pgTAP im selben PR. Nie direkt in die Live-Datenbank, Supabase-MCP nur
  lesend.
- **Taucht eine Entscheidung auf**, kommt sie nach `docs/rebuild/fragen.md`, mit
  Lage, Optionen und Empfehlung. Ist die Empfehlung rückholbar, wird mit ihr als
  Annahme weitergearbeitet; sonst wird das Paket `[?]` und das nächste genommen.
- **Wer entscheidet:** Design, Texte, Inhalt und Produkt gehen an Janek.
  Architektur geht an Dairen, gesammelt als Block statt einzeln. Dairen macht
  inzwischen auch DevOps: Xcode und iOS, TestFlight, Android-Release.
- **Die PWA ist Verhaltensquelle, kein Goldstandard.** Gemessene Defekte werden
  behoben und als Befund im Register festgehalten (`CLAUDE.md`).
- **Nie behaupten, was nicht gelaufen ist.** Vor dem Code die vier Regeln aus
  `CLAUDE.md` und `docs/architecture/dependency-rules.md`: Domäne ohne Flutter,
  Riverpod, Supabase und `core`; Navigation nur typisiert; kein Text hart
  codiert.

## Protokoll

Die letzten fünf Einträge, neueste zuerst. Wer einen neuen einträgt, streicht
den ältesten; die vollständigen Einträge bis zum 04.09.2026 stehen im Archiv
`docs/protocol/2026-08-bis-12.md`, neuere werden dort angehängt.

### 22.12.2026, Entwürfe der Rechtstexte (P89)

Datenschutzerklärung, Nutzungsbedingungen, Impressum, Support- und Löschseite
liegen deutsch und englisch in `docs/legal/`, abgeleitet aus Code und
Migrationen, mit Quellen in `docs/legal/README.md`. 102 Stellen sind als
`[PRÜFEN]` markiert (Region, Löschfrist, Mailanbieter, Fristen). Janek prüft
rechtlich, J81 klärt die Adressen auf der Website. **Überraschend:** die
Standortkarte sagt, der Standort gehe nur beim Sammeln an FACT, der Creator
speichert ihn aber mit jeder eingereichten Geschichte (E-238).

### 22.12.2026, Messalter beim Sammeln (P77)

Die App misst genau einmal neu, wenn das Alter eines Fixes unplausibel ist
(höchstens 10 s), und schickt nie einen alten Fix. Wiederholungen nach
Netzfehlern laufen auf der monotonen Uhr. Der Vertrag bleibt `p_measured_at`,
keine Migration. **Überraschend:** Dairens `age_ms` ist unter Android nicht
erfüllbar, `geolocator_android` reicht nur `Location.getTime()` weiter, nicht
die monotone Fixzeit. Ein iPhone mit falscher Uhr wird weiter abgelehnt (E-237, D13).

### 22.12.2026, Teststadt-Prüfung in der CI (P75)

Gate 5d lässt `pruefen.sh` in der Wegwerf-Datenbank der CI laufen (D12). Davor
prüft `ziel_test.sh` die neue Zielsperre `ziel.sh`: Sie weist mit Exit 3 jeden
Container außer `supabase_db_*` und jeden Docker-Dienst außer localhost ab,
bevor Docker angesprochen wird. **Überraschend:** `pruefen.sh` benutzt gar keine
URL, sondern `docker exec`; eine Sperre auf die Adresse allein hätte nichts
verhindert. Deshalb prüft zusätzlich `pruefen.sql` die Serveradresse selbst.

### 22.12.2026, App-Kennung und Passwort-Rücksprung (P81, P74)

Android und iOS heißen jetzt überall `com.factguide.app` (APK per `aapt2`
geprüft), `MainActivity` liegt im neuen Paket. „Vergessen?“ ist zurück und
schickt die Mail mit Rücksprung `com.factguide.app://passwort-neu`; die App löst
den Link selbst ein und führt auf „Neues Passwort“. Abgelaufene oder fremde
Links enden mit Meldung in der Anmeldung. **Überraschend:** ohne eigene Prüfung
hätte die App einen Link mit fremdem Token angenommen (E-230). Gerätetest mit
echter Mail steht aus (Dairen, Must 5); iOS ist nicht gebaut.

### 22.12.2026, Archivierte Fakten im Reisebuch (P96)

Wer einen archivierten Fakt gesammelt hat, findet ihn im Reisebuch (Regal,
Kapitel, Lesemodus, „Gemerkt“), und er zählt im Buchrücken so mit, wie der
Server rechnet. Die Akte öffnet ihn mit einem Hinweissatz, ohne Teilen und
Merken; Karte, Jagd und Daily zeigen ihn nicht. Fehlt `get_my_archived_facts`
live noch (`PGRST202`), bleibt alles wie bisher. **Überraschend:** das Daily
verlinkt nie auf einen Fakt (E-218), dort war also nichts abzufangen.
