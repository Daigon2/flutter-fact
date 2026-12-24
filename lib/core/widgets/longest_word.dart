import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Wie breit das längste Wort von [text] in [style] wird, mit der
/// Schriftgröße des Geräts und so, wie `Text` es zeichnet.
///
/// Ist der Platz schmaler, bricht Flutter mitten im Wort um. Wer das vorher
/// weiß, kann anders anordnen oder die Schrift etwas zurücknehmen (P120).
double longestWordWidth(
  BuildContext context,
  String text,
  TextStyle style, {
  TextScaler? textScaler,
}) {
  TextStyle drawn = DefaultTextStyle.of(context).style.merge(style);
  if (MediaQuery.boldTextOf(context)) {
    drawn = drawn.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  final TextPainter painter = TextPainter(
    text: TextSpan(text: text, style: drawn),
    textDirection: Directionality.of(context),
    textScaler: textScaler ?? MediaQuery.textScalerOf(context),
  )..layout();
  final double width = painter.minIntrinsicWidth;
  painter.dispose();
  return width;
}

/// Ein Text, dessen Wörter immer ganz bleiben: passt das längste nicht in die
/// Breite, wird die Schrift nur so weit kleiner, bis es passt (E-348).
///
/// Für Überschriften bei sehr großer Schrift auf schmalen Geräten.
class WholeWordText extends StatelessWidget {
  /// Erzeugt den Text.
  const WholeWordText(
    this.text, {
    required this.style,
    this.textAlign,
    super.key,
  });

  /// Der Text.
  final String text;

  /// Sein Stil.
  final TextStyle style;

  /// Die Ausrichtung.
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => KeepWordsWhole(
    child: Text(text, style: style, textAlign: textAlign),
  );
}

/// Ein Text, der nach [maxLines] Zeilen mit „…“ endet. Bei großer Schrift bliebe
/// davon zu wenig übrig, dann steht er ganz da (E-620).
class ClampedText extends StatelessWidget {
  /// Erzeugt den Text.
  const ClampedText(
    this.text, {
    required this.style,
    this.maxLines = 1,
    this.semanticsLabel,
    super.key,
  });

  /// Der Text.
  final String text;

  /// Sein Stil.
  final TextStyle style;

  /// So viele Zeilen bei normaler Schrift.
  final int maxLines;

  /// Was ein Vorleser statt [text] sagt.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 14
      ? KeepWordsWhole(
          child: Text(text, style: style, semanticsLabel: semanticsLabel),
        )
      : Text(
          text,
          style: style,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          semanticsLabel: semanticsLabel,
        );
}

/// Wie [WholeWordText], für einen Text aus mehreren Teilen oder den eines
/// Knopfs: setzt [child] so breit wie sein längstes Wort und zeichnet es
/// kleiner, wenn der Platz schmaler ist.
///
/// Kein `LayoutBuilder`: Der kann seine Größe nicht vorab nennen und bräche in
/// jedem `IntrinsicHeight` ab, etwa auf dem Startbildschirm (E-478).
class KeepWordsWhole extends SingleChildRenderObjectWidget {
  /// Erzeugt den Rahmen.
  const KeepWordsWhole({required Widget super.child, super.key});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeepWordsWhole();
}

class _RenderKeepWordsWhole extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  double _scale = 1;

  /// Wie der Text bei [constraints] gesetzt und verkleinert wird.
  ({BoxConstraints text, double scale}) _fit(BoxConstraints constraints) {
    final double longest = child!
        .getMinIntrinsicWidth(double.infinity)
        .ceilToDouble();
    return longest <= constraints.maxWidth
        ? (text: constraints, scale: 1)
        : (
            text: BoxConstraints(minWidth: longest, maxWidth: longest),
            scale: constraints.maxWidth / longest,
          );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      child!.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      child!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) {
    final (:BoxConstraints text, :double scale) = _fit(
      BoxConstraints(maxWidth: width),
    );
    return scale * child!.getMaxIntrinsicHeight(text.maxWidth);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final (:BoxConstraints text, :double scale) = _fit(constraints);
    return constraints.constrain(child!.getDryLayout(text) * scale);
  }

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final (:BoxConstraints text, :double scale) = _fit(constraints);
    final double? inText = child!.getDryBaseline(text, baseline);
    return inText == null ? null : inText * scale;
  }

  @override
  void performLayout() {
    final (:BoxConstraints text, :double scale) = _fit(constraints);
    _scale = scale;
    child!.layout(text, parentUsesSize: true);
    size = constraints.constrain(child!.size * scale);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    final double? inText = child!.getDistanceToActualBaseline(baseline);
    return inText == null ? null : inText * _scale;
  }

  Matrix4 get _shrink => Matrix4.diagonal3Values(_scale, _scale, 1);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_shrink);

  @override
  void paint(PaintingContext context, Offset offset) {
    layer = _scale == 1
        ? null
        : context.pushTransform(
            needsCompositing,
            offset,
            _shrink,
            (PaintingContext context, Offset offset) =>
                context.paintChild(child!, offset),
            oldLayer: layer as TransformLayer?,
          );
    if (_scale == 1) {
      context.paintChild(child!, offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _shrink,
        position: position,
        hitTest: (BoxHitTestResult result, Offset position) =>
            child!.hitTest(result, position: position),
      );
}
