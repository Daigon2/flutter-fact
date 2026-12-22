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

**Zuletzt aktualisiert:** 22.12.2026, nach P22 bis P24, P54, P56 bis P58, P17 bis P21b, P25, P59, dem Abgleich P55, P60 bis P66, P44a bis P44d, P67 bis P75, P77, P81 bis P99, P103, P107, P108, Go-live-Plan P80.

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
- **D32:** Hinweisabzug und Mindestlohn für Rätsel sind im PR als versionierte
  Regelparameter vorbereitet (Start: 3 beziehungsweise 1 Coin). Vor dem
  gemeinsamen Deploy müssen die PR-Gates und die Backup-Restore-Probe bestehen.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c); das September-Schema und ADR-010 sind verworfen.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. Stand 22.12.2026: P72 bis P75, P77, P81 bis P99,
P103, P107 (neuer Creator) und P108 (sein Server-Teil) sind gebaut. **Als Nächstes:
P100**, die Store-Bilder in der hellen Reihe. P91 macht den Datenbank-Stand
einspielbar: Dairen prüft gegen eine frische Datenbank und spielt alles in einem
Schritt ein. Offen in der Warteschlange: P41
(ORS-Schlüssel bei Dairen), P14b, P49. Was Dairen tun muss, steht englisch in `docs/handover/dairen-todo.md`; `AGENTS.md` führt sein
Codex dorthin. Diese Liste in jedem Paket mitpflegen. **Blockiert das Einreichen:**
Löschen per Mail reicht den Stores voraussichtlich nicht (E-258), P79 und D10 vorher;
der Vertragsentwurf liegt bei Dairen (P105).
Offen an Janek: Postfach support@ anlegen (die Domain hat keinen MX-Eintrag), Brevo
(J76), J78 bis J94 (Website-Adressen J81, Store-Texte J85, Sentry J87), Wortlaute
J41, J42, J60, J66, J68, J72, rechtliche Prüfung von
`docs/legal/`. **Der wichtigste Termin ist T0**: Backend live mit Inhalten und
Mailversand. Erst danach startet der Pflichttest bei Google (12 Tester, 14 Tage).

D2 ist beantwortet (22.12.2026): Migrationen gehen automatisch von `main` live,
solange dort keine echten Inhalte stehen. Den Schalter legt Dairen nach PR #97 um.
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

### 22.12.2026, neuer Creator, Teil 2 (P107)

Ein langer Druck auf die Karte setzt „Hier weiß ich was“, eigene Geschichten stehen
blass auf der Karte, man kann sie lesen und nach einer Rückgabe überarbeiten. Alles
außer dem langen Druck zeigt sich erst, wenn P108 live ist. **Überraschend:** Nur
Fakten bis 150 Meter sind Flutter-Widgets, alle anderen und die Gruppen zeichnet das
Karten-SDK darunter. Ein Widget auf der Karte nimmt ihnen deshalb jeden Tipp weg,
egal an welcher Stelle im Baum es steht. Offen: E-294, E-295 (P110).

### 22.12.2026, neuer Creator, Teil 1 (P107)

Adresse eintippen, die Karte springt hin, schreiben, Titel und Ballon wählen,
Vorschau, abschicken. Pfeiltasten und die Sperre bis fünf Funde sind weg. Die Suche
läuft über Photon, nur bis zum Start (P109). **Überraschend:** Ging beim Abschicken
nur die Antwort verloren, konnte dieselbe Geschichte zweimal ankommen, seit P66. Kein
Test sah es, weil der Ersatz-Server nachsichtiger war als der echte (E-289). Und ein
Wisch vom Bildrand schließt unter Android die Kartenseite (E-285).

### 22.12.2026, Server für den neuen Creator, Entwurf zum Kontolöschen (P108, P105)

Janek hat den Creator in zwölf Punkten neu entschieden, die Oberfläche folgt mit P107.
Der Server kann dafür jetzt Angaben ergänzen, den Namen freiwillig zeigen, nach der
Freigabe 50 Münzen zahlen und eigene Geschichten erkennen. Ob er das schon kann,
sagt `get_story_terms`; vorher verspricht die App nichts davon. **Überraschend:** ohne
Quelle, Kategorie oder Stadt konnte bisher niemand eine Geschichte freigeben, obwohl der
Creator die Quelle freiwillig abfragt (E-282). Das Kontolöschen steht nur als Vertrag da.

### 22.12.2026, Ort auf der Karte wählen, zwei Server-Lücken (P99, P103)

Im Creator ist der eigene Standort voreingestellt, „Anderen Ort wählen“ öffnet eine
Karte mit fester Nadel, auch ohne Ortung und fern jeder FACT-Stadt. Freigeben lässt
sich eine Geschichte ohne Stadt erst nach D36 (P106). Auf dem Server fehlen jetzt
auch archivierte Geschichten blockierter Verfasser, und fremde Sprachen lehnt schon
das Speichern ab. **Überraschend:** Die Hauptkarte zeigt keine Ortsnamen, ohne sie
findet niemand seinen Heimatort; und sie meldet beim Start immer München (E-280).
Einmal schloss sich die Kartenseite am Emulator von selbst, Ursache unbekannt.
