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

**Zuletzt aktualisiert:** 01.01.2027 (P174 S1), 30.12.2026 abends (E22 bis E25, P173 S1 bis S7, P177), 29.12.2026 (P169 bis P172), davor 28.12.2026 nachts (P168), 27.12.2026 nachts (P167, E21), 27.12.2026 abends (E20), 27.12.2026 (P164), 26.12.2026 nachmittags (P159, P163), nach P158, P157, P22 bis P24, P54, P56 bis P58, P17 bis P21b, P25, P59, dem Abgleich P55, P60 bis P66, P44a bis P44d, P67 bis P75, P77, P81 bis P101, P103, P104, P107 bis P120, P122 bis P124, P128, P131, P132, P41, Go-live-Plan P80, P133 S1 bis S3, P134, P141, P142, P144.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
- **E10: diese App ist der Zielstand, nicht mehr die PWA** (23.12.2026, löst E9 ab).
  Neue Abläufe brauchen erst eine freigegebene Skizze. Die Oktober-Änderungen der PWA
  sind P26 bis P44; Kamera, Texte, Ballon-Tipp mit „Weg zeigen“, Hook,
  Ankunftsregeln, Spielfigur, Tab-Leiste, Tutorial, Startbild, GPS-Zustände,
  Akte, Audio, Anmeldung und Profil (P26 bis P40) sind nachgezogen. Der Link
  aus der Passwort-Mail wartet auf D5.
- **Die Datenbank ist Dairens Schema** (ADR-011). Live stehen alle Dateien bis
  `20261223119500`; sie werden nicht mehr geändert, nur
  ergänzt. Konten und Inhalte gibt es dort noch nicht.
- **D32:** Hinweisabzug und Mindestlohn für Rätsel sind versionierte Regelparameter
  (Start: 3 beziehungsweise 1 Münze), übernommen aus Dairens PR #97.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c); das September-Schema und ADR-010 sind verworfen.
- **Dairens D-01/D-02-Abgleich (30.12.):** Lokal bestanden 42 Migrationen und
  1.692 pgTAP-Tests. Live stehen dieselben 42 Versionen bis `20261223119500`;
  PR #97 ist überholt und geschlossen. Befunde und offene Freigaben stehen in
  `docs/handover/dairen-audit-2026-12-30.md`. Die Bild-Function bleibt aus.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. **Stand 29.12.2026 abends:** „Karte zuerst“ gilt (E22), P173 läuft hinter `discover`.
Offen an Janek: die Flutter-Probe und J407, J408. P160 bis P162 warten auf Janek und
Dairen (J384 bis J393, D132). Für die kleinen Orte läuft bis J392 keine weitere Tranche (E19). Stand 23.12.2026: P72 bis P75, P77, P81 bis P101,
P103, P104, P107 (neuer Creator) und P108 (sein Server-Teil) sind gebaut, P106 liegt als
Vorschlag bei Dairen. P110, P41 und P109
(Fußweg und Adresssuche über den Server) auch; beide Functions sind live, im Feld
`ORS_API_KEY` steht aber noch nicht der richtige Wert. P111 (Name an der eigenen Geschichte) ist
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
(J76), J78 bis J189 (Website-Adressen J81, Store-Texte J85, Sentry J87), Wortlaute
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

### 01.01.2027, die Suche verzeiht Tippfehler (P174, S1; P177)

„Muenchen“, „Munchen“ und „Isarthor“ finden jetzt, was gemeint ist, vorerst in der Startsuche des Rundgangs. Der Plan für
Suche und eigene Tour steht in `docs/rebuild/p174-ortssuche.md`. **Überraschend:** Ein geplanter Rundgang verfällt nach 24
Stunden, von zu Hause planen braucht also einen eigenen Speicher. Für Dairen liegt ein gemeinsamer Vorschlag für Orte, Bilder
und Suche bereit (`docs/handover/places-proposal-2027-01-01.md`). Direkt als Gast gelesen bräuchte die Suche dort 36 Sekunden,
über eine eigene Funktion 6 bis 40 Millisekunden. **Als Nächstes:** Janeks Antworten (J407, J409, J410).

### 30.12.2026 abends, der Reiter „Entdecken“ ist weg (P173, S7; P177)

Mit dem Schalter `discover` gibt es Entdecken nur noch als Blatt auf der Karte, alte Adressen leiten um. Für P177 haben
jetzt 100 von 100 zufälligen Orten ein brauchbares Bild. Zurück schließt nun auch die Karte eines Ortes. **Überraschend:** Ein Test mit festem Startdatum las es mit der
echten Uhr und wurde am 30.12. um 11 Uhr von selbst rot, auch auf `main`. Wer ein Datum festlegt, legt auch die Uhr fest.
**Als Nächstes:** Janeks Antworten auf der Seite „Acht Dinge“, davon hängt S8 ab (Aussehen, J407).

### 30.12.2026 nachts, Zurück und der Tipp auf „Karte“ (P173, S6)

Zurück schließt erst das volle Blatt, bevor es die App verlässt, auch per Esc und per Wischen vom Rand. Ein Tipp auf
„Karte“ zeigt Entdecken halb offen und von oben, während einer Tour bleibt es klein. **Überraschend:** Auf der ersten
Seite eines Reiters war das Wischen vom Rand bisher ganz aus, das volle Blatt braucht es dort trotzdem.

### 30.12.2026 nachts, wer ein Ziel wählt, sieht die Karte (P173, S5; E25)

Stadt gewählt oder „Hinlaufen“ getippt: Das Blatt wird klein, und die Karte fliegt hin, auch direkt nach dem Start.
Aus 30 Münchner Texten sind 19 Rätsel geworden, Janek bewertet sie. Das Rätsel der Woche entfällt (E25). Neue Rätsel ruhen seit 31.12., bis Janek ihre Richtung festlegt (P178).
**Überraschend:** Ein Neustart mitten im Schreiben hatte eine Testdatei in lauter Nullbytes verwandelt. Nach einem
Abbruch also erst nachsehen, ob die zuletzt geschriebenen Dateien noch Inhalt haben.

### 29.12.2026 nachts, unten liegt immer nur eine Sache (P173, S4)

Tippt jemand einen Ballon an, sammelt er ein oder plant er einen Weg, macht das Blatt Platz und kommt danach in alter
Höhe zurück. Die Karte „Heute“ und die Pille entfallen mit dem Schalter. **Überraschend:** Neben einer Geschichte
ließ sich die Karte zum Einsammeln nie schließen, „Entdecken“ wäre dort unerreichbar gewesen. Kein Test fragte danach.
