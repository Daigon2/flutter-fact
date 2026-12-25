/// Was beim Planen auf der Karte liegt und wohin sie fährt (P126, R14).
library;

import 'package:fact_app/app/rally/rally_planner_map.dart';
import 'package:fact_app/app/rally/rally_planning_connections.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/rally/application/plan_drafts.dart';
import 'package:fact_app/features/rally/application/plan_facts.dart';
import 'package:fact_app/features/rally/application/rally_planner.dart';
import 'package:fact_app/features/rally/domain/entities/rally_plan.dart';
import 'package:fact_app/features/rally/domain/entities/station_fact.dart';
import 'package:fact_app/features/rally/domain/plan_occasion.dart';
import 'package:fact_app/features/tours/presentation/tour_dots.dart';
import 'package:fact_app/features/tours/presentation/tour_map_layer.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_camera_intent.dart';
import 'package:fact_app/map/domain/map_overlay.dart';
import 'package:fact_app/map/domain/map_overlay_tap.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../features/rally/support/city_facts.dart';
import '../../features/rally/support/planner_phone.dart';
import '../../features/rally/support/rally_page.dart';
import '../../support/recording_map_host.dart';

final List<Fact> _facts = grid(spacing: 170);

final AppStrings _strings = AppStrings.of(AppLanguage.de);

