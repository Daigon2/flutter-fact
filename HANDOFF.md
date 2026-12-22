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

**Zuletzt aktualisiert:** 22.12.2026, nach P22 bis P24, P54, P56 bis P58, P17 bis P21b, P25, P59, dem Abgleich P55, P60 bis P66, P44a bis P44d, P67 bis P73, P91 bis P93, Go-live-Plan P80.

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
Das oberste offene Paket ist dran. Stand 22.12.2026: P72, P73, **P91**, P92 und P93 sind
gebaut. P91 macht den Datenbank-Stand einspielbar: Dairen prüft diesen einen PR
gegen eine frische Datenbank und spielt dann alles in einem Schritt ein. Als
Nächstes P94 bis P96, P74, P75, P77 und die Store-Pakete (Plan in
`docs/store/go-live.md`). Was Dairen tun muss, steht englisch in
`docs/handover/dairen-todo.md`; `AGENTS.md` führt sein Codex dorthin. Diese
Liste in jedem Paket mitpflegen. Janek hat am 21. und 22.12. J20, J30, J31,
J37 bis J39, J49 und J69 bis J77 entschieden: unter anderem Website
`www.fact-guide.com`, App-Kennung `com.factguide.app`, Sentry, Teilen, jeder
Fakt in jeder Sprache. Offen an Janek: J76 (Mailanbieter, Empfehlung Brevo),
J78 (Hinweis-Knopf), die Wortlaute J41, J42, J60, J66, J68, J72. **Der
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

### 22.12.2026, Redaktionsverträge für die Pipeline (P93)

Der Entwurfsweg nimmt jetzt Anreißer (1 bis 60 Zeichen), eine externe Kennung
gegen Doppel-Importe, Hinweise zum Rätsel und bei der Freigabe fehlende
Übersetzungen an, alles gegen `private.app_languages()` und ohne service_role.
Englische Vertragstabelle für Dairen in `docs/rebuild/p93-redaktionsvertraege.md`,
vier Festlegungen als D33. **Überraschend:** ein zweiter Import desselben Fakts
scheiterte bisher nicht klar, jetzt kommt `23505` mit der Fakt-ID im `detail`.

### 22.12.2026, Fakten archivieren (P92)

`archive_fact` für Redaktion und Admin, gebaut wie `publish_fact` (Version,
Grund, `audit_log`, wiederholbar). Archivierte Fakten verschwinden aus Karte,
Jagd, Rätseln und Daily; wer sie gesammelt hat, behält sie samt Münzen (J74)
und liest sie über `get_my_archived_facts` (J79, App-Teil P96). **Überraschend:**
Daily-Geschichten zu archivierten Fakten blieben im Feed stehen (E-214), und der
Stadtfortschritt hätte dem Sammler den Fakt wieder abgezogen (E-215).

### 22.12.2026, Einspielbarer Datenbank-Stand (P91, P76)

Die nie ausgespielten Migrationen sind an Ort und Stelle umgebaut: die
Lösch-Migration ist leer, `fact_eraser` gibt es nicht mehr, die Sprachregel
steht einmal in `private.app_languages()`, `validate_puzzle` weist
Lösungsmarker ab, Hinweise sind gratis und senken den Rätsel-Lohn 10, 7, 4, 1
(J30, neue Migration `20261222090000`). **Überraschend:** ohne die alte Rolle
meldet der Lint 15 Mal „permission denied“, das Gate bleibt trotzdem grün
(E-211); und der Hinweis-Knopf der App sagt noch „kostenlos“, obwohl er jetzt
Münzen am Lohn kostet (J78).

### 22.12.2026, „Konto löschen“ ehrlich und Entscheidungsrunde (P73)

Bis Dairens neuer Löschweg steht, ruft „Konto löschen“ den Server nicht mehr,
sondern erklärt den Weg per E-Mail an `support@fact-guide.com` und öffnet eine
vorbereitete Mail. Der Schalter `inAppAccountDeletionLive` holt den alten Weg
mit einer Zeile zurück. Dazu Dairens Liste und `AGENTS.md`, von einem Prüfer
gegengelesen. **Überraschend:** „Alles außer der Lösch-Migration einspielen“
geht nicht, weil `puzzle_hints` auf deren Rolle `fact_eraser` aufbaut; und der
eingebaute Mailversand von Supabase erreicht nur Teammitglieder, Tester
bekämen keine Bestätigungsmail.

### 21.12.2026, Datenschutz-Link und Go-live-Plan (P72, P80)

`url_launcher` 6.3.3 gepinnt hinter dem Port `LinkOpener`; die
Datenschutzerklärung öffnet aus Registrierung und Profil, ohne Browser kommt
eine Meldung mit Adresse (J68). Dazu `docs/store/go-live.md` aus zwei Prüfungen
der aktuellen Store-Regeln. **Überraschend:** beide Stores verlangen Melden und
Blockieren für Geschichten und Ranglisten-Namen, die Moderation vor der
Veröffentlichung reicht nicht (P84); und Apple nimmt ein Kleingewerbe nur als
Person an, Handelsnamen gar nicht.
