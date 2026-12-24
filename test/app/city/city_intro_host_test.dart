import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/city/city_intro_conditions.dart';
import 'package:fact_app/app/city/city_intro_host.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_overlay.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/onboarding/widgets/tutorial_bubble.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/city_intro_rule.dart';
import 'package:fact_app/features/city/domain/city_intro_seen_store.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_invite.dart';
import 'package:fact_app/features/city/presentation/widgets/city_intro_story.dart';
import 'package:fact_app/features/city/presentation/widgets/city_overview_sheet.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/app_fonts.dart';

const City _muenchen = City(
  id: CityId('m'),
  slug: 'muenchen',
  name: 'München',
  countryCode: 'DE',
  center: CityPoint(latitude: 48.1351, longitude: 11.582),
);
const City _wien = City(
  id: CityId('w'),
  slug: 'wien',
  name: 'Wien',
  countryCode: 'AT',
  center: CityPoint(latitude: 48.2082, longitude: 16.3738),
);
const CityIntroConditions _ready = (
  city: _muenchen,
  hasIntro: true,
  seen: false,
  newcomer: true,
  tutorialPending: false,
  mapSettled: true,
  locationCardShown: false,
);

/// Kurz vor dem Ende der Wartezeit und der Rest bis darüber.
const Duration _almost = Duration(milliseconds: 2400);
const Duration _rest = Duration(milliseconds: 150);

