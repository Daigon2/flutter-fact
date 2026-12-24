/// Kennungen und Orte einer Runde.
library;

import 'dart:math' as math;

/// Kennung einer Runde.
final class RoundId {
  /// Erzeugt die Kennung aus dem Wert des Servers.
  const RoundId(this.value);

  /// Die Kennung als Text.
  final String value;

  @override
  bool operator ==(Object other) => other is RoundId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'RoundId($value)';
}

/// Kennung einer Person **in dieser Runde**, nie die ihres Kontos.
final class MemberId {
  /// Erzeugt die Kennung aus dem Wert des Servers.
  const MemberId(this.value);

  /// Die Kennung als Text.
  final String value;

  @override
  bool operator ==(Object other) => other is MemberId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'MemberId($value)';
}

/// Ein Ort auf der Karte: Startpunkt oder Station, nie eine Person.
final class RoundPoint {
  /// Erzeugt einen Ort.
  const RoundPoint(this.latitude, this.longitude);

  /// Geografische Breite in Grad.
  final double latitude;

  /// Geografische Länge in Grad.
  final double longitude;

  /// Derselbe Ort, auf etwa 100 m genau (E-471).
  ///
  /// Für den eigenen Standort, bevor er das Handy verlässt: Wer zu Hause
  /// startet, soll nicht mit dem Code seine Haustür verraten. Ein festes
  /// Gitter und kein Zufall, sonst käme die Adresse im Mittel vieler Runden
  /// wieder heraus.
  RoundPoint get coarse {
    const double step = 0.0009;
    double onGrid(double value, double step) =>
        double.parse(((value / step).round() * step).toStringAsFixed(6));
    final double row = onGrid(latitude, step);
    // Längengrade rücken nach Norden zusammen. Aus der Reihe berechnet, damit
    // alle Punkte eines Felds dieselbe Weite bekommen.
    final double width = step / math.max(0.01, math.cos(row * math.pi / 180));
    return RoundPoint(row, onGrid(longitude, width));
  }

  /// Luftlinie zu [other] in Metern, auf einer Kugel gerechnet wie überall in
  /// der App.
  double metersTo(RoundPoint other) {
    const double radius = 6371000;
    double rad(double degrees) => degrees * math.pi / 180;
    final double lat = math.sin(rad(other.latitude - latitude) / 2);
    final double lng = math.sin(rad(other.longitude - longitude) / 2);
    final double s =
        lat * lat +
        math.cos(rad(latitude)) * math.cos(rad(other.latitude)) * lng * lng;
    return 2 * radius * math.atan2(math.sqrt(s), math.sqrt(1 - s));
  }

  @override
  bool operator ==(Object other) =>
      other is RoundPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'RoundPoint($latitude, $longitude)';
}
