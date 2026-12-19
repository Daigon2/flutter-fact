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

**Zuletzt aktualisiert:** 18.12.2026, nach P22 bis P24, P54, P56 bis P58, P17 bis P21b, P25, P59, dem Abgleich P55, P60 bis P66, P44a bis P44d.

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
Das oberste offene Paket ist dran. Stand 19.12.2026 nach P66: der Abgleich mit der
Web-App (P55, `p55-abgleich.md`) und alle Pakete daraus sind erledigt. Der Kiosk ist damit
fertig; P41, P14b und P49 hängen an Fragen. Die Teststadt ist gebaut und
wartet auf D2, D12 und Janeks Ja. P14b (Webseite zum Löschen) gehört nicht in
dieses Repo. Janek hat J1 bis J29 nach Empfehlung entschieden, offen sind J20
(Bilder der Stadt-Intros), J30, J31, J33, J37 bis J39, Texte zu J41 und J42, dazu J49 (Teilen, braucht ein neues Paket) und die Texte zu J60; was noch zu bauen ist, steht in P41 und P44.
An Dairen offen: D2 bis D27, Wortlaut in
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

### 19.12.2026, Spur, Funkeln, Einband und Sticker (P44d)

Spur als Kartenlinie unter den Ballons (nur im Speicher, nie gesendet), Funkeln
beim Sammeln (nicht bei „Bewegung reduzieren“), Einband und Sticker im
Reisebuch; jede Kiosk-Kategorie zeigt wieder die Unterzeile der PWA.
**Überraschend (E-189):** das Leinen der PWA ist nach ihrem eigenen Abdunkeln
nicht lesbar (3,7 : 1), jetzt `#615B4F` (J62); der Leser hatte nie eine
Kontrastprüfung (E-190, offen).

### 19.12.2026, Gekauftes an Figur und Profil (P44c)

`setOutfit` in `assets/avatar/tourist-character.js` nachgebaut: die Figur trägt das
Angezogene auf der Karte und in der 3D-Anprobe; Rahmen und Titel im Profil, Titel
in der eigenen Ranglistenzeile. Spur, Funkeln, Einband und Sticker in P44d.
**Überraschend (E-187):** die PWA zieht dem Großkopf-Entdecker gar nichts an, sie
färbt nur seine eigenen Teile um. Das JS prüft nur ein Node-Rauchtest, am Gerät
ist der Sitz der Teile nicht gesehen.

### 19.12.2026, Kiosk in der App (P44b)

Route `/kiosk`: Kauf mit Serverpreis und wiederholbarer Operation, Anziehen,
Anprobe in 2D, Hinweis auf Level-Münzen je Konto. **Überraschend:** die 3D-Figur
kann keine Kleidung tragen (kein `setOutfit`), Gekauftes ist deshalb noch nirgends
zu sehen; dafür P44c und der Hinweis aus J60. Gäste haben keine Sitzung und
sehen einen Katalog aus dem Bundle, den ein Test an die Migration bindet (D30).

### 19.12.2026, Kiosk und Level-Münzen in der Datenbank (P44a)

Migration `20261219090000_kiosk_level_rewards.sql`: Katalog mit den Preisen der
PWA, `buy_cosmetic_item` (Serverpreis, Sperre je Konto, idempotent),
`get_kiosk`, `get_my_level_rewards`; Level-Münzen je Level genau einmal über
einen Trigger auf `progress_totals`, mit Nachzahlung. 734 pgTAP-Tests.
**Überraschend:** die Levelkurve gab es bisher nur in der App; die PWA zahlt
Level-Münzen je Browser (E-179). D28, D29 an Dairen.

### 19.12.2026, Geschichten einreichen ohne Foto (P66)

Feature `creator` mit Route `/creator`, „Meine Geschichten“ und Hinweis im Profil;
Entwurf und Operationskennungen je Konto am Gerät, damit ein erneuter Tipp kein
Doppel erzeugt. **Überraschend:** die Freigabe auf dem Server kann eine
eingereichte Geschichte praktisch nie veröffentlichen (D27). Und die
Kontrastprüfung maß unsichtbaren Text gegen die Tab-Leiste (E-178), jetzt behoben.
