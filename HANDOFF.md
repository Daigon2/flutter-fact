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

**Zuletzt aktualisiert:** 16.12.2026, nach P14.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
- **E9: die PWA vom 25.10.2026 ist der Zielstand.** Ihre Oktober-Änderungen
  sind P26 bis P44; Kamera, Texte, Ballon-Tipp mit „Weg zeigen“, Hook,
  Ankunftsregeln, Spielfigur, Tab-Leiste, Tutorial, Startbild, GPS-Zustände,
  Akte, Audio, Anmeldung und Profil (P26 bis P40) sind nachgezogen. Der Link
  aus der Passwort-Mail wartet auf D5.
- **Die Datenbank ist Dairens Schema** (ADR-011): sechzehn Migrationen in
  `supabase/migrations/`. Die ersten zwölf sind per md5 wortgleich mit dem
  Live-Projekt `ulnhwlynoecztcykbqtj`, **Hook, Städteliste, Rätsel-Auswertung
  und Konto-Löschen sind dort noch nicht ausgespielt** (gemessen 16.12.2026, D2). Daten in `app` und `private`, `public` nur Views und
  RPCs als Vertrag. Die Live-Datenbank ist absichtlich leer.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c). Die Septemberarbeit ist gemergt (`f978c84`), 2897
  Tests grün; das September-Schema und ADR-010 sind verworfen.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. Stand 16.12.2026 nach P14: als Nächstes P15
(Hinweise). P41 wartet auf den Routendienst, P44 auf J3 und J4, P14b (Webseite
zum Löschen) gehört nicht in dieses Repo. Offene Fragen: J3, J4 und J9 bis J29
an Janek (J13, J20, J22 und J24 vor der Veröffentlichung), D1 bis D10 an Dairen, Wortlaut in
`docs/rebuild/fragen.md`. Am Gerät zu prüfen steht je Paket in der
Warteschlange (Figur, Linie). Docker läuft;
`npx supabase@2.116.0 db start` und `… test db` gehen lokal.

Zwei Fragen an Dairen blockieren nichts, prägen aber den Ablauf (Wortlaut in
`docs/rebuild/fragen.md`): D1 Testprojekt wieder starten, D2 wie
Migrationen von `main` live kommen. Der Merge der Hook-Migration hat nichts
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

### 16.12.2026, Konto löschen (P14)

`delete_my_account()` löscht das Konto samt Login; Veröffentlichtes bleibt ohne
Personenbezug. Die Append-only-Wächter gelten für alle außer der Rolle
`fact_eraser` (D10). **Überraschend:** die PWA ruft eine Löschfunktion, die es
nie gab (E-103). Auth-Protokoll, Refresh-Tokens und `flow_state` hängen an
keinem Fremdschlüssel. Und ein fehlendes Profil beweist nicht, dass der Login
weg ist: „gelöscht“ steht nur da, wenn der Server es bestätigt.

### 16.12.2026, Rätsel-Auswertung und Ranglisten-Schalter (P10b, P13)

`submit_puzzle_answer` prüft Antworten auf dem Server, in der gefragten
Sprache. Die Belohnung ist eingebaut und steht auf 0 (J24).
**Überraschend:** bei 6 von 35 Seed-Rätseln steht die Lösung im Fragetext und
ist ohne Konto lesbar (E-101, D9). Und `value` behält nach einem gescheiterten
Neuladen den alten Wert: wer sich ausblendete, sähe ohne Netz weiter seinen
Platz. Deshalb `valueIfCurrent`.

### 16.12.2026, Rangliste und ein Stand je Konto (P10, E-100)

Die Rangliste steht im Profil, ein Tipp öffnet die Spielerkarte.
**Überraschend:** der Server listet auch Konten mit 0 Punkten, zum Start
hätten alle Gold. Und `ref.watch` auf das Konto schützt nicht vor fremden
Zahlen: Riverpod behält beim Neuladen den alten Wert. Münzen und Level
hängen jetzt am Konto als Schlüssel, auch eine späte Buchung landet beim
richtigen.

### 16.12.2026, Heimatort, Städtefarben, Windows-Sperre (P12b, F1, F2)

Der Heimatort geht nach der Anmeldung als Stadt-ID auf den Server, ohne
Auswahl geht nichts mit. Das Regal kennt zwölf Städte in beiden Sprachen.
**Überraschend:** die Sperre 1224 im Werkzeugtest trifft nicht nur das
Überschreiben, auch das Löschen kann scheitern; geholfen hat nur ein frisches
Verzeichnis je Änderung. Und die App zeigt 36 Trophäen, von denen nur 27
erreichbar sind (E-95, gehört zu P23).

### 16.12.2026, Städte-Blatt und Stadt-Intro (P42, P43)

Tipp auf den Stadtnamen öffnet „FACT gibt es in N Städten“, ein Neuling
bekommt bei der Ankunft je Stadt einmal eine Einladung zum Intro.
**Überraschend:** die Bilder der PWA stehen teils ohne den Nachweis da, den
ihre Lizenz verlangt (E-92, dort weiter offen), und Wien fehlt in ihrem
Blatt (E-90). Der Abgleich mit den Städtefarben der PWA ist seit Oktober
rot, und die CI kann es nicht merken (E-94, mit F2 behoben).
