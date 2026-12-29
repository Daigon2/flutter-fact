import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/discover_home/application/discover_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/discover_detail.dart';
import 'package:fact_app/features/discover_home/domain/discover_repository.dart';
import 'package:fact_app/features/discovery/presentation/fact_balloon_overlay.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_opened_stops.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_goal.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/tour_underway.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../features/tours/tour_fixtures.dart';
import 'tour_map_harness.dart';

/// Eine fertige Tour auf der echten Karte (P170).
void main() {
  Fact story(int id, double north) => factAt(id, north: north).copyWith(
    content: FactText(title: 'Geheimer Titel $id', hook: 'Anreißer $id'),
    translations: <String, FactText>{
      'en': FactText(title: 'Secret title $id', hook: 'Teaser $id'),
    },
  );

  final List<Fact> stories = <Fact>[
    story(1, 300),
    story(2, 600),
    story(3, 900),
  ];
  final MapPosition goalAt = tourStopPosition(factAt(9, north: 1200));

  late TourMapHarness h;
  setUp(() {
    h = TourMapHarness()..facts = stories;
  });

  Future<void> start(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
  }) async {
    await h.pump(tester, language: language, size: size);
    h.tour.startCurated(
      curatedId: 'old-town',
      start: center,
      goal: TourGoal(
        latitude: goalAt.latitude,
        longitude: goalAt.longitude,
        name: 'Friedensengel',
      ),
      factIds: <int>[1, 2, 3],
      minutes: 60,
      meters: 2400,
    );
    await tester.pump();
    await tester.pump();
  }

  TourRun run() => (h.container.read(activeTourProvider)! as TourRunning).run;

  Finder anySecret() => find.textContaining(
    RegExp('Geheimer Titel|Anreißer|Secret title|Teaser '),
    findRichText: true,
  );

  /// Kein Titel und kein Anreißer, weder sichtbar noch vorgelesen.
  void expectNothingToldAway(WidgetTester tester) {
    expect(anySecret(), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('Geheimer Titel|Anreißer|Secret|Teaser ')),
      findsNothing,
    );
  }

  testWidgets('der nächste Halt ist zu: Kategorie, Satz, „Trotzdem lesen“', (
    tester,
  ) async {
    await start(tester);

    expect(find.text('Stopp 1 von 3'), findsOneWidget);
    expect(find.text('Öffnet sich, wenn du da bist'), findsOneWidget);
    expect(find.text('Trotzdem lesen'), findsOneWidget);
    expect(find.text('Tour beenden'), findsOneWidget);
    expectNothingToldAway(tester);
  });

  testWidgets('„Trotzdem lesen“ öffnet, sammelt nicht, rückt nicht vor', (
    tester,
  ) async {
    await start(tester);

    await tester.tap(find.byKey(TourUnderway.readKey));
    await tester.pump();
    await tester.pump();

    expect(h.opened, <int>[1]);
    expect(h.container.read(collectedFactsProvider), isEmpty);
    expect(run().nextStopIndex, 0);
    expect(run().reachedCount, 0);
    expect(find.text('Trotzdem lesen'), findsNothing);
    expect(find.textContaining('Anreißer 1'), findsOneWidget);
  });

  testWidgets('die Vorschau am Ballon verrät nichts und liest auf Wunsch', (
    tester,
  ) async {
    await start(tester);

    await h.tapBalloon(tester, stories[1]);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(FactTeaserCard), findsOneWidget);
    expect(find.text('Öffnet sich, wenn du da bist'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Stopp 2. Öffnet sich, wenn du da bist')),
      findsWidgets,
    );
    expectNothingToldAway(tester);

    await tester.tap(find.byKey(FactTeaserCard.readKey));
    await tester.pump();

    expect(h.opened, <int>[2]);
    expect(h.container.read(collectedFactsProvider), isEmpty);
    expect(
      h.container.read(tourOpenedStopsProvider).chosen.map((s) => s.$2),
      <int>[2],
    );
  });

  testWidgets('der nahe Ballon sagt Nummer und dass er sich vor Ort öffnet', (
    tester,
  ) async {
    await start(tester);

    // 100 Meter vor dem ersten Halt: nah, aber nicht da.
    await h.walkTo(tester, 200);
    await tester.pump(const Duration(seconds: 1));

    // Die Kartenfläche des Tests projiziert nichts, darum die Sätze selbst.
    final Map<String, String> labels = tester
        .widget<FactBalloonOverlay>(find.byType(FactBalloonOverlay))
        .labels;
    expect(labels['1'], contains('Stopp 1. Öffnet sich, wenn du da bist'));
    expect(labels.values.join(), isNot(contains('Anreißer')));
  });

  testWidgets('die Liste nennt Nummer und Kategorie, keinen Anreißer', (
    tester,
  ) async {
    await start(tester);

    await tester.tap(find.byTooltip('Alle Stopps'));
    await tester.pump();

    expect(
      find.bySemanticsLabel(RegExp(r'Stopp 2: .*Öffnet sich, wenn du da bist')),
      findsOneWidget,
    );
    expect(find.text('Tour beenden'), findsOneWidget);
    expectNothingToldAway(tester);
  });

  testWidgets('„Tour beenden“ fragt vorher nach', (tester) async {
    await start(tester);

    await tester.tap(find.text('Tour beenden'));
    await tester.pump();

    expect(find.text('Tour beenden?'), findsOneWidget);
    expect(find.text('Rundgang beenden?'), findsNothing);
    expect(h.container.read(activeTourProvider), isNotNull);
  });

  testWidgets('nach dem letzten Halt „Zum Ziel“, dort angekommen', (
    tester,
  ) async {
    await h.pump(tester);
    for (final Fact fact in stories) {
      await h.container.read(collectedFactsProvider.notifier).collect(fact.id);
    }
    h.tour.startCurated(
      curatedId: 'old-town',
      start: center,
      goal: TourGoal(
        latitude: goalAt.latitude,
        longitude: goalAt.longitude,
        name: 'Friedensengel',
      ),
      factIds: <int>[1, 2, 3],
      minutes: 60,
      meters: 2400,
    );
    await tester.pump();
    for (final double north in <double>[300, 600, 900]) {
      h.now = h.now.add(const Duration(minutes: 5));
      await h.walkTo(tester, north);
    }

    expect(find.text('Zum Ziel'), findsOneWidget);
    expect(find.text('Friedensengel'), findsOneWidget);
    expect(find.text('Zum Startpunkt'), findsNothing);

    h.now = h.now.add(const Duration(minutes: 5));
    await h.walkTo(tester, 1200);

    expect(find.text('Du bist am Ziel.'), findsOneWidget);
  });

  testWidgets('die Zeile zum Halt steht da, sobald man dort ist', (
    tester,
  ) async {
    h.more = <Override>[
      discoverRepositoryProvider.overrideWithValue(const _WalkRepository()),
    ];
    await start(tester);
    expect(find.text('Schau nach oben.'), findsNothing);

    await h.walkTo(tester, 300);
    // Die Zeile kommt mit der Tour, die erst geladen wird.
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Schau nach oben.'), findsOneWidget);
  });

  testWidgets('ohne Standort: lesen und auslassen geht', (tester) async {
    await start(tester);

    await tester.tap(find.byKey(TourUnderway.skipKey));
    await tester.pump();

    expect(run().nextStopIndex, 1);
    expect(find.byKey(TourUnderway.readKey), findsOneWidget);
  });

  testWidgets('gibt es keine Geschichte mehr, bleibt nur das Beenden', (
    tester,
  ) async {
    await h.pump(tester);
    h.tour.startCurated(
      curatedId: 'old-town',
      start: center,
      goal: TourGoal(
        latitude: goalAt.latitude,
        longitude: goalAt.longitude,
        name: 'Friedensengel',
      ),
      factIds: <int>[97, 98, 99],
      minutes: 60,
      meters: 2400,
    );
    await tester.pump();

    expect(find.text('Neu planen'), findsNothing);
    await tester.tap(find.text('Tour beenden'));
    await tester.pump();
    expect(h.container.read(activeTourProvider), isNull);
  });

  test('das Ziel hat eine eigene Fahne, außer es ist der Start', () {
    List<String> idsOf(TourGoal? goal) => <String>[
      for (final TourMapPoint point in tourRunPoints(
        TourRun.start(
          start: center,
          goal: goal,
          curatedId: goal == null ? null : 'old-town',
          plannedMinutes: 60,
          plannedMeters: 2400,
          factIds: <int>[1, 2, 3],
          at: DateTime.utc(2026, 12, 29),
        ),
        const <int, Fact>{},
      ))
        point.id,
    ];

    expect(idsOf(null), <String>['start']);
    expect(
      idsOf(
        TourGoal(
          latitude: goalAt.latitude,
          longitude: goalAt.longitude,
          name: 'Friedensengel',
        ),
      ),
      <String>['start', 'goal'],
    );
    expect(
      idsOf(
        TourGoal(
          latitude: center.latitude,
          longitude: center.longitude,
          name: 'Marienplatz',
        ),
      ),
      <String>['start'],
    );
  });

  testWidgets('der Weg endet am Ziel', (tester) async {
    await start(tester);
    await tester.pump(tourWalkPause);
    await tester.pump();

    final question = h.routes.calls.single.question;
    expect(question.via, hasLength(3));
    expect(question.to.latitude, goalAt.latitude);
    expect(question.to.longitude, goalAt.longitude);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('Schrift 2 auf 320 Pixel, ${language.code}', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await start(tester, language: language, size: const Size(320, 640));

      expect(tester.takeException(), isNull);
      final Finder read = find.byKey(TourUnderway.readKey);
      await tester.ensureVisible(read);
      expect(tester.getSize(read).height, greaterThanOrEqualTo(48));
      expect(
        tester.getSize(find.byKey(TourUnderway.skipKey)).height,
        greaterThanOrEqualTo(48),
      );

      await h.tapBalloon(tester, stories[0]);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(FactTeaserCard.readKey)).height,
        greaterThanOrEqualTo(48),
      );
      expectNothingToldAway(tester);
    });
  }

  testWidgets('beim Rundgang bleibt alles wie vorher', (tester) async {
    await h.pump(tester);
    await h.setOff(tester, stories);

    expect(find.textContaining('Anreißer 1'), findsOneWidget);
    expect(find.text('Beenden'), findsOneWidget);
    expect(find.text('Trotzdem lesen'), findsNothing);
  });

  testWidgets('Schalter aus: kein Stand wird gelesen', (tester) async {
    h.isOn = false;
    await h.pump(tester);

    expect(h.device.read.where((String key) => key.contains('tour')), isEmpty);
    expect(h.routes.calls, isEmpty);
  });
}

/// Eine gehbare Tour mit einer Zeile am ersten Halt.
class _WalkRepository implements DiscoverRepository {
  const _WalkRepository();

  @override
  Future<List<DiscoverItem>> loadStoryNext({
    required String languageCode,
  }) async => const <DiscoverItem>[];

  @override
  Future<TourDetail?> loadTour(
    String id, {
    required String languageCode,
  }) async => TourDetail(
    id: id,
    title: 'Tour',
    question: 'Frage',
    minutes: 60,
    lengthMeters: 2400,
    start: 'A',
    end: 'B',
    walk: (
      stops: <DiscoverWalkStop>[(factId: 1, line: 'Schau nach oben.')],
      start: (name: 'A', latitude: 48.1, longitude: 11.5),
      goal: (name: 'B', latitude: 48.2, longitude: 11.6),
    ),
  );

  @override
  Future<DiscoverContent> load({
    required String? citySlug,
    required String languageCode,
  }) =>
      noDiscoverRepository.load(citySlug: citySlug, languageCode: languageCode);

  @override
  Future<TopicDetail?> loadTopic(
    String id, {
    required String languageCode,
  }) async => null;

  @override
  Future<TopicDetail?> loadDistrict(
    String id, {
    required String languageCode,
  }) async => null;
}
