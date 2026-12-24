import 'dart:async';
import 'dart:convert';

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/comments/comments_composition.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/challenges/data/key_value_active_hunt_store.dart';
import 'package:fact_app/features/challenges/domain/entities/active_hunt.dart';
import 'package:fact_app/features/challenges/domain/value_objects/hunt_duration.dart';
import 'package:fact_app/features/collection/application/collect_fact_service.dart';
import 'package:fact_app/features/collection/application/collection_sync.dart';
import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/features/comments/application/comment_composer.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/application/my_comments.dart';
import 'package:fact_app/features/comments/data/key_value_comment_stores.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/data/key_value_creator_draft_store.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/daily/application/daily_session.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/saved_facts_providers.dart';
import 'package:fact_app/features/facts/data/key_value_collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/entities/fact_batch.dart';
import 'package:fact_app/features/facts/domain/repositories/fact_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_import_report.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_query.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/sign_out_notifier.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/application/ranking_visibility_provider.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/puzzles/application/puzzle_progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_session.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/comments/fake_comment_server.dart';
import '../../features/creator/fake_submission_repository.dart';
import '../../features/facts/fake_saved_facts_repository.dart';
import '../../features/identity/fake_auth_repository.dart';
import '../../features/moderation/fake_moderation_repository.dart';
import '../../features/progression/fake_kiosk_repository.dart';
import '../../features/progression/fake_leaderboard_repository.dart';
import '../../features/progression/fake_medal_repository.dart';
import '../../features/puzzles/fake_puzzle_repository.dart';
import '../../support/active_hunt_fixtures.dart';

