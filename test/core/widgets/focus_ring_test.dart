import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/focus_ring.dart';
import 'package:fact_app/core/widgets/focus_trap.dart';
import 'package:fact_app/core/widgets/tap_area.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Bedienung mit der Tastatur (E-874).
void main() {
  Widget button(String name, VoidCallback? onTap) => TapArea(
    key: Key(name),
    onTap: onTap,
    child: SizedBox(width: 200, height: 60, child: Text(name)),
  );

  Future<void> show(WidgetTester tester, Widget page) => tester.pumpWidget(
    MaterialApp(
      theme: FactTheme.light(),
      builder: (BuildContext context, Widget? child) =>
          FocusRing(child: child!),
      home: Scaffold(body: page),
    ),
  );

  Rect? ring(WidgetTester tester) =>
      tester.state<FocusRingState>(find.byType(FocusRing)).rect;

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('Tab geht von Knopf zu Knopf, Enter und Leertaste lösen aus', (
    WidgetTester tester,
  ) async {
    final List<String> done = <String>[];
    await show(
      tester,
      Column(
        children: <Widget>[
          button('eins', () => done.add('eins')),
          button('gesperrt', null),
          TextButton(onPressed: () => done.add('zwei'), child: const Text('2')),
        ],
      ),
    );
    expect(ring(tester), isNull);
    await press(tester, LogicalKeyboardKey.tab);
    expect(ring(tester), tester.getRect(find.byKey(const Key('eins'))));
    await press(tester, LogicalKeyboardKey.enter);
    await press(tester, LogicalKeyboardKey.space);
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.enter);
    expect(done, <String>['eins', 'eins', 'zwei']);
  });

  testWidgets('wer beim Senden kurz gesperrt ist, bleibt gewählt (P146)', (
    WidgetTester tester,
  ) async {
    int sent = 0;
    final ValueNotifier<bool> isSending = ValueNotifier<bool>(false);
    addTearDown(isSending.dispose);
    await show(
      tester,
      ValueListenableBuilder<bool>(
        valueListenable: isSending,
        builder: (_, bool isLocked, _) => Column(
          children: <Widget>[
            button('davor', () {}),
            button('senden', isLocked ? null : () => sent++),
            button('danach', () {}),
          ],
        ),
      ),
    );
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.tab);
    isSending.value = true;
    await tester.pumpAndSettle();
    expect(ring(tester), tester.getRect(find.byKey(const Key('senden'))));
    await press(tester, LogicalKeyboardKey.enter);
    expect(sent, 0);

    isSending.value = false;
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.enter);
    expect(sent, 1);

    // Einmal weg, lässt die Tab-Taste ihn aus wie jeden gesperrten Knopf.
    isSending.value = true;
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.tab);
    expect(ring(tester), tester.getRect(find.byKey(const Key('danach'))));
    await press(tester, LogicalKeyboardKey.tab);
    await press(tester, LogicalKeyboardKey.tab);
    expect(ring(tester), tester.getRect(find.byKey(const Key('danach'))));
  });

  testWidgets('nach einem Tabwechsel mit dem Finger hängt sie nicht im '
      'verdeckten Tab fest (P146)', (WidgetTester tester) async {
    final ValueNotifier<int> tab = ValueNotifier<int>(0);
    addTearDown(tab.dispose);
    final List<FocusScopeNode> scopes = <FocusScopeNode>[
      for (int i = 0; i < 2; i++)
        FocusScopeNode(
          traversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
        ),
    ];
    for (final FocusScopeNode scope in scopes) {
      addTearDown(scope.dispose);
    }
    await show(
      tester,
      ValueListenableBuilder<int>(
        valueListenable: tab,
        builder: (_, int shown, _) => Stack(
          children: <Widget>[
            for (int i = 0; i < 2; i++)
              Offstage(
                offstage: shown != i,
                child: FocusScope(
                  node: scopes[i],
                  child: Column(
                    children: <Widget>[
                      button('Tab $i oben', () {}),
                      button('Tab $i unten', () {}),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    Rect at(String name) => tester.getRect(find.byKey(Key(name)));
    // So steht es, wenn darin gerade ein Blatt zugegangen ist.
    scopes[0].requestFocus();
    tab.value = 1;
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.tab);
    expect(ring(tester), at('Tab 1 oben'));
    await press(tester, LogicalKeyboardKey.tab);
    expect(ring(tester), at('Tab 1 unten'));

    tab.value = 0;
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await press(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(ring(tester), at('Tab 0 unten'));
  });

  testWidgets('ein Finger zeigt keinen Rahmen und nimmt den alten weg', (
    WidgetTester tester,
  ) async {
    int taps = 0;
    await show(tester, button('eins', () => taps++));
    await tester.tap(find.byKey(const Key('eins')));
    await tester.pumpAndSettle();
    expect(ring(tester), isNull);
    await press(tester, LogicalKeyboardKey.tab);
    expect(ring(tester), isNotNull);
    await tester.tap(find.byKey(const Key('eins')));
    await tester.pumpAndSettle();
    expect(ring(tester), isNull);
    expect(taps, 2);
  });

  testWidgets('im Textfeld steht er nicht, das hat seinen eigenen', (
    WidgetTester tester,
  ) async {
    await show(tester, const TextField());
    await press(tester, LogicalKeyboardKey.tab);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    expect(ring(tester), isNull);
  });

  testWidgets('er bleibt beim Rollen an seinem Knopf, und der liegt frei vom '
      'Rand', (WidgetTester tester) async {
    final ScrollController scroll = ScrollController();
    addTearDown(scroll.dispose);
    await show(
      tester,
      ListView(
        controller: scroll,
        children: <Widget>[for (int i = 0; i < 30; i++) button('$i', () {})],
      ),
    );
    for (int i = 0; i < 12; i++) {
      await press(tester, LogicalKeyboardKey.tab);
      final Rect at = ring(tester)!;
      expect(at, tester.getRect(find.byKey(Key('$i'))));
      expect(at.bottom, lessThanOrEqualTo(490), reason: '$i');
    }
    scroll.jumpTo(scroll.offset + 20);
    await tester.pumpAndSettle();
    expect(ring(tester), tester.getRect(find.byKey(const Key('11'))));
  });

  testWidgets('was kein Finger trifft, erreicht auch Tab nicht', (
    WidgetTester tester,
  ) async {
    await show(
      tester,
      Column(
        children: <Widget>[
          Offstage(child: button('weg', () {})),
          IgnorePointer(child: button('gesperrt', () {})),
          button('da', () {}),
        ],
      ),
    );
    for (int i = 0; i < 3; i++) {
      await press(tester, LogicalKeyboardKey.tab);
      expect(ring(tester), tester.getRect(find.byKey(const Key('da'))));
    }
  });

  testWidgets('was hinter etwas anderem oder neben dem Bildschirm liegt, lässt '
      'Tab aus (P146)', (WidgetTester tester) async {
    await show(
      tester,
      Stack(
        children: <Widget>[
          Positioned(top: 0, child: button('frei', () {})),
          Positioned(top: 100, child: button('verdeckt', () {})),
          Positioned(top: 190, child: button('halb', () {})),
          Positioned(top: 900, child: button('unten raus', () {})),
          Positioned(
            top: 100,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              child: const SizedBox(width: 300, height: 100),
            ),
          ),
        ],
      ),
    );
    for (final String name in <String>['frei', 'halb', 'frei']) {
      await press(tester, LogicalKeyboardKey.tab);
      expect(ring(tester), tester.getRect(find.byKey(Key(name))));
    }
  });

  testWidgets('über einer Seite bleibt Tab in dem, was oben liegt', (
    WidgetTester tester,
  ) async {
    await show(
      tester,
      Stack(
        children: <Widget>[
          Positioned(top: 0, child: button('unten', () {})),
          Positioned(
            top: 200,
            child: FocusTrap(
              child: Column(
                children: <Widget>[button('a', () {}), button('b', () {})],
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pump();
    for (final String name in <String>['a', 'b', 'a']) {
      await press(tester, LogicalKeyboardKey.tab);
      expect(ring(tester), tester.getRect(find.byKey(Key(name))));
    }
  });

  testWidgets('für den Vorleser ändert sich nichts', (
    WidgetTester tester,
  ) async {
    await show(
      tester,
      Column(
        children: <Widget>[
          Semantics(container: true, child: button('neu', () {})),
          Semantics(
            container: true,
            child: GestureDetector(onTap: () {}, child: const Text('alt')),
          ),
        ],
      ),
    );
    final SemanticsData now = tester
        .getSemantics(find.text('neu'))
        .getSemanticsData();
    final SemanticsData before = tester
        .getSemantics(find.text('alt'))
        .getSemanticsData();
    expect(now.actions, before.actions);
    expect(now.flagsCollection, before.flagsCollection);
  });
}
