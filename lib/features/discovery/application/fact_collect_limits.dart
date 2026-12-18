/// Die eine Instanz der Sammelgrenzen mit den Zahlen des Servers (P17).
///
/// `discovery/domain` darf `collection` nicht importieren und bekommt die
/// Grenzen deshalb als Wert. Hier, eine Schicht darüber, werden sie aus
/// `CollectAttempt` gesetzt, das `collect_fact` spiegelt. Wer die Regeln
/// außerhalb der Karte fragt, etwa eine Hintergrund-Ortung, nimmt dieselbe
/// Instanz.
library;

import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/discovery/domain/fact_proximity_rules.dart';

/// Sammelradius und Genauigkeitsgrenze des Servers.
const FactCollectLimits factCollectLimits = FactCollectLimits(
  radiusInMeters: CollectAttempt.collectRadiusMeters,
  maxAccuracyInMeters: CollectAttempt.maxAccuracyMeters,
);
