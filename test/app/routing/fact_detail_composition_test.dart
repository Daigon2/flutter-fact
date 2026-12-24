import 'dart:io';

import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/routing/fact_detail_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/city/application/generated/city_intros.g.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/facts/presentation/widgets/fact_story_head.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_location.dart';
import '../../support/symbols.dart';

/// Was die Akte über Sammeln und Lohn erfährt (P38).
///
/// Die Akte gehört `facts`, die Regel `discovery`; der Adapter übersetzt.
/// Geprüft wird, dass er **dieselbe** Regel wie die Karte benutzt und keinen
/// Grund verliert.
void main() {
  group('Das Stadtbild im Kopf (J172)', () {
    final AppStrings de = AppStrings.of(AppLanguage.de);
    final AppStrings en = AppStrings.of(AppLanguage.en);
    Fact of(FactCity? city) =>
        Fact(id: const FactId(1), content: const FactText(), city: city);

    test('kommt aus der App und nennt die Stadt in beiden Sprachen', () {
      const FactCity munich = FactCity('München', serverSlug: 'muenchen');
      final FactCityPicture german = factCityPictureOf(of(munich), de)!;
      expect(
        (german.image as AssetImage).assetName,
        'assets/city/muenchen_1.jpg',
      );
      expect(german.caption, 'Blick über München');
      expect(german.credit.author, 'Andrew Parlette');
      expect(german.credit.licenseName, 'CC BY 2.0');
      expect(german.credit.sourceUrl, isNotNull);
      expect(factCityPictureOf(of(munich), en)!.caption, 'View over Munich');
    });

    test('gilt für jede Stadt mit Bild, auch ohne Slug vom Server', () {
      expect(
        factCityPictureOf(of(const FactCity('Nürnberg')), en)!.caption,
        'View over Nuremberg',
      );
      for (final String slug in cityIntrosBySlug.keys) {
        for (final AppStrings strings in <AppStrings>[de, en]) {
          final FactCityPicture? picture = factCityPictureOf(
            of(FactCity('Egal', serverSlug: slug)),
            strings,
          );
          expect(picture, isNotNull, reason: slug);
          expect(picture!.credit.author, isNotEmpty, reason: slug);
          expect(picture.credit.licenseUrl, isNotNull, reason: slug);
        }
      }
    });

    test('ein Bild vom Marktplatz heißt nicht „Blick über“', () {
      const FactCity city = FactCity('Göttingen');
      expect(factCityPictureOf(of(city), de)!.caption, 'Foto aus Göttingen');
      expect(factCityPictureOf(of(city), en)!.caption, 'Photo of Göttingen');
    });

    test('ohne Stadt und in einer Stadt ohne Bild gibt es keines', () {
      expect(factCityPictureOf(of(null), de), isNull);
      expect(factCityPictureOf(of(const FactCity('Bamberg')), de), isNull);
    });

    testWidgets('aus Karte und Reisebuch ebenso wie über der Jagd', (
      tester,
    ) async {
      for (final Widget Function(BuildContext, GoRouterState) build
          in <Widget Function(BuildContext, GoRouterState)>[
            const FactRoute(factId: 1).build,
            const HuntStoryRoute(factId: 1).build,
          ]) {
        final GoRouter router = GoRouter(
          routes: <RouteBase>[
            GoRoute(
              path: '/',
              builder: (BuildContext context, GoRouterState state) =>
                  Scaffold(body: build(context, state)),
            ),
          ],
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              factByIdProvider(
                const FactId(1),
              ).overrideWith((ref) => of(const FactCity('Passau'))),
              languagePreferenceStoreProvider.overrideWithValue(
                InMemoryLanguagePreferenceStore(AppLanguage.de),
              ),
            ],
            child: MaterialApp.router(
              theme: FactTheme.light(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Blick über Passau'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        router.dispose();
      }
    });
  });

  const MapPosition fact = MapPosition(latitude: 48, longitude: 11);

  /// 0,0001 Grad nördlich sind rund 11 Meter, also im Radius von 50 m.
  const MapPosition near = MapPosition(latitude: 48.0001, longitude: 11);

  /// 0,001 Grad sind rund 111 Meter, also draußen.
  const MapPosition far = MapPosition(latitude: 48.001, longitude: 11);

  FactCollectGate gateFor({
    required MapPosition? user,
    double? accuracy = 5,
    double? speed,
  }) => factCollectGateOf(
    decideFactTap(
      user: user,
      accuracyInMeters: accuracy,
      speedInMetersPerSecond: speed,
      fact: fact,
    ),
  );

  group('Jeder Grund kommt an', () {
    test('nah, genau, langsam: sammelbar', () {
      expect(gateFor(user: near), FactCollectGate.collectable);
    });

    test('nah, aber GPS zu ungenau', () {
      expect(
        gateFor(user: near, accuracy: 40),
        FactCollectGate.gpsTooInaccurate,
      );
    });

    test('nah, aber zu schnell', () {
      expect(gateFor(user: near, speed: 3), FactCollectGate.tooFast);
    });

    test('zu weit weg', () {
      expect(gateFor(user: far), FactCollectGate.tooFar);
    });

    test('ohne Ortung', () {
      expect(gateFor(user: null, accuracy: null), FactCollectGate.noLocation);
    });

    test('nur die drei nahen Lagen zählen als vor Ort', () {
      expect(
        <FactCollectGate>[
          for (final FactCollectGate gate in FactCollectGate.values)
            if (gate.onSite) gate,
        ],
        <FactCollectGate>[
          FactCollectGate.collectable,
          FactCollectGate.gpsTooInaccurate,
          FactCollectGate.tooFast,
        ],
      );
    });
  });

  test('der Lohn im Knopf ist die zuletzt konfigurierte discover-Regel', () {
    // Dieselbe Lesart wie `collect_coin_amount_contract_test.dart`: ändert
    // eine Migration die Regel, fällt dieser Test, statt dass die Akte still
    // eine Zahl verspricht, die der Server nicht bucht (E-06).
    final List<File> migrations =
        Directory('supabase/migrations')
            .listSync()
            .whereType<File>()
            .where((File f) => f.path.endsWith('.sql'))
            .toList()
          ..sort((File a, File b) => a.path.compareTo(b.path));
    final RegExp call = RegExp(
      r'select\s+private\.configure_discovery_reward_rule\(\s*(\d+)\s*,\s*(\d+)\s*,',
    );
    int? coins;
    int? xp;
    for (final File file in migrations) {
      for (final RegExpMatch match in call.allMatches(
        file.readAsStringSync(),
      )) {
        coins = int.parse(match.group(1)!);
        xp = int.parse(match.group(2)!);
      }
    }

    expect(coins, isNotNull, reason: 'keine discover-Regel in den Migrationen');
    expect(factDetailCollectReward.coins, coins);
    expect(factDetailCollectReward.xp, xp);
  });

  testWidgets('die Route reicht Lage, Lohn und Buchung in die Akte', (
    tester,
  ) async {
    // Ende zu Ende durch `FactRoute`: dieselbe Ortung entscheidet über den
    // Knopf, der Knopf nennt die Regel des Servers, und ein Tipp landet in
    // der Sammlung. Als Gast, damit kein Server gefragt wird.
    final StreamingFakeLocationService location =
        StreamingFakeLocationService();
    addTearDown(location.close);
    final InMemoryCollectedFactsStore store = InMemoryCollectedFactsStore();
    final ProviderContainer container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        locationServiceProvider.overrideWithValue(location),
        collectedFactsStoreProvider.overrideWithValue(store),
        audioModeStoreProvider.overrideWithValue(InMemoryAudioModeStore()),
        factByIdProvider(const FactId(1)).overrideWith(
          (Ref ref) => const Fact(
            id: FactId(1),
            content: FactText(
              title: 'Die Glyptothek',
              body: 'Der erste Absatz.',
              bodyExtra: 'Der geheime zweite Absatz mit genug Text darin.',
            ),
            coordinates: FactCoordinates(latitude: 48, longitude: 11),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    final GoRouter router = GoRouter(
      initialLocation: const FactRoute(factId: 1).location,
      routes: <RouteBase>[
        GoRoute(
          path: '/map',
          builder: (BuildContext context, GoRouterState state) =>
              const SizedBox.shrink(),
          routes: <RouteBase>[
            GoRoute(
              path: 'fact/:factId',
              builder: (BuildContext context, GoRouterState state) => Scaffold(
                body: FactRoute(
                  factId: int.parse(state.pathParameters['factId']!),
                ).build(context, state),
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

    Future<void> standAt(double latitude) async {
      location.emit(
        DevicePosition(
          latitude: latitude,
          longitude: 11,
          accuracyInMeters: 5,
          measuredAtUtc: DateTime.utc(2026, 12, 16, 18),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    // Ohne Ortung: gesperrt, nur der erste Absatz.
    expect(find.byKey(FactPage.teaserNoteKey), findsOneWidget);

    // 111 m entfernt: Hinlaufen.
    await standAt(48.001);
    expect(find.text('Noch 111 m · Hinlaufen'), findsOneWidget);
    expect(find.textContaining('geheime'), findsNothing);

    // 11 m: sammelbar, mit der Regel des Servers.
    await standAt(48.0001);
    final Finder collect = findSymbolText('Fakt sammeln · +50 Coins · +10 XP');
    expect(collect, findsOneWidget);
    expect(find.byKey(FactPage.teaserNoteKey), findsNothing);

    await tester.tap(collect);
    await tester.pumpAndSettle();

    expect(store.readCollectedFacts(), const <FactId>[FactId(1)]);
    expect(find.byKey(FactPage.collectButtonKey), findsNothing);
    expect(find.byKey(FactPage.discoveredKey), findsOneWidget);
  });
}
