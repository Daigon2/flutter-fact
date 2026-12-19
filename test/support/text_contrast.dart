/// Textkontrast nach WCAG 2.1, 1.4.3, gemessen an der **angegebenen**
/// Schriftfarbe (P57).
///
/// Warum nicht `textContrastGuideline` aus `flutter_test`: die liest auch die
/// Schriftfarbe aus einem Bildschirmfoto in logischer Auflösung (ein Pixel je
/// logischem Pixel) und nimmt die häufigste dunkle Farbe im Textrechteck. Mit
/// den echten Schriften aus `pubspec.yaml` sind die Striche einer 9- bis
/// 14-Pixel-Schrift dort kaum ein Pixel breit, die häufigste dunkle Farbe ist
/// eine Mischung aus Schrift und Grund. Gemessen am 18.12.2026: `ink2`
/// (`#5C4A30`, auf Creme 7,8 : 1) kam bei 14 Pixeln als `#90816B` mit
/// 3,5 : 1 heraus, `ink3Text` (`#7A6440`, 5,2 : 1) bei 9 Pixeln als `#9C8A6B`
/// mit 3,1 : 1. Bestehen könnte so nur fast schwarze Schrift. WCAG misst die
/// Farbe, mit der die Schrift gesetzt ist, gegen den Grund dahinter, und genau
/// das tut diese Prüfung:
///
/// - Schriftfarbe: aus dem `TextStyle` jedes Textstücks, mit Alpha und mit
///   der Deckkraft aller `Opacity`-Vorfahren über den Grund gelegt.
/// - Grund: die häufigste Farbe im Bildschirmfoto auf zwei Rändern, 2 und 3
///   Pixel um den Textkasten.
/// - Verläufe (P68, E-191): steht die Schrift auf einer Fläche mit Verlauf
///   (`BoxDecoration` oder `ShapeDecoration` mit `gradient`), zählt
///   zusätzlich jede Farbe des Verlaufs, die unter der Schrift selbst liegt,
///   und die schlechteste entscheidet. Dafür wird die Fläche allein gemalt
///   und dort ausgelesen, wo die Glyphen des Textstücks stehen
///   (`getBoxesForSelection`), nicht im ganzen Absatz. Ob die Schrift
///   wirklich auf dem Verlauf steht, entscheidet das Bildschirmfoto: mindestens
///   die Hälfte der Randpixel muss mit der allein gemalten Fläche
///   übereinstimmen. Ein Verlauf unter einer deckenden Karte zählt so nicht.
///   Halbdurchsichtige Stellen eines Verlaufs (ein Schleier über einem Bild)
///   misst die Prüfung nicht, weil ihr Grund vom Bild darunter abhängt.
/// - Nicht geprüft: Text einer verdeckten Seite (abgehängter Semantikknoten),
///   unsichtbarer Text (`Offstage`, Deckkraft 0), Text, den ein Vorfahr beim
///   Malen ganz wegschneidet (unter dem Rand eines Scrollbereichs, P66), und
///   Text in Bedienelementen mit `enabled: false`, die WCAG ausnimmt.
/// - Große Schrift (3 : 1): ab 18 Pixeln, oder ab 14 Pixeln ab `w700`. Die
///   Prüfung aus `flutter_test` zählt nur genau `FontWeight.bold`, WCAG jede
///   fette Schrift.
/// - Ausgenommen sind Textstücke ohne Buchstaben und Ziffern (Emoji, Pfeile,
///   Trennpunkte): Piktogramme fallen nicht unter 1.4.3.
///
/// Geprüft wird jeder sichtbare Text auf dem Bildschirm, nicht nur der mit
/// Semantik: was man sieht, soll man lesen können.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die Prüfung als Wert für `fourGuidelines`.
const AccessibilityGuideline specifiedTextContrastGuideline =
    SpecifiedTextContrastGuideline();

/// Siehe die Beschreibung der Bibliothek.
class SpecifiedTextContrastGuideline extends AccessibilityGuideline {
  /// Erzeugt die Prüfung.
  const SpecifiedTextContrastGuideline();

  /// 4,5 : 1 für normale Schrift.
  static const double normalRatio = 4.5;

