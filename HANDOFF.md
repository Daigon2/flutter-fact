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

**Zuletzt aktualisiert:** 18.12.2026, nach P22 bis P24, P54, P56 bis P58, P17 bis P21b und P25.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
- **E9: die PWA vom 25.10.2026 ist der Zielstand.** Ihre Oktober-Änderungen
  sind P26 bis P44; Kamera, Texte, Ballon-Tipp mit „Weg zeigen“, Hook,
  Ankunftsregeln, Spielfigur, Tab-Leiste, Tutorial, Startbild, GPS-Zustände,
  Akte, Audio, Anmeldung und Profil (P26 bis P40) sind nachgezogen. Der Link
  aus der Passwort-Mail wartet auf D5.
- **Die Datenbank ist Dairens Schema** (ADR-011): dreiundzwanzig Migrationen in
  `supabase/migrations/`. Die ersten zwölf sind per md5 wortgleich mit dem
  Live-Projekt `ulnhwlynoecztcykbqtj`, **die acht vom 16.12. (Hook bis
  Lesezugriffe) und die drei vom 18.12. (Daily-Feed, Medaillen, Rangliste) sind dort noch nicht ausgespielt** (gemessen 16.12.2026, D2). Daten in `app` und `private`, `public` nur Views und
  RPCs als Vertrag. Die Live-Datenbank ist absichtlich leer.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c). Die Septemberarbeit ist gemergt (`f978c84`), 2897
  Tests grün; das September-Schema und ADR-010 sind verworfen.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. Stand 18.12.2026 nach P54: als Nächstes P59
(Kontowechsel ohne Datenreste); P55 (Abgleich mit der Web-App) ganz zum Schluss. Die Teststadt ist gebaut und
wartet auf D2, D12 und Janeks Ja. P14b (Webseite zum Löschen) gehört nicht in
dieses Repo. Janek hat J1 bis J29 nach Empfehlung entschieden, offen sind J20
(Bilder der Stadt-Intros), J30, J31, J33, J37 bis J39, Texte zu J41 und J42; was noch zu bauen ist, steht in P41 und P44.
An Dairen offen: D2 bis D22, Wortlaut in
`docs/rebuild/fragen.md`. Am Gerät zu prüfen steht je Paket in der
Warteschlange (Figur, Linie). Docker läuft;
`npx supabase@2.116.0 db start` und `… test db` gehen lokal.

Eine Frage an Dairen prägt den Ablauf (`docs/rebuild/fragen.md`): D2, wie
Migrationen von `main` live kommen. Testdaten dürfen seit 16.12.2026 in die
Produktion, als löschbare Teststadt (P45), ein Testprojekt braucht es nicht. Der Merge der Hook-Migration hat nichts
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

### 18.12.2026, Kommentare ohne Geschichte (P25)

194 Dateien, nur Kommentare geändert (jede geänderte Zeile geprüft); datierte
Zeilen in `lib` und `tool` von 145 auf 7 Herkunftsangaben, vier Punkte in die
Doku verschoben (`p25-kommentare.md`). **Überraschend:** `auth_providers.dart`
versichert noch, beim Abmelden sei nichts kontobezogen; das ist längst falsch
und wird in P59 geprüft.

### 18.12.2026, Jagd nach einem Neustart fortsetzen (P21b)

Nutzlast-Fassung 3 in `active_hunt.dart` trägt je Station Fakt, Rätsel, Ausgang,
Coins und Weg-Hinweise; `HuntRun.resume` baut den Plan neu oder verwirft die Jagd.
Nachtrag in ADR-007, Speichervertrag unverändert. **Überraschend (E-158):** der
Jagd-Schlüssel galt fürs ganze Gerät, mit dem Fortsetzen hätte ein anderes
Konto die Jagd übernommen; jetzt je Konto. Gast nimmt die Jagd beim Anmelden mit
(J48 wie empfohlen).

### 18.12.2026, Schrift auf farbigen Markenflächen (P58)

Kopfkarte im Verlauf `#B8300A` nach `#8E1E05` mit deckend weißer Schrift,
Buchrücken wählen Weiß oder Dunkel (`librarySpineInkOn`), Ortszeile auf einer
dunklen Unterlage; alle sechs Seiten ohne Ausnahme geprüft. **Überraschend:**
der Medaillentest fiel in der CI um 22:15 Uhr, weil er die Uhr las und der Fund
als Nachteule zählte (E-157, behoben).

### 18.12.2026, Kontrast und Tippflächen (P57)

Eigene Textfarben in `lib/core/theme/colors.dart` (hell und dunkel, je mindestens
4,5 : 1), `redFill` für Weiß auf Rot, unsichtbare Tippflächen 48 bei sichtbaren
44. **Überraschend:** Flutters `textContrastGuideline` ließ mit echten Schriften
selbst 7,8 : 1 als 3,5 : 1 durchfallen; ersetzt durch eine eigene Prüfung der
gesetzten Farbe (`test/support/text_contrast.dart`). Registrierung hatte E-155
erneut (E-156). Drei Stellen auf farbigen Flächen gehen nach J47 in P58.

### 18.12.2026, Prüfer für Texte und Bedienbarkeit (P20)

Ein Test prüft jeden Textschlüssel in DE und EN und verbietet Oberflächentext
als Literal (null Funde); `expectMeetsGuidelines` läuft auf sechs Hauptseiten;
sechs Fakes liegen in `test/support/`. Die Anmeldung nahm Tipps nur auf 20 Pixel
Höhe an (E-155, behoben). **Überraschend:** rund fünfzig Texte liegen unter
4,5 : 1 Kontrast, alle wegen der PWA-Farben; J45 und J46 wie empfohlen, Bau in P57.
