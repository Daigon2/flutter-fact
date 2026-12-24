import 'dart:math' as math;

import 'package:fact_app/core/theme/big_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Eine Seite als Spalte in der Mitte, sobald mehr Platz da ist, als sie
/// braucht (P143).
///
/// Außen herum, damit keine Seite etwas von Tablets wissen muss: innen ist
/// alles, auch `MediaQuery`, so breit wie die Spalte. Schmaler als [maxWidth],
/// also auf jedem Handy, ändert sich nichts.
///
/// Die Hülle steht immer im Baum. Käme sie erst mit der Breite dazu, verlöre
/// die Seite beim Drehen ihren Zustand.
class PageColumn extends StatelessWidget {
  /// Stellt [child] in die Mitte.
  const PageColumn({required this.child, this.maxWidth = reading, super.key});

  /// Für Seiten, die man liest: gut 60 Zeichen je Zeile.
  static const double reading = 640;

  /// Für Listen und Kacheln.
  static const double tiles = 760;

  /// Wie breit die Spalte höchstens wird.
  final double maxWidth;

  /// Die Seite.
  final Widget child;

  /// Schmaler wäre der Rand ein Streifen und kein Rand. Dann füllt die Seite
  /// alles.
  static const double _smallestMargin = 40;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final Size size = media.size;
    final double side = sideRoom(size.width, maxWidth: maxWidth);
    final double width = side < _smallestMargin ? size.width : maxWidth;
    final double margin = math.max(0, (size.width - width) / 2);
    final Color page = Theme.of(context).scaffoldBackgroundColor;
    return _Centered(
      width: width,
      margin: Color.alphaBlend(
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.05),
        page,
      ),
      child: MediaQuery(
        data: media.copyWith(
          size: Size(width, size.height),
          padding: _inside(media.padding, margin),
          viewPadding: _inside(media.viewPadding, margin),
        ),
        child: child,
      ),
    );
  }

  /// Was von [edge] in die Spalte ragt, wenn daneben [margin] frei ist.
  ///
  /// Eine Kamera am linken Bildschirmrand rückte sonst quer die ganze Seite
  /// aus der Mitte, und der Streifen daneben rollte nicht (P145, E-873).
  static EdgeInsets _inside(EdgeInsets edge, double margin) => edge.copyWith(
    left: math.max(0, edge.left - margin),
    right: math.max(0, edge.right - margin),
  );
}

/// Hängt [PageColumn] hinten an eine Seite, damit der Routenbaum lesbar bleibt.
extension PageInColumn on Widget {
  /// Diese Seite als Spalte.
  Widget inColumn({double maxWidth = PageColumn.reading}) =>
      PageColumn(maxWidth: maxWidth, child: this);
}

class _Centered extends SingleChildRenderObjectWidget {
  const _Centered({required this.width, required this.margin, super.child});

  final double width;
  final Color margin;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCentered(width, margin);

  @override
  void updateRenderObject(BuildContext context, _RenderCentered renderObject) =>
      renderObject
        ..width = width
        ..margin = margin;
}

class _RenderCentered extends RenderShiftedBox {
  _RenderCentered(this._width, this._margin) : super(null);

  double _width;

  set width(double value) {
    if (value != _width) {
      _width = value;
      markNeedsLayout();
    }
  }

  Color _margin;

  set margin(Color value) {
    if (value != _margin) {
      _margin = value;
      markNeedsPaint();
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final double width = math.min(size.width, _width);
    final RenderBox child = this.child!
      ..layout(BoxConstraints.tight(Size(width, size.height)));
    (child.parentData! as BoxParentData).offset = Offset(
      (size.width - width) / 2,
      0,
    );
  }

  /// Nur den Rand: hinter manchen Seiten liegt noch eine Karte.
  @override
  void paint(PaintingContext context, Offset offset) {
    final double side = (size.width - child!.size.width) / 2;
    if (side > 0) {
      final Rect all = offset & size;
      final Paint paint = Paint()..color = _margin;
      context.canvas
        ..drawRect(
          Rect.fromLTRB(all.left, all.top, all.left + side, all.bottom),
          paint,
        )
        ..drawRect(
          Rect.fromLTRB(all.right - side, all.top, all.right, all.bottom),
          paint,
        );
    }
    super.paint(context, offset);
  }

  /// Der Rand gehört zur Seite, dahinter kommt kein Tipp an.
  @override
  bool hitTestSelf(Offset position) =>
      (position.dx - size.width / 2).abs() > child!.size.width / 2;

  /// Auch neben der Spalte lässt sich rollen: Wer ein Tablet mit beiden Händen
  /// hält, hat die Daumen genau dort. Es zählt, was auf derselben Höhe in der
  /// Mitte liegt, aber nur die Listen: anzutippen gibt es am Rand nichts.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final RenderBox child = this.child!;
    final Offset inside =
        position - (child.parentData! as BoxParentData).offset;
    if (inside.dx >= 0 && inside.dx < child.size.width) {
      return super.hitTestChildren(result, position: position);
    }
    final Offset middle = Offset(child.size.width / 2, inside.dy);
    final BoxHitTestResult there = BoxHitTestResult();
    child.hitTest(there, position: middle);
    bool isHit = false;
    for (final HitTestEntry entry in there.path) {
      if (entry.target case final RenderPointerListener target
          when _holdsList(target)) {
        result.add(BoxHitTestEntry(target, middle));
        isHit = true;
      }
    }
    return isHit;
  }

  /// Ob [box] nichts als eine Liste umhüllt. Ein Knopf in der Liste tut das
  /// nicht.
  static bool _holdsList(RenderObject? box) {
    RenderObject? at = box;
    while (at is RenderObjectWithChildMixin && at is! RenderAbstractViewport) {
      at = at.child;
    }
    return at is RenderAbstractViewport;
  }
}
