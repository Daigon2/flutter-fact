import 'package:fact_app/app/city/city_intro_conditions.dart';
import 'package:fact_app/app/creator/creator_on_main_map.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/creator/presentation/widgets/creator_on_map.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/domain/walking_routes.dart';
import 'package:fact_app/features/discovery/presentation/fact_teaser_card.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_balloon.dart';
import 'package:fact_app/features/discovery/presentation/map_mode.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_card_target_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/fact_way_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/tour_stop_requests.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_on_map.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/presentation/tour_underway.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_result_sheet.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_stops_sheet.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/tours/tour_fixtures.dart';
import '../../support/app_fonts.dart';
import 'tour_map_harness.dart';

/// Der laufende Rundgang zusammen mit allem anderen auf der Karte (RG8,
/// Fälle N1 bis N12).
void main() {
  late TourMapHarness phone;

  setUpAll(loadAppFonts);
  setUp(() => phone = TourMapHarness());

  TourRun run() => switch (phone.container.read(activeTourProvider)) {
    TourRunning(:final TourRun run) => run,
    final ActiveTour? other => throw StateError('kein Rundgang: $other'),
  };

  Finder tourCard() => find.byType(TourWalkCard);
  Finder balloonCard() => find.byType(FactTeaserCard);

  /// Drei Stopps nach Norden, dazwischen und daneben Fremdes.
  final Fact first = factAt(1, north: 300);
  final Fact second = factAt(2, north: 600);
  final Fact third = factAt(3, north: 900);
  final Fact beside = factAt(8, north: 312);
  final Fact faraway = factAt(9, east: 700);

  Future<void> walk(
    WidgetTester tester, {
    List<Fact>? stops,
    List<Fact> others = const <Fact>[],
  }) async {
    final List<Fact> tour = stops ?? <Fact>[first, second, third];
    phone.facts = <Fact>[...tour, ...others];
    await phone.pump(tester);
    await phone.walkTo(tester, 0);
    await phone.setOff(tester, tour);
    expect(tourCard(), findsOneWidget);
  }

  testWidgets('N1: der Stopp geht vor, der Nachbar kommt danach', (
    tester,
  ) async {
    await walk(tester, others: <Fact>[beside]);
    await phone.walkTo(tester, 314);
    await phone.waitForFile(tester);
    expect(phone.opened, <int>[1]);
    expect(run().stops.first.state, TourStopState.reached);
    expect(run().detours, isEmpty);
    await phone.walkTo(tester, 313);
    await phone.waitForFile(tester);
    expect(phone.opened, <int>[1, 8]);
    expect(run().detours, <int>{8});
  });

  testWidgets('N2, N3: der Stopp, der dran ist, vor dem näheren', (
    tester,
  ) async {
    final Fact near = factAt(4, north: 302);
    await walk(tester, stops: <Fact>[first, near, third]);
    await phone.walkTo(tester, 304);
    await phone.waitForFile(tester);
    expect(phone.opened, <int>[1]);
  });

  testWidgets('wer am ersten Stopp losgeht, bekommt ihn', (tester) async {
    final Fact here = factAt(5);
    await walk(tester, stops: <Fact>[here, first]);
    await phone.walkTo(tester, 1);
    await phone.waitForFile(tester);
    expect(phone.opened, <int>[5]);
  });

  testWidgets('N7: der Weg geht mit dem Stopp, niemand fragt neu', (
    tester,
  ) async {
    await walk(tester);
    expect(phone.routes.calls, isEmpty);
    await tester.tap(find.byKey(TourUnderway.wayKey));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(phone.container.read(factWayProvider)?.factId, '1');
    expect(phone.routes.calls, hasLength(1));
    // Der Weg bringt keine zweite Karte mit.
    expect(tourCard(), findsOneWidget);
    expect(balloonCard(), findsNothing);
    expect(find.text('Weg ausblenden'), findsOneWidget);

    await tester.tap(find.byKey(TourUnderway.skipKey));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(phone.container.read(factWayProvider), isNull);
    expect(phone.routes.calls, hasLength(1));
    expect(find.text('Weg zeigen'), findsOneWidget);
  });

  testWidgets('N7: ein zweiter Tipp blendet den Weg aus', (tester) async {
    await walk(tester);
    for (final String? to in <String?>['1', null, '1']) {
      await tester.tap(find.byKey(TourUnderway.wayKey));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(phone.container.read(factWayProvider)?.factId, to);
    }
  });

  testWidgets('N8: auch der Rückweg zeigt auf Wunsch einen Fußweg (P142)', (
    tester,
  ) async {
    await walk(tester);
    await phone.walkTo(tester, 750);
    for (final Fact stop in <Fact>[first, second, third]) {
      phone.tour.collectedHere(stop.id);
    }
    await tester.pump();
    expect(find.text('Zum Startpunkt'), findsOneWidget);
    expect(phone.routes.calls, isEmpty);

    Future<void> tapWay() async {
      await tester.tap(find.byKey(TourUnderway.wayKey));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    await tapWay();
    // Der Start kann die eigene Haustür sein, also geht er gerundet hinaus.
    final WalkingPoint home = phone.routes.calls.single.question.to;
    expect(
      home,
      coarseWalkingPoint((
        latitude: center.position.latitude,
        longitude: center.position.longitude,
      )),
    );
    expect(phone.map.lines, contains(factWayLineId));
    expect(find.text('Weg ausblenden'), findsOneWidget);
    expect(find.textContaining('Luftlinie'), findsOneWidget);
    expect(balloonCard(), findsNothing);
    expect(tourCard(), findsOneWidget);

    await tapWay();
    expect(phone.map.lines, isEmpty);
    await tapWay();
    expect(phone.map.lines, contains(factWayLineId));

    // Endet der Rundgang, geht der Weg mit, und keine Karte bleibt zurück.
    await tester.tap(find.text('Hier beenden'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(phone.container.read(factWayProvider), isNull);
    expect(phone.map.lines, isEmpty);
    phone.tour.finish();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(phone.container.read(factCardTargetProvider), isNot(tourHomeWayId));
  });

  testWidgets('N9: gesammelt ist erreicht, auch per Knopf auf der Karte', (
    tester,
  ) async {
    await walk(tester);
    // Näher als 50 m, aber zu weit, um von selbst aufzugehen.
    await phone.walkTo(tester, 265);
    await tester.tap(find.text('Einsammeln'));
    await phone.waitForFile(tester);
    expect(phone.opened, <int>[1]);
    expect(run().stops.first.state, TourStopState.reached);
    expect(run().nextStopIndex, 1);
  });

  testWidgets('N9: was der Server ablehnt, bleibt gesammelt und erreicht', (
    tester,
  ) async {
    phone.server = _RefusingServer();
    await walk(tester);
    await phone.walkTo(tester, 300);
    await tester.pump();
    expect(
      find.text(AppStrings.of(AppLanguage.de).text('collect.notice.distance')),
      findsOneWidget,
    );
    await phone.waitForFile(tester);
    expect(
      phone.container.read(collectedFactsProvider),
      contains(const FactId(1)),
    );
    expect(run().stops.first.state, TourStopState.reached);
  });

  testWidgets('N10: der Rest der Karte ruht und kommt wieder', (tester) async {
    phone
      ..daily = const MapDailyInvite(headline: 'Wer war hier?')
      ..onOpenDaily = () {}
      ..extras = <Widget>[
        StoryPromptOnMainMap(onOpen: (_) {}),
        OwnStoriesOnMainMap(onOpen: (_) {}),
      ];
    bool asks() => tester
        .widget<CreatorMapPrompt>(find.byType(CreatorMapPrompt))
        .isEnabled;
    bool shows() => tester
        .widget<CreatorMapStories>(find.byType(CreatorMapStories))
        .isShown;
    bool settled() =>
        phone.container.read(cityIntroConditionsProvider).mapSettled;

    void expectQuiet({required bool isQuiet}) {
      expect(asks(), !isQuiet);
      expect(shows(), !isQuiet);
      expect(
        find.byType(MapDailyBalloon),
        isQuiet ? findsNothing : findsOneWidget,
      );
      expect(settled(), !isQuiet && phone.container.read(mapSettledProvider));
    }

    phone.facts = <Fact>[first, second];
    await phone.pump(tester);
    phone.container.listen(cityIntroConditionsProvider, (_, _) {});
    await phone.walkTo(tester, 0);
    expectQuiet(isQuiet: false);
    phone.select(MapMode.tour);
    await tester.pump();
    expectQuiet(isQuiet: true);
    await phone.setOff(tester, <Fact>[first, second]);
    expect(phone.container.read(tourUnderwayProvider), isTrue);
    expectQuiet(isQuiet: true);
    expect(find.byType(MapModeToggle), findsNothing);
    phone.tour.finish();
    await tester.pump();
    await tester.pump();
    expectQuiet(isQuiet: false);
    expect(find.byType(MapModeToggle), findsOneWidget);
  });

  testWidgets('N10: ohne Ortung bleibt es bei der einen Karte', (tester) async {
    phone.facts = <Fact>[first, second];
    await phone.pump(tester);
    await phone.setOff(tester, <Fact>[first, second]);
    expect(tourCard(), findsOneWidget);
    expect(find.byType(LocationPrimeCard), findsNothing);
    expect(find.byType(GpsStatusPill), findsNothing);
  });

  testWidgets('N11, N12: ein Ballon tauscht die Karte aus, nie zwei', (
    tester,
  ) async {
    await walk(tester, others: <Fact>[faraway]);
    expect(balloonCard(), findsNothing);
    for (final Fact fact in <Fact>[second, faraway]) {
      await phone.tapBalloon(tester, fact);
      expect(balloonCard(), findsOneWidget);
      expect(tourCard(), findsNothing);
      expect(find.textContaining('Fakt ${fact.id.value}'), findsNothing);
      await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(balloonCard(), findsNothing);
      expect(tourCard(), findsOneWidget);
    }
  });

  testWidgets('N12: der Hinweis auf den Kiosk wartet', (tester) async {
    phone.nudge = const Text('Zum Kiosk');
    await walk(tester);
    expect(find.text('Zum Kiosk'), findsNothing);
    await phone.tapBalloon(tester, second);
    expect(find.text('Zum Kiosk'), findsNothing);
    expect(balloonCard(), findsOneWidget);
    expect(tourCard(), findsNothing);
    await tester.tap(find.byKey(FactTeaserCard.collapseTargetKey));
    await tester.pump(const Duration(seconds: 1));
    phone.tour.finish();
    await tester.pump();
    await tester.pump();
    expect(find.text('Zum Kiosk'), findsOneWidget);
  });

  testWidgets('N12: neben Liste und Ergebnis bleibt es auch bei einem', (
    tester,
  ) async {
    await walk(tester, others: <Fact>[faraway]);
    await tester.tap(find.byTooltip('Alle Stopps'));
    await tester.pump();
    expect(find.byType(TourStopsSheet), findsOneWidget);
    await phone.tapBalloon(tester, faraway);
    expect(balloonCard(), findsOneWidget);
    expect(find.byType(TourStopsSheet), findsNothing);

    await phone.walkTo(tester, 300);
    await phone.waitForFile(tester);
    phone.tour.end();
    await tester.pump();
    await tester.pump();
    expect(find.byType(TourResultSheet), findsOneWidget);
    expect(balloonCard(), findsNothing);
    await phone.tapBalloon(tester, second);
    expect(balloonCard(), findsNothing);
  });

  testWidgets('nach dem Rundgang steht wieder die Karte zum nächsten Fakt da', (
    tester,
  ) async {
    await walk(tester, others: <Fact>[faraway]);
    // Eingeklappt ist sie eine Pille, darum zählt, worauf sie zeigt.
    String? target() => phone.container.read(factCardTargetProvider);
    expect(target(), isNull);
    phone.tour.finish();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tourCard(), findsNothing);
    expect(target(), '1');
  });

  testWidgets('N6: liegt beides da, wartet der Rundgang auf die Jagd', (
    tester,
  ) async {
    await walk(tester);
    phone.container.read(huntSwitch.notifier).set(isRunning: true);
    await tester.pump();
    await tester.pump();
    expect(tourCard(), findsNothing);
    phone.container.read(huntSwitch.notifier).set(isRunning: false);
    await tester.pump();
    await tester.pump();
    expect(tourCard(), findsOneWidget);
    expect(run().stops, hasLength(3));
  });
}

/// Der Server hält die Person für zu weit weg.
class _RefusingServer implements CollectFactService {
  @override
  Future<CollectOutcome?> collect({
    required int factId,
    required double latitude,
    required double longitude,
    required double accuracyMeters,
    required DateTime measuredAtUtc,
    CollectRemeasure? remeasure,
  }) async => throw const CollectOutOfRange();
}
