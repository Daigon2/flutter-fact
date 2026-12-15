import 'package:fact_app/features/discovery/presentation/fact_categories.dart';
import 'package:fact_app/features/discovery/presentation/fact_next_pill.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die eingeklappte Karte „Nächster Fakt“ als reines Widget, P27c.
/// `screen-map.jsx:5953-5980`.
void main() {
  late int taps;

  setUp(() => taps = 0);

  Future<void> pumpPill(
    WidgetTester tester, {
    bool reducedMotion = false,
    String distance = '320 m',
  }) async {
    await tester.pumpWidget(
      MaterialApp(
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
                  bottom: FactNextPill.bottomOffsetFor(0),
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
        matching: find.text(factCategoryStylesByKey['hist']!.emoji),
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

  testWidgets('sitzt rechts unten über der Karte: rechts 12, unten 98', (
    tester,
  ) async {
    // `bottom: calc(max(24px, env(safe-area-inset-bottom)) + 74px)`,
    // `right: 12` (`:5963`). Vier Pixel höher als die Karte selbst.
    await pumpPill(tester);
    await tester.pump(FactNextPill.popIn);

    expect(FactNextPill.rightInset, 12);
    expect(FactNextPill.bottomOffsetFor(0), 98);
    expect(FactNextPill.bottomOffsetFor(40), 114);
    expect(
      FactNextPill.bottomOffsetFor(0) - FactTeaserCard.bottomOffsetFor(0),
      4,
    );
    final Size screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final Rect pill = tester.getRect(find.byType(FactNextPill));
    expect(pill.right, closeTo(screen.width - 12, 0.01));
    expect(pill.bottom, closeTo(screen.height - 98, 0.01));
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
