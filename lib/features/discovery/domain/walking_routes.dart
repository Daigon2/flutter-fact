/// Der Fußweg zu einem Fakt (P41): ein Vertrag ohne Anbieter.
///
/// Was hinausgeht, ist hier festgelegt und nicht beim Anbieter, wie bei der
/// Adresssuche (`creator/domain/place_search.dart`).
library;

/// Weiter geht niemand zu Fuß, gemessen als Luftlinie. Dieselbe Grenze zieht
/// `supabase/functions/walking-route/walking_route.ts`.
const double walkingRouteMaxMeters = 10000;

/// Eine Stelle. Der Domäne fehlt `MapPosition` (Gate 6).
typedef WalkingPoint = ({double latitude, double longitude});

/// Von wo nach wo, und alles, was der Server davon erfährt.
final class WalkingQuestion {
  /// Rundet [from] auf vier Nachkommastellen, gut zehn Meter: genug für die
  /// richtige Straße, und genauer misst das Telefon selten. Das Ziel ist ein
  /// Fakt und öffentlich.
  WalkingQuestion({required WalkingPoint from, required this.to})
    : from = (
        latitude: _fourDigits(from.latitude),
        longitude: _fourDigits(from.longitude),
      );

  /// Der Start, gerundet.
  final WalkingPoint from;

  /// Das Ziel.
  final WalkingPoint to;

  static double _fourDigits(double degrees) =>
      (degrees * 10000).roundToDouble() / 10000;

  @override
  bool operator ==(Object other) =>
      other is WalkingQuestion && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);

  /// Ohne Koordinaten (`security.md` §6).
  @override
  String toString() => 'WalkingQuestion(gesetzt)';
}

/// Was ein Fehlschlag für die nächste Anfrage heißt. Gezeigt wird in jedem
/// Fall die Luftlinie.
enum NoRouteReason {
  /// Kein Weg oder eine Störung. Ein paar Mal darf man es noch versuchen.
  failed,

  /// Der Server hat gerade zu viel zu tun. Das liegt nicht an diesem Weg.
  busy,

  /// Der Server nimmt diese Frage nicht an. Noch einmal hilft nicht.
  refused,
}

/// Der einzige Fehler einer Anfrage.
final class NoWalkingRoute implements Exception {
  /// Erzeugt den Fehler.
  const NoWalkingRoute(this.reason);

  /// Was er für die nächste Anfrage heißt.
  final NoRouteReason reason;

  @override
  String toString() => 'NoWalkingRoute(${reason.name})';
}

/// Eine laufende Anfrage.
abstract interface class WalkingRouteCall {
  /// Der Weg, mindestens zwei Stellen. Scheitert nur mit [NoWalkingRoute].
  Future<List<WalkingPoint>> get path;

  /// Bricht ab. Danach scheitert [path], falls es nicht schon fertig war.
  void cancel();
}

/// Sucht Fußwege.
abstract interface class WalkingRoutes {
  /// Beginnt eine Anfrage. `null`, wenn gerade keine hinausgeht, weil der
  /// Server um eine Pause gebeten hat oder den Dienst nicht anbietet.
  WalkingRouteCall? find(WalkingQuestion question);
}
