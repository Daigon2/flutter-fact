/// Bausteine für Tests, die ein gültiges `ActiveHunt` brauchen, aber nicht
/// die Stationen selbst prüfen.
///
/// Seit Fassung 3 der Nutzlast (P21b) verlangt `ActiveHunt.tryFrom` genau so
/// viele Stationen, wie `stationCount` nennt, und einen Beginn. Diese Datei
/// liefert beides, damit nicht jede Testdatei eine eigene Route erfindet.
library;

import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';

/// Beginn jeder Beispieljagd, in UTC wie in der Nutzlast.
final DateTime activeHuntStartedAt = DateTime.utc(2026, 12, 18, 10);

/// [count] offene Stationen mit den Fakt-Kennungen 1 bis [count].
List<ActiveHuntStation> pendingHuntStations(int count) => <ActiveHuntStation>[
  for (int i = 1; i <= count; i++)
    ActiveHuntStation.tryFrom(
      factId: i,
      puzzleId: 'p-$i',
      outcome: HuntStationOutcome.pending,
      coins: 0,
    )!,
];
