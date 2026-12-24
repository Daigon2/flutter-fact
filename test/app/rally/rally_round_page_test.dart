/// Die Runde mit den echten Bausteinen der App: Eingabe, Sammeln, Ortung
/// (T75, T76, T77 des Plans).
library;

import 'dart:async';

import 'package:fact_app/app/rally/rally_composition.dart';
import 'package:fact_app/app/rally/rally_round_page.dart';
import 'package:fact_app/app/rally/rally_station_fact.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/failures/fact_failure.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/puzzles/presentation/widgets/puzzle_answer_input.dart';
import 'package:fact_app/features/rally/application/round_actions.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/services/links/link_opener.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/rally/support/in_memory_rally_world.dart';
import '../../features/rally/support/rally_game.dart';
import '../../features/rally/support/rally_phone.dart';
import '../../features/rally/support/rally_world.dart';
import '../../support/accessibility.dart';
import '../../support/app_fonts.dart';
import '../../support/symbols.dart';
import 'rally_app.dart';

final AppStrings _de = AppStrings.of(AppLanguage.de);

void main() {
  setUpAll(loadAppFonts);

  late RallyGame game;
  late _Facts facts;
  late RallyCollection collection;
  late _Links links;
  late RallyProgress progress;
  late List<int> opened;
  late AppPhone phone;

  setUp(() {
    game = RallyGame(InMemoryRallyWorld());
    facts = _Facts();
    collection = RallyCollection();
    links = _Links();
    progress = RallyProgress();
    opened = <int>[];
  });

  /// Zeigt die Seite. Das Handy steht [meters] nördlich vom Startpunkt, die
  /// erste Station liegt bei 150 m. Ohne [meters] ist der Standort [access].
  Future<void> show(
    WidgetTester tester,
    RallyPlayer player, {
    double? meters,
    LocationPhase access = LocationPhase.active,
    bool isGuest = false,
  }) async {
    holdPlatformViews(tester);
    tester.view
      ..physicalSize = const Size(390, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    phone = AppPhone(
      player,
      more: [
        factRepositoryProvider.overrideWithValue(facts),
        collectionRepositoryProvider.overrideWithValue(collection),
        collectionSignedInProvider.overrideWithValue(!isGuest),
        progressionAccountProvider.overrideWithValue(isGuest ? null : 'anna'),
        linkOpenerProvider.overrideWithValue(links),
        progressRepositoryProvider.overrideWithValue(progress),
        locationAccessProvider.overrideWith(() => _Access(access)),
        userLocationProvider.overrideWith(() => _Location(meters)),
      ],
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => RallyRoundPage(
            onClose: () {},
            onOpenFact: opened.add,
            waitingRoom: (_) => const SizedBox(),
            onCreateAccount: () {},
            onPickTeam: (_) {},
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: phone.container,
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    phone.kill();
    await tester.pump(const Duration(seconds: 11));
  }

  OutlinedButton collectButton(WidgetTester tester) =>
      tester.widget(find.byKey(RallyStationFact.collectKey));

  testWidgets('nah genug: nach der Antwort ist der Fakt gesammelt, erst dann '
      'steht seine Überschrift da', (tester) async {
    final List<RallyPlayer> all = await game.running(1);
    await show(tester, all.first, meters: 150);
    expect(find.text('Was steht hier? (1)'), findsOneWidget);
    expect(find.text('Der Drache am Turm'), findsNothing);

    await tester.enterText(find.byKey(PuzzleAnswerInput.fieldKey), 'Drachen1');
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(RoundPageKeys.send));

    expect(find.text('Der Drache am Turm'), findsOneWidget);
    expect(collection.factIds, <int>[1]);
    expect(find.textContaining('Schon in deinem Reisebuch'), findsOneWidget);
    await tap(tester, find.byKey(RallyStationFact.readKey));
    expect(opened, <int>[1]);
    await close(tester);
  });

  testWidgets('T75: 70 m weg geht der Knopf nicht und sagt, warum', (
    tester,
  ) async {
    final List<RallyPlayer> all = await game.running(1);
    await show(tester, all.first, meters: 80);
    await all.first.arrive(1, reported: true);
    await all.first.answer(1);
    await tester.pumpAndSettle();

    expect(find.text(_de.text('tour.hint.walkCloser')), findsOneWidget);
    expect(collectButton(tester).onPressed, isNull);
    expect(collection.factIds, isEmpty);

    // Näher heran geht er auf, ohne dass man die Seite verlässt.
    (phone.container.read(userLocationProvider.notifier) as _Location).goTo(
      130,
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(RallyStationFact.collectKey));
    expect(collection.factIds, <int>[1]);
    await close(tester);
  });

  testWidgets('ohne Standort: der Satz mit der Nadel, der Knopf ruht', (
    tester,
  ) async {
    final List<RallyPlayer> all = await game.running(1);
    await show(tester, all.first);
    await all.first.arrive(1, reported: true);
    await all.first.answer(1);
    await tester.pumpAndSettle();

    expect(findSymbolText(_de.text('fact.gpsRequired')), findsOneWidget);
    expect(collectButton(tester).onPressed, isNull);
    await close(tester);
  });

  group('T76', () {
    Future<void> result(
      WidgetTester tester, {
      bool isGuest = false,
      bool isCollected = false,
    }) async {
      final List<RallyPlayer> all = await game.running(1);
      await show(tester, all.first, meters: 80, isGuest: isGuest);
      if (isCollected) {
        await phone.container
            .read(collectedFactsProvider.notifier)
            .collect(const FactId(1));
      }
      await all.first.arrive(1, reported: true);
      await all.first.answer(1);
      await tester.pumpAndSettle();
    }

    testWidgets('schon gesammelt: kein Knopf, Lesen geht', (tester) async {
      await result(tester, isCollected: true);

      expect(find.textContaining('Schon in deinem Reisebuch'), findsOneWidget);
      expect(find.byKey(RallyStationFact.collectKey), findsNothing);
      expect(find.byKey(RallyStationFact.readKey), findsOneWidget);
      await close(tester);
    });

    testWidgets('neu: Überschrift und Knopf', (tester) async {
      await result(tester);

      expect(find.text('Der Drache am Turm'), findsOneWidget);
      expect(find.byKey(RallyStationFact.collectKey), findsOneWidget);
      await close(tester);
    });

    testWidgets('archiviert: gesagt, ohne Knopf und ohne Lesen', (
      tester,
    ) async {
      facts.byId.clear();
      await result(tester);

      expect(find.text(_de.text('rally.fact.archived')), findsOneWidget);
      expect(find.byKey(RallyStationFact.collectKey), findsNothing);
      expect(find.byKey(RallyStationFact.readKey), findsNothing);
      await close(tester);
    });

    testWidgets('Gast: kein Sammeln, ein Satz zum Konto', (tester) async {
      await result(tester, isGuest: true);

      expect(find.text(_de.text('rally.fact.guest')), findsOneWidget);
      expect(find.byKey(RallyStationFact.collectKey), findsNothing);
      expect(find.byKey(RallyStationFact.readKey), findsOneWidget);
      await close(tester);
    });

    testWidgets('ohne Netz: der Fakt kommt später, archiviert steht da nicht', (
      tester,
    ) async {
      facts.isOnline = false;
      await result(tester);

      expect(find.text(_de.text('rally.fact.offline')), findsOneWidget);
      expect(find.text(_de.text('rally.fact.archived')), findsNothing);
      await close(tester);
    });
  });

  testWidgets('eine Auswahl geht als Kennung hinaus', (tester) async {
    final List<RallyPlayer> all = await game.running(
      1,
      kind: StationKind.choice,
    );
    await show(tester, all.first, meters: 150);

    await tap(tester, find.text('ein Baum'));
    await tap(tester, find.byKey(RoundPageKeys.send));

    final RoundStation station = phone.round.snapshot!.stations.first;
    expect(station.answers.single.value, 'b');
    expect(station.state, StationState.right);
    await close(tester);
  });

  testWidgets('die Karten-App bekommt einen Fußweg zur Station', (
    tester,
  ) async {
    final List<RallyPlayer> all = await game.running(1);
    await show(tester, all.first, meters: 0);

    await tap(tester, find.byKey(RoundPageKeys.maps));

    final Uri address = links.opened.single;
    expect(address.scheme, 'https');
    expect(address.queryParameters['travelmode'], 'walking');
    expect(
      address.queryParameters['destination'],
      '${phone.round.snapshot!.stations.first.point.latitude},'
      '${phone.round.snapshot!.stations.first.point.longitude}',
    );
    await close(tester);
  });

  testWidgets('lässt sich keine Karten-App öffnen, sagt die Seite es', (
    tester,
  ) async {
    links.works = false;
    final List<RallyPlayer> all = await game.running(1);
    await show(tester, all.first, meters: 0);

    await tap(tester, find.byKey(RoundPageKeys.maps));

    expect(find.text(_de.text('rally.way.mapsFailed')), findsOneWidget);
    await close(tester);
  });

  testWidgets('kommt der Bonus an, liest die App das Guthaben neu, auch wenn '
      'niemand die Runde offen hat (E-631)', (tester) async {
    final List<RallyPlayer> all = await game.running(2);
    await all.last.playAll();
    all.first.fake.isOnline = false;
    await show(tester, all.first);
    phone.container
      ..listen(progressProvider('anna'), (_, _) {})
      ..listen<void>(rallyRewardProvider, (_, _) {});
    await tester.pumpAndSettle();
    expect(progress.reads, 1);

    // „Schließen“ holt die Coins ab, da ist die Seite schon weg.
    await tester.pumpWidget(const SizedBox());
    all.first.fake.isOnline = true;
    await tester.pump(const Duration(seconds: 15));
    expect(phone.round.snapshot!.reward, isA<RewardWaiting>());
    await phone.container.read(roundActionsProvider.notifier).closeResult();
    await tester.pump(const Duration(milliseconds: 1));

    expect(progress.reads, 2);
    await close(tester);
  });

  testWidgets('E-631: der Fund an der Station kommt an, auch wenn man die '
      'Runde vorher verlässt', (tester) async {
    final List<RallyPlayer> all = await game.running(1);
    await show(tester, all.first, meters: 150);
    final ProviderSubscription<ProgressSnapshot?> shown = phone.container
        .listen(knownProgressProvider, (_, _) {});
    final Completer<void> server = collection.hold = Completer<void>();
    await tester.enterText(find.byKey(PuzzleAnswerInput.fieldKey), 'Drachen1');
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(RoundPageKeys.send));
    expect(collection.factIds, <int>[1]);
    expect(shown.read()!.coinBalance, 50);

    await tester.pumpWidget(const SizedBox());
    server.complete();
    await tester.pump(const Duration(milliseconds: 1));

    expect(shown.read()!.coinBalance, 100);
    await close(tester);
  });

  group('Standort', () {
    testWidgets('noch nie gefragt: erst der Grund, dann das System', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      await show(tester, all.first, access: LocationPhase.primeCard);
      final _Access access =
          phone.container.read(locationAccessProvider.notifier) as _Access;
      expect(access.asked, 0);
      expect(find.text(_de.text('rally.way.locationAsk')), findsOneWidget);

      await tap(tester, find.text(_de.text('map.locPrime.allow')));

      expect(access.asked, 1);
      await close(tester);
    });

    testWidgets('„Später“ auf der Karte sperrt die Runde nicht aus', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      await show(tester, all.first, access: LocationPhase.later);

      await tap(tester, find.text(_de.text('map.locPrime.allow')));

      final _Access access =
          phone.container.read(locationAccessProvider.notifier) as _Access;
      expect(access.asked, 1);
      await close(tester);
    });

    testWidgets('abgelehnt: zu den Einstellungen, der Ausweg bleibt', (
      tester,
    ) async {
      final List<RallyPlayer> all = await game.running(1);
      await show(tester, all.first, access: LocationPhase.denied, meters: 150);

      // Die letzte Ortung von vorhin zählt nicht mehr.
      expect(find.text('Was steht hier? (1)'), findsNothing);
      expect(find.byKey(RoundPageKeys.cannotReach), findsOneWidget);
      await tap(tester, find.text(_de.text('rally.way.openSettings')));

      final _Access access =
          phone.container.read(locationAccessProvider.notifier) as _Access;
      expect(access.settings, 1);
      await close(tester);
    });
  });
}

