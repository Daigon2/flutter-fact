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

**Zuletzt aktualisiert:** 23.12.2026, nach P22 bis P24, P54, P56 bis P58, P17 bis P21b, P25, P59, dem Abgleich P55, P60 bis P66, P44a bis P44d, P67 bis P75, P77, P81 bis P101, P103, P104, P107 bis P120, P122 bis P124, P128, P131, P41, Go-live-Plan P80.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
- **E9: die PWA vom 25.10.2026 ist der Zielstand.** Ihre Oktober-Änderungen
  sind P26 bis P44; Kamera, Texte, Ballon-Tipp mit „Weg zeigen“, Hook,
  Ankunftsregeln, Spielfigur, Tab-Leiste, Tutorial, Startbild, GPS-Zustände,
  Akte, Audio, Anmeldung und Profil (P26 bis P40) sind nachgezogen. Der Link
  aus der Passwort-Mail wartet auf D5.
- **Die Datenbank ist Dairens Schema** (ADR-011). Live stehen seit dem
  23.12.2026 alle Dateien bis `20261223110000`; sie werden nicht mehr geändert, nur
  ergänzt. Konten und Inhalte gibt es dort noch nicht.
- **D32:** Hinweisabzug und Mindestlohn für Rätsel sind versionierte Regelparameter
  (Start: 3 beziehungsweise 1 Münze), übernommen aus Dairens PR #97.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c); das September-Schema und ADR-010 sind verworfen.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. Stand 23.12.2026: P72 bis P75, P77, P81 bis P101,
P103, P104, P107 (neuer Creator) und P108 (sein Server-Teil) sind gebaut, P106 liegt als
Vorschlag bei Dairen. P110, P41 und P109
(Fußweg und Adresssuche über den Server) auch; die beiden Functions sind noch nicht
eingespielt, der Schlüssel fehlt. P111 (Name an der eigenen Geschichte) ist
fertig. P112 ist der Nachtrag dazu, P113 lässt den App-Code gegen eine echte lokale
Supabase laufen (Gate 5e), P114 lädt Fakten nach der letzten Kennung statt mit `OFFSET`.
P115 hat die App am Emulator durchgespielt, P116 bis P118 haben Funde
behoben. P122 bringt Stadt und Kategorien
und den Weg der Fakten aus der Pipeline. P123 hat die App an den Prototyp angeglichen. P131 ergänzt, was fehlte. **Als Nächstes für Version 1:** P121 (großer Abschlusstest). Seit 23.12. entstehen auch die Teile „nach v1“, hinter Schaltern (P124 bis P131). Der Rest der Warteschlange wartet:
P14b und P102 auf die Website, P49 auf D13, P79, P105 und P106 auf Dairen. Was Dairen tun muss, steht englisch in `docs/handover/dairen-todo.md`; `AGENTS.md` führt sein
Codex dorthin. Diese Liste in jedem Paket mitpflegen. **Blockiert das Einreichen:**
Löschen per Mail reicht den Stores voraussichtlich nicht (E-258), P79 und D10 vorher;
der Vertragsentwurf liegt bei Dairen (P105).
Offen an Janek: Postfach support@ anlegen (die Domain hat keinen MX-Eintrag), Brevo
(J76), J78 bis J171 (Website-Adressen J81, Store-Texte J85, Sentry J87), Wortlaute
J41, J42, J60, J66, J68, J72, rechtliche Prüfung von
`docs/legal/`. **Der wichtigste Termin ist T0**: Backend live mit Inhalten und
Mailversand. Erst danach startet der Pflichttest bei Google (12 Tester, 14 Tage).

D2 ist beantwortet (22.12.2026): Migrationen gehen automatisch von `main` live,
solange dort keine echten Inhalte stehen. Zum ersten Mal hat Claude eingespielt (23.12.2026, 23 Dateien, danach zeilengleich mit
dem lokalen Aufbau). Ob der Schalter wieder angeht, entscheidet Dairen.
Was Dairen und Janek dazu besprochen haben, steht oben in `dairen-todo.md`. Eine Teststadt gibt es in Produktion nicht
(Dairen, PR #72); getestet wird mit echten Pipeline-Fakten, die bei Bedarf
archiviert werden (J33, J74). Jeder Datenbank-PR gilt so, als ginge er beim Merge
sofort live.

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

### 23.12.2026, was der App noch fehlte, und die ersten neuen Teile (P125 bis P131)

Mini-Player, Fehlerseite und Teilbild gehören zu Version 1; Kommentare, Bildrätsel, Damals/Heute
und die Kerne von Rundgang und Rallye liegen hinter Schaltern. **Überraschend:** Der Kompass war
seit Schritt 14 nicht angeschlossen (E-425), und jeder Test war grün, weil der stille Standard
heil aussieht. `production_connections_test.dart` vergleicht jetzt alle stillen Standards mit
`lib/app/`. Und **ein einzelner Simulationslauf beweist nichts**: „0 m im Stehen“ war Glück,
über 500 Läufe waren es im Mittel 479 m (E-430).

### 23.12.2026, wie der Prototyp, und alles Weitere geplant (P119 bis P131)

Die App ist an den Oktober-Prototyp angeglichen, München und elf Kategorien sind live, der Weg
der Pipeline-Fakten ist geprobt. **Überraschend:** Unser Abgleich P55 folgte der alten
Spezifikation statt dem Code und übersah neun Dinge (E-423). „Alles gebaut“ stimmt erst nach
P131. Seit heute gilt vor jedem Bau der Skill `refine-feature`: Er fand in jedem Plan Fehler,
die das Schreiben und einfache Gegenlesen übersehen hatten.
**Drei `supabase`-Aufrufe zugleich sperren sich aus**, weil jeder das Login neu setzt.

### 23.12.2026, die App am Emulator durchgespielt (P115)

Vom Registrieren bis zur freigegebenen Geschichte, mit echten Konten und Funkloch, kein
Absturz. **Überraschend:** Alle fünf Fehler lagen dort, wo Tests nicht hinsehen: eine
Meldung über dem sichtbaren Rand (E-325), zwei Seiten, die sich eine Fassungsnummer
teilen (E-326), und die Zurück-Taste, die nur echtes Android kennt (E-327, E-329).
P118: Der Knopf ⓘ der Karte ist nativ, was die App darüberlegt, muss ihm Platz lassen.
P117: Je Gerät gilt nur der zuletzt angeforderte Maillink. Nie `supabase config push`.

### 23.12.2026, der App-Code gegen einen echten Server (P113, P114)

61 Abläufe laufen mit echten Adaptern gegen PostgREST und GoTrue, wiederholbar und auf
GitHub. **Überraschend:** Der erste Lauf war sofort grün. Gefunden wurde erst etwas, als
die Einstellungen wie in der Produktion standen: Mit Bestätigungspflicht meldet GoTrue
eine schon benutzte Adresse nicht als Fehler, sondern erfindet einen Nutzer (E-321).
Und mit 10.000 Fakten brach das seitenweise Laden für Gäste ab, nicht erst am Ende,
sondern schon ab 4000 (E-322). Ein Index hätte nichts gebracht: Es fehlt Statistik (D37).
**Zufall in Tests:** Kennungen sind nach jedem `db reset` andere, „das sechste Rätsel“ ist
also jedes Mal ein anderes. Und „48.1“ steht auch in der Uhrzeit 04:42:48.130.
