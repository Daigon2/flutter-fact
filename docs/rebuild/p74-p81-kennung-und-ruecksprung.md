# P74 und P81: App-Kennung und Passwort-Rücksprung

Stand 22.12.2026. Grundlage: J71 (Janek, Kennung `com.factguide.app`), D5
(Dairen, Antwort vom 21.12.2026 in `docs/rebuild/antworten-dairen-2026-12-21.md`:
eigenes Schema in Ordnung, exakte URL in Supabase eintragen, mit echter
Test-Mail auf Android und iOS prüfen). Register: E-228 bis E-231. Kein SQL, kein
neues Paket.

## P81: eine Kennung

| Stelle | vorher | jetzt |
|---|---|---|
| Android `applicationId` und `namespace` (`android/app/build.gradle.kts`) | `de.factapp.fact_app` | `com.factguide.app` |
| Kotlin-Paket der `MainActivity` | `de/factapp/fact_app/MainActivity.kt` | `android/app/src/main/kotlin/com/factguide/app/MainActivity.kt` |
| iOS `PRODUCT_BUNDLE_IDENTIFIER`, Runner (Debug, Release, Profile) | `de.factapp.factApp` | `com.factguide.app` |
| iOS RunnerTests (drei Konfigurationen) | `de.factapp.factApp.RunnerTests` | `com.factguide.app.RunnerTests` |
| Schema des Rücksprungs | Vorschlag `de.factapp.fact` (D5) | `com.factguide.app` |

Der `namespace` durfte mit, weil nichts außer der `MainActivity` im alten Paket
lag: kein `R`-Import, keine Manifest-Referenz mit vollem Namen
(`.MainActivity` ist relativ). Die Datei ist verschoben, ihr Inhalt bis auf die
Paketzeile gleich, der Kanal `fact/time_zone` (P64) unverändert.

Der Dart-Paketname `fact_app` in `pubspec.yaml` bleibt. Er ist keine
Store-Kennung, nur der Name in `package:fact_app/...`, und ihn zu ändern hieße,
jede Importzeile im Projekt anzufassen.

Was nach der Umstellung noch eine alte Kennung nennt, sind nur Dokumente, die
Geschichte beschreiben: D5 und J71 in `docs/rebuild/fragen.md`, die
Antwortdateien vom 21.12.2026, Schritt 1 in `REBUILD_STATUS.md` (dort mit
Hinweis auf P81). In `android/`, `ios/`, `lib/`, `test/`, `tool/`,
`supabase/` und `.github/` steht keine mehr; `test/app/app_id_config_test.dart`
sucht in `android/` und `ios/` danach.

Folge für Geräte: eine schon installierte Testversion mit alter Kennung ist für
Android und iOS eine andere App. Sie bleibt neben der neuen liegen und muss von
Hand gelöscht werden; ihre Anmeldung und ihr Gerätespeicher gehen nicht mit.

## P74: der Weg der Mail

1. **„Vergessen?“** steht wieder am Passwort-Label der Anmeldung, wie in der
   Quelle (`screen-auth.jsx:553-571`, `:624-625`). Ohne Adresse kommt
   `login.errResetNoEmail`, beim Senden steht `login.sending` als reiner Text,
   danach der grüne Kasten `login.resetSent`. Alle drei Texte kommen aus der
   PWA.
2. `AuthRepository.requestPasswordReset` ruft `resetPasswordForEmail` mit
   `redirectTo: com.factguide.app://passwort-neu`. `supabase_flutter` legt
   dabei den PKCE-Code-Verifier auf diesem Gerät ab.
3. Die Mail führt über Supabase zurück auf
   `com.factguide.app://passwort-neu?code=…`. Android (`intent-filter` mit
   `VIEW`, `DEFAULT`, `BROWSABLE`, Schema und Host) und iOS
   (`CFBundleURLTypes`) öffnen damit die App. Flutters eigene Link-Behandlung
   ist auf beiden Plattformen aus (`flutter_deeplinking_enabled`,
   `FlutterDeepLinkingEnabled`), damit der Router die Adresse nicht als Route
   zu öffnen versucht (E-231).
4. `supabase_flutter` liest den Link über `app_links` und fragt
   `detectSessionInUriPredicate`, ob es ihn eintauschen soll. Dort sitzt
   `PasswordResetLinkInbox.offer` (`lib/features/identity/data/`): es legt den
   Rücksprung ab und sagt immer „nein“. Beim Kaltstart kommt der Link schon
   während `Supabase.initialize`; der Briefkasten hält ihn, bis jemand zuhört.
5. `SupabaseAuthRemoteDataSource.passwordResetLinkFailures` löst jeden Link
   selbst über `getSessionFromUrl` ein. Erfolg meldet GoTrue als
   `PASSWORD_RECOVERY`; ab da gilt der Weg aus P40: `passwordRecoveryProvider`
   wird `true`, die Weiche schickt auf `/new-password` (`NewPasswordRoute`,
   typisiert), dort wird gespeichert oder „Später“ gewählt.
6. Ein Fehlschlag kommt als `AuthFailure` an `passwordResetLinkFailureProvider`.
   Der Router hört darauf und öffnet `LoginRoute`, die Fehlerbox nennt den
   Grund. Die Meldung ist mit der ersten Handlung verbraucht (neue Mail,
   Anmelden, Zurück).

Kein Widget spricht mit Supabase: Seite, Notifier und Router sehen nur
`AuthRepository` und Domänenfehler. Die Supabase-Teile stehen in der
Datenquelle und, für den Briefkasten, in `bootstrap.dart` und
`supabase_initializer.dart`.

### Warum der Link nicht vom SDK eingelöst wird

