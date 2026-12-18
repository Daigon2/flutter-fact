# P17 Nähe-Regeln als Domäne

Stand 18.12.2026. Ein Umbau ohne neues Verhalten, mit einer Ausnahme:
E-154 (unten).

## Was wohin gezogen ist

| Regel | vorher | jetzt |
|---|---|---|
| Nähe-Radius 150 m, `<` | `presentation/fact_proximity.dart` | `domain/fact_proximity_rules.dart`: `factProximityRadiusInMeters`, `factIsNearAt` |
| Betonung `1 - d / 150` | Getter an `FactProximityPoint` | `factEmphasisAt`, der Getter ruft sie |
| Wer nah ist, sortiert | Schleife und `sort` in `factProximityOf` | `factsInProximity` |
| Nächster Fakt ohne Höchstabstand | Schleife in `application/next_fact.dart` | `nearestFact`, `pickNextFact` filtert nur noch „offen“ |
| Tipp: sammeln, Vorschau, gesperrt | `decideFactTap` mit Koordinaten | `decideFactTapAt` mit Metern; `FactTapAction`, `FactTapDecision` |
| Sammelradius 50 m und Genauigkeit 30 m | `CollectAttempt` direkt im Overlay und in der Regel | `FactCollectLimits`, die Instanz mit den Server-Zahlen in `application/fact_collect_limits.dart` |
| Hinweiston ab 150 m | eigener Vergleich in `fact_audio_beacon.dart` | `factIsNearAt` |

Die Ankunftsregeln (18 m, Hysterese, Schritttempo) lagen schon seit P29 in
`domain/fact_arrival.dart` und bleiben dort.

`presentation/fact_proximity.dart` und `presentation/fact_collect_decision.dart`
sind jetzt Übersetzer: sie rechnen aus `MapPosition` die Entfernung, lösen den
Kategoriestil auf und geben die Typen der Domäne per `export … show` weiter,
damit kein Aufrufer umgestellt werden musste.

## Warum Meter und keine Koordinaten

Die Haversine-Rechnung gehört `map/domain`, und eine Feature-Domäne darf dort
nicht hin (Gate 6). Auch `collection/domain` ist von `discovery/domain` aus
gesperrt; deshalb kommen Sammelradius und Genauigkeitsgrenze als Wert
(`FactCollectLimits`) herein, statt als Kopie der Zahl. Ein Test in
`fact_collect_decision_test.dart` hält fest, dass die Instanz die Zahlen aus
`CollectAttempt` trägt.

Meter haben noch einen Vorteil: genau 150,0 oder 50,0 m sind über zwei
Koordinaten nicht ansteuerbar. Mit einer Zahl ist jeder Rand exakt prüfbar.

## Die Schnittstelle

```dart
bool factIsNearAt(double distanceInMeters);
double factEmphasisAt(double distanceInMeters);
List<T> factsInProximity<T>(Iterable<T> facts, {required double Function(T) distanceOf});
T? nearestFact<T>(Iterable<T> facts, {required double Function(T) distanceOf});
FactTapDecision decideFactTapAt({required double? distanceInMeters,
    required double? accuracyInMeters, required FactCollectLimits limits,
    double? speedInMetersPerSecond});
```

Generisch über `T`, damit Karte und Hintergrunddienst ihre eigenen Typen
hineingeben. Gleichstand entscheidet die Reihenfolge der Eingabe, in beiden
Funktionen gleich.

## Was eine Hintergrund-Ortung rufen würde

Sie hätte eine Ortung und die offenen Fakten der Stadt, aber kein Widget. Sie
rechnet je Fakt einmal `MapPosition.distanceInMetersTo` (in ihrer eigenen
`application`-Schicht) und fragt dann:

1. `factCollectLimits.isAccurateEnough(accuracy)`: taugt die Ortung überhaupt.
2. `nearestFact` und `factIsNearAt`: gibt es etwas in der Nähe, für eine
   Mitteilung „Ein Fakt ist 120 m entfernt“.
3. `FactArrivals.scan` aus `fact_arrival.dart`: ist der Nutzer angekommen.

Ob es diesen Dienst gibt, ist nicht entschieden (neue Berechtigung, neue
Plattform-Konfiguration, Akku): das ist eine Frage an Janek und Dairen, kein
Teil von P17.

## E-154

Zwei Fehler im Neubau selbst, beide gefunden beim Zusammenlegen:

- **Negative Genauigkeit galt als sehr genau.** Tipp und Ankunft prüften nur
  `accuracy <= 30`; `CollectAttempt.precheck` lehnt dagegen negative Werte ab.
  iOS meldet eine ungültige Ortung mit negativer `horizontalAccuracy`, laut
  Apple-Dokumentation, am Gerät nicht gemessen. Jetzt prüft
  `FactCollectLimits.isAccurateEnough` an beiden Stellen dasselbe wie der
  Precheck.
- **Der hüpfende Ballon war bei Gleichstand nicht festgelegt.**
  `factProximityOf` sortierte mit `List.sort`, das keine Stabilität zusagt.
  Gemessen in der Mutationsprobe: mit 40 Fakten ohne Rangfolge bei gleicher
  Entfernung kommt die Reihenfolge durcheinander. Die Pille „Nächster Fakt“
  nahm dagegen immer den früheren. Jetzt entscheiden beide gleich.

Tests: `test/features/discovery/domain/fact_proximity_rules_test.dart` und
`fact_collect_decision_test.dart`, Gruppe „Die Genauigkeit, E2“.
