# P20 Prüfer ergänzen

Stand 18.12.2026. Drei neue Prüfungen, alle als Teil von `flutter test`, dazu
ein behobener Fund (E-155) und zwei Fragen (J45, J46).

## 1. i18n-Scan

`test/core/localization/i18n_scan_test.dart` liest jede Dart-Datei unter
`lib/` (ohne `lib/core/localization/`) mit einem kleinen Lexer
(`test/support/dart_string_literals.dart`, eigener Test daneben). Der Lexer
kennt Kommentare, rohe und dreifache Strings, Interpolation und den
innersten offenen Aufruf. `package:analyzer` liegt nur transitiv im Baum; ihn
direkt zu importieren wäre ein neues Paket.

Die Widgets lesen Texte nicht über `t('…')`, sondern über
`strings.text('…')`, `strings.plural('…', n)` und `strings.textList('…')`,
oft auch über Felder wie `labelKey` und `nameKey`. Deshalb prüft der Scan
**jedes Literal, das wie ein Schlüssel aussieht** und dessen erster Teil ein
bekannter Bereich ist (`fact.`, `wallet.` und so weiter), egal wo es steht.
Drei Tests:

1. Jeder solche Schlüssel hat einen Text in DE **und** EN, in den erzeugten
   Tabellen oder in der Ergänzung. Für `plural` zählt `key.one` plus
   `key.other`. Ausgenommen sind Ereignisnamen für Fehlermeldungen
   (`origin: 'app.city.intro_seen'`, `…Event = '…'`): die sehen aus wie
   Schlüssel, sind aber keine. Gemessen waren das 38 der 51 ersten Treffer, die übrigen 13 waren
   Plural-Schlüssel.
2. Jede Vorlage wie `'medal.name.${key}'` trifft mindestens einen Schlüssel,
   und in beiden Sprachen dieselben. Gemessen: sieben Vorlagen, alle in
   Ordnung. `fact.{}.{}` ist der Name eines Ballonbilds und steht mit Grund
   in der Ausnahmeliste.
3. Kein Oberflächentext als Literal in `presentation/` und `lib/app/`:
   gemeldet wird ein Literal mit Umlaut, ß oder einem häufigen deutschen Wort
   und jedes Literal direkt in `Text(`, `label:`, `tooltip:`, `hint…:`,
   `title:`, `semanticsLabel:` und ähnlichen. Nicht gemeldet werden Texte in
   `assert`, `StateError`, `FormatException` und anderen Aufrufen, die nur
   Entwickler lesen. Erlaubt sind acht Literale mit Begründung: viermal die
   Marke „FACT“, die vier Beschriftungen der Sprachwahl (jede Sprache heißt
   in ihrer eigenen) und „FACT konnte nicht starten“, das nur ein Build ohne
   `--dart-define` zeigt. Eine Ausnahme ohne Treffer macht den Test rot,
   die Liste kann also nur schrumpfen.

**Gemessen: kein fehlender Schlüssel, kein hartes Deutsch.** Auch die
englische Tabelle enthält kein Deutsch; gleich lautende Werte in DE und EN
sind Lehnwörter und Städtenamen („Coins“, „Level {n}“, „Passau“). Die
Mutationsprobe mit einer Wegwerfdatei (`'fact.gibtEsNicht'`,
`'medal.quatsch.$x'`, `'Schließen'`) machte alle drei Tests rot, ein
Plural-Schlüssel blieb zu Recht still.

Was der Scan nicht sieht: Schlüssel, die erst zur Laufzeit zusammengesetzt
werden, ohne als Vorlage im Code zu stehen, und deutsche Texte ohne Umlaut
und ohne eines der Wörter der Liste außerhalb der genannten Argumente.

## 2. Barrierefreiheit auf den Hauptseiten

`test/support/accessibility.dart` prüft mit `expectMeetsGuidelines` die vier
Richtlinien von `flutter_test` und meldet alle Verstöße auf einmal. Neue
Tests, je in der bestehenden Testdatei mit deren Aufbau:

