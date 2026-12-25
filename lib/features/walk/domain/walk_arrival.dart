/// Woran jemand gerade vorbeikommt (P147, `docs/rebuild/p147-walk-notices.md`,
/// Abschnitt 3).
///
/// Jede offene Geschichte zählt. FACT sucht nicht aus, welche sich lohnt, und
/// macht keine Pause zwischen zwei Meldungen (Janek, 25.12.2026).
library;

import 'package:fact_app/features/walk/domain/walk_place.dart';
import 'package:fact_app/features/walk/domain/walk_track.dart';

/// So viele Sekunden vor dem Ort kommt die Meldung frühestens. Früher wird sie
/// oft falsch, weil jemand vorher abbiegt: Gerechnet war bei 60 Sekunden jede
/// achte für einen Ort, an dem nie jemand war, bei 45 jede dreizehnte.
const double walkLongestLeadInSeconds = 45;

/// So nah muss der Weg am Ort vorbeiführen. Weiter weg ist es meist schon die
/// Parallelstraße.
const double walkCorridorInMeters = 30;

/// Näher als das zählt immer. So nah steht jemand davor, die Laufrichtung ist
/// dann egal.
const double walkHereInMeters = 20;

/// So weit reicht eine Stelle. Geschichten zum selben Platz sind eine Meldung,
/// und wer umkehrt, bekommt sie nicht noch einmal.
const double walkSpotInMeters = 40;

/// Die Geschichten der Stelle, an der jemand gerade ankommt, leer bei keiner.
///
/// Vorn steht die, an der er zuerst vorbeikommt. [open] sind Geschichten, die
/// sich noch melden dürfen, [reported] die Stellen dieses Spaziergangs.
List<WalkStory> storiesReached({
  required WalkTrack track,
  required Iterable<WalkStory> open,
  required List<WalkPosition> reported,
}) {
  final WalkPosition? here = track.position;
  if (here == null || !track.isWalking) {
    return const <WalkStory>[];
  }
  final List<WalkStory> fresh = <WalkStory>[
    for (final WalkStory story in open)
      if (!isAtReportedSpot(story, reported)) story,
  ];
  WalkStory? first;
  double firstIn = 0;
  double firstAway = 0;
  for (final WalkStory story in fresh) {
    final double? seconds = track.secondsUntil(
      story,
      here: walkHereInMeters,
      corridor: walkCorridorInMeters,
    );
    if (seconds == null || seconds > walkLongestLeadInSeconds) {
      continue;
    }
    final double away = story.distanceInMetersFrom(here);
    if (first == null ||
        seconds < firstIn ||
        (seconds == firstIn && away < firstAway)) {
      first = story;
      firstIn = seconds;
      firstAway = away;
    }
  }
  if (first == null) {
    return const <WalkStory>[];
  }
  return <WalkStory>[
    first,
    for (final WalkStory story in fresh)
      if (!identical(story, first) && _isSameSpot(first.position, story)) story,
  ];
}

/// Ob sich die Stelle von [story] in diesem Spaziergang schon gemeldet hat.
bool isAtReportedSpot(WalkStory story, List<WalkPosition> reported) =>
    reported.any((WalkPosition spot) => _isSameSpot(spot, story));

bool _isSameSpot(WalkPosition spot, WalkStory story) =>
    spot.distanceInMetersTo(story.position) <= walkSpotInMeters;
