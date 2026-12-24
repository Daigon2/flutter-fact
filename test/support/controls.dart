/// Was sich auf dem Bildschirm antippen lässt, und ob ein Finger es auch
/// trifft (P121).
library;

import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Bedienelement, wie ein Vorleser es kennt.
class Control {
  /// Erzeugt es.
  const Control({required this.node, required this.data, required this.rect});

  /// Der Knoten im Semantikbaum.
  final SemanticsNode node;

  /// Seine zusammengefassten Angaben.
  final SemanticsData data;

  /// Der sichtbare Teil in Bildschirmpixeln.
  final Rect rect;

  /// Der Name, den der Vorleser sagt.
  String get name => <String>[
    data.label,
    data.value,
    data.tooltip,
    data.hint,
  ].firstWhere((String text) => text.trim().isNotEmpty, orElse: () => '');

  /// Ob ein Doppeltipp mit Vorleser etwas auslöst.
  bool get canBeTriggered =>
      data.hasAction(SemanticsAction.tap) ||
      data.hasAction(SemanticsAction.increase) ||
      data.hasAction(SemanticsAction.focus) && data.flagsCollection.isTextField;

  /// Ob es ausdrücklich gerade nicht geht.
  bool get isDisabled => data.flagsCollection.isEnabled == Tristate.isFalse;

  @override
  String toString() =>
      '„${name.replaceAll('\n', ' ')}“ '
      '(${rect.left.round()}, ${rect.top.round()}, '
      '${rect.width.round()} x ${rect.height.round()})';
}

/// Alle Bedienelemente, die gerade zu sehen sind, in Lesereihenfolge des
/// Baums.
///
/// Ein Bedienelement ist, was sich antippen lässt oder was sich als Knopf,
/// Link, Schalter oder Feld ausgibt.
List<Control> controlsOnScreen(WidgetTester tester) {
  final List<Control> found = <Control>[];
  final double ratio = tester.view.devicePixelRatio;
  void visit(SemanticsNode node, Matrix4 toScreen) {
    if (node.isInvisible || node.flagsCollection.isHidden) return;
    final Matrix4 here = node.transform == null
        ? toScreen
        : toScreen.multiplied(node.transform!);
    if (!node.isMergedIntoParent) {
      final SemanticsData data = node.getSemanticsData();
      final SemanticsFlags flags = data.flagsCollection;
      if (data.hasAction(SemanticsAction.tap) ||
          flags.isButton ||
          flags.isLink ||
          flags.isTextField ||
          flags.isSlider ||
          flags.isToggled != Tristate.none ||
          flags.isChecked != CheckedState.none) {
        final Rect rect = MatrixUtils.transformRect(here, node.rect);
        found.add(
          Control(
            node: node,
            data: data,
            rect: Rect.fromLTRB(
              rect.left / ratio,
              rect.top / ratio,
              rect.right / ratio,
              rect.bottom / ratio,
            ),
          ),
        );
      }
    }
    node.visitChildren((SemanticsNode child) {
      visit(child, here);
      return true;
    });
  }

  final SemanticsNode? root =
      tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode;
  if (root != null) visit(root, Matrix4.identity());
  return found;
}

/// Ob ein Finger in der Mitte von [control] ihn trifft und nichts darüber.
bool isHitInTheMiddle(WidgetTester tester, Control control) =>
    _hitsAt(tester, control, control.rect.center);

/// Die Bedienelemente, die ein Finger in der Mitte nicht trifft.
List<Control> controlsCovered(WidgetTester tester) => <Control>[
  for (final Control control in controlsOnScreen(tester))
    if (!isHitInTheMiddle(tester, control)) control,
];

/// Die Bedienelemente innerhalb von [finder].
List<Control> controlsWithin(WidgetTester tester, Finder finder) {
  final Set<int> inside = <int>{};
  void visit(RenderObject object) {
    if (object.debugSemantics case final SemanticsNode node) {
      inside.add(node.id);
    }
    object.visitChildren(visit);
  }

  for (final Element element in finder.evaluate()) {
    visit(element.renderObject!);
  }
  return <Control>[
    for (final Control control in controlsOnScreen(tester))
      if (inside.contains(control.node.id)) control,
  ];
}

bool _hitsAt(WidgetTester tester, Control control, Offset point) {
  final HitTestResult result = HitTestResult();
  tester.binding.hitTestInView(result, point, tester.view.viewId);
  final Set<int> hit = <int>{
    for (final HitTestEntry entry in result.path)
      if (entry.target case final RenderObject target)
        if (target.debugSemantics case final SemanticsNode node) node.id,
  };
  bool within(SemanticsNode node) {
    if (hit.contains(node.id)) return true;
    bool found = false;
    node.visitChildren((SemanticsNode child) => !(found = within(child)));
    return found;
  }

  return within(control.node);
}

/// Fährt jede Liste des Bildschirms einmal durch und ruft [visit] an jeder
/// Stelle auf. Was dabei erst auftaucht, etwa Reiter, die zur Seite rollen,
/// kommt gleich dort mit an die Reihe.
Future<void> scrollThroughEverything(
  WidgetTester tester,
  void Function() visit,
) async {
  final Set<ScrollPosition> done = <ScrollPosition>{};
  late final Future<void> Function() driveNew;

  Future<void> drive(ScrollPosition at) async {
    // Halbe Bildhöhen: was am Rand liegt, steht im nächsten Schritt mittig.
    while (at.hasContentDimensions && at.pixels < at.maxScrollExtent - 0.5) {
      final double step = (at.viewportDimension / 2).clamp(40, double.infinity);
      at.jumpTo((at.pixels + step).clamp(0, at.maxScrollExtent));
      await tester.pump();
      visit();
      await driveNew();
    }
    if (at.hasContentDimensions) {
      at.jumpTo(at.minScrollExtent);
      await tester.pump();
    }
  }

  driveNew = () async {
    while (true) {
      final ScrollPosition? next = <ScrollPosition>[
        for (final Element element in find.byType(Scrollable).evaluate())
          ((element as StatefulElement).state as ScrollableState).position,
      ].where((ScrollPosition at) => !done.contains(at)).firstOrNull;
      if (next == null) return;
      done.add(next);
      await drive(next);
    }
  };

  visit();
  await driveNew();
}