| Seite | Test |
|---|---|
| Karte | `map_page_test.dart`, „Aufbau / Barrierefreiheit der Bedienelemente (P20)“ |
| Akte | `fact_page_test.dart`, „Der Lesekern steht / Barrierefreiheit (P20)“ |
| Reisebuch | `collection_page_test.dart`, „Barrierefreiheit: Kopfkarte und Regal (P20)“ |
| Profil | `profile_page_test.dart`, Gast und angemeldet |
| Daily | `daily_page_test.dart`, Frage und aufgelöste Karte |
| Anmeldung | `login_page_test.dart`, „Barrierefreiheit (P20)“ |

Gemessen vor jeder Änderung:

- `labeledTapTargetGuideline`: überall grün.
- `iOSTapTargetGuideline` (44 Pixel): rot nur auf der Anmeldung. Behoben,
  E-155.
- `androidTapTargetGuideline` (48 Pixel): zusätzlich rot auf Karte
  (Standort-Knopf), Akte (Zurück, Merken) und Profil (DE/EN, Normal/Groß),
  alle 44 Pixel wie in der PWA. Frage J46, bis dahin ausgesetzt.
- `textContrastGuideline`: rot auf allen sechs Seiten, rund fünfzig Texte,
  Verhältnisse von 1,3 bis 4,2 statt 4,5. Ursache sind die Farbtöne der PWA
  (`ink3`, Rot und Gold als Schrift, Weiß auf Rot). Frage J45, bis dahin
  ausgesetzt.

Die ausgesetzten Prüfungen stehen an **einer** Stelle,
`guidelinesAwaitingDecision`, mit Verweis auf die Frage. Ist sie
entschieden und gebaut, fliegt die Zeile heraus.

## 3. Fakes nach `test/support/`

Gesucht: dieselbe Klasse in zwei oder mehr Testdateien. Verschoben wurden
nur gleichwertige Fassungen, mechanisch per Skript (Klasse löschen,
Verwendungen umbenennen, Import setzen):

| Neu in `test/support/` | ersetzt | Dateien |
|---|---|---|
| `recording_diagnostic_sink.dart` | `RecordingSink`, `_RecordingSink`, `RecordingDiagnosticSink` | 14 |
| `fake_location.dart` (schon da) | `FakeLocationService`, `_FakeLocationService` | 6 |
| `in_memory_pkce_storage.dart` | `_InMemoryPkceStorage` | 6 |
| `test_clock.dart` | `TestClock`, `_TestClock` | 4 |
| `fake_notifiers.dart` | `_SignedOutSession`, `_SeededHuntRunNotifier`, `ProbeProximity` | je 2 |

Dabei fiel auf: `fact_repository_provider_test.dart` importierte seine
Senke aus einer anderen Testdatei (`supabase_fact_repository_test.dart`).
Das geht jetzt über `test/support/`. `shared_preferences_key_value_store_test.dart`
hielt seine Senke bewusst lokal, „ein geteiltes Doppel wäre ein zweiter Ort,
an dem sich das Verhalten ändern kann“. Der Auftrag von P20 geht vor; die
geteilte Senke tut nichts außer mitschreiben.

Nicht verschoben, weil die Fassungen sich wirklich unterscheiden:
`FakeMapHost` (vier Fassungen), `RecordingSpeechService` (drei),
`RecordingOverlayDriver`, `FakeCameraDriver`, `RecordingFactRepository` und
der `FakeLocationService` in `user_location_providers_test.dart` (zählt
Abonnements). Zusammenlegen hieße Tests umschreiben.

## Offen, als P57 vorgeschlagen

Gebaut mit P57 am 18.12.2026, siehe `docs/rebuild/p57-kontrast.md`. Die
Kontrastprüfung ist dabei durch eine eigene ersetzt worden, weil die aus
`flutter_test` mit echten Schriften selbst `ink2` durchfallen ließ.


- J45 bauen: Textfarben, danach `textContrast` wieder einschalten.
- J46 bauen: Tippflächen auf 48, danach `androidTapTarget` wieder
  einschalten.
- Benutzername und Stadtwahl der Registrierung haben eigene Eingabefelder
  (`UsernameField`, `CityPicker`) mit derselben Bauweise wie vor E-155. Die
  Registrierung gehörte nicht zu den sechs Seiten; dort ebenfalls messen.
