import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/lifecycle/app_foreground.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/then_and_now_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/then_and_now.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/facts/presentation/pages/then_and_now_page.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_permission_service.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';
import '../../support/fake_location.dart';
import '../../support/fake_then_and_now.dart';

/// Der Knopf auf der Fakt-Seite und die Route von Damals/Heute, samt Schalter
/// (H1 bis H4 und H15 in `docs/rebuild/nv1-fotos-faelle.md`).
void main() {
  setUpAll(loadAppFonts);

  const FactId id = FactId(1);
  final Finder button = find.text('Damals & Heute');

  Future<void> settle(WidgetTester tester) async {
    // Das Rad, solange das Bild lädt, dreht sich sonst endlos.
    await settlePictures(tester);
    await tester.pumpAndSettle();
  }

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required FakeThenAndNowRepository pictures,
    bool on = true,
    bool collected = true,
    String? at,
    StreamingFakeLocationService? location,
    FakeLocationPermissionService? permission,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await PictureServer.start(tester);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          if (on) NewFeature.thenAndNow,
        }),
        thenAndNowRepositoryProvider.overrideWithValue(pictures),
        if (location != null)
          locationServiceProvider.overrideWithValue(location),
        if (permission != null)
          locationPermissionServiceProvider.overrideWithValue(permission),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(<FactId>[if (collected) id]),
        ),
        audioModeStoreProvider.overrideWithValue(InMemoryAudioModeStore()),
        factByIdProvider(id).overrideWith(
          (Ref ref) => const Fact(
            id: id,
            content: FactText(title: 'Der Markt', body: 'Ein Absatz.'),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final GoRouter router = GoRouter(
      initialLocation: at ?? const FactRoute(factId: 1).location,
      routes: <RouteBase>[
        GoRoute(
          path: '/map',
          builder: (_, _) => const Text('KARTE'),
          routes: <RouteBase>[
            GoRoute(
              path: 'fact/:factId',
              builder: (BuildContext context, GoRouterState state) => Scaffold(
                body: const FactRoute(factId: 1).build(context, state),
              ),
            ),
          ],
        ),
        $thenAndNowRoute,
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
    await settle(tester);
    return container;
  }

  final String direct = const ThenAndNowRoute(factId: 1).location;

  testWithPictures(
    'H1: der Knopf führt vom gesammelten Fakt ins Bild und zurück',
    (tester) async {
      await pump(
        tester,
        pictures: FakeThenAndNowRepository(ThenAndNow(then: thenPicture())),
      );

      expect(find.text('So sah es hier früher aus'), findsOneWidget);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await settle(tester);
      expect(find.byType(ThenAndNowPage), findsOneWidget);
      expect(find.text('Der Markt vor dem Umbau.'), findsOneWidget);

      await tester.tap(find.byTooltip('Schließen'));
      await settle(tester);
      expect(find.byType(ThenAndNowPage), findsNothing);
      expect(find.byType(FactPage), findsOneWidget);
    },
  );

  testWithPictures('H2: Schalter aus heißt kein Knopf und keine Frage', (
    tester,
  ) async {
    final FakeThenAndNowRepository pictures = FakeThenAndNowRepository(
      ThenAndNow(then: thenPicture()),
    );
    await pump(tester, pictures: pictures, on: false);

    expect(find.byType(FactPage), findsOneWidget);
    expect(button, findsNothing);
    expect(pictures.asked, isEmpty);
  });

  testWithPictures(
    'H2: ohne Bild und nach einer Störung fehlt der Knopf still',
    (tester) async {
      await pump(tester, pictures: FakeThenAndNowRepository());
      expect(button, findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await pump(
        tester,
        pictures: FakeThenAndNowRepository()..failure = Exception('kein Netz'),
      );
      expect(button, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWithPictures('H2: ein nicht gesammelter Fakt hat keinen Knopf', (
    tester,
  ) async {
    await pump(
      tester,
      collected: false,
      pictures: FakeThenAndNowRepository(ThenAndNow(then: thenPicture())),
    );
    expect(button, findsNothing);
  });

  testWithPictures('H3: die Adresse führt ohne Besuch auf die Fakt-Seite', (
    tester,
  ) async {
    await pump(
      tester,
      at: direct,
      collected: false,
      pictures: FakeThenAndNowRepository(ThenAndNow(then: thenPicture())),
    );
    expect(find.byType(FactPage), findsOneWidget);
    expect(find.byType(ThenAndNowPage), findsNothing);
  });

  testWithPictures('H3: die Adresse führt ohne Bild auf die Fakt-Seite', (
    tester,
  ) async {
    await pump(tester, at: direct, pictures: FakeThenAndNowRepository());
    expect(find.byType(FactPage), findsOneWidget);
    expect(find.byType(ThenAndNowPage), findsNothing);
  });

  testWithPictures('direkt geöffnet führt Schließen auf die Fakt-Seite', (
    tester,
  ) async {
    await pump(
      tester,
      at: direct,
      pictures: FakeThenAndNowRepository(ThenAndNow(then: thenPicture())),
    );
    expect(find.byType(ThenAndNowPage), findsOneWidget);
    await tester.tap(find.byTooltip('Schließen'));
    await settle(tester);
    expect(find.byType(FactPage), findsOneWidget);
  });

  testWithPictures('H4: Schalter aus, die Adresse führt auf die Karte', (
    tester,
  ) async {
    final FakeThenAndNowRepository pictures = FakeThenAndNowRepository(
      ThenAndNow(then: thenPicture()),
    );
    await pump(tester, at: direct, on: false, pictures: pictures);
    expect(find.text('KARTE'), findsOneWidget);
    expect(pictures.asked, isEmpty);
  });

  testWithPictures(
    'H15: verschwindet das Bild, bleibt die offene Ansicht stehen',
    (tester) async {
      final FakeThenAndNowRepository pictures = FakeThenAndNowRepository(
        ThenAndNow(then: thenPicture()),
      );
      final ProviderContainer container = await pump(
        tester,
        pictures: pictures,
      );
      await tester.ensureVisible(button);
      await tester.tap(button);
      await settle(tester);

      pictures.answer = null;
      container.invalidate(thenAndNowProvider(id));
      await settle(tester);
      expect(find.text('Der Markt vor dem Umbau.'), findsOneWidget);

      await tester.tap(find.byTooltip('Schließen'));
      await settle(tester);
      expect(find.byType(FactPage), findsOneWidget);
      expect(button, findsNothing);
    },
  );

  testWithPictures('V13: ohne Freigabe zählt auch die letzte Ortung nicht', (
    tester,
  ) async {
    final StreamingFakeLocationService location =
        StreamingFakeLocationService();
    addTearDown(location.close);
    final FakeLocationPermissionService permission =
        FakeLocationPermissionService();
    final ProviderContainer container = await pump(
      tester,
      at: direct,
      location: location,
      permission: permission,
      pictures: FakeThenAndNowRepository(
        ThenAndNow(then: thenPicture(), standpoint: standpointNortheast),
      ),
    );
    location.emit(
      DevicePosition(
        latitude: 48.00036,
        longitude: 11,
        accuracyInMeters: 5,
        measuredAtUtc: DateTime.now().toUtc(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Noch 40 m'), findsOneWidget);

    permission.access = DeviceLocationAccess.denied;
    container.read(appForegroundProvider.notifier)
      ..apply(AppLifecycleState.paused)
      ..apply(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Aufgenommen mit Blick nach Nordosten'), findsOneWidget);
    expect(permission.requests, 0);
  });
}
