import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/comments/comments_composition.dart';
import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/comments/application/comment_providers.dart';
import 'package:fact_app/features/comments/application/comment_thread.dart';
import 'package:fact_app/features/comments/data/key_value_comment_stores.dart';
import 'package:fact_app/features/comments/domain/comment.dart';
import 'package:fact_app/features/comments/presentation/pages/comment_review_screen.dart';
import 'package:fact_app/features/comments/presentation/pages/my_comments_screen.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_field.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_reactions.dart';
import 'package:fact_app/features/comments/presentation/widgets/comment_section.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/widgets/username_sheet.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/comments/fake_comment_server.dart';
import '../../features/creator/fake_submission_repository.dart';
import '../../features/identity/fake_auth_repository.dart';
import '../../features/moderation/fake_moderation_repository.dart';
import '../../features/progression/fake_leaderboard_repository.dart';
import '../../support/app_fonts.dart';

/// Kommentare in der ganzen App, mit der Verdrahtung aus `bootstrap()` und dem
/// strengen Fake als Server (P129, Fälle A1, B10, D1, D5, D7 und der Schalter).
void main() {
  setUpAll(loadAppFonts);

  const int story = 7;
  late FakeCommentServer server;
  late FakeAuthRepository auth;
  late FakeSubmissionRepository submissions;
  late InMemoryKeyValueStore device;
  late ProviderContainer container;

  setUp(() {
    server = FakeCommentServer()
      ..story(story, FakeStory(author: 'anna', submissionId: 's1'))
      ..account('bert')
      ..account('anna');
    auth = FakeAuthRepository(
      initial: const AuthSession.signedIn(userId: 'anna'),
    )..ownUsernames['anna'] = 'anna';
    addTearDown(auth.close);
    device = InMemoryKeyValueStore();
    submissions = FakeSubmissionRepository()
      ..byAccount['anna'] = <MySubmission>[
        MySubmission(
          id: 's1',
          state: SubmissionState.approved,
          createdAt: DateTime.utc(2026, 12, 19),
          title: 'Mein Turm',
          isReadable: true,
        ),
      ]
      ..stories['s1'] = const MyStory(
        id: 's1',
        state: SubmissionState.approved,
        title: 'Mein Turm',
        body: 'Er steht schief.',
        languageCode: 'de',
        categoryId: 'arch',
        factId: story,
      );
  });

  Future<void> start(WidgetTester tester, {bool isOn = true}) async {
    tester.view
      ..physicalSize = const Size(390, 4000) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          if (isOn) NewFeature.comments,
        }),
        ...commentsOverrides(device),
        commentRepositoryProvider.overrideWith(
          (ref) => server.asUser(ref.watch(authSessionProvider).userId),
        ),
        commentReviewRepositoryProvider.overrideWith(
          (ref) => server.asReviewer(ref.watch(authSessionProvider).userId),
        ),
        authRepositoryProvider.overrideWithValue(auth),
        creatorAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        submissionRepositoryProvider.overrideWithValue(submissions),
        moderationRepositoryProvider.overrideWithValue(
          FakeModerationRepository(),
        ),
        moderationAccountProvider.overrideWith(
          (ref) => ref.watch(authSessionProvider).userId,
        ),
        moderationReloadProvider.overrideWith(reloadHiddenByBlock),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(),
        ),
        firstLaunchStoreProvider.overrideWithValue(
          InMemoryFirstLaunchStore(hasLaunched: true),
        ),
        tutorialStoreProvider.overrideWithValue(
          InMemoryTutorialStore(hasSeenTutorial: true),
        ),
        allFactsProvider.overrideWith(
          (ref) async => <Fact>[
            const Fact(
              id: FactId(story),
              categoryId: 'arch',
              content: FactText(title: 'Der Turm', body: 'Er steht schief.'),
            ),
          ],
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(const <FactId>[FactId(story)]),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const FactApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> go(WidgetTester tester, String location) async {
    container.read(appRouterProvider).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> tapOn(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  final String fact = const FactRoute(factId: story).location;
  final String mine = const MyCommentsRoute().location;
  final String review = const CommentReviewRoute().location;

  testWidgets('Schalter aus: kein Knopf, keine Seite, keine Anfrage', (
    WidgetTester tester,
  ) async {
    server
      ..seed(story, 'anna', 'Meiner')
      ..seed(story, 'bert', 'Seiner')
      ..accounts['anna']!.isModerator = true;
    await KeyValueGuestLikeStore(device).write(<int>[story]);
    await start(tester, isOn: false);

    await go(tester, fact);
    expect(find.byType(FactPage), findsOneWidget);
    expect(find.byType(CommentReactions), findsNothing);
    expect(find.byType(CommentSection), findsNothing);

    await go(tester, const MyStoryRoute(submissionId: 's1').location);
    expect(find.text('Mein Turm'), findsWidgets);
    expect(find.byType(CommentSection), findsNothing);

    await go(tester, const CollectionRoute().location);
    expect(find.byKey(FloatingTabBar.dotKey), findsNothing);
    await go(tester, const ProfileRoute().location);
    await tapOn(tester, find.text('Rechtliches & Konto'));
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.text('Blockierte Personen'), findsOneWidget);
    expect(find.text('Meine Kommentare'), findsNothing);

    for (final String location in <String>[mine, review]) {
      await go(tester, location);
      expect(find.byType(MapPage), findsOneWidget, reason: location);
      expect(find.byType(MyCommentsScreen), findsNothing);
      expect(find.byType(CommentReviewScreen), findsNothing);
    }
    expect(server.calls, isEmpty);
    expect(container.read(moderationCoversCommentsProvider), isFalse);
  });

  testWidgets('die Verfasserin sieht den Punkt, die Zeile und antwortet ohne '
      'gesammelt zu haben (D5)', (WidgetTester tester) async {
    server
      ..seed(story, 'bert', 'Eins')
      ..seed(story, 'bert', 'Zwei');
    await start(tester);
    expect(find.byKey(FloatingTabBar.dotKey), findsOneWidget);
    await go(tester, const CollectionRoute().location);
    expect(find.text('2 neue Kommentare'), findsOneWidget);

    await tapOn(tester, find.text('Mein Turm'));
    expect(find.text('Eins'), findsOneWidget);
    await tester.enterText(find.byKey(CommentField.inputKey), 'Danke!');
    await tester.pumpAndSettle();
    await tapOn(tester, find.byKey(CommentField.sendKey));
    expect(server.rows.last.body, 'Danke!');

    container.read(appRouterProvider).pop();
    await tester.pumpAndSettle();
    expect(find.text('2 neue Kommentare'), findsNothing);
    expect(find.byKey(FloatingTabBar.dotKey), findsNothing);
  });

  testWidgets('„Meine Kommentare“ steht im Profil, sobald es eigene gibt, und '
      'führt zur Geschichte (D1)', (WidgetTester tester) async {
    await start(tester);
    await go(tester, const ProfileRoute().location);
    await tapOn(tester, find.text('Rechtliches & Konto'));
    expect(find.text('Blockierte Personen'), findsOneWidget);
    expect(find.text('Meine Kommentare'), findsNothing);

    server.seed(story, 'anna', 'Meiner');
    container.invalidate(commentRepositoryProvider);
    await tester.pumpWidget(const SizedBox());
    await start(tester);
    await go(tester, const ProfileRoute().location);
    await tapOn(tester, find.text('Rechtliches & Konto'));
    await tapOn(tester, find.text('Meine Kommentare'));
    expect(find.byType(MyCommentsScreen), findsOneWidget);
    await tapOn(
      tester,
      find.byKey(MyCommentsScreen.storyKey(server.rows.single.id)),
    );
    expect(find.byType(FactPage), findsOneWidget);
  });

  testWidgets('die Prüfseite hat keinen Eintrag im Profil und geht über ihre '
      'Adresse', (WidgetTester tester) async {
    server
      ..seed(story, 'bert', 'Wartet', state: CommentState.pending)
      ..accounts['anna']!.isModerator = true;
    await start(tester);
    await go(tester, const ProfileRoute().location);
    await tapOn(tester, find.text('Rechtliches & Konto'));
    expect(find.text('Kommentare prüfen'), findsNothing);
    await go(tester, review);
    expect(find.text('Wartet'), findsOneWidget);
  });

  testWidgets('ohne Benutzernamen fragt das Senden erst danach, dann geht '
      'derselbe Text hinaus (B10)', (WidgetTester tester) async {
    server.accounts['anna']!
      ..username = null
      ..collected.add(story);
    auth.ownUsernames.clear();
    await start(tester);
    await go(tester, fact);
    await tester.enterText(find.byKey(CommentField.inputKey), 'Schön hier.');
    await tester.pumpAndSettle();
    await tapOn(tester, find.byKey(CommentField.sendKey));
    expect(find.byType(UsernameSheet), findsOneWidget);

    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    expect(find.text('Schön hier.'), findsOneWidget);
    expect(server.rows, isEmpty);

    await tapOn(tester, find.byKey(CommentField.sendKey));
    await tester.enterText(
      find.descendant(
        of: find.byType(UsernameSheet),
        matching: find.byType(TextField),
      ),
      'anna_m',
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    server.accounts['anna']!.username = 'anna_m';
    auth.ownUsernames['anna'] = 'anna_m';
    await tester.tap(find.byKey(UsernameSheet.saveKey));
    await tester.pumpAndSettle();
    expect(server.rows.single.body, 'Schön hier.');
  });

  testWidgets('Herzen eines Gastes gehen beim Anmelden ins Konto', (
    WidgetTester tester,
  ) async {
    auth.emit(const AuthSession.signedOut());
    await KeyValueGuestLikeStore(device).write(<int>[story]);
    await start(tester);
    expect(server.likes, isEmpty);
    auth.emit(const AuthSession.signedIn(userId: 'anna'));
    await tester.pumpAndSettle();
    expect(server.likes.keys.single, ('anna', story));
  });

  test('blockieren und aufheben laden Liste, Rangliste und Autorname neu '
      '(D7)', () async {
    final FakeLeaderboardRepository leaderboard = FakeLeaderboardRepository();
    int facts = 0;
    final ProviderContainer container = ProviderContainer(
      overrides: [
        commentRepositoryProvider.overrideWithValue(server.asUser('anna')),
        allFactsProvider.overrideWith((ref) async {
          facts++;
          return <Fact>[];
        }),
        leaderboardRepositoryProvider.overrideWithValue(leaderboard),
        moderationRepositoryProvider.overrideWithValue(
          FakeModerationRepository(),
        ),
        moderationAccountProvider.overrideWithValue('anna'),
        moderationReloadProvider.overrideWith(reloadHiddenByBlock),
      ],
    );
    addTearDown(container.dispose);
    server
      ..seed(story, 'bert', 'Eins')
      ..seed(story, 'bert', 'Zwei');
    const CommentKey key = (account: 'anna', factId: story);
    const LeaderboardKey board = (
      account: 'anna',
      filter: LeaderboardFilter.initial,
    );
    container
      ..listen(commentThreadProvider(key), (_, _) {})
      ..listen(allFactsProvider, (_, _) {})
      ..listen(leaderboardProvider(board), (_, _) {});
    Future<int> count() async {
      await pumpEventQueue();
      return container.read(commentThreadProvider(key)).commentCount;
    }

    expect(await count(), 2);
    server.accounts['anna']!.blockedPeople.add('bert');
    container.read(moderationReloadProvider)(BlockScope.player);
    expect(await count(), 0);
    expect(facts, 2);

    server.accounts['anna']!.blockedPeople.clear();
    await container
        .read(moderationProvider.notifier)
        .unblock(const BlockedPlayer(blockId: 'b', username: 'bert'));
    expect(await count(), 2);
    expect(facts, 3);
  });
}