/// P59: nach dem Abmelden und nach einem direkten Wechsel von Konto A auf
/// Konto B ist von A nichts mehr zu sehen.
///
/// Der Container verdrahtet die Kontoschlüssel so wie `bootstrap()`: jeder
/// `…AccountProvider` liest die Kennung aus der Sitzung, die Speicher liegen
/// auf einem gemeinsamen Gerätespeicher, die Server sind Fälschungen, die je
/// Konto andere Daten liefern. Jede Prüfung liest zuerst die Daten von A (sonst
/// bewiese das spätere Fehlen nichts) und dann denselben Weg nach dem Wechsel.
///
/// Die Inventur aller kontobezogenen Zustände steht in
/// `docs/rebuild/p59-kontowechsel.md`; jede Zeile dort nennt ihren Test hier.
void main() {
  const String a = 'user-a';
  const String b = 'user-b';

  /// Die drei Wege weg von A, `null` ist der Knopf im Profil. Nur bei ihm geht
  /// auch vom Handy, was es nur dort gibt (E-690).
  final Map<String, AuthSession?> leavings = <String, AuthSession?>{
    'A, Abmelden, Gast': null,
    'A, Ende von außen, Gast': const AuthSession.signedOut(),
    'A direkt auf B': const AuthSession.signedIn(userId: b),
  };

  for (final MapEntry<String, AuthSession?> leaving in leavings.entries) {
    group(leaving.key, () {
      late _World world;

      setUp(() {
        world = _World(a: a, b: b);
        addTearDown(world.dispose);
      });

      /// Verlässt A und wartet, bis Sitzung, Abgleich und Löschen durch sind.
      Future<void> leave() async {
        if (leaving.value case final AuthSession next) {
          world.auth.emit(next);
        } else {
          await world.container.read(signOutProvider.notifier).signOut();
        }
        await pumpEventQueue();
      }

      String? current() => world.container.read(authSessionProvider).userId;

      test('Sammlung: collectedFactsProvider', () async {
        await world.container.read(collectionSyncProvider.future);
        expect(
          world.container.read(collectedFactsProvider),
          contains(FactId(_aFact)),
        );

        await leave();
        await world.container.read(collectionSyncProvider.future);

        expect(
          world.container.read(collectedFactsProvider),
          isNot(contains(FactId(_aFact))),
        );
      });

      test('eigene Geschichte: allFactsProvider und fetchedFactProvider '
          '(P104, E-277)', () async {
        final FactId id = FactId(_aStoryFact);
        final container = world.container;
        container
          ..listen(allFactsProvider, (_, _) {})
          ..listen(fetchedFactProvider(id), (_, _) {});
        await container.read(allFactsProvider.future);
        await container.read(fetchedFactProvider(id).future);
        List<Fact> shown() => <Fact>[
          ...container.read(allFactsProvider).value!,
          container.read(fetchedFactProvider(id)).value!,
        ];
        expect(shown(), hasLength(2));
        expect(shown().every((Fact f) => f.isOwnStoryOf(a)), isTrue);

        // Das Neuladen hängt: die alten Fakten stehen noch da, aber nicht mehr
        // als eigene.
        world.facts.hold = Completer<void>();
        await leave();
        expect(shown(), hasLength(2));
        expect(shown().any((Fact f) => f.isOwnStoryOf(current())), isFalse);

        world.facts.hold!.complete();
        await container.read(allFactsProvider.future);
        await container.read(fetchedFactProvider(id).future);
        expect(shown().any((Fact f) => f.isMine), isFalse);
      });

      test('Merkliste: savedFactsProvider', () async {
        world.container.listen(savedFactsProvider, (_, _) {});
        await world.container.read(savedFactsSyncProvider.future);
        expect(
          world.container.read(savedFactsProvider),
          contains(FactId(_aSaved)),
        );

        await leave();
        await world.container.read(savedFactsSyncProvider.future);

        expect(
          world.container.read(savedFactsProvider),
          isNot(contains(FactId(_aSaved))),
        );
      });

      test('Münzen, XP, Punkte: knownProgressProvider', () async {
        world.container.listen(knownProgressProvider, (_, _) {});
        await world.container.read(progressProvider(a).future);
        expect(world.container.read(knownProgressProvider), _aProgress);

        await leave();
        final String? now = current();
        if (now != null) {
          await world.container.read(progressProvider(now).future);
        }

        expect(world.container.read(knownProgressProvider), isNot(_aProgress));
      });

      test('Medaillen: earnedMedalCountProvider', () async {
        world.container.listen(earnedMedalCountProvider, (_, _) {});
        await world.container.read(myMedalsProvider(a).future);
        expect(world.container.read(earnedMedalCountProvider), 1);

        await leave();
        final String? now = current();
        if (now != null) {
          await world.container.read(myMedalsProvider(now).future);
        }

        expect(world.container.read(earnedMedalCountProvider), 0);
      });

      test('Kiosk: kioskCatalogProvider', () async {
        String? now() => world.container.read(progressionAccountProvider);
        final KioskCatalog before = await world.container.read(
          kioskCatalogProvider(now()).future,
        );
        expect(before.coinBalance, 777);
        expect(before.items.where((i) => i.owned), isNotEmpty);

        await leave();
        final KioskCatalog after = await world.container.read(
          kioskCatalogProvider(now()).future,
        );

        expect(after.coinBalance, isNot(777));
        expect(after.items.where((i) => i.owned), isEmpty);
      });

      test('Hinweis beim Level-Aufstieg: levelUpNoticeProvider', () async {
        world.container.listen(levelUpNoticeProvider, (_, _) {});
        world.container.read(levelUpNoticeProvider.notifier).state =
            const <LevelUpNotice>[LevelUpNotice(level: 3, coins: 150)];

        await leave();

        expect(world.container.read(levelUpNoticeProvider), isEmpty);
      });

      test('eigener Ranglistenplatz: ownRankProvider', () async {
        world.container.listen(ownRankProvider, (_, _) {});
        await world.container.read(
          ownRankedPlayerProvider((
            account: a,
            filter: LeaderboardFilter.globalWeek,
          )).future,
        );
        expect(world.container.read(ownRankProvider), 4);

        await leave();

        expect(world.container.read(ownRankProvider), isNull);
      });

      test(
        'Sichtbarkeit in der Rangliste: rankingVisibilityProvider',
        () async {
          // A hat sich aus der Rangliste genommen, B nicht.
          world.leaderboard.hidden.add(a);
          expect(
            (await world.container.read(
              rankingVisibilityProvider(a).future,
            )).visible,
            isFalse,
          );

          await leave();
          final String? now = world.container.read(progressionAccountProvider);

          // Der Schalter liest das Konto aus `progressionAccountProvider`; ohne
          // Konto zeigt er nichts.
          if (now != null) {
            expect(
              (await world.container.read(
                rankingVisibilityProvider(now).future,
              )).visible,
              isTrue,
            );
          }
        },
      );

      test('Rätselfortschritt: puzzleProgressProvider', () async {
        world.container.listen(puzzleProgressSyncProvider, (_, _) {});
        await world.container.read(puzzleProgressSyncProvider.future);
        expect(
          world.container.read(puzzleProgressProvider(a)).byPuzzleId,
          contains(_aPuzzle),
        );

        await leave();
        await world.container.read(puzzleProgressSyncProvider.future);
        final String? now = world.container.read(progressionAccountProvider);

        expect(
          world.container.read(puzzleProgressProvider(now)).byPuzzleId,
          isNot(contains(_aPuzzle)),
        );
      });

      test('Rätselsitzung: puzzleSessionProvider', () async {
        await world.container.read(puzzleProgressSyncProvider.future);
        expect(
          world.container
              .read(puzzleSessionProvider((account: a, puzzleId: _aPuzzle)))
              .isSolved,
          isTrue,
        );

        await leave();
        await world.container.read(puzzleProgressSyncProvider.future);
        final String? now = world.container.read(progressionAccountProvider);

        expect(
          world.container
              .read(puzzleSessionProvider((account: now, puzzleId: _aPuzzle)))
              .isSolved,
          isFalse,
        );
      });

      test('Creator-Entwurf: creatorDraftProvider', () async {
        await world.container
            .read(creatorDraftProvider.notifier)
            .edit((d) => d.copyWith(title: 'Von A'));
        expect(world.container.read(creatorDraftProvider).title, 'Von A');

        await leave();

        expect(world.container.read(creatorDraftProvider).title, isEmpty);
        expect(
          world.device.readString(KeyValueCreatorDraftStore.storageKeyFor(a)),
          leaving.value == null ? isNull : isNotNull,
        );
      });

      test('Meine Geschichten: mySubmissionsProvider', () async {
        world.container.listen(mySubmissionsProvider, (_, _) {});
        await pumpEventQueue();
        expect(
          world.container.read(mySubmissionsProvider).value?.single.id,
          _aSubmission,
        );

        await leave();
        await pumpEventQueue();

        expect(
          world.container.read(mySubmissionsProvider).value ??
              const <MySubmission>[],
          isEmpty,
        );
      });

      test('Blockierte Personen: myBlocksProvider', () async {
        // Wie die Seite: der Schlüssel ist das Konto, ohne Konto keine Liste.
        Future<List<BlockedEntry>> shown() async {
          final String? account = world.container.read(
            moderationAccountProvider,
          );
          return account == null
              ? const <BlockedEntry>[]
              : world.container.read(myBlocksProvider(account).future);
        }

        expect((await shown()).single.blockId, _aBlock);

        await leave();

        expect(await shown(), isEmpty);
      });

      test('Kommentare: Verlauf, eigene, neue und Entwurf', () async {
        // Wie die Seiten: der Schlüssel ist das Konto, ohne Konto keine Liste.
        ProviderContainer app() => world.container;
        String? account() => app().read(commentAccountProvider);
        CommentKey key() => (account: account(), factId: _aFact);
        Future<List<String>> mine() async {
          final String? who = account();
          if (who == null) {
            return const <String>[];
          }
          app().listen(myCommentsProvider(who), (_, _) {});
          await pumpEventQueue();
          return <String>[
            for (final MyComment c
                in app().read(myCommentsProvider(who)).items!)
              c.text,
          ];
        }

        Future<Iterable<String>> shownAsOwn() async {
          app().listen(commentThreadProvider(key()), (_, _) {});
          await pumpEventQueue();
          return app()
              .read(commentThreadProvider(key()))
              .items
              .where((Comment c) => c.isMine)
              .map((Comment c) => c.text);
        }

        Future<Map<String, int>> news() async {
          app().listen(storyNewsProvider, (_, _) {});
          await pumpEventQueue();
          return app().read(storyNewsProvider);
        }

        app().listen(commentComposerProvider(key()), (_, _) {});
        await app()
            .read(commentComposerProvider(key()).notifier)
            .write('Von A angefangen');
        expect(await news(), <String, int>{_aSubmission: 1});
        expect(await mine(), <String>['Von A']);
        expect(await shownAsOwn(), <String>['Von A']);

        await leave();
        app().listen(commentComposerProvider(key()), (_, _) {});

        expect(await news(), isEmpty);
        expect(await mine(), isEmpty);
        expect(await shownAsOwn(), isEmpty);
        expect(app().read(commentComposerProvider(key())).text, isEmpty);
        expect(
          world.device.readString(KeyValueCommentDraftStore.storageKeyFor(a)),
          leaving.value == null ? isNull : isNotNull,
        );
      });

      test('Daily: dailyFeedProvider', () async {
        DailyKey key() => (
          account: world.container.read(dailyAccountProvider),
          languageCode: 'de',
        );
        final DailyFeed before = await world.container.read(
          dailyFeedProvider(key()).future,
        );
        expect(_storyIds(before.answered), contains(_aStory));

        await leave();
        final DailyFeed after = await world.container.read(
          dailyFeedProvider(key()).future,
        );

        expect(_storyIds(after.answered), isNot(contains(_aStory)));
      });

      test('Daily: dailySessionProvider', () async {
        DailyKey key() => (
          account: world.container.read(dailyAccountProvider),
          languageCode: 'de',
        );
        final ProviderSubscription<DailySessionState> first = world.container
            .listen(dailySessionProvider(key()), (_, _) {});
        await pumpEventQueue();
        expect(
          _storyIds(first.read().walk?.records.toList()),
          contains(_aStory),
        );
        first.close();

        await leave();
        world.container.listen(dailySessionProvider(key()), (_, _) {});
        await pumpEventQueue();

        expect(
          _storyIds(
            world.container
                .read(dailySessionProvider(key()))
                .walk
                ?.records
                .toList(),
          ),
          isNot(contains(_aStory)),
        );
      });

      test('Jagd: huntRunProvider und activeHuntProvider', () async {
        world.container.listen(activeHuntProvider, (_, _) {});
        expect(
          world.container.read(activeHuntProvider)?.stationTitle,
          'Jagd von A',
        );

        await leave();

        expect(world.container.read(activeHuntProvider), isNull);
        expect(world.container.read(huntRunProvider), isNull);
      });

      test('Hinweis „Jagd fortgesetzt“: huntResumedProvider', () async {
        world.container.listen(huntResumedProvider, (_, _) {});
        world.container
            .read(huntResumedProvider.notifier)
            .show(const HuntResumed(stationOrdinal: 3, stationCount: 7));

        await leave();

        expect(world.container.read(huntResumedProvider), isNull);
      });

      test('laufender Abgleich der Sammlung bucht nichts von A unter der '
          'nächsten Sitzung: collectionSyncProvider', () async {
        world.collection.serverOf[a] = <int>[];
        world.collection.hold = Completer<void>();
        world.container.listen(collectionSyncProvider, (_, _) {});
        await pumpEventQueue();
        expect(world.collection.recorded, hasLength(1));

        await leave();
        world.collection.hold!.complete();
        world.collection.hold = null;
        await pumpEventQueue();

        expect(<int>[
          for (final ({int factId, String? session}) call
              in world.collection.recorded)
            if (call.session != a) call.factId,
        ], isEmpty);
      });

      test('laufendes Merken schickt nichts von A unter der nächsten '
          'Sitzung: savedFactsForAccountProvider', () async {
        world.container.listen(savedFactsProvider, (_, _) {});
        await world.container.read(savedFactsSyncProvider.future);
        final Completer<void> hold = Completer<void>();
        world.saved.onSet = (_) => hold.future;
        final SavedFactsNotifier saved = world.container.read(
          savedFactsForAccountProvider(a).notifier,
        );
        final Future<void> first = saved.setSaved(
          FactId(_aSaved),
          saved: false,
        );
        await pumpEventQueue();
        // A ändert die Meinung, solange die erste Abgabe unterwegs ist.
        unawaited(saved.setSaved(FactId(_aSaved), saved: true));
        final int sentBefore = world.saved.sent.length;

        await leave();
        world.saved.onSet = null;
        hold.complete();
        await first;
        await pumpEventQueue();

        expect(world.saved.sent.skip(sentBefore), isEmpty);
      });
    });
  }
}

