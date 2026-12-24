/// Was das Kaufblatt zu einer Spur oder einem Funkeln zeigt (P121, E-639).
///
/// Vorher stand dort das Emoji des Teils, und niemand sah vor dem Kauf, was
/// er bekommt. Gezeichnet wird, was die Karte auch zeichnet: dieselben Striche
/// und dieselben Teilchen. Hier und nicht im Kiosk, aus demselben Grund wie
/// `kiosk_effects_composition.dart`.
library;

import 'package:fact_app/app/kiosk/kiosk_effects_composition.dart';
import 'package:fact_app/features/discovery/application/map_kiosk_effects.dart';
import 'package:fact_app/features/discovery/presentation/map_sparkle_burst.dart';
import 'package:fact_app/features/discovery/presentation/map_walk_trail_sample.dart';
import 'package:flutter/material.dart';

/// Die Vorschau zu [itemKey], `null` bei allem, was die Karte nicht zeichnet.
Widget? kioskEffectPreviewOf(String itemKey) {
  final MapWalkTrailStyle? trail = mapWalkTrailStyleOfItems(<String, String>{
    'trail': itemKey,
  });
  if (trail != null) {
    return MapWalkTrailSample(style: trail);
  }
  return collectSparkleOfItems(<String, String>{'sparkle': itemKey})
      ? const _RestingSparkle()
      : null;
}

/// Das Funkeln aus der Mitte. Es fliegt einmal los und bleibt auf halbem Weg
/// stehen, damit man es in Ruhe ansehen kann.
class _RestingSparkle extends StatelessWidget {
  const _RestingSparkle();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints box) => MapSparkleBurst(
      // Die Teilchen steigen im Schnitt um 20, am Ruhepunkt um 14.
      origin: box.biggest.center(const Offset(0, 14)),
      startAt: MediaQuery.disableAnimationsOf(context) ? mapSparkleRest : 0,
      stopAt: mapSparkleRest,
    ),
  );
}
