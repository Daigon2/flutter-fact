import 'dart:math' as math;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Zeigt, was die Tastatur gerade gewählt hat (E-874).
///
/// Liegt einmal über der ganzen App. So sehen alle Knöpfe gleich aus, auch die
/// von Material, und keiner braucht einen eigenen Rahmen. Nach einem Tipp mit
/// dem Finger ist er weg, bis wieder eine Taste kommt. Textfelder haben ihren
/// eigenen Rahmen.
///
/// Die Tab-Taste lässt dabei aus, was gerade kein Finger trifft
/// ([ReachableFocusPolicy]).
class FocusRing extends StatefulWidget {
  /// Legt ihn über [child].
  const FocusRing({required this.child, super.key});

  /// Die App.
  final Widget child;

  @override
  State<FocusRing> createState() => FocusRingState();
}

/// Öffentlich für Tests.
class FocusRingState extends State<FocusRing> {
  static final ReachableFocusPolicy _policy = ReachableFocusPolicy();

  /// So nah am Rand liegt oft eine Leiste darüber.
  static const double _barHeight = 110;

  /// Wo er gerade steht, `null`, wenn es keinen gibt.
  Rect? get rect => _rect;
  Rect? _rect;
  bool _isFollowing = false;

  FocusManager get _manager => FocusManager.instance;

  @override
  void initState() {
    super.initState();
    _manager
      ..addListener(_onFocus)
      ..addHighlightModeListener(_onMode);
  }

  @override
  void dispose() {
    _manager
      ..removeListener(_onFocus)
      ..removeHighlightModeListener(_onMode);
    super.dispose();
  }

  void _onMode(FocusHighlightMode _) => _onFocus();

  void _onFocus() {
    if (_box case final RenderBox box) {
      _bringClear(box);
    }
    _follow();
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Das gewählte Bedienelement, wenn es einen Rahmen braucht.
  RenderBox? get _box {
    final FocusNode? node = _manager.primaryFocus;
    final BuildContext? context = node?.context;
    if (_manager.highlightMode != FocusHighlightMode.traditional ||
        node == null ||
        node is FocusScopeNode ||
        node.skipTraversal ||
        context == null ||
        !context.mounted ||
        context.findAncestorWidgetOfExactType<EditableText>() != null) {
      return null;
    }
    final RenderObject? box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize && _isBelow(box)
        ? box
        : null;
  }

  bool _isBelow(RenderObject box) {
    final RenderObject? own = context.findRenderObject();
    RenderObject? at = box;
    while (at != null && at != own) {
      at = at.parent;
    }
    return own != null && at == own;
  }

  Rect _rectOf(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(context.findRenderObject()),
    Offset.zero & box.size,
  );

  /// Flutter rollt nur bis an den Rand der Liste, und dort liegt die Tab-Leiste
  /// darüber.
  void _bringClear(RenderBox box) {
    final Rect at = _rectOf(box);
    final double height = context.size!.height;
    if (at.top < _barHeight || at.bottom > height - _barHeight) {
      reportDetached(
        Scrollable.ensureVisible(
          _manager.primaryFocus!.context!,
          alignment: 0.5,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 150),
        ),
        origin: 'focus_ring.bring_clear',
      );
    }
  }

  /// Hält ihn an seinem Knopf, auch wenn die Seite rollt.
  void _follow() {
    if (_isFollowing) {
      return;
    }
    _isFollowing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _isFollowing = false;
      if (!mounted) {
        return;
      }
      final RenderBox? box = _box;
      final Rect? to = box == null ? null : _rectOf(box);
      if (to != _rect) {
        setState(() => _rect = to);
      }
      if (to != null) {
        _follow();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final FactColors colors = context.factColors;
    final Rect? rect = _rect;
    return CustomPaint(
      foregroundPainter: rect == null
          ? null
          : _RingPainter(rect, line: colors.ink, halo: colors.surface),
      child: FocusTraversalGroup(policy: _policy, child: widget.child),
    );
  }
}

/// Eine Linie mit hellem Saum, damit man sie auf jedem Grund sieht.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.rect, {required this.line, required this.halo});

  final Rect rect;
  final Color line;
  final Color halo;

  @override
  void paint(Canvas canvas, Size size) {
    // Am Rand des Bildschirms bliebe sonst nichts von ihm übrig.
    final Rect ring = rect
        .inflate(3)
        .intersect((Offset.zero & size).deflate(2));
    if (ring.width <= 0 || ring.height <= 0) {
      return;
    }
    final RRect shape = RRect.fromRectAndRadius(
      ring,
      Radius.circular(math.min(16, ring.shortestSide / 2)),
    );
    final Paint paint = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawRRect(
        shape,
        paint
          ..color = halo
          ..strokeWidth = 6,
      )
      ..drawRRect(
        shape,
        paint
          ..color = line
          ..strokeWidth = 2.5,
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.rect != rect || old.line != line || old.halo != halo;
}

/// Die Reihenfolge von Flutter, nur ohne das, was gerade kein Finger trifft:
/// andere Tabs, weggeklappte Leisten, gesperrte Seiten.
class ReachableFocusPolicy extends ReadingOrderTraversalPolicy {
  /// Erzeugt sie.
  ReachableFocusPolicy();

  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) => super.sortDescendants(<FocusNode>[
    for (final FocusNode node in descendants)
      if (node == currentNode || _isReachable(node)) node,
  ], currentNode);

  static bool _isReachable(FocusNode node) {
    RenderObject? at = node.context?.findRenderObject();
    while (at != null) {
      if (at is RenderOffstage && at.offstage ||
          at is RenderIgnorePointer && at.ignoring ||
          at is RenderAbsorbPointer && at.absorbing) {
        return false;
      }
      at = at.parent;
    }
    return true;
  }
}
