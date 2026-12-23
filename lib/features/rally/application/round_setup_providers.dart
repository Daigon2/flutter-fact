/// Was die Seiten vor der Runde von außen brauchen.
///
/// `rally` kennt weder Konto noch Ortung noch Fakten. Angeschlossen wird alles
/// in `lib/app/rally/round_setup_connections.dart`; ohne Anschluss werfen die
/// Provider, damit es beim ersten Öffnen auffällt.
library;

import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Wo die Gruppe steht, soweit das Handy es weiß.
sealed class RoundPosition {
  const RoundPosition();
}

/// Es sucht noch.
final class PositionSearching extends RoundPosition {
  /// Erzeugt den Stand.
  const PositionSearching();
}

/// Gefunden.
final class PositionKnown extends RoundPosition {
  /// Erzeugt den Stand.
  const PositionKnown(this.point, {required this.accuracyMeters});

  /// Ab hier taugt eine Messung nicht mehr als Startpunkt.
  static const double tooVagueMeters = 100;

  /// Wo.
  final RoundPoint point;

  /// Wie genau.
  final double accuracyMeters;

  /// Kann die Route hier beginnen?
  bool get isGoodEnough => accuracyMeters < tooVagueMeters;
}

/// Kein Standort: verweigert, ausgeschaltet oder nie gefragt.
final class PositionMissing extends RoundPosition {
  /// Erzeugt den Stand.
  const PositionMissing({required this.canAsk});

  /// Darf die App noch fragen?
  final bool canAsk;
}

/// Das angemeldete Konto, `null` für einen Gast.
final Provider<String?> roundAccountProvider = Provider<String?>(
  (_) => throw StateError('roundAccountProvider ist nicht angeschlossen'),
);

/// Baut Routen, sobald die Fakten da sind.
final Provider<AsyncValue<RoundRoutePlanner>> roundRoutePlannerProvider =
    Provider<AsyncValue<RoundRoutePlanner>>(
      (_) =>
          throw StateError('roundRoutePlannerProvider ist nicht angeschlossen'),
    );

/// Wo die Gruppe steht.
final Provider<RoundPosition> roundPositionProvider = Provider<RoundPosition>(
  (_) => throw StateError('roundPositionProvider ist nicht angeschlossen'),
);
