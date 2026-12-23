import 'dart:async';
import 'dart:convert';

import 'package:fact_app/app/creator/creator_city.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/map/application/map_host_providers.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_host.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/creator/fake_submission_repository.dart';

/// Was die Komposition dem Creator über Städte und Karte sagt (P66, P99).
void main() {
  const City munich = City(
    id: CityId('m'),
    slug: 'muenchen',
    name: 'München',
    countryCode: 'DE',
    center: CityPoint(latitude: 48.1351, longitude: 11.582),
  );
  const City vienna = City(
    id: CityId('w'),
    slug: 'wien',
    name: 'Wien',
    countryCode: 'AT',
    center: CityPoint(latitude: 48.2082, longitude: 16.3738),
  );
  late _Host host;

  Future<ProviderContainer> container({
    CityPoint? lastFix,
    List<City> cities = const <City>[munich, vienna],
    bool offline = false,
  }) async {
    host = _Host();
    addTearDown(host.close);
    final ProviderContainer container = ProviderContainer(
      retry: (int count, Object error) => null,
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        mapHostProvider.overrideWithValue(host),
        cityPositionProvider.overrideWith((ref) => lastFix),
        citiesProvider.overrideWith(
          (ref) => offline ? throw StateError('offline') : cities,
        ),
        creatorCityAtProvider.overrideWith(creatorCityAtOf),
        creatorCitiesKnownProvider.overrideWith(creatorCitiesKnownOf),
        creatorMapStartProvider.overrideWith(creatorMapStartOf),
      ],
    );
    addTearDown(container.dispose);
    container
      ..listen(creatorMapStartProvider, (_, _) {})
      ..listen(creatorCitiesKnownProvider, (_, _) {});
    try {
      await container.read(citiesProvider.future);
    } on StateError {
      // Der Fall ohne Liste.
    }
    return container;
  }

  MapCameraView start(ProviderContainer c) => c.read(creatorMapStartProvider);

  test('die letzte Ortung geht vor, nah dran', () async {
    final ProviderContainer c = await container(
      lastFix: const CityPoint(latitude: 53.55, longitude: 9.99),
    );
    host.move(vienna.center!);
    expect(start(c).center.latitude, 53.55);
    expect(start(c).zoom, 17);
  });

  test('sonst die Stadt, die die Karte zeigt', () async {
    final ProviderContainer c = await container();
    host.move(const CityPoint(latitude: 48.21, longitude: 16.4));
    expect(start(c).center.latitude, vienna.center!.latitude);
    expect(start(c).center.longitude, vienna.center!.longitude);
  });

  test('der Platzhalter der Karte ist keine Auskunft: ohne Standort beginnt '
      'niemand in München, nur weil FACT dort startet', () async {
    final ProviderContainer c = await container();
    final MapPosition placeholder = MapPage.placeholderCamera.center;
    host.move(
      CityPoint(
        latitude: placeholder.latitude,
        longitude: placeholder.longitude,
      ),
    );
    // Die Mitte zwischen allen Städten, von weit weg.
    expect(start(c).center.longitude, closeTo((11.582 + 16.3738) / 2, 1e-9));
    expect(start(c).zoom, 4);
  });

  test('ohne Städte bleibt die weite Ansicht', () async {
    expect(start(await container(cities: <City>[])), creatorWorldView);
    final ProviderContainer offline = await container(offline: true);
    expect(start(offline), creatorWorldView);
    expect(offline.read(creatorCitiesKnownProvider), isFalse);
  });

  group('Abschicken, bevor die Städteliste da ist (E-279)', () {
    late FakeSubmissionRepository server;
    late List<Completer<List<City>>> loads;

    /// Wie in `bootstrap()`, mit einer Geschichte mitten in München.
    Future<ProviderContainer> written() async {
      server = FakeSubmissionRepository();
      loads = <Completer<List<City>>>[];
      final ProviderContainer c = ProviderContainer(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(),
          ),
          cityRepositoryProvider.overrideWithValue(_Cities(loads)),
          creatorAccountProvider.overrideWithValue('anna'),
          submissionRepositoryProvider.overrideWithValue(server),
          creatorCityAtProvider.overrideWith(creatorCityAtOf),
          creatorCitiesKnownProvider.overrideWith(creatorCitiesKnownOf),
          creatorCitiesLoadProvider.overrideWith(creatorCitiesLoadOf),
        ],
      );
      addTearDown(c.dispose);
      await c
          .read(creatorDraftProvider.notifier)
          .edit(
            (_) => StoryDraft(
              title: 'Titel',
              body: 'x' * 80,
              place: const StoryPlace(latitude: 48.137, longitude: 11.575),
            ),
          );
      return c;
    }

    Future<SubmissionFailureKind?> send(ProviderContainer c) =>
        c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de');

    Object? cityIn(String payload) =>
        (jsonDecode(payload) as Map<String, Object?>)['city_id'];

    test('lädt sie noch, wartet das Senden und nennt München', () async {
      final ProviderContainer c = await written();
      final Future<SubmissionFailureKind?> sending = send(c);
      await pumpEventQueue();
      expect(server.calls, isEmpty);
      expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.sending);
      loads.single.complete(<City>[munich, vienna]);
      expect(await sending, isNull);
      expect(cityIn(server.payloads.single), 'm');
    });

    test('ist sie gescheitert, fragt das Senden sofort noch einmal', () async {
      final ProviderContainer c = await written();
      c.listen(citiesProvider, (_, _) {});
      loads.single.completeError(const CityListUnavailable('offline'));
      await pumpEventQueue();
      expect(c.read(citiesProvider).hasError, isTrue);

      final Future<SubmissionFailureKind?> sending = send(c);
      await pumpEventQueue();
      expect(loads, hasLength(2));
      loads.last.complete(<City>[munich, vienna]);
      expect(await sending, isNull);
      expect(cityIn(server.payloads.single), 'm');
    });

    // `testWidgets` nur wegen seiner gestellten Uhr.
    testWidgets('kommt sie nicht, geht nichts ohne Stadt hinaus, und der '
        'nächste Tipp versucht es wieder', (WidgetTester tester) async {
      final ProviderContainer c = await written();
      SubmissionFailureKind? failure;
      bool isDone = false;
      Future<void> tap() async {
        isDone = false;
        unawaited(
          send(c).then((SubmissionFailureKind? kind) {
            failure = kind;
            isDone = true;
          }),
        );
        await tester.pump();
      }

      await tap();
      await tester.pump(
        creatorCitiesPatience - const Duration(milliseconds: 1),
      );
      expect(isDone, isFalse);
      await tester.pump(const Duration(milliseconds: 1));
      expect(isDone, isTrue);
      expect(failure, SubmissionFailureKind.unavailable);
      expect(server.calls, isEmpty);
      expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.idle);
      expect(c.read(creatorDraftProvider).title, 'Titel');

      await tap();
      loads.last.complete(<City>[munich, vienna]);
      await tester.pump();
      expect(isDone, isTrue);
      expect(failure, isNull);
      expect(cityIn(server.payloads.single), 'm');
      c.dispose();
      await tester.pump();
    });

    test('ohne Netz sagt sie das nach dem einen Versuch, nicht erst nach '
        'fünfzehn Sekunden', () async {
      final ProviderContainer c = await written();
      c.listen(citiesProvider, (_, _) {});
      loads.single.completeError(const CityListUnavailable('offline'));
      await pumpEventQueue();
      SubmissionFailureKind? failure;
      unawaited(send(c).then((SubmissionFailureKind? kind) => failure = kind));
      await pumpEventQueue();
      expect(failure, isNull);
      expect(loads, hasLength(2));
      loads.last.completeError(const CityListUnavailable('offline'));
      await pumpEventQueue();
      expect(failure, SubmissionFailureKind.unavailable);
      expect(server.calls, isEmpty);
      expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.idle);
    });

    test(
      'ist sie da und der Ort weit weg, geht sie ohne Stadt hinaus (D36)',
      () async {
        final ProviderContainer c = await written();
        await c
            .read(creatorDraftProvider.notifier)
            .edit(
              (StoryDraft d) => d.copyWith(
                place: const StoryPlace(latitude: 39.5, longitude: 2.7),
              ),
            );
        final Future<SubmissionFailureKind?> sending = send(c);
        await pumpEventQueue();
        loads.single.complete(<City>[munich, vienna]);
        expect(await sending, isNull);
        expect(cityIn(server.payloads.single), isNull);
      },
    );
  });

  test('die Stadt am Ort, und weit weg keine', () async {
    final ProviderContainer c = await container();
    expect(c.read(creatorCitiesKnownProvider), isTrue);
    expect(c.read(creatorCityAtProvider)(48.2, 11.6)?.cityId, 'm');
    expect(c.read(creatorCityAtProvider)(39.5, 2.7), isNull);
  });
}

/// Ein Server, dessen Städteliste erst kommt, wenn der Test es sagt.
class _Cities implements CityRepository {
  _Cities(this.loads);

  final List<Completer<List<City>>> loads;

  @override
  Future<List<City>> fetchCities() {
    loads.add(Completer<List<City>>());
    return loads.last.future;
  }
}

class _Host implements MapHost {
  final StreamController<MapCameraView> _changes =
      StreamController<MapCameraView>.broadcast(sync: true);

  @override
  Stream<MapCameraView> get cameraChanges => _changes.stream;

  void move(CityPoint center) => _changes.add(
    MapCameraView(
      center: MapPosition(
        latitude: center.latitude,
        longitude: center.longitude,
      ),
      zoom: 14,
      bearing: 0,
      pitch: 0,
    ),
  );

  Future<void> close() => _changes.close();

  @override
  Object? noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('$invocation');
}
