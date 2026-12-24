import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/book_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/features/daily/presentation/daily_map_switch.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/read_days_providers.dart';
import 'package:fact_app/features/facts/data/key_value_read_days_store.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/identity/data/key_value_last_username_store.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_header_band.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_passport.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_setting_row.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_streak_card.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/data/key_value_last_standing_store.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/level.dart';
import 'package:fact_app/features/progression/domain/level_rewards.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/progression/presentation/widgets/level_path_sheet.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/data/key_value_appearance_stores.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../../../support/text_contrast.dart';
import '../../../creator/fake_submission_repository.dart';
import '../../../identity/fake_auth_repository.dart';
import '../../../progression/fake_kiosk_repository.dart';
import '../../../progression/fake_leaderboard_repository.dart';
import '../../../progression/fake_medal_repository.dart';
import '../../../progression/fake_showcase_repository.dart';

/// Pass-Kopf, Design-Schalter und Figur im Profil (P60), durch die ganze
/// App: Weiche, Routen und Adapter sind echt, die Ablage am Gerät auch.
void main() {
  setUpAll(loadAppFonts);

  late FakeAuthRepository auth;
  late InMemoryKeyValueStore device;

  const AuthSession signedIn = AuthSession.signedIn(userId: 'user-1');
  final DateTime today = DateTime(2026, 12, 19, 9);

  setUp(() => device = InMemoryKeyValueStore());

  Future<void> pumpApp(
    WidgetTester tester, {
    AuthSession session = const AuthSession.signedOut(),
    String? username,
    int coins = 0,
    int collected = 0,
    AppLanguage language = AppLanguage.de,
    Size screen = const Size(390, 844),
    MedalBoard? board,
    MedalShowcase? showcase,
    Map<String, String> worn = const <String, String>{},
    bool offline = false,
    int xp = 0,
    int stories = 0,
    bool reducedMotion = true,
  }) async {
    auth = FakeAuthRepository(initial: session)
      ..ownUsernames['user-1'] = username
      ..ownUsernameFailure = offline ? StateError('offline') : null;
    addTearDown(auth.close);
    tester.view
      ..physicalSize = screen * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: reducedMotion);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (int count, Object error) => null,
        overrides: [
          loadRecoveryProbeProvider.overrideWithValue(() async => !offline),
          lastStandingStoreProvider.overrideWithValue(
            KeyValueLastStandingStore(device),
          ),
          lastUsernameStoreProvider.overrideWithValue(
            KeyValueLastUsernameStore(device),
          ),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(hasLaunched: true),
          ),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          mapSettledProvider.overrideWith(_Settled.new),
          authRepositoryProvider.overrideWithValue(auth),
          leaderboardRepositoryProvider.overrideWithValue(
            FakeLeaderboardRepository(),
          ),
          medalRepositoryProvider.overrideWithValue(
            FakeMedalRepository()
              ..error = offline ? StateError('offline') : null
              ..boards.addAll(<String, MedalBoard>{'user-1': ?board}),
          ),
          showcaseRepositoryProvider.overrideWithValue(
            FakeShowcaseRepository()
              ..byAccount.addAll(<String, MedalShowcase>{'user-1': ?showcase}),
          ),
          progressRepositoryProvider.overrideWithValue(
            _Coins(coins, xp: xp, offline: offline),
          ),
          kioskRepositoryProvider.overrideWithValue(
            FakeKioskRepository()
              ..equipments['user-1'] = KioskEquipment(
                version: 1,
                itemsBySlot: worn,
              )
              ..rewards['user-1'] = _rewards
              ..rewardsError = offline ? StateError('offline') : null,
          ),
          creatorAccountProvider.overrideWith(
            (ref) => ref.watch(authSessionProvider).userId,
          ),
          submissionRepositoryProvider.overrideWithValue(
            FakeSubmissionRepository()
              ..isOffline = offline
              ..list = <MySubmission>[
                // Eine wartet noch und zählt nicht mit (E-664).
                for (int i = 0; i < (stories == 0 ? 0 : stories + 1); i++)
                  MySubmission(
                    id: 'story-$i',
                    state: i == stories
                        ? SubmissionState.submitted
                        : SubmissionState.approved,
                    createdAt: DateTime.utc(2026, 12, 18),
                    title: 'Geschichte $i',
                    isReadable: true,
                  ),
              ],
          ),
          progressionAccountProvider.overrideWith(
            (ref) => ref.watch(authSessionProvider).userId,
          ),
          collectedFactsStoreForAccountProvider.overrideWith(
            (ref, String? account) => InMemoryCollectedFactsStore(<FactId>[
              for (int id = 1; id <= collected; id++) FactId(id),
            ]),
          ),
          themeChoiceStoreProvider.overrideWithValue(
            KeyValueThemeChoiceStore(device),
          ),
          figureChoiceStoreProvider.overrideWithValue(
            KeyValueFigureChoiceStore(device),
          ),
          readDaysStoreProvider.overrideWithValue(
            KeyValueReadDaysStore(device),
          ),
          readClockProvider.overrideWithValue(() => today),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
    const ProfileRoute().go(tester.element(find.byType(FloatingTabBar)));
    await tester.pumpAndSettle();
    expect(find.byType(ProfilePage), findsOneWidget);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  Finder inPassport(Finder finder) =>
      find.descendant(of: find.byType(ProfilePassport), matching: finder);

  const Key bandKey = Key('profile-header-band');
  const Key streakKey = Key('profile-streak');
  const Key guestKey = Key('profile-guest-box');
  const Key levelKey = Key('profile-level-row');

  Finder inside(Key key, Finder finder) =>
      find.descendant(of: find.byKey(key), matching: finder);

  ThemeMode themeMode(WidgetTester tester) =>
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

  testWidgets('der Kasten für Gäste führt gleich zur Registrierung (P121, '
      'Fund 25)', (tester) async {
    await pumpApp(tester);
    final Finder button = inside(guestKey, find.text('Konto erstellen'));

    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(find.byType(SignupPage), findsOneWidget);
  });

  group('Gekaufter Rahmen und Titel (P44c)', () {
    testWidgets('ohne Kauf weder Rahmen noch Titel', (tester) async {
      await pumpApp(tester, session: signedIn, username: 'janek');
      expect(
        inPassport(find.byKey(ProfilePassport.kioskFrameKey)),
        findsNothing,
      );
      expect(inPassport(find.text('Spürnase')), findsNothing);
    });

    testWidgets('Rahmen im Verlauf und Titel unter dem Namen, lesbar', (
      tester,
    ) async {
      await pumpApp(
        tester,
        session: signedIn,
        username: 'janek',
        worn: const <String, String>{
          'frame': 'frame_ocean',
          'title': 'title_spurnase',
        },
      );
      final Container frame = tester.widget<Container>(
        inPassport(find.byKey(ProfilePassport.kioskFrameKey)),
      );
      expect(
        (frame.decoration! as BoxDecoration).gradient,
        const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF1F6FB2), Color(0xFF3CC2C9)],
        ),
      );
      expect(inPassport(find.text('Spürnase')), findsOneWidget);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWidgets('englisch heißt der Titel englisch', (tester) async {
      await pumpApp(
        tester,
        session: signedIn,
        username: 'janek',
        language: AppLanguage.en,
        worn: const <String, String>{'title': 'title_spurnase'},
      );
      expect(inPassport(find.text('Sleuth')), findsOneWidget);
    });

    testWidgets('ein Gast sieht keinen Titel', (tester) async {
      await pumpApp(
        tester,
        worn: const <String, String>{'title': 'title_spurnase'},
      );
      expect(inPassport(find.text('Spürnase')), findsNothing);
    });
  });

  group('Rahmen, Siegel und Vitrine (P62)', () {
    testWidgets('der Rahmen trägt die beste Stufe, die Ecke das Siegel, '
        'neben dem Namen steht die Vitrine', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      holdPlatformViews(tester);
      await pumpApp(
        tester,
        session: signedIn,
        username: 'janek',
        board: medalBoardWith(
          tier: MedalTier.silver,
          cities: const <CityMedalProgress>[
            CityMedalProgress(
              slug: 'rom',
              names: <String, String>{'de': 'Rom'},
              have: 9,
              total: 10,
              percent: 90,
              sealed: true,
              tier: MedalTier.gold,
            ),
          ],
        ),
        showcase: const MedalShowcase(keys: <String>['collector'], version: 1),
      );
      expect(
        find.bySemanticsLabel(
          'Profilbild, Rahmen in der Farbe deiner besten Medaille: Gold, '
          'Stadtsiegel',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Vitrine: Geschichtensammler'),
        findsOneWidget,
      );
      await expectMeetsGuidelines(tester);
      semantics.dispose();
    });

    testWidgets('ohne Medaille kein Rahmen in Farbe und keine Vitrine', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester, session: signedIn, username: 'janek');
      expect(
        find.bySemanticsLabel(
          'Profilbild, Rahmen in der Farbe deiner besten Medaille: Noch keine Stufe',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('^Vitrine:')), findsNothing);
      semantics.dispose();
    });
  });

  group('Start ohne Netz (E-330)', () {
    const String stale =
        'Gerade nicht aktualisiert. Das ist der Stand vom letzten Mal.';
    const String unknown =
        'Dein Stand ließ sich nicht laden. Hast du gerade Netz?';

    testWidgets('Name und Coins vom letzten Mal, mit einem Satz dazu', (
      tester,
    ) async {
      await pumpApp(tester, session: signedIn, username: 'janek', coins: 340);
      expect(find.text(stale), findsNothing);

      await pumpApp(tester, session: signedIn, offline: true);
      expect(inPassport(find.text('janek')), findsOneWidget);
      expect(inPassport(find.text('340')), findsOneWidget);
      expect(inPassport(find.text(stale)), findsOneWidget);
      expect(findSymbolText('340'), findsOneWidget);
    });

    testWidgets('nie gesehen: Striche statt 0 und statt eines leeren Namens', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester, session: signedIn, offline: true, collected: 2);

      // Name, eigene Geschichten, Medaillen, Coins und Level. Die Fakten
      // liegen auf dem Gerät und sind immer bekannt.
      expect(inPassport(find.text('–')), findsNWidgets(5));
      expect(inPassport(find.text('0')), findsNothing);
      expect(inPassport(find.text('2')), findsOneWidget);
      expect(
        find.bySemanticsLabel('Medaillen: noch nicht bekannt'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Erstellt: noch nicht bekannt'),
        findsOneWidget,
      );
      expect(find.textContaining('Tagestourist'), findsNothing);
      expect(inPassport(find.text('Entdecker')), findsNothing);
      expect(inPassport(find.text(unknown)), findsOneWidget);
      expect(
        find.bySemanticsLabel('Benutzername: noch nicht bekannt'),
        // Im Pass und in den Einstellungen.
        findsNWidgets(2),
      );
      expect(
        find.bySemanticsLabel('Coins: noch nicht bekannt'),
        findsOneWidget,
      );
      expect(findSymbolText('0'), findsNothing);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      semantics.dispose();
    });

    testWidgets('auf Englisch', (tester) async {
      await pumpApp(
        tester,
        session: signedIn,
        offline: true,
        language: AppLanguage.en,
      );
      expect(
        inPassport(find.text('We couldn’t load your numbers. Are you online?')),
        findsOneWidget,
      );
    });

    testWidgets('ein Gast sieht keinen Hinweis', (tester) async {
      await pumpApp(tester, offline: true);
      expect(inPassport(find.text('0')), findsWidgets);
      expect(find.text(stale), findsNothing);
      expect(find.text(unknown), findsNothing);
    });
  });

  group('Pass-Kopf', () {
    testWidgets('mit Konto: Name, Fakten, Münzen und Serie', (tester) async {
      await device.writeString(
        KeyValueReadDaysStore.storageKey,
        '2026-12-16,2026-12-17,2026-12-18',
      );
      await pumpApp(
        tester,
        session: signedIn,
        username: 'janek',
        coins: 340,
        collected: 12,
      );

      expect(inside(bandKey, find.text('REISEPASS')), findsOneWidget);
      expect(inside(bandKey, find.text('Mein Profil')), findsOneWidget);
      expect(inPassport(find.text('janek')), findsOneWidget);
      expect(inPassport(find.text('12')), findsOneWidget);
      expect(inPassport(find.text('340')), findsOneWidget);
      // Heute noch nicht gelesen: die Serie von gestern zählt noch.
      expect(
        inside(streakKey, find.text('3 Tage in Folge gelesen')),
        findsOneWidget,
      );
      expect(
        inside(
          streakKey,
          find.text(
            'Lies jeden Tag mindestens eine Geschichte. Ein Tag Pause setzt '
            'den Zähler auf 0.',
          ),
        ),
        findsOneWidget,
      );
      expect(inPassport(find.text('Gast')), findsNothing);
      expect(auth.ownUsernameRequests, <String>['user-1']);
    });

    testWidgets('ein Screenreader hört Zahl und Bedeutung zusammen', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester, session: signedIn, coins: 340, collected: 1);

      expect(find.bySemanticsLabel('Fakten: 1'), findsOneWidget);
      expect(find.bySemanticsLabel('Coins: 340'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('ein Konto ohne Namen heißt „Entdecker“', (tester) async {
      await pumpApp(tester, session: signedIn);
      expect(inPassport(find.text('Entdecker')), findsOneWidget);
    });

    testWidgets('als Gast: „Gast“ und der Satz, wo der Fortschritt liegt', (
      tester,
    ) async {
      await pumpApp(tester, collected: 2);

      expect(inPassport(find.text('Gast')), findsOneWidget);
      expect(
        inPassport(
          find.text(
            'Nicht angemeldet. Dein Fortschritt wird auf diesem Gerät '
            'gespeichert.',
          ),
        ),
        findsOneWidget,
      );
      expect(inPassport(find.text('2')), findsOneWidget);
      expect(
        inside(streakKey, find.text('0 Tage in Folge gelesen')),
        findsOneWidget,
      );
      expect(auth.ownUsernameRequests, isEmpty);
    });

    testWidgets('keine Passnummer: die PWA rechnet sie aus der Konto-ID', (
      tester,
    ) async {
      await pumpApp(tester, session: signedIn, username: 'janek');
      expect(inside(bandKey, find.textContaining('#')), findsNothing);
      expect(inPassport(find.textContaining('#')), findsNothing);
    });

    testWidgets('auf Englisch', (tester) async {
      await pumpApp(
        tester,
        session: signedIn,
        username: 'janek',
        coins: 5,
        collected: 1,
        language: AppLanguage.en,
      );
      expect(inside(bandKey, find.text('PASSPORT')), findsOneWidget);
      for (final String label in <String>[
        'STORIES',
        'CREATED',
        'MEDALS',
        'COINS',
        'All levels ›',
        'Next level: Curious · +100 coins',
      ]) {
        expect(inPassport(find.text(label)), findsOneWidget, reason: label);
      }
      expect(
        inside(streakKey, find.text('0-day reading streak')),
        findsOneWidget,
      );
    });
  });

  group('Aufbau wie im Prototyp (P123)', () {
    testWidgets('mit Konto: Kopfband, Pass, Lese-Serie, ohne Gast-Kasten', (
      tester,
    ) async {
      await pumpApp(tester, session: signedIn, username: 'janek');

      final Rect band = tester.getRect(find.byKey(bandKey));
      final Rect pass = tester.getRect(find.byType(ProfilePassport));
      final Rect streak = tester.getRect(find.byKey(streakKey));
      expect(pass.top - band.bottom, 12);
      expect(streak.top - pass.bottom, 12);
      expect(band.left, 16);
      expect(band.right, 374);
      expect(find.byKey(guestKey), findsNothing);
    });

    testWidgets('als Gast: der Kasten zum Konto zwischen Pass und Serie', (
      tester,
    ) async {
      await pumpApp(tester);

      final Rect pass = tester.getRect(find.byType(ProfilePassport));
      final Rect guest = tester.getRect(find.byKey(guestKey));
      final Rect streak = tester.getRect(find.byKey(streakKey));
      expect(guest.top - pass.bottom, 12);
      expect(streak.top - guest.bottom, 12);
      expect(
        inside(guestKey, find.text('Mit Konto geht noch mehr')),
        findsOneWidget,
      );
      // E-365: der Satz der PWA verspricht gemeinsames Spielen und
      // Kommentare, die es in der ersten Fassung nicht gibt.
      expect(find.textContaining('gemeinsam spielen'), findsNothing);
      expect(find.textContaining('Kommentare'), findsNothing);
      expect(
        inside(guestKey, find.textContaining('kostenlosen Konto')),
        findsOneWidget,
      );
    });

    testWidgets('vier Zahlen: Fakten, eigene Geschichten, Medaillen, Coins', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(
        tester,
        session: signedIn,
        username: 'janek',
        coins: 340,
        collected: 12,
        stories: 2,
        board: medalBoardWith(),
      );

      for (final String heard in <String>[
        'Fakten: 12',
        'Erstellt: 2',
        'Medaillen: 1',
        'Coins: 340',
      ]) {
        expect(find.bySemanticsLabel(heard), findsOneWidget, reason: heard);
      }
      // Eigene Geschichten haben keine Fotos.
      expect(find.text('📸'), findsNothing);
      // Nebeneinander in dieser Reihenfolge.
      final List<double> x = <double>[
        for (final String label in <String>[
          'FAKTEN',
          'ERSTELLT',
          'MEDAILLEN',
          'COINS',
        ])
          tester.getCenter(inPassport(find.text(label))).dx,
      ];
      expect(x, orderedEquals(<double>[...x]..sort()));
      semantics.dispose();
    });

    testWidgets('Level, XP, nächste Belohnung und „Alle Level“', (
      tester,
    ) async {
      await pumpApp(tester, session: signedIn, username: 'janek', xp: 620);

      for (final String text in <String>[
        'Insider',
        'LEVEL 6',
        '620 / 750 XP',
        'Nächstes Level: Stadtkenner · +350 Coins',
        'Alle Level ›',
      ]) {
        expect(inside(levelKey, find.text(text)), findsOneWidget, reason: text);
      }
      await tester.tap(find.byKey(levelKey));
      await tester.pumpAndSettle();
      expect(find.byType(LevelPathSheet), findsOneWidget);
    });

    testWidgets('im letzten Level steht kein nächstes', (tester) async {
      await pumpApp(tester, session: signedIn, username: 'janek', xp: 2400);
      expect(inside(levelKey, find.text('Legende')), findsOneWidget);
      expect(
        inside(levelKey, find.text('Höchstes Level erreicht')),
        findsOneWidget,
      );
      expect(inside(levelKey, find.text('2400 XP')), findsOneWidget);
    });

    testWidgets('ein Gast bekommt keine Coins versprochen', (tester) async {
      await pumpApp(tester);
      expect(
        inside(levelKey, find.text('Nächstes Level: Neugieriger')),
        findsOneWidget,
      );
      expect(inside(levelKey, find.textContaining('Coins')), findsNothing);
    });

    for (final (AppLanguage language, double width, double scale)
        in <(AppLanguage, double, double)>[
          (AppLanguage.de, 390, 1),
          (AppLanguage.en, 390, 1),
          (AppLanguage.de, 320, 1),
          (AppLanguage.de, 390, 2),
          (AppLanguage.de, 320, 2),
        ]) {
      testWidgets('weiße Schrift im Kopfband erreicht überall 4,5 : 1 '
          '(${language.code}, $width px, Schrift $scale)', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(
          tester,
          session: signedIn,
          language: language,
          screen: Size(width, 844),
        );
        final Rect band = tester.getRect(find.byKey(bandKey));
        final LinearGradient gradient =
            (tester.widget<DecoratedBox>(find.byKey(bandKey)).decoration
                        as BoxDecoration)
                    .gradient!
                as LinearGradient;
        // Gold gibt es noch, sonst wäre der Verlauf weg.
        expect(gradient.colors.last, const Color(0xFFF5C518));
        for (final Element text in inside(
          bandKey,
          find.textContaining(RegExp('[A-Za-z]')),
        ).evaluate()) {
          final Rect box = tester.getRect(find.byWidget(text.widget));
          for (final Offset corner in <Offset>[
            box.topLeft,
            box.topRight,
            box.bottomLeft,
            box.bottomRight,
          ]) {
            final Color ground = _colorAt(
              gradient,
              corner - band.topLeft,
              band.size,
            );
            expect(
              contrastBetween(const Color(0xFFFFFFFF), ground),
              greaterThanOrEqualTo(4.5),
              reason: '${(text.widget as Text).data} an $corner auf $ground',
            );
          }
        }
      });
    }

    testWidgets('der Balken wächst in 0,5 s, bei weniger Bewegung sofort', (
      tester,
    ) async {
      Future<double> pumpBar(double percent, {required bool reduced}) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Center(
                child: SizedBox(
                  width: 200,
                  child: ProfileLevelBar(percent: percent, isMaxed: false),
                ),
              ),
            ),
          ),
        );
        return tester.getSize(find.byKey(ProfileLevelBar.fillKey)).width;
      }

      expect(await pumpBar(20, reduced: false), 40);
      expect(await pumpBar(80, reduced: false), 40);
      await tester.pump(const Duration(milliseconds: 250));
      final double half = tester
          .getSize(find.byKey(ProfileLevelBar.fillKey))
          .width;
      expect(half, inExclusiveRange(60, 160));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.getSize(find.byKey(ProfileLevelBar.fillKey)).width, 160);

      expect(await pumpBar(10, reduced: true), 20);
    });

    testWidgets('die Flamme schwebt zweimal und steht dann, bei weniger '
        'Bewegung gar nicht', (tester) async {
      Future<void> pumpCard({required bool reduced}) => tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: FactTheme.light(),
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Material(
              child: ProfileStreakCard(
                strings: AppStrings.of(AppLanguage.de),
                days: 3,
              ),
            ),
          ),
        ),
      );
      double y() => tester.getTopLeft(findSymbol(AppSymbols.flame)).dy;

      await pumpCard(reduced: false);
      final double rest = y();
      // Halbe Strecke eines Durchgangs von 2 s: oben, 5 px höher.
      await tester.pump(const Duration(seconds: 1));
      expect(y(), closeTo(rest - 5, 0.01));
      await tester.pump(const Duration(seconds: 1));
      expect(y(), closeTo(rest, 0.01));
      await tester.pump(const Duration(seconds: 1));
      expect(y(), closeTo(rest - 5, 0.01));
      // Nach 4 s Ruhe: was länger als 5 s läuft, braucht einen Ausschalter
      // (WCAG 2.2.2).
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(y(), closeTo(rest, 0.01));
      expect(tester.hasRunningAnimations, isFalse);

      await pumpCard(reduced: true);
      await tester.pump(const Duration(seconds: 1));
      expect(y(), closeTo(rest, 0.01));
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Einstellungen wie im Prototyp (P123)', () {
    Finder settingLabels() => find.descendant(
      of: find.byType(ProfileSettingRow),
      matching: find.byWidgetPredicate(
        (Widget w) => w is WholeWordText && w.key == ProfileSettingRow.labelKey,
      ),
    );

    List<String> order(WidgetTester tester) => <String>[
      for (final WholeWordText label in tester.widgetList<WholeWordText>(
        settingLabels(),
      ))
        label.text,
    ];

    testWidgets('mit Konto, in dieser Reihenfolge', (tester) async {
      await pumpApp(tester, session: signedIn, username: 'janek');
      expect(order(tester), <String>[
        'Benutzername',
        'Sprache',
        'Design',
        'Schriftgröße',
        'Avatar',
        'Geschichte des Tages auf der Karte',
        'In der Rangliste zeigen',
        'Einführung noch einmal zeigen',
      ]);
      expect(find.text('@janek'), findsOneWidget);
      // Einmalig (Runde 2): kein Knopf zum Ändern.
      expect(find.text('Username ändern'), findsNothing);
    });

    testWidgets('als Gast und ohne Namen', (tester) async {
      await pumpApp(tester);
      expect(order(tester).first, 'Benutzername');
      expect(find.text('Anmelden erforderlich'), findsOneWidget);

      await pumpApp(tester, session: signedIn);
      expect(find.text('Noch nicht gesetzt'), findsOneWidget);
    });

    testWidgets('ohne Netz und nie gesehen: ein Strich, keine Behauptung', (
      tester,
    ) async {
      await pumpApp(tester, session: signedIn, offline: true);
      expect(find.text('Noch nicht gesetzt'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ProfileSettingRow),
          matching: find.text('–'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Zeichen in den Knöpfen von Design und Avatar, und der '
        'Schalter steht rechts neben seinem Text', (tester) async {
      await pumpApp(tester);
      Finder chip(AppSymbol icon, String label) => find.ancestor(
        of: find.text(label),
        matching: find.ancestor(
          of: findSymbol(icon),
          matching: find.byWidgetPredicate(
            (Widget w) => w is Row && w.mainAxisSize == MainAxisSize.min,
          ),
        ),
      );
      expect(chip(BookSymbols.sun, 'Hell'), findsOneWidget);
      expect(chip(BookSymbols.moon, 'Dunkel'), findsOneWidget);
      expect(chip(BookSymbols.figureMale, 'Männlich'), findsOneWidget);
      expect(chip(BookSymbols.figureFemale, 'Weiblich'), findsOneWidget);

      final Rect text = tester.getRect(
        find.text('Goldener Kreis auf der Karte'),
      );
      final Rect toggle = tester.getRect(find.byType(DailyMapSwitch));
      expect(toggle.left, greaterThanOrEqualTo(text.right));
      expect(toggle.right, closeTo(390 - 16 - 1 - 16, 6));
    });

    testWidgets('das gewählte Design ist hell schwarz, dunkel gold, die '
        'übrigen Knöpfe rot', (tester) async {
      BoxDecoration of(String label) =>
          tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.text(label),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;

      await pumpApp(tester);
      expect(of('Hell').color, const Color(0xFF1A1208));
      expect(of('Hell').boxShadow, isNull);
      expect(of('Männlich').color, FactColors.light.redFill);
      expect(of('Männlich').boxShadow, isNull);
      expect(of('Normal').color, FactColors.light.redFill);
      expect(of('Normal').boxShadow, isNotNull);

      await tapText(tester, 'Dunkel');
      expect(of('Dunkel').color, const Color(0xFFF5C518));
    });

    testWidgets('die Farbe des Shirts steht neben „Avatar“', (tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester);
      expect(
        find.bySemanticsLabel(RegExp('T-Shirt-Farbe: Standard')),
        findsOneWidget,
      );
      await pumpApp(
        tester,
        session: signedIn,
        username: 'janek',
        worn: const <String, String>{'shirt': 'shirt_forest'},
      );
      expect(
        find.bySemanticsLabel(RegExp('T-Shirt-Farbe: T-Shirt Waldgrün')),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('Design hell und dunkel', () {
    testWidgets('die App startet hell, wie die PWA', (tester) async {
      await pumpApp(tester);
      expect(themeMode(tester), ThemeMode.light);
    });

    testWidgets('„Dunkel“ in den Einstellungen schaltet sofort um und wird '
        'gemerkt', (tester) async {
      await pumpApp(tester);
      await tapText(tester, 'Dunkel');

      expect(themeMode(tester), ThemeMode.dark);
      expect(device.readString(KeyValueThemeChoiceStore.storageKey), 'dark');

      await tapText(tester, 'Hell');
      expect(themeMode(tester), ThemeMode.light);
    });

    testWidgets('der Knopf im Kopfband schaltet um und sagt, was gilt', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester);
      final Finder toggle = find.byKey(ProfileHeaderBand.themeToggleKey);

      expect(
        tester.getSemantics(toggle),
        isSemantics(label: 'Design', value: 'Hell', isButton: true),
      );
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(themeMode(tester), ThemeMode.dark);
      expect(
        tester.getSemantics(toggle),
        isSemantics(label: 'Design', value: 'Dunkel', isButton: true),
      );
      semantics.dispose();
    });

    for (final bool dark in <bool>[false, true]) {
      testWidgets('der Knopf im Kopfband hebt sich vom Verlauf ab, '
          '${dark ? 'dunkel' : 'hell'} (P121, Fund 25)', (tester) async {
        if (dark) {
          await device.writeString(KeyValueThemeChoiceStore.storageKey, 'dark');
        }
        await pumpApp(tester);
        final Finder toggle = find.byKey(ProfileHeaderBand.themeToggleKey);
        final Color ground = tester
            .widget<Material>(
              find.descendant(of: toggle, matching: find.byType(Material)),
            )
            .color!;
        final Icon icon = tester.widget<Icon>(
          find.descendant(of: toggle, matching: find.byType(Icon)),
        );

        // Rechts endet der Verlauf in Gold, darauf war der gelbe Mond weg.
        expect(
          contrastRatioOf(
            icon.color!,
            Color.alphaBlend(ground, ProfileHeaderBand.gold),
          ),
          greaterThanOrEqualTo(3),
        );
        expect(
          icon.icon,
          dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
        );
      });
    }

    testWidgets('dunkel übersteht den Neustart', (tester) async {
      await device.writeString(KeyValueThemeChoiceStore.storageKey, 'dark');
      await pumpApp(tester);
      expect(themeMode(tester), ThemeMode.dark);
    });
  });

  group('Figur', () {
    testWidgets('ohne Wahl: Hinweis, und die Vorgabe ist gewählt', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(
        find.text(
          'Wähl deinen Avatar. Er läuft als deine Figur über die Karte.',
        ),
        findsOneWidget,
      );
      expect(inPassport(findSymbol(BookSymbols.figureMale)), findsOneWidget);
    });

    testWidgets('„Weiblich“ wird gemerkt, der Hinweis geht, der Pass folgt', (
      tester,
    ) async {
      await pumpApp(tester);
      await tapText(tester, 'Weiblich');

      expect(device.readString(KeyValueFigureChoiceStore.storageKey), 'female');
      expect(find.textContaining('Wähl deinen Avatar'), findsNothing);
      expect(inPassport(findSymbol(BookSymbols.figureFemale)), findsOneWidget);
    });

    testWidgets('die Wahl übersteht den Neustart', (tester) async {
      await device.writeString(KeyValueFigureChoiceStore.storageKey, 'female');
      await pumpApp(tester);
      expect(find.textContaining('Wähl deinen Avatar'), findsNothing);
      expect(inPassport(findSymbol(BookSymbols.figureFemale)), findsOneWidget);
    });
  });

  group('Barrierefreiheit', () {
    // So hoch, dass das ganze Profil über der Tab-Leiste liegt. Die
    // Kontrastprüfung sieht nicht, dass ein Text unter der Leiste verdeckt
    // ist, und maß sonst Schrift gegen die Leiste statt gegen ihren Grund.
    const Size tall = Size(390, 2400);

    for (final ThemeChoice theme in ThemeChoice.values) {
      testWidgets('als Gast, ${theme.name}', (tester) async {
        holdPlatformViews(tester);
        await device.writeString(
          KeyValueThemeChoiceStore.storageKey,
          theme.storageValue,
        );
        await pumpApp(tester, screen: tall);
        await expectMeetsGuidelines(tester);
      });

      testWidgets('angemeldet, ${theme.name}', (tester) async {
        holdPlatformViews(tester);
        await device.writeString(
          KeyValueThemeChoiceStore.storageKey,
          theme.storageValue,
        );
        await pumpApp(
          tester,
          session: signedIn,
          username: 'janek',
          coins: 340,
          collected: 12,
          screen: tall,
        );
        await expectMeetsGuidelines(tester);
      });
    }

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('nichts läuft über bei 320 px und doppelter Schrift '
          '(${language.code})', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(
          tester,
          session: signedIn,
          username: 'ein_sehr_langer_benutzername_2026',
          coins: 123456,
          collected: 9999,
          language: language,
          screen: const Size(320, 640),
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('kein Wort bricht mittendrin bei 320 px und doppelter '
          'Schrift (${language.code})', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final (AuthSession session, int xp) in <(AuthSession, int)>[
          (const AuthSession.signedOut(), 0),
          for (final LevelTier tier in levelTiers) (signedIn, tier.xp),
        ]) {
          await pumpApp(
            tester,
            session: session,
            username: 'janek',
            coins: 123456,
            collected: 9999,
            xp: xp,
            language: language,
            screen: const Size(320, 4200),
          );
          for (final RenderParagraph text
              in tester.renderObjectList<RenderParagraph>(
                find.descendant(
                  of: find.byType(ProfilePage),
                  matching: find.byType(RichText),
                ),
              )) {
            // Ein Text mit `maxLines: 1` kürzt, statt zu brechen.
            if (text.maxLines == 1) continue;
            expect(
              text.size.width + 0.01,
              greaterThanOrEqualTo(text.getMinIntrinsicWidth(double.infinity)),
              reason: text.text.toPlainText(),
            );
          }
        }
      });
    }
  });
}

