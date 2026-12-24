import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/widgets/story_player_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_fonts.dart';
import '../../support/controls.dart';
import '../../support/step_flow.dart';
import '../../support/unbroken_words.dart';
import 'planning_app.dart';

/// Beim Planen gehört die Karte dem Blatt: Kopf und Tab-Leiste fahren weg und
/// kommen immer wieder (P133, Abschnitt 3 und F10).
void main() {
  setUpAll(loadAppFonts);

  late PlanningApp app;
  setUp(() => app = PlanningApp());

  Finder anchor(AnchorId id) => find.byWidgetPredicate(
    (Widget widget) => widget is AnchorTarget && widget.anchorId == id,
  );

  /// Was weg sein muss, solange geplant wird.
  final Map<String, Finder> hidden = <String, Finder>{
    'Tab-Leiste': find.byType(FloatingTabBar),
    'Stadt': find.byType(MapCityPill),
    'Coins': anchor(DiscoveryAnchors.coins),
    'Level': find.byType(MapLevelBadge),
    'Kompass': anchor(DiscoveryAnchors.compass),
  };

  Map<String, Rect> places(WidgetTester tester) => <String, Rect>{
    for (final MapEntry<String, Finder>(:key, :value) in hidden.entries)
      if (value.evaluate().isNotEmpty) key: tester.getRect(value),
  };

  double toggleTop(WidgetTester tester) =>
      tester.getTopLeft(find.byType(MapModeToggle)).dy;

  Future<void> plan(WidgetTester tester) async {
    app.select(MapMode.tour);
    await tester.pumpAndSettle();
    expect(find.byType(StepSheet), findsOneWidget);
    expect(places(tester), isEmpty);
  }

  testWidgets('beim Planen verschwinden Kopf und Leiste, der Umschalter rückt '
      'nach oben', (WidgetTester tester) async {
    await app.pump(tester, top: 47, bottom: 34);
    expect(places(tester).keys, hidden.keys);
    expect(toggleTop(tester), 47 + 138);

    await plan(tester);
    expect(toggleTop(tester), 47 + 54);
    expect(
      tester.getBottomLeft(find.byType(MapModeToggle)).dy,
      47 + MapTopChrome.planningMapTop,
    );
    // Auch für die Vorlesehilfe ist nur noch da, was man sieht.
    final Iterable<String> names = controlsOnScreen(
      tester,
    ).map((Control control) => control.name);
    expect(names, containsAll(<String>['Entdecken', 'Schließen']));
    for (final String gone in <String>['Reisebuch', 'Spielen', 'Profil']) {
      expect(names, isNot(contains(gone)));
    }
    expect(names.where((String name) => name.contains('Coins')), isEmpty);
    // Das Blatt reicht bis unter den Rand des Geräts, sein Inhalt nicht.
    expect(tester.getRect(find.byKey(StepSheet.surfaceKey)).bottom, 844);
    expect(
      tester.getRect(find.byType(PrimaryButton)).bottom,
      lessThan(844 - 34),
    );
  });

  testWidgets('alles fährt in 340 ms weg und zurück', (
    WidgetTester tester,
  ) async {
    await app.pump(tester, bottom: 34);
    final Map<String, Rect> before = places(tester);

    Future<void> ride(MapMode mode, {required double to}) async {
      final double from = toggleTop(tester);
      app.select(mode);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 170));
      expect(toggleTop(tester), isNot(closeTo(from, 5)));
      expect(toggleTop(tester), isNot(closeTo(to, 5)));
      final Map<String, Rect> midway = places(tester);
      expect(midway.keys, before.keys);
      for (final String part in midway.keys) {
        final double moved = midway[part]!.top - before[part]!.top;
        expect(moved.abs(), greaterThan(5), reason: part);
        expect(moved > 0, part == 'Tab-Leiste', reason: part);
      }
      // Unterwegs trifft kein Finger mehr einen Knopf, der gerade geht.
      if (mode == MapMode.tour) {
        expect(
          controlsOnScreen(tester).map((Control control) => control.name),
          isNot(contains('Reisebuch')),
        );
      }
      await tester.pump(const Duration(milliseconds: 171));
      expect(toggleTop(tester), to);
    }

    await ride(MapMode.tour, to: 54);
    await tester.pumpAndSettle();
    expect(places(tester), isEmpty);
    await ride(MapMode.factFinder, to: 138);
    await tester.pumpAndSettle();
    expect(places(tester), before);
  });

  testWidgets('mit weniger Bewegung springt es (F5)', (
    WidgetTester tester,
  ) async {
    await app.pump(tester, reduceMotion: true);
    app.select(MapMode.tour);
    await tester.pump();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(places(tester), isEmpty);
    expect(toggleTop(tester), 54);
    app.select(MapMode.factFinder);
    await tester.pump();
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(places(tester).keys, hidden.keys);
  });

  testWidgets('eine offene Blase geht beim Planen zu', (
    WidgetTester tester,
  ) async {
    await app.pump(tester);
    await tester.tap(hidden['Coins']!);
    await tester.pumpAndSettle();
    expect(find.byType(MapInfoBubble), findsOneWidget);
    await plan(tester);
    expect(find.byType(MapInfoBubble), findsNothing);
  });

  testWidgets('der Mini-Player bleibt über dem Rand stehen', (
    WidgetTester tester,
  ) async {
    await app.pump(tester, bottom: 34);
    await app.container
        .read(factSpeechProvider.notifier)
        .read(
          const Fact(
            id: FactId(7),
            content: FactText(title: 'Der Löwe am Tor'),
          ),
          whole: true,
        );
    await tester.pumpAndSettle();
    await plan(tester);

    final Rect player = tester.getRect(find.byKey(StoryPlayerBar.barKey));
    expect(player.bottom, closeTo(844 - 34 - StoryPlayerBar.bottomGap, 1));
    expect(
      tester.getRect(find.byType(PrimaryButton)).bottom,
      lessThan(player.top),
    );
    await tester.tap(find.byKey(StoryPlayerBar.closeKey));
    await tester.pumpAndSettle();
    expect(find.byKey(StoryPlayerBar.barKey), findsNothing);
    expect(places(tester), isEmpty);
  });

  group('danach ist alles wieder da (F10)', () {
    final Map<String, Future<void> Function(WidgetTester)> ways =
        <String, Future<void> Function(WidgetTester)>{
          '„Entdecken“': (WidgetTester tester) =>
              tester.tap(find.text('Entdecken')),
          'das Kreuz': (WidgetTester tester) =>
              tester.tap(find.bySemanticsLabel('Schließen')),
          '91 px gezogen': (WidgetTester tester) => tester.timedDrag(
            find.text('Worauf hast du Lust?'),
            const Offset(0, 91),
            const Duration(milliseconds: 200),
          ),
          'die Zurück-Geste': (WidgetTester tester) =>
              tester.binding.handlePopRoute(),
        };
    for (final MapEntry<String, Future<void> Function(WidgetTester)>(
          key: way,
          value: leave,
        )
        in ways.entries) {
      testWidgets(way, (WidgetTester tester) async {
        await app.pump(tester);
        final Map<String, Rect> before = places(tester);
        await plan(tester);
        await leave(tester);
        await tester.pumpAndSettle();
        expect(find.byType(StepSheet), findsNothing);
        expect(places(tester), before);
        expect(toggleTop(tester), 138);
      });
    }

    testWidgets('89 px gezogen bleibt offen', (WidgetTester tester) async {
      await app.pump(tester);
      await plan(tester);
      await tester.timedDrag(
        find.text('Worauf hast du Lust?'),
        const Offset(0, 89),
        const Duration(milliseconds: 200),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StepSheet), findsOneWidget);
      expect(places(tester), isEmpty);
    });
  });

  group('der Zustand bleibt nie hängen', () {
    testWidgets('eine Mitteilung öffnet einen anderen Reiter', (
      WidgetTester tester,
    ) async {
      await app.pump(tester);
      await plan(tester);
      app.router.go('/profile');
      await tester.pumpAndSettle();
      expect(find.text('Seite profile'), findsOneWidget);
      expect(find.byType(FloatingTabBar), findsOneWidget);

      // Zurück auf der Karte steht das Blatt noch da, also ist auch wieder
      // Platz dafür.
      app.router.go('/map');
      await tester.pumpAndSettle();
      expect(find.byType(StepSheet), findsOneWidget);
      expect(places(tester), isEmpty);
      await tester.tap(find.bySemanticsLabel('Schließen'));
      await tester.pumpAndSettle();
      expect(places(tester).keys, hidden.keys);
    });

    testWidgets('ein Link öffnet eine Akte im Karten-Reiter', (
      WidgetTester tester,
    ) async {
      await app.pump(tester);
      await plan(tester);
      app.router.go('/map/story');
      await tester.pumpAndSettle();
      expect(find.text('Akte'), findsOneWidget);
      expect(find.byType(FloatingTabBar), findsOneWidget);

      await tester.tap(find.text('Karte'));
      await tester.pumpAndSettle();
      expect(find.byType(StepSheet), findsOneWidget);
      expect(places(tester), isEmpty);
    });

    testWidgets('abgemeldet mitten im Planen', (WidgetTester tester) async {
      await app.pump(tester);
      await plan(tester);
      app.router.go('/signed-out');
      await tester.pumpAndSettle();
      expect(app.isPlanning, isFalse);

      // S3 räumt beim Abmelden den Modus auf, das Blatt ist dann weg.
      app.select(MapMode.factFinder);
      app.router.go('/map');
      await tester.pumpAndSettle();
      expect(places(tester).keys, hidden.keys);
    });

    testWidgets('schnell auf und zu', (WidgetTester tester) async {
      await app.pump(tester);
      final Map<String, Rect> before = places(tester);
      for (final MapMode mode in <MapMode>[
        MapMode.tour,
        MapMode.factFinder,
        MapMode.tour,
        MapMode.factFinder,
      ]) {
        app.select(mode);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();
      expect(places(tester), before);
      expect(app.isPlanning, isFalse);
    });
  });

  // F2 mit dem echten Umschalter, der echten Leiste und Gerätemaßen.
  group('freie Karte zwischen Umschalter und Blatt', () {
    for (final (Size size, double top, double bottom, double free)
        in <(Size, double, double, double)>[
          (const Size(320, 568), 20, 0, 110),
          (const Size(375, 640), 0, 0, 110),
          (const Size(390, 700), 0, 0, 170),
          (const Size(390, 844), 47, 34, 170),
        ]) {
      testWidgets('${size.width} x ${size.height}', (
        WidgetTester tester,
      ) async {
        for (final FlowPage page in FlowPage.values) {
          app = PlanningApp();
          await app.pump(
            tester,
            size: size,
            top: top,
            bottom: bottom,
            first: page,
          );
          await plan(tester);
          expect(tester.takeException(), isNull);
          expectNoBrokenWords(tester);
          expect(
            tester.getRect(find.byKey(StepSheet.surfaceKey)).top -
                tester.getRect(find.byType(MapModeToggle)).bottom,
            greaterThanOrEqualTo(free),
            reason: page.name,
          );
          await tester.pumpWidget(const SizedBox());
        }
      });
    }

    testWidgets('die Karte darüber nimmt Finger an, das Blatt nicht', (
      WidgetTester tester,
    ) async {
      await app.pump(tester);
      await plan(tester);
      bool hitsMap(Offset at) {
        final HitTestResult result = HitTestResult();
        tester.binding.hitTestInView(result, at, tester.view.viewId);
        final RenderObject map = tester.renderObject(
          find.byKey(PlanningApp.mapKey),
        );
        return result.path.any((HitTestEntry entry) => entry.target == map);
      }

      final double edge = tester.getRect(find.byKey(StepSheet.surfaceKey)).top;
      expect(hitsMap(Offset(195, edge - 40)), isTrue);
      expect(hitsMap(Offset(195, edge + 10)), isFalse);
    });
  });
}
