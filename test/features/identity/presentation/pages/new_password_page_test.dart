import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/identity/domain/entities/auth_session.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/pages/new_password_page.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/text_contrast.dart';
import '../../fake_auth_repository.dart';
import 'message_in_view.dart';

/// „Neues Passwort“ als Bildschirm (P40). Hier nur die Lesbarkeit (P67);
/// Speichern, Fehler und Weiche prüfen `new_password_notifier_test.dart` und
/// `profile_page_test.dart`.
void main() {
  setUpAll(loadAppFonts);

  late FakeAuthRepository auth;
  int left = 0;

  setUp(() {
    left = 0;
    auth = FakeAuthRepository(
      initial: const AuthSession.signedIn(userId: 'user-1'),
    );
  });

  tearDown(() async {
    await auth.close();
  });

  Future<void> pumpPage(
    WidgetTester tester,
    ThemeData theme, {
    Size size = const Size(390, 900),
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          authRepositoryProvider.overrideWithValue(auth),
        ],
        child: MaterialApp(
          theme: theme,
          home: NewPasswordPage(onDone: () => left++),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('auf einem kurzen Bildschirm kommt der Fehler ins Bild (P115)', (
    WidgetTester tester,
  ) async {
    await pumpPage(tester, FactTheme.light(), size: const Size(320, 300));
    await tester.ensureVisible(find.byType(PrimaryButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();
    expectInView(tester, find.byType(AuthErrorBox));
  });

  testWidgets('nach dem Speichern steht da, dass es geklappt hat, erst dann '
      'geht es weiter (P121, E-564)', (WidgetTester tester) async {
    await pumpPage(tester, FactTheme.light());
    await tester.enterText(find.byType(TextField).at(0), 'geheim-genug-1');
    await tester.enterText(find.byType(TextField).at(1), 'geheim-genug-1');
    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();

    expect(find.text('Dein neues Passwort gilt'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(left, 0);
    await tester.tap(find.text('Zur Karte'));
    await tester.pumpAndSettle();
    expect(left, 1);
  });

  testWidgets('ein zu langes Passwort sagt es am Feld, vor dem Speichern '
      '(P121, E-691)', (WidgetTester tester) async {
    await pumpPage(tester, FactTheme.light());
    final Finder tooLong = find.textContaining('Das Passwort ist zu lang.');
    await tester.enterText(find.byType(TextField).at(0), 'x' * 72);
    await tester.pump();
    expect(tooLong, findsNothing);
    await tester.enterText(find.byType(TextField).at(0), 'x' * 73);
    await tester.pump();
    expect(tooLong, findsOneWidget);
    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();
    expect(auth.updatedPasswords, isEmpty);
    expectInView(tester, find.byType(AuthErrorBox));
  });

  testWidgets('„Später“ geht ohne Umweg', (WidgetTester tester) async {
    await pumpPage(tester, FactTheme.light());
    await tester.tap(find.text('Später'));
    await tester.pumpAndSettle();
    expect(left, 1);
  });

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    Future<void> expectReadable(WidgetTester tester) async {
      final Evaluation r = await specifiedTextContrastGuideline.evaluate(
        tester,
      );
      expect(r.passed, isTrue, reason: r.reason);
    }

    for (final (String name, ThemeData Function() theme)
        in <(String, ThemeData Function())>[
          ('hell', FactTheme.light),
          ('dunkel', FactTheme.dark),
        ]) {
      testWidgets('$name, leer', (WidgetTester tester) async {
        await pumpPage(tester, theme());
        await expectReadable(tester);
      });

      testWidgets('$name, mit Fehler', (WidgetTester tester) async {
        await pumpPage(tester, theme());
        await tester.enterText(find.byType(TextField).at(0), 'geheim1');
        await tester.enterText(find.byType(TextField).at(1), 'geheim2');
        await tester.tap(find.byType(PrimaryButton));
        await tester.pumpAndSettle();
        expect(find.byType(AuthErrorBox), findsOneWidget);
        await expectReadable(tester);
      });
    }
  });
}
