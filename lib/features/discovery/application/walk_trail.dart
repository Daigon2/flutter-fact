/// Der gelaufene Weg dieser Sitzung, für die gekaufte Spur (P44d).
///
/// Vorlage ist `screen-map.jsx:2752-2885` (`mapWalkTrackRef`): Punkte ab 5 m
/// Abstand, höchstens 500, die ältesten fallen zuerst weg. **Ob jemand
/// überhaupt gegangen ist, entscheidet dagegen die gemeinsame Regel
/// [walkedStep]** (E-430): Mit den 5 m der Quelle allein wuchs die Spur im
/// Stehen um 130 bis 1.470 m in zehn Minuten und verdrängte dabei den echten
/// Weg aus den 500 Punkten. Gezeichnet wird mit der milderen Grenze
/// [walkedDrawingFactor], sonst fehlten Hausecken.
///
/// Bis zum nächsten Schritt sammelt [_tail] die Punkte dazwischen. So bleibt
/// die Linie so fein wie vorher und reicht bis an die Figur, sie wächst aber
/// erst, wenn wirklich jemand geht.
///
/// Reiner Wert ohne Flutter und ohne Riverpod; wer ihn hält, steht in
/// `walk_trail_providers.dart`. Nie gespeichert: der Weg lebt nur im
/// Speicher und nur, solange eine Spur angezogen ist.
library;

import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/walked_step.dart';

/// Die Teilstücke des gelaufenen Wegs.
final class WalkTrail {
  const WalkTrail._(this.segments, this._anchor, this._tail);

  /// Noch nichts gelaufen.
  static const WalkTrail empty = WalkTrail._(
    <List<MapPosition>>[],
    null,
    <MapPosition>[],
  );

  /// Kleinster Abstand zweier gezeichneter Punkte (`d < 5`).
  static const double minStepInMeters = 5;

  /// Höchstzahl der Punkte (`MAP_TRAIL_MAX_PTS`).
  static const int maxPoints = 500;

  /// So viel länger darf der Weg über einen Punkt sein als der gerade. Eine
  /// Hausecke im rechten Winkel hat höchstens 1,42 und bleibt.
  static const double _maxDetour = 1.5;

  /// Die bestätigten Teilstücke, das älteste zuerst. Eins davon kann einen
  /// einzigen Punkt haben; gezeichnet wird [drawable].
  final List<List<MapPosition>> segments;

  /// Der letzte gezählte Punkt, siehe [walkedStep].
  final MapPosition? _anchor;

  /// Der Weg vom Anker zur Figur. Es bleiben nur Punkte, die auf dem Weg
  /// dorthin liegen: Zittern und Umkehren falten sich darin zusammen.
  final List<MapPosition> _tail;

  /// Die Teilstücke mit mindestens zwei Punkten, die eine Linie ergeben, das
  /// letzte bis an die Figur.
  ///
  /// Wer noch keinen Schritt gegangen ist, sieht nichts. Ein Stummel, der im
  /// Sitzen um die Figur kreist, wäre schlechter als keine Spur.
  List<List<MapPosition>> get drawable => <List<MapPosition>>[
    for (final (int i, List<MapPosition> segment) in segments.indexed)
      if (segment.length >= 2)
        i == segments.length - 1
            ? <MapPosition>[...segment, ..._tail]
            : segment,
  ];

  /// Der Weg nach der Ortung [at] mit [accuracyInMeters].
  WalkTrail add(MapPosition at, {required double accuracyInMeters}) {
    if (!isUsableForWalking(accuracyInMeters)) {
      return this;
    }
    // Ohne Tempo: die Spur zeigt wie in der Quelle auch die Fahrt mit dem
    // Rad. Nur beim Zählen macht das einen Unterschied.
    switch (walkedStep(
      anchor: _anchor,
      at: at,
      accuracyInMeters: accuracyInMeters,
      factor: walkedDrawingFactor,
    )) {
      case WalkedStep.ignored:
        return WalkTrail._(segments, _anchor, _tailTo(at));
      case WalkedStep.walked || WalkedStep.rode:
        final List<MapPosition> tail = _tailTo(at);
        return _confirmed(
          _extended(<MapPosition>[...tail, if (tail.lastOrNull != at) at]),
          at,
        );
      case WalkedStep.anchored:
        return _confirmed(<List<MapPosition>>[
          <MapPosition>[at],
        ], at);
      case WalkedStep.jumped:
        // Was bis zum Sprung zu sehen war, bleibt stehen.
        return _confirmed(<List<MapPosition>>[
          if (segments.last.length < 2) ...segments else ..._extended(_tail),
          <MapPosition>[at],
        ], at);
    }
  }

  /// Die Teilstücke, das letzte um [points] verlängert.
  List<List<MapPosition>> _extended(List<MapPosition> points) =>
      <List<MapPosition>>[
        ...segments.take(segments.length - 1),
        <MapPosition>[...segments.last, ...points],
      ];

  List<MapPosition> _tailTo(MapPosition at) {
    final MapPosition anchor = _anchor!;
    final double reach = anchor.distanceInMetersTo(at);
    final List<MapPosition> kept = <MapPosition>[
      ..._tail.takeWhile((MapPosition point) {
        final double there = anchor.distanceInMetersTo(point);
        return there < reach &&
            there + point.distanceInMetersTo(at) <= reach * _maxDetour;
      }),
    ];
    if ((kept.lastOrNull ?? anchor).distanceInMetersTo(at) >= minStepInMeters) {
      kept.add(at);
    }
    return List<MapPosition>.unmodifiable(kept);
  }

  static WalkTrail _confirmed(
    List<List<MapPosition>> segments,
    MapPosition at,
  ) {
    int surplus =
        segments.fold<int>(0, (int n, List<MapPosition> s) => n + s.length) -
        maxPoints;
    final List<List<MapPosition>> kept = <List<MapPosition>>[];
    for (final List<MapPosition> segment in segments) {
      final int cut = surplus.clamp(0, segment.length);
      surplus -= cut;
      if (cut < segment.length) {
        kept.add(List<MapPosition>.unmodifiable(segment.skip(cut)));
      }
    }
    return WalkTrail._(kept, at, const <MapPosition>[]);
  }
}
