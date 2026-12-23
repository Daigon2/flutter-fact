import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/application/generated/city_intros.g.dart';
import 'package:fact_app/features/city/domain/city_intro_seen_store.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Die mitgelieferten Inhalte', () {
    test('zwölf Städte, jede mit Willkommenskarte und vier Geschichten', () {
      expect(cityIntrosBySlug, hasLength(12));
      for (final CityIntro intro in cityIntrosBySlug.values) {
        expect(intro.cards, hasLength(5), reason: intro.slug);
        expect(intro.welcome.chapter, isNull, reason: intro.slug);
        expect(intro.welcome.pictureId, isNotNull, reason: intro.slug);
      }
    });

    test('kein englischer Fließtext ist der deutsche', () {
      for (final CityIntro intro in cityIntrosBySlug.values) {
        for (final CityIntroCard card in intro.cards) {
          expect(card.body.en, isNot(card.body.de), reason: intro.slug);
        }
      }
    });

    test('München, Karte 1: erste Erwähnung statt Gründung, keine Firmen '
        '(P101, J92)', () {
      final CityIntroText body = cityIntroOf('muenchen')!.welcome.body;

      expect(body.de, contains('1158 zum ersten Mal erwähnt'));
      expect(body.en, contains('First mentioned in 1158'));
      for (final String text in <String>[body.de, body.en]) {
        expect(text, isNot(contains('BMW')));
        expect(text, isNot(contains('Siemens')));
      }
      expect(body.de, isNot(contains('Gegründet')));
      expect(body.en, isNot(contains('Founded')));
    });

    test('eine Stadt ohne Intro hat keins', () {
      expect(cityIntroOf('muenchen'), isNotNull);
      expect(cityIntroOf('dachau'), isNull);
    });
  });

  group('Gesehen', () {
    test('merkt sich jede Stadt für sich', () async {
      final InMemoryCityIntroSeenStore store = InMemoryCityIntroSeenStore(
        <String>{'rom'},
      );
      final ProviderContainer container = ProviderContainer(
        overrides: [cityIntroSeenStoreProvider.overrideWithValue(store)],
      );
      addTearDown(container.dispose);
      expect(container.read(cityIntroSeenProvider), <String>{'rom'});

      await container.read(cityIntroSeenProvider.notifier).markSeen('wien');

      expect(container.read(cityIntroSeenProvider), <String>{'rom', 'wien'});
      expect(store.readSeen(), <String>{'rom', 'wien'});
    });
  });

  group('Der nächste offene Fakt der Stadt', () {
    const City muenchen = City(
      id: CityId('m'),
      slug: 'muenchen',
      name: 'München',
    );
    const CityPoint here = CityPoint(latitude: 48.137, longitude: 11.575);

    /// [meters] nördlich von [here].
    Fact at(int id, double meters, {String city = 'm', bool own = false}) =>
        Fact(
          id: FactId(id),
          content: const FactText(title: 'x', category: 'Historisch'),
          city: FactCity('x', id: CityId(city)),
          isApproved: true,
          isUserCreated: own,
          coordinates: FactCoordinates(
            latitude: here.latitude + meters / 111194.93,
            longitude: here.longitude,
          ),
        );

    Future<CityIntroTarget?> target(
      List<Fact> facts, {
      List<FactId> collected = const <FactId>[],
      CityPoint? position = here,
    }) async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          allFactsProvider.overrideWith((ref) async => facts),
          collectedFactsStoreProvider.overrideWithValue(
            InMemoryCollectedFactsStore(collected),
          ),
          cityPositionProvider.overrideWithValue(position),
        ],
      );
      addTearDown(container.dispose);
      container.listen(cityIntroTargetProvider(muenchen), (_, _) {});
      await pumpEventQueue();
      return container.read(cityIntroTargetProvider(muenchen));
    }

    test('ist der nächste, nicht der erste', () async {
      final CityIntroTarget? found = await target(<Fact>[
        at(1, 900),
        at(2, 80),
      ]);
      expect(found?.factId, const FactId(2));
      expect(found?.distanceInMeters, closeTo(80, 1));
    });

    test('überspringt gesammelte, eigene und Fakten anderer Städte', () async {
      final CityIntroTarget? found = await target(
        <Fact>[
          at(1, 10),
          at(2, 20, city: 'w'),
          at(3, 30, own: true),
          at(4, 400),
        ],
        collected: const <FactId>[FactId(1)],
      );
      expect(found?.factId, const FactId(4));
    });

    test('ab 3000 m gibt es keinen', () async {
      expect(await target(<Fact>[at(1, 2990)]), isNotNull);
      expect(await target(<Fact>[at(1, 3010)]), isNull);
    });

    test('ohne Ortung gibt es keinen', () async {
      expect(await target(<Fact>[at(1, 10)], position: null), isNull);
    });
  });
}
