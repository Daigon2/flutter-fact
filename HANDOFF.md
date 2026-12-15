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

**Zuletzt aktualisiert:** 15.12.2026 nachts, nach P27a.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
  Gast-Funde gehen beim Anmelden ins Konto über (J2). Merken wartet auf
  seinen Knopf (P09c).
- **E9: die PWA vom 25.10.2026 ist der Zielstand.** Die Oktober-Änderungen
  stehen als P26 bis P44 in der Warteschlange; Kamera (P26), Texte (P37)
  und der Ballon-Tipp (P27a) sind nachgezogen.
- **Die Datenbank ist Dairens Schema** (ADR-011): zwölf Migrationen in
  `supabase/migrations/`, per md5 wortgleich mit dem Live-Projekt
  `ulnhwlynoecztcykbqtj`. Daten in `app` und `private`, `public` nur Views und
  RPCs als Vertrag. Die Live-Datenbank ist absichtlich leer.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c). Die Septemberarbeit ist gemergt (`f978c84`), 2897
  Tests grün; das September-Schema und ADR-010 sind verworfen.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. Stand 15.12.2026 nachts: als Nächstes
P27b (Knopf „Einsammeln“/„Weg zeigen“ im Ballon-Tipp), danach P27c und P29.
Offene Fragen an Janek J1 bis J8 sind nach Empfehlung gebaut oder
zurückgestellt, Wortlaut in `docs/rebuild/fragen.md`. Docker läuft;
`npx supabase@2.116.0 db start` und `… test db` gehen lokal.

Zwei Fragen an Dairen blockieren nichts, prägen aber den Ablauf (Wortlaut in
`docs/rebuild/fragen.md`): D1 Testprojekt wieder starten, D2 ob die
GitHub-Integration `main` automatisch live deployt. Bis D2 beantwortet ist, gilt
jeder Datenbank-PR so, als ginge er beim Merge sofort live.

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
  Exit-Codes, PR nach `main`, CI grün abwarten. **Janek merged** (E6); die
  frühere Regel „Grün heißt hochladen" gilt nicht mehr.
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

### 15.12.2026 nachts, die PWA ist weitergelaufen (P09 bis P27a)

Münzen, Level und Sammlung kommen vom Server, jedes Konto hat seine eigene
Liste. Dann der Abgleich mit der PWA vom Oktober (E9). **Überraschend:**
der Textgenerator las zwei von neun Textdateien der PWA, 714 statt 2514
Texte. Und der neue Ballon-Tipp zeigt einen Hook, den kein einziger Fakt
hat; jeder Ballon zeigt deshalb denselben Satz (J8). Der ORS-Schlüssel steht
in der PWA im Klartext (J7).

### 15.12.2026, Sammeln bucht auf dem Server (P07, P08)

Die Karte schickt jedes Sammeln eines Kontos an `collect_fact`, erst unter
50 m und bei GPS bis 30 m (E2). **Überraschend:** der Münzflug zeigte „+10“
als angebliche Server-Zahl; Dairens Regel `discover` schreibt 50 gut, ein
Test bindet sie jetzt an die Migration. Und offline nützt keine
Warteschlange: der Server nimmt eine Messung nur 30 s an.

### 15.12.2026, die Registrierung hätte am letzten Schritt versagt (P03 bis P06)

Seed aus dem Altbackup (20 Fakten, 35 Rätsel) läuft durch alle Guards von
Dairens Schema; pgTAP mit 38 Zusicherungen grün, lokal und in CI. Der
Spaltenvertrag prüft den Mapper gegen die View aus den Migrationen.
**Überraschend:** die App schrieb den Benutzernamen per `update` in
`profiles`, das im neuen Schema eine reine Lese-View ist. Jede Registrierung
wäre nach dem Anlegen des Kontos mit 42501 abgebrochen, und kein Test hat es
gemerkt, weil alle gegen das alte PWA-Schema gebaut waren. Jetzt
`set_username`. Zweitens: `public.wallet_balance` zeigt jedem Konto immer
eine eigene Zeile (left join), auch ohne Buchung.

### 15.12.2026, die Doku zeigt wieder auf das richtige Schema (P02)

Diese Datei ist von 2405 auf unter 150 Zeilen geschrumpft, der alte Text liegt
im Archiv. Neu: `docs/rebuild/steps.md` (eine Zeile je Schritt mit
Server-Schnittstelle), ADR-011, die Entscheidungen E1 bis E8 in
`docs/decisions/open-decisions.md`. ADR-010, die Dairen-Übergabe vom 03.09.
und die alten Reparatur-Migrationen tragen ein Banner „historisch".
**Überraschend:** die alte Übergabe meldete „35 von 50" und zählte dahinter
nur 33 auf, 18 und 47 fehlten. Und `REBUILD_STATUS.md` nannte Schritt 19 im
Text offen, zehn Zeilen über einem `[x]`. Beides berichtigt.

### 15.12.2026, die Septemberarbeit kommt nach Hause, und das Schema ist Dairens

Merge `f978c84` bringt die Schritte 18, 20, 22, 25, 26, 31 und 45 bis 47 nach
`main`; 2897 Tests grün. Die zwölf Migrationen der Live-Datenbank liegen jetzt
im Repository (`b551c6c`), Gate 5 baut sie in CI von null und prüft sie mit
pgTAP (`a108a79`). Das eigene September-Schema (acht Migrationen,
`zusicherungen.sql`) ist verworfen. **Überraschend:** eine Repo-Migration lief
von null gar nicht durch (`revoke … to` statt `from` in `discovery_rewards`),
und niemand hatte es bemerkt, weil nie jemand von null aufgebaut hatte. Und:
35 Schritte sind „fertig", aber kein einziger schreibt auf den Server.

### 21.–23.10.2026, Dairen baut die Datenbank neu

Nicht in diesem Repository entstanden, hier nachgetragen. Dairen hat im
Projekt `ulnhwlynoecztcykbqtj` ein eigenes Schema gebaut (`app`, `private`,
Rolle `fact_runtime`, `public` als Vertrag) und es am 09.–12.12.2026 um
Belohnungsarten, Daily, Rätselkatalog, Redaktionsentwürfe,
Kontoeinstellungen und eigene Einreichungen erweitert. ADR-010 war
damit gegenstandslos, bevor es angenommen wurde.
