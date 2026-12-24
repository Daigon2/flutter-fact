import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/repositories/auth_repository.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/widgets/username_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/keyboard.dart';
import '../../fake_auth_repository.dart';

/// Den Benutzernamen nachträglich wählen (P129c, Fall B10).
void main() {
  setUpAll(loadAppFonts);

  final AppStrings de = AppStrings.of(AppLanguage.de);
  late FakeAuthRepository auth;
  late List<bool> answers;

  setUp(() {
    auth = FakeAuthRepository(
      initial: const AuthSession.signedIn(userId: 'anna'),
    );
    answers = <bool>[];
    addTearDown(auth.close);
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool isDark = false,
    AppLanguage language = AppLanguage.de,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => unawaited(
                  showUsernameSheet(context, userId: 'anna').then(answers.add),
                ),
                child: const Text('Auf'),
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: FactTheme.light(),
          darkTheme: FactTheme.dark(),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Auf'));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester, [String? name]) async {
    if (name != null) {
      await tester.enterText(find.byType(TextField), name);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(find.byKey(UsernameSheet.saveKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(UsernameSheet.saveKey));
    await tester.pumpAndSettle();
  }

  testWidgets('ein freier Name wird gesetzt, das Blatt meldet ja', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await save(tester);
    expect(auth.setUsernameCount, 0, reason: 'leer');
    await save(tester, 'anna_m');
    expect(auth.lastSetUsernameUserId, 'anna');
    expect(auth.lastSetUsernameValue, 'anna_m');
    expect(answers, <bool>[true]);
  });

  testWidgets('vergeben oder gesperrt steht am Feld, das Blatt bleibt', (
    WidgetTester tester,
  ) async {
    auth.usernameTaken = true;
    await open(tester);
    await save(tester, 'bert');
    expect(find.text(de.text('username.taken')), findsOneWidget);
    expect(auth.setUsernameCount, 0);

    // Beim Prüfen noch frei, beim Speichern nicht mehr.
    auth
      ..usernameTaken = false
      ..setUsernameFailure = const AuthRequestRejected(code: '23505');
    await save(tester, 'carl');
    expect(find.text(de.text('username.taken')), findsOneWidget);

    auth.setUsernameFailure = const AuthRequestRejected(
      code: usernameNotAllowedCode,
    );
    await save(tester, 'admin');
    expect(find.text(de.text('username.notAllowed')), findsOneWidget);
    expect(answers, isEmpty);

    auth.setUsernameFailure = null;
    await save(tester, 'anna_m');
    expect(answers, <bool>[true]);
  });

  testWidgets('ohne Netz ein Satz, der nächste Versuch geht', (
    WidgetTester tester,
  ) async {
    auth.setUsernameFailure = const AuthBackendUnavailable(code: 'x');
    await open(tester);
    await save(tester, 'anna_m');
    expect(find.text(de.text('comments.name.failed')), findsOneWidget);
    auth.setUsernameFailure = null;
    await save(tester);
    expect(answers, <bool>[true]);
  });

  testWidgets('kam der erste Versuch doch an, gilt der Name', (
    WidgetTester tester,
  ) async {
    auth.setUsernameFailure = const AuthBackendUnavailable(code: 'x');
    await open(tester);
    await save(tester, 'anna_m');
    auth
      ..setUsernameFailure = const AuthRequestRejected(code: '55000')
      ..ownUsernames['anna'] = 'anna_m';
    await save(tester);
    expect(answers, <bool>[true]);
  });

  testWidgets('auf einem kleinen Handy verdeckt die Tastatur das Feld nicht '
      '(P121, E-694)', (WidgetTester tester) async {
    await open(tester, size: const Size(320, 420));
    await tester.tap(find.byType(EditableText));
    await openKeyboard(tester, height: 260);
    expectAboveKeyboard(tester, find.byType(EditableText));
  });

  testWidgets('abbrechen und wegwischen melden nein', (
    WidgetTester tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auf'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(answers, <bool>[false, false]);
    expect(auth.setUsernameCount, 0);
  });

  testWidgets('nach einem Kontowechsel bekommt der Falsche keinen Namen', (
    WidgetTester tester,
  ) async {
    await open(tester);
    auth.emit(const AuthSession.signedIn(userId: 'bert'));
    await tester.pumpAndSettle();
    await save(tester, 'anna_m');
    expect(auth.setUsernameCount, 0);
  });

  for (final bool isDark in <bool>[false, true]) {
    for (final AppLanguage language in AppLanguage.values) {
      testWidgets('320 dp, Schrift 3.0, ${isDark ? 'dunkel' : 'hell'}, '
          '${language.code}', (WidgetTester tester) async {
        await open(
          tester,
          size: const Size(320, 700),
          textScale: 3,
          isDark: isDark,
          language: language,
        );
        expect(tester.takeException(), isNull);
        await expectMeetsGuidelines(tester);
      });
    }
  }
}
