import 'package:fact_app/app/shell/planning_mode.dart';
import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/presentation/tour_dots.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/tour_pin.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/tours/tour_answers.dart';
import '../../features/tours/tour_fixtures.dart';
import '../../support/app_fonts.dart';
import 'tour_map_harness.dart';

/// Der Rundgang auf der echten Kartenseite (RG5 bis RG8).
void main() {
  late TourMapHarness phone;

  setUpAll(loadAppFonts);
  setUp(() => phone = TourMapHarness());

  testWidgets('A1: Schalter aus, die Karte weiß nichts vom Rundgang', (
    tester,
  ) async {
    // Auch nicht, wenn von früher noch einer gespeichert ist.
    await KeyValueActiveTourStore(phone.device).write(
      SavedTourRun(
        TourRun.start(
          start: center,
          plannedMinutes: 90,
          plannedMeters: 3000,
          factIds: const <int>[1, 2],
          at: phone.now,
        ),
      ),
    );
    phone
      ..isOn = false
      ..facts = <Fact>[factAt(1, north: 300), factAt(2, north: 600)];
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    expect(find.byType(MapModeToggle), findsNothing);
    // Einsammeln wie immer, und niemand schaut nach einem Rundgang.
    await phone.walkTo(tester, 300);
    await phone.waitForFile(tester);
    expect(phone.opened, <int>[1]);
    expect(phone.container.read(mapHasTourProvider), isFalse);
    expect(find.byType(TourWalkCard), findsNothing);
    // Auch wer den Modus auf anderem Weg stellt, sieht kein Blatt.
    phone.select(MapMode.tour);
    await tester.pump();
    expect(find.byType(StepSheet), findsNothing);
    expect(phone.device.read, isEmpty);
    expect(phone.container.exists(activeTourProvider), isFalse);
  });

  testWidgets('von „Rundgang“ durch drei Fragen bis zum Losgehen', (
    tester,
  ) async {
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    expect(find.text('Entdecken'), findsOneWidget);
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await phone.settleSheet(tester);
    }

    await tap('Rundgang');
    expect(find.text('Worauf hast du Lust?'), findsOneWidget);
    expect(phone.container.read(planningModeProvider), isTrue);
    await tap('Weiter');
    await tap('Hier, wo ich bin');
    await tap('Weiter');
    expect(phone.container.read(activeTourProvider), isA<TourProposed>());

    // Zurück bei „Entdecken“ erinnert ein Punkt an die Route.
    await tap('Entdecken');
    expect(find.byType(StepSheet), findsNothing);
    expect(phone.container.read(planningModeProvider), isFalse);
    expect(
      tester.widget<MapModeToggle>(find.byType(MapModeToggle)).tourReady,
      isTrue,
    );

    await tap('Rundgang');
    await tap('Losgehen');
    expect(find.byType(StepSheet), findsNothing);
    expect(find.byType(TourWalkCard), findsOneWidget);
    expect(phone.container.read(planningModeProvider), isFalse);
  });

  testWidgets('die Knöpfe des Umschalters sind 48 hoch', (tester) async {
    await phone.pump(tester, size: const Size(320, 640));
    for (final String label in <String>['Entdecken', 'Rundgang']) {
      final Finder button = find.ancestor(
        of: find.text(label),
        matching: find.byType(GestureDetector),
      );
      expect(tester.getSize(button.first).height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('während einer Jagd fehlt der Umschalter', (tester) async {
    phone.isHunting = true;
    await phone.pump(tester);
    expect(find.byType(MapModeToggle), findsNothing);
    expect(phone.device.read, isEmpty);
  });

  testWidgets('beginnt eine Jagd, geht das Blatt zu', (tester) async {
    await phone.pump(tester);
    phone.select(MapMode.tour);
    await tester.pump();
    expect(find.byType(StepSheet), findsOneWidget);
    phone.container.read(huntSwitch.notifier).set(isRunning: true);
    await phone.settleSheet(tester);
    expect(find.byType(StepSheet), findsNothing);
    expect(phone.container.read(mapModeProvider), MapMode.factFinder);
  });

  testWidgets('beim Einrichten gehört die Karte dem Rundgang', (tester) async {
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    bool isShown(String id) => phone.map.overlays.containsKey(id);
    await phone.paintUntil(tester, () => isShown(factOverlayId));
    expect(isShown(factOverlayId), isTrue);
    phone.select(MapMode.tour);
    await phone.settleSheet(tester);
    await phone.paintUntil(
      tester,
      () => isShown(tourDotsOverlayId) && isShown(tourMeOverlayId),
    );
    expect(phone.map.overlays.keys.toSet(), <String>{
      tourDotsOverlayId,
      tourMeOverlayId,
    });
    phone.planning.answerAll();
    await phone.paintUntil(tester, () => isShown(tourStopsOverlayId));
    expect(isShown(factOverlayId), isFalse);
    phone.select(MapMode.factFinder);
    await phone.settleSheet(tester);
    expect(phone.map.overlays.keys, <String>[factOverlayId]);
  });

  testWidgets('F10: auch über der Nadel schließt der Umschalter', (
    tester,
  ) async {
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    phone.select(MapMode.tour);
    await phone.settleSheet(tester);
    phone.planning
      ..next()
      ..openSearch()
      ..openPin();
    await phone.settleSheet(tester);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(TourPin), findsOneWidget);
    // Der Tipp muss den Knopf treffen und nicht die Karte darüber.
    expect(find.text('Entdecken').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Entdecken'));
    await phone.settleSheet(tester);
    expect(find.byType(StepSheet), findsNothing);
  });

  testWidgets('zu und wieder auf: die Antworten überleben die Kartenfahrt', (
    tester,
  ) async {
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    phone.select(MapMode.tour);
    await phone.settleSheet(tester);
    phone.planning.toggleTopic(FactTopic.myth);
    phone.select(MapMode.factFinder);
    await phone.settleSheet(tester);
    // Weit weg von jeder Stadt.
    await phone.walkTo(tester, 300000);
    phone.select(MapMode.tour);
    await phone.settleSheet(tester);
    await phone.walkTo(tester, 0);
    expect(phone.container.read(tourPlanningProvider).topics, <FactTopic>{
      FactTopic.myth,
    });
  });

  testWidgets('der Nachweis der Karte ist beim Einrichten zu sehen', (
    tester,
  ) async {
    await phone.pump(tester);
    phone.select(MapMode.tour);
    await phone.settleSheet(tester);
    final double sheet = tester.getTopLeft(find.byKey(StepSheet.surfaceKey)).dy;
    expect(
      tester
          .widgetList(find.byType(MapAttribution))
          .map((Widget credit) => tester.getRect(find.byWidget(credit)).bottom)
          .where((double bottom) => bottom <= sheet),
      hasLength(1),
    );
    // Und eine Vorlesehilfe findet ihn einmal, nicht zweimal.
    expect(find.semantics.byLabel(RegExp('OpenStreetMap')), findsOneWidget);
  });

  testWidgets('RG6: beim Planen springt nichts auf', (tester) async {
    phone.facts = <Fact>[
      for (int i = 1; i <= 4; i++) factAt(i, north: i * 200),
    ];
    await phone.pump(tester);
    await phone.walkTo(tester, 100);
    phone.select(MapMode.tour);
    await tester.pump();
    await phone.walkTo(tester, 200);
    await tester.pump(const Duration(seconds: 3));
    expect(phone.opened, isEmpty);
    phone.select(MapMode.factFinder);
    await tester.pump();
    await phone.walkTo(tester, 201);
    await tester.pump(const Duration(seconds: 3));
    expect(phone.opened, <int>[1]);
  });

  group('Standort', () {
    testWidgets('B2: das Blatt fragt nicht, der Tipp schon', (tester) async {
      phone.permission.access = DeviceLocationAccess.askable;
      await phone.pump(tester);
      await tester.pump();
      expect(find.byType(LocationPrimeCard), findsOneWidget);
      phone.select(MapMode.tour);
      await tester.pump();
      // Nur eine Karte unten.
      expect(find.byType(LocationPrimeCard), findsNothing);
      expect(phone.permission.requests, 0);
      await phone.settleSheet(tester);
      phone.planning.next();
      await phone.settleSheet(tester);
      await tester.tap(find.text('Standort freigeben'));
      await tester.pump();
      expect(phone.permission.requests, 1);
    });

    testWidgets('dreifache Schrift: nichts von der Karte liegt auf der '
        'Erklärkarte (J173)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      phone.permission.access = DeviceLocationAccess.askable;
      await phone.pump(tester, size: const Size(320, 640));
      await tester.pump();
      final Finder card = find.byType(LocationPrimeCard);
      final Rect area = tester.getRect(card).deflate(24);
      final RenderObject box = tester.renderObject(card);
      for (double y = area.top; y < area.bottom; y += 20) {
        for (final double x in <double>[area.left, area.right]) {
          expect(
            tester
                .hitTestOnBinding(Offset(x, y))
                .path
                .map((HitTestEntry entry) => entry.target),
            contains(box),
            reason: '$x, $y',
          );
        }
      }
    });

    testWidgets('abgelehnt führt der Tipp in die Einstellungen', (
      tester,
    ) async {
      phone.permission.access = DeviceLocationAccess.denied;
      await phone.pump(tester);
      await tester.pump();
      phone.select(MapMode.tour);
      await phone.settleSheet(tester);
      phone.planning.next();
      await phone.settleSheet(tester);
      await tester.tap(find.text('Standort freigeben'));
      await tester.pump();
      expect(phone.permission.requests, 0);
      expect(phone.permission.openedFor, hasLength(1));
    });
  });
}
