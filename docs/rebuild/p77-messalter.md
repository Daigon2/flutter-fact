# P77 Messalter statt Geräteuhr beim Sammeln (D13, P49)

Stand 22.12.2026. Dairen hat D13 am 21.12.2026 unter einer Bedingung
freigegeben (`antworten-dairen-2026-12-21.md`, Abschnitt 5): erst nachweisen,
wie auf Android und iOS das echte Alter des GPS-Fix bestimmt wird. Geht das
nicht verlässlich, bleibt der Vertrag `p_measured_at`, und die App misst bei
einem Uhrfehler neu. Kein unbewiesenes „30 Sekunden seit GPS-Fix“.

**Ergebnis: der Nachweis gelingt unter Android nicht.** Der Vertrag bleibt.
Gebaut ist die zweite Hälfte der Bedingung: unplausibles Alter heißt einmal
neu messen, nie glauben. Keine Migration, kein neues Paket.

## 1. Was das Ortungspaket wirklich liefert

Gelesen im Pub-Cache, Versionen aus `pubspec.lock`: `geolocator 14.0.3`,
`geolocator_android 5.0.3`, `geolocator_apple 2.3.14`,
`geolocator_platform_interface 4.3.0`.

### Android

- `LocationMapper.java:19` schreibt genau einen Zeitwert in die Nachricht:
  `position.put("timestamp", location.getTime())`. Die monotone Zeit des Fix,
  `Location.getElapsedRealtimeNanos()`, kommt im ganzen Paket nicht vor
  (Suche nach `ElapsedRealtime` und `elapsedRealtime`: kein Treffer).
- `position.dart:226-233` (Plattformschnittstelle) macht daraus
  `DateTime.fromMillisecondsSinceEpoch(..., isUtc: true)`. Fehlt der Wert,
  setzt es `DateTime.now()` ein, also die Empfangszeit.
- **Welche Uhr `getTime()` ist, legt Android nicht fest.** Laut
  Plattformdoku von `android.location.Location#getTime` (nicht im Repo
  nachgelesen, das SDK hier hat keine Quellen): Ortungen des
  `GPS_PROVIDER` tragen die Uhr der Satelliten, andere Anbieter dürfen jede
  Uhr nehmen, meist die Systemuhr des Geräts, „which may be incorrect“. Für
  Vergleiche empfiehlt die Doku `getElapsedRealtimeNanos()`. Genau das reicht
  das Paket nicht weiter.
- Der Strom läuft über den Fused-Dienst, sobald Play-Dienste da sind
  (`GeolocationManager.java:76-82`). `FusedLocationClient.java:102-108`
  baut die Anfrage ohne `setMaxUpdateAgeMillis`, mit dem Intervall 5000 ms
  (`LocationOptions.java:59`), weil `LocationSettings.toJson`
  (`location_settings.dart:38-43`) kein Intervall schickt. Der Fused-Dienst
  darf damit eine Ortung liefern, die bis zum Intervall alt ist.

**Folge:** Geht die Geräteuhr eine Minute falsch und trägt der Fix die
Satellitenzeit, ist „Geräteuhr minus Fixzeit“ um genau diese Minute falsch.
Ein altes Fix und eine falsche Uhr sehen dann gleich aus. Ohne die monotone
Zeit des Fix lässt sich das Alter nicht belegen.

### iOS

- `LocationMapper.m:22` und `:80-83`: `location.timestamp` als Millisekunden
  seit 1970, sonst nichts. `CLLocation` hat keine monotone Zeit.
- `CLLocation.timestamp` ist ein `NSDate` nach der Uhr des Geräts. Fix und
  „jetzt“ stammen damit aus derselben Uhr; eine gleichbleibend falsche Uhr
  hebt sich im Alter auf, ein Umstellen zwischen Fix und Prüfung nicht.
- **Der Strom reicht zwischengespeicherte Ortungen weiter.**
  `GeolocationHandler.m:157-173`: verworfen wird eine Ortung, die älter als
  5 s ist (`kMaxLocationLifeTimeInSeconds`, `:12`), nur bei der
  Einzelabfrage (`:164`, `manager == [self getOneTimeLocationManager]`). Der
  Strom gibt jede `lastObject` an `listenerResultHandler` (`:173`). Der
  Kommentar in `geolocator_location_service.dart`, der Strom liefere
  „ausschließlich frische Ortungen“, war falsch (E-234).

### Was das für `age_ms` heißt

Ein Alter in Millisekunden wäre unter iOS belegbar (gleiche Uhr), unter
Android nicht. Dairens Bedingung verlangt beide Plattformen. Erreichbar wäre
die monotone Zeit nur mit eigenem Plattformcode für die Ortung oder einem
anderen Paket; beides ist eine Entscheidung (neues Paket, Level 3) und nicht
Teil von P77.

