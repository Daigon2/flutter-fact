/// Der Spielstand hinter den Store-Bildern (P87): ein erfundenes Konto, eine
/// Stadt, ein paar erfundene Mitspieler. Kein Netz, kein Supabase.
///
/// Diese Datei hängt bewusst nicht an `flutter_test`, weil sie auch in der
/// Bilder-App am Emulator läuft (`store_main.dart`).
library;

import 'dart:async';

import 'package:fact_app/app/daily/daily_city_links.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/city_intro_seen_store.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/reading_streak.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/repositories/saved_facts_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/entities/home_city_claim.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/kiosk_repository.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_repository.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/progression/domain/repositories/showcase_repository.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:fact_app/features/puzzles/domain/repositories/puzzle_repository.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:fact_app/services/location/location_providers.dart';
import 'package:fact_app/services/location/location_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'store_stories.dart';

/// Das Konto auf den Bildern. Erfunden, wie alle Namen in [storeRanking].
const String storeAccount = 'store-konto';

/// Der erfundene Name dieses Kontos.
const String storeUsername = 'stadtgeist';

/// Fester Zeitpunkt, damit jeder Lauf dasselbe Bild ergibt.
final DateTime storeNow = DateTime.utc(2027, 5, 12, 10);

/// Münzen, Erfahrung und Punkte des Kontos.
///
/// Sechs gesammelte Geschichten geben 60 Punkte und 300 Münzen, 40 Münzen
/// sind schon im Kiosk geblieben.
const ProgressSnapshot storeProgress = ProgressSnapshot(
  coinBalance: 260,
  xp: 60,
  score: 60,
);

/// Die Stadt, in der die Bilder spielen.
const City storeCity = City(
  id: storeCityId,
  slug: 'muenchen',
  name: 'München',
  names: <String, String>{'de': 'München', 'en': 'Munich'},
  countryCode: 'DE',
  center: CityPoint(latitude: 48.1374, longitude: 11.5755),
);

/// Die Rangliste der Woche. Kein Name gehört einem echten Konto.
const List<RankedPlayer> storeRanking = <RankedPlayer>[
  RankedPlayer(handle: 'p1', username: 'turmfalke', score: 140, rank: 1),
  RankedPlayer(handle: 'p2', username: 'isarfuchs', score: 110, rank: 2),
  RankedPlayer(handle: 'p3', username: 'gassenkater', score: 90, rank: 3),
  RankedPlayer(handle: 'p4', username: storeUsername, score: 60, rank: 4),
  RankedPlayer(handle: 'p5', username: 'brunnenmaus', score: 50, rank: 5),
  RankedPlayer(handle: 'p6', username: 'dachspatz', score: 30, rank: 6),
];

/// Wo die Figur auf dem Bild [near] steht.
///
/// Neben der Alten Pinakothek sind es rund 40 m bis zum Fakt: nah genug, dass
/// der Sammelknopf aktiv ist, und weit genug, dass die App nicht von selbst
/// sammelt (28 m). Auf der Karte steht sie in der Altstadt.
enum StoreStandpoint {
  /// Vor der Alten Pinakothek.
  pinakothek(48.14797, 11.57),

  /// Am südlichen Ende des Viktualienmarkts. Im Blick nach Norden stehen der
  /// Markt, der Alte Peter und das Rathaus hintereinander.
  oldTown(48.1349, 11.5756);

  const StoreStandpoint(this.latitude, this.longitude);

  /// Breite.
  final double latitude;

  /// Länge.
  final double longitude;
}

