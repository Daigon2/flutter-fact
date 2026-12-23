import 'package:fact_app/features/rally/domain/round_rules.dart';

/// Ist das Team an der Station? Öffnet die Frage von selbst.
///
/// Eine ungenaue Ortung bekommt ihre Ungenauigkeit angerechnet, höchstens
/// [RoundRules.arrivalAccuracyMeters]. Genau auf der Grenze zählt als da. Der
/// Server prüft das nicht, er bekommt keine Position.
bool hasArrived({
  required double distanceMeters,
  required double accuracyMeters,
}) =>
    distanceMeters <=
    RoundRules.arrivalRadiusMeters +
        accuracyMeters.clamp(0, RoundRules.arrivalAccuracyMeters);
