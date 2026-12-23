import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Kein gezeichneter Absatz bricht mitten in einem Wort um (E-347, E-348).
///
/// Ein Absatz, der schmaler ist als sein längstes Wort, bricht mittendrin oder
/// kürzt es. Text ohne Umbruch zählt nicht: der darf breiter sein als sein
/// Kasten.
void expectNoBrokenWords(WidgetTester tester) {
  void walk(RenderObject object) {
    if (object is RenderParagraph && object.softWrap && object.hasSize) {
      final double needed = object.getMinIntrinsicWidth(double.infinity);
      expect(
        object.size.width,
        greaterThanOrEqualTo(needed - 0.5),
        reason: 'bricht mitten im Wort: „${object.text.toPlainText()}“',
      );
    }
    object.visitChildren(walk);
  }

  walk(tester.binding.rootElement!.renderObject!);
}
