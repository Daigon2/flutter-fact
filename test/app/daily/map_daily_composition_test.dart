import 'package:fact_app/app/daily/map_daily_composition.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/daily/application/daily_map_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/daily_map_settings.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/discovery/application/map_daily_providers.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/daily/fake_daily_repository.dart';

void main() {
  const String munich = '11111111-1111-1111-1111-111111111111';

  DailyQuestion question(
    String id, {
    DailyFormat format = DailyFormat.odd,
    String? cityId = munich,
  }) => DailyQuestion(
    storyId: id,
    versionId: 'v-$id',
    format: format,
    teaser: 'Teaser $id',
    question: 'Frage $id',
    cityId: cityId,
  );

  DailyFeed feedOf({
    DailyQuestion? today,
    List<DailyQuestion> next = const <DailyQuestion>[],
    DailyReveal? reveal,
  }) => DailyFeed(
    serverDay: FakeDailyRepository.day,
    today: today == null ? null : DailyEntry(question: today, reveal: reveal),
    next: next,
  );

  DailyRecord answered(String id) => DailyRecord(
    storyId: id,
    versionId: 'v-$id',
    action: DailyAction.skip,
    day: FakeDailyRepository.day,
    operationId: 'op-$id',
  );

  Future<MapDailyInvite?> inviteFor({
    required DailyRepository repository,
    List<DailyRecord> guest = const <DailyRecord>[],
    DailyMapSettings settings = const DailyMapSettings(appStarts: 2),
    bool tutorialShown = true,
    bool tutorialPending = false,
    void Function(ProviderContainer container)? afterLoad,
  }) async {
    final ProviderContainer container = ProviderContainer(
      overrides: [
        mapDailyInviteProvider.overrideWith(mapDailyInviteOf),
        dailyRepositoryProvider.overrideWithValue(repository),
        dailyGuestStoreProvider.overrideWithValue(
          InMemoryDailyGuestStore(guest),
        ),
        dailyMapSettingsStoreProvider.overrideWithValue(
          InMemoryDailyMapSettingsStore(settings),
        ),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        tutorialStoreProvider.overrideWithValue(
          InMemoryTutorialStore(hasSeenTutorial: tutorialShown),
        ),
        tutorialPendingProvider.overrideWithValue(tutorialPending),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(),
        ),
        citiesProvider.overrideWith(
          (ref) async => const <City>[
            City(
              id: CityId(munich),
              slug: 'muenchen',
              name: 'München',
              names: <String, String>{'en': 'Munich'},
            ),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    final ProviderSubscription<MapDailyInvite?> sub = container.listen(
      mapDailyInviteProvider,
      (_, _) {},
    );
    addTearDown(sub.close);
    for (int i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    if (afterLoad != null) {
      afterLoad(container);
      for (int i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    return container.read(mapDailyInviteProvider);
  }

  test('eine offene Geschichte für heute: Teaser und Stadt', () async {
    final MapDailyInvite? invite = await inviteFor(
      repository: FakeDailyRepository(feedOf(today: question('a'))),
    );
    expect(invite, isNotNull);
    expect(invite!.headline, 'Teaser a');
    expect(invite.cityName, 'München');
    expect(invite.pictureAsset, 'assets/city/muenchen_1.jpg');
    expect(invite.answered, isFalse);
    expect(invite.eligible, isTrue);
    expect(invite.hiddenToday, isFalse);
    expect(invite.allRead, isFalse);
  });

  test('der Feed scheitert: keine Einladung, also kein Ballon', () async {
    final FakeDailyRepository repository = FakeDailyRepository(
      feedOf(today: question('a')),
    )..feedFailure = const DailyUnavailable();
    expect(await inviteFor(repository: repository), isNull);
  });

  test(
    'scheitert das Neuladen, verschwindet auch ein schon gezeigter Ballon',
    () async {
      final FakeDailyRepository repository = FakeDailyRepository(
        feedOf(today: question('a')),
      );
      final MapDailyInvite? invite = await inviteFor(
        repository: repository,
        afterLoad: (ProviderContainer container) {
          repository.feedFailure = const DailyUnavailable();
          container.invalidate(dailyFeedProvider);
        },
      );
      expect(invite, isNull);
    },
  );

  test('ohne Geschichte für heute und ohne Feed: keine Einladung', () async {
    expect(await inviteFor(repository: FakeDailyRepository(feedOf())), isNull);
  });

  test(
    'als Gast heute beantwortet: Titel statt Teaser, noch nicht alles',
    () async {
      final MapDailyInvite? invite = await inviteFor(
        repository: FakeDailyRepository(
          feedOf(
            today: question('a'),
            next: <DailyQuestion>[question('b')],
            reveal: const DailyReveal(title: 'Titel a', body: 'B', source: 'Q'),
          ),
        ),
        guest: <DailyRecord>[answered('a')],
      );
      expect(invite!.answered, isTrue);
      expect(invite.headline, 'Titel a');
      expect(invite.allRead, isFalse);
    },
  );

  test('alles gelesen, wenn auch der Feed leer ist', () async {
    final MapDailyInvite? invite = await inviteFor(
      repository: FakeDailyRepository(feedOf(today: question('a'))),
      guest: <DailyRecord>[answered('a')],
    );
    expect(invite!.allRead, isTrue);
  });

  test('Rätselstadt: die Stadt bleibt verdeckt, bis beantwortet', () async {
    final MapDailyInvite? invite = await inviteFor(
      repository: FakeDailyRepository(
        feedOf(today: question('a', format: DailyFormat.city)),
      ),
    );
    expect(invite!.hidesCity, isTrue);
    expect(invite.pictureAsset, isNull, reason: 'das Bild verriete sie');
    expect(invite.cityName, isNull);
  });

  test('Schalter aus, erster Start oder Tutorial offen', () async {
    final FakeDailyRepository repository = FakeDailyRepository(
      feedOf(today: question('a')),
    );
    expect(
      (await inviteFor(
        repository: repository,
        settings: const DailyMapSettings(balloonOn: false, appStarts: 9),
      ))!.eligible,
      isFalse,
    );
    expect(
      (await inviteFor(
        repository: repository,
        settings: const DailyMapSettings(appStarts: 1),
      ))!.eligible,
      isFalse,
    );
    expect(
      (await inviteFor(
        repository: repository,
        tutorialPending: true,
      ))!.duringTutorial,
      isTrue,
    );
  });

  test('für heute ausgeblendet gilt nur am selben Server-Tag', () async {
    final FakeDailyRepository repository = FakeDailyRepository(
      feedOf(today: question('a')),
    );
    expect(
      (await inviteFor(
        repository: repository,
        settings: DailyMapSettings(
          appStarts: 2,
          hiddenOn: FakeDailyRepository.day,
        ),
      ))!.hiddenToday,
      isTrue,
    );
    expect(
      (await inviteFor(
        repository: repository,
        settings: DailyMapSettings(
          appStarts: 2,
          hiddenOn: FakeDailyRepository.day.subtract(const Duration(days: 1)),
        ),
      ))!.hiddenToday,
      isFalse,
    );
  });
}
