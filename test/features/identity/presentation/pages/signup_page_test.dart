import 'dart:async';

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_email_draft.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/confirmation_mail_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_suggestion.dart';
import 'package:fact_app/features/identity/presentation/pages/login_page.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/identity/presentation/pages/splash_page.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_checkbox.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_header.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_notice_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_switch_line.dart';
import 'package:fact_app/features/identity/presentation/widgets/city_picker.dart';
import 'package:fact_app/features/identity/presentation/widgets/confirmation_mail_resend.dart';
import 'package:fact_app/features/identity/presentation/widgets/password_strength_meter.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_ghost_button.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:fact_app/features/identity/presentation/widgets/username_field.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../services/links/fake_link_opener.dart';
import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../fake_auth_repository.dart';
import 'message_in_view.dart';

/// Die Registrierung als Bildschirm.
///
/// Gepumpt wird die ganze `FactApp` und dorthin **navigiert**, wie bei der
/// Anmeldung: der Bildschirm hat einen Zurück-Weg, einen Wechsel zur Anmeldung
/// und einen Ausgang auf die Karte, und Navigation ist ohne Router nicht
/// prüfbar.
///
/// ## Zwei Werkzeuge, die hier wichtiger sind als sonst
///
/// **Echte Schriften** ([loadAppFonts]) aus `setUpAll`. Ohne sie ist jede Glyphe
/// ein Quadrat der Schriftgröße, und die Überlaufprüfungen unten messen ein
/// Layout, das es auf keinem Gerät gibt.
///
/// **`tester.pump` mit einer Dauer statt `pumpAndSettle`**, sobald die
/// Username-Prüfung im Spiel ist. `pumpAndSettle` schiebt die Uhr in
/// 100-Millisekunden-Schritten vor, solange irgendeine Animation läuft; es würde
/// die Verzögerung von 500 ms also unkontrolliert anschieben. Wer prüfen will,
/// dass vor Ablauf **nicht** gefragt wurde, darf nicht settlen.
void main() {
  setUpAll(loadAppFonts);

  late InMemoryFirstLaunchStore firstLaunch;
  late FakeAuthRepository auth;
  DateTime now = DateTime.utc(2026, 12, 23, 12);
  late _Cities cities;
  late FakeLinkOpener links;

  setUp(() {
    firstLaunch = InMemoryFirstLaunchStore();
    auth = FakeAuthRepository();
    cities = _Cities();
    links = FakeLinkOpener();
  });

  tearDown(() async {
    await auth.close();
  });

  /// Der Bildschirm ist mit 390 x 844 gebaut, dem Rahmenmaß der PWA
  /// (`chrome.jsx:135-136`).
  void useDeviceSurface(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  /// Über den `PlatformDispatcher`, nicht über eine eigene `MediaQuery`: die läge
  /// unter der, die das `View` anlegt, und setzte `size` und `padding` auf null.
  /// Siehe die Begründung in `splash_page_test.dart`.
  void useReducedMotion(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  void useTextScale(WidgetTester tester, double scale) {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  /// Der Zufall des Vorschlags ist festgelegt: Index 6 ist `gold`.
  Widget app({AppLanguage language = AppLanguage.de, int suggestionIndex = 6}) {
    return ProviderScope(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        firstLaunchStoreProvider.overrideWithValue(firstLaunch),
        authRepositoryProvider.overrideWithValue(auth),
        cityRepositoryProvider.overrideWithValue(cities),
        randomIndexProvider.overrideWithValue((_) => suggestionIndex),
        linkOpenerProvider.overrideWithValue(links),
        confirmationMailClockProvider.overrideWithValue(() => now),
      ],
      child: const FactApp(),
    );
  }

  Future<void> tapText(WidgetTester tester, String label) async {
    final finder = find.text(label);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Startbildschirm, dann der Knopf "Jetzt registrieren".
  Future<void> pumpSignup(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    int suggestionIndex = 6,
    Size size = const Size(390, 844),
  }) async {
    useDeviceSurface(tester, size: size);
    useReducedMotion(tester);
    await tester.pumpWidget(
      app(language: language, suggestionIndex: suggestionIndex),
    );
    await tester.pumpAndSettle();
    await tapText(
      tester,
      language == AppLanguage.de
          ? 'Jetzt registrieren $symbolPlace'
          : 'Create account $symbolPlace',
    );
    expect(find.byType(SignupPage), findsOneWidget);
  }

  Finder usernameInput() => find.descendant(
    of: find.byType(UsernameField),
    matching: find.byType(TextField),
  );

  Finder cityQueryInput() => find.descendant(
    of: find.byType(CityPicker),
    matching: find.byType(TextField),
  );

  Finder authFieldInput(int index) => find.descendant(
    of: find.byType(AuthField).at(index),
    matching: find.byType(TextField),
  );

  Finder usernameBadge(String text) => find.descendant(
    of: find.byType(UsernameField),
    matching: find.text(text),
  );

  Finder usernameMark(AppSymbol symbol) => find.descendant(
    of: find.byType(UsernameField),
    matching: findSymbol(symbol),
  );

  /// Die Rahmenfarbe des Username-Feldes, wie sie gezeichnet wird.
  Color usernameBorderColor(WidgetTester tester) {
    final container = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byType(UsernameField),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = container.decoration! as BoxDecoration;
    return decoration.border!.top.color;
  }

  /// Das Kästchen der Datenschutz-Zustimmung (P72).
  Finder privacyBox() => find.byKey(SignupPage.privacyConsentKey);

  /// Das Kästchen „mindestens 16“ (P90).
  Finder ageBox() => find.byKey(SignupPage.ageConfirmationKey);

  /// Tippt einen Username und lässt die Prüfung ablaufen.
  Future<void> enterUsername(WidgetTester tester, String value) async {
    await tester.enterText(usernameInput(), value);
    await tester.pump(UsernameCheckNotifier.checkDelay);
  }

  Future<void> tick(WidgetTester tester, Finder box) async {
    await tester.ensureVisible(box);
    await tester.pump();
    await tester.tap(box);
    await tester.pump();
  }

  /// Füllt das Formular vollständig aus.
  Future<void> fillForm(
    WidgetTester tester, {
    String username = 'stadtfuchs_m',
    String email = 'jan@example.de',
    String password = 'geheim',
    bool acceptTerms = true,
    bool confirmAge = true,
  }) async {
    await enterUsername(tester, username);
    await tester.enterText(authFieldInput(0), email);
    await tester.enterText(authFieldInput(1), password);
    await tester.pump();
    if (acceptTerms) {
      await tick(tester, privacyBox());
    }
    if (confirmAge) {
      await tick(tester, ageBox());
    }
  }

  Future<void> submit(WidgetTester tester) =>
      tapText(tester, 'Jetzt registrieren $symbolPlace');

  group('Der Weg hierher', () {
    testWidgets('der Startbildschirm öffnet die Registrierung, nicht die '
        'Anmeldung', (tester) async {
      await pumpSignup(tester);

      // Beide Richtungen: ohne die zweite Zeile bleibt ein vertauschtes Ziel
      // unentdeckt.
      expect(find.byType(SignupPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
    });

    testWidgets('der Zurück-Pfeil führt auf den Startbildschirm', (
      tester,
    ) async {
      await pumpSignup(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(AuthHeader),
          matching: find.byType(SplashPressable),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(SignupPage), findsNothing);
      // Die Merkung darf dabei **nicht** gesetzt worden sein.
      expect(firstLaunch.hasLaunched(), isFalse);
    });

    testWidgets('"Anmelden" in der Fußzeile wechselt zur Anmeldung', (
      tester,
    ) async {
      await pumpSignup(tester);

      await tapText(tester, 'Anmelden');

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(SignupPage), findsNothing);
    });
  });

  group('Die E-Mail muss niemand zweimal tippen (P121, E-565)', () {
    String typedEmail(WidgetTester tester) =>
        tester.widget<TextField>(authFieldInput(0)).controller!.text;

    testWidgets('von der Registrierung geht sie zur Anmeldung mit', (
      tester,
    ) async {
      await pumpSignup(tester);
      await tester.enterText(authFieldInput(0), 'jan@example.de');
      await tapText(tester, 'Anmelden');

      expect(find.byType(LoginPage), findsOneWidget);
      expect(typedEmail(tester), 'jan@example.de');
    });

    testWidgets('und von der Anmeldung zur Registrierung', (tester) async {
      await pumpSignup(tester);
      await tapText(tester, 'Anmelden');
      await tester.enterText(authFieldInput(0), 'mia@example.de');
      await tapText(tester, 'Konto erstellen');

      expect(find.byType(SignupPage), findsOneWidget);
      expect(typedEmail(tester), 'mia@example.de');
    });

    testWidgets('auch über den Zurück-Pfeil und den Startbildschirm', (
      tester,
    ) async {
      await pumpSignup(tester);
      await tester.enterText(authFieldInput(0), 'jan@example.de');
      await tester.tap(
        find.descendant(
          of: find.byType(AuthHeader),
          matching: find.byType(SplashPressable),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SplashLoginLink));
      await tester.pumpAndSettle();

      expect(typedEmail(tester), 'jan@example.de');
    });

    testWidgets('wer angemeldet ist, hinterlässt keine Adresse', (
      tester,
    ) async {
      await pumpSignup(tester);
      await fillForm(tester);
      final ProviderContainer container = ProviderScope.containerOf(
        tester.element(find.byType(SignupPage)),
      );
      expect(container.read(authEmailDraftProvider), 'jan@example.de');
      await submit(tester);

      expect(find.byType(MapPage), findsOneWidget);
      expect(container.read(authEmailDraftProvider), isEmpty);
    });
  });

  group('Texte', () {
    testWidgets('zeigt die Texte der Quelle auf Deutsch', (tester) async {
      await pumpSignup(tester);

      for (final text in <String>[
        // Kopfzeile mit Titel, anders als bei der Anmeldung.
        'KONTO ERSTELLEN',
        // Hero.
        // E-126: hier stand „+50 XP beim ersten Login“, und niemand zahlte sie.
        'KOSTENLOSES KONTO',
        'Leg los.',
        // `signup.heroBody` und `username.label` tragen den Oktober-Stand der
        // PWA (`translations.jsx`).
        'Mit Konto hast du deine Fakten auf jedem Gerät. Was du als Gast gesammelt hast, kommt mit.',
        // Username-Block.
        'BENUTZERNAME',
        'z.B. stadtfuchs_m',
        'Sichtbar in der Rangliste, 3 bis 24 Zeichen. Lässt sich später nicht ändern.',
        // Formular.
        'E-MAIL',
        'name@beispiel.de',
        'PASSWORT',
        'Mind. 6 Zeichen',
        'ZEIGEN',
        // Stadt-Picker.
        'HEIMATSTADT · OPTIONAL',
        'Stadt suchen…',
        // Stadtname und Ländercode sind **ein** Text mit zwei Stilen, wie in der
        // Quelle. `find.text` vergleicht deshalb die zusammengesetzte Fassung.
        'München DE',
        'Rom IT',
        'Passau DE',
        'Regensburg DE',
        // Fußzeile.
        'Bereits Mitglied?',
        'Anmelden',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // Der Primärknopf trägt denselben Text wie der Knopf, der hierher
      // geführt hat.
      expect(findTextWithSymbolAfter('Jetzt registrieren'), findsOneWidget);
    });

    testWidgets('die Einwilligung nennt nur noch den Datenschutz', (
      tester,
    ) async {
      // `signup.consent` mit `{privacy}` (`screen-auth.jsx:878-886`).
      await pumpSignup(tester);

      final checkbox = tester.widget<AuthCheckbox>(privacyBox());
      expect(
        checkbox.label,
        'Ich habe die Datenschutzerklärung gelesen und bin einverstanden.',
      );
      // Der mittlere Teil ist hervorgehoben und seit P72 ein Link, und
      // zusammen ergeben die Teile genau den Satz.
      final List<TextSpan> spans = checkbox.labelSpans!.cast<TextSpan>();
      expect(spans, hasLength(3));
      expect(spans[1].text, 'Datenschutzerklärung');
      expect(spans[1].style?.fontWeight, FontWeight.w700);
      expect(spans.map((TextSpan s) => s.text).join(), checkbox.label);
    });

    testWidgets('ein Tipp auf „Datenschutzerklärung“ öffnet sie (P72)', (
      tester,
    ) async {
      await pumpSignup(tester);
      await tester.ensureVisible(privacyBox());
      await tester.pumpAndSettle();

      await tester.tapOnText(
        find.textRange.ofSubstring('Datenschutzerklärung'),
      );
      await tester.pumpAndSettle();

      expect(links.opened, <Uri>[privacyPolicyUri]);
      // Der Tipp auf den Link setzt das Kästchen nicht: wer liest, hat noch
      // nicht eingewilligt.
      expect(tester.widget<AuthCheckbox>(privacyBox()).checked, isFalse);
    });

    testWidgets('ein Tipp neben den Link setzt weiter das Kästchen', (
      tester,
    ) async {
      await pumpSignup(tester);
      await tester.ensureVisible(privacyBox());
      await tester.pumpAndSettle();

      await tester.tapOnText(find.textRange.ofSubstring('einverstanden'));
      await tester.pumpAndSettle();

      expect(links.opened, isEmpty);
      expect(tester.widget<AuthCheckbox>(privacyBox()).checked, isTrue);
    });

    testWidgets('der Vorleser kann beide Kästchen ankreuzen (P121, E-566)', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpSignup(tester);
      for (final Key key in <Key>[
        SignupPage.privacyConsentKey,
        SignupPage.ageConfirmationKey,
      ]) {
        AuthCheckbox box() => tester.widget<AuthCheckbox>(find.byKey(key));
        expect(box().checked, isFalse);
        await tester.ensureVisible(find.byKey(key));
        await tester.pump();
        final SemanticsNode node = tester.getSemantics(find.byKey(key));
        expect(
          node.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
          reason: box().label,
        );
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await tester.pump();
        expect(box().checked, isTrue);
      }
      semantics.dispose();
    });

    testWidgets('ein Screenreader erreicht den Link als eigene Aktion', (
      tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await pumpSignup(tester);

      final SemanticsNode node = tester.getSemantics(privacyBox());
      final int actionId = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Datenschutzerklärung'),
      );
      expect(node.getSemanticsData().customSemanticsActionIds, <int>[actionId]);
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        actionId,
      );
      await tester.pumpAndSettle();

      expect(links.opened, <Uri>[privacyPolicyUri]);
      semantics.dispose();
    });

    testWidgets('ohne Browser nennt die Registrierung die Adresse', (
      tester,
    ) async {
      links.succeeds = false;
      await pumpSignup(tester);
      await tester.ensureVisible(privacyBox());
      await tester.pumpAndSettle();

      await tester.tapOnText(
        find.textRange.ofSubstring('Datenschutzerklärung'),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Die Datenschutzerklärung ließ sich nicht öffnen. Du findest sie '
          'unter fact-cityguide.netlify.app/privacy.html.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('auf Englisch stehen die englischen Texte', (tester) async {
      await pumpSignup(tester, language: AppLanguage.en);

      for (final text in <String>[
        'CREATE ACCOUNT',
        'FREE ACCOUNT',
        'Get started.',
        'With an account, your stories are on every device. Anything you collected as a guest moves over with you.',
        'e.g. cityfox_m',
        'Shown on the leaderboard, 3 to 24 characters. It can’t be changed later.',
        'At least 6 characters',
        'HOME CITY · OPTIONAL',
        'Search for a city…',
        'Already have an account?',
        'Sign in',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Leg los.'), findsNothing);
    });

    testWidgets('unter der Zustimmung steht ein eigenes Kästchen für das '
        'Alter, beim Öffnen leer (P90)', (tester) async {
      await pumpSignup(tester);

      final AuthCheckbox age = tester.widget<AuthCheckbox>(ageBox());
      expect(age.label, 'Ich bin mindestens 16 Jahre alt.');
      expect(age.checked, isFalse);
      // Kein Link und keine Hervorhebung: es gibt nichts nachzulesen.
      expect(age.link, isNull);
      expect(age.labelSpans, isNull);
      expect(find.byType(AuthCheckbox), findsNWidgets(2));
      expect(
        tester.getTopLeft(ageBox()).dy,
        greaterThan(tester.getTopLeft(privacyBox()).dy),
      );
    });

    testWidgets('ein Tipp setzt nur das Alterskästchen, ein zweiter nimmt es '
        'zurück', (tester) async {
      await pumpSignup(tester);

      await tick(tester, ageBox());
      expect(tester.widget<AuthCheckbox>(ageBox()).checked, isTrue);
      expect(tester.widget<AuthCheckbox>(privacyBox()).checked, isFalse);

      await tick(tester, ageBox());
      expect(tester.widget<AuthCheckbox>(ageBox()).checked, isFalse);
    });

    testWidgets('auf Englisch heißt das Alterskästchen englisch', (
      tester,
    ) async {
      await pumpSignup(tester, language: AppLanguage.en);

      expect(
        tester.widget<AuthCheckbox>(ageBox()).label,
        'I am at least 16 years old.',
      );
    });

    testWidgets('die Passwortstärke ist auf Englisch englisch', (tester) async {
      await pumpSignup(tester, language: AppLanguage.en);

      await tester.enterText(authFieldInput(1), 'abcdefgA1!');
      await tester.pump();
      expect(find.text('STRONG'), findsOneWidget);

      // Die Städte heißen englisch, der Vorschlag entsteht weiter
      // aus deutschen Wörtern.
      await tapText(tester, 'Rome IT');
      expect(
        tester.widget<TextField>(usernameInput()).controller!.text,
        'goldfuchs_r',
      );
    });
  });

  group('Das Username-Feld', () {
    testWidgets('beginnt ohne Abzeichen und mit neutralem Rahmen', (
      tester,
    ) async {
      await pumpSignup(tester);

      expect(usernameBorderColor(tester), FactColors.light.border2);
      expect(usernameMark(TextSymbols.check), findsNothing);
      expect(usernameMark(TextSymbols.cross), findsNothing);
      expect(usernameBadge('...'), findsNothing);
      expect(usernameBadge('Bereits vergeben'), findsNothing);
    });

    testWidgets('checking zeigt drei graue Punkte, ohne Farbwechsel am '
        'Rahmen', (tester) async {
      await pumpSignup(tester);

      await tester.enterText(usernameInput(), 'stadtfuchs_m');
      await tester.pump();

      expect(usernameBadge('...'), findsOneWidget);
      expect(
        tester.widget<Text>(usernameBadge('...')).style!.color,
        FactColors.light.ink2,
      );
      expect(usernameBorderColor(tester), FactColors.light.border2);

      // Aufräumen: ein offener Scheintimer lässt den Test scheitern.
      await tester.pump(UsernameCheckNotifier.checkDelay);
    });

    testWidgets('ok zeigt die Glyphe und einen türkisen Rahmen', (
      tester,
    ) async {
      await pumpSignup(tester);

      await enterUsername(tester, 'stadtfuchs_m');

      expect(usernameMark(TextSymbols.check), findsOneWidget);
      // Das Wort hört nur der Vorleser.
      expect(usernameBadge('Verfügbar'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Verfügbar')), findsOneWidget);
      expect(usernameBorderColor(tester), UsernameField.okColor);
    });

    testWidgets('taken zeigt den übersetzten Text und einen roten Rahmen', (
      tester,
    ) async {
      auth.usernameTaken = true;
      await pumpSignup(tester);

      await enterUsername(tester, 'stadtfuchs_m');

      expect(usernameBadge('Bereits vergeben'), findsOneWidget);
      expect(usernameBorderColor(tester), UsernameField.errorColor);
    });

    testWidgets('invalid zeigt die Glyphe und einen roten Rahmen', (
      tester,
    ) async {
      await pumpSignup(tester);

      await tester.enterText(usernameInput(), 'stadt fuchs');
      await tester.pump();

      // Auch hier eine Glyphe: `username.invalid` ("Nur Buchstaben, Ziffern und
      // _ (max. 20)") existiert und wird in der PWA nicht benutzt.
      expect(usernameMark(TextSymbols.cross), findsOneWidget);
      expect(
        usernameBadge('Nur Buchstaben, Ziffern und _ (max. 20)'),
        findsNothing,
      );
      expect(usernameBorderColor(tester), UsernameField.errorColor);
      expect(auth.checkedUsernames, isEmpty);
    });

    group('sagt, was am Namen nicht stimmt (P121, Fund 12)', () {
      for (final (AppLanguage language, String name, String problem)
          in <(AppLanguage, String, String)>[
            (
              AppLanguage.de,
              'Jonas M',
              'Ein Leerzeichen geht hier nicht, ein Unterstrich schon.',
            ),
            (
              AppLanguage.de,
              'jörg-m',
              'Erlaubt sind nur a bis z, Ziffern und der Unterstrich.',
            ),
            (AppLanguage.de, 'jo', 'Mindestens 3 Zeichen.'),
            (
              AppLanguage.en,
              'Jonas M',
              'You can’t use a space here, but an underscore is fine.',
            ),
            (
              AppLanguage.en,
              'jörg-m',
              'Only a to z, digits and the underscore are allowed.',
            ),
            (AppLanguage.en, 'jo', 'At least 3 characters.'),
          ]) {
        testWidgets('${language.code}: „$name“', (tester) async {
          await pumpSignup(tester, language: language);
          await tester.enterText(usernameInput(), name);
          await tester.pump();
          expect(find.text(problem), findsOneWidget);

          await tester.enterText(usernameInput(), 'jonas_m');
          await tester.pump();
          expect(find.text(problem), findsNothing);
          await tester.pumpAndSettle();
        });
      }

      testWidgets('die Meldung oben geht weg, sobald man den Namen ändert', (
        tester,
      ) async {
        await pumpSignup(tester);
        await fillForm(tester);
        await tester.enterText(usernameInput(), 'Jonas M');
        await tester.pump();
        await submit(tester);
        const String message =
            'Der Benutzername passt noch nicht. Der Grund steht am Feld.';
        expect(find.text(message), findsOneWidget);
        expect(find.text('Pflichtfeld'), findsNothing);

        await tester.enterText(usernameInput(), 'jonas_m');
        await tester.pump();
        expect(find.text(message), findsNothing);
        await tester.pumpAndSettle();
      });

      testWidgets('ebenso die Meldung zum Kästchen, sobald es sitzt', (
        tester,
      ) async {
        await pumpSignup(tester);
        await fillForm(tester, acceptTerms: false);
        await submit(tester);
        const String message = 'Bitte stimm der Datenschutzerklärung zu.';
        expect(find.text(message), findsOneWidget);
        await tick(tester, privacyBox());
        expect(find.text(message), findsNothing);
      });
    });

    testWidgets('ein geleertes Feld hat kein Abzeichen', (tester) async {
      // Bewusste Abweichung: die Quelle setzt hier `invalid` und zeigt ein rotes
      // Kreuz an einem leeren Feld.
      await pumpSignup(tester);

      await enterUsername(tester, 'stadtfuchs_m');
      expect(usernameMark(TextSymbols.check), findsOneWidget);

      await tester.enterText(usernameInput(), '');
      await tester.pump();

      expect(usernameMark(TextSymbols.cross), findsNothing);
      expect(usernameMark(TextSymbols.check), findsNothing);
      expect(usernameBorderColor(tester), FactColors.light.border2);
    });

    testWidgets('vor Ablauf der Verzögerung ist der Server nicht gefragt', (
      tester,
    ) async {
      await pumpSignup(tester);

      await tester.enterText(usernameInput(), 'stadtfuchs_m');
      await tester.pump(
        UsernameCheckNotifier.checkDelay - const Duration(milliseconds: 1),
      );
      expect(auth.checkedUsernames, isEmpty);

      await tester.pump(const Duration(milliseconds: 1));
      expect(auth.checkedUsernames, <String>['stadtfuchs_m']);
    });

    testWidgets('das Feld nimmt höchstens vierundzwanzig Zeichen', (
      tester,
    ) async {
      await pumpSignup(tester);

      await tester.enterText(usernameInput(), 'a' * 30);
      await tester.pump();

      expect(
        tester.widget<TextField>(usernameInput()).controller!.text,
        'a' * 24,
      );
      await tester.pump(UsernameCheckNotifier.checkDelay);
    });
  });

  group('Das Passwortfeld', () {
    testWidgets('ist verdeckt, und "ZEIGEN" kippt Text und Verdeckung', (
      tester,
    ) async {
      // Die Anmeldung hat diesen Test seit Schritt 9, die Registrierung nicht.
      // Nachgemessen: `obscureText: _passwordVisible` statt `!_passwordVisible`
      // überlebte die Suite. Der Nutzer sähe sein Passwort von Anfang an im
      // Klartext, und "ZEIGEN" würde es verstecken.
      await pumpSignup(tester);

      TextField passwordField() => tester.widget<TextField>(authFieldInput(1));
      expect(passwordField().obscureText, isTrue);

      await tapText(tester, 'ZEIGEN');

      expect(find.text('VERBERGEN'), findsOneWidget);
      expect(find.text('ZEIGEN'), findsNothing);
      expect(passwordField().obscureText, isFalse);

      // Und zurück. Ohne diesen Teil bliebe eine Verdeckung unentdeckt, die nur
      // in eine Richtung schaltet.
      await tapText(tester, 'VERBERGEN');

      expect(find.text('ZEIGEN'), findsOneWidget);
      expect(passwordField().obscureText, isTrue);
    });

    testWidgets('kündigt dem Passwortspeicher ein neues Passwort an', (
      tester,
    ) async {
      // `autoComplete="new-password"` in der Quelle. Mit `AutofillHints.password`
      // setzt ein Passwortspeicher das **bestehende** Passwort ein, statt ein
      // neues vorzuschlagen: genau das falsche Verhalten in einer
      // Registrierung. Nachgemessen, die Vertauschung überlebte die Suite.
      await pumpSignup(tester);

      expect(
        tester.widget<TextField>(authFieldInput(1)).autofillHints,
        <String>[AutofillHints.newPassword],
      );
    });

    testWidgets('das E-Mail-Feld öffnet die E-Mail-Tastatur', (tester) async {
      // Ohne `TextInputType.emailAddress` fehlen @ und Punkt auf der ersten
      // Tastaturebene. Auch das überlebte als Mutation.
      await pumpSignup(tester);

      final email = tester.widget<TextField>(authFieldInput(0));
      expect(email.keyboardType, TextInputType.emailAddress);
      expect(email.autofillHints, <String>[AutofillHints.email]);
    });
  });

  group('Die Passwort-Stärke', () {
    testWidgets('erscheint erst mit einer Eingabe', (tester) async {
      await pumpSignup(tester);

      expect(find.byType(PasswordStrengthMeter), findsNothing);

      await tester.enterText(authFieldInput(1), 'a');
      await tester.pump();

      expect(find.byType(PasswordStrengthMeter), findsOneWidget);
    });

    testWidgets('über 72 Bytes steht am Feld, dass es zu lang ist, statt '
        '„Stark“ (P121, E-691)', (tester) async {
      await pumpSignup(tester);
      final Finder tooLong = find.text(
        'Das Passwort ist zu lang. Möglich sind 72 Zeichen, Umlaute und '
        'Emojis zählen mehrfach.',
      );

      await tester.enterText(authFieldInput(1), 'Aa1!${'x' * 68}');
      await tester.pump();
      expect(find.text('STARK'), findsOneWidget);
      expect(tooLong, findsNothing);

      await tester.enterText(authFieldInput(1), 'Aa1!${'x' * 67}ä');
      await tester.pump();
      expect(find.byType(PasswordStrengthMeter), findsNothing);
      expect(tooLong, findsOneWidget);
    });

    testWidgets('zeigt die fünf Stufen mit ihren Texten', (tester) async {
      await pumpSignup(tester);

      const cases = <String, String>{
        'a': 'ZU SCHWACH',
        'abcdefgh': 'SCHWACH',
        'abcdefgA': 'GEHT SO',
        'abcdefgA1': 'GUT',
        'abcdefgA1!': 'STARK',
      };
      for (final entry in cases.entries) {
        await tester.enterText(authFieldInput(1), entry.key);
        await tester.pump();
        expect(find.text(entry.value), findsOneWidget, reason: entry.key);
      }
    });

    testWidgets('ab Stufe 3 wird die Beschriftung grün', (tester) async {
      await pumpSignup(tester);

      await tester.enterText(authFieldInput(1), 'abcdefgA');
      await tester.pump();
      expect(
        tester.widget<Text>(find.text('GEHT SO')).style!.color,
        FactColors.light.ink2,
      );

      await tester.enterText(authFieldInput(1), 'abcdefgA1');
      await tester.pump();
      expect(
        tester.widget<Text>(find.text('GUT')).style!.color,
        PasswordStrengthMeter.strongColor,
      );
    });

    testWidgets('"Zu schwach" blockiert die Registrierung nicht', (
      tester,
    ) async {
      await pumpSignup(tester);

      await fillForm(tester, password: 'x');
      expect(find.text('ZU SCHWACH'), findsOneWidget);
      await submit(tester);

      expect(auth.signUpCount, 1);
      expect(find.byType(MapPage), findsOneWidget);
    });
  });

  group('Der Stadt-Picker', () {
    Finder mark() => find.descendant(
      of: find.byType(CityPicker),
      matching: findSymbol(TextSymbols.check),
    );

    testWidgets('nichts ist vorausgewählt, und ohne Auswahl geht keine Stadt '
        'mit', (tester) async {
      await pumpSignup(tester);

      expect(find.text('München DE'), findsOneWidget);
      expect(mark(), findsNothing);

      await fillForm(tester);
      await submit(tester);

      expect(auth.signUpCount, 1);
      expect(auth.lastSignUpHomeCity, isNull);
      expect(find.byType(MapPage), findsOneWidget);
    });

    testWidgets('ein Tap wählt die Stadt aus und schickt ihre Kennung mit', (
      tester,
    ) async {
      await pumpSignup(tester);

      await fillForm(tester);
      await tapText(tester, 'Passau DE');
      // Die Marke sitzt in der Karte von Passau, nicht in einer anderen.
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Passau DE'),
            matching: find.byType(SplashPressable),
          ),
          matching: mark(),
        ),
        findsOneWidget,
      );
      await submit(tester);

      expect(auth.lastSignUpHomeCity, const CityId('id-passau'));
    });

    testWidgets('ein zweiter Tap nimmt die Auswahl zurück', (tester) async {
      await pumpSignup(tester);

      await fillForm(tester);
      await tapText(tester, 'Passau DE');
      await tapText(tester, 'Passau DE');
      expect(mark(), findsNothing);
      await submit(tester);

      expect(auth.lastSignUpHomeCity, isNull);
    });

    testWidgets('eine leere Städteliste blendet das Feld aus, registrieren '
        'geht trotzdem', (tester) async {
      cities.list = const <City>[];
      await pumpSignup(tester);

      expect(find.byType(CityPicker), findsNothing);
      await fillForm(tester);
      await submit(tester);

      expect(auth.signUpCount, 1);
      expect(auth.lastSignUpHomeCity, isNull);
      expect(find.byType(MapPage), findsOneWidget);
    });

    testWidgets('eine Liste, die nicht zu laden ist, ebenso', (tester) async {
      cities.failure = const CityListUnavailable('42P01');
      await pumpSignup(tester);

      expect(find.byType(CityPicker), findsNothing);
      await fillForm(tester);
      await submit(tester);

      expect(auth.signUpCount, 1);
      expect(auth.lastSignUpHomeCity, isNull);
      expect(find.byType(MapPage), findsOneWidget);
    });

    testWidgets('auf Englisch heißen die Städte englisch', (tester) async {
      await pumpSignup(tester, language: AppLanguage.en);

      expect(find.text('Munich DE'), findsOneWidget);
      expect(find.text('Rome IT'), findsOneWidget);
      expect(find.text('München DE'), findsNothing);
    });

    testWidgets('weder alte Faktenzahlen noch ein Bonus stehen da', (
      tester,
    ) async {
      await pumpSignup(tester);

      expect(find.textContaining('593'), findsNothing);
      expect(find.textContaining('XP Bonus'), findsNothing);
    });

    testWidgets('die Suche filtert die Liste', (tester) async {
      await pumpSignup(tester);

      await tester.enterText(cityQueryInput(), 'reg');
      await tester.pump();

      expect(find.text('Regensburg DE'), findsOneWidget);
      expect(find.text('München DE'), findsNothing);
      expect(find.text('Rom IT'), findsNothing);
      expect(find.text('Passau DE'), findsNothing);
    });

    testWidgets('ein leeres Ergebnis sagt das', (tester) async {
      await pumpSignup(tester);

      await tester.enterText(cityQueryInput(), 'Paris');
      await tester.pump();

      expect(find.text('München DE'), findsNothing);
      // P121, E-562: wer seine Stadt nicht findet, erfährt, welche es gibt.
      expect(
        find.text(
          'Diese Stadt ist noch nicht dabei. FACT gibt es bisher in München, '
          'Passau, Regensburg, Rom. Du kannst das Feld auch leer lassen.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('auf Englisch mit den englischen Namen', (tester) async {
      await pumpSignup(tester, language: AppLanguage.en);

      await tester.enterText(cityQueryInput(), 'London');
      await tester.pump();

      expect(
        find.text(
          'That city isn’t included yet. So far, FACT is in Munich, '
          'Passau, Regensburg, Rome. You can also leave this empty.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('sind es viele Städte, steht dort die Zahl', (tester) async {
      cities.list = <City>[
        for (int i = 0; i < 12; i++) _city('stadt-$i', 'Stadt $i'),
      ];
      await pumpSignup(tester);

      await tester.enterText(cityQueryInput(), 'Paris');
      await tester.pump();

      expect(
        find.text(
          'Diese Stadt ist noch nicht dabei. FACT gibt es bisher in 12 '
          'Städten. Du kannst das Feld auch leer lassen.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('das Löschen-Zeichen erscheint nur bei gefüllter Suche', (
      tester,
    ) async {
      await pumpSignup(tester);

      expect(find.text('×'), findsNothing);

      await tester.enterText(cityQueryInput(), 'rom');
      await tester.pump();
      expect(find.text('×'), findsOneWidget);

      await tapText(tester, '×');
      expect(find.text('×'), findsNothing);
      expect(find.text('München DE'), findsOneWidget);
    });

    testWidgets('bei leerem Username-Feld entsteht ein Vorschlag, der sofort '
        'geprüft wird', (tester) async {
      await pumpSignup(tester);

      await tapText(tester, 'Rom IT');

      expect(
        tester.widget<TextField>(usernameInput()).controller!.text,
        'goldfuchs_r',
      );
      // Der Vorschlag löst die Prüfung aus: vorher keine Anfrage, nach Ablauf
      // der Verzögerung genau eine.
      expect(auth.checkedUsernames, isEmpty);
      await tester.pump(UsernameCheckNotifier.checkDelay);
      expect(auth.checkedUsernames, <String>['goldfuchs_r']);
      expect(usernameMark(TextSymbols.check), findsOneWidget);
    });

    testWidgets('eine Stadt mit Umlaut vorn ergibt einen gültigen Namen', (
      tester,
    ) async {
      cities.list = <City>[_city('ueberlingen', 'Überlingen')];
      await pumpSignup(tester);

      await tapText(tester, 'Überlingen DE');
      await tester.pump(UsernameCheckNotifier.checkDelay);

      expect(auth.checkedUsernames, <String>['goldfuchs_u']);
    });

    testWidgets('ein gefülltes Username-Feld wird nicht überschrieben', (
      tester,
    ) async {
      await pumpSignup(tester);

      await enterUsername(tester, 'eigener_name');
      await tapText(tester, 'Rom IT');

      expect(
        tester.widget<TextField>(usernameInput()).controller!.text,
        'eigener_name',
      );
      expect(auth.checkedUsernames, <String>['eigener_name']);
    });
  });

  group('Die Reihenfolge der Validierung', () {
    testWidgets('leere Felder melden den Pflichttext und rufen nichts auf', (
      tester,
    ) async {
      await pumpSignup(tester);

      await submit(tester);

      expect(find.text('E-Mail und Passwort erforderlich.'), findsOneWidget);
      expect(auth.signUpCount, 0);
      expect(find.byType(SignupPage), findsOneWidget);
    });

    testWidgets('ohne Einwilligung erscheint der AGB-Text', (tester) async {
      await pumpSignup(tester);

      await fillForm(tester, acceptTerms: false);
      await submit(tester);

      // `signup.errAcceptTerms`, ohne AGB: die PWA verlangt nur
      // noch die Zustimmung zur Datenschutzerklärung.
      expect(
        find.text('Bitte stimm der Datenschutzerklärung zu.'),
        findsOneWidget,
      );
      expect(auth.signUpCount, 0);
    });

    testWidgets('die AGB-Meldung schlägt die Username-Meldung', (tester) async {
      // **Der Kern dieser Gruppe.** Beide Meldungen erscheinen in derselben Box
      // und beide verhindern das Abschicken; eine vertauschte Reihenfolge fällt
      // ohne diesen Test nicht auf.
      auth.usernameTaken = true;
      await pumpSignup(tester);

      await fillForm(tester, acceptTerms: false);
      await submit(tester);

      expect(
        find.text('Bitte stimm der Datenschutzerklärung zu.'),
        findsOneWidget,
      );
      expect(find.textContaining('Der Benutzername'), findsNothing);
    });

    testWidgets('mit Einwilligung bleibt die Username-Meldung übrig', (
      tester,
    ) async {
      auth.usernameTaken = true;
      await pumpSignup(tester);

      await fillForm(tester);
      await submit(tester);

      expect(
        find.text(
          'Der Benutzername passt noch nicht. Der Grund steht am Feld.',
        ),
        findsOneWidget,
      );
      expect(auth.signUpCount, 0);
    });

    testWidgets('ein leeres Username-Feld blockiert ebenfalls', (tester) async {
      await pumpSignup(tester);

      await tester.enterText(authFieldInput(0), 'jan@example.de');
      await tester.enterText(authFieldInput(1), 'geheim');
      await tester.pump();
      await tick(tester, privacyBox());
      await tick(tester, ageBox());
      await submit(tester);

      expect(find.text('Bitte gib einen Benutzernamen ein.'), findsOneWidget);
      expect(auth.signUpCount, 0);
    });

    testWidgets('ohne Altersbestätigung kein Konto, sondern eine klare '
        'Meldung (P90)', (tester) async {
      await pumpSignup(tester);

      await fillForm(tester, confirmAge: false);
      await submit(tester);

      expect(
        find.text('Bitte bestätige, dass du mindestens 16 Jahre alt bist.'),
        findsOneWidget,
      );
      expect(auth.signUpCount, 0);
      expect(find.byType(SignupPage), findsOneWidget);
    });

    testWidgets('nach dem Setzen geht die Registrierung durch', (tester) async {
      await pumpSignup(tester);

      await fillForm(tester, confirmAge: false);
      await submit(tester);
      await tick(tester, ageBox());
      await submit(tester);

      expect(auth.signUpCount, 1);
      expect(
        find.text('Bitte bestätige, dass du mindestens 16 Jahre alt bist.'),
        findsNothing,
      );
    });

    testWidgets('auf Englisch ist die Meldung englisch', (tester) async {
      await pumpSignup(tester, language: AppLanguage.en);

      await fillForm(tester, confirmAge: false);
      await tapText(tester, 'Create account $symbolPlace');

      expect(
        find.text('Please confirm that you are at least 16 years old.'),
        findsOneWidget,
      );
      expect(auth.signUpCount, 0);
    });
  });

  // P115, am Emulator gesehen: wer unten auf „Jetzt registrieren“ tippt, sah
  // die Meldung oben über dem Formular nicht, der Knopf wirkte tot.
  group('Die Meldung kommt ins Bild (P115)', () {
    testWidgets('ein Fehler, auch derselbe zum zweiten Mal', (tester) async {
      await pumpSignup(tester);
      await fillForm(tester, confirmAge: false);

      await submit(tester);
      expectInView(tester, find.byType(AuthErrorBox));

      // `submit` scrollt wieder zum Knopf hinunter.
      await submit(tester);
      expectInView(tester, find.byType(AuthErrorBox));
    });

    testWidgets('ein Fehler vom Server', (tester) async {
      auth.signUpFailure = const AuthPasswordRejected(code: 'weak_password');
      await pumpSignup(tester);
      await fillForm(tester);

      await submit(tester);
      expectInView(tester, find.byType(AuthErrorBox));
    });

    testWidgets('der Hinweis auf die Mail', (tester) async {
      auth.signUpCreatesSession = false;
      await pumpSignup(tester);
      await fillForm(tester);

      await submit(tester);
      expectInView(tester, find.byType(AuthNoticeBox));
    });
  });

  // P117, J112: die erste Mail ging eben raus, und GoTrue schickt an dieselbe
  // Adresse frühestens nach einer Minute wieder.
  testWidgets('unter dem Hinweis auf die Mail lässt sie sich nach einer Minute '
      'noch einmal senden', (tester) async {
    auth.signUpCreatesSession = false;
    await pumpSignup(tester);
    await fillForm(tester, email: ' jan@example.de ');
    await submit(tester);

    expect(find.text('Noch einmal senden in 60 s'), findsOneWidget);
    expectInView(tester, find.text('Noch einmal senden in 60 s'));

    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 1));
    await tapText(tester, 'Mail noch einmal senden');

    expect(auth.confirmationMails, <String>['jan@example.de']);
    expect(find.textContaining('kommt gleich eine neue Mail'), findsOneWidget);
    expect(find.text('Noch einmal senden in 60 s'), findsOneWidget);
  });

  group('Registrieren', () {
    testWidgets('Erfolg mit Sitzung merkt den Start, schreibt den Username '
        'und landet auf der Karte', (tester) async {
      auth.userId = 'user-42';
      await pumpSignup(tester);

      await fillForm(tester);
      expect(firstLaunch.hasLaunched(), isFalse);
      await submit(tester);

      expect(auth.signUpCount, 1);
      expect(auth.lastSignUpEmail, 'jan@example.de');
      expect(auth.lastSignUpName, 'stadtfuchs_m');
      // Die App-Wurzel trägt den Heimatort nach, sobald die Sitzung steht.
      expect(auth.claimPendingHomeCityCount, 1);
      expect(auth.setUsernameCount, 1);
      expect(auth.lastSetUsernameUserId, 'user-42');
      expect(auth.lastSetUsernameValue, 'stadtfuchs_m');
      expect(firstLaunch.hasLaunched(), isTrue);
      expect(find.byType(MapPage), findsOneWidget);
      expect(find.byType(SignupPage), findsNothing);
    });

    testWidgets('nach dem Anlegen steht „Anmelden“ gleich unter dem Hinweis, '
        'bei jeder Schrift (P121, E-622, E-730)', (tester) async {
      auth.signUpCreatesSession = false;
      await pumpSignup(tester);
      double link() => tester.getTopLeft(find.byType(AuthSwitchLine)).dy;
      double name() => tester.getTopLeft(find.byType(UsernameField)).dy;
      expect(link(), greaterThan(name()));
      await fillForm(tester);
      await submit(tester);
      expect(find.byType(AuthSwitchLine), findsOneWidget);
      expect(link(), lessThan(name()));

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      expect(link(), lessThan(name()));
    });

    testWidgets('ohne Sitzung erscheint der Bestätigungshinweis in einer '
        'positiven Box, und der Bildschirm bleibt', (tester) async {
      // Bewusste Abweichung: die Quelle zeigt diesen Satz in der **roten**
      // Fehlerbox, weil sie für Meldungen nur eine Zustandsvariable hat.
      auth.signUpCreatesSession = false;
      await pumpSignup(tester);

      await fillForm(tester);
      await submit(tester);

      expect(find.byType(AuthNoticeBox), findsOneWidget);
      expect(find.byType(AuthErrorBox), findsNothing);
      // `signup.confirmEmailHint`, Wortlaut der PWA im Oktober-Stand.
      expect(find.textContaining('Bestätige deine Adresse'), findsOneWidget);
      // Auf dem Formular geblieben, kein Routenwechsel, kein Merken.
      expect(find.byType(SignupPage), findsOneWidget);
      expect(find.byType(MapPage), findsNothing);
      expect(firstLaunch.hasLaunched(), isFalse);
      // Und die Eingaben stehen noch da.
      expect(
        tester.widget<TextField>(usernameInput()).controller!.text,
        'stadtfuchs_m',
      );
      expect(
        tester.widget<TextField>(authFieldInput(0)).controller!.text,
        'jan@example.de',
      );
      expect(auth.setUsernameCount, 0);
    });

    testWidgets(
      'räumt Android die App ab, während man die Mail sucht, steht der '
      'Hinweis danach wieder da (P121, E-697)',
      (tester) async {
        auth.signUpCreatesSession = false;
        await pumpSignup(tester);
        await fillForm(tester);
        await submit(tester);

        await tester.restartAndRestore();
        await tester.pumpAndSettle();

        expect(find.byType(SignupPage), findsOneWidget);
        expect(find.byType(AuthNoticeBox), findsOneWidget);
        expect(
          tester
              .widget<ConfirmationMailResend>(
                find.byType(ConfirmationMailResend),
              )
              .address,
          'jan@example.de',
        );
        expect(
          tester.widget<TextField>(usernameInput()).controller!.text,
          'stadtfuchs_m',
        );
        expect(
          tester.widget<TextField>(authFieldInput(1)).controller!.text,
          isEmpty,
        );
      },
    );

    testWidgets('ein fehlgeschlagenes Schreiben des Usernames wird gemeldet', (
      tester,
    ) async {
      // Die Quelle schluckt diesen Fehler (`.catch(() => {})`). Der Nutzer führt
      // dort einen Namen, den niemand gespeichert hat.
      //
      // Erreicht wird die Registrierung hier über `go` und mit erledigtem
      // Erstlauf, damit `matchedLocation` **`/signup`** ist. Warum das nötig ist,
      // steht im Test darunter.
      auth.setUsernameFailure = const AuthRequestRejected(code: '23505');
      firstLaunch = InMemoryFirstLaunchStore(hasLaunched: true);
      useDeviceSurface(tester);
      useReducedMotion(tester);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      const SignupRoute().go(tester.element(find.byType(MapPage)));
      await tester.pumpAndSettle();
      expect(find.byType(SignupPage), findsOneWidget);

      await fillForm(tester);
      await submit(tester);

      expect(find.byType(AuthErrorBox), findsOneWidget);
      expect(
        find.text('Das hat nicht geklappt. Bitte versuch es noch einmal.'),
        findsOneWidget,
      );
      expect(auth.signUpCount, 1);
      expect(auth.setUsernameCount, 1);
      // Nicht navigiert: der Vorgang ist nicht durch. Über die Erstlauf-Merkung
      // sagt dieser Test nichts, sie war hier als Vorbedingung schon gesetzt;
      // der Test darunter prüft sie.
      expect(find.byType(SignupPage), findsOneWidget);
      expect(find.byType(MapPage), findsNothing);
    });

    testWidgets('über den Startbildschirm geöffnet, schiebt die Weiche den '
        'angemeldeten Nutzer trotzdem auf die Karte', (tester) async {
      // **Gemessen, nicht vermutet, und es gehört in einen Test statt in einen
      // Kommentar.** Nach einem fehlgeschlagenen Schreiben des Usernames ist der
      // Nutzer angemeldet, das Konto existiert. Wurde die Registrierung mit
      // `push` vom Startbildschirm geöffnet, bleibt `matchedLocation` `/splash`,
      // und die Weiche in `route_guards.dart` schickt jeden Angemeldeten von
      // dort auf die Karte. Die Fehlerbox ist dann nicht mehr zu sehen.
      //
      // Das restlos zu lösen bräuchte einen Zustand "Konto angelegt, Username
      // offen" samt Oberfläche und eigenem i18n-Schlüssel. Das gehört zu
      // `features/profile` (Phase 7). Der Fehlschlag wird trotzdem nicht
      // geschluckt: er steht im Zustand des Notifiers, und die Merkung bleibt
      // ungesetzt.
      auth.setUsernameFailure = const AuthRequestRejected(code: '23505');
      await pumpSignup(tester);

      await fillForm(tester);
      await submit(tester);

      expect(find.byType(MapPage), findsOneWidget);
      expect(find.byType(SignupPage), findsNothing);
      expect(firstLaunch.hasLaunched(), isFalse);
    });

    testWidgets('eine bekannte Adresse bekommt ihren eigenen Text', (
      tester,
    ) async {
      auth.signUpFailure = const AuthEmailAlreadyRegistered(
        code: 'user_already_exists',
      );
      await pumpSignup(tester);

      await fillForm(tester);
      await submit(tester);

      expect(
        find.text('Diese E-Mail ist bereits registriert.'),
        findsOneWidget,
      );
      expect(find.byType(SignupPage), findsOneWidget);
    });

    testWidgets('ein abgelehntes Passwort ebenso', (tester) async {
      auth.signUpFailure = const AuthPasswordRejected(code: 'weak_password');
      await pumpSignup(tester);

      await fillForm(tester, password: 'kurz');
      await submit(tester);

      expect(
        find.text(
          'Das Passwort ist zu kurz oder zu leicht zu erraten. '
          'Nimm ein längeres.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('ohne Server steht das auch da, wie bei der Anmeldung', (
      tester,
    ) async {
      auth.signUpFailure = const AuthBackendUnavailable(code: '503');
      await pumpSignup(tester);

      await fillForm(tester);
      await submit(tester);

      expect(
        find.text(
          'Der Server ist gerade nicht erreichbar. '
          'Bitte versuch es später noch einmal.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('503'), findsNothing);
    });

    testWidgets('der Ladezustand sperrt nur den Knopf', (tester) async {
      auth.signUpGate = Completer<void>();
      await pumpSignup(tester);

      await fillForm(tester);
      await tester.ensureVisible(findTextWithSymbolAfter('Jetzt registrieren'));
      await tester.pump();
      await tester.tap(findTextWithSymbolAfter('Jetzt registrieren'));
      await tester.pump();

      expect(find.text('Lädt…'), findsOneWidget);
      expect(findTextWithSymbolAfter('Jetzt registrieren'), findsNothing);
      await tester.tap(find.text('Lädt…'));
      await tester.pump();
      expect(auth.signUpCount, 1);

      // Der Rest bleibt bedienbar, es gibt keinen Spinner.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(AuthHeader), findsOneWidget);

      auth.signUpGate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(MapPage), findsOneWidget);
    });

    testWidgets('Wegnavigieren während der Registrierung erzeugt keinen '
        'Fehler', (tester) async {
      auth.signUpGate = Completer<void>();
      await pumpSignup(tester);

      await fillForm(tester);
      await tester.ensureVisible(findTextWithSymbolAfter('Jetzt registrieren'));
      await tester.pump();
      await tester.tap(findTextWithSymbolAfter('Jetzt registrieren'));
      await tester.pump();

      await tapText(tester, 'Anmelden');
      expect(find.byType(LoginPage), findsOneWidget);

      auth.signUpGate!.complete();
      await tester.pumpAndSettle();

      // Die Registrierung hat stattgefunden, die Merkung nicht: dafür hätte der
      // Bildschirm noch da sein müssen. Der Rest ist die Weiche, siehe die
      // Begründung im gleichnamigen Test der Anmeldung.
      expect(auth.signUpCount, 1);
      expect(firstLaunch.hasLaunched(), isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('Maße', () {
    testWidgets('der Hero-Titel ist 30 groß, nicht die 32 der Anmeldung', (
      tester,
    ) async {
      await pumpSignup(tester);

      expect(tester.widget<Text>(find.text('Leg los.')).style!.fontSize, 30);
    });

    // Vier eigene Tests und keine Schleife in einem: eine Schleife meldet nur,
    // dass irgendeine Kombination scheitert, und man sieht nicht welche.
    for (final scale in <double>[1, 2]) {
      for (final size in <Size>[const Size(390, 844), const Size(360, 640)]) {
        final label =
            'Skalierung $scale auf ${size.width.toInt()}x${size.height.toInt()}';
        testWidgets('$label laeuft nicht ueber', (tester) async {
          // Mit echten Schriften, siehe `test/support/app_fonts.dart`: ohne die
          // waere jede dieser Messungen wertlos. 2.0 ist Androids Maximum.
          useTextScale(tester, scale);
          await pumpSignup(tester, size: size);
          // Mit Inhalt, weil Staerkeanzeige und Statusabzeichen erst dann
          // gezeichnet werden.
          await fillForm(tester, password: 'abcdefgA1!');
          await tester.pump();

          expect(tester.takeException(), isNull, reason: label);
        });
      }
    }

    testWidgets('auf einem kurzen Bildschirm bleibt alles erreichbar', (
      tester,
    ) async {
      await pumpSignup(tester, size: const Size(320, 480));

      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Bereits Mitglied?'));
      await tester.pumpAndSettle();
    });
  });

  // Die Registrierung gehörte nicht zu den sechs Seiten von P20. Benutzername
  // und Stadtwahl haben eigene Eingabefelder (`UsernameField`, `CityPicker`),
  // gebaut wie `AuthField` vor E-155; hier gemessen wie dort.
  group('Barrierefreiheit (P57)', () {
    testWidgets('Formular mit Benutzername und Stadtwahl', (tester) async {
      await pumpSignup(tester);
      expect(find.byType(UsernameField), findsOneWidget);
      expect(find.byType(CityPicker), findsOneWidget);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });

    testWidgets('mit gewählter Stadt und ausgefülltem Benutzernamen', (
      tester,
    ) async {
      await pumpSignup(tester);
      await tester.enterText(usernameInput(), 'fact_fan');
      await tester.enterText(cityQueryInput(), 'M');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('München DE'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('München DE'));
      await tester.pumpAndSettle();
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  });
}

City _city(String slug, String name, {String country = 'DE', String? en}) =>
    City(
      id: CityId('id-$slug'),
      slug: slug,
      name: name,
      names: <String, String>{'en': ?en},
      countryCode: country,
    );

/// Die Städteliste, wie sie `public.cities` liefert.
class _Cities implements CityRepository {
  List<City> list = <City>[
    _city('muenchen', 'München', en: 'Munich'),
    _city('passau', 'Passau'),
    _city('regensburg', 'Regensburg'),
    _city('rom', 'Rom', country: 'IT', en: 'Rome'),
  ];

  CityListUnavailable? failure;

  @override
  Future<List<City>> fetchCities() async {
    final CityListUnavailable? problem = failure;
    if (problem != null) {
      throw problem;
    }
    return list;
  }
}
