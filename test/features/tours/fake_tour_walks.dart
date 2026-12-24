import 'dart:async';

import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/map/domain/map_position.dart';

/// Echte Wege, deren Antworten der Test gibt (P142).
class FakeTourWalks {
  /// Die Anfragen, in der Reihenfolge des Eingangs.
  final List<FakeTourWalkCall> calls = <FakeTourWalkCall>[];

  /// Ob gerade keine Frage hinausgeht, wie nach einer Grenze des Servers.
  bool isPaused = false;

  /// Steht für `askTourWalkProvider`.
  TourWalkCall? ask(List<MapPosition> ring) {
    if (isPaused) {
      return null;
    }
    final FakeTourWalkCall call = FakeTourWalkCall(ring);
    calls.add(call);
    return (path: call._path.future, cancel: () => call.isCancelled = true);
  }
}

/// Eine Anfrage an [FakeTourWalks].
class FakeTourWalkCall {
  /// Merkt sich [ring].
  FakeTourWalkCall(this.ring);

  /// Start, alle Stopps, Start.
  final List<MapPosition> ring;

  final Completer<List<MapPosition>?> _path = Completer<List<MapPosition>?>();

  /// Ob jemand abgebrochen hat.
  bool isCancelled = false;

  /// Der Server antwortet, mit `null` ohne Weg.
  void answer(List<MapPosition>? path) => _path.complete(path);
}
