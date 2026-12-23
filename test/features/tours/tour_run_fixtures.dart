/// Ein laufender Rundgang für Tests.
library;

import 'package:fact_app/features/tours/domain/entities/tour_run.dart';

import 'tour_fixtures.dart';

/// Wann der Rundgang der Tests beginnt.
final DateTime tourStartedAt = DateTime.utc(2026, 12, 23, 10);

/// [minutes] Minuten nach [tourStartedAt].
DateTime later(int minutes) => tourStartedAt.add(Duration(minutes: minutes));

/// Ein Rundgang mit [count] offenen Stopps. Stopp n trägt den Fakt 100 + n.
TourRun runOf(int count) => TourRun.start(
  start: center,
  plannedMinutes: 90,
  plannedMeters: 3200,
  factIds: <int>[for (int n = 1; n <= count; n++) 100 + n],
  at: tourStartedAt,
);
