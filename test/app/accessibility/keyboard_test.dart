import 'package:fact_app/core/widgets/focus_ring.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/main_screens.dart';

/// Jeder Hauptbildschirm mit der Tab-Taste (E-874).
///
/// Was ein Finger trifft, erreicht auch die Tastatur. Umgekehrt landet sie nie
/// auf etwas, das gerade verdeckt ist oder zu einem anderen Tab gehört.
void main() {
  setUpAll(loadAppFonts);

  for (final MainScreen screen in MainScreen.values) {
    testWidgets(screen.name, (WidgetTester tester) async {
      final ProviderContainer app = await showMainScreen(tester, screen);
      final List<Control> wanted = <Control>[
        for (final Control control in controlsOnScreen(tester))
          if (control.data.hasAction(SemanticsAction.tap) &&
              !control.isDisabled &&
              !_isGround(tester, control) &&
              isHitInTheMiddle(tester, control))
            control,
      ];
      final ({List<String> missed, List<String> hidden}) found = await _walk(
        tester,
        wanted,
      );
      expect(found.missed, isEmpty, reason: 'nicht erreicht');
      expect(found.hidden, isEmpty, reason: 'gewählt, aber verdeckt');
      await leaveMainScreen(tester, app);
    });
  }
}

/// Ein Tipp neben ein Blatt oder auf die Buchseite. Dafür gibt es Escape und
/// die Knöpfe darin.
bool _isGround(WidgetTester tester, Control control) =>
    control.rect.width == tester.view.physicalSize.width &&
    control.rect.top == 0;

/// Drückt Tab, bis es von vorn losgeht. Meldet, was dabei von [wanted] nie dran
/// war und was gewählt, aber nicht zu treffen war.
Future<({List<String> missed, List<String> hidden})> _walk(
  WidgetTester tester,
  List<Control> wanted,
) async {
  final List<Control> missed = <Control>[...wanted];
  final List<String> hidden = <String>[];
  final Set<FocusNode> seen = <FocusNode>{};
  Rect before = Rect.zero;
  while (true) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final FocusNode? now = FocusManager.instance.primaryFocus;
    if (now == null || now is FocusScopeNode || !seen.add(now)) {
      break;
    }
    final RenderBox box = now.context!.findRenderObject()! as RenderBox;
    final Set<int> nodes = _semanticsAround(box);
    // Zwei Halte auf derselben Fläche: `TapArea` um ein `InkWell`.
    if ((_at(box).topLeft - before.topLeft).distance < 6 &&
        (_at(box).bottomRight - before.bottomRight).distance < 6) {
      hidden.add('zweimal: ${_at(box)}');
    }
    before = _at(box);
    missed.removeWhere((Control control) => nodes.contains(control.node.id));
    if (!_isHit(tester, box)) {
      hidden.add('${now.context!.widget} ${_at(box)}');
    }
    final Rect? ring = tester
        .state<FocusRingState>(find.byType(FocusRing))
        .rect;
    final bool isField =
        now.context!.findAncestorWidgetOfExactType<EditableText>() != null;
    expect(ring == null, isField, reason: 'Rahmen um ${_at(box)}');
  }
  return (
    missed: <String>[for (final Control control in missed) '$control'],
    hidden: hidden,
  );
}

Rect _at(RenderBox box) => box.localToGlobal(Offset.zero) & box.size;

/// Der Knoten, in dem [box] steckt, und alle darin.
Set<int> _semanticsAround(RenderObject box) {
  final Set<int> ids = <int>{};
  RenderObject? up = box;
  while (up != null) {
    if (up.debugSemantics case final SemanticsNode node) {
      ids.add(node.id);
      if (!node.isMergedIntoParent) {
        break;
      }
    }
    up = up.parent;
  }
  void visit(RenderObject object) {
    if (object.debugSemantics case final SemanticsNode node) {
      ids.add(node.id);
    }
    object.visitChildren(visit);
  }

  visit(box);
  return ids;
}

bool _isHit(WidgetTester tester, RenderBox box) {
  final Rect seen = _at(box).intersect(
    Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio,
  );
  for (final Offset point in <Offset>[
    seen.center,
    seen.topCenter + const Offset(0, 6),
    seen.centerLeft + const Offset(6, 0),
  ]) {
    final HitTestResult result = HitTestResult();
    tester.binding.hitTestInView(result, point, tester.view.viewId);
    for (final HitTestEntry entry in result.path) {
      if (entry.target case final RenderObject target) {
        for (RenderObject? at = target; at != null; at = at.parent) {
          if (at == box) {
            return true;
          }
        }
      }
    }
  }
  return false;
}
