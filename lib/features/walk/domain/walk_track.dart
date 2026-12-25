/// Was die letzten Ortungen verraten: wo jemand ist, wohin er geht und ob er
/// überhaupt zu Fuß unterwegs ist (P147, `docs/rebuild/p147-walk-notices.md`).
///
/// Alle Werte sind Startwerte aus einer Rechnung mit künstlichen Wegen. Auf der
/// Straße ist noch keiner geprüft.
library;

import 'dart:math' as math;

import 'package:fact_app/features/walk/domain/walk_place.dart';

/// Eine Ortung mit mehr Fehler zählt nicht. Bei 50 Metern kann sie schon in
/// der Parallelstraße liegen, darüber sagt sie über den Weg nichts mehr.
const double walkMaxErrorInMeters = 50;

/// So oft hintereinander muss ein Sprung kommen, bis er gilt. Zwischen hohen
/// Häusern springt GPS für ein, zwei Ortungen weg und kommt zurück.
const int walkFixesUntilJumpCounts = 3;

/// Über diese Zeit wird gemessen, ob jemand vorankommt. In zwei Minuten
/// schaffte es kaum jemand, der mit Kleinkind oder Rollator geht.
const Duration walkProgressWindow = Duration(minutes: 3);

/// So weit muss jemand in [walkProgressWindow] gekommen sein. Im Café, im
/// Museum und beim Warten bleibt FACT damit still.
const double walkMinProgressInMeters = 80;

/// Und mindestens so viel Mal weiter als der gemeldete Fehler der Ortung.
/// Sonst geht im Sitzen spazieren, wer schlechten Empfang hat. Mit dem
/// Vierfachen passiert das noch alle zweieinhalb Stunden, mit dem Fünffachen
/// einmal in hundert. Mehr kostet nur Meldungen.
const double walkProgressPerError = 5;

/// Weiter weg als das von der Stelle, an der jemand zuletzt war, ist er nicht
/// mehr am selben Fleck. Ohne Frist: Auch wer für die Strecke eine halbe Stunde
/// braucht, sitzt nicht still. So weit wandert das GPS im Sitzen nicht, auch
/// nicht mit dem größten Fehler, der noch zählt. Mit 150 Metern tat es das.
const double walkSameSpotInMeters = 200;

/// So lange muss jemand gehen, am Anfang und nach jeder Fahrt. Sonst meldet
/// sich FACT an jeder Ampel, an der ein Rad oder eine Tram hält.
const Duration walkFirstStretch = Duration(minutes: 1);

/// Ab diesem Tempo ist es eine Fahrt: 9 km/h, schneller als jeder Fußgänger
/// und langsamer als ein Rad.
const double walkRideSpeedInMetersPerSecond = 2.5;

/// Darunter steht jemand. Seine Richtung ist dann Zufall, und die Zeit zählt
/// nicht als Gehen.
const double walkMinSpeedInMetersPerSecond = 0.5;

/// Richtung und Tempo kommen aus den Ortungen dieser Zeit. Zwei einzelne wären
/// in der Altstadt reines Rauschen, eine längere Zeit merkt das Abbiegen spät.
const Duration _courseWindow = Duration(seconds: 30);

/// Weniger Zeit oder weniger Ortungen ergeben noch keine Richtung.
const Duration _courseMinimum = Duration(seconds: 15);
const int _courseMinimumFixes = 3;

/// Nach einer längeren Lücke weiß niemand, was dazwischen war.
const Duration _longestGap = Duration(minutes: 1);

/// Weiter weg als das plus den Fehler der Ortung ist ein Sprung: 25 Meter
/// Schwanken und 3 Meter je Sekunde, etwas mehr als [walkRideSpeedInMetersPerSecond].
const double _jumpInMeters = 25;
const double _jumpInMetersPerSecond = 3;

/// Der Weg der letzten drei Minuten. Unveränderlich.
///
/// Er wird nie gespeichert (Abschnitt 7 des Konzepts: „The path is not
/// stored“).
final class WalkTrack {
  const WalkTrack._({
    required this._recent,
    required this._jump,
    required this._trail,
    required this._course,
    required this._anchor,
    required this.position,
    required this.walkedFor,
    required this.hasMovedOn,
  });

  /// Noch keine Ortung.
  static const WalkTrack empty = WalkTrack._(
    recent: <WalkFix>[],
    jump: <WalkFix>[],
    trail: <_TrailPoint>[],
    course: null,
    anchor: null,
    position: null,
    walkedFor: Duration.zero,
    hasMovedOn: false,
  );

  /// Die Ortungen, aus denen die Richtung kommt.
  final List<WalkFix> _recent;

  /// Ortungen weit weg, denen noch niemand glaubt.
  final List<WalkFix> _jump;

  /// Geglättete Punkte seit [walkProgressWindow], dazu der jüngste davor.
  final List<_TrailPoint> _trail;

  final _Course? _course;

  /// Wo jemand zuletzt weiterkam, siehe [walkSameSpotInMeters].
  final WalkPosition? _anchor;

