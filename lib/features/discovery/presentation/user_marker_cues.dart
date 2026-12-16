/// Was der Kartenbildschirm der Figur mitgibt, P30.
///
/// ## Warum es diese Klasse gibt
///
/// Die Figur liegt in `map/presentation/avatar/` (Regel 19), und dieses
/// Feature darf von dort nichts sehen (Regel 18). Was sie auslöst, weiß aber
/// nur der Kartenbildschirm: ob ein Kompass lebt, wann gesammelt wurde und ob
/// die Kamera gerade folgt. Also baut der Kompositions-Adapter in
/// `app_routes.dart` die Figur aus diesen Hinweisen, dieselbe Bauform wie
/// `mapSurface` und `huntOverlay`.
///
/// Die Felder sind reine Flutter-Typen und nichts aus `map/`. Damit hängt
/// keine der beiden Seiten an der anderen, nur der Adapter kennt beide.
///
/// ## Warum `ValueListenable` und nicht Werte
///
/// Der Kompass liefert bis zu 60 Kopfwerte je Sekunde. Als Wert im
/// Konstruktor müsste der ganze Kartenbildschirm bei jedem neu bauen; als
/// `ValueListenable` baut nur der Kegel neu. Der Jubel ist ein Zähler aus
/// demselben Grund: ein Ereignis ohne Neuaufbau des Bildschirms.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Baut die Figur aus den [UserMarkerCues] des Kartenbildschirms.
typedef UserMarkerBuilder = Widget Function(UserMarkerCues cues);

/// Die Hinweise des Kartenbildschirms an die Figur.
@immutable
class UserMarkerCues {
  /// Erzeugt die Hinweise.
  const UserMarkerCues({
    required this.headingDegrees,
    required this.cheers,
    required this.onTap,
    required this.tapLabel,
  });

  /// Die Blickrichtung für den Lichtkegel in Grad, `null` heißt kein Kegel.
  ///
  /// Siehe [avatarBeamHeading] für die Regel.
  final ValueListenable<double?> headingDegrees;

  /// Wie oft die Figur bisher jubeln sollte: beim Sammeln und beim Antippen.
  final ValueListenable<int> cheers;

  /// Ein Tipp auf die Figur.
  final VoidCallback onTap;

  /// Der Text für Bildschirmleser, `map.avatarTapAria`.
  final String tapLabel;
}

/// Welche Richtung der Lichtkegel zeigt, oder `null` für keinen Kegel.
///
/// **Nur mit einem Kompass, der lebt.** [hasHeading] ist `false`, solange
/// kein einziger Kopfwert kam; das ist die Regel der Quelle
/// (`headingRef.current == null`, `screen-map.jsx:2702`). [compassDead] ist
/// die Erweiterung des Neubaus: die Quelle behält den letzten Wert für
/// immer, und ihr eigener Satz („Ohne Kompass kein Kegel: er würde eine
/// Richtung behaupten“) gilt für einen Wert, der seit fünf Sekunden nicht
/// mehr kommt, genauso.
///
/// [smoothedDegrees] ist der geglättete Wert, derselbe, mit dem die Karte
/// mitdreht (`headingRef.current = smoothBearing`, `screen-map.jsx:4319`).
double? avatarBeamHeading({
  required bool hasHeading,
  required bool compassDead,
  required double smoothedDegrees,
}) {
  if (!hasHeading || compassDead) {
    return null;
  }
  return smoothedDegrees;
}