  /// 3 : 1 für große Schrift.
  static const double largeRatio = 3;

  @override
  String get description =>
      'Schriftfarbe gegen Grund nach WCAG 1.4.3 (4,5 : 1, groß 3 : 1)';

  @override
  Future<Evaluation> evaluate(WidgetTester tester) async {
    final failures = <String>[];
    for (final RenderView view in tester.binding.renderViews) {
      final layer = view.debugLayer! as OffsetLayer;
      final double ratio = 1 / view.flutterView.devicePixelRatio;
      var width = 0;
      var height = 0;
      final ByteData? data = await tester.binding.runAsync<ByteData?>(() async {
        final ui.Image image = await layer.toImage(
          view.paintBounds,
          pixelRatio: ratio,
        );
        width = image.width;
        height = image.height;
        final ByteData? bytes = await image.toByteData();
        image.dispose();
        return bytes;
      });
      final pixels = _Pixels(data!, width, height);
      // Die Reihenfolge des Besuchs ist die Malreihenfolge: was vorher
      // kommt, liegt darunter.
      final paragraphs = <(RenderParagraph, int)>[];
      final gradients = <_GradientBox>[];
      var order = 0;
      void collect(RenderObject object) {
        final int at = order++;
        if (object is RenderParagraph) paragraphs.add((object, at));
        if (object is RenderDecoratedBox &&
            _hasGradient(object.decoration) &&
            object.attached &&
            object.hasSize &&
            !object.size.isEmpty) {
          gradients.add(_GradientBox(object, at));
        }
        object.visitChildren(collect);
      }

      view.visitChildren(collect);
      for (final gradient in gradients) {
        final Rect area = _globalRect(gradient.box);
        final bool underText = paragraphs.any(
          (p) =>
              p.$1.attached &&
              p.$1.hasSize &&
              p.$2 > gradient.order &&
              _globalRect(p.$1).overlaps(area),
        );
        if (underText) {
          gradient.alone = await _paintAlone(
            tester,
            gradient.box,
            width,
            height,
          );
        }
      }
      for (final (paragraph, at) in paragraphs) {
        failures.addAll(
          _evaluate(
            paragraph,
            pixels,
            gradients.where((g) => g.order < at && g.alone != null).toList(),
          ),
        );
      }
    }
    return failures.isEmpty
        ? const Evaluation.pass()
        : Evaluation.fail(failures.join('\n'));
  }

  static bool _hasGradient(Decoration decoration) => switch (decoration) {
    BoxDecoration(gradient: final Gradient? g) => g != null,
    ShapeDecoration(gradient: final Gradient? g) => g != null,
    _ => false,
  };

  static Rect _globalRect(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );

  /// Malt die Fläche von [box] allein, an ihrer Stelle auf dem Bildschirm.
  static Future<_Pixels?> _paintAlone(
    WidgetTester tester,
    RenderDecoratedBox box,
    int width,
    int height,
  ) {
    final Matrix4 transform = box.getTransformTo(null);
    final ImageConfiguration configuration = box.configuration.copyWith(
      size: box.size,
    );
    return tester.binding.runAsync<_Pixels?>(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..transform(transform.storage);
      final BoxPainter painter = box.decoration.createBoxPainter(() {});
      painter.paint(canvas, Offset.zero, configuration);
      painter.dispose();
      final ui.Picture picture = recorder.endRecording();
      final ui.Image image = await picture.toImage(width, height);
      picture.dispose();
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      return bytes == null ? null : _Pixels(bytes, width, height);
    });
  }

  /// Der Verlauf, auf dem [paragraph] steht, oder `null`.
  ///
  /// Kandidaten sind Verläufe, die vor dem Absatz gemalt werden: Vorfahren
  /// mit dem Verlauf als Hintergrund und frühere Geschwister. Es zählt der
  /// oberste, dessen allein gemalte Fläche auf mindestens der Hälfte der
  /// Randpixel mit dem Bildschirmfoto übereinstimmt, und zwar auch auf der
  /// Hälfte der Randpixel, an denen sich der Verlauf vom flachen [ground]
  /// unterscheidet. Ohne die zweite Bedingung ginge eine deckende Karte in
  /// der häufigsten Farbe des Verlaufs als Verlauf durch.
  static _Pixels? _gradientUnder(
    RenderParagraph paragraph,
    Rect box,
    _Pixels pixels,
    Color ground,
    List<_GradientBox> candidates,
  ) {
    final ancestors = <RenderObject>{};
    for (RenderObject? o = paragraph.parent; o != null; o = o.parent) {
      ancestors.add(o);
    }
    for (final _GradientBox candidate in candidates.reversed) {
      if (ancestors.contains(candidate.box) &&
          candidate.box.position == DecorationPosition.foreground) {
        continue;
      }
      final _Pixels alone = candidate.alone!;
      var total = 0;
      var matched = 0;
      var telling = 0;
      var tellingMatched = 0;
      for (final (int x, int y) in _ring(box)) {
        final Color? seen = pixels._at(x, y);
        if (seen == null) continue;
        total += 1;
        final Color? painted = alone._opaqueAt(x, y);
        if (painted == null) continue;
        final bool same = _near(seen, painted);
        if (same) matched += 1;
        if (!_near(painted, ground)) {
          telling += 1;
          if (same) tellingMatched += 1;
        }
      }
      if (total > 0 &&
          matched * 2 >= total &&
          (telling == 0 || tellingMatched * 2 >= telling)) {
        return alone;
      }
    }
    return null;
  }

  /// Gleich bis auf das Rauschen, mit dem Verläufe gerastert werden.
  static bool _near(Color a, Color b) {
    const double tolerance = 4 / 255;
    return (a.r - b.r).abs() <= tolerance &&
        (a.g - b.g).abs() <= tolerance &&
        (a.b - b.b).abs() <= tolerance;
  }

  /// Die Rechtecke der Glyphen von [start] bis [end], global, im Absatz.
  static List<Rect> _glyphs(
    RenderParagraph paragraph,
    Rect box,
    int start,
    int end,
  ) {
    final Matrix4 transform = paragraph.getTransformTo(null);
    return <Rect>[
      for (final TextBox glyphs in paragraph.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: end),
      ))
        MatrixUtils.transformRect(transform, glyphs.toRect()).intersect(box),
    ].where((r) => !r.isEmpty).toList();
  }

  List<String> _evaluate(
    RenderParagraph paragraph,
    _Pixels pixels,
    List<_GradientBox> gradients,
  ) {
    if (!paragraph.attached || !paragraph.hasSize || paragraph.size.isEmpty) {
      return const <String>[];
    }
    final double? opacity = _visibleOpacity(paragraph);
    if (opacity == null || opacity == 0) return const <String>[];
    if (_hiddenOrDisabled(paragraph)) return const <String>[];
    final Rect box = Rect.fromPoints(
      paragraph.localToGlobal(Offset.zero),
      paragraph.localToGlobal(paragraph.size.bottomRight(Offset.zero)),
    );
    if (_clippedAway(paragraph, box)) return const <String>[];
    final Color? ground = pixels.groundAround(box);
    if (ground == null) return const <String>[];
    final _Pixels? gradient = _gradientUnder(
      paragraph,
      box,
      pixels,
      ground,
      gradients,
    );

    final result = <String>[];
    // Stelle im Klartext des Absatzes; ein Platzhalter (`WidgetSpan`) zählt
    // wie in `toPlainText` als ein Zeichen.
    var offset = 0;
    void walk(InlineSpan span, TextStyle? inherited) {
      final TextStyle? style = inherited == null
          ? span.style
          : inherited.merge(span.style);
      if (span is TextSpan) {
        final String? text = span.text;
        final int start = offset;
        offset += text?.length ?? 0;
        if (text != null && _hasLettersOrDigits(text)) {
          final Set<Color> under = gradient == null
              ? const <Color>{}
              : gradient.opaqueIn(_glyphs(paragraph, box, start, offset));
          final String? failure = _check(
            paragraph,
            box,
            pixels,
            text,
            style,
            ground,
            under,
            opacity,
          );
          if (failure != null) result.add(failure);
        }
        for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
          walk(child, style);
        }
      } else {
        offset += 1;
      }
    }

    walk(paragraph.text, null);
    return result;
  }

  String? _check(
    RenderParagraph paragraph,
    Rect box,
    _Pixels pixels,
    String text,
    TextStyle? style,
    Color ground,
    Set<Color> gradient,
    double opacity,
  ) {
    final Color specified =
        style?.color ?? style?.foreground?.color ?? const Color(0xFF000000);
    final Color ink = specified.withValues(alpha: specified.a * opacity);
    final Color drawn = Color.alphaBlend(ink, ground);
    final double fontSize = paragraph.textScaler.scale(style?.fontSize ?? 14);
    final bool bold =
        (style?.fontWeight ?? FontWeight.w400).value >= FontWeight.w700.value;
    final bool large = fontSize >= 18 || (bold && fontSize >= 14);
    final double needed = large ? largeRatio : normalRatio;
    double found = contrastRatioOf(drawn, ground);
    Color worstInk = drawn;
    Color worstGround = ground;
    var onGradient = false;
    for (final Color under in gradient) {
      final Color inkThere = Color.alphaBlend(ink, under);
      final double there = contrastRatioOf(inkThere, under);
      if (there < found) {
        found = there;
        worstInk = inkThere;
        worstGround = under;
        onGradient = true;
      }
    }
    if (found + 0.01 >= needed) return null;
    if (!pixels.shows(box, drawn, ground)) return null;
    final String shown = text.length > 40 ? '${text.substring(0, 40)}…' : text;
    return ('"$shown": ${found.toStringAsFixed(2)} statt $needed, '
        'Schrift ${_hex(worstInk)} auf ${_hex(worstGround)}'
        '${onGradient ? ' (Verlauf)' : ''}, '
        '${fontSize.toStringAsFixed(1)} px${bold ? ' fett' : ''}');
  }

  /// Multiplizierte Deckkraft aller Vorfahren, `null` für nicht gemalt.
  static double? _visibleOpacity(RenderObject object) {
    var opacity = 1.0;
    RenderObject? child = object;
    RenderObject? parent = object.parent;
    while (parent != null) {
      if (parent is RenderOffstage && parent.offstage) return null;
      if (parent is RenderIndexedStack &&
          parent.index != _indexOf(parent, child!)) {
        return null;
      }
      opacity *= switch (parent) {
        RenderOpacity(opacity: final double value) => value,
        RenderAnimatedOpacity(opacity: final Animation<double> value) =>
          value.value,
        _ => 1,
      };
      if (opacity == 0) return null;
      child = parent;
      parent = parent.parent;
    }
    return opacity;
  }

  /// Ob ein Vorfahr [box] beim Malen ganz wegschneidet.
  ///
  /// Ohne diese Abfrage las die Prüfung die Pixel dessen, was an der Stelle
  /// wirklich zu sehen ist, als Grund: gemessen mit P66 am Wahlchip „Hell“
  /// im Profil, der unter dem Scrollbereich hinter der Tab-Leiste lag
  /// („Schrift #FFFFFF auf #D6CCBE“). Teilweise sichtbarer Text wird weiter
  /// gemessen.
  static bool _clippedAway(RenderObject paragraph, Rect box) {
    RenderObject child = paragraph;
    for (
      RenderObject? parent = paragraph.parent;
      parent != null;
      parent = parent.parent
    ) {
      final Rect? clip = parent.describeApproximatePaintClip(child);
      if (clip != null && parent is RenderBox) {
        final Rect visible = MatrixUtils.transformRect(
          parent.getTransformTo(null),
          clip,
        );
        if (!visible.overlaps(box)) return true;
      }
      child = parent;
    }
    return false;
  }

  static bool _hiddenOrDisabled(RenderObject object) {
    for (RenderObject? o = object; o != null; o = o.parent) {
      final SemanticsNode? node = o.debugSemantics;
      if (node == null) continue;
      // Ein abgehängter Knoten gehört zu einer verdeckten Seite (etwa dem
      // Startbild unter der Anmeldung): die malt das Overlay nicht. Bedienelemente
      // mit `enabled: false` nimmt WCAG 1.4.3 ausdrücklich aus.
      if (!node.attached || node.isInvisible) return true;
      return node.getSemanticsData().flagsCollection.isEnabled ==
          ui.Tristate.isFalse;
    }
    return false;
  }

  static int _indexOf(RenderIndexedStack stack, RenderObject child) {
    var position = 0;
    var found = -1;
    stack.visitChildren((candidate) {
      if (identical(candidate, child)) found = position;
      position += 1;
    });
    return found;
  }
}