Das SDK kann es, verschluckt aber jeden Fehlschlag (E-229): die Ausnahme geht
als Fehlerereignis auf `onAuthStateChange`, ununterscheidbar von einer
gescheiterten Token-Erneuerung ohne Netz. Der Nutzer tippt in der Mail, die App
geht auf, und nichts passiert. `detectSessionInUriPredicate` ist die einzige
öffentliche Stelle, an der das SDK den Link herausgibt; ein Zugriff auf
`app_links` wäre ein neues direktes Paket gewesen.

### Was die Meldungen sagen

| Fall | Fehler | Text (vorläufig, eigener Wortlaut) |
|---|---|---|
| abgelaufen, schon benutzt, Fehler im Link, Code unbekannt | `AuthResetLinkInvalid` | „Dieser Link ist abgelaufen oder wurde schon benutzt. Gib deine E-Mail ein und tippe auf „Vergessen?“, dann bekommst du einen neuen.“ / „This link has expired or was already used. Enter your email and tap “Forgot?” to get a new one.“ |
| auf einem anderen Gerät geöffnet (kein Code-Verifier) | `AuthResetLinkOtherDevice` | „Öffne den Link auf dem Handy, auf dem du ihn angefordert hast. Oder gib hier deine E-Mail ein und tippe auf „Vergessen?“.“ / „Open the link on the phone where you requested it, or enter your email here and tap “Forgot?”.“ |
| kein Netz, Zeitlimit 15 s | `AuthBackendUnavailable` | `auth.error.network` wie überall |
| Link mit fertigem Token statt Code | `AuthResetLinkInvalid` | wie oben; eingelöst wird er nie (E-230) |

Beide neuen Texte stehen in `app_strings_supplement.dart`
(`auth.resetLink.invalid`, `auth.resetLink.otherDevice`). Die PWA kennt die
Fälle nicht, weil ihr Link im Browser landet. Der Wortlaut ist Janeks Sache und
bis dahin vorläufig.

### Abweichung: „Vergessen?“ ist 48 Pixel hoch

Die Quelle macht den Knopf mit `padding: 8px 0; margin: -8px 0` etwa 33 Pixel
hoch, ohne dass die Zeile wächst. In Flutter nimmt nur ein Knopf einen Tipp an,
der so viel Platz auch belegt, und J46 verlangt 48. Die Label-Zeile über dem
Passwortfeld ist deshalb 48 Pixel hoch; Beschriftung und Knopf stehen unten in
ihr, direkt über dem Feld, der Mehrraum liegt darüber. Der Abstand von Feld zu
Feld bleibt 12, gemessen bis zur Oberkante der Zeile, und der Abstand von
Beschriftung zu Feld ist bei beiden Feldern gleich (Test in
`login_page_test.dart`).

## Was Dairen tun muss

Im Supabase-Projekt unter Authentication, URL Configuration, Redirect URLs
genau diese Adresse eintragen:

```
com.factguide.app://passwort-neu
```

Ohne den Eintrag ersetzt GoTrue den Rücksprung durch die Site URL. Der Link
öffnet dann eine Webseite, die den Code-Verifier nicht hat, und das Einlösen
scheitert. Eingetragen in `docs/handover/dairen-todo.md`, Must 5. Lokal steht
die Adresse in `supabase/config.toml` (`additional_redirect_urls`).

Ohne eigenen Mailversand (SMTP, J76) verschickt das Projekt Mails nur an
Mitglieder des Teams; Tester bekommen keine Rücksetz-Mail.

## Geprüft

- `test/app/app_id_config_test.dart`: Kennung in Gradle, Kotlin-Paket, Xcode
  (Runner und RunnerTests), Intent-Filter, `CFBundleURLTypes`, beide Schalter
  für Flutters Link-Behandlung, keine alte Kennung in `android/` und `ios/`,
  lokale Redirect-URL, Dart-Konstante passt zur Kennung.
- `test/features/identity/data/password_reset_link_test.dart`: welcher Link
  angenommen wird, Pufferung beim Kaltstart, jeder Link einmal.
- `test/features/identity/data/datasources/remote/supabase_auth_password_reset_test.dart`:
  gegen den echten Vendor-Code über `MockClient`: `redirect_to` und
  `code_challenge` in der Anfrage, Rate-Limit, Zeitlimit, gültiger Link meldet
  `PASSWORD_RECOVERY`, Fehler im Link (Query und Fragment), unbekannter Code,
  fehlender Verifier, kein Netz, untergeschobenes Token, nächster Link nach
  einem Fehlschlag. Mutationsprobe: Token-Sperre und Verifier-Erkennung
  ausgeschaltet, je ein Test fällt.
- `test/features/identity/presentation/notifiers/password_reset_notifiers_test.dart`
  und `login_page_test.dart` (Gruppe „Passwort vergessen (P74)“): leere Adresse,
  bereinigte Adresse, Senden, Fehler, Weg auf die Anmeldung nach einem
  gescheiterten Link, Deutsch und Englisch, Tippfläche.
- `flutter build apk --debug` (Exit 0), dann `aapt2 dump badging`:
  `package: name='com.factguide.app'`. Das Manifest im APK nennt
  `com.factguide.app.MainActivity`, den Intent-Filter mit Schema
  `com.factguide.app` und `flutter_deeplinking_enabled`.
- Gates am 22.12.2026: Format, `analyze --fatal-infos`,
  `check_architecture.dart`, `generate_i18n.dart --check` je Exit 0; volle
  Suite 5164 Tests grün.

**Nicht geprüft:** der Weg mit einer echten Mail auf einem echten Gerät. Das
geht erst, wenn Dairen die Adresse eingetragen hat und Mails verschickt
werden. Dairen verlangt diese Prüfung auf Android und iOS (D5); sie steht als
offener Punkt in `docs/handover/dairen-todo.md`.
