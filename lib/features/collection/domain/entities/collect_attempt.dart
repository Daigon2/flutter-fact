import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';

/// Ein Versuch, einen Fakt vor Ort zu sammeln.
///
/// ## Warum [factId] eine Zahl ist und kein `FactId`
///
/// `FactId` gehört dem Feature `facts`, und eine Feature-Domäne darf keine
/// andere importieren (`docs/architecture/dependency-rules.md`, Regel 10;
/// nur `lib/kernel/` ist für alle da). Die Anwendungsschicht übersetzt.
///
/// ## Die Operationskennung gehört zum Versuch
///
/// Wer nach einem Netzfehler erneut sendet, schickt **denselben** Versuch mit
/// derselben [operationId]. Dann antwortet der Server mit der gespeicherten
/// Antwort, statt ein zweites Mal zu buchen. Ein neuer Gang zum Fakt ist ein
/// neuer Versuch mit neuer Kennung.
class CollectAttempt {
  /// [measuredAtUtc] muss UTC sein; eine lokale Zeit würde beim Server um
  /// die Zeitzone verschoben ankommen und als veraltet gelten.
  CollectAttempt({
    required this.factId,
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.measuredAtUtc,
    required this.operationId,
  }) {
    if (!measuredAtUtc.isUtc) {
      throw ArgumentError.value(
        measuredAtUtc,
        'measuredAtUtc',
        'muss UTC sein',
      );
    }
  }

  /// Schlechteste GPS-Genauigkeit, die der Server annimmt, in Metern.
  static const double maxAccuracyMeters = 30;

  /// Ältester Messzeitpunkt relativ zum Eingang beim Server.
  static const Duration maxMeasurementAge = Duration(seconds: 30);

  /// Größter Uhrenvorsprung, den der Server einem Gerät erlaubt.
  static const Duration maxFutureSkew = Duration(seconds: 5);

  /// Sammelradius des Servers in Metern (`st_dwithin(..., 50)`).
  static const double collectRadiusMeters = 50;

  /// Die Nummer des Fakts, `public.facts.id`.
  final int factId;

  /// Breite der Messung in Grad.
  final double latitude;

  /// Länge der Messung in Grad.
  final double longitude;

  /// Horizontale Genauigkeit der Messung in Metern.
  final double accuracyMeters;

  /// Zeitpunkt der Messung, UTC.
  final DateTime measuredAtUtc;

  /// UUID dieses Versuchs, siehe die Klassendoku.
  final String operationId;

  /// Wendet die Regeln an, die der Server ohnehin prüft, und spart so einen
  /// Aufruf, der sicher abgelehnt würde. `null` heißt: senden.
  ///
  /// Die 50 m prüft diese Methode nicht, dafür fehlt ihr der Ort des Fakts;
  /// das macht die Oberfläche mit der Restdistanz (P08). Der Server bleibt
  /// die Instanz, die entscheidet.
  CollectFailure? precheck({required DateTime nowUtc}) {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      return const CollectInvalidPosition(code: 'precheck');
    }
    if (!accuracyMeters.isFinite ||
        accuracyMeters < 0 ||
        accuracyMeters > maxAccuracyMeters) {
      return const CollectGpsTooInaccurate(code: 'precheck');
    }
    final Duration age = nowUtc.difference(measuredAtUtc);
    if (age > maxMeasurementAge || -age > maxFutureSkew) {
      return const CollectMeasurementStale(code: 'precheck');
    }
    return null;
  }
}
