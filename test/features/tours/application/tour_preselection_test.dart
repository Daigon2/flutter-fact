import 'dart:async';

import 'package:fact_app/core/preferences/key_value_store.dart';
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
import 'package:fact_app/features/tours/application/generated/highlights.g.dart';
import 'package:fact_app/features/tours/application/tour_first_choice.dart';
import 'package:fact_app/features/tours/application/tour_highlights.dart';
import 'package:fact_app/features/tours/application/tour_plan.dart';
import 'package:fact_app/features/tours/application/tour_planning.dart';
import 'package:fact_app/features/tours/application/tour_position.dart';
import 'package:fact_app/features/tours/data/key_value_active_tour_store.dart';
import 'package:fact_app/features/tours/data/key_value_tour_choice_store.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_choice.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tour_answers.dart';
import '../tour_fixtures.dart';
import '../tour_run_fixtures.dart';

/// Was beim Öffnen schon gewählt ist (P133, Abschnitt 5, P23).
void main() {
  const City munich = City(
    id: CityId('stadt-1'),
    slug: 'muenchen',
    name: 'München',
  );

  late InMemoryKeyValueStore device;
  late DateTime now;
  setUp(() {
    device = InMemoryKeyValueStore();
    now = tourStartedAt;
  });

  /// Highlights in diesen Metern nördlich der Mitte, dazu zwanzig andere
  /// Geschichten.
  List<Fact> storiesAt(List<double> highlights) => <Fact>[
    for (final (int index, double north) in highlights.indexed)
      factAt(index + 1, north: north),
    for (int i = 0; i < 20; i++)
      factAt(
        100 + i,
        north: 130.0 * (i % 5) + 70,
        east: 130.0 * (i ~/ 5) + 70,
        categoryId: i.isEven ? 'geo' : 'hist',
      ),
  ].map((Fact f) => f.copyWith(city: const FactCity('München'))).toList();

  TourFix fixHere() => TourFix(
    position: const MapPosition(
      latitude: centerLatitude,
      longitude: centerLongitude,
    ),
    accuracyInMeters: 12,
    measuredAt: now,
  );

  /// Startet die App neu, das Gerät bleibt dasselbe.
  ProviderContainer start({
    required List<double> highlights,
    FutureOr<List<Fact>> Function()? facts,
    List<FactId> collected = const <FactId>[],
    TourFix? Function()? fix,
    String? account,
  }) {
    final ProviderContainer container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        tourClockProvider.overrideWithValue(() => now),
        _fix.overrideWith(() => _Fix(fix != null ? fix() : fixHere())),
        tourFixProvider.overrideWith((ref) => ref.watch(_fix)),
        tourAccountProvider.overrideWith((ref) => ref.watch(_account)),
        _account.overrideWith(() => _Account(account)),
        activeTourStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueActiveTourStore(device, account: account),
        ),
        tourChoiceStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueTourChoiceStore(device, account: account),
        ),
        tourHighlightRecordsProvider.overrideWithValue(<TourHighlightRecord>[
          for (final double north in highlights) highlightAt(north: north),
        ]),
        allFactsProvider.overrideWith(
          (ref) async => (facts ?? () => storiesAt(highlights))(),
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(collected),
        ),
        _city.overrideWith(() => _City(munich)),
        positionCityProvider.overrideWith((ref) => ref.watch(_city)),
        currentCityProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(activeTourProvider, (_, _) {})
      ..listen(tourPlanningProvider, (_, _) {});
    return container;
  }

  Future<ProviderContainer> opened({
    required List<double> highlights,
    List<FactId> collected = const <FactId>[],
    TourFix? Function()? fix,
    String? account,
  }) async {
    final ProviderContainer container = start(
      highlights: highlights,
      collected: collected,
      fix: fix,
      account: account,
    );
    await pumpEventQueue();
    container.read(tourPlanningProvider.notifier).open();
    return container;
  }

  TourPlanning wish(ProviderContainer container) =>
      container.read(tourPlanningProvider);

  TourPlan plan(ProviderContainer container) =>
      (container.read(activeTourProvider)! as TourProposed).plan;

  test('P23: drei Highlights in 1,5 km sind vorgewählt, zwei nicht', () async {
    expect(
      wish(
        await opened(highlights: <double>[300, 900, 1498, 3000]),
      ).wantsHighlights,
      isTrue,
    );
    final TourPlanning two = wish(
      await opened(highlights: <double>[300, 900, 1530, 3000]),
    );
    expect(two.wantsHighlights, isFalse);
    expect(two.topics, isEmpty);
  });

  test('P23: gesammelte zählen nicht', () async {
    final ProviderContainer container = await opened(
      highlights: <double>[300, 600, 900, 3000, 3300],
      collected: <FactId>[const FactId(1)],
    );
    expect(wish(container).wantsHighlights, isFalse);
  });

  test('P23: ohne brauchbare Ortung zählt die ganze Stadt', () async {
    const List<double> far = <double>[2000, 2500, 3000];
    TourFix fixOf(double accuracy) => TourFix(
      position: const MapPosition(
        latitude: centerLatitude,
        longitude: centerLongitude,
      ),
      accuracyInMeters: accuracy,
      measuredAt: now,
    );
    expect(wish(await opened(highlights: far)).wantsHighlights, isFalse);
    expect(
      wish(await opened(highlights: far, fix: () => null)).wantsHighlights,
      isTrue,
    );
    expect(
      wish(
        await opened(highlights: far, fix: () => fixOf(101)),
      ).wantsHighlights,
      isTrue,
    );
  });

  test('P23: zwei in der ganzen Stadt sind auch ohne Ortung nicht '
      'vorgewählt, aber wählbar', () async {
    final ProviderContainer container = await opened(
      highlights: <double>[300, 600],
      fix: () => null,
    );
    expect(wish(container).wantsHighlights, isFalse);
    expect(container.read(tourOffersHighlightsProvider), isTrue);
  });

  test('P23: beim zweiten Rundgang gilt die letzte Wahl', () async {
    const List<double> near = <double>[300, 600, 900];
    final ProviderContainer first = await opened(highlights: near);
    first.read(tourPlanningProvider.notifier)
      ..toggleHighlights()
      ..toggleTopic(FactTopic.nature)
      ..answerAll();
    expect(plan(first).topics, <FactTopic>{FactTopic.nature});
    first.read(activeTourProvider.notifier).finish();
    await pumpEventQueue();

    final TourPlanning second = wish(await opened(highlights: near));
    expect(second.wantsHighlights, isFalse);
    expect(second.topics, <FactTopic>{FactTopic.nature});
  });

  test(
    'P23: auch ohne Neustart gilt beim nächsten Mal die letzte Wahl',
    () async {
      final ProviderContainer container = await opened(
        highlights: <double>[300, 600, 900],
      );
      container.read(tourPlanningProvider.notifier)
        ..toggleHighlights()
        ..toggleTopic(FactTopic.nature)
        ..answerAll()
        ..setOff();
      container.read(activeTourProvider.notifier).finish();
      container.read(tourPlanningProvider.notifier).open();
      expect(wish(container).wantsHighlights, isFalse);
      expect(wish(container).topics, <FactTopic>{FactTopic.nature});
    },
  );

  test(
    'ein gemerktes Thema ohne freie Geschichte in der Stadt fällt weg',
    () async {
      await KeyValueTourChoiceStore(device).write(
        const TourChoice(
          hasHighlights: false,
          topics: <String>{'nature', 'myth', 'gibt-es-nicht'},
        ),
      );
      expect(wish(await opened(highlights: <double>[300])).topics, <FactTopic>{
        FactTopic.nature,
      });
    },
  );

  test('auch „nichts gewählt“ ist eine letzte Wahl', () async {
    const List<double> near = <double>[300, 600, 900];
    final ProviderContainer first = await opened(highlights: near);
    first.read(tourPlanningProvider.notifier)
      ..toggleHighlights()
      ..answerAll();
    first.read(activeTourProvider.notifier).finish();
    await pumpEventQueue();
    expect(wish(await opened(highlights: near)).wantsHighlights, isFalse);
  });

  test('wer nur wählt und nicht plant, hat noch keine letzte Wahl', () async {
    const List<double> near = <double>[300, 600, 900];
    (await opened(
      highlights: near,
    )).read(tourPlanningProvider.notifier).toggleHighlights();
    await pumpEventQueue();
    expect(wish(await opened(highlights: near)).wantsHighlights, isTrue);
  });

  test('gemerkte Highlights gelten nicht, wo es das Feld nicht gibt', () async {
    final ProviderContainer first = await opened(
      highlights: <double>[300, 600, 900],
    );
    first.read(tourPlanningProvider.notifier).answerAll();
    expect(plan(first).matchingStops, isNotNull);
    first.read(activeTourProvider.notifier).finish();
    await pumpEventQueue();
    expect(wish(await opened(highlights: <double>[])).wantsHighlights, isFalse);
  });

  test('zugemacht und wieder auf: die Antworten bleiben', () async {
    final ProviderContainer container = await opened(
      highlights: <double>[300, 600, 900],
    );
    container.read(tourPlanningProvider.notifier)
      ..toggleHighlights()
      ..open();
    expect(wish(container).wantsHighlights, isFalse);
  });

  test('ist das Feld beim Wiederkommen weg, ist es auch abgewählt', () async {
    final ProviderContainer container = await opened(
      highlights: <double>[300, 600, 900],
    );
    expect(wish(container).wantsHighlights, isTrue);
    for (final (int id, bool isLeft) in <(int, bool)>[
      (1, true),
      (2, true),
      (3, false),
    ]) {
      await container.read(collectedFactsProvider.notifier).collect(FactId(id));
      container.read(tourPlanningProvider.notifier).open();
      expect(wish(container).wantsHighlights, isLeft);
    }
  });

  test('laden die Geschichten noch, kommt die Vorauswahl mit ihnen', () async {
    const List<double> near = <double>[300, 600, 900];
    final Completer<List<Fact>> loading = Completer<List<Fact>>();
    final ProviderContainer container = start(
      highlights: near,
      facts: () => loading.future,
    );
    container.read(tourPlanningProvider.notifier).open();
    await pumpEventQueue();
    expect(wish(container).wantsHighlights, isFalse);
    loading.complete(storiesAt(near));
    await pumpEventQueue();
    expect(wish(container).wantsHighlights, isTrue);
  });

  test('beim Laden schon gewählt: nichts überschreibt es', () async {
    const List<double> near = <double>[300, 600, 900];
    final Completer<List<Fact>> loading = Completer<List<Fact>>();
    final ProviderContainer container = start(
      highlights: near,
      facts: () => loading.future,
    );
    container.read(tourPlanningProvider.notifier)
      ..open()
      ..toggleTopic(FactTopic.nature);
    loading.complete(storiesAt(near));
    await pumpEventQueue();
    expect(wish(container).wantsHighlights, isFalse);
    expect(wish(container).topics, <FactTopic>{FactTopic.nature});
  });

  test(
    'die Highlights gehen in den Plan, in den Speicher und zurück',
    () async {
      const List<double> near = <double>[300, 600, 900];
      final ProviderContainer first = await opened(highlights: near);
      first.read(tourPlanningProvider.notifier).answerAll();
      final TourPlan before = plan(first);
      expect(before.highlights, hasLength(3));
      expect(<int>[
        for (final Fact stop in before.stops) stop.id.value,
      ], containsAll(<int>[1, 2, 3]));
      await pumpEventQueue();

      final ProviderContainer second = await opened(highlights: near);
      expect(wish(second).step, TourStep.overview);
      expect(wish(second).wantsHighlights, isTrue);
      expect(plan(second).highlights, before.highlights);
      expect(plan(second).matchingStops, before.matchingStops);
    },
  );

  group('gewählt wird erst mit offenem Blatt und bekannter Stadt', () {
    for (final bool isOpenFirst in <bool>[false, true]) {
      test('die Stadt kommt nach den Geschichten, das Blatt ist '
          '${isOpenFirst ? 'schon offen' : 'noch zu'}', () async {
        await KeyValueTourChoiceStore(device).write(
          const TourChoice(hasHighlights: false, topics: <String>{'nature'}),
        );
        final ProviderContainer container = start(
          highlights: <double>[300, 600, 900],
        );
        container.read(_city.notifier).set(null);
        final TourPlanningNotifier planning = container.read(
          tourPlanningProvider.notifier,
        );
        if (isOpenFirst) {
          planning.open();
        }
        await pumpEventQueue();
        container.read(_city.notifier).set(munich);
        await pumpEventQueue();
        if (!isOpenFirst) {
          planning.open();
        }
        expect(wish(container).topics, <FactTopic>{FactTopic.nature});
        expect(wish(container).wantsHighlights, isFalse);
      });
    }

    test('die Ortung kommt nach den Geschichten und gilt trotzdem', () async {
      final ProviderContainer container = start(
        highlights: <double>[2000, 2500, 3000],
        fix: () => null,
      );
      await pumpEventQueue();
      container.read(_fix.notifier).set(fixHere());
      container.read(tourPlanningProvider.notifier).open();
      expect(wish(container).wantsHighlights, isFalse);
    });

    for (final bool isClosed in <bool>[true, false]) {
      test('F8: die Karte liegt neben der Stadt, das Blatt ist '
          '${isClosed ? 'zu' : 'offen'}: die Antworten bleiben', () async {
        final ProviderContainer container = await opened(
          highlights: <double>[300, 600, 900],
        );
        final TourPlanningNotifier planning = container.read(
          tourPlanningProvider.notifier,
        )..toggleTopic(FactTopic.nature);
        if (isClosed) {
          planning.close();
        }
        container.read(_city.notifier).set(null);
        await pumpEventQueue();
        planning.open();
        container.read(_city.notifier).set(munich);
        await pumpEventQueue();
        expect(wish(container).topics, <FactTopic>{FactTopic.nature});
        expect(wish(container).wantsHighlights, isTrue);
      });
    }
  });

  test('jedes Konto hat seine letzte Wahl', () async {
    const List<double> near = <double>[300, 600, 900];
    final ProviderContainer container = await opened(
      highlights: near,
      account: 'a',
    );
    container.read(tourPlanningProvider.notifier)
      ..toggleHighlights()
      ..toggleTopic(FactTopic.nature)
      ..answerAll();
    await pumpEventQueue();

    container.read(_account.notifier).set('b');
    await pumpEventQueue();
    container.read(tourPlanningProvider.notifier).open();
    expect(wish(container).topics, isEmpty);
    expect(wish(container).wantsHighlights, isTrue);
  });
}

final NotifierProvider<_Account, String?> _account =
    NotifierProvider<_Account, String?>(() => _Account(null));

final NotifierProvider<_City, City?> _city = NotifierProvider<_City, City?>(
  () => _City(null),
);

class _City extends Notifier<City?> {
  _City(this._first);
  final City? _first;
  @override
  City? build() => _first;
  void set(City? city) => state = city;
}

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

class _Account extends Notifier<String?> {
  _Account(this._first);
  final String? _first;
  @override
  String? build() => _first;
  void set(String? account) => state = account;
}
