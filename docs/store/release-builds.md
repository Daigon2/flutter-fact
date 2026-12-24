# Release-Builds (P82)

Stand 22.12.2026. Wie ein Store-Build entsteht, was im Repository liegt und
was nie hineingehört. Der Plan für den Go-live steht in `go-live.md`, die
Befunde als E-251 bis E-255 in `REBUILD_STATUS.md`.

## Der Befehl

```
flutter build appbundle --release ^
  --dart-define-from-file=env.json ^
  --dart-define=SENTRY_DSN=https://<SCHLUESSEL>@o<ORG>.ingest.de.sentry.io/<PROJEKT>
```

`env.json` trägt die Supabase-Werte und ist nicht eingecheckt; `SENTRY_DSN` darf
auch dort stehen. Ohne `SENTRY_DSN` baut die App genauso und meldet keine
Abstürze (P88). Eine DSN außerhalb der EU-Region lehnt sie ab und bleibt
ebenfalls stumm, im Release-Build ohne Hinweis. Deshalb nach dem ersten Build mit
DSN einen Testfehler auslösen und in Sentry nachsehen.

Symbole hochzuladen ist heute nicht nötig, weil der Befehl weder `--obfuscate`
noch `--split-debug-info` setzt. Was sich sonst ändern müsste, steht am Ende von
`docs/rebuild/p88-absturzberichte.md`.

## Android: Upload-Schlüssel und `key.properties`

Die Release-Signatur liest `android/app/build.gradle.kts` aus
`android/key.properties`. Diese Datei und jeder Schlüssel (`*.jks`,
`*.keystore`) stehen in `.gitignore`. Eingecheckt ist nur die Vorlage
`android/key.properties.example` mit Platzhaltern;
`test/app/release_config_test.dart` prüft, dass es so bleibt.

Verhalten ohne `key.properties`:

| Befehl | Ergebnis |
|---|---|
| `flutter build appbundle --release` (Gradle `bundleRelease`) | bricht nach etwa 5 s ab: „Release bundle refused: android/key.properties not found“ |
| `flutter build apk --release`, `flutter run --release` | baut mit dem Debug-Schlüssel und gibt eine laute Warnung aus; nur für das eigene Gerät |
| Debug-Builds | unverändert |

Das AAB ist das, was in die Play Console geht. Ein mit dem Debug-Schlüssel
signiertes AAB lehnt Google beim Hochladen ab; die Vorlage von Flutter hat
genau das still getan. Deshalb scheitert hier der Build und nicht erst der
Upload. Fehlt in der Datei ein Wert, bricht jeder Gradle-Lauf mit dem Namen
des fehlenden Schlüssels ab.

### Upload key: create once (account holder, see `dairen-todo.md`)

The upload key is not the app signing key. With Play App Signing, Google keeps
the app signing key; the upload key only proves that an upload comes from us,
and Google can reset it if it is lost. Play App Signing is therefore the
recommendation in `go-live.md`.

