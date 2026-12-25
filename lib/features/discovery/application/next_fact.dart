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
/// ## Der gezeigte Fakt hat einen Vorsprung (E-1017, abweichend von der Quelle)
///
/// Die Quelle rechnet bei jeder Ortung neu. Liegen zwei Fakten fast gleich
/// weit weg, wechselt die Karte dann mit jeder GPS-Schwankung, auch im Stand.
/// Hier bleibt der gezeigte Fakt, bis ein anderer um
/// [nextFactLeadInMeters] näher ist oder sich schon einsammeln lässt.
///
/// ## Warum `application` und nicht `domain`
///
/// Gate 6 lässt in einer Feature-Domäne nur `dart:` und die eigene Domäne zu,
/// und die Regel rechnet mit `MapPosition` und `MapOverlayPoint` aus
/// `map/domain`. `challenges/application` macht es mit `hunt_plan.dart`
/// genauso.
library;

import 'package:fact_app/features/discovery/application/fact_collect_limits.dart';
import 'package:fact_app/features/discovery/domain/fact_proximity_rules.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';

/// Um so viele Meter muss ein anderer Fakt näher sein als der gezeigte.
///
/// Derselbe Wert wie `walkTargetLeadInMeters` in „Losspazieren“: Karte und
/// Spaziergang sollen dasselbe Ziel nennen. Gerechnet auf künstlichen Wegen
/// durch die Altstadt springt es mit 15 Metern noch viermal je Stunde gleich
/// wieder zurück, mit 25 ein- bis zweimal.
const double nextFactLeadInMeters = 25;

/// Der nächste offene Fakt aus [candidates], oder `null`, wenn keiner offen
/// ist. Siehe Bibliothekskopf.
///
/// **Bei gleicher Entfernung gewinnt der frühere in der Liste**: die Quelle
/// sortiert stabil und nimmt dann mit `find` den ersten.
///
/// [shownId] ist der Fakt, der gerade auf der Karte steht. Er bleibt, solange
/// er offen ist und kein anderer klar näher liegt.
MapOverlayPoint? pickNextFact({
  required MapPosition user,
  required Iterable<MapOverlayPoint> candidates,
  required bool Function(String factId) isOpen,
  String? shownId,
}) {
  double distanceOf(MapOverlayPoint point) =>
      user.distanceInMetersTo(point.position);
  final List<MapOverlayPoint> open = <MapOverlayPoint>[
    for (final MapOverlayPoint point in candidates)
      if (isOpen(point.id)) point,
  ];
  final MapOverlayPoint? nearest = nearestFact(open, distanceOf: distanceOf);
  if (nearest == null || shownId == null || nearest.id == shownId) {
    return nearest;
  }
  for (final MapOverlayPoint shown in open) {
    if (shown.id == shownId) {
      final double shownDistance = distanceOf(shown);
      final double nearestDistance = distanceOf(nearest);
      final bool onlyNearestCollects =
          factCollectLimits.collectsAt(nearestDistance) &&
          !factCollectLimits.collectsAt(shownDistance);
      final bool stays =
          !onlyNearestCollects &&
          shownDistance - nearestDistance < nextFactLeadInMeters;
      return stays ? shown : nearest;
    }
  }
  return nearest;
}
