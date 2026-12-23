import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/map/domain/map_camera_gate.dart'
    show shortestBearingDeltaDegrees;
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';

/// Was die Ansicht über den Weg zum Standpunkt sagt (F3).
sealed class ViewingGuide {
  const ViewingGuide();
}

/// Kein Standpunkt hinterlegt: nichts zeigen.
final class GuideNone extends ViewingGuide {
  /// Erzeugt die Antwort.
  const GuideNone();
}

/// Die App weiß nicht genau genug, wo man ist.
final class GuideUnknown extends ViewingGuide {
  /// Erzeugt die Antwort.
  const GuideUnknown();
}

/// Zu weit weg zum Hinlaufen.
final class GuideFar extends ViewingGuide {
  /// Erzeugt die Antwort.
  const GuideFar(this.meters);

  /// Der Weg.
  final double meters;
}

/// Auf dem Weg zum Standpunkt.
final class GuideWalk extends ViewingGuide {
  /// Erzeugt die Antwort.
  const GuideWalk(this.meters, {this.arrow});

  /// Der Weg.
  final double meters;

  /// Wohin es vom Handy aus geht, 0 geradeaus, positiv nach rechts. Fehlt
  /// ohne Kompass.
  final double? arrow;
}

/// Am Standpunkt, sonst gleichgültig wie.
sealed class GuideThere extends ViewingGuide {
  const GuideThere();
}

/// Am Standpunkt, aber noch in Bewegung.
final class GuideHold extends GuideThere {
  /// Erzeugt die Antwort.
  const GuideHold();
}

/// Am Standpunkt, die Richtung passt noch nicht.
final class GuideTurn extends GuideThere {
  /// Erzeugt die Antwort.
  const GuideTurn(this.degrees);

  /// Wie weit man sich dreht, positiv nach rechts. Fehlt ohne Kompass.
  final double? degrees;
}

/// Am Standpunkt mit Blick wie die Kamera.
final class GuideAligned extends GuideThere {
  /// Erzeugt die Antwort.
  const GuideAligned();
}

const double _farFrom = 1000;
const double _enterAt = 15;
const double _leaveAt = 25;
const double _fitsWithin = 15;
const double _fitsUntil = 20;
const double _movingFrom = 0.7;
const double _worstAccuracy = 30;
const Duration _oldestFix = Duration(seconds: 60);

/// Die Antwort zur Lage, mit Zahlen aus `docs/rebuild/nv1-fotos.md`, 4d.
///
/// [previous] macht Ankommen und Weggehen verschieden streng, sonst flackert
/// die Anzeige am Rand. [heading] ist die Blickrichtung des Handys, `null`
/// ohne Kompass.
ViewingGuide viewingGuide({
  required ViewingGuide previous,
  required DevicePosition? fix,
  required double? heading,
  required Standpoint? standpoint,
  required DateTime now,
}) {
  if (standpoint == null) {
    return const GuideNone();
  }
  if (fix == null ||
      fix.accuracyInMeters > _worstAccuracy ||
      now.difference(fix.measuredAtUtc) > _oldestFix) {
    return const GuideUnknown();
  }
  final MapPosition here = MapPosition(
    latitude: fix.latitude,
    longitude: fix.longitude,
  );
  final MapPosition there = MapPosition(
    latitude: standpoint.at.latitude,
    longitude: standpoint.at.longitude,
  );
  final double meters = here.distanceInMetersTo(there);
  if (meters > _farFrom) {
    return GuideFar(meters);
  }
  if (meters > (previous is GuideThere ? _leaveAt : _enterAt)) {
    return GuideWalk(
      meters,
      arrow: heading == null
          ? null
          : _turn(from: heading, to: here.bearingInDegreesTo(there)),
    );
  }
  if ((fix.speedInMetersPerSecond ?? 0) > _movingFrom) {
    return const GuideHold();
  }
  if (heading == null) {
    return const GuideTurn(null);
  }
  final double turn = _turn(from: heading, to: standpoint.bearing);
  return turn.abs() <= (previous is GuideAligned ? _fitsUntil : _fitsWithin)
      ? const GuideAligned()
      : GuideTurn(turn);
}

/// Der kurze Weg von [from] nach [to], genau gegenüber immer nach rechts.
double _turn({required double from, required double to}) {
  final double delta = shortestBearingDeltaDegrees(from, to);
  return delta == -180 ? 180 : delta;
}

/// Die Himmelsrichtung zu [bearing], als Endung von `puzzle.compass.*`.
String compassPointOf(double bearing) => const <String>[
  'N',
  'NE',
  'E',
  'SE',
  'S',
  'SW',
  'W',
  'NW',
][((bearing + 22.5) % 360) ~/ 45];
