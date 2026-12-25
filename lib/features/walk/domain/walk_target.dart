/// Das eine Ziel des Spaziergangs: die nächste noch offene Geschichte (P147).
///
/// Es wechselt beim Gehen von selbst. Ein Wechsel meldet nichts, es vibriert
/// nur bei der Ankunft.
library;

import 'package:fact_app/features/walk/domain/walk_place.dart';

/// Um so viele Meter muss eine andere Geschichte näher sein als das Ziel.
///
/// Gerechnet am 25.12.2026 auf künstlichen Wegen durch München. In der Altstadt
/// wechselt das Ziel damit 17-mal statt 45-mal je Stunde, und nur ein- bis
/// zweimal statt 19-mal gleich wieder zurück. Dafür ist es im Schnitt 2 Meter
/// weiter weg als die nächste Geschichte. Mit 15 Metern springt es noch viermal
/// je Stunde zurück, mit 40 ist fast ein Drittel der Zeit eine andere näher.
/// Eine Mindestzeit dazu ändert fast nichts.
const double walkTargetLeadInMeters = 25;

/// Das Ziel von [here] aus, `null` wenn nichts mehr offen ist.
///
/// [shownId] ist das bisherige. Es bleibt, solange es offen ist und nichts
/// anderes klar näher liegt. Bei gleicher Entfernung gewinnt die erste.
WalkStory? nextTarget({
  required WalkPosition here,
  required Iterable<WalkStory> open,
  required int? shownId,
}) {
  WalkStory? nearest;
  WalkStory? shown;
  double nearestAway = double.infinity;
  double shownAway = double.infinity;
  for (final WalkStory story in open) {
    final double away = story.distanceInMetersFrom(here);
    if (away < nearestAway) {
      nearest = story;
      nearestAway = away;
    }
    if (story.id == shownId) {
      shown = story;
      shownAway = away;
    }
  }
  return shown != null && shownAway - nearestAway < walkTargetLeadInMeters
      ? shown
      : nearest;
}
