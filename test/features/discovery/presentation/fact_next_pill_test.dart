import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/symbols.dart';

/// Die eingeklappte Karte „Nächster Fakt“ als reines Widget, P27c.
/// `screen-map.jsx:5953-5980`.
void main() {
  late int taps;

  setUp(() => taps = 0);

  Future<void> pumpPill(
    WidgetTester tester, {
    bool reducedMotion = false,
    String distance = '320 m',
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Builder(
          builder: (BuildContext context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reducedMotion),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Positioned(
                  right: FactNextPill.rightInset,
                  bottom: 20,
                  child: FactNextPill(
                    style: factCategoryStylesByKey['hist']!,
                    distance: distance,
                    semanticLabel: 'Nächsten Fakt zeigen, $distance entfernt',
                    onTap: () => taps++,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('Ballonkopf 34 in Kategoriefarbe, Entfernung, Pfeil nach oben', (
    tester,
  ) async {
    await pumpPill(tester);
    await tester.pump(FactNextPill.popIn);

    final Finder head = find.byKey(FactNextPill.balloonHeadKey);
    expect(tester.getSize(head), const Size(34, 34));
    expect(
      find.descendant(
        of: head,
        matching: findSymbol(factCategoryStylesByKey['hist']!.symbol),
      ),
      findsOneWidget,
    );
    expect(find.text('320 m'), findsOneWidget);
    // Mindesthöhe 48 (`minHeight: 48`, `:5964`).
    expect(
      tester.getSize(find.byType(FactNextPill)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('E-877: hell auf der hellen Karte, dunkel auf der dunklen', (
    tester,
  ) async {
    for (final (ThemeData theme, Color ground, Color ink)
        in <(ThemeData, Color, Color)>[
          (
            ThemeData.light(),
            const Color.fromRGBO(255, 253, 249, 0.96),
            const Color(0xFF1A1208),
          ),
          (
            ThemeData.dark(),
            const Color.fromRGBO(28, 24, 20, 0.92),
            const Color(0xFFFDF5E8),
          ),
        ]) {
      await pumpPill(tester, theme: theme);
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is Container &&
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).color == ground,
        ),
        findsOneWidget,
      );
      expect(tester.widget<Text>(find.text('320 m')).style!.color, ink);
    }
  });

  testWidgets('ein Tipp klappt auf, die Vorlesehilfe nennt die Entfernung', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pumpPill(tester);
    await tester.pump(FactNextPill.popIn);

    expect(
      find.bySemanticsLabel('Nächsten Fakt zeigen, 320 m entfernt'),
      findsOneWidget,
    );
    await tester.tap(find.byType(FactNextPill));
    await tester.pump();

    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('erscheint mit `nfbPillIn`: von 0,6 auf 1 in 260 ms', (
    tester,
  ) async {
    await pumpPill(tester);

    final Finder scale = find.byKey(FactNextPill.entranceKey);
    expect(
      tester.widget<Transform>(scale).transform.entry(0, 0),
      closeTo(0.6, 0.001),
    );
    await tester.pump(FactNextPill.popIn);
    expect(
      tester.widget<Transform>(scale).transform.entry(0, 0),
      closeTo(1, 0.001),
    );
    expect(FactNextPill.popIn, const Duration(milliseconds: 260));
  });

  testWidgets('mit reduzierter Bewegung ohne Animation', (tester) async {
    await pumpPill(tester, reducedMotion: true);

    expect(find.byKey(FactNextPill.entranceKey), findsNothing);
    expect(find.text('320 m'), findsOneWidget);
  });

  testWidgets('bei Schrift 2.0 auf 320 Pixeln läuft nichts über', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320 * 3, 640 * 3)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpPill(tester, distance: '12.4 km');
    await tester.pump(FactNextPill.popIn);

    expect(tester.takeException(), isNull);
  });
}
