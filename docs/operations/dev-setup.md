---
id: OPS-DEV-SETUP
status: accepted
owner: operations
scope:
  - setup
load_when:
  - setup
  - device_run
  - migration
---

# Rechner einrichten und Befehle

Stand 15.12.2026. Alles hier ist **maschinenabhängig** und steht deshalb nicht
im Code. Bis zum 15.12.2026 stand es in `HANDOFF.md`; der alte Wortlaut liegt
in `docs/protocol/2026-08-bis-12.md`.

## Flutter-SDK

Auf Janeks Rechner unter `C:\flutter-fresh\bin\`, seit 15.12.2026 im
Benutzer-PATH (der Dart-MCP-Server des Flutter-Plugins braucht `dart`). Der
tote Eintrag `C:\flutter\flutter\bin` ist entfernt. Auf einem anderen Rechner den eigenen Pfad
einsetzen. Geprüft mit **Flutter 3.44.1 / Dart 3.12.1**, derselbe Stand wie in
`.github/workflows/gates.yml`. Wer ihn hebt, hebt ihn an beiden Stellen.

`dart analyze` statt `flutter analyze`, wenn das Flutter-Werkzeug hängt. In
einem frischen Worktree zuerst `flutter pub get`, sonst meldet der Analyzer
„Target of URI doesn't exist" für jede Datei.

## Nicht aus einem OneDrive-Pfad bauen

Der AOT-Compiler bricht an Nicht-ASCII-Verzeichnisnamen. Das Repository liegt
deshalb unter `C:\dev\flutter-fact`. Anderswo: kurzer ASCII-Pfad.

## Pfad zur PWA

Der i18n-Generator und `generate_curated_data` lesen die PWA im Lese-Repo:

```
dart run tool/generate_i18n.dart --source <pfad-zu>/02_Frontend/app
```

oder die Umgebungsvariable `FACT_PWA_APP_DIR`. Ohne beides bricht das Skript
mit Exit-Code 2 und einer Anleitung ab. Ohne PWA-Zugang lässt sich trotzdem
arbeiten, die erzeugten Dateien sind versioniert.

## Supabase für die App

URL und publizierbarer Schlüssel kommen über `--dart-define`, im Repository
steht kein Wert:

```
flutter run --dart-define-from-file=env.json
```

`env.json` steht in `.gitignore` und wird nie committet. Ohne die Datei zeigt
die App die Startfehler-Seite. Das Live-Projekt `ulnhwlynoecztcykbqtj` ist
absichtlich leer. Die löschbare Teststadt aus E4 kommt dort
nicht hinein: seit D12 (21.12.2026) laufen `laden.sql` und `entfernen.sql` nur
über `pruefen.sh` an der lokalen oder der CI-Datenbank
(`docs/rebuild/p45-teststadt.md`).

## Neue Teile einschalten (P124)

Alles, was nach v1 kommt, hat einen Schalter und ist ab Werk aus. Alles an, in der
PowerShell und in der Bash gleich:

```
flutter run --dart-define-from-file=env.json "--dart-define=NEW_FEATURES=all"
```

Einzeln geht es mit einer Liste, `"--dart-define=NEW_FEATURES=then-and-now,comments"`. Die
Anführungszeichen schützen das Komma. Die Namen: `walking-tour`, `rally`, `creator-photo`,
`picture-puzzles`, `then-and-now`, `comments`, `ai-guide`. Ein falscher Name bricht den Start
im Debug-Build mit einer Meldung ab; in der fertigen App bleibt die Funktion nur aus.
`flutter test` läuft ohne die Angabe, Tests schalten über `newFeaturesProvider`.

Wie ein neuer Teil an seinen Schalter kommt, steht in `lib/app/new_features/new_features.dart`.

## Datenbank lokal (Docker)

Docker Desktop ist auf Janeks Rechner seit dem 15.12.2026 installiert. **Nach
der WSL-Installation braucht es einen Neustart**, sonst startet Docker nicht.
Die Supabase-CLI ist festgenagelt wie in CI:

```
npx supabase@2.116.0 db start
npx supabase@2.116.0 db reset
npx supabase@2.116.0 test db
```

`db reset` baut alle Migrationen aus `supabase/migrations/` neu auf,
`test db` führt die pgTAP-Tests aus `supabase/tests/database/` aus. Regeln für
Migrationen: ADR-011. Die Live-Datenbank wird nie direkt verändert, das
Supabase-MCP nur lesend benutzt.

### Port 54322 gesperrt

Bricht `supabase start` mit „ports are not available … 0.0.0.0:54322“ ab, hat Windows den Bereich
für sich reserviert, am 23.12.2026 etwa 54284 bis 54383. Nachsehen:

```
netsh int ipv4 show excludedportrange protocol=tcp
```

Die Bereiche wechseln, ein Neustart des Rechners kann sie verschieben. Ohne Neustart hilft ein
anderer Bereich: in `supabase/config.toml` alle Ports `543xx` auf freie wie `544xx` ändern und
`project_id` umbenennen, etwa in `fact-lokal`, damit die vorhandene lokale Datenbank unberührt
bleibt. **Diese Änderung nicht committen.** Die App braucht dann `http://127.0.0.1:54421` als
Adresse, die Teststadt-Prüfung `FACT_DB_CONTAINER=supabase_db_fact-lokal`. Danach
`supabase stop` und `git checkout -- supabase/config.toml`.