void main() {
  late RecordingMapHost map;
  late ProviderContainer app;

  setUp(() => map = RecordingMapHost());

  RallyPlannerNotifier planner() => app.read(rallyPlannerProvider.notifier);

  Future<void> show(WidgetTester tester, {MapSpotPicker? picker}) async {
    final PlannerPhone phone = await PlannerPhone.of(<PlanFact>[
      for (final Fact fact in _facts) planFactOf(fact, _strings)!,
    ]);
    app = await showRallyWidget(
      tester,
      Material(
        child: RallyPlannerLayers(top: 40, sheetHeight: 400, picker: picker),
      ),
      overrides: <Override>[
        ...phone.overrides,
        mapHostProvider.overrideWithValue(map),
        allFactsProvider.overrideWith((_) async => _facts),
      ],
    );
    app.listen(rallyPlannerProvider, (_, _) {});
    await app.read(allFactsProvider.future);
    await planner().open();
    await tester.pumpAndSettle();
  }

  /// Lässt die Bilder zeichnen, das geschieht außerhalb der Testuhr.
  Future<void> paint(WidgetTester tester) async {
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  List<String> marks() => <String>[
    for (final MapOverlayPoint point
        in map.overlays[tourStopsOverlayId]?.points ??
            const <MapOverlayPoint>[])
      point.id,
  ];

  int dots() => map.overlays[tourDotsOverlayId]?.points.length ?? 0;

  double zoom() => map.intents.whereType<MapCameraOneShot>().last.change.zoom!;

  RallyPlan plan() => app
      .read(planDraftProvider(app.read(rallyPlannerProvider).key))!
      .draft
      .plan;

  Future<void> toOverview(WidgetTester tester) async {
    planner()
      ..chooseOccasion(PlanOccasion.justSo, titleOf: plainTitleOf)
      ..next()
      ..choosePlace(const OwnPlace(home, name: 'Hofgarten'))
      ..next()
      ..next();
    await tester.pump();
    await paint(tester);
  }

  testWidgets('Erst alle Geschichten der Stadt, dann der Treffpunkt, dann der '
      'Weg', (WidgetTester tester) async {
    await show(tester);
    await paint(tester);
    expect(dots(), _facts.length);
    expect(marks(), isEmpty);
    final double city = zoom();

    planner()
      ..chooseOccasion(PlanOccasion.justSo, titleOf: plainTitleOf)
      ..next()
      ..choosePlace(const OwnPlace(home, name: 'Hofgarten'));
    await tester.pump();
    await paint(tester);
    expect(marks(), <String>['start']);
    expect(dots(), _facts.length);
    expect(zoom(), isNot(city));
    // Die leere Ebene der Fahne steht oft zuerst, dann lägen die Punkte auf
    // ihr (P146).
    expect(map.overlays[tourDotsOverlayId]!.below, tourStopsOverlayId);

    planner().next();
    await tester.pump();
    await paint(tester);
    expect(dots(), 0);
    expect(marks(), <String>[
      'start',
      for (int no = 1; no <= plan().stations.length; no++) '$no',
    ]);
    expect(map.lines[tourRouteLineId], isNotNull);
  });

  testWidgets(
    'Die Karte braucht länger als das Blatt: Sie fährt, sobald sie da '
    'ist (P146)',
    (WidgetTester tester) async {
      final MapCameraView late = map.camera!;
      map.camera = null;
      await show(tester);
      await paint(tester);
      // Ohne Karte verfiele die Fahrt.
      expect(map.intents, isEmpty);

      map.look(late);
      await tester.pump();
      await tester.pump();
      expect(map.intents.whereType<MapCameraOneShot>(), hasLength(1));

      map.look(late);
      await tester.pump();
      await tester.pump();
      expect(map.intents, hasLength(1));
    },
  );

  testWidgets('Eine Nummer führt zu ihrer Station, und die Karte fährt hin', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await toOverview(tester);
    final double route = zoom();
    map.tap(
      MapOverlayPointTap(
        overlayId: tourStopsOverlayId,
        pointId: '2',
        position: map.camera!.center,
      ),
    );
    await tester.pump();
    await paint(tester);
    expect(app.read(rallyPlannerProvider).step, PlannerStep.station);
    expect(app.read(rallyPlannerProvider).station, 2);
    expect(zoom(), greaterThan(route));
  });

  testWidgets('Der Vorleser hört, was auf der Karte zu sehen ist, und nur '
      'einmal (P146)', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final MapSpotPicker picker = MapSpotPicker(map.camera!);
    addTearDown(picker.dispose);
    List<String> spoken() => <String>[
      for (final String label in <String>[
        'Karte mit den Geschichten der Stadt',
        'Karte rund um euren Treffpunkt',
        'Karte rund um deinen Start',
        'Karte rund um die Station',
        'Karte mit euren Stationen',
      ])
        for (final Element _ in find.bySemanticsLabel(label).evaluate()) label,
    ];
    await show(tester, picker: picker);
    planner()
      ..chooseOccasion(PlanOccasion.justSo, titleOf: plainTitleOf)
      ..next();
    await tester.pump();
    expect(app.read(rallyPlannerProvider).step, PlannerStep.place);
    // Noch gibt es keinen Treffpunkt.
    expect(spoken(), contains('Karte mit den Geschichten der Stadt'));

    planner().show(PlannerStep.pin);
    await tester.pump();
    expect(spoken(), <String>['Karte rund um euren Treffpunkt']);
    planner().show(PlannerStep.spot);
    await tester.pump();
    expect(spoken(), <String>['Karte rund um die Station']);
    await tester.pump(const Duration(seconds: 5));
    handle.dispose();
  });

  testWidgets('Beim Dazunehmen liegen die Orte zur Wahl als Punkte dabei', (
    WidgetTester tester,
  ) async {
    await show(tester);
    await toOverview(tester);
    planner().show(PlannerStep.add);
    await tester.pump();
    await paint(tester);
    expect(dots(), inInclusiveRange(1, 8));
    expect(marks().length, plan().stations.length + 1);
  });

  group('Was der Planer von den Fakten erfährt', () {
    test('J260: Ohne Ortsnamen steht die Kategorie da, nie der Titel', () {
      final Fact fact = place(1);
      final PlanFact withPlace = planFactOf(fact, _strings)!;
      expect(withPlace.station.place, 'Ort 1');
      final PlanFact without = planFactOf(
        Fact(
          id: fact.id,
          content: const FactText(title: 'Fakt 1'),
          coordinates: fact.coordinates,
          city: fact.city,
          puzzles: fact.puzzles,
        ),
        _strings,
      )!;
      expect(without.station.place, isNot(contains('Fakt')));
      expect(without.station.place, isNotEmpty);
    });

    test('Bekannte Orte: viel ringsum zuerst, nie zwei dicht beieinander', () {
      final List<StationFact> stations = <StationFact>[
        for (final Fact fact in _facts) planFactOf(fact, _strings)!.station,
      ];
      OwnPlace spot(String name, double north) =>
          OwnPlace(away(north: north), name: name);
      final List<OwnPlace> best = meetingPlaces(<OwnPlace>[
        spot('am Rand', 900),
        spot('mitten drin', 0),
        spot('gleich daneben', 100),
        spot('weit weg', 9000),
      ], stations);
      expect(
        <String>[for (final OwnPlace p in best) p.name],
        <String>['mitten drin', 'am Rand'],
      );
    });
  });
}
