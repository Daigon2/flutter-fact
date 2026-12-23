import 'dart:async';

import 'package:fact_app/features/discovery/domain/walking_routes.dart';

/// Fußwege, deren Antworten der Test gibt (P41).
class FakeWalkingRoutes implements WalkingRoutes {
  /// Die Anfragen, in der Reihenfolge des Eingangs.
  final List<FakeWalkingRouteCall> calls = <FakeWalkingRouteCall>[];

  /// Ob gerade nicht gefragt wird, wie nach einer Grenze des Servers.
  bool isPaused = false;

  @override
  WalkingRouteCall? find(WalkingQuestion question) {
    if (isPaused) {
      return null;
    }
    final FakeWalkingRouteCall call = FakeWalkingRouteCall(question);
    calls.add(call);
    return call;
  }
}

/// Eine Anfrage an [FakeWalkingRoutes].
///
/// Wie eine träge Leitung: nach [cancel] kann [answer] trotzdem noch kommen.
class FakeWalkingRouteCall implements WalkingRouteCall {
  /// Merkt sich [question].
  FakeWalkingRouteCall(this.question);

  /// Was gefragt wurde.
  final WalkingQuestion question;

  final Completer<List<WalkingPoint>> _path = Completer<List<WalkingPoint>>();

  /// Ob jemand abgebrochen hat.
  bool isCancelled = false;

  @override
  Future<List<WalkingPoint>> get path => _path.future;

  /// Der Server antwortet.
  void answer(List<WalkingPoint> path) => _path.complete(path);

  /// Der Server hat keinen Weg.
  void fail([NoRouteReason reason = NoRouteReason.failed]) =>
      _path.completeError(NoWalkingRoute(reason));

  @override
  void cancel() => isCancelled = true;
}