const int _aFact = 1;
const int _aSaved = 5;
const int _aStoryFact = 77;
const String _aPuzzle = 'pa';
const String _aStory = 'a-story';
const String _aBlock = 'block-von-a';
const String _aSubmission = 'a-submission';
const ProgressSnapshot _aProgress = ProgressSnapshot(
  coinBalance: 120,
  xp: 300,
  score: 50,
);

List<String> _storyIds(List<DailyRecord>? records) => <String>[
  for (final DailyRecord record in records ?? const <DailyRecord>[])
    record.storyId,
];

/// Gerät, Server und Container, verdrahtet wie in `bootstrap()`.
/// Nur A hat jemanden blockiert.
class _Blocks extends FakeModerationRepository {
  _Blocks(this._isA);

  final bool Function() _isA;

  @override
  Future<List<BlockedEntry>> myBlocks() async => <BlockedEntry>[
    if (_isA()) const BlockedPlayer(blockId: _aBlock, username: 'bert'),
  ];
}

final class _World {
  _World({required String a, required String b}) {
    final String aHunt = jsonEncode(
      ActiveHunt.tryFrom(
        stationOrdinal: 1,
        stationCount: 7,
        stationTitle: 'Jagd von A',
        stationLatitude: 48.1,
        stationLongitude: 11.5,
        stations: pendingHuntStations(7),
        startedAt: activeHuntStartedAt,
        difficulty: PuzzleDifficulty.leicht,
        duration: HuntDuration.sixty,
      )!.toPayload(),
    );
    String savedKey(String account) =>
        KeyValueCollectedFactsStore.storageKeyFor(
          account,
          baseKey: KeyValueCollectedFactsStore.savedStorageKey,
        );
    device = InMemoryKeyValueStore(<String, Object>{
      KeyValueCollectedFactsStore.storageKeyFor(a): '[$_aFact,2]',
      KeyValueCollectedFactsStore.storageKeyFor(b): '[7]',
      savedKey(a): '[$_aSaved]',
      savedKey(b): '[8]',
      KeyValueActiveHuntStore.storageKeyFor(a): aHunt,
    });
    auth = FakeAuthRepository(initial: AuthSession.signedIn(userId: a));
    facts = _Facts(auth, a);
    collection = _Collection(auth)
      ..serverOf[a] = <int>[_aFact, 2]
      ..serverOf[b] = <int>[7];
    saved = FakeSavedFactsRepository()
      ..saved[a] = <int>[_aSaved]
      ..saved[b] = <int>[8];
    final FakeMedalRepository medals = FakeMedalRepository();
    medals.boards[a] = const MedalBoard(
      medals: <MedalProgress>[
        MedalProgress(
          key: 'collector',
          title: 'Sammler',
          thresholds: <int>[1, 10],
          value: 2,
          tier: MedalTier.bronze,
        ),
      ],
      cities: <CityMedalProgress>[],
      citySteps: <int>[10, 25, 50, 80],
    );
    leaderboard = FakeLeaderboardRepository()
      ..ownByAccount[a] = const RankedPlayer(
        handle: 'ha',
        username: 'anna',
        score: 50,
        rank: 4,
      );
    final FakePuzzleRepository puzzles = FakePuzzleRepository()
      ..onProgress = () async => <PuzzleProgress>[
        if (auth.currentSession().userId == a)
          const PuzzleProgress(puzzleId: _aPuzzle, isSolved: true),
      ];
    String? session(Ref ref) => ref.watch(authSessionProvider).userId;
    final FakeCommentServer comments = FakeCommentServer()
      ..story(_aFact, FakeStory(author: a, submissionId: _aSubmission))
      ..account(a)
      ..account(b)
      ..account('carl')
      ..seed(_aFact, a, 'Von A')
      ..seed(_aFact, 'carl', 'Von Carl');
    container = ProviderContainer(
      overrides: [
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          NewFeature.comments,
        }),
        ...commentsOverrides(device),
        commentRepositoryProvider.overrideWith(
          (ref) => comments.asUser(session(ref)),
        ),
        authRepositoryProvider.overrideWithValue(auth),
        collectedFactsAccountProvider.overrideWith(session),
        progressionAccountProvider.overrideWith(session),
        huntAccountProvider.overrideWith(session),
        dailyAccountProvider.overrideWith(session),
        creatorAccountProvider.overrideWith(session),
        moderationAccountProvider.overrideWith(session),
        moderationRepositoryProvider.overrideWith(
          (ref) => _Blocks(() => auth.currentSession().userId == a),
        ),
        creatorDraftStoreProvider.overrideWithValue(
          KeyValueCreatorDraftStore(device),
        ),
        submissionRepositoryProvider.overrideWithValue(
          FakeSubmissionRepository()
            ..byAccount[a] = <MySubmission>[
              MySubmission(
                id: _aSubmission,
                state: SubmissionState.submitted,
                createdAt: DateTime.utc(2026, 12, 19),
              ),
            ],
        ),
        collectionSignedInProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).isSignedIn,
        ),
        collectedFactsStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueCollectedFactsStore(device, account: account),
        ),
        savedFactsStoreForAccountProvider.overrideWith(
          (ref, String? account) => KeyValueCollectedFactsStore(
            device,
            account: account,
            baseKey: KeyValueCollectedFactsStore.savedStorageKey,
          ),
        ),
        activeHuntStoreForAccountProvider.overrideWith(
          (ref, String? account) =>
              KeyValueActiveHuntStore(device, account: account),
        ),
        factRepositoryProvider.overrideWithValue(facts),
        collectionRepositoryProvider.overrideWithValue(collection),
        savedFactsRepositoryProvider.overrideWithValue(saved),
        progressRepositoryProvider.overrideWithValue(_Progress(a)),
        medalRepositoryProvider.overrideWithValue(medals),
        kioskRepositoryProvider.overrideWithValue(
          FakeKioskRepository()
            ..catalogs[a] = KioskCatalog(
              level: 4,
              coinBalance: 777,
              items: <KioskItem>[
                for (final KioskItem item
                    in FakeKioskRepository.accountCatalog().items)
                  item.copyWith(owned: item.key == 'shirt_navy'),
              ],
            ),
        ),
        leaderboardRepositoryProvider.overrideWithValue(leaderboard),
        puzzleRepositoryProvider.overrideWithValue(puzzles),
        dailyRepositoryProvider.overrideWithValue(_Daily(auth, a)),
        accountDataWipeProvider.overrideWithValue(
          (
            String userId, {
            required Set<int> confirmed,
            bool keepUnconfirmed = true,
          }) => wipeAccountData(
            device,
            userId,
            confirmed: confirmed,
            keepUnconfirmed: keepUnconfirmed,
          ),
        ),
      ],
    );
    container.listen<void>(accountDataWipeGuardProvider, (_, _) {});
  }

  late final InMemoryKeyValueStore device;
  late final FakeAuthRepository auth;
  late final _Collection collection;
  late final _Facts facts;
  late final FakeSavedFactsRepository saved;
  late final FakeLeaderboardRepository leaderboard;
  late final ProviderContainer container;

  Future<void> dispose() async {
    container.dispose();
    await auth.close();
  }
}

