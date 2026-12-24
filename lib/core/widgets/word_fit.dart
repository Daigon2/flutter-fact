import 'dart:math' as math;

import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:flutter/widgets.dart';

/// [style], höchstens so weit verkleinert, dass das längste Wort von [text] in
/// [maxWidth] passt (P123).
///
/// Bei doppelter Schrift auf 320 Pixeln ist „Datenschutzerklärung“ breiter als
/// die Zeile und bräche mitten im Wort. Passt schon alles, kommt [style]
/// unverändert zurück.
TextStyle keepingWordsWhole(
  BuildContext context,
  String text,
  TextStyle style, {
  required double maxWidth,
}) {
  final double word = longestWordWidth(context, text, style);
  final double? size = style.fontSize;
  if (size == null || word <= maxWidth) {
    return style;
  }
  // Abgerundet auf Zehntel: die Schrift rundet ihre Breiten selbst.
  return style.copyWith(
    fontSize: (size * maxWidth / word * 10).floorToDouble() / 10,
  );
}

/// Die Schriftgröße des Geräts für [text], höchstens so weit verkleinert, dass
/// er mit allen Zeilen in [maxWidth] mal [maxHeight] passt und kein Wort
/// bricht. Nie unter die Größe aus [style] (E-612).
///
/// Gezeichnet wird das Ergebnis mit `TextScaler.noScaling`, die Vergrößerung
/// ist darin schon enthalten.
double fittingFontSize(
  BuildContext context,
  String text,
  TextStyle style, {
  required double maxWidth,
  required double maxHeight,
}) {
  final double smallest = style.fontSize!;
  final TextStyle drawn = DefaultTextStyle.of(context).style.merge(style);
  double size = MediaQuery.textScalerOf(context).scale(smallest);
  final TextPainter painter = TextPainter(
    textDirection: Directionality.of(context),
    locale: Localizations.maybeLocaleOf(context),
  );
  while (size > smallest) {
    painter
      ..text = TextSpan(
        text: text,
        style: drawn.copyWith(fontSize: size),
      )
      ..layout(maxWidth: maxWidth);
    if (painter.height <= maxHeight && painter.minIntrinsicWidth <= maxWidth) {
      break;
    }
    size = math.max(smallest, size - 0.5);
  }
  painter.dispose();
  return size;
}