1. Create the key **outside the repository**, for example in
   `%USERPROFILE%\keys\`:

   ```
   keytool -genkeypair -v -keystore %USERPROFILE%\keys\fact-upload.jks ^
     -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```

   `keytool` ships with Android Studio (`<Android Studio>\jbr\bin\keytool.exe`).
   It asks for the passwords; use a password manager, never a chat or a file
   in the repository.
2. Back up the `.jks` file and both passwords in two places (password manager
   plus an offline copy). Losing it means a reset request to Google, which
   takes days.
3. Copy `android/key.properties.example` to `android/key.properties` and fill
   in the four values. `storeFile` takes an absolute path with forward
   slashes, e.g. `C:/Users/NAME/keys/fact-upload.jks`.
4. `git status` must not list `key.properties` or the key. If it does, stop
   and fix `.gitignore` first.

### CI (GitHub Actions)

Not built yet; the workflow comes with the release pipeline item in
`docs/handover/dairen-todo.md`. Planned shape:

- Repository secrets (or, better, secrets of a protected `release`
  environment): `ANDROID_UPLOAD_KEYSTORE_BASE64` (the `.jks`, base64),
  `ANDROID_UPLOAD_STORE_PASSWORD`, `ANDROID_UPLOAD_KEY_PASSWORD`,
  `ANDROID_UPLOAD_KEY_ALIAS`.
- A step decodes the keystore to `$RUNNER_TEMP/upload.jks` and writes
  `android/key.properties` with `storeFile=$RUNNER_TEMP/upload.jks` and the
  three secrets. Nothing is echoed; the file lives only in the runner.
- Then `flutter build appbundle --release --dart-define-from-file=env.json`
  (also written from secrets, including `SENTRY_DSN`, P88) and upload of the `.aab` as an artifact or to
  the Play Console internal track.

### Voraussetzung auf dem Build-Rechner: Android SDK Command-line Tools

`flutter build appbundle --release` prüft nach dem Gradle-Lauf mit
`apkanalyzer`, ob die Debug-Symbole aus `libflutter.so` und `libapp.so`
entfernt sind (`flutter_tools/lib/src/android/gradle.dart`,
`_isAabStrippedOfDebugSymbols`). `apkanalyzer` gehört zu den „Android SDK
Command-line Tools“. Fehlen sie, endet der Befehl mit Exit-Code 1 und
„Release app bundle failed to strip debug symbols“, **obwohl Gradle das AAB
fertig gebaut und signiert hat** (E-252). Installiert werden sie im SDK Manager
von Android Studio, Reiter „SDK Tools“, „Android SDK Command-line Tools
(latest)“. Im CI-Image von GitHub sind sie vorhanden **[ungeprüft]**.

**Dieselbe Meldung kommt, wenn der SDK-Pfad ein Leerzeichen enthält**, etwa im
Benutzernamen: `apkanalyzer.bat` startet dann nicht. Das SDK muss dafür nicht
umziehen, der Kurzpfad von Windows genügt. Vor dem Build in PowerShell:

```powershell
$env:ANDROID_HOME = (New-Object -ComObject Scripting.FileSystemObject).GetFolder("$env:LOCALAPPDATA\Android\Sdk").ShortPath
```

Gemessen am 22.12.2026: ohne die Zeile Exit 1, mit ihr Exit 0 und ein AAB von
78,6 MB (Wegwerf-Schlüssel, ohne DSN und ohne `env.json`).

### Keine Sicherung des Handys (P121, E-692)

`allowBackup="false"` und `res/xml/data_extraction_rules.xml` halten alles, was die App speichert,
aus der Sicherung bei Google und aus der Übertragung auf ein neues Handy heraus. Grund: Die
Sitzung liegt mit allen anderen Werten in `FlutterSharedPreferences.xml`, und Android kann nur ganze
Dateien ausnehmen. Auf einem neuen Handy meldet man sich also neu an. Funde, Punkte und eingereichte
Geschichten kommen vom Server, ein Entwurf oder eine offene Jagd nicht.

Auf dem iPhone liegt dieselbe Datei in `Library/Preferences` und geht in die iCloud- und
Computer-Sicherung ein, das lässt sich für sie nicht abschalten. Heraus kommt die Sitzung dort nur
über den Schlüsselbund, und der braucht ein neues Paket.

### 16-KB-Speicherseiten

Google verlangt für Updates ab dem 01.02.2027 native Bibliotheken, deren
LOAD-Segmente auf 16 KB ausgerichtet sind (gilt für 64-Bit-ABIs). Gemessen am
22.12.2026 mit `llvm-readelf -lW` aus NDK 28.2 an den Bibliotheken, die Gradle
in das AAB packt (Engine `c416acfe…`, Gradle-Cache):

| Bibliothek | Herkunft | arm64-v8a | x86_64 | 32-Bit |
|---|---|---|---|---|
| `libflutter.so` | Flutter-Engine 3.44.1 | 0x10000 | 0x10000 | 0x10000 |
| `libmaplibre.so` | `org.maplibre.gl:android-sdk-opengl:13.3.0` | 0x4000 | 0x4000 | 0x1000 (zulässig) |
| `libdatastore_shared_counter.so` | AndroidX DataStore | 0x4000 | 0x4000 | 0x4000 |
| `libdartjni.so` | Paket `jni`, seit P88 in 1.3.0, neu gemessen | 0x4000 | 0x4000 | 0x4000 |
| `libsentry.so`, `libsentry-android.so` | Sentry (P88), liegt bei, bleibt aber abgeschaltet | 0x4000 | 0x4000 | 0x4000 |

Keine 64-Bit-Bibliothek fällt durch. Nicht gemessen sind `libapp.so` (der
AOT-Code der App) und die ZIP-Ausrichtung im fertigen AAB, weil beide nur unter
`build/` liegen und dieser Ordner für den Agenten gesperrt war (E-253).
Nachholen mit dem fertigen AAB:

```
bundletool build-apks --bundle=build/app/outputs/bundle/release/app-release.aab --output=app.apks --mode=universal
# app.apks entpacken, dann:
<sdk>/build-tools/37.0.0/zipalign -c -P 16 -v 4 universal.apk
```

Oder in Android Studio: Build, Analyze APK, Spalte „Alignment“.

## iOS

**Mindestens iOS 15** seit P88: `sentry_flutter` 10.9.0 verlangt es und kommt nur
noch über den Swift Package Manager, der in Flutter 3.44.1 an ist (E-263).

Unter Windows nicht baubar. Die Dateien sind statisch angelegt und werden von
`test/app/release_config_test.dart` geparst.

| Datei | Inhalt |
|---|---|
| `ios/Runner/PrivacyInfo.xcprivacy` | kein Tracking, gesammelte Daten, Gründe für Required-Reason-APIs; als Ressource im Runner-Target |
| `ios/Runner/Info.plist` | `ITSAppUsesNonExemptEncryption = false` (nur HTTPS über das System), Standort-Text englisch als Grundwert, `CFBundleLocalizations` en und de |
| `ios/Runner/{de,en}.lproj/InfoPlist.strings` | Standort-Text der Systemabfrage, wortgleich mit `map.locPrime.short` (J173); der Test hält beide gleich. Der ausführliche Text `map.locPrime.details` steht in der App hinter dem Link auf der Erklärkarte |
| `ios/Runner.xcodeproj/project.pbxproj` | `knownRegions` mit `de`, `TARGETED_DEVICE_FAMILY = 1` (nur iPhone), Manifest und `InfoPlist.strings` als Ressourcen |

Xcode schreibt einen einzelnen Wert ohne Anführungszeichen
(`TARGETED_DEVICE_FAMILY = 1;`); der Test nimmt beide Schreibweisen.

### Herleitung des Datenschutz-Manifests

Gesammelte Daten, bis auf `CrashData` alle an das Konto gebunden, keine davon
für Tracking, Zweck nur App-Funktion:

| Typ | Woher |
|---|---|
| `PreciseLocation` | Sammeln (Prüfung auf 50 m), Ort einer eingereichten Geschichte (E-238) |
| `EmailAddress` | Anmeldung über Supabase Auth |
| `UserID` | Konto-ID, Benutzername in der Rangliste |
| `OtherUserContent` | eingereichte Geschichten |
| `GameplayContent` | Sammlung, Coins, Level, Kiosk auf dem Server |
| `ProductInteraction` | seit P85 (E-257): gelesen, übersprungen oder beantwortet bei der Geschichte des Tages, Handlungsprotokoll |
| `OtherDataTypes` | seit P85 (E-257): freiwilliger Heimatort, Zeitzone des Geräts |
| `CrashData` | seit P88: Fehlerberichte an Sentry, nicht mit dem Konto verknüpft |

Required-Reason-APIs. Apple verlangt sie im Manifest dessen, der sie aufruft.
Flutter (`Flutter.framework`) und MapLibre Native bringen eigene Manifeste mit
(gelesen am 22.12.2026 auf GitHub, jeweils Hauptzweig, nicht die gebaute
Fassung: Flutter C617.1, 0A2A.1, 35F9.1; MapLibre C617.1, 35F9.1, CA92.1).
Plugins mit eigenem Manifest: `app_links`, `flutter_rotation_sensor`,
`geolocator_apple`, `image_picker_ios` (seit P127, ohne Einträge), `native_device_orientation`, `package_info_plus`,
`share_plus`, `shared_preferences_foundation`, `url_launcher_ios`,
`webview_flutter_wkwebview`; für `sentry_flutter` liegt es in `sentry-cocoa`.
Ohne Manifest: `audioplayers_darwin`,
`flutter_tts`, `maplibre_gl`; `path_provider_foundation` 2.6.0 hat keinen
nativen Code mehr (FFI).

Das App-Manifest deckt, was sonst niemand erklärt (E-254):

| Kategorie | Grund | Aufrufer |
|---|---|---|
| `UserDefaults` | CA92.1 | `maplibre_gl` (`MapLibreMapController.swift:396`, ohne eigenes Manifest) |
| `FileTimestamp` | C617.1 | `package_info_plus` (`NSFileCreationDate`, `fileModificationDate`) und `share_plus` (`attributesOfItemAtPath`), deren Manifeste die API nicht nennen |

Nicht erklärt, weil kein Code ohne eigenes Manifest sie nutzt: Systemstartzeit
(35F9.1), freier Speicher (E174.1), aktive Tastaturen. Gesucht wurde in den
nativen Quellen aller iOS-Plugins aus `.flutter-plugins-dependencies` nach
`UserDefaults`, `systemUptime`, `mach_absolute_time`, Datei-Attributen,
`statfs`, `volumeAvailableCapacity` und `activeInputModes`.

**Eigene Fotos (P127, Schalter `creator-photo`, Standard aus).** Solange der
Schalter aus ist, verlässt kein Foto das Handy und die Angaben oben stimmen.
Bevor er in einem Store-Bau an geht, braucht das Manifest
`NSPrivacyCollectedDataTypePhotosorVideos` (an das Konto gebunden, kein
Tracking, App-Funktion), und beide Store-Formulare brauchen „Fotos“ (F13). Auf
Android bringen `image_picker` und `path_provider` keine `uses-permission` mit,
nur einen eigenen `FileProvider`. Auf iOS stehen `NSCameraUsageDescription` und
`NSPhotoLibraryUsageDescription` schon jetzt in `Info.plist`, weil der Code im
Bau steckt. Nach der Mediathek fragt die App nie.

Beim ersten iOS-Build (Dairen, macOS) prüfen: Xcode, Product, Archive, dann
„Generate Privacy Report“. Der Bericht fasst alle Manifeste zusammen und zeigt,
ob Apple etwas vermisst.
