import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/tours/tours_composition.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/tours/tour_fixtures.dart';
import 'tour_map_harness.dart';

/// Die Akte während eines Rundgangs (N4).
void main() {
  late ProviderContainer container;
  late WatchedStore device;
  final List<Fact> facts = <Fact>[for (int i = 1; i <= 4; i++) factAt(i)];

  Future<void> open(
    WidgetTester tester,
    int factId, {
    bool isWalking = true,
    bool isOn = true,
  }) async {
    device = WatchedStore();
    container = ProviderContainer(
      overrides: [
        ...toursOverrides(),
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          // P157: die Rätsel der Akte liegen unter „Spielen“.
          NewFeature.play,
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
          InMemoryCollectedFactsStore(const <FactId>[FactId(4)]),
        ),
        audioModeStoreProvider.overrideWithValue(InMemoryAudioModeStore()),
        allFactsProvider.overrideWith((ref) async => facts),
        for (final Fact fact in facts)
          factByIdProvider(fact.id).overrideWith((ref) => fact),
      ],
    );
    addTearDown(container.dispose);
    if (isWalking) {
      container.listen(activeTourProvider, (_, _) {});
      container.read(activeTourProvider.notifier)
        ..propose(
          TourPlan(start: center, minutes: 90, stops: facts.sublist(0, 2)),
        )
        ..setOff();
    }
    final GoRouter router = GoRouter(
      initialLocation: FactRoute(factId: factId).location,
      routes: <RouteBase>[
        GoRoute(
          path: '/map',
          builder: (_, _) => const SizedBox.shrink(),
          routes: <RouteBase>[
            GoRoute(
              path: 'fact/:factId',
              builder: (BuildContext context, GoRouterState state) => Scaffold(
                body: FactRoute(factId: factId).build(context, state),
              ),
            ),
          ],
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
    await tester.pumpAndSettle();
  }

  FactPage page(WidgetTester tester) => tester.widget(find.byType(FactPage));

  testWidgets('ein Stopp trägt seine Nummer', (tester) async {
    await open(tester, 2);
    expect(find.text('Stopp 2 von 2'), findsOneWidget);
    expect(page(tester).puzzles, isNull);
  });

  testWidgets('was am Weg dazukommt, heißt Abstecher', (tester) async {
    await open(tester, 3);
    expect(find.text('Abstecher am Weg'), findsNothing);
    container.read(activeTourProvider.notifier).collectedHere(const FactId(3));
    await tester.pumpAndSettle();
    expect(find.text('Abstecher am Weg'), findsOneWidget);
  });

  testWidgets('eine alte Geschichte aus der Sammlung trägt nichts', (
    tester,
  ) async {
    await open(tester, 4);
    expect(find.text('Abstecher am Weg'), findsNothing);
    expect(page(tester).tourNote, isNull);
  });

  testWidgets('nach dem Ende gibt es die Rätsel wieder', (tester) async {
    await open(tester, 1);
    container.read(activeTourProvider.notifier).finish();
    await tester.pumpAndSettle();
    expect(page(tester).tourNote, isNull);
    expect(page(tester).puzzles, isNotNull);
  });

  testWidgets('ohne Schalter ist die Akte wie immer', (tester) async {
    await open(tester, 1, isWalking: false, isOn: false);
    expect(page(tester).tourNote, isNull);
    expect(page(tester).puzzles, isNotNull);
    expect(device.read, isEmpty);
  });
}
