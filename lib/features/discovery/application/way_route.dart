/// Der Fußweg zum gezeigten Ziel (P41): wann gefragt wird, wie viel vom Weg
/// noch vor einem liegt, und wann stattdessen die Luftlinie gilt.
///
/// Gefragt wird nur, solange ein Weg gezeigt wird und die Karte zu sehen ist,
/// und nicht mit jeder Ortung:
///
/// * einmal bei „Weg zeigen“, sobald eine Ortung da ist;
/// * wieder, wenn jemand mehr als [wayRouteOffMeters] neben dem Weg geht oder
///   noch keinen hat, aber erst [wayRouteStepMeters] weiter als bei der letzten
///   Anfrage und frühestens nach [wayRoutePause];
/// * nach [wayRouteMaxFailures] Fehlschlägen oder [wayRouteMaxQuestions]
///   Anfragen für diesen Weg gar nicht mehr. Eine Pause des Servers zählt
///   nicht dazu.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ab so vielen Metern neben dem Weg lohnt eine neue Anfrage. Darunter ist es
/// oft nur das GPS, das bis 35 m ungenau sein darf.
const double wayRouteOffMeters = 60;

/// Ab so vielen Metern neben dem Weg stimmt er nicht mehr und verschwindet.
/// Höher als [wayRouteOffMeters], damit er bis zur neuen Antwort stehen bleibt
/// und nicht an einer Grenze flackert.
const double wayRouteLostMeters = 120;

/// So weit muss man seit der letzten Anfrage gegangen sein.
const double wayRouteStepMeters = 100;

/// So lange liegt mindestens zwischen zwei Anfragen.
const Duration wayRoutePause = Duration(seconds: 30);

/// So viele Fehlschläge je Weg.
const int wayRouteMaxFailures = 3;

/// So viele Anfragen je Weg.
const int wayRouteMaxQuestions = 10;

/// Wer Fußwege kennt. `null` heißt: diese Fassung fragt niemanden, und alles
/// bleibt bei der Luftlinie. Eingesetzt wird er in `bootstrap.dart`.
final walkingRoutesProvider = Provider<WalkingRoutes?>((ref) => null);

/// Die Uhr für [wayRoutePause]; der Test stellt sie.
final wayRouteClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Was die Karte über den Weg sagt.
enum WayRouteKind {
  /// Kein Weg, oder niemand, der Fußwege kennt.
  none,

  /// Luftlinie: noch keine Antwort, keine bekommen, zu weit oder abgekommen.
  beeline,

  /// Fußweg.
  onFoot,
}

/// Der Weg von der letzten Ortung bis zum Ziel.
final class WayRoute {
  /// Erzeugt den Stand.
  const WayRoute(this.kind, {this.path = const <MapPosition>[], this.meters});

  /// Kein Weg.
  static const WayRoute none = WayRoute(WayRouteKind.none);

  /// Fußweg oder Luftlinie.
  final WayRouteKind kind;

  /// Die Linie von der eigenen Stelle bis zum Ziel, leer ohne Fußweg.
  final List<MapPosition> path;

  /// Wie weit es noch ist, entlang [path] oder als Luftlinie.
  final double? meters;

  /// Ohne Koordinaten (`security.md` §6).
  @override
  String toString() => 'WayRoute(${kind.name})';
}

/// Was von [path] vor [user] liegt.
///
/// `path` beginnt bei [user], springt auf die nächste Stelle des Wegs und endet
/// bei [target], das neben der Straße liegen kann. `off` ist der Abstand zum
/// Weg. Alles zählt in `meters` mit.
({List<MapPosition> path, double meters, double off}) wayAhead(
  List<MapPosition> path, {
  required MapPosition user,
  required MapPosition target,
}) {
  MapPosition nearest = path.first;
  int next = 1;
  double off = double.infinity;
  for (int i = 1; i < path.length; i++) {
    final MapPosition candidate = _nearestOn(path[i - 1], path[i], user);
    final double distance = user.distanceInMetersTo(candidate);
    if (distance < off) {
      off = distance;
      nearest = candidate;
      next = i;
    }
  }
  final List<MapPosition> ahead = <MapPosition>[
    user,
    nearest,
    ...path.skip(next),
    target,
  ];
  double meters = 0;
  for (int i = 1; i < ahead.length; i++) {
    meters += ahead[i - 1].distanceInMetersTo(ahead[i]);
  }
  return (path: ahead, meters: meters, off: off);
}

/// Die Stelle zwischen [a] und [b], die [point] am nächsten liegt. Eben
/// gerechnet, für die Länge einer Straße ist das genau genug.
MapPosition _nearestOn(MapPosition a, MapPosition b, MapPosition point) {
  final double shrink = math.cos(point.latitude * math.pi / 180);
  final double dx = (b.longitude - a.longitude) * shrink;
  final double dy = b.latitude - a.latitude;
  final double length = dx * dx + dy * dy;
  if (length == 0) {
    return a;
  }
  final double part =
      (((point.longitude - a.longitude) * shrink * dx +
                  (point.latitude - a.latitude) * dy) /
              length)
          .clamp(0, 1);
  return MapPosition(
    latitude: a.latitude + (b.latitude - a.latitude) * part,
    longitude: a.longitude + (b.longitude - a.longitude) * part,
  );
}