/// Die Karte steht schon, damit das Tutorial ohne Kameraflug beginnen darf.
class _Settled extends MapSettledNotifier {
  @override
  bool build() => true;
}

/// Ein Konto mit [coins] Münzen.
final class _Coins implements ProgressRepository {
  const _Coins(this.coins, {this.xp = 0, this.offline = false});

  final int coins;
  final int xp;
  final bool offline;

  @override
  Future<ProgressSnapshot> read(String userId) async => offline
      ? throw const ProgressUnavailable('SocketException')
      : ProgressSnapshot(coinBalance: coins, xp: xp, score: 0);
}

/// Münzen je Level, wie `get_my_level_rewards` sie nennt.
final LevelRewards _rewards = LevelRewards(
  xp: 0,
  level: 1,
  steps: <LevelReward>[
    for (final LevelTier tier in levelTiers)
      LevelReward(level: tier.level, minXp: tier.xp, coins: tier.level * 50),
  ],
);

/// Die Farbe eines Verlaufs an einem Punkt der Fläche, wie Flutter sie malt.
Color _colorAt(LinearGradient gradient, Offset at, Size size) {
  final Offset from = (gradient.begin as Alignment).alongSize(size);
  final Offset to = (gradient.end as Alignment).alongSize(size);
  final Offset way = to - from;
  final Offset gone = at - from;
  final double t = ((gone.dx * way.dx + gone.dy * way.dy) / way.distanceSquared)
      .clamp(0, 1);
  final List<double> stops = gradient.stops ?? const <double>[0, 1];
  for (int i = 1; i < stops.length; i++) {
    if (t <= stops[i]) {
      final double span = stops[i] - stops[i - 1];
      return Color.lerp(
        gradient.colors[i - 1],
        gradient.colors[i],
        span == 0 ? 1 : (t - stops[i - 1]) / span,
      )!;
    }
  }
  return gradient.colors.last;
}
