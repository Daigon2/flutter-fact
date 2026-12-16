/// Die Figur schaut in die Blickrichtung (P31b), `screen-map.jsx:2691-2698`
/// am Stand `e24d67d`, eingeführt mit `89921fd`, Fassung `cd5b640`.
///
/// ## Die Regel der Quelle
///
/// ```js
/// const rel = (headingRef.current != null ? headingRef.current : 0) - map.getBearing();
/// tr.setYaw(-rel * Math.PI / 180);
/// ```
///
/// Drehung 0 heißt Rücken zur Kamera, die Figur schaut auf dem Bildschirm
/// nach oben. **Ohne Kopfwert gilt Norden**: „damit sie sich beim Drehen der
/// Karte trotzdem mitdreht“. Bei „Norden oben“ dreht sie sich dann gar
/// nicht.
///
/// ## Dieselbe Rechnung wie der Lichtkegel, und zwar wörtlich
///
/// Der Kegel dreht um `rel` im Uhrzeigersinn ([avatarBeamTurnDegrees]), die
/// Figur um `−rel` um ihre Hochachse. In der Szene von
/// `tourist-character.js` steht die Kamera bei `z = −5.4` und blickt nach
/// `+z`; Bildschirm-rechts ist dort `−x`. Eine Drehung um `−rel` lenkt den
/// Blick nach `(−sin rel, 0, cos rel)`, für ein positives `rel` also nach
/// rechts, genau wohin der Kegel zeigt. Die Herleitung steht in
/// `docs/rebuild/p31-figur.md`; ob es auf dem Bildschirm stimmt, sagt nur
/// ein Gerät.
///
/// Damit beide nie auseinanderlaufen, ruft diese Datei die Rechnung des
/// Kegels auf, statt sie nachzuschreiben, und bekommt **dieselbe**
/// Richtung: `UserMarkerCues.headingDegrees`, `null` ohne lebenden Kompass.
/// Ein toter Kompass heißt also Norden und nicht der letzte Wert; das ist die
/// Abweichung aus P30, hier für die Figur weitergeführt.
library;

import 'package:fact_app/map/presentation/avatar/avatar_beam.dart';

/// Um wie viel ganze Grad die Figur gedreht ist, in `(−180, 180]`.
///
/// Positiv heißt gegen den Uhrzeigersinn von oben gesehen, also die
/// Drehrichtung von `rotation.y` in three.js; die Brücke rechnet in
/// Bogenmaß um.
///
/// **Ganze Grad mit Absicht.** Die Quelle ruft `setYaw` bei jedem Kopfwert,
/// im selben Prozess fast kostenlos. Hier ist jeder Aufruf ein Weg über den
/// Plattformkanal, und die Brücke schickt nur einen geänderten Wert. Die
/// Rundung ist die Totzone: ein Grad an einer Figur von 53 bis 149 Punkten
/// sieht niemand, sechzig Kanalaufrufe je Sekunde schon.
///
/// [headingDegrees] `null` heißt Norden. Eine nicht endliche Zahl in einer
/// der beiden Eingaben gilt als 0: lieber keine Drehung als eine Ausnahme im
/// Bildaufbau (`round` wirft bei `NaN`).
int avatarFigureYawDegrees({
  required double? headingDegrees,
  required double mapBearingDegrees,
}) {
  final double heading = headingDegrees ?? 0;
  final double turn = avatarBeamTurnDegrees(
    headingDegrees: heading.isFinite ? heading : 0,
    mapBearingDegrees: mapBearingDegrees.isFinite ? mapBearingDegrees : 0,
  );
  final int yaw = (-turn).round();
  // `−turn` liegt in `[−180, 180)`; −180 und 180 sind dieselbe Lage und
  // sollen nicht als Änderung zählen.
  return yaw <= -180 ? yaw + 360 : yaw;
}
