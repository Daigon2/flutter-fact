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

**Zuletzt aktualisiert:** 25.12.2026, nach P22 bis P24, P54, P56 bis P58, P17 bis P21b, P25, P59, dem Abgleich P55, P60 bis P66, P44a bis P44d, P67 bis P75, P77, P81 bis P101, P103, P104, P107 bis P120, P122 bis P124, P128, P131, P132, P41, Go-live-Plan P80, P133 S1 bis S3, P134, P141, P142, P144.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
- **E10: diese App ist der Zielstand, nicht mehr die PWA** (23.12.2026, löst E9 ab).
  Neue Abläufe brauchen erst eine freigegebene Skizze. Die Oktober-Änderungen der PWA
  sind P26 bis P44; Kamera, Texte, Ballon-Tipp mit „Weg zeigen“, Hook,
  Ankunftsregeln, Spielfigur, Tab-Leiste, Tutorial, Startbild, GPS-Zustände,
  Akte, Audio, Anmeldung und Profil (P26 bis P40) sind nachgezogen. Der Link
  aus der Passwort-Mail wartet auf D5.
- **Die Datenbank ist Dairens Schema** (ADR-011). Live stehen seit dem
  24.12.2026 alle Dateien bis `20261223118000`; sie werden nicht mehr geändert, nur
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

### 25.12.2026, Regelkern von Losspazieren, ruhigere Karte (P147, E-1017)

Die Regeln der Meldungen stehen als reines Dart in `lib/features/walk/domain/`, noch an nichts angeschlossen. Sie
warten auf Janeks Ja zur Skizze und auf Dairen (D131). Die Karte „Nächster Fakt“ springt nicht mehr bei jeder
GPS-Schwankung. **Überraschend:** Ohne Pause galt in der Altstadt nur jede zweite Meldung dem angezeigten Ziel.
Deshalb wird der gemeldete Ort jetzt selbst zum Ziel, bis man da ist. Und bei schlechtem GPS galt Sitzen als Gehen,
während langsame Leute nie eine Meldung bekamen (E-1018): Der Café-Test hatte nur guten Empfang geprüft.

### 25.12.2026, Konto löschen, Bilder der Redaktion, erster iOS-Bau (P79, P128, P146, P147)

Konto löschen und der Bildspeicher der Redaktion sind live; ein echtes Konto wurde noch nicht gelöscht. Rallye und
Tastatur liefen am Emulator durch, 21 Funde behoben (E-935 bis E-953). iOS baut zum ersten Mal
auf GitHub (`ios.yml`) und startet am Simulator. **Janek hat die Kernfunktion festgelegt:** FACT meldet sich beim
Vorbeilaufen, schon zum Start (P147, E15); gebaut wird erst nach seiner Wahl an der Skizze. Konzepte für fertige Touren (P150) und Damals und heute
(P151) warten auf ihn (J354 bis J366). **Überraschend:** Drei
Entwürfe hätten jede Kontolöschung scheitern lassen, weil ein einziges Recht fehlte (E-968). Und Google
streicht im Januar den Zweck, den Meldungen am Ort bisher nutzten. Der grüne iOS-Lauf hatte nur die
Fehlerseite gezeigt (E-982), jetzt steht der Startbildschirm. Nächtliche Sicherung gebaut, nicht eingeschaltet (P152).
Die Store-Fassung lief am Emulator ganz durch, samt Konto löschen; beim Schreiben gingen Buchstaben verloren (P153, E-1011).
Für P147 gilt jetzt: Ziel ist immer die nächste noch offene Geschichte, es vibriert nur bei der Ankunft (`p147-walk-notices.md`).
Die Karte „Nächster Fakt“ springt nicht mehr bei jeder GPS-Schwankung (E-1017).

### 24.12.2026, eigene Fragen, Fotos entfernen, Tastatur (P126 R15, P127, P145)

Eine Rallye kann eigene Fragen, Texte und Nachrichten haben, der Weg einer schnellen Runde lässt sich speichern.
Das eigene Foto geht jederzeit wieder weg (E-816). Knöpfe sind jetzt `TapArea` statt `GestureDetector`, sonst
erreicht die Tastatur sie nicht; `keyboard_test.dart` passt auf. Der Server zu alldem ist nur Vorschlag.
**Überraschend:** Ein neuer Vorschlag im Planer hätte alle eigenen Fragen gelöscht (E-923), und 1,4 galt nicht als
„0,1 neben 1,5“ (E-920). Wer Zahlen von Menschen vergleicht, rechnet in ganzen Tausendsteln.

### 24.12.2026, die Rallye leiten, auflösen und selbst planen (P126 R14, R17, R18, P145)

Planer, Leitung unterwegs und Finale stehen hinter dem Schalter `rally` und laufen im Probebetrieb. Der Server
dazu ist ein Vorschlag (`nv1-rallye.md` 5.8 bis 5.10). Die Store-Bilder zeichnen Symbole und Farben jetzt aus der
App. **Überraschend:** Nach dem Drehen eines Tablets antwortet die Karte sekundenlang mit alten Plätzen und
meldet nicht, wann sie so weit ist (E-872). Und keine Schrift der App kennt `✓`, `→` oder `♥`: Im Test sind das
Kästchen, am Gerät springt still eine fremde Schrift ein (E-841). `font_characters_test.dart` hält das fest.
