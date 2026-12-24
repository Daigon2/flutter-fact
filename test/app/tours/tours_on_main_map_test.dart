import 'package:fact_app/features/discovery/presentation/fact_overlay.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/domain/entities/saved_tour.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_wish_sheet.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
    expect(find.byType(TourWishSheet), findsNothing);
    expect(phone.device.read, isEmpty);
    expect(phone.container.exists(activeTourProvider), isFalse);
  });

  testWidgets('ein Tipp auf „Rundgang“, ein Tipp auf „Planen“', (tester) async {
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    expect(find.text('Entdecken'), findsOneWidget);
    await tester.tap(find.text('Rundgang'));
    await tester.pump();
    expect(find.byType(TourWishSheet), findsOneWidget);
    await tester.tap(find.byKey(TourWishSheet.planKey));
    await tester.pump();
    expect(phone.container.read(activeTourProvider), isA<TourProposed>());

    // Zurück bei „Entdecken“ erinnert ein Punkt an die Route.
    phone.select(MapMode.factFinder);
    await tester.pump();
    expect(find.byType(TourWishSheet), findsNothing);
    expect(
      tester.widget<MapModeToggle>(find.byType(MapModeToggle)).tourReady,
      isTrue,
    );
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
    expect(find.byType(TourWishSheet), findsOneWidget);
    phone.container.read(huntSwitch.notifier).set(isRunning: true);
    await tester.pump();
    await tester.pump();
    expect(find.byType(TourWishSheet), findsNothing);
    expect(phone.container.read(mapModeProvider), MapMode.factFinder);
  });

  testWidgets('RG6: die Vorschau hat die Karte für sich', (tester) async {
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    bool isShown(String id) => phone.map.overlays.containsKey(id);
    await phone.paintUntil(tester, () => isShown(factOverlayId));
    expect(isShown(factOverlayId), isTrue);
    phone.select(MapMode.tour);
    await tester.pump();
    expect(isShown(factOverlayId), isTrue);
    phone.planning.plan();
    await phone.paintUntil(tester, () => isShown(tourStopsOverlayId));
    expect(phone.map.overlays.keys, <String>[tourStopsOverlayId]);
    phone.select(MapMode.factFinder);
    await tester.pump();
    expect(isShown(factOverlayId), isTrue);
    expect(isShown(tourStopsOverlayId), isFalse);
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
      await tester.tap(find.text('📍 Mein Standort'));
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
      await tester.pump();
      await tester.tap(find.text('📍 Mein Standort'));
      await tester.pump();
      expect(phone.permission.requests, 0);
      expect(phone.permission.openedFor, hasLength(1));
    });
  });
}
