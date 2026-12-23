import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_route_sheet.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_wish_sheet.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/accessibility.dart';
import '../../../support/app_fonts.dart';
import '../../../support/unbroken_words.dart';
import '../tour_fixtures.dart';
import 'tour_harness.dart';

const String _longHook =
    'Über diesem Hof hing ein Brett, auf dem jeden Abend ein Name stand, und '
    'wer ihn las, musste schweigen, bis die Glocke zweimal schlug und der '
    'Müller seine Tür verriegelte, denn im Winter davor hatte niemand '
    'geschwiegen, und davon erzählt man sich bis heute eine Geschichte, die '
    'kaum jemand ganz kennt.';

/// Die Vorschau der Route (RG6), K1 bis K12.
void main() {
  late TourHarness phone;

  setUpAll(loadAppFonts);
  setUp(() {
    phone = TourHarness();
    phone.firstFix = phone.fixAt(0);
  });

  TourProposed proposal() => phone.state! as TourProposed;

  /// Plant und wartet, bis die Bilder der Karte gezeichnet sind.
  Future<void> preview(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    bool isDark = false,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool stillness = false,
  }) async {
    await phone.pump(
      tester,
      language: language,
      isDark: isDark,
      size: size,
      textScale: textScale,
      stillness: stillness,
    );
    phone.planning.plan();
    await tester.pump();
    await tester.pump(TourRouteSheet.settling);
  }

  Future<List<MapOverlayPoint>> marks(WidgetTester tester) async {
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    return phone.map.overlays[tourStopsOverlayId]!.points;
  }

  MapCameraOneShot lastTrip() =>
      phone.map.intents.whereType<MapCameraOneShot>().last;

  Fact story(int id, double north, {String? hook, String? english}) {
    final Fact fact = factAt(id, north: north);
    return Fact(
      id: fact.id,
      content: FactText(title: 'Geheim $id', hook: hook),
      translations: <String, FactText>{
        if (english != null) 'en': FactText(title: 'Secret', hook: english),
      },
      coordinates: fact.coordinates,
      categoryId: 'hist',
      isApproved: true,
    );
  }

  testWidgets('K1: Nummern, geschlossene Linie und Fahne', (tester) async {
    await preview(tester);
    final int count = proposal().plan.stops.length;
    final List<MapOverlayPoint> points = await marks(tester);
    expect(points.map((MapOverlayPoint p) => p.id), <String>[
      'start',
      for (final Fact stop in proposal().plan.stops) '${stop.id.value}',
    ]);
    expect(
      phone.map.images,
      containsAll(points.map((MapOverlayPoint p) => p.styleId)),
    );
    final List<MapPosition> ring =
        phone.map.lines[tourRouteLineId]!.segments.single;
    expect(ring, hasLength(count + 2));
    expect(ring.first, ring.last);
    expect(lastTrip().freesCamera, isTrue);
  });

  testWidgets('K1: wer die Vorschau verlässt, bekommt seine Karte zurück', (
    tester,
  ) async {
    await preview(tester);
    await marks(tester);
    phone.planning.back();
    await tester.pump();
    expect(phone.map.overlays, isEmpty);
    expect(phone.map.lines, isEmpty);
    expect(lastTrip().resumesFollow, isTrue);
  });

  testWidgets('K2: Anreißer oder Kategorie, nie der Titel', (tester) async {
    phone.facts = () async => <Fact>[
      story(1, 200, hook: _longHook),
      story(2, 420),
      story(3, 640, hook: 'Nur auf Deutsch', english: 'A bell nobody rang'),
      story(4, 860, hook: 'Auch nur auf Deutsch'),
    ];
    for (final AppLanguage language in AppLanguage.values) {
      await preview(tester, language: language);
      expect(find.byType(TourRouteSheet), findsOneWidget);
      for (final Fact stop in proposal().plan.stops) {
        phone.planning.focus(stop.id);
        phone.map.tap(
          MapOverlayPointTap(
            overlayId: tourStopsOverlayId,
            pointId: '${stop.id.value}',
            position: const MapPosition(latitude: 0, longitude: 0),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.textContaining('Geheim'), findsNothing);
      expect(find.textContaining('Secret'), findsNothing);
      expect(
        find.textContaining('auf Deutsch', skipOffstage: false),
        language == AppLanguage.de ? findsNWidgets(2) : findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('K2: ein langer Anreißer endet nach zwei Zeilen', (tester) async {
    phone.facts = () async => <Fact>[
      story(1, 200, hook: _longHook),
      story(2, 420),
      story(3, 640),
    ];
    await preview(tester);
    expect(
      tester.widget<Text>(find.textContaining('Über diesem Hof')).maxLines,
      2,
    );
  });

  testWidgets('K3: liegt ein Stopp am Start, stehen beide nebeneinander', (
    tester,
  ) async {
    phone.facts = () async => <Fact>[
      factAt(1, north: 20),
      factAt(2, north: 420),
      factAt(3, north: 640),
      factAt(4, north: 300, east: 300),
    ];
    await preview(tester);
    final Map<String, String> looks = <String, String>{
      for (final MapOverlayPoint point in await marks(tester))
        point.id: point.styleId,
    };
    expect(looks['start'], contains('.left.'));
    expect(looks['1'], contains('.right.'));
    expect(looks['2'], contains('.onSpot.'));
  });

  group('K4: wie weit der Start weg ist', () {
    Future<void> standAt(WidgetTester tester, double meters) async {
      await preview(tester);
      await phone.locate(tester, phone.fixAt(meters));
    }

    // Die Testfakten rechnen mit 111.320 m je Grad, die App mit 111.195.
    double measured(double meters) => meters * 111320 / 111194.93;

    testWidgets('800 m: nichts dazu', (tester) async {
      await standAt(tester, measured(799));
      expect(find.textContaining('Zum Startpunkt sind es'), findsNothing);
      expect(find.byKey(TourRouteSheet.goKey), findsOneWidget);
    });

    testWidgets('801 m: die Entfernung steht da', (tester) async {
      await standAt(tester, measured(801.5));
      expect(find.textContaining('Zum Startpunkt sind es'), findsOneWidget);
      expect(find.byKey(TourRouteSheet.goKey), findsOneWidget);
    });

    testWidgets('knapp unter 10 km geht es los', (tester) async {
      await standAt(tester, measured(9999));
      expect(find.byKey(TourRouteSheet.goKey), findsOneWidget);
    });

    testWidgets('über 10 km nur neu planen', (tester) async {
      await standAt(tester, measured(10002));
      expect(find.byKey(TourRouteSheet.goKey), findsNothing);
      phone.facts = () async => <Fact>[];
      await tester.tap(find.text('Hier neu planen'));
      await tester.pump();
      // Dort liegt nichts: das Planungsblatt sagt es.
      expect(find.byType(TourWishSheet), findsOneWidget);
      expect(find.textContaining('zu wenige Geschichten'), findsOneWidget);
    });
  });

  testWidgets('K5: ohne Ortung steht der Grund da', (tester) async {
    await preview(tester);
    await phone.locate(tester, null);
    expect(find.byKey(TourRouteSheet.goKey), findsNothing);
    expect(find.textContaining('brauchen wir deinen Standort'), findsOneWidget);
    expect(find.textContaining('wird gesucht'), findsOneWidget);
  });

  testWidgets('K5: eine Ortung gilt 60 Sekunden', (tester) async {
    await preview(tester);
    phone.now = phone.now.add(const Duration(seconds: 60));
    await tester.pump(const Duration(seconds: 59));
    expect(find.byKey(TourRouteSheet.goKey), findsOneWidget);
    phone.now = phone.now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.byKey(TourRouteSheet.goKey), findsNothing);
  });

  testWidgets('K5: ohne Zugriff führt ein Knopf dorthin', (tester) async {
    phone
      ..access = TourLocationAccess.off
      ..firstFix = null;
    await phone.pump(tester);
    phone.planning
      ..choose(center)
      ..plan();
    await tester.pump();
    await tester.tap(find.text('Einstellungen öffnen'));
    expect(phone.events, <String>['ask']);
  });

  testWidgets('K6: ein archivierter Stopp fällt heraus, und das Blatt sagt '
      'es', (tester) async {
    final List<Fact> all = referenceFacts(300, 2500, seed: 7);
    phone.facts = () async => all;
    await preview(tester);
    final int before = proposal().plan.stops.length;
    final FactId gone = proposal().plan.stops[2].id;
    phone.facts = () async => <Fact>[
      for (final Fact fact in all)
        if (fact.id != gone) fact,
    ];
    phone.container.invalidate(allFactsProvider);
    await tester.pump();
    await tester.pump();
    expect(proposal().plan.stops, hasLength(before - 1));
    expect(find.textContaining('Nicht mehr alle Geschichten'), findsOneWidget);
    // Nach der nächsten Änderung ist der Satz erledigt.
    phone.planning.addStop();
    await tester.pump();
    expect(find.textContaining('Nicht mehr alle Geschichten'), findsNothing);
  });

  for (final bool stillness in <bool>[false, true]) {
    testWidgets('K7: die Karte ${stillness ? 'springt' : 'fliegt'}', (
      tester,
    ) async {
      await preview(tester, stillness: stillness);
      phone.planning.focus(proposal().plan.stops[1].id);
      await tester.pump();
      expect(
        lastTrip().motion,
        stillness ? isA<MapCameraImmediate>() : isA<MapCameraAnimated>(),
      );
    });
  }

  testWidgets('K8: jede Zeile sagt Nummer, Kategorie und Entfernung', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await preview(tester, size: const Size(390, 1600));
    expect(
      find.semantics.byLabel(RegExp(r'^Stopp 2: .+, .+ m$')),
      findsOneWidget,
    );
    expect(find.byTooltip('Stopp 2 entfernen'), findsOneWidget);
    handle.dispose();
  });

  for (final bool isDark in <bool>[false, true]) {
    testWidgets('K9: lesbar und treffbar, ${isDark ? 'dunkel' : 'hell'}', (
      tester,
    ) async {
      await preview(tester, isDark: isDark, size: const Size(390, 1600));
      await expectMeetsGuidelines(tester);
    });
  }

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('K9: 320 dp mit größter Schrift, ${language.name}', (
      tester,
    ) async {
      await preview(
        tester,
        language: language,
        size: const Size(320, 640),
        textScale: 3,
      );
      expect(tester.takeException(), isNull);
      expectNoBrokenWords(tester);
      await tester.ensureVisible(find.byKey(TourRouteSheet.goKey));
      await tester.pump();
      await tester.tap(find.byKey(TourRouteSheet.goKey));
      expect(phone.state, isA<TourRunning>());
    });
  }

  testWidgets('K10: zweimal schnell getippt ergibt einen Rundgang', (
    tester,
  ) async {
    await preview(tester);
    final Offset go = tester.getCenter(find.byKey(TourRouteSheet.goKey));
    await tester.tapAt(go);
    await tester.tapAt(go);
    await tester.pump();
    expect(phone.state, isA<TourRunning>());
  });

  testWidgets('K10: der zweite Tipp auf „Planen“ geht nicht gleich los', (
    tester,
  ) async {
    await phone.pump(tester);
    phone.planning.plan();
    await tester.pump();
    await tester.tap(find.byKey(TourRouteSheet.goKey));
    expect(phone.state, isA<TourProposed>());
  });

  testWidgets('K10: ist alles gesammelt, steht eine neue Route da', (
    tester,
  ) async {
    await preview(tester);
    final Set<FactId> before = <FactId>{
      for (final Fact stop in proposal().plan.stops) stop.id,
    };
    phone.collect(before);
    await tester.pump();
    await tester.tap(find.byKey(TourRouteSheet.goKey));
    await tester.pump();
    expect(
      proposal().plan.stops.map((Fact stop) => stop.id).toSet(),
      isNot(containsAll(before)),
    );
    expect(find.textContaining('Alle Stopps kanntest du'), findsOneWidget);
  });

  testWidgets('K11: passt nichts mehr, sagt es ein Satz', (tester) async {
    phone.facts = () async => <Fact>[
      for (int i = 1; i <= 3; i++) factAt(i, north: i * 200),
    ];
    await preview(tester);
    expect(proposal().plan.stops, hasLength(3));
    await tester.ensureVisible(find.byKey(TourRouteSheet.addKey));
    await tester.tap(find.byKey(TourRouteSheet.addKey));
    await tester.pump();
    expect(
      find.text('Hier passt kein Stopp mehr dazu.', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('K11: der letzte Stopp lässt sich nicht entfernen', (
    tester,
  ) async {
    phone.facts = () async => <Fact>[
      for (int i = 1; i <= 3; i++) factAt(i, north: i * 200),
    ];
    await preview(tester, size: const Size(390, 1400));
    await tester.tap(find.byTooltip('Stopp 1 entfernen'));
    await tester.pump();
    await tester.tap(find.byTooltip('Stopp 1 entfernen'));
    await tester.pump();
    expect(proposal().plan.stops, hasLength(1));
    expect(find.byTooltip('Stopp 1 entfernen'), findsNothing);
  });

  testWidgets('K12: die Route zeigt die Stopps nach dem Nein unverändert', (
    tester,
  ) async {
    await preview(tester);
    phone.planning.remove(proposal().plan.stops.first.id);
    final List<Fact> kept = proposal().plan.stops;
    phone.planning
      ..back()
      ..setMinutes(120)
      ..plan()
      ..declineAsked()
      ..openRoute();
    await tester.pump();
    expect(proposal().plan.stops, kept);
    expect(phone.container.read(tourPlanningProvider).minutes, 90);
  });

  testWidgets('Zuschieben macht der Karte Platz, „Losgehen“ bleibt', (
    tester,
  ) async {
    await preview(tester);
    final double tall = tester.getSize(find.byType(TourRouteSheet)).height;
    await tester.fling(find.text('Deine Route'), const Offset(0, 120), 900);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      tester.getSize(find.byType(TourRouteSheet)).height,
      lessThan(tall / 1.5),
    );
    expect(find.byKey(TourRouteSheet.goKey), findsOneWidget);
  });
}