## Android-Build: `JAVA_TOOL_OPTIONS`

`Selector.open()` scheitert auf diesem Rechner, weil Java einen
Unix-Domain-Socket unter `AppData` anlegen will. Die Meldung „Unable to
establish loopback connection" klingt nach Netzwerk, ist es aber nicht.
Forensik in `REBUILD_STATUS.md`, „Der Android-Build-Blocker, forensisch".
Umgehung ohne Administratorrechte:

```
[Environment]::SetEnvironmentVariable('JAVA_TOOL_OPTIONS', '-Djdk.net.unixdomain.tmpdir=C:\gtmp', 'User')
```

Wirkt in jedem neu gestarteten Programm. `C:\gtmp` muss existieren. Die Zeile
`Picked up JAVA_TOOL_OPTIONS: ...` auf der Fehlerausgabe ist normal.

## Die Gates

Vor jedem Commit, alle mit Exit-Code 0, **ohne** `| tail` dahinter (die Pipe
maskiert den Exit-Code, das hat hier schon zweimal ein rotes Gate grün
aussehen lassen):

```
dart format --output=none --set-exit-if-changed lib test tool
dart analyze --fatal-infos
dart run tool/check_architecture.dart
flutter test
```

`lib test tool` statt `.`, weil `dart format .` an Gradle-Pfaden in `build/`
jenseits der Windows-Längengrenze abstürzt. Ohne `--output=none` formatiert
das Gate Dateien um, auch die eines parallel laufenden Agenten.

Drift der erzeugten Dateien, lokal, weil CI keinen Zugang zur PWA hat:

```
dart run tool/generate_i18n.dart --check
dart run tool/bake_map_style.dart --check
dart run tool/generate_curated_data.dart --check
```

Erzeugten Code neu bauen: `dart run build_runner build`, dann
`dart run tool/generate_i18n.dart`. Erzeugte Dateien sind versioniert.

Was CI zusätzlich prüft (Job `schema`, Gate 5, 5b, 5c) und was nicht, steht in
`docs/engineering/quality-gates.md`.

## Emulator

Nach dem Schlaf des Rechners ist die Grafikschicht des Hosts mehrfach
kaputtgegangen (weiße Fläche, Absturz in `libgfxstream_backend.dll`, auch mit
`-gpu swiftshader_indirect`). Dann hilft nur ein Neustart des Rechners. Gruppen
auf der Karte lassen sich am Emulator antippen, wenn man die Standortfreigabe
verweigert: ohne Position bleibt die Karte in der Stadtübersicht. Einzelheiten
im Archiv.
