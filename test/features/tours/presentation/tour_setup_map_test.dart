import 'dart:math' as math;

import 'package:fact_app/core/widgets/step_sheet.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_walk.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/features/tours/presentation/tour_dots.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/features/tours/presentation/tour_pin.dart';
import 'package:fact_app/features/tours/presentation/widgets/tour_flag.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/app_fonts.dart';
import '../fake_tour_walks.dart';
import '../tour_answers.dart';
import '../tour_fixtures.dart';
import 'tour_harness.dart';

/// Was beim Einrichten auf der Karte liegt und wohin sie fährt (P133).
void main() {
  late TourHarness phone;

  setUpAll(loadAppFonts);
  setUp(() {
    phone = TourHarness();
    phone.firstFix = phone.fixAt(0);
  });

  const Duration change = Duration(milliseconds: 400);

  Future<void> go(WidgetTester tester, void Function() step) async {
    step();
    await tester.pump();
    await tester.pump(change);
  }

  /// Lässt die Bilder zeichnen, das geschieht außerhalb der Testuhr.
  Future<void> paint(WidgetTester tester) async {
    for (int i = 0; i < 25; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  MapOverlay dots() => phone.map.overlays[tourDotsOverlayId]!;

  Set<String> idsIn(String state) => <String>{
    for (final MapOverlayPoint point in dots().points)
      if (point.state == state) point.id,
  };

  List<MapOverlayPoint> me() =>
      phone.map.overlays[tourMeOverlayId]?.points ?? const <MapOverlayPoint>[];

  MapCameraOneShot lastTrip() =>
      phone.map.intents.whereType<MapCameraOneShot>().last;

  /// Wo [at] nach der letzten Fahrt auf dem Bildschirm liegt, nach der
  /// Mercator-Formel und nicht nach der Näherung der App.
  Offset onScreen(MapPosition at) {
    final MapCameraChange view = lastTrip().change;
    final double world = 512 * math.pow(2, view.zoom!).toDouble();
    Offset project(MapPosition p) {
      final double phi = p.latitude * math.pi / 180;
      return Offset(
        (p.longitude + 180) / 360 * world,
        (0.5 - math.log(math.tan(math.pi / 4 + phi / 2)) / (2 * math.pi)) *
            world,
      );
    }

    final MapViewport screen = phone.map.viewport!;
    return Offset(screen.widthInScreenPixels / 2, screen.focusYInScreenPixels) +
        project(at) -
        project(view.center!);
  }

  double sheetTop(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(StepSheet.surfaceKey)).dy;

  void expectInFreeStrip(WidgetTester tester, MapPosition at) {
    final Offset spot = onScreen(at);
    expect(
      spot.dx,
      inInclusiveRange(0, phone.map.viewport!.widthInScreenPixels),
    );
    // Unter dem Umschalter, über dem Blatt.
    expect(spot.dy, inInclusiveRange(47 + 104, sheetTop(tester)));
  }

  group('G1: Punkte', () {
    testWidgets(
      'jede freie Geschichte der Stadt, gewählte groß, andere klein',
      (tester) async {
        phone
          ..facts = (() async => <Fact>[
            factAt(1, north: 100),
            factAt(2, north: 200, categoryId: 'myth'),
            factAt(3, north: 300),
            factAt(4, north: 400),
          ])
          ..collected = <Fact>[factAt(4)].map((Fact f) => f.id).toList();
        await phone.pump(tester);
        await paint(tester);
        // Nichts gewählt heißt alles.
        expect(idsIn('chosen'), <String>{'1', '2', '3'});
        expect(me(), hasLength(1));
        await go(tester, () => phone.planning.toggleTopic(FactTopic.myth));
        await paint(tester);
        expect(idsIn('chosen'), <String>{'2'});
        expect(idsIn('other'), <String>{'1', '3'});
        // Die gewählten liegen obenauf.
        expect(
          dots().points.map((MapOverlayPoint p) => p.id).toList().indexOf('2'),
          2,
        );
        await go(tester, () => phone.planning.toggleTopic(FactTopic.myth));
        await paint(tester);
        expect(idsIn('chosen'), <String>{'1', '2', '3'});
        // Jedes Bild ist angemeldet, sonst bliebe der Punkt unsichtbar.
        expect(
          phone.map.images,
          containsAll(
            dots().points.map((MapOverlayPoint p) => p.styleId).toSet(),
          ),
        );
      },
    );

    testWidgets('kein Punkt ist antippbar', (tester) async {
      await phone.pump(tester);
      await paint(tester);
      final TourPlanning before = phone.container.read(tourPlanningProvider);
      phone.map.tap(
        const MapOverlayPointTap(
          overlayId: tourDotsOverlayId,
          pointId: '1',
          position: MapPosition(latitude: 0, longitude: 0),
        ),
      );
      await tester.pump(change);
      expect(phone.container.read(tourPlanningProvider), same(before));
    });

    testWidgets('ist der Standort ungenau, fehlt der schwarze Punkt', (
      tester,
    ) async {
      phone.firstFix = phone.fixAt(0, accuracy: 101);
      await phone.pump(tester);
      await paint(tester);
      expect(me(), isEmpty);
    });

    testWidgets('wer geht, schickt nicht die ganze Stadt noch einmal', (
      tester,
    ) async {
      await phone.pump(tester);
      await paint(tester);
      final MapOverlay before = dots();
      final MapPosition here = me().single.position;
      await phone.locate(tester, phone.fixAt(30));
      await paint(tester);
      expect(dots(), same(before));
      expect(me().single.position, isNot(here));
      // Der eigene Punkt liegt obenauf, gleich welcher zuerst kam.
      expect(before.below, tourMeOverlayId);
    });

    testWidgets('mit der Route sind sie weg, danach ist alles aufgeräumt', (
      tester,
    ) async {
      await phone.pump(tester);
      await go(tester, phone.planning.answerAll);
      await paint(tester);
      expect(idsIn('chosen'), isEmpty);
      expect(phone.map.overlays, contains(tourStopsOverlayId));
      expect(phone.map.lines, contains(tourRouteLineId));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(phone.map.overlays, isEmpty);
      expect(phone.map.lines, isEmpty);
      // Und die Karte folgt wieder.
      expect(lastTrip().resumesFollow, isTrue);
    });
  });

  group('Fahrten', () {
    testWidgets('G2: eine Geschichte in 40 km verkleinert die Stadt nicht', (
      tester,
    ) async {
      final List<Fact> city = referenceFacts(99, 2000, seed: 7);
      phone.facts = () async => <Fact>[...city, factAt(100, north: 40000)];
      await phone.pump(tester);
      final int visible = city
          .map((Fact fact) => onScreen(tourStopPosition(fact)))
          .where(
            (Offset at) =>
                at.dx >= 0 &&
                at.dx <= 390 &&
                at.dy >= 151 &&
                at.dy <= sheetTop(tester),
          )
          .length;
      expect(visible, greaterThanOrEqualTo(90));
      // Vier Kilometer auf dem freien Streifen, nicht vierzig.
      expect(lastTrip().change.zoom, greaterThan(11));
    });

    testWidgets('bei der Startfrage geht es zum eigenen Standort', (
      tester,
    ) async {
      phone.firstFix = phone.fixAt(1500, east: 800);
      await phone.pump(tester);
      final double city = lastTrip().change.zoom!;
      await go(tester, phone.planning.next);
      expectInFreeStrip(tester, phone.firstFix!.position);
      expect(lastTrip().change.zoom, greaterThan(city));
      expect(onScreen(phone.firstFix!.position).dx, closeTo(195, 1));
    });

    testWidgets('wer weit weg ist, sieht die Stadt und nicht sein Sofa', (
      tester,
    ) async {
      phone.firstFix = phone.fixAt(300000);
      await phone.pump(tester);
      await go(tester, phone.planning.next);
      expectInFreeStrip(tester, tourStopPosition(factAt(1)));
    });

    for (final Size size in const <Size>[Size(390, 844), Size(375, 640)]) {
      testWidgets(
        'ab der Zeitfrage liegt die Route frei, ${size.height} hoch',
        (tester) async {
          await phone.pump(tester, size: size);
          await go(tester, phone.planning.next);
          await go(tester, phone.planning.chooseOwn);
          await go(tester, phone.planning.next);
          for (final Fact stop in (phone.state! as TourProposed).plan.stops) {
            expectInFreeStrip(tester, tourStopPosition(stop));
          }
        },
      );
    }

    testWidgets('Schrift 3,0 auf 320: über dem Blatt bleibt die Stadt', (
      tester,
    ) async {
      await phone.pump(tester, size: const Size(320, 568), textScale: 3);
      final double sheet = sheetTop(tester);
      final Iterable<Offset> city = referenceFacts(
        300,
        2500,
        seed: 7,
      ).map((Fact fact) => onScreen(tourStopPosition(fact)));
      expect(
        city.where((Offset at) => at.dy >= 0 && at.dy <= sheet).length,
        greaterThanOrEqualTo(270),
      );
    });

    testWidgets('verschiebt jemand die Karte, bleibt sie so stehen', (
      tester,
    ) async {
      await phone.pump(tester);
      final int trips = phone.map.intents.length;
      await go(tester, () => phone.planning.toggleTopic(FactTopic.myth));
      await phone.locate(tester, phone.fixAt(20));
      await tester.pump(change);
      expect(phone.map.intents, hasLength(trips));
    });

    for (final bool stillness in <bool>[false, true]) {
      testWidgets('K7: die Karte ${stillness ? 'springt' : 'fliegt'}', (
        tester,
      ) async {
        await phone.pump(tester, stillness: stillness);
        expect(
          lastTrip().motion,
          stillness ? isA<MapCameraImmediate>() : isA<MapCameraAnimated>(),
        );
      });
    }
  });

  group('Route', () {
    List<MapPosition> line() =>
        phone.map.lines[tourRouteLineId]!.segments.single;

    testWidgets('sie wächst ab der Stelle, an der sie sich ändert', (
      tester,
    ) async {
      await phone.pump(tester);
      await go(tester, phone.planning.next);
      await go(tester, phone.planning.chooseOwn);
      final List<MapPosition> before = line();
      expect(before.first, before.last);
      phone.planning
        ..setMinutes(120)
        ..finishMinutes();
      final Set<int> lengths = <int>{};
      late List<MapPosition> partly;
      for (int i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        lengths.add(line().length);
        if (i == 1) {
          partly = line();
        }
      }
      await tester.pump(change);
      final List<MapPosition> after = line();
      expect(after.length, greaterThan(before.length));
      // Unterwegs endet sie irgendwo auf dem neuen Weg, nicht am Start.
      expect(partly.last, isNot(partly.first));
      expect(after, containsAllInOrder(partly.take(partly.length - 1)));
      expect(lengths.length, greaterThan(2));
    });

    testWidgets('weniger Bewegung: sie steht sofort ganz da', (tester) async {
      await phone.pump(tester, stillness: true);
      phone.planning
        ..next()
        ..chooseOwn();
      await tester.pump();
      expect(line().first, line().last);
    });

    testWidgets('K1: Fahne, dann die Nummern in ihrer Reihenfolge', (
      tester,
    ) async {
      await phone.pump(tester);
      await go(tester, phone.planning.answerAll);
      await paint(tester);
      final List<MapOverlayPoint> marks =
          phone.map.overlays[tourStopsOverlayId]!.points;
      expect(marks.map((MapOverlayPoint p) => p.id), <String>[
        'start',
        for (final Fact stop in (phone.state! as TourProposed).plan.stops)
          '${stop.id.value}',
      ]);
      expect(
        phone.map.images,
        containsAll(marks.map((MapOverlayPoint p) => p.styleId)),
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
      await phone.pump(tester);
      await go(tester, phone.planning.answerAll);
      await paint(tester);
      final Map<String, String> looks = <String, String>{
        for (final MapOverlayPoint point
            in phone.map.overlays[tourStopsOverlayId]!.points)
          point.id: point.styleId,
      };
      expect(looks['start'], contains('.left.'));
      expect(looks['1'], contains('.right.'));
      expect(looks['2'], contains('.onSpot.'));
    });

    testWidgets('eine Nummer angetippt zeigt Zeile und Ort des Stopps', (
      tester,
    ) async {
      await phone.pump(tester);
      await go(tester, phone.planning.answerAll);
      final Fact stop = (phone.state! as TourProposed).plan.stops[2];
      final MapOverlayPointTap number = MapOverlayPointTap(
        overlayId: tourStopsOverlayId,
        pointId: '${stop.id.value}',
        position: tourStopPosition(stop),
      );
      // In der Übersicht gibt es keine Zeile dazu.
      phone.map.tap(number);
      await tester.pump(change);
      expect(phone.container.read(tourPlanningProvider).focus, isNull);
      await go(tester, () => phone.planning.edit(TourStep.stops));
      phone.map.tap(number);
      await tester.pump(change);
      await tester.pump(change);
      expect(phone.container.read(tourPlanningProvider).focus, stop.id);
      expect(onScreen(tourStopPosition(stop)).dx, closeTo(195, 1));
      expectInFreeStrip(tester, tourStopPosition(stop));
    });
  });

  group('der echte Weg (P142)', () {
    late FakeTourWalks server;
    late List<MapPosition> streets;
    setUp(() {
      phone
        ..walks = server = FakeTourWalks()
        ..facts = () async => <Fact>[
          for (int i = 1; i <= 4; i++) factAt(i, north: i * 200),
        ];
      // Weit im Westen herum.
      streets = <MapPosition>[
        for (final (double north, double west) in const <(double, double)>[
          (0, 700),
          (400, 900),
          (800, 700),
        ])
          tourStopPosition(factAt(1, north: north, east: -west)),
      ];
    });

    List<MapPosition> line() =>
        phone.map.lines[tourRouteLineId]!.segments.single;

    for (final Size size in const <Size>[Size(390, 844), Size(375, 640)]) {
      testWidgets('die Linie folgt ihm, und er liegt frei, ${size.height} '
          'hoch', (tester) async {
        await phone.pump(tester, size: size);
        await go(tester, phone.planning.answerAll);
        final TourPlan plan = (phone.state! as TourProposed).plan;
        expect(line(), plan.ring);
        await tester.pump(tourWalkPause);
        server.calls.single.answer(streets);
        await tester.pump();
        // In einem Zug, die Linie wächst nicht noch einmal.
        await tester.pump();
        expect(line(), <MapPosition>[
          plan.start.position,
          ...streets,
          plan.start.position,
        ]);
        await tester.pump(change);
        for (final MapPosition at in <MapPosition>[...streets, ...plan.ring]) {
          expectInFreeStrip(tester, at);
        }
        expect(lastTrip().keepsPitch, isTrue);
        // Bei der Zeitfrage gilt wieder die Schätzung.
        await go(tester, () => phone.planning.edit(TourStep.minutes));
        expect(line(), plan.ring);
        await go(tester, phone.planning.back);
        expect(line(), hasLength(streets.length + 2));
        expect(server.calls, hasLength(1));
      });
    }

    testWidgets('liegt er schon im Bild, bleibt die Karte stehen', (
      tester,
    ) async {
      await phone.pump(tester);
      await go(tester, phone.planning.answerAll);
      await tester.pump(tourWalkPause);
      final int trips = phone.map.intents.length;
      final List<MapPosition> ring = (phone.state! as TourProposed).plan.ring;
      server.calls.single.answer(<MapPosition>[ring[1], ...ring]);
      await tester.pump();
      await tester.pump(change);
      expect(line(), hasLength(ring.length + 3));
      expect(phone.map.intents, hasLength(trips));
    });
  });

  testWidgets('beim Einrichten bleibt die Karte flach, danach nicht (E-750)', (
    tester,
  ) async {
    phone.firstFix = null;
    await phone.pump(tester);
    await go(tester, phone.planning.next);
    expect(
      phone.map.intents.whereType<MapCameraOneShot>(),
      everyElement(
        isA<MapCameraOneShot>()
            .having((it) => it.keepsPitch, 'keepsPitch', isTrue)
            .having((it) => it.change.pitch, 'pitch', 0),
      ),
    );

    phone.isPlanning.value = false;
    await tester.pumpAndSettle();
    // Ohne Standort bleibt sie stehen und bekommt nur ihre Neigung zurück.
    expect(lastTrip().keepsPitch, isFalse);
    expect(lastTrip().change, const MapCameraChange());
  });

  testWidgets('schnell zu und wieder auf: die Karte fährt zur Stadt', (
    tester,
  ) async {
    await phone.pump(tester);
    phone.isPlanning.value = false;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(lastTrip().resumesFollow, isTrue);
    phone.isPlanning.value = true;
    await tester.pump();
    await tester.pump(change);
    expect(lastTrip().resumesFollow, isFalse);
    expectInFreeStrip(tester, tourStopPosition(factAt(1)));
  });

  group('Nadel', () {
    Future<void> open(WidgetTester tester, {bool stillness = false}) async {
      await phone.pump(
        tester,
        stillness: stillness,
        pinMap: const ColoredBox(key: Key('pin-map'), color: Colors.green),
      );
      await go(tester, phone.planning.next);
      await go(tester, phone.planning.openSearch);
      await go(tester, phone.planning.openPin);
      await tester.pump(change);
      phone.pin!.handleDrawn();
      await tester.pump();
      await tester.pump(change);
    }

    double shown(WidgetTester tester) => tester
        .widget<AnimatedOpacity>(
          find.ancestor(
            of: find.byKey(const Key('pin-map')),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;

    testWidgets('ihre Karte erscheint erst, wenn sie gezeichnet hat (P146)', (
      tester,
    ) async {
      await phone.pump(
        tester,
        pinMap: const ColoredBox(key: Key('pin-map'), color: Colors.green),
      );
      await go(tester, phone.planning.next);
      await go(tester, phone.planning.openSearch);
      await go(tester, phone.planning.openPin);
      await tester.pump(change);
      // Die Kamera steht, die Fläche ist aber noch leer.
      phone.pin!.handleIdle();
      await tester.pump(const Duration(seconds: 2));
      expect(shown(tester), 0);
      phone.pin!.handleDrawn();
      await tester.pump();
      await tester.pump();
      expect(shown(tester), 1);
    });

    testWidgets('meldet sie sich nie, erscheint sie trotzdem', (tester) async {
      await phone.pump(
        tester,
        pinMap: const ColoredBox(key: Key('pin-map'), color: Colors.green),
      );
      await go(tester, phone.planning.next);
      await go(tester, phone.planning.openSearch);
      await go(tester, phone.planning.openPin);
      await tester.pump(change);
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(shown(tester), 1);
    });

    testWidgets('die Fahne steht mitten in der freien Karte', (tester) async {
      await open(tester);
      final Rect map = tester.getRect(find.byKey(const Key('pin-map')));
      final Rect flag = tester.getRect(find.byType(TourFlag));
      expect(flag.center.dx, map.center.dx);
      expect(flag.bottom, closeTo(map.center.dy, 0.6));
      expect(flag.top, greaterThan(151));
      expect(flag.bottom, lessThan(sheetTop(tester) - 20));
    });

    testWidgets('die Hauptkarte dahinter zeigt dieselbe Stelle', (
      tester,
    ) async {
      await open(tester);
      final MapPosition there = tourStopPosition(factAt(1, north: 700));
      phone.pin!
        ..handleMove(
          MapCameraView(center: there, zoom: 16.5, bearing: 0, pitch: 0),
        )
        ..handleIdle();
      await tester.pump();
      final Offset tip = tester
          .getRect(find.byKey(const Key('pin-map')))
          .center;
      expect(onScreen(there).dx, closeTo(tip.dx, 0.5));
      expect(onScreen(there).dy, closeTo(tip.dy, 0.5));
      expect(lastTrip().motion, isA<MapCameraImmediate>());
    });

    testWidgets('eine Vorlesehilfe schiebt die Karte in vier Richtungen', (
      tester,
    ) async {
      await open(tester);
      final Finder map = find.bySemanticsLabel('Karte rund um deinen Start');
      expect(map, findsOneWidget);
      final MapPosition before = phone.pin!.view.center;
      final Map<CustomSemanticsAction, VoidCallback> steps = tester
          .widget<Semantics>(find.byKey(TourPin.mapKey))
          .properties
          .customSemanticsActions!;
      expect(steps, hasLength(4));
      expect(steps.keys.first.label, contains('m'));
      steps.values.first();
      await tester.pump();
      expect(phone.pin!.view.center.latitude, greaterThan(before.latitude));
      steps.values.elementAt(1)();
      await tester.pump();
      expect(phone.pin!.view.center.longitude, greaterThan(before.longitude));
    });

    testWidgets('der Satz folgt der Karte, „Hier starten“ nimmt die Stelle', (
      tester,
    ) async {
      await open(tester);
      expect(find.text('Viele Geschichten ringsum'), findsOneWidget);
      final MapPosition there = tourStopPosition(factAt(1, north: 9000));
      phone.pin!
        ..handleMove(
          MapCameraView(center: there, zoom: 16.5, bearing: 0, pitch: 0),
        )
        ..handleIdle();
      await tester.pump();
      await tester.pump();
      expect(find.text('Keine Geschichten ringsum'), findsOneWidget);
      await tester.tap(find.text('Hier starten'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(change);
      final TourPlanning wish = phone.container.read(tourPlanningProvider);
      expect(wish.step, TourStep.minutes);
      expect(wish.start!.position, there);
      expect(wish.start!.kind, TourStartKind.mapPoint);
      expect(find.byKey(const Key('pin-map')), findsNothing);
    });
  });

  testWidgets('die Karte sagt einen Satz, die Punkte sagen nichts', (
    tester,
  ) async {
    await phone.pump(tester);
    expect(
      find.bySemanticsLabel('Karte mit den Geschichten der Stadt'),
      findsOneWidget,
    );
    // Er liegt nur auf der freien Karte, nicht über Umschalter und Blatt.
    final Rect spoken = tester.getRect(
      find.bySemanticsLabel('Karte mit den Geschichten der Stadt'),
    );
    expect(spoken.top, 47 + 104);
    expect(spoken.bottom, closeTo(sheetTop(tester), 1));
    await go(tester, phone.planning.answerAll);
    expect(find.bySemanticsLabel('Karte mit deiner Route'), findsOneWidget);
  });

  testWidgets('der Kartennachweis sitzt über dem Blatt', (tester) async {
    await phone.pump(tester);
    for (final void Function() step in <void Function()>[
      () {},
      phone.planning.next,
      phone.planning.openSearch,
      phone.planning.openPin,
    ]) {
      await go(tester, step);
      expect(
        tester.getBottomLeft(find.text('© OpenStreetMap')).dy,
        inInclusiveRange(sheetTop(tester) - 8, sheetTop(tester)),
      );
    }
  });
}