  /// Wo jemand ist, geglättet sobald es geht. `null`, wenn die letzte Ortung
  /// nicht zählte: Dann wird nichts entschieden.
  final WalkPosition? position;

  /// Wie lange jemand seit dem Anfang oder der letzten Fahrt geht.
  final Duration walkedFor;

  /// Ob die letzte Ortung beweist, dass jemand nicht mehr am selben Fleck ist,
  /// zu Fuß oder gefahren.
  final bool hasMovedOn;

  /// Ob jemand gerade zu Fuß unterwegs ist. Nur dann kommt eine Meldung.
  bool get isWalking {
    final _Course? course = _course;
    return position != null &&
        course != null &&
        course.speed < walkRideSpeedInMetersPerSecond &&
        walkedFor >= walkFirstStretch &&
        _hasProgress(_trail);
  }

  /// In wie vielen Sekunden jemand an [story] vorbeikommt. 0 heißt: Er steht
  /// davor. `null`, wenn der Weg nicht daran vorbeiführt.
  ///
  /// [here] ist der Abstand, der immer reicht, [corridor] der zwischen Weg und
  /// Ort.
  double? secondsUntil(
    WalkStory story, {
    required double here,
    required double corridor,
  }) {
    final _Course? course = _course;
    final WalkPosition? from = position;
    if (course == null || from == null) {
      return null;
    }
    if (story.distanceInMetersFrom(from) < here) {
      return 0;
    }
    final double speed = course.speed;
    if (speed < walkMinSpeedInMetersPerSecond) {
      return null;
    }
    final WalkOffset way = from.offsetTo(story.position);
    final double ahead =
        (way.east * course.velocity.east + way.north * course.velocity.north) /
        speed;
    if (ahead <= 0) {
      return null;
    }
    final double aside = math.sqrt(
      math.max(0, way.length * way.length - ahead * ahead),
    );
    final double extent = story.extentInMeters;
    if (aside - extent > corridor) {
      return null;
    }
    // Bis an die Fassade, nicht bis zur Mitte des Gebäudes.
    final double inside = aside < extent
        ? math.sqrt(extent * extent - aside * aside)
        : 0;
    return math.max(0, ahead - inside) / speed;
  }

  /// Der Weg mit der Ortung [fix].
  WalkTrack after(WalkFix fix) {
    if (!(fix.position.isOnEarth &&
        fix.errorInMeters >= 0 &&
        fix.errorInMeters <= walkMaxErrorInMeters)) {
      return _ignoring();
    }
    final WalkFix? last = _recent.lastOrNull;
    if (last == null) {
      return _startingAt(fix, walkedFor: walkedFor);
    }
    final Duration since = fix.measuredAt.difference(last.measuredAt);
    if (since.abs() > _longestGap) {
      return _afterGap(last, fix, since);
    }
    if (since <= Duration.zero) {
      return _ignoring();
    }
    final double moved = last.position.distanceInMetersTo(fix.position);
    final double plausible =
        _jumpInMeters +
        _jumpInMetersPerSecond * since.inSecondsExact +
        fix.errorInMeters;
    return moved > plausible ? _afterJump(fix) : _following(fix, since);
  }

  WalkTrack _following(WalkFix fix, Duration since) {
    final int known = _recent.length;
    final List<WalkFix> recent = <WalkFix>[
      for (final (int i, WalkFix old) in _recent.indexed)
        if (i > known - _courseMinimumFixes ||
            fix.measuredAt.difference(old.measuredAt) <= _courseWindow)
          old,
      fix,
    ];
    final _Course? course = _Course.of(recent);
    if (course == null) {
      return WalkTrack._(
        recent: recent,
        jump: const <WalkFix>[],
        trail: _trail,
        course: null,
        anchor: _anchor,
        position: fix.position,
        walkedFor: walkedFor,
        hasMovedOn: false,
      );
    }
    final bool rides = course.speed >= walkRideSpeedInMetersPerSecond;
    // Mit der ersten Richtung steht fest, was die Zeit davor war.
    final Duration counted = _course == null
        ? fix.measuredAt.difference(recent.first.measuredAt)
        : since;
    final List<_TrailPoint> trail = <_TrailPoint>[
      for (final (int i, _TrailPoint old) in _trail.indexed)
        if (i == _trail.length - 1 ||
            fix.measuredAt.difference(_trail[i + 1].at) < walkProgressWindow)
          old,
      (
        at: fix.measuredAt,
        position: course.position,
        errorInMeters: fix.errorInMeters,
      ),
    ];
    final bool hasMovedOn = _hasLeft(course.position);
    return WalkTrack._(
      recent: recent,
      jump: const <WalkFix>[],
      trail: trail,
      course: course,
      anchor: hasMovedOn ? course.position : _anchor,
      position: course.position,
      walkedFor: rides
          ? Duration.zero
          : course.speed >= walkMinSpeedInMetersPerSecond
          ? walkedFor + counted
          : walkedFor,
      hasMovedOn: hasMovedOn,
    );
  }

