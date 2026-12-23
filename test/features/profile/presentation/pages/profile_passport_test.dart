import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tour_store.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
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
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:fact_app/features/profile/presentation/widgets/profile_passport.dart';
import 'package:fact_app/features/progression/application/kiosk_providers.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/data/key_value_last_standing_store.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/kiosk.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/data/key_value_appearance_stores.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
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
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (int count, Object error) => null,
        overrides: [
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
          tourStoreProvider.overrideWithValue(
            InMemoryTourStore(hasSeenTour: true),
          ),
          mapSettledProvider.overrideWith(_Settled.new),
          authRepositoryProvider.overrideWithValue(auth),
          leaderboardRepositoryProvider.overrideWithValue(
            FakeLeaderboardRepository(),
          ),
          medalRepositoryProvider.overrideWithValue(
            FakeMedalRepository()
              ..boards.addAll(<String, MedalBoard>{'user-1': ?board}),
          ),
          showcaseRepositoryProvider.overrideWithValue(
            FakeShowcaseRepository()
              ..byAccount.addAll(<String, MedalShowcase>{'user-1': ?showcase}),
          ),
          progressRepositoryProvider.overrideWithValue(
            _Coins(coins, offline: offline),
          ),
          kioskRepositoryProvider.overrideWithValue(
            FakeKioskRepository()
              ..equipments['user-1'] = KioskEquipment(
                version: 1,
                itemsBySlot: worn,
              ),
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

  ThemeMode themeMode(WidgetTester tester) =>
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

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
      expect(find.text('🪙 340'), findsOneWidget);
    });

    testWidgets('nie gesehen: Striche statt 0 und statt eines leeren Namens', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester, session: signedIn, offline: true, collected: 2);

      expect(inPassport(find.text('–')), findsNWidgets(2));
      expect(inPassport(find.text('0')), findsNothing);
      expect(inPassport(find.text('Entdecker')), findsNothing);
      expect(inPassport(find.text(unknown)), findsOneWidget);
      expect(
        find.bySemanticsLabel('Benutzername: noch nicht bekannt'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Coins: noch nicht bekannt'),
        findsOneWidget,
      );
      expect(find.text('🪙 0'), findsNothing);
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

      expect(inPassport(find.text('REISEPASS')), findsOneWidget);
      expect(inPassport(find.text('janek')), findsOneWidget);
      expect(inPassport(find.text('12')), findsOneWidget);
      expect(inPassport(find.text('340')), findsOneWidget);
      // Heute noch nicht gelesen: die Serie von gestern zählt noch.
      expect(inPassport(find.text('3 Tage in Folge gelesen')), findsOneWidget);
      expect(
        inPassport(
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

      expect(find.bySemanticsLabel('1 Fakten'), findsOneWidget);
      expect(find.bySemanticsLabel('340 Coins'), findsOneWidget);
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
      expect(inPassport(find.text('0 Tage in Folge gelesen')), findsOneWidget);
      expect(auth.ownUsernameRequests, isEmpty);
    });

    testWidgets('keine Passnummer: die PWA rechnet sie aus der Konto-ID', (
      tester,
    ) async {
      await pumpApp(tester, session: signedIn, username: 'janek');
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
      expect(inPassport(find.text('PASSPORT')), findsOneWidget);
      expect(inPassport(find.text('FACTS')), findsOneWidget);
      expect(inPassport(find.text('COINS')), findsOneWidget);
      expect(inPassport(find.text('0-day reading streak')), findsOneWidget);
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

    testWidgets('der Knopf im Pass schaltet um und sagt, was gilt', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpApp(tester);
      final Finder toggle = find.byKey(ProfilePassport.themeToggleKey);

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
      expect(inPassport(find.text('👦')), findsOneWidget);
    });

    testWidgets('„Weiblich“ wird gemerkt, der Hinweis geht, der Pass folgt', (
      tester,
    ) async {
      await pumpApp(tester);
      await tapText(tester, 'Weiblich');

      expect(device.readString(KeyValueFigureChoiceStore.storageKey), 'female');
      expect(find.textContaining('Wähl deinen Avatar'), findsNothing);
      expect(inPassport(find.text('👧')), findsOneWidget);
    });

    testWidgets('die Wahl übersteht den Neustart', (tester) async {
      await device.writeString(KeyValueFigureChoiceStore.storageKey, 'female');
      await pumpApp(tester);
      expect(find.textContaining('Wähl deinen Avatar'), findsNothing);
      expect(inPassport(find.text('👧')), findsOneWidget);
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
  const _Coins(this.coins, {this.offline = false});

  final int coins;
  final bool offline;

  @override
  Future<ProgressSnapshot> read(String userId) async => offline
      ? throw const ProgressUnavailable('SocketException')
      : ProgressSnapshot(coinBalance: coins, xp: 0, score: 0);
}
