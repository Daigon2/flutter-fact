/// Die Schrift auf einem Buchrücken: weiß oder dunkel, je nach Stadtfarbe
/// (J47, P58).
///
/// Die Quelle schreibt auf jeden Rücken Weiß, den Zähler `/gesamt` mit
/// Deckkraft 0,55 und die Bandnummer mit 0,55 (`screen-wallet.jsx:986-1006`).
/// Gemessen (P57): halbtransparent 2,7 bis 3,9 : 1, und auf dem Ocker von
/// Weimar (`#9A7C10`) bliebe selbst volles Weiß bei 4,0 : 1. Deshalb wählt
/// jeder Rücken die Schrift mit dem höheren Kontrast zu seiner Grundfarbe,
/// deckend. Bei den zwölf Städten heute ist das elfmal Weiß und einmal Dunkel.
library;

import 'package:fact_app/features/collection/presentation/library_look.dart';
import 'package:flutter/painting.dart';

/// Die dunkle Schrift, das Dunkel des Goldbands ([libraryBookRibbonColors]).
const Color libraryBookDarkInk = Color(0xFF1A1208);

/// Was auf einem Rücken zur Schrift gehört: die Schriftfarbe, die Platte
/// unter dem Zähler, deren Linien und der Schatten unter dem Titel.
typedef LibrarySpineInk = ({
  Color text,
  Color plate,
  Color plateLine,
  List<Shadow> shadows,
});

const Color _white = Color(0xFFFFFFFF);

/// Die Schrift für einen Rücken mit der Grundfarbe [body].
///
/// Weiße Schrift behält die Platte der Quelle (Schwarz 0x38) und den Schatten.
/// Dunkle Schrift bekommt eine helle Platte (Weiß 0x38): eine abgedunkelte
/// Platte nähme dunkler Schrift genau den Kontrast, den sie braucht (Weimar:
/// 3,1 statt 6,6 : 1). Ein Schatten unter dunkler Schrift wäre ein Schmutzrand.
LibrarySpineInk librarySpineInkOn(Color body) {
  final bool light =
      _contrast(_white, body) >= _contrast(libraryBookDarkInk, body);
  return light
      ? (
          text: _white,
          plate: libraryCounterPlateColor,
          plateLine: libraryCounterPlateLineColor,
          shadows: const <Shadow>[libraryBookTitleShadow],
        )
      : (
          text: libraryBookDarkInk,
          plate: const Color(0x38FFFFFF),
          plateLine: libraryBookDarkInk.withAlpha(0x52),
          shadows: const <Shadow>[],
        );
}

double _contrast(Color a, Color b) {
  final double x = a.computeLuminance();
  final double y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}