  /// Ein Sprung löscht, was den Weg davor bewies. Sonst wären 100 Meter Sprung
  /// im Café 100 Meter Vorankommen.
  WalkTrack _afterJump(WalkFix fix) {
    final WalkFix? pending = _jump.lastOrNull;
    if (pending != null && !fix.measuredAt.isAfter(pending.measuredAt)) {
      return _ignoring();
    }
    final List<WalkFix> jump = <WalkFix>[..._jump, fix];
    if (jump.length < walkFixesUntilJumpCounts) {
      return WalkTrack._(
        recent: _recent,
        jump: jump,
        trail: _trail,
        course: _course,
        anchor: _anchor,
        position: null,
        walkedFor: walkedFor,
        hasMovedOn: false,
      );
    }
    // Wer schneller fährt, als die Grenze erlaubt, „springt“ bei jeder Ortung.
    final bool rides = _isRide(jump.first, fix);
    return _startingAt(
      fix,
      walkedFor: rides ? Duration.zero : walkedFor,
      hasMovedOn: rides && _hasLeft(fix.position),
    );
  }

  WalkTrack _afterGap(WalkFix last, WalkFix fix, Duration since) {
    // Rückwärts heißt: Jemand hat die Uhr gestellt.
    if (since.isNegative) {
      return _startingAt(fix, walkedFor: walkedFor);
    }
    return _startingAt(
      fix,
      walkedFor: _isRide(last, fix) ? Duration.zero : walkedFor,
      hasMovedOn: _hasLeft(fix.position),
    );
  }

  WalkTrack _startingAt(
    WalkFix fix, {
    required Duration walkedFor,
    bool hasMovedOn = false,
  }) => WalkTrack._(
    recent: <WalkFix>[fix],
    jump: const <WalkFix>[],
    trail: const <_TrailPoint>[],
    course: null,
    anchor: hasMovedOn ? fix.position : _anchor ?? fix.position,
    position: fix.position,
    walkedFor: walkedFor,
    hasMovedOn: hasMovedOn,
  );

  WalkTrack _ignoring() => WalkTrack._(
    recent: _recent,
    jump: _jump,
    trail: _trail,
    course: _course,
    anchor: _anchor,
    position: null,
    walkedFor: walkedFor,
    hasMovedOn: false,
  );

  bool _hasLeft(WalkPosition here) =>
      (_anchor?.distanceInMetersTo(here) ?? 0) >= walkSameSpotInMeters;

  static bool _isRide(WalkFix from, WalkFix to) =>
      from.position.distanceInMetersTo(to.position) >=
      walkRideSpeedInMetersPerSecond *
          to.measuredAt.difference(from.measuredAt).inSecondsExact;

  static bool _hasProgress(List<_TrailPoint> trail) =>
      trail.isNotEmpty &&
      trail.first.position.distanceInMetersTo(trail.last.position) >=
          math.max(
            walkMinProgressInMeters,
            walkProgressPerError *
                math.max(trail.first.errorInMeters, trail.last.errorInMeters),
          );

  /// Ohne Ort, siehe [WalkPosition.toString].
  @override
  String toString() => 'WalkTrack(isWalking: $isWalking)';
}

typedef _TrailPoint = ({
  DateTime at,
  WalkPosition position,
  double errorInMeters,
});

/// Ort und Bewegung als Ausgleichsgerade durch die letzten Ortungen.
final class _Course {
  const _Course(this.position, this.velocity);

  static _Course? of(List<WalkFix> fixes) {
    final WalkFix last = fixes.last;
    if (fixes.length < _courseMinimumFixes ||
        last.measuredAt.difference(fixes.first.measuredAt) < _courseMinimum) {
      return null;
    }
    double time = 0, east = 0, north = 0;
    final List<(double, WalkOffset)> points = <(double, WalkOffset)>[
      for (final WalkFix fix in fixes)
        (
          fix.measuredAt.difference(last.measuredAt).inSecondsExact,
          last.position.offsetTo(fix.position),
        ),
    ];
    for (final (double t, WalkOffset at) in points) {
      time += t / points.length;
      east += at.east / points.length;
      north += at.north / points.length;
    }
    double spread = 0, eastward = 0, northward = 0;
    for (final (double t, WalkOffset at) in points) {
      spread += (t - time) * (t - time);
      eastward += (t - time) * (at.east - east);
      northward += (t - time) * (at.north - north);
    }
    final WalkOffset velocity = (
      east: eastward / spread,
      north: northward / spread,
    );
    return _Course(
      last.position.movedBy((
        east: east - velocity.east * time,
        north: north - velocity.north * time,
      )),
      velocity,
    );
  }

  /// Der geglättete Ort zur Zeit der letzten Ortung.
  final WalkPosition position;

  /// Meter je Sekunde.
  final WalkOffset velocity;

  double get speed => velocity.length;
}

extension on Duration {
  double get inSecondsExact => inMicroseconds / Duration.microsecondsPerSecond;
}