/// Der Fußweg zum gezeigten Ziel. Endet mit dem Kartenbildschirm.
final wayRouteProvider = NotifierProvider.autoDispose<WayRoutes, WayRoute>(
  WayRoutes.new,
);

/// Besitzer von [wayRouteProvider].
class WayRoutes extends Notifier<WayRoute> {
  MapPosition? _target;
  MapPosition? _user;
  List<MapPosition>? _route;
  WalkingRouteCall? _call;
  MapPosition? _askedFrom;
  DateTime? _askedAt;
  int _questions = 0;
  int _failures = 0;

  @override
  WayRoute build() {
    ref.onDispose(() => _call?.cancel());
    return WayRoute.none;
  }

  /// Der Weg nach [target] wird gezeigt und jemand steht bei [user].
  ///
  /// [mayAsk] ist falsch, solange die Karte nicht zu sehen ist.
  void follow({
    required MapPosition user,
    required MapPosition target,
    required bool mayAsk,
  }) {
    if (ref.read(walkingRoutesProvider) == null) {
      return;
    }
    if (target != _target) {
      _forget();
      _target = target;
    }
    _user = user;
    if (mayAsk && _shouldAsk(user, target)) {
      _ask(user, target);
    }
    _show();
  }

  /// Der Weg ist weg. Eine Antwort, die noch kommt, zählt nicht mehr.
  void clear() {
    _forget();
    state = WayRoute.none;
  }

  bool _shouldAsk(MapPosition user, MapPosition target) {
    if (_call != null ||
        _failures >= wayRouteMaxFailures ||
        _questions >= wayRouteMaxQuestions ||
        user.distanceInMetersTo(target) > walkingRouteMaxMeters) {
      return false;
    }
    final List<MapPosition>? route = _route;
    if (route != null &&
        wayAhead(route, user: user, target: target).off <= wayRouteOffMeters) {
      return false;
    }
    final MapPosition? askedFrom = _askedFrom;
    final DateTime? askedAt = _askedAt;
    return askedFrom == null ||
        askedAt == null ||
        (user.distanceInMetersTo(askedFrom) >= wayRouteStepMeters &&
            ref.read(wayRouteClockProvider)().difference(askedAt) >=
                wayRoutePause);
  }

  void _ask(MapPosition user, MapPosition target) {
    final WalkingRouteCall? call = ref
        .read(walkingRoutesProvider)!
        .find(
          WalkingQuestion(
            from: (latitude: user.latitude, longitude: user.longitude),
            to: (latitude: target.latitude, longitude: target.longitude),
          ),
        );
    if (call == null) {
      // Nichts ging hinaus. Die nächste Ortung fragt wieder nach.
      return;
    }
    _call = call;
    _askedFrom = user;
    _askedAt = ref.read(wayRouteClockProvider)();
    _questions++;
    unawaited(_await(call));
  }

  Future<void> _await(WalkingRouteCall call) async {
    List<MapPosition>? route;
    NoRouteReason? trouble;
    try {
      route = <MapPosition>[
        for (final WalkingPoint point in await call.path)
          MapPosition(latitude: point.latitude, longitude: point.longitude),
      ];
    } on NoWalkingRoute catch (failure) {
      trouble = failure.reason;
    }
    if (!ref.mounted || !identical(_call, call)) {
      return;
    }
    _call = null;
    _route = route ?? _route;
    switch (trouble) {
      case NoRouteReason.failed:
        _failures++;
      case NoRouteReason.refused:
        _failures = wayRouteMaxFailures;
      case NoRouteReason.busy || null:
        break;
    }
    _show();
  }

  void _show() {
    final MapPosition? user = _user;
    final MapPosition? target = _target;
    if (user == null || target == null) {
      return;
    }
    final List<MapPosition>? route = _route;
    if (route != null) {
      final ({List<MapPosition> path, double meters, double off}) ahead =
          wayAhead(route, user: user, target: target);
      if (ahead.off <= wayRouteLostMeters) {
        state = WayRoute(
          WayRouteKind.onFoot,
          path: ahead.path,
          meters: ahead.meters,
        );
        return;
      }
    }
    state = WayRoute(
      WayRouteKind.beeline,
      meters: user.distanceInMetersTo(target),
    );
  }

  void _forget() {
    _call?.cancel();
    _call = null;
    _target = null;
    _user = null;
    _route = null;
    _askedFrom = null;
    _askedAt = null;
    _questions = 0;
    _failures = 0;
  }
}
