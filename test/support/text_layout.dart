/// Was an gesetztem Text schiefgeht, ohne dass Flutter etwas meldet (P123):
/// ein Umbruch mitten im Wort, zu kleine Schrift, zwei Texte übereinander,
/// abgeschnittene Beschriftungen.
///
/// Aussagekräftig nur mit den echten Schriften, siehe `app_fonts.dart`.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
      // Zurück nach links heißt: nächste Zeile. In zentriertem Text rückt der
      // Rest eines Wortes nach rechts („ERSTEL/LEN“), dort zählt die
      // Oberkante: um mehr als die halbe Höhe tiefer (E-620).
      if (<int>[for (int i = 1; i < boxes.length; i++) i].any(
        (int i) =>
            boxes[i].left < boxes[i - 1].left ||
            boxes[i].top - boxes[i - 1].top >
                (boxes[i - 1].bottom - boxes[i - 1].top) / 2,
      )) {
        broken.add(word[0]!);
      }
    }
  }
  return broken;
}

/// Was auf einem Chip oder in einem Textfeld steht und nicht ganz zu sehen ist
/// (E-770). Beide halten ihre Beschriftung von Haus aus auf einer Zeile: Der
/// Chip blendet den Rest aus, das Feld kürzt ihn mit „…“.
List<String> labelsCutOff() => <String>[
  for (final Element element
      in find
          .descendant(
            of: find.byWidgetPredicate(
              (Widget widget) => widget is RawChip || widget is InputDecorator,
            ),
            matching: find.byType(RichText),
          )
          .evaluate())
    if (element.renderObject case final RenderParagraph paragraph)
      if (paragraph.didExceedMaxLines ||
          !paragraph.softWrap &&
              paragraph.getMaxIntrinsicWidth(double.infinity) >
                  paragraph.size.width + 0.5)
        paragraph.text.toPlainText(),
];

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

/// Paare von Texten, die übereinander liegen. Was hinter einem Blatt oder einem
/// Dialog steht, zählt nicht, und mit [where] nur, was dort zutrifft.
List<String> textsOverlapping({bool Function(Element text)? where}) {
  final List<(String, Rect)> drawn = <(String, Rect)>[
    for (final Element element in find.byType(RichText).evaluate())
      if (element.renderObject case final RenderParagraph paragraph)
        if (_letters.hasMatch(paragraph.text.toPlainText()) &&
            // Eine Quellennummer steht als Kasten im Absatz selbst.
            element.findAncestorWidgetOfExactType<RichText>() == null &&
            _isInFront(element) &&
            (where?.call(element) ?? true))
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

/// Ob über [context] keine andere Seite liegt, in keinem Navigator.
bool _isInFront(BuildContext context) {
  BuildContext? at = context;
  while (at != null) {
    final ModalRoute<Object?>? route = ModalRoute.of(at);
    if (route != null && !route.isCurrent) {
      return false;
    }
    at = route?.navigator?.context;
  }
  return true;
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
