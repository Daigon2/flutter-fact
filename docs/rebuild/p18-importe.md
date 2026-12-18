# P18 Import-Zyklus

Stand 18.12.2026. Ein Umbau ohne neues Verhalten. Vorher importierten 82
Dateien unter `lib/` außerhalb von `lib/app/` etwas aus `lib/app/`, 233
Importzeilen. Jetzt ist es eine: `lib/main.dart`.

## Gemessen vorher

| Ziel in `lib/app/` | Importe |
|---|---|
| `theme/fact_typography.dart` | 68 |
| `localization/app_strings.dart` | 52 |
| `localization/localization_providers.dart` | 47 |
| `theme/fact_colors.dart` | 45 |
| `localization/app_language.dart` | 13 |
| `routing/app_routes.dart` | 6 |
| `localization/language_preference_store.dart` | 1 |
| `bootstrap.dart` | 1 (`lib/main.dart`) |

Drei Gruppen also: Theme, Strings, Navigation. Providers aus `lib/app/`, die
ein Feature wirklich braucht, gab es keine; der einzige Provider-Import war
`localization_providers.dart`, und der zieht mit den Strings um.

## Was wohin gezogen ist

| vorher | jetzt |
|---|---|
| `lib/app/localization/` (ganz, samt `generated/`) | `lib/core/localization/`, gleiche Dateinamen |
| `lib/app/theme/fact_colors.dart` | `lib/core/theme/colors.dart` |
| `lib/app/theme/fact_typography.dart` | `lib/core/theme/typography.dart` |
| `lib/app/theme/fact_theme.dart` | `lib/core/theme/app_theme.dart` |
| `test/app/localization/` | `test/core/localization/` |
| `test/app/theme/fact_colors_test.dart` | `test/core/theme/colors_test.dart` |
| `test/app/theme/fact_theme_tracking_test.dart` | `test/core/theme/app_theme_tracking_test.dart` |

Die Klassennamen (`FactColors`, `FactTypography`, `FactTheme`, `AppStrings`)
bleiben. `tool/generate_i18n.dart` schreibt jetzt nach
`lib/core/localization/generated/` und liest die Ergänzung dort; der
`--check` stimmt ohne Neuerzeugung, weil die erzeugten Dateien keinen eigenen
Pfad im Kopf tragen, nur die Importzeile, und die ist mitgezogen.

**Warum die Dateien umbenannt sind:** Regel 11 prüft Pfade unter `lib/core/`
auf Geschäftsbegriffe, und `fact` steht auf der Liste. Der Markenname FACT und
das Geschäftsobjekt Fakt sind für den Prüfer dasselbe Wort, also hieße
`lib/core/theme/fact_colors.dart` sofort Verstoß. Die Liste aufzuweichen wäre
die falsche Richtung; die Dateinamen tragen den Markennamen ohnehin ohne
Mehrwert.

**Was bleibt:** `lib/app/theme/app_text_scale.dart` liest
`features/settings/domain/text_size.dart`, und core darf kein Feature kennen
(Regel 11, `_coreBans`). Die Datei wird nur in `lib/app/` benutzt und braucht
den Umzug nicht.

**Ist das noch Technik?** Die Strings tragen Fakt-, Stadt- und Rätseltexte.
Regel 11 meint aber Geschäftsbegriffe als Code, nicht übersetzten Text: die
Nachschlagetabelle selbst kennt keine Regel, und `language_preference_store`
ist ein Vertrag ohne Speicher (der Adapter liegt weiter in
`features/settings/data/`). Das Paket hat genau diesen Umzug vorgegeben.

## Navigation: Rückrufe aus der Route

Sechs Seiten riefen typisierte Routen selbst auf. Das Muster gab es schon
(`DailyPage.onBackToMap`, `SplashPage.onAudioGuidePressed`): die Route in
`lib/app/routing/app_routes.dart` baut die Seite und reicht die Wege als
`VoidCallback` hinein. Die Strategie (`go`, `push`, `pushReplacement`) steht
damit dort, wo die Routen leben.

| Seite | neuer Parameter | Route |
|---|---|---|
| `ChallengesPage` | `onBackToMap` (Pflicht) | `ChallengesRoute` |
| `MapPage` | `onOpenFact(int)` (nullbar wie `onOpenDaily`) | `MapRoute` |
| `SplashPage` | `onDone`, `onOpenLogin`, `onOpenSignup` | `SplashRoute` |
| `LoginPage` | `onBackToStart`, `onDone`, `onOpenSignup` | `LoginRoute` |
| `SignupPage` | `onBackToStart`, `onDone`, `onOpenLogin` | `SignupRoute` |
| `NewPasswordPage` | `onDone` | `NewPasswordRoute` |

Pflicht, wo eine fehlende Verdrahtung ein toter Knopf wäre. `MapPage.onOpenFact`
ist nullbar wie seine Nachbarn: die Widget-Tests der Karte bauen sie ohne
Router, und vorher endete das Sammeln dort in „No GoRouter found“.

`context.canPop()` und `context.pop()` bleiben in den Seiten: das ist
go_router-Navigation ohne Route der App und kein Import aus `lib/app/`.

## Die Regel

Regel 27 in `docs/architecture/dependency-rules.md` und in
`tool/check_architecture.dart`: unter `lib/` importiert nichts außerhalb von
`lib/app/` etwas aus `lib/app/`, über den Paketpfad oder relativ.

- **Erlaubnisliste:** nur `lib/main.dart` (Einstiegspunkt), als Eintrag in
  `_appImportAllowList` mit Grund. Eine Ausnahme, die auf eine
  Owner-Entscheidung wartet, gibt es nicht.
- **Domäne und Kern** melden denselben Import schon über ihre
  Erlaubnislisten; Regel 27 schweigt dort, damit eine Zeile nicht zwei Sätze
  bekommt.
- **Tests und `tool/`** sind nicht erfasst: Tests der App-Komposition
  importieren sie legitim.

Proben in `test/tool/check_architecture_test.dart`, Gruppe „Regel 27“:
Feature über Paketpfad und relativ, core, services, keine Doppelmeldung in
der Domäne, und die Gegenproben `lib/main.dart`, `lib/app/` selbst und ein
Test.