/// `public.facts` mit einer Geschichte von A. `is_mine` hängt am Konto des
/// Tokens, wie auf dem Server.
final class _Facts implements FactRepository {
  _Facts(this._auth, this._a);

  final FakeAuthRepository _auth;
  final String _a;

  /// Hält jede Antwort an, solange gesetzt.
  Completer<void>? hold;

  Future<FactBatch> _answer() async {
    final bool isMine = _auth.currentSession().userId == _a;
    await hold?.future;
    return FactBatch(
      facts: <Fact>[
        Fact(
          id: FactId(_aStoryFact),
          content: const FactText(title: 'Die Nachbarin'),
          isUserCreated: true,
          isMine: isMine,
        ),
      ],
      report: FactImportReport.clean,
    );
  }

  @override
  Future<FactBatch> fetchFacts({FactQuery query = FactQuery.all}) => _answer();

  @override
  Future<FactBatch> fetchFactById(FactId id) => _answer();

  @override
  Future<FactBatch> fetchMyArchivedFacts() async => FactBatch.empty;

  @override
  Stream<FactBatch> watchFacts({FactQuery query = FactQuery.all}) =>
      throw UnimplementedError();
}

/// Der Sammel-Server. Er merkt sich zu jeder Nachbuchung, wessen Sitzung
/// gerade gilt, denn `recordOffline` trägt keine Kennung: der Server bucht
/// auf das Konto des Tokens.
final class _Collection implements CollectionRepository {
  _Collection(this._auth);

