import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// `scrollPadding` für ein mehrzeiliges Feld, unter dem in derselben Rolle nur
/// noch der Zähler und die Knöpfe stehen (P121, E-694).
///
/// Von Haus aus rollt Flutter nur die Zeile mit dem Strich über die Tastatur,
/// der Rest bleibt verdeckt. Hiermit rollt es so weit wie möglich nach unten
/// und lässt dabei über der Zeile noch Platz für ihren Rand.
EdgeInsets keyboardScrollPadding(BuildContext context) {
  final MediaQueryData media = MediaQuery.of(context);
  final double free =
      media.size.height - media.padding.top - media.viewInsets.bottom;
  final double line = media.textScaler.scale(24);
  return const EdgeInsets.all(
    20,
  ).copyWith(bottom: math.max(20, free - 2 * line - 40));
}
