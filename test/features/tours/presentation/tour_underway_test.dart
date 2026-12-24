import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/domain/entities/tour_run.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/tour_underway.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_result_sheet.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_stops_sheet.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_walk_card.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/unbroken_words.dart';
import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';
import 'tour_harness.dart';

/// Unterwegs (RG7), U1 bis U14.
void main() {
  late TourHarness phone;

  // Neun Stopps nach Norden, je 200 Meter. Stopp n trägt den Fakt 100 + n.
  final List<Fact> route = <Fact>[
    for (int n = 1; n <= 9; n++) _story(100 + n, north: 200.0 * n),
  ];

  setUpAll(loadAppFonts);
  setUp(() {
    phone = TourHarness()..facts = () async => route;
    phone.firstFix = phone.fixAt(0, accuracy: 5);
  });

  TourRun run() => (phone.state! as TourRunning).run;

  /// Öffnet die App und geht mit allen neun Stopps los.
  Future<void> walk(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    bool isDark = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    await phone.pump(
      tester,
      isPlanning: false,
      language: language,
      isDark: isDark,
      size: size,
      textScale: textScale,
    );
    phone.tour
      ..propose(
        TourPlan(
          start: center,
          minutes: 90,
          topics: const {},
          stops: route,
          removed: const {},
        ),
      )
      ..setOff();
    await tester.pump();
    await tester.pump();
  }

  /// Schließt die App und öffnet sie [away] später.
  Future<void> reopen(WidgetTester tester, Duration away) async {
    await tester.pumpWidget(const SizedBox.shrink());
    phone.now = phone.now.add(away);
    phone.firstFix = phone.fixAt(0, accuracy: 5);
    await phone.pump(tester, isPlanning: false);
    await tester.pump();
  }

  Future<void> collect(WidgetTester tester, Iterable<int> stops) async {
    for (final int n in stops) {
      phone.tour.collectedHere(FactId(100 + n));
    }
    await tester.pump();
  }

  Future<void> tapText(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pump();
    await tester.tap(find.text(label));
    await tester.pump();
  }

  testWidgets('U1: Nummer, Entfernung und Richtung, kein Titel', (
    tester,
  ) async {
    await walk(tester);
    await collect(tester, <int>[1, 2, 3]);
    await phone.locate(tester, phone.fixAt(600, east: -200, accuracy: 5));
    expect(find.text('Stopp 4 von 9'), findsOneWidget);
    expect(find.textContaining('283 m, Richtung Nordosten'), findsOneWidget);
    expect(find.text('Anreißer 104'), findsOneWidget);
    expect(find.textContaining('Geheim'), findsNothing);
  });

  testWidgets('U1: dreht sich die Karte, dreht der Pfeil mit', (tester) async {
    await walk(tester);
    double angle() {
      final Matrix4 turn = tester
          .widget<Transform>(
            find.descendant(
              of: find.byType(TourArrow),
              matching: find.byType(Transform),
            ),
          )
          .transform;
      return turn.entry(1, 0);
    }

    expect(angle(), closeTo(0, 0.01));
    phone.map.look(
      const MapCameraView(
        center: MapPosition(latitude: 48.1374, longitude: 11.5755),
        zoom: 16,
        bearing: 90,
        pitch: 0,
      ),
    );
    await tester.pump();
    await tester.pump();
    // Norden liegt jetzt links.
    expect(angle(), closeTo(-1, 0.01));
  });

  testWidgets('U1: auf der Karte tragen die Stopps ihre Nummern', (
    tester,
  ) async {
    await walk(tester);
    await collect(tester, <int>[1]);
    phone.tour.skip(const FactId(103));
    await tester.pump();
    for (int i = 0; i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
      if (phone.map.overlays.containsKey(tourStopsOverlayId)) {
        break;
      }
    }
    final Map<String, Object?> looks = <String, Object?>{
      for (final MapOverlayPoint point
          in phone.map.overlays[tourStopsOverlayId]!.points)
        point.id: point.state,
    };
    expect(looks, hasLength(10));
    expect(looks['101'], 'done');
    expect(looks['102'], 'chosen');
    expect(looks['103'], 'skipped');
    expect(looks['104'], 'open');
  });

  testWidgets('U2: auslassen und in der Liste zurückholen', (tester) async {
    await walk(tester);
    await collect(tester, <int>[1, 2, 3]);
    await tester.tap(find.byKey(TourUnderway.skipKey));
    await tester.pump();
    expect(find.text('Stopp 5 von 9'), findsOneWidget);
    await tester.tap(find.byTooltip('Alle Stopps'));
    await tester.pump();
    expect(find.byType(TourWalkCard), findsNothing);
    await tapText(tester, 'Zurückholen');
    await tester.tap(find.byTooltip('Stopps einklappen'));
    await tester.pump();
    expect(find.text('Stopp 4 von 9'), findsOneWidget);
  });

  testWidgets('U3: nach 20 Sekunden wird der Standort gesucht', (tester) async {
    await walk(tester);
    phone.now = phone.now.add(const Duration(seconds: 20));
    await tester.pump(const Duration(milliseconds: 19900));
    expect(find.textContaining('wird gesucht'), findsNothing);
    phone.now = phone.now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.textContaining('wird gesucht'), findsOneWidget);
    // Die letzte Entfernung bleibt stehen.
    expect(find.textContaining('200 m'), findsOneWidget);
    await phone.locate(tester, phone.fixAt(50, accuracy: 5));
    expect(find.textContaining('wird gesucht'), findsNothing);
  });

  testWidgets('U3: ohne Zugriff führt der Knopf in die Einstellungen', (
    tester,
  ) async {
    phone
      ..access = TourLocationAccess.off
      ..firstFix = null;
    await walk(tester);
    expect(find.text('Der Standort ist aus.'), findsOneWidget);
    // Ohne Entfernung steht das Thema allein da.
    expect(find.textContaining(RegExp(r'· *$')), findsNothing);
    await tapText(tester, 'Einstellungen öffnen');
    expect(phone.events, <String>['ask']);
  });

  testWidgets('U4: 50 m vor dem Start ist es geschafft', (tester) async {
    await walk(tester);
    await phone.locate(tester, phone.fixAt(200, accuracy: 5));
    await collect(tester, <int>[1, 2, 3, 4, 5, 6, 7, 8, 9]);
    expect(find.text('Zum Startpunkt'), findsOneWidget);
    expect(find.textContaining('Richtung Süden'), findsOneWidget);
    // Einen Weg gibt es auch zurück, aber erst auf Wunsch (P142).
    expect(find.byKey(TourUnderway.wayKey), findsOneWidget);
    expect(find.text('Hier beenden'), findsOneWidget);
    phone.now = phone.now.add(const Duration(minutes: 3));
    await phone.locate(tester, phone.fixAt(49, accuracy: 5));
    expect(find.text('Geschafft!'), findsOneWidget);
    expect(find.byType(TourResultSheet), findsNothing);
    await tapText(tester, 'Ergebnis ansehen');
    expect(find.byType(TourResultSheet), findsOneWidget);
    expect(find.text('9 von 9'), findsOneWidget);
    await tapText(tester, 'Fertig');
    expect(phone.state, isNull);
    expect(find.byType(TourResultSheet), findsNothing);
  });

  testWidgets('U5: nach einem Neustart geht es da weiter', (tester) async {
    await walk(tester);
    await collect(tester, <int>[1, 2, 3]);
    await reopen(tester, const Duration(hours: 2));
    expect(find.text('Weiter bei Stopp 4 von 9'), findsOneWidget);
    await collect(tester, <int>[4]);
    expect(find.text('Stopp 5 von 9'), findsOneWidget);
  });

  group('U6: „Beenden“', () {
    testWidgets('verneint geht es weiter', (tester) async {
      await walk(tester);
      await tapText(tester, 'Beenden');
      expect(find.text('Rundgang beenden?'), findsOneWidget);
      await tapText(tester, 'Weitergehen');
      expect(find.text('Stopp 1 von 9'), findsOneWidget);
    });

    testWidgets('bejaht kommt das Ergebnis', (tester) async {
      await walk(tester);
      await collect(tester, <int>[1]);
      await tapText(tester, 'Beenden');
      await tapText(tester, 'Beenden');
      expect(find.byType(TourResultSheet), findsOneWidget);
    });

    testWidgets('zweimal schnell getippt fragt einmal', (tester) async {
      await walk(tester);
      final Offset end = tester.getCenter(find.text('Beenden'));
      await tester.tapAt(end);
      await tester.pump();
      await tester.tapAt(end);
      await tester.pump();
      expect(find.text('Rundgang beenden?'), findsOneWidget);
      expect(run().phase, TourPhase.underway);
    });

    testWidgets('die Zurück-Taste schließt erst die Frage', (tester) async {
      await walk(tester);
      await tapText(tester, 'Beenden');
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Stopp 1 von 9'), findsOneWidget);
    });
  });

  testWidgets('U7: das Ergebnis kommt einen Tag lang wieder', (tester) async {
    await walk(tester);
    await collect(tester, <int>[1]);
    phone.tour.end();
    await tester.pump();
    await reopen(tester, const Duration(hours: 24));
    expect(find.byType(TourResultSheet), findsOneWidget);
    await reopen(tester, const Duration(seconds: 1));
    expect(find.byType(TourResultSheet), findsNothing);
    expect(phone.state, isNull);
  });

  testWidgets('U7: auch ohne Netz ist das Ergebnis da', (tester) async {
    await walk(tester);
    await collect(tester, <int>[1]);
    phone.tour.end();
    await tester.pump();
    phone.facts = () async => throw StateError('kein Netz');
    await reopen(tester, const Duration(hours: 1));
    expect(find.byType(TourResultSheet), findsOneWidget);
  });

  testWidgets('U8: gibt es keine Geschichte mehr, geht es neu los', (
    tester,
  ) async {
    await walk(tester);
    phone.facts = () async => <Fact>[factAt(900, north: 50)];
    phone.container.invalidate(allFactsProvider);
    await tester.pump();
    await tester.pump();
    expect(find.text('Diese Geschichten gibt es nicht mehr.'), findsOneWidget);
    await tapText(tester, 'Neu planen');
    expect(phone.state, isNull);
    expect(phone.events, <String>['plan']);
  });

  testWidgets('ohne Netz wartet der Rundgang', (tester) async {
    await walk(tester);
    await collect(tester, <int>[1]);
    phone.facts = () async => throw StateError('kein Netz');
    await reopen(tester, const Duration(hours: 1));
    expect(find.textContaining('wartet auf eine Verbindung'), findsOneWidget);
    phone.facts = () async => route;
    await tapText(tester, 'Erneut versuchen');
    await tester.pump();
    expect(find.text('Weiter bei Stopp 2 von 9'), findsOneWidget);
  });

  testWidgets('U9, U10: nach über einem Tag fragt die Karte einmal', (
    tester,
  ) async {
    await walk(tester);
    await collect(tester, <int>[1]);
    await reopen(tester, const Duration(hours: 25));
    expect(find.textContaining('über einen Tag her'), findsOneWidget);
    // Eine Ortung beantwortet die Frage nicht.
    await phone.locate(tester, phone.fixAt(10, accuracy: 5));
    expect(find.textContaining('über einen Tag her'), findsOneWidget);
    await tapText(tester, 'Weitergehen');
    expect(find.text('Weiter bei Stopp 2 von 9'), findsOneWidget);
    await phone.locate(tester, phone.fixAt(60, accuracy: 5));
    expect(find.textContaining('über einen Tag her'), findsNothing);
  });

  testWidgets('U9: nach sieben Tagen ist er weg', (tester) async {
    await walk(tester);
    await reopen(tester, const Duration(days: 7, minutes: 2));
    expect(phone.state, isNull);
    expect(find.byType(TourWalkCard), findsNothing);
  });

  testWidgets('U11: Stopp und Start werden je einmal angesagt', (tester) async {
    await walk(tester);
    tester.takeAnnouncements();
    await collect(tester, <int>[1]);
    await tester.pump();
    expect(tester.takeAnnouncements().map((e) => e.message), <String>[
      'Stopp 1 von 9 geschafft',
    ]);
    await phone.locate(tester, phone.fixAt(300, accuracy: 5));
    await collect(tester, <int>[2, 3, 4, 5, 6, 7, 8]);
    phone.tour.skip(const FactId(109));
    await tester.pump();
    tester.takeAnnouncements();
    phone.now = phone.now.add(const Duration(minutes: 4));
    await phone.locate(tester, phone.fixAt(20, accuracy: 5));
    await phone.locate(tester, phone.fixAt(10, accuracy: 5));
    expect(tester.takeAnnouncements().map((e) => e.message), <String>[
      'Du bist wieder am Start',
    ]);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('U12: 320 dp mit größter Schrift, ${language.name}', (
      tester,
    ) async {
      final bool isGerman = language == AppLanguage.de;
      await walk(
        tester,
        language: language,
        size: const Size(320, 640),
        textScale: 3,
      );
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
      await tester.ensureVisible(find.byKey(TourUnderway.skipKey));
      await tester.pump();
      await tester.tap(find.byKey(TourUnderway.skipKey));
      await tester.pump();
      expect(run().nextStopIndex, 1);
      await tapText(tester, isGerman ? 'Beenden' : 'End tour');
      expect(
        find.text(isGerman ? 'Rundgang beenden?' : 'End your tour?'),
        findsOneWidget,
      );
      await tapText(tester, isGerman ? 'Weitergehen' : 'Keep walking');
      final Finder list = find.byTooltip(
        isGerman ? 'Alle Stopps' : 'All stops',
      );
      await tester.ensureVisible(list);
      await tester.pump();
      await tester.tap(list);
      await tester.pump();
      expect(find.byType(TourStopsSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
    });
  }

  testWidgets('U13: ohne erreichten Stopp gibt es kein Ergebnis', (
    tester,
  ) async {
    await walk(tester);
    await tapText(tester, 'Beenden');
    await tapText(tester, 'Beenden');
    expect(find.byType(TourResultSheet), findsNothing);
    expect(find.byType(TourWalkCard), findsNothing);
    expect(phone.state, isNull);
  });

  testWidgets('U14: das Ergebnis verspricht nichts und schätzt ehrlich', (
    tester,
  ) async {
    await walk(tester);
    await phone.locate(tester, phone.fixAt(200, accuracy: 5));
    await collect(tester, <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 400, 401]);
    phone.now = tourStartedAt.add(const Duration(hours: 26));
    phone.tour.end();
    await tester.pump();
    expect(find.text('9 von 9'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('ca. '), findsOneWidget);
    expect(find.textContaining('geplant'), findsNothing);
    expect(find.textContaining('Coins'), findsNothing);
  });

  testWidgets('beim Losgehen fehlende Stopps stehen einmal da', (tester) async {
    phone.collected = const <FactId>[FactId(101), FactId(102)];
    await phone.pump(tester, isPlanning: false);
    phone.tour.propose(
      TourPlan(
        start: center,
        minutes: 90,
        topics: const {},
        stops: route,
        removed: const {},
      ),
    );
    phone.planning.setOff();
    await tester.pump();
    expect(find.textContaining('2 Stopps hast du schon'), findsOneWidget);
    await tester.tap(find.byKey(TourUnderway.skipKey));
    await tester.pump();
    expect(find.textContaining('hast du schon'), findsNothing);
  });

  testWidgets('ist die Karte zu einem Ballon offen, macht diese Platz', (
    tester,
  ) async {
    phone.link = () => const TourMapLink(isCardOpen: true);
    await walk(tester);
    expect(find.byType(TourWalkCard), findsNothing);
  });

  testWidgets('nah am Stopp steht „Einsammeln“ statt „Weg zeigen“', (
    tester,
  ) async {
    final List<FactId> asked = <FactId>[];
    phone.link = () =>
        TourMapLink(canCollect: (FactId id) => true, onCollect: asked.add);
    await walk(tester);
    expect(find.text('Weg zeigen'), findsNothing);
    await tapText(tester, 'Einsammeln');
    expect(asked, <FactId>[const FactId(101)]);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('U4: der Rückweg passt bei 320 dp und Schrift 3,0, '
        '${language.code}', (tester) async {
      final List<MapPosition> asked = <MapPosition>[];
      phone.link = () => TourMapLink(
        isHomeWayShown: true,
        wayLength: '1,2 km zu Fuß',
        onHomeWay: asked.add,
      );
      await walk(
        tester,
        language: language,
        size: const Size(320, 640),
        textScale: 3,
      );
      await phone.locate(tester, phone.fixAt(900, accuracy: 5));
      await collect(tester, <int>[1, 2, 3, 4, 5, 6, 7, 8, 9]);
      await tester.ensureVisible(find.byKey(TourUnderway.wayKey));
      await tester.pump();
      await tester.tap(find.byKey(TourUnderway.wayKey));
      expect(asked.single, center.position);
      expect(find.text('1,2 km zu Fuß'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
    });
  }

  for (final bool isDark in <bool>[false, true]) {
    testWidgets('lesbar und treffbar, ${isDark ? 'dunkel' : 'hell'}', (
      tester,
    ) async {
      await walk(tester, isDark: isDark, size: const Size(390, 1400));
      await expectMeetsGuidelines(tester);
      await collect(tester, <int>[1]);
      phone.tour.skip(const FactId(102));
      await tester.pump();
      await tester.tap(find.byTooltip('Alle Stopps'));
      await tester.pump();
      await expectMeetsGuidelines(tester);
      phone.tour.end();
      await tester.pump();
      await expectMeetsGuidelines(tester);
    });
  }
}

Fact _story(int id, {required double north}) {
  final Fact fact = factAt(id, north: north);
  return Fact(
    id: fact.id,
    content: FactText(title: 'Geheim $id', hook: 'Anreißer $id'),
    coordinates: fact.coordinates,
    categoryId: 'hist',
    isApproved: true,
  );
}
