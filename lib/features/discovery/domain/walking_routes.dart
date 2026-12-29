/// Der Fußweg zu einem Ziel (P41) oder über einen ganzen Rundgang (P142): ein
/// Vertrag ohne Anbieter.
///
/// Was hinausgeht, ist hier festgelegt und nicht beim Anbieter, wie bei der
/// Adresssuche (`creator/domain/place_search.dart`).
library;

/// Weiter geht niemand zu Fuß, gemessen als Luftlinie. Dieselbe Grenze zieht
/// `supabase/functions/walking-route/walking_route.ts`.
const double walkingRouteMaxMeters = 10000;

/// Eine Stelle. Der Domäne fehlt `MapPosition` (Gate 6).
typedef WalkingPoint = ({double latitude, double longitude});

/// [point] auf vier Nachkommastellen, gut zehn Meter: genug für die richtige
/// Straße, und genauer misst das Telefon selten. So geht hinaus, was ein
/// Zuhause sein kann.
WalkingPoint coarseWalkingPoint(WalkingPoint point) {
  double fourDigits(double degrees) =>
      (degrees * 10000).roundToDouble() / 10000;
  return (
    latitude: fourDigits(point.latitude),
    longitude: fourDigits(point.longitude),
  );
}

/// Von wo nach wo, und alles, was der Server davon erfährt.
final class WalkingQuestion {
  /// Rundet [from]. Das Ziel ist ein Fakt und öffentlich, oder der Aufrufer hat
  /// es schon gerundet.
  WalkingQuestion({required WalkingPoint from, required this.to})
    : from = coarseWalkingPoint(from),
      via = const <WalkingPoint>[];

  /// Ein ganzer Rundgang: von [start] über alle [stops] und zurück, oder zum
  /// [goal] einer fertigen Tour. Der Start ist gerundet, die Stopps und das
  /// Ziel sind Orte der Redaktion und öffentlich.
  WalkingQuestion.tour({
    required WalkingPoint start,
    required List<WalkingPoint> stops,
    WalkingPoint? goal,
  }) : from = coarseWalkingPoint(start),
       via = List<WalkingPoint>.unmodifiable(stops),
       to = goal ?? coarseWalkingPoint(start);

  /// Der Start, gerundet.
  final WalkingPoint from;

  /// Was dazwischen liegt, in Gehreihenfolge. Leer beim Weg zu einem Ziel.
  final List<WalkingPoint> via;

  /// Das Ziel.
  final WalkingPoint to;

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
