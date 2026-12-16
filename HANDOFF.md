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

**Zuletzt aktualisiert:** 16.12.2026, nach P12b, F1 und F2.

- **35 von 50 Schritten** stehen auf `[x]`: 1 bis 22, 25 bis 27, 31, 33 bis 37,
  39 und 45 bis 47. Davon sind **20, 22 und 31 nur lokal fertig.**
- **Sammeln, Münzen, Level und Sammlung kommen vom Server** (P07 bis P09b).
- **E9: die PWA vom 25.10.2026 ist der Zielstand.** Ihre Oktober-Änderungen
  sind P26 bis P44; Kamera, Texte, Ballon-Tipp mit „Weg zeigen“, Hook,
  Ankunftsregeln, Spielfigur, Tab-Leiste, Tutorial, Startbild, GPS-Zustände,
  Akte, Audio, Anmeldung und Profil (P26 bis P40) sind nachgezogen. Der Link
  aus der Passwort-Mail wartet auf D5.
- **Die Datenbank ist Dairens Schema** (ADR-011): vierzehn Migrationen in
  `supabase/migrations/`. Die ersten zwölf sind per md5 wortgleich mit dem
  Live-Projekt `ulnhwlynoecztcykbqtj`, **Hook und Städteliste sind dort noch
  nicht ausgespielt** (gemessen 16.12.2026, D2). Daten in `app` und `private`, `public` nur Views und
  RPCs als Vertrag. Die Live-Datenbank ist absichtlich leer.
- **CI:** Job `schema` baut die Migrationen von null (Gate 5), lintet (5b) und
  führt pgTAP aus (5c). Die Septemberarbeit ist gemergt (`f978c84`), 2897
  Tests grün; das September-Schema und ADR-010 sind verworfen.

## Als Nächstes

Die Reihenfolge steht in `docs/rebuild/queue.md` und wird nur dort gepflegt.
Das oberste offene Paket ist dran. Stand 16.12.2026 nach P12b: als Nächstes P10
(Rangliste). P41 wartet auf den Routendienst, P44 auf J3 und J4. Offene
Fragen: J3, J4 und J9 bis J21 an Janek (J13 und J20 vor der
Veröffentlichung), D2 bis D7 an Dairen, Wortlaut in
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

### 16.12.2026, die Stadt bekommt ein Zuhause (P11, P12)

`public.cities` liefert die freigeschalteten Städte, die Karte zeigt die
nächste an der Kartenmitte (höchstens 30 km), sonst „Unterwegs“. Die festen
„München“ in Karte und Jagd sind weg. **Überraschend:** die PWA bittet
außerhalb jeder Stadt dauerhaft um einen Standort, den sie längst hat
(E-89). Und die Registrierung schickt München mit, auch wenn niemand etwas
gewählt hat; das behebt P12b.

### 16.12.2026, Anmeldung und Profil (P40)

Verständliche Fehler mit Zeitlimit, Bildschirm für das neue Passwort,
Rückweg ins Profil, Schrift „Groß“. Abmelden löscht die Kontodaten am
Gerät. **Überraschend:** auch ein Abmelden durch den Server hätte Funde
aus dem Funkloch gelöscht, ganz ohne Abgleich. Jetzt fällt am Gerät nur
weg, was der Server bestätigt hat. Und `router.refresh()` hob das `pop`
nach der Anmeldung auf, man blieb angemeldet vor dem Formular stehen.

### 16.12.2026, Vorlesen mit der richtigen Stimme (P39)

Die Stimme folgt dem gesprochenen Text, nicht der App: ein deutscher Fakt
wird auch in der englischen App deutsch gelesen. Die beste Gerätestimme
wählt eine reine Funktion nach der Qualität, die das Gerät meldet.
Verlassen der Akte und Hintergrund beenden den Vortrag. **Überraschend:**
die Regel der PWA prüft nur den englischen Titel, ein halb übersetzter
Fakt läuft dort weiter mit englischer Stimme auf Deutsch (E-88). Und
`setLanguage` setzt auf iOS die gewählte Stimme zurück, die Reihenfolge
der Aufrufe ist also Teil der Lösung.
