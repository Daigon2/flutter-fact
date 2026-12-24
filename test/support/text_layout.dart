/// Was an gesetztem Text schiefgeht, ohne dass Flutter etwas meldet (P123):
/// ein Umbruch mitten im Wort, zu kleine Schrift, zwei Texte übereinander.
///
/// Aussagekräftig nur mit den echten Schriften, siehe `app_fonts.dart`.
library;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Alle gezeichneten Absätze mit Buchstaben oder Ziffern.
List<RenderParagraph> paragraphsWithText() => <RenderParagraph>[
  for (final Element element in find.byType(RichText).evaluate())
    if (element.renderObject case final RenderParagraph paragraph)
      if (_letters.hasMatch(paragraph.text.toPlainText())) paragraph,
];

/// Die Wörter, die über zwei Zeilen laufen. Ein Bindestrich darf trennen.
List<String> wordsBrokenApart() {
  final List<String> broken = <String>[];
  for (final RenderParagraph paragraph in paragraphsWithText()) {
    final String text = paragraph.text.toPlainText();
    for (final RegExpMatch word in _word.allMatches(text)) {
      final List<TextBox> boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      // Zurück nach links heißt: nächste Zeile. Die Höhe taugt nicht als
      // Zeichen, bei engem Zeilenabstand überlappen sich zwei Zeilen.
      if (<int>[
        for (int i = 1; i < boxes.length; i++) i,
      ].any((int i) => boxes[i].left < boxes[i - 1].left)) {
        broken.add(word[0]!);
      }
    }
  }
  return broken;
}

/// Die Texte unter [minimum] Pixeln, ohne die Schriftgröße des Geräts.
List<String> textsSmallerThan(double minimum) {
  final List<String> small = <String>[];
  for (final RenderParagraph paragraph in paragraphsWithText()) {
    paragraph.text.visitChildren((InlineSpan span) {
      final double? size = span.style?.fontSize;
      if (span is TextSpan &&
          _letters.hasMatch(span.text ?? '') &&
          size != null &&
          size < minimum) {
        small.add('${span.text}: $size');
      }
      return true;
    });
  }
  return small;
}

/// Paare von Texten, die übereinander liegen.
List<String> textsOverlapping() {
  final List<(String, Rect)> drawn = <(String, Rect)>[
    for (final RenderParagraph paragraph in paragraphsWithText())
      (paragraph.text.toPlainText(), _visibleRect(paragraph).deflate(0.5)),
  ];
  return <String>[
    for (int i = 0; i < drawn.length; i++)
      for (int j = i + 1; j < drawn.length; j++)
        if (!drawn[i].$2.isEmpty &&
            !drawn[j].$2.isEmpty &&
            drawn[i].$2.overlaps(drawn[j].$2))
          '„${drawn[i].$1}“ auf „${drawn[j].$1}“',
  ];
}

/// Der Teil von [object] auf dem Bildschirm, den keine Liste abschneidet.
Rect _visibleRect(RenderObject object) {
  Rect rect = object.paintBounds;
  RenderObject child = object;
  while (child.parent != null) {
    final RenderObject parent = child.parent!;
    final Rect? clip = parent.describeApproximatePaintClip(child);
    final Matrix4 toParent = Matrix4.identity();
    parent.applyPaintTransform(child, toParent);
    rect = MatrixUtils.transformRect(toParent, rect);
    if (clip != null) {
      rect = rect.overlaps(clip) ? rect.intersect(clip) : Rect.zero;
    }
    child = parent;
  }
  return rect;
}

final RegExp _letters = RegExp(r'[\p{L}\p{N}]', unicode: true);
final RegExp _word = RegExp(r'[\p{L}\p{N}]+', unicode: true);