/// Alles, was die App sonst aus dem Netz oder vom Gerät holt.
///
/// Die Verdrahtung zwischen den Features ist dieselbe wie in `bootstrap.dart`,
/// nur die Quellen sind ersetzt. Was hinter [standpoint] steht, brauchen nur die
/// Prüfungen in `test/support/main_screens.dart`.
List<Override> storeOverrides({
  required AppLanguage language,
  required StoreStandpoint standpoint,
  LocationService? location,
  KioskRepository kiosk = const _StoreKiosk(),
  bool isGuest = false,

  bool hasLaunched = true,
}) {
  final String? account = isGuest ? null : storeAccount;
  final List<FactId> collected = storeCollectedIds.map(FactId.new).toList();
  return <Override>[
    languagePreferenceStoreProvider.overrideWithValue(
      InMemoryLanguagePreferenceStore(language),
    ),
    firstLaunchStoreProvider.overrideWithValue(
      InMemoryFirstLaunchStore(hasLaunched: hasLaunched),
    ),
    tutorialStoreProvider.overrideWithValue(
      InMemoryTutorialStore(hasSeenTutorial: true),
    ),
    cityIntroSeenStoreProvider.overrideWithValue(
      InMemoryCityIntroSeenStore(<String>{'muenchen'}),
    ),
    authRepositoryProvider.overrideWithValue(_StoreAuth(account)),
    locationServiceProvider.overrideWithValue(
      location ?? _StoreLocation(standpoint),
    ),
    for (final clock in <Provider<DateTime Function()>>[
      userLocationClockProvider,
      collectClockProvider,
      readClockProvider,
      dailyClockProvider,
      puzzleClockProvider,
      huntClockProvider,
    ])
      clock.overrideWithValue(() => storeNow),

    cityRepositoryProvider.overrideWithValue(const _StoreCities()),
    cityPositionProvider.overrideWith((ref) {
      final DevicePosition? fix = ref.watch(
        userLocationProvider.select((state) => state.fix),
      );
      return CityPoint.tryFrom(
        latitude: fix?.latitude,
        longitude: fix?.longitude,
      );
    }),

    factRepositoryProvider.overrideWithValue(_StoreFacts()),
    collectedFactsAccountProvider.overrideWithValue(account),
    collectedFactsStoreForAccountProvider.overrideWith(
      (ref, String? account) => InMemoryCollectedFactsStore(
        account == storeAccount || isGuest ? collected : const <FactId>[],
      ),
    ),
    savedFactsRepositoryProvider.overrideWithValue(const _StoreSaved()),
    savedFactsStoreForAccountProvider.overrideWith(
      (ref, String? account) => InMemoryCollectedFactsStore(),
    ),
    readDaysStoreProvider.overrideWithValue(
      InMemoryReadDaysStore(<ReadDay>{
        for (int day = 0; day < 3; day++)
          ReadDay.of(storeNow.subtract(Duration(days: day))),
      }),
    ),
    collectionRepositoryProvider.overrideWithValue(const _StoreCollection()),
    collectionSignedInProvider.overrideWithValue(!isGuest),
    moderationSignedInProvider.overrideWithValue(!isGuest),

    progressionAccountProvider.overrideWithValue(account),
    progressRepositoryProvider.overrideWithValue(const _StoreProgress()),
    leaderboardRepositoryProvider.overrideWithValue(const _StoreRanking()),
    medalRepositoryProvider.overrideWithValue(const _StoreMedals()),
    showcaseRepositoryProvider.overrideWithValue(const _StoreShowcase()),
    kioskRepositoryProvider.overrideWithValue(kiosk),
    levelUpSeenStoreProvider.overrideWithValue(
      InMemoryLevelUpSeenStore(<String, int>{storeAccount: 2}),
    ),

    puzzleRepositoryProvider.overrideWithValue(const _StorePuzzles()),
    huntAccountProvider.overrideWithValue(account),

    dailyRepositoryProvider.overrideWithValue(const _StoreDaily()),
    dailyAccountProvider.overrideWithValue(account),
    dailyDeviceZoneProvider.overrideWithValue(() async => 'Europe/Berlin'),
    dailyCitiesProvider.overrideWith(dailyCitiesOf),
    dailyCollectedFactIdsProvider.overrideWith(dailyCollectedOf),
  ];
}

final class _StoreLocation implements LocationService {
  const _StoreLocation(this.standpoint);

  final StoreStandpoint standpoint;

  @override
  Stream<DevicePosition> positionUpdates() =>
      Stream<DevicePosition>.fromIterable(<DevicePosition>[
        DevicePosition(
          latitude: standpoint.latitude,
          longitude: standpoint.longitude,
          accuracyInMeters: 6,
          measuredAtUtc: storeNow,
        ),
      ]);
}

