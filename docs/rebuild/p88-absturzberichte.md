# P88 Absturzberichte mit Sentry

Stand 22.12.2026. Grundlage ist J77: Sentry, kostenloser Tarif, Speicher in der
EU, keine personenbezogenen Daten, neues Paket freigegeben. Register: E-261 bis
E-264. Offene Fragen: J87 und J88.

## Was sich geändert hat

- Stürzt Dart-Code der App ab oder bleibt ein Fehler unbehandelt, schickt die
  App einen bereinigten Bericht an Sentry. Das gilt für Fehler aus dem
  Flutter-Framework und für liegen gebliebene asynchrone Fehler.
- **Ohne DSN ist alles aus.** Das SDK startet nicht, es gibt keinen Netzaufruf.
  Das ist der Zustand jedes heutigen Baus.
- Eine DSN, deren Host nicht auf `ingest.de.sentry.io` endet, lehnt die App ab.
  Im Debug-Bau steht dann `crash_reporting.refused reason=notEuRegion` auf der
  Konsole, ohne die DSN selbst.
- Der App-Start wartet nicht auf Sentry. Wirft der Start des SDK oder antwortet
  er nie, läuft die App trotzdem.
- **iOS verlangt jetzt mindestens iOS 15** statt 13 (E-263).

## Bauform

`lib/services/crash_reporting/` ist das einzige Verzeichnis, das
`sentry_flutter` kennt (Regel 30 in `tool/check_architecture.dart`).

| Datei | Aufgabe |
|---|---|
| `crash_reporting_setup.dart` | liest `SENTRY_DSN`, prüft Form und Region |
| `crash_reporter.dart` | Vertrag `CrashReporter` und `startCrashReporting`, das nie wartet und nie wirft |
| `crash_text_scrubber.dart` | bereinigt einen Text, reines Dart |
| `sentry_event_scrubber.dart` | baut den Bericht aus einer Liste erlaubter Felder neu auf |
| `sentry_crash_reporter.dart` | Adapter mit allen Einstellungen des SDK |

Der Vertrag hat nur `start`. Einen Aufruf, um von Hand etwas zu melden, gibt es
absichtlich nicht: jede solche Stelle wäre eine Einladung, Daten anzuhängen.

## Was ein Bericht enthält

| Bleibt | Fällt weg |
|---|---|
| Typ des Fehlers, bereinigter Text, Stapelspur mit Datei und Zeile | Nutzer, Kennung der Installation, IP (die App setzt keine) |
| App-Fassung, Umgebung, Zeitpunkt | Anfragen, Routen, Rechnername, Anhänge, Bilder |
| Gerätemodell, Hersteller, Architektur | Gerätename, Akku, Speicher, Startzeit, Sprache, Zeitzone |
| Name und Fassung von System und Laufzeit | Bedienungshilfen, Widget-Texte aus `flutter_error_details` |

Aus jedem freien Text verschwinden Mail-Adressen, Koordinaten, Tokens und
Schlüssel, Abfragen in Adressen, UUIDs, IP-Adressen, Benutzernamen in Pfaden und
alles, was in doppelten Anführungszeichen steht. Der Text endet nach 1000
Zeichen.

**Was der Filter nicht kann:** einen Namen erkennen, der ohne Anführungszeichen
mitten in einem Satz steht. Eigene Ausnahmen der App dürfen deshalb keine
Eingaben im Text tragen.

Neben dem Bericht reist ein Umschlag mit einer zufälligen Kennung
(`trace_id`), die das SDK je App-Start neu würfelt, dazu Fassung und Umgebung.

## Einstellungen, am Quelltext geprüft

Gelesen in `sentry_flutter 10.9.0`, `sentry 10.9.0`, `sentry-android-core
8.69.0` (Bytecode) und `sentry-cocoa 9.37.1`. Wer das Paket hebt, prüft diese
Tabelle erneut. `test/services/crash_reporting/sentry_crash_reporter_test.dart`
hält jeden Wert fest.

| Thema | Einstellung | Warum |
|---|---|---|
| Personenbezug | `sendDefaultPii = false`, `maxRequestBodySize = never` | |
| Filter | `beforeSend` baut neu; Transaktionen, Logs, Metriken und Feedback werden verworfen | Wirft der Filter, verwirft das SDK den Bericht |
| Spuren (Breadcrumbs) | alle Quellen aus, `beforeBreadcrumb` gibt `null` zurück | Adressen und Konsole können Koordinaten und Suchworte enthalten |
| Bilder und Aufzeichnung | Screenshot, Bildschirmaufbau, Session Replay aus | |
| Leistung | kein Tracing, kein Profiling, keine Bildraten | |
| Sitzungen | `enableAutoSessionTracking = false`, `sendClientReports = false` | wäre Nutzungsstatistik, dafür gibt es keinen Auftrag |
| Native Abstürze | Android und iOS aus, siehe unten | gingen am Filter vorbei |

