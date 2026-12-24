import 'dart:async';

import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/place_questions/place_questions_composition.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_book_spine.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_chapters_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_cover_view.dart';
import 'package:fact_app/features/collection/presentation/widgets/library_reader_view.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/collected_facts_store.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/facts/presentation/pages/fact_page.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/sign_out_notifier.dart';
import 'package:fact_app/features/identity/presentation/pages/login_page.dart';
import 'package:fact_app/features/place_questions/application/place_question_providers.dart';
import 'package:fact_app/features/place_questions/data/key_value_place_question_store.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_consent_card.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_consent_switch.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_field.dart';
import 'package:fact_app/features/place_questions/presentation/widgets/place_question_section.dart';
import 'package:fact_app/features/profile/presentation/pages/profile_page.dart';
import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/identity/fake_auth_repository.dart';
import '../../features/place_questions/fake_place_question_server.dart';
import '../../support/app_fonts.dart';

/// Ortsfragen in der ganzen App, mit der Verdrahtung aus `bootstrap()` und dem
/// strengen Fake als Server (P130a: G1, G5, G10 und der Schalter).
void main() {
  setUpAll(loadAppFonts);

  late FakePlaceQuestionServer server;
  late FakeAuthRepository auth;
  late InMemoryKeyValueStore device;
  late ProviderContainer container;
  late String anna;
  late int story;

  setUp(() async {
    server = FakePlaceQuestionServer();
    anna = await server.newAccount();
    story = await server.newStory();
    await server.collect(anna, story);
    server.accounts[anna]!.consentVersion = 1;
    auth = FakeAuthRepository(initial: AuthSession.signedIn(userId: anna))
      ..ownUsernames[anna] = 'anna';
    addTearDown(auth.close);
    device = InMemoryKeyValueStore();
  });

  Future<void> start(
    WidgetTester tester, {
    bool isOn = true,
    bool hasServer = true,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 4000) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        newFeaturesProvider.overrideWithValue(<NewFeature>{
          if (isOn) NewFeature.aiGuide,
        }),
        ...placeQuestionsOverrides(device),
        if (hasServer)
          placeQuestionRepositoryProvider.overrideWith(
            (ref) => server.user(ref.watch(authSessionProvider).userId),
          ),
        accountDataWipeProvider.overrideWithValue(
          (
            String userId, {
            required Set<int> confirmed,
            bool keepUnconfirmed = true,
          }) => wipeAccountData(device, userId, confirmed: confirmed),
        ),
        authRepositoryProvider.overrideWithValue(auth),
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
            Fact(
              id: FactId(story),
              categoryId: 'arch',
              city: FactCity('München'),
              content: const FactText(
                title: 'Der Turm',
                body: 'Er steht schief.',
              ),
            ),
          ],
        ),
        collectedFactsStoreProvider.overrideWithValue(
          InMemoryCollectedFactsStore(<FactId>[FactId(story)]),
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

  Future<void> openBook(WidgetTester tester) async {
    await go(tester, const CollectionRoute().location);
    await tapOn(tester, find.byKey(LibraryBookSpine.spineKey('muenchen')));
    await tapOn(tester, find.byKey(LibraryCoverView.chaptersKey));
    await tapOn(tester, find.byKey(LibraryChaptersView.chapterKey('arch')));
    expect(find.byType(LibraryReaderView), findsOneWidget);
  }

  Future<void> askSomething(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(PlaceQuestionField.inputKey), text);
    await tester.pump();
    await tapOn(tester, find.byKey(PlaceQuestionField.sendKey));
  }

  String fact() => FactRoute(factId: story).location;

  testWidgets('Schalter aus: kein Bauteil, keine Einstellung, keine Anfrage', (
    WidgetTester tester,
  ) async {
    await start(tester, isOn: false);
    await go(tester, fact());
    expect(find.byType(FactPage), findsOneWidget);
    expect(find.byType(PlaceQuestionSection), findsNothing);
    await openBook(tester);
    expect(find.byType(PlaceQuestionSection), findsNothing);
    await go(tester, const ProfileRoute().location);
    expect(find.byType(ProfilePage), findsOneWidget);
    expect(find.text('Ortsfragen an die KI erlauben'), findsNothing);
    expect(server.statusCalls, isEmpty);
    expect(server.asked, isEmpty);
  });

  testWidgets('Schalter an, aber ohne den Weg zum Server aus P130e: nichts', (
    WidgetTester tester,
  ) async {
    await start(tester, hasServer: false);
    await go(tester, fact());
    expect(find.text('Erfahre mehr über diesen Ort'), findsNothing);
    await go(tester, const ProfileRoute().location);
    expect(find.text('Ortsfragen an die KI erlauben'), findsNothing);
  });

  testWidgets('in der Akte gefragt steht die Antwort auch im Buch', (
    WidgetTester tester,
  ) async {
    await start(tester);
    await go(tester, fact());
    await askSomething(tester, 'Wer hat den Turm gebaut?');
    expect(find.text(server.answerText), findsOneWidget);
    await openBook(tester);
    expect(find.text(server.answerText), findsOneWidget);
    await askSomething(tester, 'Und womit?');
    expect(server.asked.last.previous!.question, 'Wer hat den Turm gebaut?');
  });

  testWidgets('in den Einstellungen widerrufen: die nächste Frage braucht ein '
      'neues Ja (G5)', (WidgetTester tester) async {
    await start(tester);
    await go(tester, const ProfileRoute().location);
    expect(find.text('Ortsfragen an die KI erlauben'), findsOneWidget);
    await tapOn(
      tester,
      find.descendant(
        of: find.byType(PlaceConsentSwitch),
        matching: find.byType(Switch),
      ),
    );
    expect(server.accounts[anna]!.consentVersion, 0);
    await go(tester, fact());
    await askSomething(tester, 'Wer hat den Turm gebaut?');
    expect(find.byType(PlaceConsentCard), findsOneWidget);
    expect(server.asked, isEmpty);
  });

  testWidgets('ein Gast sieht keinen Schalter im Profil und kommt von der '
      'Akte zur Anmeldung', (WidgetTester tester) async {
    auth.emit(const AuthSession.signedOut());
    await start(tester);
    await go(tester, const ProfileRoute().location);
    expect(find.text('Ortsfragen an die KI erlauben'), findsNothing);
    await go(tester, fact());
    await tapOn(tester, find.byKey(PlaceQuestionSection.signInKey));
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('der Weg zum Kiosk', (WidgetTester tester) async {
    server.freePerWeek = 0;
    await start(tester);
    await go(tester, fact());
    await tapOn(tester, find.byKey(PlaceQuestionSection.kioskKey));
    expect(find.byType(KioskPage), findsOneWidget);
  });

  testWidgets('abgemeldet sind Frage und Antwort vom Gerät (G10)', (
    WidgetTester tester,
  ) async {
    await start(tester);
    await go(tester, fact());
    await askSomething(tester, 'Wer hat den Turm gebaut?');
    await tester.enterText(find.byKey(PlaceQuestionField.inputKey), 'Und wann');
    await tester.pumpAndSettle();
    final List<String> keys = <String>[
      KeyValuePlaceQuestionStore.questionsKeyFor(anna),
      KeyValuePlaceQuestionStore.answersKeyFor(anna),
    ];
    expect(keys.map(device.readString), everyElement(isNotNull));
    // Endet die Sitzung von außen, liegen sie weiter unter dem Schlüssel des
    // Kontos, und zu sehen ist nichts davon (P121, E-690).
    auth.emit(const AuthSession.signedOut());
    await tester.pumpAndSettle();
    expect(keys.map(device.readString), everyElement(isNotNull));
    expect(find.text(server.answerText), findsNothing);
    expect(find.text('Und wann'), findsNothing);

    auth.emit(AuthSession.signedIn(userId: anna));
    await tester.pumpAndSettle();
    unawaited(container.read(signOutProvider.notifier).signOut());
    // Der Startbildschirm bewegt sich ohne Ende.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(keys.map(device.readString), everyElement(isNull));
    expect(find.text(server.answerText), findsNothing);
    expect(find.text('Und wann'), findsNothing);
  });
}