final class _StoreCities implements CityRepository {
  const _StoreCities();

  @override
  Future<List<City>> fetchCities() async => const <City>[storeCity];
}

final class _StoreFacts implements FactRepository {
  FactBatch _batch(Iterable<Fact> facts) =>
      FactBatch(facts: facts.toList(), report: FactImportReport.clean);

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) async =>
      _batch(storeStories);

  @override
  Future<FactBatch> fetchFactById(FactId id) async =>
      _batch(storeStories.where((Fact fact) => fact.id == id));

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      Stream<FactBatch>.value(_batch(storeStories));
}

final class _StoreSaved implements SavedFactsRepository {
  const _StoreSaved();

  @override
  Future<List<int>> savedFactIds(String userId) async => const <int>[];

  @override
  Future<void> setSaved({
    required int factId,
    required bool saved,
    required String operationId,
  }) async {}
}

final class _StoreCollection implements CollectionRepository {
  const _StoreCollection();

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async =>
      throw const CollectUnavailable(code: 'store_screenshots');

  @override
  Future<List<int>> collectedFactIds(String userId) async => storeCollectedIds;

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {}
}

final class _StoreProgress implements ProgressRepository {
  const _StoreProgress();

  @override
  Future<ProgressSnapshot> read(String userId) async => storeProgress;
}

final class _StoreRanking implements LeaderboardRepository {
  const _StoreRanking();

  RankedPlayer get _own => storeRanking.firstWhere(
    (RankedPlayer player) => player.username == storeUsername,
  );

  @override
  Future<List<RankedPlayer>> top({
    required LeaderboardFilter filter,
    required int limit,
  }) async => storeRanking.take(limit).toList();

  @override
  Future<RankedPlayer?> card(String handle) async => storeRanking
      .where((RankedPlayer player) => player.handle == handle)
      .firstOrNull;

  @override
  Future<RankedPlayer?> own(
    String userId, {
    required LeaderboardFilter filter,
  }) async => _own;

  @override
  Future<bool> isVisible(String userId) async => true;

  @override
  Future<bool> setVisible(String userId, {required bool visible}) async =>
      visible;
}

final class _StoreMedals implements MedalRepository {
  const _StoreMedals();

  /// Schwellen aus `20261218100000_medal_tiers.sql`, Werte zum Konto passend.
  @override
  Future<MedalBoard> mine(String account) async => const MedalBoard(
    medals: <MedalProgress>[
      MedalProgress(
        key: 'collector',
        title: 'Geschichtensammler',
        thresholds: <int>[10, 50, 200, 750],
        value: 6,
      ),
      MedalProgress(
        key: 'riddler',
        title: 'Rätselfuchs',
        thresholds: <int>[5, 25, 100, 400],
        value: 0,
      ),
      MedalProgress(
        key: 'earlybird',
        title: 'Frühaufsteher',
        thresholds: <int>[1, 10, 30, 100],
        value: 2,
        tier: MedalTier.bronze,
      ),
    ],
    cities: <CityMedalProgress>[
      CityMedalProgress(
        slug: 'muenchen',
        names: <String, String>{'de': 'München', 'en': 'Munich'},
        have: 6,
        total: 9,
        percent: 66,
        sealed: false,
        tier: MedalTier.gold,
      ),
    ],
    citySteps: <int>[10, 25, 50, 80],
  );
}

final class _StoreShowcase implements ShowcaseRepository {
  const _StoreShowcase();

  @override
  Future<MedalShowcase> mine(String account) async => MedalShowcase.empty;

  @override
  Future<MedalShowcase> select(
    String account, {
    required String key,
    required bool selected,
    required int expectedVersion,
  }) async => MedalShowcase.empty;
}

final class _StoreKiosk implements KioskRepository {
  const _StoreKiosk();

  @override
  Future<KioskCatalog> catalog(String? account) async =>
      const KioskCatalog(items: <KioskItem>[], level: 2, coinBalance: 260);

  @override
  Future<KioskPurchase> buy(
    String account, {
    required String itemId,
    required int shownPrice,
    required String operationId,
  }) async => throw const KioskUnreachable('store_screenshots');

