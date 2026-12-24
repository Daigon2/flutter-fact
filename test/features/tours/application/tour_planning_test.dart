import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_topic.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planner.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tour_answers.dart';
import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';

/// Von Frage zu Frage bis zum Vorschlag (P133), die Regeln ohne Oberfläche.
void main() {
  late DateTime now;
  late List<Fact> facts;

  setUp(() {
    now = tourStartedAt;
    facts = referenceFacts(300, 2500, seed: 7);
  });

  TourFix fixAt(double north, {double accuracy = 12}) => TourFix(
    position: MapPosition(
      latitude: centerLatitude + north / metersPerDegree,
      longitude: centerLongitude,
    ),
    accuracyInMeters: accuracy,
    measuredAt: now,
  );

  ProviderContainer build({TourFix? fix}) {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        tourClockProvider.overrideWithValue(() => now),
        _fix.overrideWith(() => _Fix(fix ?? fixAt(0))),
        tourFixProvider.overrideWith((ref) => ref.watch(_fix)),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(),
        ),
        allFactsProvider.overrideWith(
          (ref) async => <Fact>[
            for (final Fact fact in facts) fact.copyWith(city: _munich),
          ],
        ),
        positionCityProvider.overrideWithValue(null),
        currentCityProvider.overrideWithValue(
          const City(id: CityId('stadt-1'), slug: 'muenchen', name: 'München'),
        ),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(activeTourProvider, (_, _) {})
      ..listen(tourPlanningProvider, (_, _) {});
    return container;
  }

  TourPlanningNotifier planning(ProviderContainer container) =>
      container.read(tourPlanningProvider.notifier);

  Future<ProviderContainer> open({TourFix? fix}) async {
    final ProviderContainer container = build(fix: fix);
    await pumpEventQueue();
    planning(container).open();
    return container;
  }

  TourPlanning wish(ProviderContainer container) =>
      container.read(tourPlanningProvider);

  TourPlan plan(ProviderContainer container) =>
      (container.read(activeTourProvider)! as TourProposed).plan;

  test('B1, B2: der eigene Standort gilt bis 100 m und 60 Sekunden', () {
    expect(fixAt(0, accuracy: 100).canStartAt(now), isTrue);
    expect(fixAt(0, accuracy: 101).canStartAt(now), isFalse);
    expect(fixAt(0).canStartAt(now.add(const Duration(seconds: 60))), isTrue);
    expect(fixAt(0).canStartAt(now.add(const Duration(seconds: 61))), isFalse);
  });

  test('B2: ist die Ortung zu ungenau, bleibt es bei der Startfrage', () async {
    final ProviderContainer container = await open(
      fix: fixAt(0, accuracy: 101),
    );
    planning(container)
      ..next()
      ..chooseOwn();
    expect(wish(container).step, TourStep.start);
    expect(container.read(activeTourProvider), isNull);
  });

  test('F1: Lust, Start, Zeit, Übersicht, und überall einmal zurück', () async {
    final ProviderContainer container = await open();
    TourStep step() => wish(container).step;
    planning(container)
      ..open()
      ..toggleTopic(FactTopic.history);
    expect(step(), TourStep.wish);

    planning(container).next();
    expect(step(), TourStep.start);
    planning(container).back();
    expect(step(), TourStep.wish);
    planning(container)
      ..next()
      ..openSearch();
    expect(step(), TourStep.search);
    planning(container).openPin();
    expect(step(), TourStep.pin);
    planning(container).back();
    expect(step(), TourStep.search);
    planning(container).back();
    expect(step(), TourStep.start);

    planning(container).chooseOwn();
    expect(step(), TourStep.minutes);
    planning(container).back();
    expect(step(), TourStep.start);
    planning(container).chooseOwn();
    // Die Route ist schon zu sehen, gespeichert ist noch nichts.
    expect(wish(container).draft, isA<TourPlanned>());
    expect(container.read(activeTourProvider), isNull);

    planning(container).next();
    expect(step(), TourStep.overview);
    expect(plan(container).minutes, 60);
    expect(plan(container).topics, <FactTopic>{FactTopic.history});
    expect(plan(container).start.kind, TourStartKind.own);

    // Den ganzen Weg zurück, ohne im Kreis zu gehen.
    planning(container).back();
    expect(step(), TourStep.minutes);
    planning(container).back();
    expect(step(), TourStep.start);
    planning(container).back();
    expect(step(), TourStep.wish);
    expect(wish(container).topics, <FactTopic>{FactTopic.history});
  });

  test('G8: aus der Übersicht führt jede Zeile hin und zurück', () async {
    final ProviderContainer container = await open();
    planning(container).answerAll();
    final TourPlan before = plan(container);
    for (final TourStep step in <TourStep>[
      TourStep.wish,
      TourStep.start,
      TourStep.minutes,
      TourStep.stops,
    ]) {
      planning(container).edit(step);
      expect(wish(container).step, step);
      planning(container).back();
      expect(wish(container).step, TourStep.overview, reason: step.name);
      if (step != TourStep.start) {
        planning(container)
          ..edit(step)
          ..next();
        expect(wish(container).step, TourStep.overview, reason: step.name);
      }
      expect(plan(container), same(before), reason: step.name);
    }
  });

  test('„Fertig“ plant mit der neuen Antwort, „Zurück“ verwirft sie', () async {
    final ProviderContainer container = await open();
    planning(container)
      ..answerAll()
      ..edit(TourStep.wish)
      ..toggleTopic(FactTopic.myth)
      ..back();
    expect(wish(container).topics, isEmpty);
    expect(plan(container).topics, isEmpty);

    planning(container)
      ..edit(TourStep.wish)
      ..toggleTopic(FactTopic.myth)
      ..next();
    expect(wish(container).step, TourStep.overview);
    expect(plan(container).topics, <FactTopic>{FactTopic.myth});

    planning(container)
      ..edit(TourStep.minutes)
      ..setMinutes(120)
      ..finishMinutes()
      ..next();
    expect(plan(container).minutes, 120);
  });

  test('geht es mit der neuen Antwort nicht, sagt es die Zeitfrage', () async {
    final ProviderContainer container = await open();
    planning(container)
      ..answerAll()
      ..edit(TourStep.start)
      ..choose(
        const TourStart(
          latitude: 48.3,
          longitude: 11.9,
          kind: TourStartKind.search,
        ),
        name: 'Feld',
      );
    expect(wish(container).step, TourStep.minutes);
    expect(wish(container).draft, const TooFewStories(found: 0));
    // Weiter geht es so nicht, zurück schon, mit dem alten Startpunkt.
    planning(container).next();
    expect(wish(container).step, TourStep.minutes);
    planning(container).back();
    expect(wish(container).step, TourStep.overview);
    expect(wish(container).start!.kind, TourStartKind.own);
    expect(plan(container).start.kind, TourStartKind.own);
  });

  test('B4: 40 Minuten reichen nicht, 60 schon', () async {
    facts = <Fact>[for (int n = 1; n <= 4; n++) factAt(n, north: 330.0 * n)];
    final ProviderContainer container = await open();
    planning(container)
      ..next()
      ..chooseOwn()
      ..setMinutes(40)
      ..finishMinutes();
    // Bis zum dritten und zurück: 1980 m Luftlinie und drei Stopps, 56 Minuten.
    expect(
      wish(container).draft,
      const TooFewStories(found: 2, enoughFromMinutes: 60),
    );
    planning(container).next();
    expect(wish(container).step, TourStep.minutes);
    expect(container.read(activeTourProvider), isNull);

    planning(container)
      ..setMinutes(60)
      ..finishMinutes()
      ..next();
    expect(plan(container).minutes, 60);
  });

  test('die Zeit bleibt zwischen 40 und 240 Minuten', () async {
    final ProviderContainer container = await open();
    planning(container).setMinutes(20);
    expect(wish(container).minutes, 40);
    planning(container).setMinutes(250);
    expect(wish(container).minutes, 240);
  });

  testWidgets('G4: ziehen rechnet höchstens neunmal und schreibt nichts', (
    tester,
  ) async {
    final ProviderContainer container = build();
    await tester.pump();
    planning(container)
      ..next()
      ..chooseOwn()
      ..setMinutes(40)
      ..finishMinutes();
    final List<TourProposal> computed = <TourProposal>[];
    container.listen(
      tourPlanningProvider.select((TourPlanning wish) => wish.draft),
      (_, TourProposal? draft) {
        if (draft != null) {
          computed.add(draft);
        }
      },
    );
    final List<ActiveTour?> written = <ActiveTour?>[];
    container.listen(activeTourProvider, (_, ActiveTour? t) => written.add(t));

    // 21 Zehner in einer Sekunde.
    for (int minutes = 40; minutes <= 240; minutes += 10) {
      planning(container).setMinutes(minutes);
      expect(wish(container).minutes, minutes);
      await tester.pump(const Duration(milliseconds: 50));
    }
    planning(container).finishMinutes();
    await tester.pump(const Duration(seconds: 1));

    expect(computed.length, inInclusiveRange(5, 9));
    expect((computed.last as TourPlanned).plan.minutes, 240);
    expect(written, isEmpty);
    planning(container).next();
    expect(written, hasLength(1));
    expect(plan(container).minutes, 240);
  });

  test('ein gespeicherter Vorschlag mit 30 Minuten gilt weiter', () async {
    final ProviderContainer container = await open();
    container
        .read(activeTourProvider.notifier)
        .propose(
          TourPlan(start: center, minutes: 30, stops: facts.sublist(0, 3)),
        );
    planning(container)
      ..open()
      ..edit(TourStep.minutes)
      ..next();
    expect(plan(container).minutes, 30);
    planning(container)
      ..edit(TourStep.minutes)
      ..setMinutes(40)
      ..finishMinutes()
      ..next();
    expect(plan(container).minutes, 40);
  });

  test('B5: gelaufen und umsortiert, der Vorschlag bleibt', () async {
    final ProviderContainer container = await open();
    planning(container).answerAll();
    final TourPlan before = plan(container);
    container.read(_fix.notifier).set(fixAt(150));
    facts = facts.reversed.toList();
    container.invalidate(allFactsProvider);
    await pumpEventQueue();
    expect(plan(container).stops, before.stops);
    // „Hier“ meint noch dasselbe, also wird auch nichts neu geplant.
    planning(container)
      ..edit(TourStep.start)
      ..chooseOwn();
    expect(plan(container).start, before.start);

    container.read(_fix.notifier).set(fixAt(160));
    planning(container)
      ..edit(TourStep.start)
      ..chooseOwn();
    expect(plan(container).start, fixAt(160).asStart);
  });

  test('lädt die App neu, ändert sich die Route, die entsteht', () async {
    final ProviderContainer container = await open();
    planning(container)
      ..next()
      ..chooseOwn();
    facts = <Fact>[factAt(1, north: 50)];
    container.invalidate(allFactsProvider);
    await pumpEventQueue();
    expect(wish(container).draft, isA<TooFewStories>());
  });

  test('wird die Ortung mittendrin entzogen, bleibt der Start', () async {
    final ProviderContainer container = await open();
    planning(container)
      ..next()
      ..chooseOwn();
    container.read(_fix.notifier).set(null);
    planning(container)
      ..setMinutes(90)
      ..finishMinutes()
      ..next();
    expect(plan(container).start.kind, TourStartKind.own);
    expect(plan(container).minutes, 90);
  });

  test('G10: herausnehmen geht, bis drei Stopps übrig sind', () async {
    facts = <Fact>[for (int n = 1; n <= 4; n++) factAt(n, north: 150.0 * n)];
    final ProviderContainer container = await open();
    planning(container)
      ..answerAll()
      ..edit(TourStep.stops)
      ..remove(const FactId(1))
      ..remove(const FactId(2));
    expect(
      plan(container).stops.map((Fact stop) => stop.id.value).toSet(),
      <int>{2, 3, 4},
    );
    planning(container).next();
    expect(wish(container).step, TourStep.overview);
  });

  test('K12: geänderte Stopps gehen nur auf ein Ja verloren', () async {
    final ProviderContainer container = await open();
    planning(container).answerAll();
    final int stops = plan(container).stops.length;
    planning(container).remove(plan(container).stops.first.id);

    void askForTwoHours() => planning(container)
      ..edit(TourStep.minutes)
      ..setMinutes(120)
      ..finishMinutes()
      ..next();
    for (final void Function() change in <void Function()>[
      () => planning(container)
        ..edit(TourStep.wish)
        ..toggleTopic(FactTopic.myth)
        ..next(),
      () => planning(container)
        ..edit(TourStep.start)
        ..choose(tourStartSpotsForCity(_munich)[1].start),
      askForTwoHours,
    ]) {
      change();
      expect(wish(container).asked, isNotNull);
      expect(plan(container).stops, hasLength(stops - 1));
      planning(container).declineAsked();
      expect(wish(container).asked, isNull);
      expect(wish(container).step, TourStep.overview);
      expect(wish(container).minutes, 60);
      expect(wish(container).topics, isEmpty);
      expect(wish(container).start!.kind, TourStartKind.own);
      expect(plan(container).stops, hasLength(stops - 1));
    }

    askForTwoHours();
    planning(container).acceptAsked();
    expect(wish(container).step, TourStep.overview);
    expect(plan(container).minutes, 120);
    expect(plan(container).stops.length, greaterThan(stops));

    // Danach ist nichts mehr zu verlieren.
    planning(container)
      ..edit(TourStep.minutes)
      ..setMinutes(60)
      ..finishMinutes()
      ..next();
    expect(wish(container).asked, isNull);
    expect(plan(container).minutes, 60);
  });

  group('den Regler nur berührt', () {
    Future<ProviderContainer> withoutFirstStop() async {
      final ProviderContainer container = await open();
      planning(container).answerAll();
      planning(container)
        ..remove(plan(container).stops.first.id)
        ..edit(TourStep.minutes);
      return container;
    }

    test('gestrichene Stopps bleiben gestrichen, ohne Rückfrage', () async {
      final ProviderContainer container = await withoutFirstStop();
      final TourPlan before = plan(container);
      planning(container).finishMinutes();
      expect(wish(container).draft, isNull);
      planning(container).next();
      expect(wish(container).asked, isNull);
      expect(wish(container).step, TourStep.overview);
      expect(plan(container), same(before));
    });

    test('hin und wieder zurück gezogen ist dasselbe', () async {
      final ProviderContainer container = await withoutFirstStop();
      final TourPlan before = plan(container);
      planning(container)
        ..setMinutes(90)
        ..setMinutes(60)
        ..finishMinutes()
        ..next();
      expect(wish(container).asked, isNull);
      expect(plan(container), same(before));
    });

    test('ein alter Vorschlag mit 30 Minuten wird zu 40', () async {
      final ProviderContainer container = await open();
      container
          .read(activeTourProvider.notifier)
          .propose(
            TourPlan(start: center, minutes: 30, stops: facts.sublist(0, 3)),
          );
      planning(container)
        ..open()
        ..edit(TourStep.minutes)
        ..finishMinutes();
      expect(wish(container).minutes, 40);
      planning(container).next();
      expect(plan(container).minutes, 40);
    });
  });

  test('alles gesammelt und nichts mehr da: der Regler holt es nicht '
      'zurück', () async {
    facts = <Fact>[for (int n = 1; n <= 3; n++) factAt(n, north: 200.0 * n)];
    final ProviderContainer container = await open();
    planning(container).answerAll();
    for (final Fact stop in plan(container).stops) {
      await container.read(collectedFactsProvider.notifier).collect(stop.id);
    }
    planning(container).setOff();
    expect(wish(container).step, TourStep.minutes);
    expect(wish(container).draft, isA<TooFewStories>());
    planning(container).finishMinutes();
    expect(wish(container).draft, isA<TooFewStories>());
  });

  test('beim Losgehen schon gesammelt: die Zahl bleibt stehen', () async {
    final ProviderContainer container = await open();
    planning(container).answerAll();
    final List<Fact> stops = plan(container).stops;
    Future<void> collect(Fact stop) =>
        container.read(collectedFactsProvider.notifier).collect(stop.id);
    await collect(stops.first);
    planning(container).setOff();
    expect(wish(container).leftOut, 1);
    await collect(stops.last);
    await pumpEventQueue();
    expect(wish(container).leftOut, 1);
    expect(wish(container).copyWith(minutes: 90).leftOut, 1);
  });

  group('laden Geschichten nach, während „Neu planen?“ offen ist', () {
    for (final TourStep step in <TourStep>[TourStep.wish, TourStep.minutes]) {
      Future<ProviderContainer> asked() async {
        final ProviderContainer container = await open();
        planning(container).answerAll();
        planning(container)
          ..remove(plan(container).stops.first.id)
          ..edit(step);
        if (step == TourStep.wish) {
          planning(container).toggleTopic(FactTopic.myth);
        } else {
          planning(container)
            ..setMinutes(120)
            ..finishMinutes();
        }
        planning(container).next();
        final Fact gone = wish(container).asked!.stops.first;
        facts = <Fact>[
          for (final Fact fact in facts)
            if (fact.id != gone.id) fact,
        ];
        container.invalidate(allFactsProvider);
        await pumpEventQueue();
        return container;
      }

      test('${step.name}: Ja plant mit dem, was da ist', () async {
        final ProviderContainer container = await asked();
        planning(container).acceptAsked();
        expect(wish(container).step, TourStep.overview);
        expect(plan(container).minutes, step == TourStep.wish ? 60 : 120);
        expect(
          facts.map((Fact fact) => fact.id),
          <Matcher>[
            for (final Fact stop in plan(container).stops) contains(stop.id),
          ].reduce(allOf),
        );
      });

      test('${step.name}: Nein behält Stopps und Antworten', () async {
        final ProviderContainer container = await asked();
        planning(container).declineAsked();
        expect(wish(container).step, TourStep.overview);
        expect(wish(container).minutes, 60);
        expect(wish(container).topics, isEmpty);
      });
    }
  });

  test('ein gesuchter Ort behält seinen Namen, bis die App zugeht', () async {
    const TourStart place = TourStart(
      latitude: centerLatitude + 0.004,
      longitude: centerLongitude,
      kind: TourStartKind.search,
    );
    final ProviderContainer container = await open();
    planning(container)
      ..next()
      ..openSearch()
      ..choose(place, name: 'Klenzestraße 1');
    expect(wish(container).step, TourStep.minutes);
    expect(wish(container).startName, 'Klenzestraße 1');
    planning(container).next();
    expect(plan(container).start, place);
    planning(container).open();
    expect(wish(container).startName, 'Klenzestraße 1');
  });

  test('ein gespeicherter Vorschlag geht gleich zur Übersicht auf', () async {
    final ProviderContainer container = await open();
    final TourStart start = tourStartSpotsForCity(_munich).first.start;
    container
        .read(activeTourProvider.notifier)
        .propose(
          TourPlan(
            start: start,
            minutes: 120,
            topics: const <FactTopic>{FactTopic.myth},
            stops: facts.sublist(0, 3),
          ),
        );
    planning(container).open();
    expect(wish(container).minutes, 120);
    expect(wish(container).topics, <FactTopic>{FactTopic.myth});
    expect(wish(container).start, start);
    expect(wish(container).step, TourStep.overview);
  });

  test('F8: zugemacht bei der Zeitfrage, die Antworten bleiben', () async {
    final ProviderContainer container = await open();
    planning(container)
      ..open()
      ..toggleTopic(FactTopic.myth)
      ..next()
      ..chooseOwn()
      ..setMinutes(120)
      ..finishMinutes()
      ..open();
    expect(wish(container).step, TourStep.wish);
    expect(wish(container).topics, <FactTopic>{FactTopic.myth});
    expect(wish(container).minutes, 120);
    expect(wish(container).start!.kind, TourStartKind.own);
  });

  test('ist der Vorschlag weg, geht es bei der ersten Frage weiter', () async {
    final ProviderContainer container = await open();
    planning(container).answerAll();
    container.read(activeTourProvider.notifier).finish();
    await pumpEventQueue();
    expect(wish(container).step, TourStep.wish);
  });

  test(
    'L25: beim Losgehen alles gesammelt, eine neue Route steht da',
    () async {
      final ProviderContainer container = await open();
      planning(container).answerAll();
      final Set<Fact> before = plan(container).stops.toSet();
      for (final Fact stop in before) {
        await container.read(collectedFactsProvider.notifier).collect(stop.id);
      }
      planning(container).setOff();
      expect(wish(container).allWasCollected, isTrue);
      expect(wish(container).step, TourStep.overview);
      expect(plan(container).stops.toSet().intersection(before), isEmpty);
    },
  );
}

const FactCity _munich = FactCity('München');

final NotifierProvider<_Fix, TourFix?> _fix = NotifierProvider<_Fix, TourFix?>(
  () => _Fix(null),
);

class _Fix extends Notifier<TourFix?> {
  _Fix(this._first);
  final TourFix? _first;
  @override
  TourFix? build() => _first;
  void set(TourFix? fix) => state = fix;
}