void main() {
  setUpAll(loadAppFonts);

  final Finder invite = find.byType(CityIntroInvite);

  group('Der Zeitpunkt', () {
    late _Cameras cameras;
    late _Conditions conditions;
    late ValueNotifier<bool> mapIsShown;
    late InMemoryCityIntroSeenStore store;

    Future<void> pumpHost(
      WidgetTester tester, {
      CityIntroConditions start = _ready,
    }) async {
      cameras = _Cameras();
      addTearDown(cameras.close);
      conditions = _Conditions(start);
      mapIsShown = ValueNotifier<bool>(true);
      addTearDown(mapIsShown.dispose);
      store = InMemoryCityIntroSeenStore();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            mapHostProvider.overrideWithValue(cameras),
            _conditionsSource.overrideWith(() => conditions),
            cityIntroConditionsProvider.overrideWith(
              (ref) => ref.watch(_conditionsSource),
            ),
            cityIntroSeenStoreProvider.overrideWithValue(store),
            allFactsProvider.overrideWith((ref) async => const <Fact>[]),
          ],
          child: MaterialApp.router(
            theme: FactTheme.light(),
            routerConfig: GoRouter(
              routes: <RouteBase>[
                GoRoute(
                  path: '/',
                  builder: (BuildContext context, GoRouterState state) =>
                      ValueListenableBuilder<bool>(
                        valueListenable: mapIsShown,
                        builder: (_, bool shown, _) => CityIntroHost(
                          mapIsShown: shown,
                          child: const Scaffold(body: Text('Karte')),
                        ),
                      ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('erst nach 2,5 Sekunden, und dann gemerkt', (tester) async {
      await pumpHost(tester);
      await tester.pump(_almost);
      expect(invite, findsNothing);
      expect(store.readSeen(), isEmpty);

      await tester.pump(_rest);
      await tester.pump();
      expect(invite, findsOneWidget);
      // Gemerkt beim Zeigen, nicht erst beim Antippen (`app.jsx:803`).
      expect(store.readSeen(), <String>{'muenchen'});
    });

    testWidgets('fällt eine Bedingung weg, beginnt die Wartezeit neu', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.pump(_almost);
      mapIsShown.value = false;
      await tester.pump();
      await tester.pump(const Duration(seconds: 20));
      expect(invite, findsNothing);

      mapIsShown.value = true;
      await tester.pump();
      await tester.pump(_almost);
      expect(invite, findsNothing);
      await tester.pump(_rest);
      await tester.pump();
      expect(invite, findsOneWidget);
    });

    testWidgets('ein Stadtwechsel während des Wartens zählt neu', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.pump(_almost);
      conditions.set((
        city: _wien,
        hasIntro: true,
        seen: false,
        newcomer: true,
        tutorialPending: false,
        mapSettled: true,
        locationCardShown: false,
      ));
      await tester.pump();
      await tester.pump(_almost);
      expect(invite, findsNothing);
      await tester.pump(_rest);
      await tester.pump();
      expect(find.text('Willkommen in Wien'), findsOneWidget);
      expect(store.readSeen(), <String>{'wien'});
    });

    testWidgets('über einer bewegten Karte wartet sie auf Ruhe', (
      tester,
    ) async {
      await pumpHost(tester);
      // Alle 100 ms eine Bewegung, vier Sekunden lang.
      for (var i = 0; i < 40; i++) {
        cameras.move(i);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(invite, findsNothing);

      await tester.pump(cityIntroCameraRetry);
      await tester.pump(cityIntroCameraRetry);
      await tester.pump();
      expect(invite, findsOneWidget);
    });

    testWidgets('nach acht Sekunden Bewegung kommt sie trotzdem', (
      tester,
    ) async {
      await pumpHost(tester);
      for (var i = 0; i < 100; i++) {
        cameras.move(i);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(invite, findsNothing, reason: 'nach 10,0 s');
      for (var i = 0; i < 8; i++) {
        cameras.move(i);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(invite, findsOneWidget, reason: 'nach 10,8 s');
    });

    testWidgets('unter der Akte verschwindet sie und kommt danach wieder', (
      tester,
    ) async {
      await pumpHost(tester);
      await tester.pump(_almost + _rest);
      await tester.pumpAndSettle();
      expect(invite, findsOneWidget);

      mapIsShown.value = false;
      await tester.pumpAndSettle();
      expect(invite, findsNothing);
      mapIsShown.value = true;
      await tester.pumpAndSettle();
      expect(invite, findsOneWidget);
    });

    testWidgets('der Bildnachweis öffnet sich, danach steht sie wieder da '
        '(P95)', (tester) async {
      await pumpHost(tester);
      await tester.pump(_almost + _rest);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Andrew Parlette · CC BY 2.0'));
      await tester.pumpAndSettle();
      expect(
        find.text('„Munich - View from Alter Peter“ von Andrew Parlette'),
        findsOneWidget,
      );

      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(find.text('Bildnachweis'), findsNothing);
      expect(invite, findsOneWidget);
    });

    testWidgets('„Nicht jetzt“ ist endgültig', (tester) async {
      await pumpHost(tester);
      await tester.pump(_almost + _rest);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nicht jetzt'));
      await tester.pump(const Duration(seconds: 20));
      await tester.pumpAndSettle();
      expect(invite, findsNothing);
      expect(find.byType(CityIntroStory), findsNothing);
    });

    testWidgets('„Ansehen“ öffnet das Intro an ihrer Stelle', (tester) async {
      await pumpHost(tester);
      await tester.pump(_almost + _rest);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ansehen'));
      await tester.pumpAndSettle();
      expect(find.byType(CityIntroStory), findsOneWidget);
      expect(invite, findsNothing);

      await tester.tap(find.byKey(CityIntroStory.closeKey));
      await tester.pumpAndSettle();
      expect(invite, findsNothing);
      expect(find.text('Karte'), findsOneWidget);
    });

    testWidgets('meldet sich ein Konto mit Fortschritt an, geht sie weg', (
      tester,
    ) async {
      // `app.jsx:928-933`.
      await pumpHost(tester);
      await tester.pump(_almost + _rest);
      await tester.pumpAndSettle();
      conditions.set((
        city: _muenchen,
        hasIntro: true,
        seen: true,
        newcomer: false,
        tutorialPending: false,
        mapSettled: true,
        locationCardShown: false,
      ));
      await tester.pumpAndSettle();
      expect(invite, findsNothing);
    });
  });

  group('In der echten App', () {
    final DateTime launch = DateTime.utc(2026, 12, 16, 9);
    late _Position position;
    late _Phase phase;

    /// 100 m nördlich von dort, wo der Nutzer steht.
    final Fact near = Fact(
      id: const FactId(7),
      content: const FactText(title: 'Alter Peter', category: 'Historisch'),
      isApproved: true,
      city: const FactCity('München', id: CityId('m')),
      coordinates: const FactCoordinates(latitude: 48.1360, longitude: 11.582),
    );

    Future<ProviderContainer> pumpApp(
      WidgetTester tester, {
      TutorialStore? tour,
      CityIntroSeenStore? seen,
      CityPoint? at = const CityPoint(latitude: 48.1351, longitude: 11.582),
      CityPoint? mapCenter,
      List<FactId> collected = const <FactId>[],
      String? account,
      LocationPhase location = LocationPhase.active,
      AppLanguage language = AppLanguage.de,
    }) async {
      tester.view
        ..physicalSize = const Size(390, 844) * 3
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      position = _Position(at);
      phase = _Phase(location);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            languagePreferenceStoreProvider.overrideWithValue(
              InMemoryLanguagePreferenceStore(language),
            ),
            firstLaunchStoreProvider.overrideWithValue(
              InMemoryFirstLaunchStore(hasLaunched: true),
            ),
            tutorialStoreProvider.overrideWithValue(
              tour ??
                  InMemoryTutorialStore(
                    hasSeenTutorial: true,
                    firstLaunchAt: launch,
                  ),
            ),
            tutorialClockProvider.overrideWithValue(() => launch),
            cityIntroSeenStoreProvider.overrideWithValue(
              seen ?? InMemoryCityIntroSeenStore(),
            ),
            citiesProvider.overrideWith(
              (ref) async => const <City>[_muenchen, _wien],
            ),
            allFactsProvider.overrideWith((ref) async => <Fact>[near]),
            collectedFactsStoreProvider.overrideWithValue(
              InMemoryCollectedFactsStore(collected),
            ),
            collectedFactsAccountProvider.overrideWithValue(account),
            _positionSource.overrideWith(() => position),
            cityPositionProvider.overrideWith(
              (ref) => ref.watch(_positionSource),
            ),
            if (mapCenter != null)
              cityMapCenterProvider.overrideWith(() => _Center(mapCenter)),
            locationAccessProvider.overrideWith(() => phase),
          ],
          child: const FactApp(),
        ),
      );
      await tester.pumpAndSettle();
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(FactApp)),
      );
      container.read(mapSettledProvider.notifier).markSettled();
      await tester.pumpAndSettle();
      return container;
    }

    Future<void> wait(WidgetTester tester) async {
      await tester.pump(_almost + _rest);
      await tester.pumpAndSettle();
    }

    testWidgets('ein Neuling in München wird eingeladen', (tester) async {
      await pumpApp(tester);
      expect(invite, findsNothing);
      await wait(tester);
      expect(find.text('Willkommen in München'), findsOneWidget);
      expect(find.text('1 GESCHICHTE HIER'), findsOneWidget);
    });

    testWidgets('erst das Tutorial, dann die Einladung', (tester) async {
      await pumpApp(tester, tour: InMemoryTutorialStore(firstLaunchAt: launch));
      expect(find.byType(TutorialOverlay), findsOneWidget);
      await wait(tester);
      await wait(tester);
      expect(invite, findsNothing);

      await tester.tap(find.byKey(TutorialBubble.skipKey));
      await tester.pumpAndSettle();
      expect(invite, findsNothing, reason: 'die Wartezeit beginnt erst jetzt');
      await wait(tester);
      expect(invite, findsOneWidget);
      expect(find.byType(TutorialOverlay), findsNothing);
    });

    testWidgets('erst die Standort-Erklärkarte', (tester) async {
      await pumpApp(tester, location: LocationPhase.primeCard);
      await wait(tester);
      expect(invite, findsNothing);

      phase.set(LocationPhase.active);
      await tester.pumpAndSettle();
      await wait(tester);
      expect(invite, findsOneWidget);
    });

    testWidgets('nicht für Bestandsgeräte, gesehene Städte oder draußen', (
      tester,
    ) async {
      await pumpApp(tester, tour: InMemoryTutorialStore(hasSeenTutorial: true));
      await wait(tester);
      expect(invite, findsNothing, reason: 'Bestandsgerät');

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpApp(
        tester,
        seen: InMemoryCityIntroSeenStore(<String>{'muenchen'}),
      );
      await wait(tester);
      expect(invite, findsNothing, reason: 'gesehen');

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpApp(
        tester,
        at: const CityPoint(latitude: 64.15, longitude: -21.94),
      );
      await wait(tester);
      expect(invite, findsNothing, reason: 'außerhalb');
    });

    testWidgets('eingeladen wird, wo man steht, nicht wohin die Karte zeigt', (
      tester,
    ) async {
      // Die Karte in Wien, der Nutzer in München (`app.jsx:777-789`).
      await pumpApp(tester, mapCenter: _wien.center);
      await wait(tester);
      expect(find.text('Willkommen in München'), findsOneWidget);

      // Die Karte in München, der Nutzer ohne Ortung.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpApp(tester, at: null, mapCenter: _muenchen.center);
      await wait(tester);
      expect(invite, findsNothing);
    });

    testWidgets('ein Gast mit Fund wird weiter eingeladen, ein Konto nicht', (
      tester,
    ) async {
      await pumpApp(tester, collected: const <FactId>[FactId(1)]);
      await wait(tester);
      expect(invite, findsOneWidget, reason: 'Gast');

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpApp(
        tester,
        collected: const <FactId>[FactId(1)],
        account: 'konto',
      );
      await wait(tester);
      expect(invite, findsNothing, reason: 'Konto');
    });

    testWidgets('ein Fund beendet den Neuling nur mit Konto, dauerhaft', (
      tester,
    ) async {
      for (final String? account in <String?>[null, 'konto']) {
        await tester.pumpWidget(const SizedBox.shrink());
        final InMemoryTutorialStore tour = InMemoryTutorialStore(
          hasSeenTutorial: true,
          firstLaunchAt: launch,
        );
        final ProviderContainer container = await pumpApp(
          tester,
          tour: tour,
          account: account,
        );
        await container
            .read(collectedFactsProvider.notifier)
            .collect(const FactId(1));
        await tester.pumpAndSettle();
        expect(
          tour.firstLaunchAt(),
          account == null ? launch : isNull,
          reason: '$account',
        );
      }
    });

    testWidgets('nicht über der Akte und nicht über einem anderen Reiter', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(tester);
      container.read(appRouterProvider).go(const FactRoute(factId: 7).location);
      await tester.pumpAndSettle();
      await wait(tester);
      expect(invite, findsNothing);

      container.read(appRouterProvider).go(const ProfileRoute().location);
      await tester.pumpAndSettle();
      await wait(tester);
      expect(invite, findsNothing);

      container.read(appRouterProvider).go(const MapRoute().location);
      await tester.pumpAndSettle();
      await wait(tester);
      expect(invite, findsOneWidget);

      // Und eine stehende Einladung weicht der Akte.
      container.read(appRouterProvider).go(const FactRoute(factId: 7).location);
      await tester.pumpAndSettle();
      expect(invite, findsNothing);
      container.read(appRouterProvider).go(const MapRoute().location);
      await tester.pumpAndSettle();
      expect(invite, findsOneWidget);
    });

    testWidgets('nicht, solange das Städte-Blatt offen ist', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byType(MapCityPill));
      await tester.pumpAndSettle();
      expect(find.byType(CityOverviewSheet), findsOneWidget);
      await wait(tester);
      expect(invite, findsNothing);

      await tester.tap(
        // Die Fläche hinter dem Blatt heißt auch so (E-621).
        find.descendant(
          of: find.byType(CityOverviewSheet),
          matching: find.bySemanticsLabel('Schließen'),
        ),
      );
      await tester.pumpAndSettle();
      await wait(tester);
      expect(invite, findsOneWidget);
    });

    testWidgets('vom Intro zum nächsten Fakt', (tester) async {
      final ProviderContainer container = await pumpApp(tester);
      await wait(tester);
      await tester.tap(find.text('Ansehen'));
      await tester.pumpAndSettle();
      final Rect sheet = tester.getRect(find.byKey(CityIntroStory.sheetKey));
      for (var i = 0; i < 4; i++) {
        await tester.tapAt(Offset(sheet.right - 60, sheet.top + 150));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.textContaining('Zum nächsten Fakt · 100 m'));
      await tester.pumpAndSettle();

      expect(find.byType(CityIntroStory), findsNothing);
      final MapFlightRequest? flight = container.read(mapFlightRequestProvider);
      expect(flight, isA<MapFlightToFact>());
      expect((flight! as MapFlightToFact).factId, '7');
    });

    testWidgets('ein Tipp im Städte-Blatt fliegt zum Mittelpunkt', (
      tester,
    ) async {
      final ProviderContainer container = await pumpApp(
        tester,
        tour: InMemoryTutorialStore(hasSeenTutorial: true),
      );
      await tester.tap(find.byType(MapCityPill));
      await tester.pumpAndSettle();
      expect(find.text('FACT gibt es in 1 Stadt'), findsOneWidget);
      expect(find.text('Du bist hier'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(CityOverviewSheet),
          matching: find.text('München'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CityOverviewSheet), findsNothing);
      expect(
        container.read(mapFlightRequestProvider)?.position,
        const MapPosition(latitude: 48.1351, longitude: 11.582),
      );
    });
  });
}