  @override
  Future<KioskEquipment> equipment(String account) async => KioskEquipment.none;

  @override
  Future<KioskEquipment> equip(
    String account, {
    required String slot,
    required String? itemId,
    required int expectedVersion,
  }) async => KioskEquipment.none;

  @override
  Future<LevelRewards> levelRewards(String account) async =>
      const LevelRewards(xp: 60, level: 2, steps: <LevelReward>[]);
}

final class _StorePuzzles implements PuzzleRepository {
  const _StorePuzzles();

  @override
  Future<List<Puzzle>> puzzlesOfFact(int factId, String languageCode) async =>
      factId == puzzleFactId.value
      ? <Puzzle>[storePuzzle(languageCode)]
      : const <Puzzle>[];

  @override
  Future<List<PuzzleProgress>> myProgress() async => const <PuzzleProgress>[];

  @override
  Future<PuzzleAnswerResult> submitAnswer({
    required String versionId,
    required String languageCode,
    required String answer,
    required String operationId,
  }) async => throw const PuzzleUnavailable(code: 'store_screenshots');

  @override
  Future<List<PuzzleHint>> hints({
    required String versionId,
    required String languageCode,
  }) async => const <PuzzleHint>[];

  @override
  Future<PuzzleHintPurchase> revealHint({
    required String versionId,
    required String languageCode,
    required int number,
    required int shownPrice,
    required String operationId,
  }) async => throw const PuzzleUnavailable(code: 'store_screenshots');
}

final class _StoreDaily implements DailyRepository {
  const _StoreDaily();

  @override
  Future<DailyFeed> feed({
    required String languageCode,
    Set<String> exclude = const <String>{},
  }) async => DailyFeed(
    serverDay: storeNow,
    today: DailyEntry(question: storeDailyQuestion(languageCode)),
    answered: const <DailyRecord>[],
    timezone: 'Europe/Berlin',
  );

  DailyOutcome _outcome(DailyAction action, String? choiceId) => DailyOutcome(
    record: DailyRecord(
      storyId: 'store-daily',
      versionId: 'store-daily-v1',
      action: action,
      day: storeNow,
      choiceId: choiceId,
      correct: action == DailyAction.answer ? choiceId == 'yes' : null,
      cityId: storeCityId.value,
    ),
    reveals: <String, DailyReveal>{
      for (final String code in <String>['de', 'en'])
        code: storeDailyReveal(code),
    },
  );

  @override
  Future<DailyOutcome> submit({
    required String versionId,
    required DailyAction action,
    required String operationId,
    String? choiceId,
    num? number,
    DateTime? recordedAt,
  }) async => _outcome(action, choiceId);

  @override
  Future<DailyOutcome> guess({
    required String versionId,
    required DailyAction action,
    String? choiceId,
    num? number,
  }) async => _outcome(action, choiceId);

  @override
  Future<List<DailyEntry>> history({required String languageCode}) async =>
      const <DailyEntry>[];

  @override
  Future<int> setTimezone({
    required String zone,
    required int expectedVersion,
    required String operationId,
  }) async => expectedVersion + 1;
}

/// Ein angemeldetes Konto ohne Server dahinter.
final class _StoreAuth implements AuthRepository {
  const _StoreAuth(this.account);

  final String? account;

  AuthSession get _session => switch (account) {
    final String id => AuthSession.signedIn(userId: id),
    null => const AuthSession.signedOut(),
  };

  @override
  AuthSession currentSession() => _session;

  @override
  Stream<AuthSession> sessionChanges() => const Stream<AuthSession>.empty();

  @override
  Future<String?> ownUsername(String userId) async => storeUsername;

  @override
  Future<bool> accountExists() async => true;

  @override
  Future<void> claimPendingUsername() async {}

  @override
  Future<HomeCityClaim> claimPendingHomeCity() async =>
      HomeCityClaim.nothingPending;

  @override
  Stream<void> passwordRecoveries() => const Stream<void>.empty();

  @override
  Stream<AuthFailure> passwordResetLinkFailures() =>
      const Stream<AuthFailure>.empty();

  // Alles Übrige ruft auf den Bildern niemand auf.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
