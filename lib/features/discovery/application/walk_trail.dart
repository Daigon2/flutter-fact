/// Der gelaufene Weg dieser Sitzung, für die gekaufte Spur (P44d).
///
/// Regeln aus `screen-map.jsx:2752-2885` (`mapWalkTrackRef`): nur Ortungen
/// bis 30 m Genauigkeit, mindestens 5 m Abstand zum letzten Punkt, ein Sprung
/// über 200 m (GPS-Ausreißer, App lange im Hintergrund) beginnt ein neues
/// Teilstück statt einer Linie quer durch die Stadt, höchstens 500 Punkte,
/// die ältesten fallen zuerst weg.
///
/// Reiner Wert ohne Flutter und ohne Riverpod; wer ihn hält, steht in
/// `walk_trail_providers.dart`. Nie gespeichert: der Weg lebt nur im
/// Speicher und nur, solange eine Spur angezogen ist.
library;

import 'package:fact_app/map/domain/map_position.dart';

/// Die Teilstücke des gelaufenen Wegs.
final class WalkTrail {
  const WalkTrail._(this.segments, this._last);

  /// Noch nichts gelaufen.
  static const WalkTrail empty = WalkTrail._(<List<MapPosition>>[], null);

  /// Gröbste Ortung, die zählt (`acc <= 30`).
  static const double maxAccuracyInMeters = 30;

  /// Kleinster Abstand zum letzten Punkt (`d < 5`).
  static const double minStepInMeters = 5;

  /// Ab hier beginnt ein neues Teilstück (`d > 200`).
  static const double jumpInMeters = 200;

  /// Höchstzahl der Punkte (`MAP_TRAIL_MAX_PTS`).
  static const int maxPoints = 500;

  /// Die Teilstücke, das älteste zuerst. Eins davon kann einen einzigen
  /// Punkt haben; gezeichnet wird [drawable].
  final List<List<MapPosition>> segments;

  /// Die letzte angenommene Ortung, auch nach einem Sprung.
  final MapPosition? _last;

  /// Die Teilstücke mit mindestens zwei Punkten, die eine Linie ergeben.
  List<List<MapPosition>> get drawable => <List<MapPosition>>[
    for (final List<MapPosition> segment in segments)
      if (segment.length >= 2) segment,
  ];

  /// Der Weg nach der Ortung [at] mit [accuracyInMeters].
  WalkTrail add(MapPosition at, {required double accuracyInMeters}) {
    if (!(accuracyInMeters <= maxAccuracyInMeters)) {
      return this;
    }
    final MapPosition? last = _last;
    if (last == null) {
      return WalkTrail._(<List<MapPosition>>[
        ...segments,
        <MapPosition>[at],
      ], at);
    }
    final double distance = last.distanceInMetersTo(at);
    if (distance < minStepInMeters) {
      return this;
    }
    final List<List<MapPosition>> next = <List<MapPosition>>[
      for (final List<MapPosition> segment in segments)
        List<MapPosition>.of(segment),
    ];
    if (next.isEmpty) {
      next.add(<MapPosition>[]);
    }
    if (distance > jumpInMeters && next.last.isNotEmpty) {
      next.add(<MapPosition>[]);
    }
    next.last.add(at);

    int total = next.fold<int>(0, (int n, List<MapPosition> s) => n + s.length);
    while (total > maxPoints && next.isNotEmpty) {
      final List<MapPosition> first = next.first;
      final int cut = first.length < total - maxPoints
          ? first.length
          : total - maxPoints;
      first.removeRange(0, cut);
      total -= cut;
      if (first.isEmpty && next.length > 1) {
        next.removeAt(0);
      } else if (first.isEmpty) {
        break;
      }
    }
    return WalkTrail._(<List<MapPosition>>[
      for (final List<MapPosition> segment in next)
        List<MapPosition>.unmodifiable(segment),
    ], at);
  }
}