  final FakeAuthRepository _auth;
  final Map<String, List<int>> serverOf = <String, List<int>>{};
  final List<({int factId, String? session})> recorded =
      <({int factId, String? session})>[];

  /// Hält jede Nachbuchung an, solange gesetzt.
  Completer<void>? hold;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) =>
      throw UnimplementedError();

  @override
  Future<List<int>> collectedFactIds(String userId) async =>
      List<int>.of(serverOf[userId] ?? const <int>[]);

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {
    recorded.add((factId: factId, session: _auth.currentSession().userId));
    await hold?.future;
  }
}

/// Münzen, XP und Punkte: A hat etwas, jedes andere Konto wenig.
final class _Progress implements ProgressRepository {
  const _Progress(this._a);

  final String _a;

  @override
  Future<ProgressSnapshot> read(String userId) async => userId == _a
      ? _aProgress
      : const ProgressSnapshot(coinBalance: 3, xp: 0, score: 0);
}

/// Der Daily-Server liest das Konto aus dem Token, wie `get_daily_history`.
final class _Daily implements DailyRepository {
  _Daily(this._auth, this._a);

  final FakeAuthRepository _auth;
  final String _a;
  static final DateTime _day = DateTime.utc(2026, 12, 18);

  @override
  Future<DailyFeed> feed({
    required String languageCode,
    Set<String> exclude = const <String>{},
  }) async => DailyFeed(
    serverDay: _day,
    answered: <DailyRecord>[
      if (_auth.currentSession().userId == _a)
        DailyRecord(
          storyId: _aStory,
          versionId: 'va',
          action: DailyAction.read,
          day: _day,
        ),
    ],
  );

  @override
  Future<DailyOutcome> submit({
    required String versionId,
    required DailyAction action,
    required String operationId,
    String? choiceId,
    num? number,
    DateTime? recordedAt,
  }) => throw UnimplementedError();

  @override
  Future<DailyOutcome> guess({
    required String versionId,
    required DailyAction action,
    String? choiceId,
    num? number,
  }) => throw UnimplementedError();

  @override
  Future<List<DailyEntry>> history({required String languageCode}) async =>
      const <DailyEntry>[];

  @override
  Future<int> setTimezone({
    required String zone,
    required int expectedVersion,
    required String operationId,
  }) => throw UnimplementedError();
}