## 2. Was gebaut ist

`CollectFactService.collect` (`lib/features/collection/application/`):

1. **Vorprüfung wie bisher** mit der Geräteuhr: 30 s alt, 5 s Zukunft,
   30 m Genauigkeit. Das Alter kommt aus der Zeit des Fix selbst.
2. **Liegt der Fix außerhalb des Fensters, wird einmal neu gemessen.** Über
   den neuen Port `CollectRemeasure`. Die neue Ortung muss dieselbe
   Vorprüfung bestehen. Antwortet der Port nicht, wirft oder liefert er
   wieder eine unplausible Ortung, bleibt es bei `CollectMeasurementStale`,
   und **nichts geht ins Netz**. Ein alter Fix wird so nie gesendet.
3. **Nach der Prüfung zählt die monotone Uhr.** Ob eine Wiederholung nach
   einem Netzfehler noch im Fenster liegt, rechnet der Dienst aus dem
   geprüften Alter plus der seitdem vergangenen Zeit einer `Stopwatch`
   (`collectElapsedProvider`). Vorher entschied die Geräteuhr; wer sie in
   der Pause stellte, verlängerte oder verkürzte das Fenster (E-236).

Die neue Ortung kommt aus `UserLocationNotifier.nextFix`: die **nächste**
angenommene Ortung des Kartenzustands, nach höchstens 10 s `null` (die Frist
der Quelle, `timeout: 10000` in `screen-map.jsx:2748`). Die stehende Ortung
zählt nicht; sie überlebt den Wechsel in den Hintergrund und kann Minuten
alt sein (E-235). `bookFactCollect` fragt nur, solange der Aufrufer steht.

Die neue Ortung kann außerhalb der 50 m liegen, wenn der Nutzer
weitergegangen ist. Das entscheidet der Server, die App zeigt dann den Satz
zum Abstand.

## 3. Was der Server prüft

Unverändert: `private.check_collection_measurement`
(`20261023124500_discovery_rewards.sql`) lehnt ab, was älter als 30 s oder
mehr als 5 s in der Zukunft ist, gemessen an `clock_timestamp()`, und eine
fehlende oder unendliche Messzeit. `public.collect_fact` hat genau eine
Fassung, und die verlangt `p_measured_at` ohne Standardwert. Ein Client, der
keine Zeit schickt, gilt also nie als frisch.

Bisher prüfte pgTAP nur „31 s alt“ (`10_sammeln.test.sql`). Neu:
`supabase/tests/database/11_messfenster.test.sql`, zehn Tests an den Grenzen
(30 s gilt, 30,001 s nicht; 5 s Zukunft gilt, 5,001 s nicht; eine Minute
falsch, `null`, `±infinity`) und die Prüfung, dass keine Fassung von
`collect_fact` ohne `p_measured_at` auskommt.

## 4. Was offen bleibt (E-237)

| Gerät | Fix trägt | Vorher | Jetzt |
|---|---|---|---|
| iOS, Uhr 1 min falsch | Geräteuhr | App sendet, Server lehnt ab | unverändert: App sendet, Server lehnt ab |
| Android, Uhr 1 min falsch, GPS | Satellitenzeit | App lehnt ab | einmal neu gemessen, dann abgelehnt, nichts gesendet |
| alter Fix nach Rückkehr in die App | beliebig | sofort „Uhr prüfen“ | einmal neu gemessen, dann gesammelt |
| Uhr während der Wiederholungen gestellt | beliebig | Fenster nach Geräteuhr | Fenster nach monotoner Uhr |

Die falsche Uhr unter iOS löst nur ein Vertrag ohne absolute Zeit, also
`age_ms`, und den deckt der Nachweis für Android nicht. Das geht als Stand
an D13 zurück (`fragen.md`).

## Belege

- Tests: `test/features/collection/application/collect_fact_service_test.dart`
  (Gruppe „P77“: Uhr eine Minute vor und nach, alter Cache-Fix mit und ohne
  Neumessung, Uhrwechsel zwischen Fix und Tippen, Uhrsprung vor und zurück
  während der Wiederholungen),
  `test/features/discovery/presentation/notifiers/user_location_providers_test.dart`
  (`nextFix`), `test/features/discovery/presentation/fact_collect_remeasure_test.dart`.
- Mutationsproben: Fenster wieder nach der Geräteuhr macht beide
  Uhrsprung-Tests rot; die neue Messung ohne Vorprüfung macht drei Tests rot.
