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
