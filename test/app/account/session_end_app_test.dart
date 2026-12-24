import 'package:fact_app/app/account/account_data_wipe.dart';
import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/app/onboarding/tutorial_store.dart';
import 'package:fact_app/app/routing/app_router.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/domain/signed_in_account_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/ended_session_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/password_reset_notifiers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/sign_out_notifier.dart';
import 'package:fact_app/features/identity/presentation/pages/login_page.dart';
import 'package:fact_app/features/identity/presentation/pages/new_password_page.dart';
import 'package:fact_app/features/identity/presentation/pages/splash_page.dart';
import 'package:fact_app/features/progression/presentation/pages/kiosk_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/identity/fake_auth_repository.dart';
import '../../support/symbols.dart';

/// P121, E-690: wessen Sitzung von außen endet, der erfährt es, und nach dem
/// neuen Anmelden steht er wieder dort, wo er war.
void main() {
  const String german =
      'Bitte melde dich neu an. Was du auf diesem Handy angefangen hast, ist '
      'danach wieder da.';
  const String english =
      'Please sign in again. Anything you’ve started on this phone will be '
      'there once you do.';

  late FakeAuthRepository auth;
  late SignedInAccountStore lastAccount;
  late ProviderContainer container;

  Future<void> start(
    WidgetTester tester, {
    AuthSession session = const AuthSession.signedIn(userId: 'user-1'),
    String? last,
    AppLanguage language = AppLanguage.de,
    TestRestorationData? restored,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    auth = FakeAuthRepository(initial: session);
    addTearDown(auth.close);
    lastAccount = InMemorySignedInAccountStore(last);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        signedInAccountStoreProvider.overrideWithValue(lastAccount),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        firstLaunchStoreProvider.overrideWithValue(
          InMemoryFirstLaunchStore(hasLaunched: true),
        ),
        tutorialStoreProvider.overrideWithValue(
          InMemoryTutorialStore(hasSeenTutorial: true),
        ),
        allFactsProvider.overrideWith((ref) async => const <Fact>[]),
      ],
    );
    addTearDown(container.dispose);
    if (restored != null) {
      await tester.restoreFrom(restored);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const FactApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.enterText(find.byType(EditableText).first, 'a@b.de');
    await tester.enterText(find.byType(EditableText).last, 'geheim1');
    await tester.pumpAndSettle();
    await tester.ensureVisible(findTextWithSymbolAfter('Anmelden'));
    await tester.tap(findTextWithSymbolAfter('Anmelden'));
    await tester.pumpAndSettle();
  }

  testWidgets('die Anmeldung legt sich über die offene Seite, und danach steht '
      'man wieder dort', (WidgetTester tester) async {
    await start(tester);
    container.read(appRouterProvider).go(const KioskRoute().location);
    await tester.pumpAndSettle();
    expect(find.byType(KioskPage), findsOneWidget);

    auth.emit(const AuthSession.signedOut());
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text(german), findsOneWidget);

    await signIn(tester);
    expect(find.byType(LoginPage), findsNothing);
    expect(find.byType(KioskPage), findsOneWidget);
    expect(container.read(endedSessionProvider), isNull);
    expect(lastAccount.read(), 'user-1');
  });

  testWidgets('eine falsche Eingabe ersetzt den Hinweis, der Zurück-Pfeil '
      'macht als Gast weiter und fragt nie wieder', (tester) async {
    await start(tester);
    auth.emit(const AuthSession.signedOut());
    await tester.pumpAndSettle();
    await tester.ensureVisible(findTextWithSymbolAfter('Anmelden'));
    await tester.tap(findTextWithSymbolAfter('Anmelden'));
    await tester.pumpAndSettle();
    expect(find.text(german), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsNothing);
    expect(container.read(endedSessionProvider), isNull);
    expect(lastAccount.read(), isNull);
  });

  testWidgets('endete sie vor dem Start, steht der Hinweis gleich da, auch auf '
      'Englisch', (WidgetTester tester) async {
    await start(
      tester,
      session: const AuthSession.signedOut(),
      last: 'user-1',
      language: AppLanguage.en,
    );
    expect(find.text(english), findsOneWidget);
  });

  Future<TestRestorationData> kill(WidgetTester tester) async {
    await tester.pump();
    final TestRestorationData data = await tester.getRestorationData();
    await tester.pumpWidget(const SizedBox.shrink());
    return data;
  }

  testWidgets('räumt Android die App ab und endet dabei die Sitzung, steht der '
      'Hinweis da und nicht die alte Seite (E-697)', (tester) async {
    await start(tester);
    container.read(appRouterProvider).go(const KioskRoute().location);
    await tester.pumpAndSettle();
    final TestRestorationData data = await kill(tester);

    await start(
      tester,
      session: const AuthSession.signedOut(),
      last: 'user-1',
      restored: data,
    );
    expect(find.text(german), findsOneWidget);
    expect(find.byType(KioskPage), findsNothing);

    // Auch als jemand anderes nicht, und als derselbe ohne Fehler.
    auth.emit(const AuthSession.signedIn(userId: 'user-2'));
    await tester.pumpAndSettle();
    expect(find.byType(KioskPage), findsNothing);
    auth.emit(const AuthSession.signedIn(userId: 'user-1'));
    await tester.pumpAndSettle();
    expect(find.byType(KioskPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wer sich erst in der laufenden App anmeldet, findet seine Seite '
      'danach auch wieder (E-697)', (WidgetTester tester) async {
    await start(tester, session: const AuthSession.signedOut());
    container.read(appRouterProvider).go(const KioskRoute().location);
    await tester.pumpAndSettle();
    auth.emit(const AuthSession.signedIn(userId: 'user-1'));
    await tester.pumpAndSettle();
    final TestRestorationData data = await kill(tester);

    await start(tester, restored: data);
    expect(find.byType(KioskPage), findsOneWidget);
  });

  group('der Link für ein neues Passwort, während jemand angemeldet ist '
      '(P121, E-693)', () {
    for (final (AuthFailure failure, String message)
        in const <(AuthFailure, String)>[
          (
            AuthResetLinkInvalid(),
            'Der Link für ein neues Passwort gilt nicht mehr. Du bist weiter '
                'angemeldet. Einen neuen bekommst du bei der Anmeldung über '
                '„Vergessen?“.',
          ),
          (
            AuthResetLinkOtherDevice(),
            'Öffne den Link für ein neues Passwort auf dem Handy, auf dem du '
                'ihn angefordert hast. Hier bist du weiter angemeldet.',
          ),
        ]) {
      testWidgets('${failure.runtimeType}: die Seite bleibt, ein Hinweis sagt '
          'es', (WidgetTester tester) async {
        await start(tester);
        container.read(appRouterProvider).go(const KioskRoute().location);
        await tester.pumpAndSettle();

        auth.emitPasswordResetLinkFailure(failure);
        await tester.pumpAndSettle();
        expect(find.byType(LoginPage), findsNothing);
        expect(find.byType(KioskPage), findsOneWidget);
        expect(find.text(message), findsOneWidget);

        await tester.tap(find.text('Schließen'));
        await tester.pumpAndSettle();
        expect(find.text(message), findsNothing);
        expect(container.read(passwordResetLinkFailureProvider), isNull);
      });
    }

    testWidgets('ein gültiger Link öffnet „Neues Passwort“', (tester) async {
      await start(tester);
      auth.emitPasswordRecovery();
      await tester.pumpAndSettle();
      expect(find.byType(NewPasswordPage), findsOneWidget);
    });
  });

  testWidgets('ein Gast und wer selbst abmeldet sehen ihn nicht', (
    WidgetTester tester,
  ) async {
    await start(tester, session: const AuthSession.signedOut());
    expect(find.byType(LoginPage), findsNothing);

    auth.emit(const AuthSession.signedIn(userId: 'user-1'));
    await tester.pumpAndSettle();
    container.listen(accountDataWipeGuardProvider, (_, _) {});
    await container.read(signOutProvider.notifier).signOut();
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsNothing);
    expect(find.byType(SplashPage), findsOneWidget);
  });
}