final NotifierProvider<_Conditions, CityIntroConditions> _conditionsSource =
    NotifierProvider<_Conditions, CityIntroConditions>(
      () => _Conditions(_ready),
    );

class _Conditions extends Notifier<CityIntroConditions> {
  _Conditions(this._start);

  final CityIntroConditions _start;

  @override
  CityIntroConditions build() => _start;

  void set(CityIntroConditions next) => state = next;
}

final NotifierProvider<_Position, CityPoint?> _positionSource =
    NotifierProvider<_Position, CityPoint?>(() => _Position(null));

class _Position extends Notifier<CityPoint?> {
  _Position(this._start);

  final CityPoint? _start;

  @override
  CityPoint? build() => _start;
}

class _Center extends CityMapCenterNotifier {
  _Center(this._start);

  final CityPoint _start;

  @override
  CityPoint? build() => _start;
}

class _Phase extends LocationAccessNotifier {
  _Phase(this._start);

  final LocationPhase _start;

  @override
  LocationPhase build() => _start;

  void set(LocationPhase next) => state = next;
}

/// Nur der Kamerastrom; alles andere ruft dieser Test nicht.
class _Cameras implements MapHost {
  final StreamController<MapCameraView> _changes =
      StreamController<MapCameraView>.broadcast(sync: true);

  @override
  Stream<MapCameraView> get cameraChanges => _changes.stream;

  void move(int step) => _changes.add(
    MapCameraView(
      center: MapPosition(latitude: 48 + step / 1000, longitude: 11),
      zoom: 14,
      bearing: 0,
      pitch: 0,
    ),
  );

  Future<void> close() => _changes.close();

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('$invocation');
}
