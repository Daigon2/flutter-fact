import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/tours/hunt_or_tour.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/tours/tour_fixtures.dart';
import 'tour_map_harness.dart';

/// Vor der Schnitzeljagd (N5).
void main() {
  late WatchedStore device;
  late ProviderContainer container;
  late List<bool> answers;

  Future<void> pump(
    WidgetTester tester, {
    required bool isWalking,
    bool isOn = true,
  }) async {
    device = WatchedStore();
    answers = <bool>[];
    final List<Fact> facts = <Fact>[factAt(1, north: 300)];
    container = ProviderContainer(
      overrides: [
        ...toursOverrides(),
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          if (isOn) NewFeature.walkingTour,
        }),
        huntRunningProvider.overrideWithValue(false),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        tourClockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 23)),
        activeTourStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueActiveTourStore(device, account: account),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(),
        ),
        allFactsProvider.overrideWith((ref) async => facts),
      ],
    );
    addTearDown(container.dispose);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Consumer(
            builder: (BuildContext context, WidgetRef ref, _) => TextButton(
              onPressed: () async =>
                  answers.add(await mayStartHunt(context, ref)),
              child: const Text('Jagd starten'),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    if (isWalking) {
      container.listen(activeTourProvider, (_, _) {});
      container.read(activeTourProvider.notifier)
        ..propose(TourPlan(start: center, minutes: 90, stops: facts))
        ..setOff();
      await tester.pump();
    }
    await tester.tap(find.text('Jagd starten'));
    await tester.pumpAndSettle();
  }

  bool isStored() => KeyValueActiveTourStore(device).read() != null;

  testWidgets('bejaht: der Rundgang ist weg, bevor die Jagd schreibt', (
    tester,
  ) async {
    await pump(tester, isWalking: true);
    expect(find.text('Rundgang beenden?'), findsOneWidget);
    expect(answers, isEmpty);
    expect(isStored(), isTrue);
    await tester.tap(find.text('Beenden'));
    await tester.pumpAndSettle();
    expect(answers, <bool>[true]);
    expect(container.read(activeTourProvider), isNull);
    expect(isStored(), isFalse);
  });

  testWidgets('auf 320 px mit dreifacher Schrift sind beide Antworten da', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, isWalking: true);
    await tester.ensureVisible(find.text('Weitergehen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Weitergehen'));
    await tester.pumpAndSettle();
    expect(answers, <bool>[false]);
  });

  testWidgets('verneint oder weggetippt: nichts ändert sich', (tester) async {
    await pump(tester, isWalking: true);
    final ActiveTour? before = container.read(activeTourProvider);
    await tester.tap(find.text('Weitergehen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jagd starten'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(answers, <bool>[false, false]);
    expect(container.read(activeTourProvider), same(before));
    expect(isStored(), isTrue);
  });

  testWidgets('ohne Rundgang fragt niemand', (tester) async {
    await pump(tester, isWalking: false);
    expect(answers, <bool>[true]);
  });

  testWidgets('ohne Schalter wird nicht einmal nachgesehen', (tester) async {
    await pump(tester, isWalking: false, isOn: false);
    expect(answers, <bool>[true]);
    expect(device.read, isEmpty);
    expect(container.exists(activeTourProvider), isFalse);
  });
}