const Fact _fact = Fact(
  id: FactId(1),
  content: FactText(title: 'Der Drache am Turm'),
);

class _Facts implements FactRepository {
  final Map<int, Fact> byId = <int, Fact>{1: _fact};
  bool isOnline = true;

  FactBatch _batch(Iterable<Fact> facts) =>
      FactBatch(facts: facts.toList(), report: FactBatch.empty.report);

  void _check() {
    if (!isOnline) {
      throw const FactBackendUnreachable(code: 'offline');
    }
  }

  @override
  Future<FactBatch> fetchFactById(FactId id) async {
    _check();
    return _batch(<Fact>[?byId[id.value]]);
  }

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async {
    _check();
    return _batch(byId.values);
  }

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      const Stream<FactBatch>.empty();
}

class _Links implements LinkOpener {
  final List<Uri> opened = <Uri>[];
  bool works = true;

  @override
  Future<bool> open(Uri address) async {
    opened.add(address);
    return works;
  }
}

class _Access extends LocationAccessNotifier {
  _Access(this.phase);

  final LocationPhase phase;
  int asked = 0;
  int settings = 0;

  @override
  LocationPhase build() => phase;

  @override
  Future<void> allow() async {
    if (state == LocationPhase.primeCard) {
      asked++;
      state = LocationPhase.active;
    }
  }

  @override
  Future<void> openSettings() async => settings++;
}

class _Location extends UserLocationNotifier {
  _Location(this.meters);

  final double? meters;

  @override
  UserLocationState build() {
    final double? meters = this.meters;
    return meters == null ? const UserLocationState() : _at(meters);
  }

  void goTo(double meters) => state = _at(meters);

  UserLocationState _at(double meters) => UserLocationState(
    fix: DevicePosition(
      latitude: testStart.latitude + meters / 111194.93,
      longitude: testStart.longitude,
      accuracyInMeters: 5,
      measuredAtUtc: DateTime.now().toUtc(),
    ),
  );
}