### Native Abstürze sind nicht dabei

Das Java- und das Swift-SDK verschicken eigene Berichte, ohne den Dart-Filter zu
fragen, und hängen an jeden die Kennung der Installation als Nutzer. „Keine
personenbezogenen Daten“ wäre damit nicht mehr belegt. Abstürze im nativen Code
(Karte, Betriebssystem, Speicher) zeigen Play Console („Android Vitals“) und App
Store Connect ohne eigenes SDK. Ob das so bleibt, ist J88.

`enableNativeCrashHandling = false` schaltet unter Android den NDK-Teil **nicht**
ab (E-261). Das erledigt `io.sentry.ndk.enable = false` in
`android/app/src/main/AndroidManifest.xml`, zusammen mit zwei weiteren Schaltern,
die es in Dart nicht gibt. Dort fällt auch der `SentryPerformanceProvider` weg,
der sonst bei jedem Start liefe, auch ohne DSN (E-262).

## Bauen mit DSN

```
flutter build appbundle --release ^
  --dart-define-from-file=env.json ^
  --dart-define=SENTRY_DSN=https://<SCHLUESSEL>@o<ORG>.ingest.de.sentry.io/<PROJEKT>
```

`SENTRY_DSN` kann auch in `env.json` stehen. Diese Datei ist nicht eingecheckt.
Die DSN ist kein Geheimnis im strengen Sinn, sie steckt in jeder ausgelieferten
App. Ins öffentliche Repository gehört sie trotzdem nicht: jeder könnte damit
das Kontingent mit falschen Berichten füllen.

## Schritte für Janek

Die Namen der Schalter stammen aus der Dokumentation von Sentry und sind nicht
an einem Konto nachgesehen.

1. Organisation bei Sentry anlegen und dabei als Speicherort **Europäische
   Union** wählen. Das lässt sich später nicht ändern.
2. Projekt vom Typ Flutter anlegen. Die DSN muss `ingest.de.sentry.io`
   enthalten, sonst bleibt die App stumm.
3. **IP-Adressen abschalten:** in den Einstellungen unter „Security & Privacy“
   „Prevent Storing of IP Addresses“ einschalten. Die App sendet keine IP, aber
   der Server sieht sie bei jeder Verbindung. Ohne diesen Schalter stimmt die
   Datenschutzerklärung nicht.
4. An derselben Stelle den „Data Scrubber“ samt Standardregeln eingeschaltet
   lassen, als zweites Netz.
5. Vertrag zur Auftragsverarbeitung (DPA) abschließen und die Frist nachsehen,
   nach der Sentry Berichte im kostenlosen Tarif löscht. Beides braucht die
   Datenschutzerklärung.
6. DSN in `env.json` und als Secret für den Release-Lauf ablegen.

## Geprüft und nicht geprüft

- 39 Tests in `test/services/crash_reporting/`, dazu vier neue in
  `test/app/release_config_test.dart` und einer für Regel 30. Einer schickt einen
  Fehler mit Mail und Koordinate durch das echte SDK bis zum Versand und liest,
  was hinausginge. Sieben Mutationen am Code wurden alle rot.
- Das Debug-APK baut mit Paket und Manifest.
- **Nicht geprüft:** der Versand an ein echtes Projekt, das Verhalten auf einem
  Gerät, der Bau unter iOS und das zusammengeführte Manifest im fertigen APK.
  Beim ersten Bau mit DSN einen Testfehler auslösen und in Sentry nachsehen, dass
  weder Nutzer noch IP daran hängen.
- Fehler in den ersten Augenblicken des Starts, bevor das SDK bereit ist, können
  fehlen. Das ist der Preis dafür, dass die App nicht wartet.

## Später: Symbole hochladen

Heute nicht nötig: der Release-Befehl verschlankt den Dart-Code nicht, die
Stapelspur bleibt lesbar. Wer `--obfuscate --split-debug-info` einführt, muss die
Symbole je Fassung zu Sentry laden und vorher klären, woher die Berichte ihre
Bibliotheksangaben nehmen. Unter Android liefert sie der NDK-Teil, und der ist
aus.