/// Kontrast zweier deckender Farben nach WCAG.
double contrastRatioOf(Color a, Color b) {
  final double la = a.computeLuminance();
  final double lb = b.computeLuminance();
  final double hi = la > lb ? la : lb;
  final double lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

final RegExp _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

bool _hasLettersOrDigits(String text) => _letterOrDigit.hasMatch(text);

String _hex(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Das Bildschirmfoto als RGBA-Bytes.
class _Pixels {
  _Pixels(this.data, this.width, this.height);

  final ByteData data;
  final int width;
  final int height;

  Color? _at(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) return null;
    final int offset = (y * width + x) * 4;
    return Color.fromARGB(
      255,
      data.getUint8(offset),
      data.getUint8(offset + 1),
      data.getUint8(offset + 2),
    );
  }

  /// Ob in [box] ein Pixel näher an [text] liegt als an [ground].
  bool shows(Rect box, Color text, Color ground) {
    double distance(Color a, Color b) {
      final double r = a.r - b.r;
      final double g = a.g - b.g;
      final double bl = a.b - b.b;
      return r * r + g * g + bl * bl;
    }

    for (var y = box.top.floor(); y < box.bottom.ceil(); y += 1) {
      for (var x = box.left.floor(); x < box.right.ceil(); x += 1) {
        final Color? pixel = _at(x, y);
        if (pixel != null && distance(pixel, text) < distance(pixel, ground)) {
          return true;
        }
      }
    }
    return false;
  }

  /// Häufigste Farbe auf zwei Rändern, 2 und 3 Pixel außerhalb von [box].
  /// Nicht direkt am Kasten: Großbuchstaben mit `height: 1` ragen dort
  /// hinein, und die Kante der Schrift wäre dann der Grund.
  Color? groundAround(Rect box) {
    if (box.right < 0 ||
        box.bottom < 0 ||
        box.left >= width ||
        box.top >= height) {
      return null;
    }
    final counts = <Color, int>{};
    for (final (int x, int y) in _ring(box)) {
      final Color? color = _at(x, y);
      if (color != null) counts[color] = (counts[color] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  /// Die Farbe bei ([x], [y]), wenn das Pixel ganz deckt, sonst `null`.
  Color? _opaqueAt(int x, int y) {
    if (x < 0 || y < 0 || x >= width || y >= height) return null;
    if (data.getUint8((y * width + x) * 4 + 3) != 255) return null;
    return _at(x, y);
  }

  /// Alle deckenden Farben in den Pixeln, die [rects] berühren.
  Set<Color> opaqueIn(List<Rect> rects) {
    final colors = <Color>{};
    for (final Rect rect in rects) {
      for (var y = rect.top.floor(); y < rect.bottom.ceil(); y += 1) {
        for (var x = rect.left.floor(); x < rect.right.ceil(); x += 1) {
          final Color? color = _opaqueAt(x, y);
          if (color != null) colors.add(color);
        }
      }
    }
    return colors;
  }
}

/// Die Pixel auf zwei Rändern, 2 und 3 Pixel außerhalb von [box].
Iterable<(int, int)> _ring(Rect box) sync* {
  for (final int gap in const <int>[2, 3]) {
    final int left = box.left.floor() - gap;
    final int top = box.top.floor() - gap;
    final int right = box.right.ceil() + gap - 1;
    final int bottom = box.bottom.ceil() + gap - 1;
    for (var x = left; x <= right; x += 1) {
      yield (x, top);
      yield (x, bottom);
    }
    for (var y = top + 1; y < bottom; y += 1) {
      yield (left, y);
      yield (right, y);
    }
  }
}

/// Eine Fläche mit Verlauf, ihre Stelle in der Malreihenfolge und, wenn
/// Text über ihr liegt, die Fläche allein gemalt (P68).
class _GradientBox {
  _GradientBox(this.box, this.order);

  final RenderDecoratedBox box;
  final int order;
  _Pixels? alone;
}
