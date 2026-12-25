/// Der Ort der letzten Meldung, solange jemand auf ihn zugeht (P147).
///
/// Bis dahin bleibt er das Ziel. Sonst zeigte der Sperrbildschirm schon den
/// nächsten, während das Handy noch für diesen vibriert. Vorschlag der Leitung
/// vom 25.12.2026. Die Werte sind auf künstlichen Wegen gerechnet.
library;

import 'dart:math' as math;

import 'package:fact_app/features/walk/domain/walk_place.dart';

/// Näher als das ist jemand da. Derselbe Abstand, ab dem sich eine Geschichte
/// immer meldet (`walkHereInMeters`): So nah steht er davor.
const double walkThereInMeters = 20;

/// So viel weiter weg als an der nächsten Stelle heißt: vorbei oder
/// abgebogen. Weniger schafft in engen Straßen schon das Schwanken des GPS.
const double walkPassedInMeters = 25;

/// So lange bleibt der Ort mindestens stehen. Vier von zehn Meldungen kommen
/// direkt davor, und wer das Handy erst aus der Tasche holt, soll ihn noch
/// sehen.
const Duration walkShortestApproach = Duration(seconds: 30);

/// Und so lange höchstens, auch wenn jemand stehen bleibt. Bis zum Ort sind es
/// 45 Sekunden, dazu kommt gut eine Minute Lesen unterwegs. Mit zwei Minuten
/// ist jeder fünfte Ort weg, bevor jemand ankommt, mit drei jeder achte. Fünf
/// bringen kaum mehr.
const Duration walkLongestApproach = Duration(minutes: 3);

/// Die Annäherung an einen gemeldeten Ort. Unveränderlich.
final class WalkApproach {
  const WalkApproach._({
    required this.story,
    required this.since,
    required this._closest,
  });

  /// Beginnt mit der Meldung um [since] für [story], bei der jemand an [here]
  /// war.
  WalkApproach.starting(
    WalkStory story, {
    required DateTime since,
    required WalkPosition here,
  }) : this._(
         story: story,
         since: since,
         closest: story.distanceInMetersFrom(here),
       );

  /// Liest eine gespeicherte Annäherung, `null` bei jeder kaputten Form.
  static WalkApproach? tryFromPayload(Object? payload) {
    if (payload case <Object?, Object?>{
      'story': final int id,
      'position': <Object?>[final num latitude, final num longitude],
      'extent': final num extent,
      'since': final String at,
      'closest': final num closest,
    }) {
      final DateTime? since = DateTime.tryParse(at);
      return since == null
          ? null
          : WalkApproach._(
              story: WalkStory(
                id: id,
                position: WalkPosition(
                  latitude: latitude.toDouble(),
                  longitude: longitude.toDouble(),
                ),
                extentInMeters: extent.toDouble(),
              ),
              since: since,
              closest: closest.toDouble(),
            );
    }
    return null;
  }

  /// Die vorderste Geschichte der Meldung.
  final WalkStory story;

  /// Wann sie sich gemeldet hat.
  final DateTime since;

  /// Wie nah jemand seitdem war.
  final double _closest;

  /// Die Annäherung um [at] am Ort [here], `null` wenn sie vorbei ist. Ohne
  /// [here] zählt nur die Zeit.
  WalkApproach? after(DateTime at, {WalkPosition? here}) {
    // Der Betrag, damit eine zurückgestellte Uhr das Ziel nicht festhält.
    final Duration age = at.difference(since).abs();
    if (age >= walkLongestApproach) {
      return null;
    }
    if (here == null) {
      return this;
    }
    final double away = story.distanceInMetersFrom(here);
    final double closest = math.min(_closest, away);
    final bool isOver =
        away < walkThereInMeters || away - closest >= walkPassedInMeters;
    return isOver && age >= walkShortestApproach
        ? null
        : WalkApproach._(story: story, since: since, closest: closest);
  }

  /// Die gespeicherte Form.
  Map<String, Object?> toPayload() => <String, Object?>{
    'story': story.id,
    'position': <double>[story.position.latitude, story.position.longitude],
    'extent': story.extentInMeters,
    'since': since.toUtc().toIso8601String(),
    'closest': _closest,
  };
}
