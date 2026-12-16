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

**Zuletzt aktualisiert:** 16.12.2026, nach P48 und P50.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
- **E9: die PWA vom 25.10.2026 ist der Zielstand.** Ihre Oktober-Änderungen
  sind P26 bis P44; Kamera, Texte, Ballon-Tipp mit „Weg zeigen“, Hook,
  Ankunftsregeln, Spielfigur, Tab-Leiste, Tutorial, Startbild, GPS-Zustände,
  Akte, Audio, Anmeldung und Profil (P26 bis P40) sind nachgezogen. Der Link
  aus der Passwort-Mail wartet auf D5.
- **Die Datenbank ist Dairens Schema** (ADR-011): neunzehn Migrationen in
  `supabase/migrations/`. Die ersten zwölf sind per md5 wortgleich mit dem
  Live-Projekt `ulnhwlynoecztcykbqtj`, **die sieben vom 16.12. (Hook bis
  Rätsel-Lohn) sind dort noch nicht ausgespielt** (gemessen 16.12.2026, D2). Daten in `app` und `private`, `public` nur Views und
  RPCs als Vertrag. Die Live-Datenbank ist absichtlich leer.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c). Die Septemberarbeit ist gemergt (`f978c84`), 2897
  Tests grün; das September-Schema und ADR-010 sind verworfen.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. Stand 16.12.2026 nach P50: als Nächstes P51
(zwei kleine Funde) und P21 (Rätsel in der App), dann P22 bis P24. Die Teststadt ist gebaut und
wartet auf D2, D12 und Janeks Ja. P14b (Webseite zum Löschen) gehört nicht in
dieses Repo. Janek hat J1 bis J29 nach Empfehlung entschieden, offen sind J20
(Bilder der Stadt-Intros), J30, J31, J33, J37 und J38; was noch zu bauen ist, steht in P41 und P44.
An Dairen offen: D2 bis D15, Wortlaut in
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

### 16.12.2026, eine Tabelle für Kategorien, keine toten Knöpfe (P48, P50)

Farbe, Zeichen und Name hängen an `category_id`, für Karte, Akte und Reisebuch
in `fact_category.dart`. „Gruppe“ und Einladungscode sind bis zur Gruppen-Jagd
weg. **Überraschend:** die Themenwahl der Jagd wirkte nie, weil auch sie
deutsche Wörter mit Kennungen vergleicht (E-131). Die CI fiel einmal um, weil
Port 54322 auf dem GitHub-Rechner belegt war; die Ports sind jetzt reserviert.

### 16.12.2026, erster Durchlauf am Android-Emulator (P46)

20 Funde, 17 behoben (`docs/rebuild/p46-emulator.md`). **Überraschend:** fast
4000 grüne Tests sahen nicht, dass „Weg zeigen“ die App auf Android beendet
(E-109), denn in Tests läuft keine echte Karte. Eine abgebrochene Jagd sperrte
das Sammeln für immer (E-119). Wer an Karte, Standort oder Systemleisten
arbeitet, lässt es einmal im Emulator laufen. Anleitung steht im Dokument.

### 16.12.2026, Teststadt und Janeks Entscheidungen (P45, P47)

`supabase/teststadt/` lädt und entfernt eine Teststadt, nur von Hand. Das
Entfernen schaltet zwanzig Wächter in der eigenen Transaktion ab (D12). Rätsel
zahlen 10 Münzen, der Standort-Satz stimmt (E-85). **Überraschend:** der Text
„Hier gibt es FACT noch nicht“ stünde ohne Netz mitten in München, deshalb
erscheint er nur mit geladener Städteliste. Und P41 macht den Standort-Satz
wieder falsch, weil der Fußweg den Standort verschickt: dort mit ändern.

### 16.12.2026, Rätsel-Hinweise und zwei Grundsprachen (P15, P16)

Hinweise deckt der Server der Reihe nach auf, der Preis steht auf 0 (J30).
Veröffentlichen geht nur noch auf Deutsch und Englisch. **Überraschend:** vom
Altbestand erfüllen das 17 von 710 Fakten und kein einziges Rätsel (E-106).
München ist im Seed deshalb Entwurf, lokal zeigt nur Göttingen Ballons. Wer
etwas Kontobezogenes anlegt, muss `delete_my_account` in derselben Migration
erweitern, sonst wird pgTAP rot.

### 16.12.2026, Konto löschen (P14)

`delete_my_account()` löscht das Konto samt Login; Veröffentlichtes bleibt ohne
Personenbezug. Die Append-only-Wächter gelten für alle außer der Rolle
`fact_eraser` (D10). **Überraschend:** die PWA ruft eine Löschfunktion, die es
nie gab (E-103). Auth-Protokoll, Refresh-Tokens und `flow_state` hängen an
keinem Fremdschlüssel. Und ein fehlendes Profil beweist nicht, dass der Login
weg ist: „gelöscht“ steht nur da, wenn der Server es bestätigt.
