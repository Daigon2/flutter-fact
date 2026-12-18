import 'dart:async';
import 'dart:io';

import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/routing/fact_detail_composition.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/discovery/presentation/fact_collect_decision.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/fact_collect_gate.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/settings/application/audio_mode_providers.dart';
import 'package:fact_app/features/settings/domain/audio_mode_store.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Was die Akte über Sammeln und Lohn erfährt (P38).
///
/// Die Akte gehört `facts`, die Regel `discovery`; der Adapter übersetzt.
/// Geprüft wird, dass er **dieselbe** Regel wie die Karte benutzt und keinen
/// Grund verliert.
void main() {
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
    final _FakeLocationService location = _FakeLocationService();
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
    final Finder collect = find.text('✓ Fakt sammeln · +50 Coins · +10 XP');
    expect(collect, findsOneWidget);
    expect(find.byKey(FactPage.teaserNoteKey), findsNothing);

    await tester.tap(collect);
    await tester.pumpAndSettle();

    expect(store.readCollectedFacts(), const <FactId>[FactId(1)]);
    expect(find.byKey(FactPage.collectButtonKey), findsNothing);
    expect(find.byKey(FactPage.discoveredKey), findsOneWidget);
  });
}

/// Ein Ortungsdienst, der genau die Ortungen liefert, die [emit] übergibt.
/// Dasselbe Muster wie in `app_routes_test.dart`.
class _FakeLocationService implements LocationService {
  final StreamController<DevicePosition> _controller =
      StreamController<DevicePosition>.broadcast();

  void emit(DevicePosition position) => _controller.add(position);

  Future<void> close() => _controller.close();

  @override
  Stream<DevicePosition> positionUpdates() => _controller.stream;
}
