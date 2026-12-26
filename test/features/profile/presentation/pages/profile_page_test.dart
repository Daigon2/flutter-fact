import 'dart:async';

import 'package:fact_app/app/account/account_deletion.dart';
import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/app_version.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_overlay.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/city/presentation/pages/city_picture_credits_page.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_header_card.dart';
import 'package:fact_app/features/daily/presentation/daily_map_switch.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/entities/account_deletion_outcome.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/pages/login_page.dart';
import 'package:fact_app/features/identity/presentation/pages/new_password_page.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/identity/presentation/pages/splash_page.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/pages/blocked_people_page.dart';
import 'package:fact_app/features/profile/presentation/pages/imprint_page.dart';
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:fact_app/features/progression/application/leaderboard_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:fact_app/features/progression/presentation/widgets/ranking_visibility_switch.dart';
import 'package:fact_app/features/settings/application/text_size_providers.dart';
import 'package:fact_app/features/settings/domain/text_size.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../services/links/fake_link_opener.dart';
import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../../identity/fake_auth_repository.dart';
import '../../../moderation/fake_moderation_repository.dart';
import '../../../progression/fake_leaderboard_repository.dart';
import '../../../progression/fake_medal_repository.dart';

/// Profil, Rückweg aus der Anmeldung, Schriftgröße und „Neues Passwort“
/// (P40), durch die ganze App: Weiche, Routen und Adapter sind echt.
void main() {
  setUpAll(loadAppFonts);

  late FakeAuthRepository auth;
  late InMemoryFirstLaunchStore firstLaunch;
  late InMemoryTextSizeStore textSize;
  late FakeLeaderboardRepository leaderboard;
  late FakeMedalRepository medals;
  late FakeLinkOpener links;

  const AuthSession signedIn = AuthSession.signedIn(userId: 'user-1');

  Future<void> pumpApp(
    WidgetTester tester, {
    AuthSession session = const AuthSession.signedOut(),
    TextSize size = TextSize.normal,
    AppLanguage language = AppLanguage.de,
    Size screen = const Size(390, 844),
    bool linkOpens = true,
    bool inAppDeletion = false,
    bool play = false,
  }) async {
    links = FakeLinkOpener(succeeds: linkOpens);
    auth = FakeAuthRepository(initial: session);
    addTearDown(auth.close);
    firstLaunch = InMemoryFirstLaunchStore(hasLaunched: true);
    textSize = InMemoryTextSizeStore(size: size);
    medals = FakeMedalRepository()..boards['user-1'] = medalBoardWith();
    leaderboard = FakeLeaderboardRepository()
      ..players = const <RankedPlayer>[
        RankedPlayer(handle: 'h1', username: 'anna', score: 90, rank: 1),
      ]
      ..ownByAccount = const <String, RankedPlayer?>{
        'user-1': RankedPlayer(
          handle: 'h2',
          username: 'ich',
          score: 10,
          rank: 37,
        ),
      };
    tester.view
      ..physicalSize = screen * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          newFeaturesProvider.overrideWithValue(<NewFeature>{
            if (play) NewFeature.play,
          }),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(firstLaunch),
          tutorialStoreProvider.overrideWithValue(
            InMemoryTutorialStore(hasSeenTutorial: true),
          ),
          mapSettledProvider.overrideWith(_Settled.new),
          textSizeStoreProvider.overrideWithValue(textSize),
          authRepositoryProvider.overrideWithValue(auth),
          leaderboardRepositoryProvider.overrideWithValue(leaderboard),
          medalRepositoryProvider.overrideWithValue(medals),
          progressionAccountProvider.overrideWith(
            (ref) => ref.watch(authSessionProvider).userId,
          ),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
          moderationAccountProvider.overrideWith(
            (ref) => ref.watch(authSessionProvider).userId,
          ),
          moderationRepositoryProvider.overrideWithValue(
            FakeModerationRepository()
              ..blocked = <BlockedEntry>[
                const BlockedPlayer(blockId: 'b1', username: 'bert'),
              ],
          ),
          linkOpenerProvider.overrideWithValue(links),
          inAppAccountDeletionProvider.overrideWithValue(inAppDeletion),
        ],
        child: const FactApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openProfile(WidgetTester tester) async {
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

  group('Barrierefreiheit (P20)', () {
    testWidgets('als Gast', (WidgetTester tester) async {
      holdPlatformViews(tester);
      await pumpApp(tester, screen: _tall);
      await openProfile(tester);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWidgets('angemeldet', (WidgetTester tester) async {
      holdPlatformViews(tester);
      await pumpApp(tester, session: signedIn, screen: _tall);
      await openProfile(tester);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  });

  group('Bereiche', () {
    testWidgets('Rechtliches ist zu und klappt auf und wieder zu', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);
      expect(find.text(ProfilePage.privacyAddress), findsNothing);

      await tapText(tester, 'Rechtliches & Konto');
      expect(find.text('Datenschutz'), findsOneWidget);
      expect(find.text(ProfilePage.privacyAddress), findsOneWidget);
      // P83: anders als in der PWA ist das Impressum da (E-249).
      expect(find.text('Impressum'), findsOneWidget);

      await tapText(tester, 'Rechtliches & Konto');
      expect(find.text(ProfilePage.privacyAddress), findsNothing);
    });

    testWidgets(
      'ein Tipp auf die Adresse öffnet die Datenschutzerklärung (P72)',
      (WidgetTester tester) async {
        await pumpApp(tester);
        await openProfile(tester);
        await tapText(tester, 'Rechtliches & Konto');

        await tapText(tester, ProfilePage.privacyAddress);

        expect(links.opened, <Uri>[privacyPolicyUri]);
        expect(find.byType(SnackBar), findsNothing);
        expect(
          tester.getSemantics(
            find.bySemanticsLabel(ProfilePage.privacyAddress),
          ),
          isSemantics(isLink: true, hasTapAction: true),
        );
      },
    );

    testWidgets('ohne Browser sagt das Profil, wo die Seite steht (P72)', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, linkOpens: false);
      await openProfile(tester);
      await tapText(tester, 'Rechtliches & Konto');

      await tapText(tester, ProfilePage.privacyAddress);

      expect(links.opened, <Uri>[privacyPolicyUri]);
      expect(
        find.text(
          'Die Datenschutzerklärung ließ sich nicht öffnen. Du findest sie '
          'unter fact-cityguide.netlify.app/privacy.html.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('der Kopf sagt einem Screenreader, ob er offen ist', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);
      final Finder header = find.bySemanticsLabel('Rechtliches & Konto');

      expect(
        tester.getSemantics(header),
        isSemantics(isButton: true, hasExpandedState: true, isExpanded: false),
      );
      await tapText(tester, 'Rechtliches & Konto');
      expect(
        tester.getSemantics(header),
        isSemantics(isButton: true, hasExpandedState: true, isExpanded: true),
      );
    });

    testWidgets('die Sprache wechselt sofort, auf Englisch steht nichts '
        'Deutsches', (WidgetTester tester) async {
      await pumpApp(tester);
      await openProfile(tester);

      await tapText(tester, 'EN');

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Einstellungen'), findsNothing);
      expect(find.text('Schriftgröße'), findsNothing);
    });
  });

  group('Medaillen (P23)', () {
    testWidgets('mit Konto: Einleitung und Karten im aufklappbaren Bereich', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);
      expect(find.text('Geschichtensammler'), findsNothing);

      await tapText(tester, 'Medaillen');
      expect(
        find.text(
          'Medaillen verdienst du unterwegs. Kaufen kann man sie nicht.',
        ),
        findsOneWidget,
      );
      expect(find.text('Geschichtensammler'), findsOneWidget);
      expect(medals.calls, <String>['user-1']);
    });

    testWidgets('ein Gast bekommt einen Satz und fragt nichts', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);

      await tapText(tester, 'Medaillen');
      expect(
        find.text('Medaillen verdienst du mit einem Konto.'),
        findsOneWidget,
      );
      expect(medals.calls, isEmpty);
    });
  });

  group('Rangliste (P10)', () {
    testWidgets('lädt erst beim Aufklappen, und jedes Mal neu', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);
      expect(leaderboard.topReads, 0);

      await tapText(tester, 'Rangliste');
      expect(find.text('anna'), findsOneWidget);
      expect(find.text('Dein Rang'), findsOneWidget);
      expect(leaderboard.topReads, 1);

      await tapText(tester, 'Rangliste');
      await tapText(tester, 'Rangliste');
      expect(leaderboard.topReads, 2);
    });

    testWidgets('ein Gast sieht den Bereich nicht und fragt nichts', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);

      expect(find.text('Rangliste'), findsNothing);
      expect(leaderboard.topReads, 0);
      expect(leaderboard.ownReads, isEmpty);
    });

    testWidgets('der Platz im Reisebuch führt ins Profil', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      const CollectionRoute().go(tester.element(find.byType(FloatingTabBar)));
      await tester.pumpAndSettle();
      expect(find.text('#37'), findsOneWidget);

      await tester.tap(find.byKey(LibraryHeaderCard.rankKey));
      await tester.pumpAndSettle();

      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('ein Abmelden durch den Server nimmt Liste und Karte mit', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);
      await tapText(tester, 'Rangliste');
      await tapText(tester, 'Dein Rang');
      expect(find.text('ich'), findsOneWidget);

      auth.emit(const AuthSession.signedOut());
      await tester.pumpAndSettle();

      expect(find.text('ich'), findsNothing);
      expect(find.text('Dein Rang'), findsNothing);
      expect(find.text('Schließen'), findsNothing);
    });
  });

  testWidgets('P44b: der Kiosk-Eingang öffnet den Kiosk, auch für Gäste', (
    tester,
  ) async {
    await pumpApp(tester);
    await openProfile(tester);
    expect(
      find.text('Kleidung für deinen Avatar, Rahmen und Extras'),
      findsOneWidget,
    );
    await tapText(tester, 'Kiosk');

    expect(find.byType(KioskPage), findsOneWidget);
  });

  testWidgets('P54: auch ein Gast schaltet die Geschichte auf der Karte ab', (
    tester,
  ) async {
    await pumpApp(tester);
    await openProfile(tester);
    expect(find.text('Geschichte des Tages auf der Karte'), findsOneWidget);
    expect(find.text('Goldener Kreis auf der Karte'), findsOneWidget);
    expect(find.byType(DailyMapSwitch), findsOneWidget);
  });

  group('In der Rangliste zeigen (P10b)', () {
    const String label = 'In der Rangliste zeigen';

    bool? shown(WidgetTester tester) =>
        tester.widget<Switch>(_rankingSwitch).value;

    testWidgets('steht, wie der Server es sagt, und schreibt dorthin', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);
      expect(find.text(label), findsOneWidget);
      expect(shown(tester), isTrue);

      await tester.ensureVisible(_rankingSwitch);

      await tester.pumpAndSettle();

      await tester.tap(_rankingSwitch);
      await tester.pumpAndSettle();

      expect(leaderboard.visibilityWrites, <(String, bool)>[('user-1', false)]);
      expect(shown(tester), isFalse);
    });

    testWidgets('nach dem Ausblenden ist „Dein Rang“ weg, auch im Reisebuch', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      const CollectionRoute().go(tester.element(find.byType(FloatingTabBar)));
      await tester.pumpAndSettle();
      expect(find.text('#37'), findsOneWidget);
      await openProfile(tester);
      await tapText(tester, 'Rangliste');
      expect(find.text('Dein Rang'), findsOneWidget);

      await tester.ensureVisible(_rankingSwitch);
      await tester.ensureVisible(_rankingSwitch);
      await tester.pumpAndSettle();
      await tester.tap(_rankingSwitch);
      await tester.pumpAndSettle();

      expect(find.text('Dein Rang'), findsNothing);
      const CollectionRoute().go(tester.element(find.byType(FloatingTabBar)));
      await tester.pumpAndSettle();
      expect(find.text('#37'), findsNothing);
    });

    testWidgets('beim Speichern gesperrt, mit dem alten Stand', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);
      leaderboard.holdWrite = Completer<void>();

      await tester.ensureVisible(_rankingSwitch);

      await tester.pumpAndSettle();

      await tester.tap(_rankingSwitch);
      await tester.pumpAndSettle();

      expect(find.text('Speichert …'), findsOneWidget);
      expect(shown(tester), isTrue);
      expect(tester.widget<Switch>(_rankingSwitch).onChanged, isNull);

      leaderboard.holdWrite!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Speichert …'), findsNothing);
      expect(shown(tester), isFalse);
    });

    testWidgets('scheitert das Speichern, steht er zurück und sagt es', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);
      leaderboard.offline = true;

      await tester.ensureVisible(_rankingSwitch);

      await tester.pumpAndSettle();

      await tester.tap(_rankingSwitch);
      await tester.pumpAndSettle();

      expect(shown(tester), isTrue);
      expect(
        find.textContaining('Speichern hat nicht geklappt'),
        findsOneWidget,
      );
    });

    testWidgets('ohne bestätigten Stand gibt es keinen Schalter', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      leaderboard.holdRead = Completer<void>();
      await openProfile(tester);
      expect(_rankingSwitch, findsNothing);
      expect(find.text('Lädt …'), findsOneWidget);
      // Vorher in Sicht: Riverpod versucht es von selbst noch einmal, und
      // während des Scrollens wäre der Knopf schon wieder weg.
      await tester.ensureVisible(find.text('Lädt …'));
      await tester.pumpAndSettle();

      leaderboard.offline = true;
      leaderboard.holdRead!.complete();
      await tester.pump();
      await tester.pump();
      expect(_rankingSwitch, findsNothing);
      expect(find.textContaining('Laden hat nicht geklappt'), findsOneWidget);

      leaderboard.offline = false;
      await tapText(tester, 'Nochmal versuchen');
      expect(shown(tester), isTrue);
    });

    testWidgets('ein Gast sieht ihn nicht und fragt nichts', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);

      expect(find.text(label), findsNothing);
      expect(_rankingSwitch, findsNothing);
      expect(leaderboard.visibilityReads, 0);
    });

    testWidgets('wechselt das Konto, gilt sofort nichts vom vorigen', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      leaderboard.hidden.add('user-1');
      await openProfile(tester);
      expect(shown(tester), isFalse);

      leaderboard.holdRead = Completer<void>();
      auth.emit(const AuthSession.signedIn(userId: 'user-2'));
      await tester.pumpAndSettle();
      expect(_rankingSwitch, findsNothing);

      leaderboard.holdRead!.complete();
      await tester.pumpAndSettle();
      expect(shown(tester), isTrue);
    });

    testWidgets('sagt einem Screenreader, was er schaltet und wie er steht', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);

      expect(
        tester.getSemantics(_rankingSwitch),
        isSemantics(label: label, hasToggledState: true, isToggled: true),
      );
      expect(tester.getSize(_rankingSwitch).height, greaterThan(47));
    });

    testWidgets('auf Englisch', (WidgetTester tester) async {
      await pumpApp(tester, session: signedIn, language: AppLanguage.en);
      await openProfile(tester);

      expect(find.text('Show me on the leaderboard'), findsOneWidget);
      leaderboard.offline = true;
      await tester.ensureVisible(_rankingSwitch);
      await tester.pumpAndSettle();
      await tester.tap(_rankingSwitch);
      await tester.pumpAndSettle();
      expect(find.textContaining('Couldn’t save'), findsOneWidget);
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('Meldung bei 320 px und doppelter Schrift '
          '(${language.code})', (WidgetTester tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(
          tester,
          session: signedIn,
          language: language,
          screen: const Size(320, 568),
        );
        await openProfile(tester);
        leaderboard.offline = true;
        await tester.ensureVisible(_rankingSwitch);
        await tester.ensureVisible(_rankingSwitch);
        await tester.pumpAndSettle();
        await tester.tap(_rankingSwitch);
        await tester.pumpAndSettle();

        expect(shown(tester), isTrue);
      });
    }
  });

  // P83: Impressum, Hilfe, Lizenzen und Version. Für Gast und Konto gleich,
  // deshalb hier als Gast.
  group('Pflichtangaben (P83)', () {
    Future<void> openLegal(WidgetTester tester) async {
      await openProfile(tester);
      await tapText(tester, 'Rechtliches & Konto');
    }

    testWidgets('Rechtliches zeigt Impressum, Hilfe, Lizenzen und Version', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openLegal(tester);

      expect(find.text('Impressum'), findsOneWidget);
      expect(find.text('Hilfe und Kontakt'), findsOneWidget);
      expect(find.text(supportEmailAddress), findsOneWidget);
      expect(find.text('Open-Source-Lizenzen'), findsOneWidget);
      expect(find.text('Version $appVersionLabel'), findsOneWidget);
    });

    testWidgets('das Impressum öffnet sich in der App und führt zurück', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openLegal(tester);

      await tapText(tester, 'Impressum');

      expect(find.byType(ImprintPage), findsOneWidget);
      expect(find.textContaining('Janek Postpischil'), findsWidgets);
      expect(links.opened, isEmpty);
      // Im Zweig des Profils, die Tab-Leiste bleibt.
      expect(find.byType(FloatingTabBar), findsOneWidget);

      await tester.tap(find.text('‹ Profil'));
      await tester.pumpAndSettle();

      expect(find.byType(ImprintPage), findsNothing);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('die Bildnachweise öffnen sich in der App und führen zurück '
        '(P95)', (WidgetTester tester) async {
      await pumpApp(tester);
      await openLegal(tester);

      await tapText(tester, 'Bildnachweise');

      expect(find.byType(CityPictureCreditsPage), findsOneWidget);
      expect(find.textContaining('Andrew Parlette'), findsOneWidget);
      expect(links.opened, isEmpty);
      expect(find.byType(FloatingTabBar), findsOneWidget);

      await tester.tap(find.text('‹ Profil'));
      await tester.pumpAndSettle();

      expect(find.byType(CityPictureCreditsPage), findsNothing);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('„Blockierte Personen“ öffnet die Liste des Kontos und führt '
        'zurück (P98)', (WidgetTester tester) async {
      await pumpApp(tester, session: const AuthSession.signedIn(userId: 'u'));
      await openLegal(tester);

      await tapText(tester, 'Blockierte Personen');

      expect(find.byType(BlockedPeoplePage), findsOneWidget);
      expect(find.text('bert'), findsOneWidget);
      expect(find.byType(FloatingTabBar), findsOneWidget);

      await tester.tap(find.text('‹ Profil'));
      await tester.pumpAndSettle();

      expect(find.byType(BlockedPeoplePage), findsNothing);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('ein Gast sieht den Eintrag nicht, und über die Adresse führt '
        'die Seite zur Anmeldung (P98)', (WidgetTester tester) async {
      await pumpApp(tester);
      await openLegal(tester);
      expect(find.text('Blockierte Personen'), findsNothing);

      const BlockedPeopleRoute().go(tester.element(find.byType(ProfilePage)));
      await tester.pumpAndSettle();
      await tapText(tester, 'Anmelden');

      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('„Hilfe und Kontakt“ öffnet eine Mail mit der Version', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openLegal(tester);

      await tapText(tester, 'Hilfe und Kontakt');

      expect(links.opened, <Uri>[
        supportMailUri(
          subject: 'FACT: Frage oder Problem',
          body: 'Worum geht es?\n\n\n\nFACT-Version: $appVersionLabel',
        ),
      ]);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('auf Englisch kommt die Support-Mail auf Englisch', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, language: AppLanguage.en);
      await openProfile(tester);
      await tapText(tester, 'Legal & account');

      await tapText(tester, 'Help and contact');

      final Uri mail = links.opened.single;
      expect(mail.path, supportEmailAddress);
      expect(mail.queryParameters['subject'], 'FACT: question or problem');
      expect(
        mail.queryParameters['body'],
        'What is it about?\n\n\n\nFACT version: $appVersionLabel',
      );
    });

    testWidgets('geht kein Mailprogramm auf, nennt eine Meldung die Adresse', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, linkOpens: false);
      await openLegal(tester);

      await tapText(tester, 'Hilfe und Kontakt');

      expect(links.opened, hasLength(1));
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.text(
            'Das E-Mail-Programm ließ sich nicht öffnen. Schreib uns bitte '
            'an $supportEmailAddress.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('die Lizenzseite nennt App und Version', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openLegal(tester);

      await tester.ensureVisible(find.text('Open-Source-Lizenzen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open-Source-Lizenzen'));
      // Kein `pumpAndSettle`: die Lizenzseite zeigt beim Laden einen
      // drehenden Kreis, der nie zur Ruhe kommt.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(LicensePage), findsOneWidget);
      expect(find.text('FACT'), findsWidgets);
      expect(find.text(appVersionLabel), findsOneWidget);
    });

    testWidgets('aufgeklappt erfüllt Rechtliches die Prüfungen', (
      WidgetTester tester,
    ) async {
      holdPlatformViews(tester);
      await pumpApp(tester, screen: _tall);
      await openLegal(tester);

      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  });

  // P73: bis Dairens neuer Löschweg live ist (D10), beantragt man das
  // Löschen per E-Mail. Der Eintrag bleibt, weil beide Stores ihn in der App
  // verlangen. Der Schalter steht hier auf dem Standard.
  group('Konto löschen per E-Mail (P73)', () {
    Future<void> openMailDialog(WidgetTester tester) async {
      await openProfile(tester);
      await tapText(tester, 'Rechtliches & Konto');
      await tapText(tester, 'Konto löschen');
    }

    Finder writeMail() =>
        find.widgetWithText(PrimaryButton, 'E-Mail schreiben');

    testWidgets('ein Gast sieht den Eintrag nicht', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);
      await tapText(tester, 'Rechtliches & Konto');

      expect(find.text('Konto löschen'), findsNothing);
    });

    testWidgets('erklärt den Weg per E-Mail, nennt Adresse und Frist und '
        'verspricht kein sofortiges Löschen', (WidgetTester tester) async {
      await pumpApp(tester, session: signedIn);
      await openMailDialog(tester);

      expect(find.text('Dein Konto löschen'), findsOneWidget);
      // Im Dialog; seit P83 steht die Adresse auch unter „Hilfe und Kontakt“.
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.textContaining(accountDeletionEmailAddress),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('innerhalb eines Monats'), findsOneWidget);
      expect(find.textContaining('Sammlung'), findsOneWidget);
      expect(
        find.textContaining('Veröffentlichte Geschichten'),
        findsOneWidget,
      );
      // Nichts aus dem Ablauf, der heute nicht betriebsbereit ist.
      expect(find.text('Konto wirklich löschen?'), findsNothing);
      expect(find.text('Endgültig löschen'), findsNothing);
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(writeMail(), findsOneWidget);
    });

    testWidgets('„E-Mail schreiben“ öffnet eine vorbereitete Mail und ruft '
        'den Server nicht', (WidgetTester tester) async {
      await pumpApp(tester, session: signedIn);
      await openMailDialog(tester);
      await tester.ensureVisible(writeMail());
      await tester.tap(writeMail());
      await tester.pumpAndSettle();

      expect(links.opened, hasLength(1));
      final Uri mail = links.opened.single;
      expect(mail.scheme, 'mailto');
      expect(mail.path, accountDeletionEmailAddress);
      expect(mail.queryParameters['subject'], 'Konto löschen');
      expect(mail.queryParameters['body'], contains('FACT-Konto'));
      expect(find.text('Dein Konto löschen'), findsNothing);
      expect(auth.deleteAccountCount, 0);
      expect(auth.accountExistsCount, 0);
      expect(auth.signOutCount, 0);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('auf Englisch kommt die Mail auf Englisch', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, language: AppLanguage.en);
      await openProfile(tester);
      await tapText(tester, 'Legal & account');
      await tapText(tester, 'Delete account');
      final Finder button = find.widgetWithText(
        PrimaryButton,
        'Write an email',
      );
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(links.opened.single.queryParameters['subject'], 'Delete account');
    });

    testWidgets('geht kein Mailprogramm auf, nennt eine Meldung die Adresse', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, linkOpens: false);
      await openMailDialog(tester);
      await tester.ensureVisible(writeMail());
      await tester.tap(writeMail());
      await tester.pumpAndSettle();

      expect(links.opened, hasLength(1));
      expect(find.textContaining('ließ sich nicht öffnen'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.textContaining(accountDeletionEmailAddress),
        ),
        findsOneWidget,
      );
      expect(auth.deleteAccountCount, 0);
    });

    testWidgets('Abbrechen öffnet nichts', (WidgetTester tester) async {
      await pumpApp(tester, session: signedIn);
      await openMailDialog(tester);
      await tapText(tester, 'Abbrechen');

      expect(links.opened, isEmpty);
      expect(auth.deleteAccountCount, 0);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('passt bei 320 px und doppelter Schrift (${language.code})', (
        WidgetTester tester,
      ) async {
        final bool german = language == AppLanguage.de;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(
          tester,
          session: signedIn,
          language: language,
          screen: const Size(320, 568),
        );
        await openProfile(tester);
        await tapText(
          tester,
          german ? 'Rechtliches & Konto' : 'Legal & account',
        );
        await tapText(tester, german ? 'Konto löschen' : 'Delete account');
        final Finder button = find.widgetWithText(
          PrimaryButton,
          german ? 'E-Mail schreiben' : 'Write an email',
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();

        expect(links.opened, hasLength(1));
        expect(find.byType(ProfilePage), findsOneWidget);
      });
    }
  });

  // P14 mit eingeschaltetem Schalter: der Weg über den Server, wie er
  // zurückkommt, sobald Dairens neuer Löschweg live ist.
  group('Konto löschen (P14)', () {
    Future<void> openDialog(WidgetTester tester) async {
      await openProfile(tester);
      await tapText(tester, 'Rechtliches & Konto');
      await tapText(tester, 'Konto löschen');
      expect(find.text('Konto wirklich löschen?'), findsOneWidget);
    }

    Finder confirm() => find.widgetWithText(PrimaryButton, 'Endgültig löschen');

    Finder understood() => find.byType(CheckboxListTile).last;
    Finder removeStories() => find.byType(CheckboxListTile).first;

    Future<void> tapOn(WidgetTester tester, Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target, warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    Future<void> typePassword(WidgetTester tester, String password) async {
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), password);
      await tester.pumpAndSettle();
    }

    Future<void> confirmDeletion(WidgetTester tester) async {
      await tapOn(tester, understood());
      await typePassword(tester, 'geheim');
      await tester.ensureVisible(confirm());
      await tester.pumpAndSettle();
      await tester.tap(confirm());
    }

    testWidgets('ein Gast sieht den Eintrag nicht', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);
      await tapText(tester, 'Rechtliches & Konto');

      expect(find.text('Datenschutz'), findsOneWidget);
      expect(find.text('Konto löschen'), findsNothing);
    });

    testWidgets('sagt, was verloren geht und was bleibt, und löscht nicht ohne '
        'den zweiten Schritt', (WidgetTester tester) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);

      expect(find.textContaining('nicht rückgängig'), findsOneWidget);
      expect(find.textContaining('Sammlung'), findsOneWidget);
      expect(find.textContaining('Sonst bleiben sie'), findsOneWidget);

      expect(tester.widget<PrimaryButton>(confirm()).onPressed, isNull);
      await tester.ensureVisible(confirm());
      await tester.tap(confirm(), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Konto wirklich löschen?'), findsOneWidget);

      await tapText(tester, 'Abbrechen');
      expect(auth.accountExistsCount, 0);
      expect(auth.deleteAccountCount, 0);
      expect(auth.signOutCount, 0);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('das Kästchen ist beim nächsten Öffnen wieder leer', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      await tapOn(tester, understood());
      expect(tester.widget<PrimaryButton>(confirm()).onPressed, isNull);
      await typePassword(tester, 'geheim');
      expect(tester.widget<PrimaryButton>(confirm()).onPressed, isNotNull);
      await tapText(tester, 'Abbrechen');
      await tapText(tester, 'Konto löschen');

      expect(tester.widget<PrimaryButton>(confirm()).onPressed, isNull);
      expect(find.text('geheim'), findsNothing);
      expect(auth.signInCount, 0);
    });

    testWidgets('ein falsches Passwort löscht nichts, und man kann es '
        'verbessern', (WidgetTester tester) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      auth.failure = const AuthInvalidCredentials();
      await confirmDeletion(tester);
      await tester.pumpAndSettle();

      expect(find.text('Das Passwort stimmt nicht.'), findsOneWidget);
      expect(auth.deleteAccountCount, 0);

      auth.failure = null;
      await typePassword(tester, 'richtig');
      expect(find.text('Das Passwort stimmt nicht.'), findsNothing);
      await tapOn(tester, confirm());
      expect(auth.lastPassword, 'richtig');
      expect(auth.lastRemoveStories, isFalse);
      expect(find.text('Dein Konto ist gelöscht'), findsOneWidget);
    });

    testWidgets('wer während der Prüfung abbricht, löscht nichts', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      auth.gate = Completer<void>();
      await confirmDeletion(tester);
      await tester.pumpAndSettle();
      expect(tester.widget<PrimaryButton>(confirm()).onPressed, isNull);
      await tapText(tester, 'Abbrechen');
      auth.gate!.complete();
      await tester.pumpAndSettle();

      expect(auth.deleteAccountCount, 0);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('auf Wunsch gehen die Geschichten mit', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      await tapOn(tester, removeStories());
      expect(find.textContaining('auch wer sie gesammelt'), findsOneWidget);
      await confirmDeletion(tester);
      await tester.pumpAndSettle();

      expect(auth.lastRemoveStories, isTrue);
    });

    testWidgets('„Passwort vergessen?“ schickt die Mail an das Konto', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      await tapText(tester, 'Passwort vergessen?');

      expect(auth.passwordResetRequests, <String>['user-1@fact.test']);
      expect(find.textContaining('eine E-Mail geschickt'), findsOneWidget);
      expect(auth.deleteAccountCount, 0);
    });

    testWidgets('der Dialog ist barrierefrei', (WidgetTester tester) async {
      holdPlatformViews(tester);
      await pumpApp(
        tester,
        session: signedIn,
        screen: _tall,
        inAppDeletion: true,
      );
      await openDialog(tester);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWidgets('bestätigt sperrt es die App, meldet ab und sagt es auf dem '
        'Startbildschirm', (WidgetTester tester) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      auth.deleteAccountGate = Completer<void>();
      await confirmDeletion(tester);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Konto wird gelöscht …'), findsOneWidget);
      expect(find.text('Schließen'), findsNothing);
      await tester.tap(find.text('Abmelden'), warnIfMissed: false);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Wirklich abmelden?'), findsNothing);

      auth.deleteAccountGate!.complete();
      await tester.pumpAndSettle();

      expect(find.text('Dein Konto ist gelöscht'), findsOneWidget);
      expect(find.byType(SplashPage), findsOneWidget);
      expect(auth.deleteAccountCount, 1);
      expect(auth.signOutCount, 1);

      await tapText(tester, 'Schließen');
      expect(find.text('Dein Konto ist gelöscht'), findsNothing);
      expect(find.byType(SplashPage), findsOneWidget);
    });

    testWidgets('ohne Netz bleibt man angemeldet und erfährt es', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      auth.accountExistsFailures.add(const AuthBackendUnavailable());
      await confirmDeletion(tester);
      await tester.pumpAndSettle();

      expect(find.text('Dein Konto besteht noch'), findsOneWidget);
      expect(find.textContaining('Keine Verbindung'), findsOneWidget);
      await tapText(tester, 'Schließen');
      expect(auth.signOutCount, 0);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('eine Redaktionsrolle wird erklärt', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      auth.deleteAccountFailure = const AuthAccountHasRole();
      await confirmDeletion(tester);
      await tester.pumpAndSettle();

      expect(find.textContaining('Redaktionsrechte'), findsOneWidget);
    });

    testWidgets('ein unklarer Ausgang behauptet nichts', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      auth
        ..deleteAccountFailure = const AuthBackendUnavailable()
        ..accountExistsFailures.addAll(<Object?>[
          null,
          const AuthBackendUnavailable(),
        ]);
      await confirmDeletion(tester);
      await tester.pumpAndSettle();

      expect(find.text('Noch nicht sicher'), findsOneWidget);
      expect(find.text('Dein Konto ist gelöscht'), findsNothing);
      expect(auth.signOutCount, 0);
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets(
        'ist das Konto erst geschlossen, sagt sie genau das, auch bei '
        '320 px und doppelter Schrift (${language.code})',
        (WidgetTester tester) async {
          final bool german = language == AppLanguage.de;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await pumpApp(
            tester,
            session: signedIn,
            language: language,
            screen: const Size(320, 568),
            inAppDeletion: true,
          );
          await openProfile(tester);
          auth.deleteAccountOutcome = AccountDeletionOutcome.closed;
          unawaited(
            ProviderScope.containerOf(
              tester.element(find.byType(ProfilePage)),
            ).read(accountDeletionProvider.notifier).delete(),
          );
          await tester.pumpAndSettle();

          final Finder title = find.text(
            german ? 'Dein Konto ist geschlossen' : 'Your account is closed',
          );
          expect(
            tester.getSemantics(title),
            isSemantics(isLiveRegion: true, isHeader: true),
          );
          expect(
            find.textContaining(
              german ? 'Den Rest löschen wir' : 'the rest on',
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              german ? 'Dein Konto ist gelöscht' : 'Your account is deleted',
            ),
            findsNothing,
          );
          await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
          await tapText(tester, german ? 'Schließen' : 'Close');
          expect(title, findsNothing);
          expect(find.byType(SplashPage), findsOneWidget);
        },
      );
    }

    testWidgets('ein Screenreader hört die Meldung und nichts darunter', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn, inAppDeletion: true);
      await openDialog(tester);
      auth.accountExistsFailures.add(const AuthBackendUnavailable());
      await confirmDeletion(tester);
      await tester.pumpAndSettle();

      expect(
        tester.getSemantics(find.text('Dein Konto besteht noch')),
        isSemantics(isLiveRegion: true, isHeader: true),
      );
      expect(find.semantics.byLabel('Rechtliches & Konto'), findsNothing);
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('passt bei 320 px und doppelter Schrift (${language.code})', (
        WidgetTester tester,
      ) async {
        final bool german = language == AppLanguage.de;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(
          tester,
          session: signedIn,
          language: language,
          screen: const Size(320, 568),
          inAppDeletion: true,
        );
        await openProfile(tester);
        await tapText(
          tester,
          german ? 'Rechtliches & Konto' : 'Legal & account',
        );
        await tapText(tester, german ? 'Konto löschen' : 'Delete account');
        auth.deleteAccountFailure = const AuthBackendUnavailable();
        auth.accountExistsFailures.addAll(<Object?>[
          null,
          const AuthBackendUnavailable(),
        ]);
        await tapOn(tester, removeStories());
        await tapOn(tester, understood());
        await typePassword(tester, 'geheim');
        final Finder button = find.widgetWithText(
          PrimaryButton,
          german ? 'Endgültig löschen' : 'Delete for good',
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();

        await tapText(tester, german ? 'Schließen' : 'Close');
        expect(find.byType(ProfilePage), findsOneWidget);
      });
    }
  });

  group('Abmelden', () {
    testWidgets('fragt nach, und Abbrechen ändert nichts', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);

      await tapText(tester, 'Abmelden');
      expect(find.text('Wirklich abmelden?'), findsOneWidget);
      await tapText(tester, 'Abbrechen');

      expect(auth.signOutCount, 0);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('bestätigt führt es auf den Startbildschirm', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester, session: signedIn);
      await openProfile(tester);

      await tapText(tester, 'Abmelden');
      await tester.tap(find.widgetWithText(PrimaryButton, 'Abmelden'));
      // Der letzte Abgleich wartet höchstens vier Sekunden auf den Server, den
      // es hier nicht gibt.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(auth.signOutCount, 1);
      expect(firstLaunch.hasLaunched(), isFalse);
      expect(find.byType(SplashPage), findsOneWidget);
    });

    testWidgets('ein Gast sieht keinen Abmelde-Knopf', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);

      expect(find.text('Abmelden'), findsNothing);
      expect(
        findTextWithSymbolAfter('Anmelden / Konto erstellen'),
        findsOneWidget,
      );
    });
  });

  group('Zurück an den Ausgangsort', () {
    testWidgets('nach der Anmeldung aus dem Profil', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);
      await tapText(tester, 'Anmelden / Konto erstellen $symbolPlace');
      expect(find.byType(LoginPage), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), 'jan@example.de');
      await tester.enterText(find.byType(TextField).at(1), 'geheim');
      await tapText(tester, 'Anmelden $symbolPlace');

      expect(find.byType(LoginPage), findsNothing);
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(find.text('Abmelden'), findsOneWidget);
    });

    /// Der Weg eines Gastes zum Konto: Profil, „Konto erstellen“, Formular.
    Future<void> fillSignupFromProfile(
      WidgetTester tester, {
      required bool confirmAge,
    }) async {
      await pumpApp(tester);
      await openProfile(tester);
      await tapText(tester, 'Anmelden / Konto erstellen $symbolPlace');
      await tapText(tester, 'Konto erstellen');

      await tester.enterText(find.byType(TextField).at(0), 'jan_01');
      // Entprellung der Namensprüfung.
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(AuthField).at(0), 'jan@example.de');
      await tester.enterText(find.byType(AuthField).at(1), 'geheim1');
      final List<Key> boxes = <Key>[
        SignupPage.privacyConsentKey,
        if (confirmAge) SignupPage.ageConfirmationKey,
      ];
      for (final Key box in boxes) {
        await tester.ensureVisible(find.byKey(box));
        await tester.tap(find.byKey(box));
        await tester.pumpAndSettle();
      }
      await tapText(tester, 'Jetzt registrieren $symbolPlace');
    }

    testWidgets('nach der Registrierung aus dem Profil', (
      WidgetTester tester,
    ) async {
      await fillSignupFromProfile(tester, confirmAge: true);

      expect(auth.signUpCount, 1);
      expect(find.byType(SignupPage), findsNothing);
      expect(find.byType(ProfilePage), findsOneWidget);
    });

    testWidgets('auch ein Gast bestätigt beim Wechsel zum Konto das '
        'Mindestalter (P90)', (WidgetTester tester) async {
      await fillSignupFromProfile(tester, confirmAge: false);

      expect(auth.signUpCount, 0);
      expect(find.byType(SignupPage), findsOneWidget);
      expect(
        find.text('Bitte bestätige, dass du mindestens 16 Jahre alt bist.'),
        findsOneWidget,
      );
    });

    testWidgets('mit dem Pfeil, auch aus der Registrierung', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);
      await tapText(tester, 'Anmelden / Konto erstellen $symbolPlace');
      await tapText(tester, 'Konto erstellen');
      expect(
        tester.widget<SignupPage>(find.byType(SignupPage)).returnToOrigin,
        isTrue,
      );

      await tester.tap(find.bySemanticsLabel('Zurück'));
      await tester.pumpAndSettle();

      expect(find.byType(ProfilePage), findsOneWidget);
    });
  });

  testWidgets('„Einführung noch einmal zeigen“ startet das Tutorial auf der '
      'Karte, einmal', (WidgetTester tester) async {
    // Bestandsnutzer: Tutorial gesehen, kein Neuling.
    await pumpApp(tester, session: signedIn);
    expect(find.byType(TutorialOverlay), findsNothing);
    await openProfile(tester);

    await tester.ensureVisible(find.text('Einführung noch einmal zeigen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Einführung noch einmal zeigen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(MapPage), findsOneWidget);
    expect(find.byType(TutorialOverlay), findsOneWidget);

    tester.widget<TutorialOverlay>(find.byType(TutorialOverlay)).onFinished();
    await tester.pumpAndSettle();
    expect(find.byType(TutorialOverlay), findsNothing);
  });

  group('Schriftgröße', () {
    double scaled(WidgetTester tester) => MediaQuery.textScalerOf(
      tester.element(find.byType(ProfilePage)),
    ).scale(20);

    testWidgets('„Groß“ vergrößert sofort um 15 Prozent und wird gemerkt', (
      WidgetTester tester,
    ) async {
      await pumpApp(tester);
      await openProfile(tester);
      expect(scaled(tester), 20);

      await tapText(tester, 'Groß');

      expect(scaled(tester), moreOrLessEquals(23));
      expect(textSize.read(), TextSize.large);

      await tapText(tester, 'Normal');
      expect(scaled(tester), 20);
    });

    testWidgets('nach dem Tipp steht der Knopf noch da, wo man hinsieht (P121, '
        'E-622)', (WidgetTester tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester);
      await openProfile(tester);
      await tester.scrollUntilVisible(
        find.text('Groß'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final double before = tester.getCenter(find.text('Groß')).dy;

      await tapText(tester, 'Groß');
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.text('Groß')).dy,
        moreOrLessEquals(before, epsilon: 60),
      );
    });

    testWidgets('kommt zur Einstellung des Systems dazu', (
      WidgetTester tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, size: TextSize.large);
      await openProfile(tester);

      expect(scaled(tester), moreOrLessEquals(20 * 1.5 * 1.15));
    });

    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('bei 320 px und „Groß“ läuft nichts über '
          '(${language.code})', (WidgetTester tester) async {
        // Ein Überlauf ist im Test eine Ausnahme und lässt ihn scheitern.
        await pumpApp(
          tester,
          session: signedIn,
          size: TextSize.large,
          language: language,
          screen: const Size(320, 568),
          // P157: der Test geht auch durch „Spielen“.
          play: true,
        );
        // Karte, Reisebuch und Spielen samt Tab-Leiste.
        for (final String path in <String>[
          const CollectionRoute().location,
          const ChallengesRoute().location,
        ]) {
          await tester.tap(
            find.descendant(
              of: find.byType(FloatingTabBar),
              matching: find.text(
                path == const CollectionRoute().location
                    ? (language == AppLanguage.de ? 'Reisebuch' : 'Travel book')
                    : (language == AppLanguage.de ? 'Spielen' : 'Play'),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }
        await openProfile(tester);
        await tapText(
          tester,
          language == AppLanguage.de ? 'Rangliste' : 'Leaderboard',
        );
        await tapText(
          tester,
          language == AppLanguage.de
              ? 'Rechtliches & Konto'
              : 'Legal & account',
        );
        await tapText(
          tester,
          language == AppLanguage.de ? 'Abmelden' : 'Sign out',
        );
        expect(find.byType(Dialog), findsOneWidget);
        await tapText(
          tester,
          language == AppLanguage.de ? 'Abbrechen' : 'Cancel',
        );

        auth.emitPasswordRecovery();
        await tester.pumpAndSettle();
        expect(find.byType(NewPasswordPage), findsOneWidget);
      });

      testWidgets('Anmeldung und Registrierung ebenso (${language.code})', (
        WidgetTester tester,
      ) async {
        await pumpApp(
          tester,
          size: TextSize.large,
          language: language,
          screen: const Size(320, 568),
        );
        final BuildContext context = tester.element(
          find.byType(FloatingTabBar),
        );
        const LoginRoute().go(context);
        await tester.pumpAndSettle();
        expect(find.byType(LoginPage), findsOneWidget);
        const SignupRoute().go(tester.element(find.byType(LoginPage)));
        await tester.pumpAndSettle();
        expect(find.byType(SignupPage), findsOneWidget);
      });
    }
  });

  group('Neues Passwort', () {
    Future<void> openRecovery(WidgetTester tester) async {
      await pumpApp(tester, session: signedIn);
      auth.emitPasswordRecovery();
      await tester.pumpAndSettle();
      expect(find.byType(NewPasswordPage), findsOneWidget);
    }

    Future<void> fill(
      WidgetTester tester,
      String password,
      String repeat,
    ) async {
      await tester.enterText(find.byType(AuthField).at(0), password);
      await tester.enterText(find.byType(AuthField).at(1), repeat);
      await tester.pump();
    }

    testWidgets('das Ereignis öffnet den Bildschirm, und kein Weg führt '
        'daran vorbei', (WidgetTester tester) async {
      await openRecovery(tester);

      const ProfileRoute().go(tester.element(find.byType(NewPasswordPage)));
      await tester.pumpAndSettle();

      expect(find.byType(NewPasswordPage), findsOneWidget);
    });

    testWidgets('speichern führt nach der Bestätigung auf die Karte', (
      WidgetTester tester,
    ) async {
      await openRecovery(tester);
      await fill(tester, 'neues1', 'neues1');

      await tapText(tester, 'Passwort speichern');

      expect(auth.updatedPasswords, <String>['neues1']);
      expect(find.byType(NewPasswordPage), findsOneWidget);
      await tapText(tester, 'Zur Karte');
      expect(find.byType(MapPage), findsOneWidget);
      expect(find.byType(NewPasswordPage), findsNothing);
    });

    testWidgets('„Später“ führt auf die Karte, ohne etwas zu ändern', (
      WidgetTester tester,
    ) async {
      await openRecovery(tester);

      await tapText(tester, 'Später');

      expect(auth.updatedPasswords, isEmpty);
      expect(find.byType(MapPage), findsOneWidget);
    });

    testWidgets('nennt die Mindestlänge und den Unterschied', (
      WidgetTester tester,
    ) async {
      await openRecovery(tester);
      await fill(tester, 'kurz', 'kurz');
      await tapText(tester, 'Passwort speichern');
      expect(
        find.text('Das Passwort braucht mindestens 6 Zeichen.'),
        findsOneWidget,
      );

      await fill(tester, 'neues1', 'neues2');
      await tapText(tester, 'Passwort speichern');
      expect(
        find.text('Die beiden Passwörter stimmen nicht überein.'),
        findsOneWidget,
      );
      expect(auth.updatedPasswords, isEmpty);
    });
  });
}

/// Die Karte steht schon, damit das Tutorial ohne Kameraflug beginnen darf.
class _Settled extends MapSettledNotifier {
  @override
  bool build() => true;
}

/// Der Schalter der Rangliste. Im Profil steht ein zweiter Schalter
/// (Geschichte des Tages auf der Karte).
final Finder _rankingSwitch = find.descendant(
  of: find.byType(RankingVisibilitySwitch),
  matching: find.byType(Switch),
);

/// So hoch, dass das ganze Profil über der Tab-Leiste liegt (P60). Die
/// Kontrastprüfung sieht nicht, dass ein Text unter der Leiste verdeckt ist;
/// seit dem Pass reicht das Profil bei 844 Pixeln darunter.
const Size _tall = Size(390, 2400);
