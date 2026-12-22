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

**Zuletzt aktualisiert:** 22.12.2026, nach P22 bis P24, P54, P56 bis P58, P17 bis P21b, P25, P59, dem Abgleich P55, P60 bis P66, P44a bis P44d, P67 bis P75, P77, P81 bis P98, Go-live-Plan P80.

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
Das oberste offene Paket ist dran. Stand 22.12.2026: P72 bis P75, P77, P81 bis P98
sind gebaut. P91 macht den Datenbank-Stand
einspielbar: Dairen prüft gegen eine frische Datenbank und spielt alles in einem
Schritt ein. Offen in der Warteschlange: P41
(ORS-Schlüssel bei Dairen), P14b, P49. Was Dairen tun muss, steht englisch in `docs/handover/dairen-todo.md`; `AGENTS.md` führt sein
Codex dorthin. Diese Liste in jedem Paket mitpflegen. **Blockiert das Einreichen:**
Löschen per Mail reicht den Stores voraussichtlich nicht (E-258), P79 und D10 vorher.
Offen an Janek: Postfach support@ anlegen (die Domain hat keinen MX-Eintrag), Brevo
(J76), J78 bis J93 (Website-Adressen J81, Store-Texte J85, Sentry J87), Wortlaute
J41, J42, J60, J66, J68, J72, rechtliche Prüfung von
`docs/legal/`. **Der wichtigste Termin ist T0**: Backend live mit Inhalten und
Mailversand. Erst danach startet der Pflichttest bei Google (12 Tester, 14 Tage).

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

### 22.12.2026, Blocks aufheben und weniger Bewegung (P98)

Im Profil unter „Rechtliches & Konto“ steht „Blockierte Personen“, dort hebt man
Blocks auf (`get_my_blocks`, `unblock_user`, live erst mit D35). Bei Geschichten
steht nur der Titel, nie der Name. Danach laden Fakten oder Rangliste neu. Nahe
Ballons, Münzflug und drei weitere Stellen achten auf „Bewegung reduzieren“.
**Überraschend:** iOS meldet das als `reduceMotion`, `MediaQuery` liest nur
`disableAnimations`. Auf dem iPhone kam die Einstellung deshalb nirgends an
(E-273, behoben mit `AppReducedMotion`). Offen: E-275 bis E-277.

### 22.12.2026, Screenshots für beide Stores (P87)

`dart run tool/store_screenshots.dart` nimmt acht Bildschirme der echten App am
Emulator auf, Deutsch und Englisch, dazu Googles Feature-Grafik. Der Satz für
Google Play liegt im Repo, der für Apple ist ein Platzhalter bis zum ersten
iOS-Build. Nach T0 alles neu aufnehmen. Die Bilder haben Fehler gezeigt, die kein
Test sah: „Woche“ und „Gesamt“ standen untereinander (E-269, behoben).
**Überraschend:** unsere Karte zeichnet das Sperrengeschoss unter dem Marienplatz
als Gebäude auf den Platz (E-270).

### 22.12.2026, Stadtbilder mit der App (P95)

Die 16 Bilder der Stadt-Intros liegen in `assets/city/` (2,9 MB), kein Abruf bei
Wikimedia mehr. Kurznachweis auf dem Bild, ein Tipp öffnet den vollen, alle unter
Rechtliches, „Bildnachweise“. Bilder unter CC BY-SA werden nicht eingefärbt. Die
Nachweise pflegt die App in `city_pictures.dart`, nicht der Generator. München
(Karte 5), Rom und Weimar zeigen neue, gemeinfreie Bilder (J90). Schriften und
three.js stehen jetzt auf der Lizenzseite. **Überraschend:** `hint_media` käme aus
dem Netz ohne vollen Nachweis, sobald der Server Bilder liefert (E-268).

### 22.12.2026, Absturzberichte mit Sentry (P88)

`sentry_flutter` 10.9.0 hinter `lib/services/crash_reporting/` (Regel 30). Aus,
solange der Build keine `SENTRY_DSN` bekommt; nur EU-Adressen werden angenommen.
Berichte entstehen aus einer Liste erlaubter Felder, Texte werden bereinigt.
**Kein Build mit DSN an Nutzer, bis J87 (Einwilligung) geklärt ist.** iOS-Minimum
jetzt 15 (E-263). Anschrift im Impressum eingetragen (E-250), Titel „FACT:
Stadtgeschichten“ entschieden (J85). **Überraschend:** Sentry misst auf Android
auch ohne DSN Startzeiten und lässt den nativen Teil trotz Schalter an; beides
geht nur im Manifest aus (E-261, E-262).
