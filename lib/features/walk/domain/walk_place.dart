/// Punkt, Ortung und Geschichte, so weit „Losspazieren“ sie kennen muss (P147).
///
/// Ein eigener Punkt, weil jede Domäne ihren behält (D-9): `MapPosition`
/// gehört der Karte, und eine Feature-Domäne darf dorthin nicht zeigen
/// (Gate 6).
library;

import 'dart:math' as math;

/// Meter nach Osten und Norden.
typedef WalkOffset = ({double east, double north});

/// Meter je Breitengrad, mit demselben Erdradius wie `MapPosition`.
const double _metersPerDegree = 6371000 * math.pi / 180;

/// Ein Punkt in Dezimalgrad.
final class WalkPosition {
  /// Erzeugt einen Punkt ohne Prüfung.
  const WalkPosition({required this.latitude, required this.longitude});

  /// Liest einen gespeicherten Punkt, `null` bei jeder kaputten Form.
  static WalkPosition? tryFromPayload(Object? payload) {
    if (payload case <Object?>[final num latitude, final num longitude]) {
      final WalkPosition position = WalkPosition(
        latitude: latitude.toDouble(),
        longitude: longitude.toDouble(),
      );
      return position.isOnEarth ? position : null;
    }
    return null;
  }

  /// Breitengrad.
  final double latitude;

  /// Längengrad.
  final double longitude;

  /// Ob es den Punkt gibt. NaN und unendlich gibt es nicht.
  bool get isOnEarth => latitude.abs() <= 90 && longitude.abs() <= 180;

  /// Der Weg zu [other], gerechnet wie auf einer ebenen Karte.
  ///
  /// Auf ein paar Kilometer stimmt das auf den Zentimeter, und Ausgleichsgerade
  /// und Abstand vom Weg rechnen damit direkt weiter.
  WalkOffset offsetTo(WalkPosition other) => (
    east:
        (other.longitude - longitude) *
        _metersPerDegree *
        math.cos((latitude + other.latitude) / 2 * math.pi / 180),
    north: (other.latitude - latitude) * _metersPerDegree,
  );

  /// Der Punkt, der um [offset] daneben liegt.
  WalkPosition movedBy(WalkOffset offset) {
    final double north = latitude + offset.north / _metersPerDegree;
    return WalkPosition(
      latitude: north,
      longitude:
          longitude +
          offset.east /
              (_metersPerDegree *
                  math.cos((latitude + north) / 2 * math.pi / 180)),
    );
  }

  /// Abstand in Metern.
  double distanceInMetersTo(WalkPosition other) => offsetTo(other).length;

  /// Die gespeicherte Form.
  List<Object?> toPayload() => <Object?>[latitude, longitude];

  /// Ohne die Zahlen: genaue Koordinaten gehören in kein Log
  /// (`docs/engineering/security.md` §6).
  @override
  String toString() => 'WalkPosition(gesetzt)';
}

/// Rechnen mit einem Weg in Metern.
extension WalkOffsetLength on WalkOffset {
  /// Wie lang er ist.
  double get length => math.sqrt(east * east + north * north);
}

/// Eine Ortung, wie sie vom Gerät kommt.
///
/// Gebraucht wird etwa alle fünf bis zehn Sekunden eine, auch im Stehen. Nach
/// mehr als einer Minute ohne beginnt der Beweis, dass jemand vorankommt, von
/// vorn (`WalkTrack`).
final class WalkFix {
  /// Erzeugt eine Ortung ohne Prüfung.
  const WalkFix({
    required this.position,
    required this.errorInMeters,
    required this.measuredAt,
  });

  /// Wo.
  final WalkPosition position;

  /// Wie weit sie danebenliegen kann, nach Angabe des Geräts.
  final double errorInMeters;

  /// Wann gemessen wurde.
  final DateTime measuredAt;

  /// Ohne den Ort, siehe [WalkPosition.toString].
  @override
  String toString() => 'WalkFix(errorInMeters: $errorInMeters)';
}

/// Eine offene Geschichte: eine, die noch nicht eingesammelt ist, ob gelesen
/// oder nicht. Was heute schon gemeldet wurde, weiß der Tag selbst
/// (`WalkDay`).
final class WalkStory {
  /// Erzeugt eine Geschichte.
  const WalkStory({
    required this.id,
    required this.position,
    this.extentInMeters = 0,
  });

  /// Die Nummer des Fakts.
  final int id;

  /// Wo sie spielt.
  final WalkPosition position;

  /// Wie weit das Gebäude um den Punkt reicht. Die Frauenkirche hat ihren
  /// Punkt im Kirchenschiff, wer außen vorbeigeht, kommt ihm nie nahe. Das Feld
  /// gibt es am Fakt noch nicht (D126), ohne Angabe zählt der Punkt.
  final double extentInMeters;

  /// Ob sich mit Ort und Ausdehnung rechnen lässt.
  bool get isPlaced =>
      position.isOnEarth && extentInMeters >= 0 && extentInMeters.isFinite;

  /// Wie weit es von [from] bis an den Rand ist, 0 mittendrin.
  double distanceInMetersFrom(WalkPosition from) =>
      math.max(0, from.distanceInMetersTo(position) - extentInMeters);
}
