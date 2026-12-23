/// Kennungen und Orte einer Runde.
library;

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
