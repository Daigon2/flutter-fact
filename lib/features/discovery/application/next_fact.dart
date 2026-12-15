/// Welcher Fakt auf der Karte „Nächster Fakt“ steht, wenn kein Ballon
/// angetippt ist (P27c). `nearbyFact` in `screen-map.jsx:2477-2485`.
///
/// ## Die Regel
///
/// Der nächste **offene** Fakt, gemessen ab der Ortung, **ohne
/// Höchstabstand**. Die Quelle sortiert alle Fakten nach Entfernung
/// (`factsWithDist`, `:2469-2474`) und nimmt den ersten, der Koordinaten hat,
/// freigegeben ist, im Pool einer Gruppe liegt und noch nicht gesammelt ist.
/// Freigabe und Gruppen-Pool gibt es im Neubau noch nicht, die Koordinaten
/// trägt jeder Punkt der Überlagerung; was bleibt, fragt [pickNextFact] über
/// `isOpen` beim Aufrufer an.
///
/// ## Warum `application` und nicht `domain`
///
/// Gate 6 lässt in einer Feature-Domäne nur `dart:` und die eigene Domäne zu,
/// und die Regel rechnet mit `MapPosition` und `MapOverlayPoint` aus
/// `map/domain`. `challenges/application` macht es mit `hunt_plan.dart`
/// genauso.
library;

import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';

/// Der nächste offene Fakt aus [candidates], oder `null`, wenn keiner offen
/// ist. Siehe Bibliothekskopf.
///
/// **Bei gleicher Entfernung gewinnt der frühere in der Liste**: die Quelle
/// sortiert stabil und nimmt dann mit `find` den ersten.
MapOverlayPoint? pickNextFact({
  required MapPosition user,
  required Iterable<MapOverlayPoint> candidates,
  required bool Function(String factId) isOpen,
}) {
  MapOverlayPoint? nearest;
  double nearestDistance = double.infinity;
  for (final MapOverlayPoint point in candidates) {
    if (!isOpen(point.id)) {
      continue;
    }
    final double distance = user.distanceInMetersTo(point.position);
    if (distance < nearestDistance) {
      nearest = point;
      nearestDistance = distance;
    }
  }
  return nearest;
}
