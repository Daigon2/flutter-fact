import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/identity/domain/failures/auth_failure.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/confirmation_mail_notifier.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/pages/login_page.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/identity/presentation/pages/splash_page.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_checkbox.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_error_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_header.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_notice_box.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../fake_auth_repository.dart';
import 'message_in_view.dart';

/// Die Anmeldung als Bildschirm.
///
/// Gepumpt wird die ganze `FactApp` und dorthin **navigiert**, statt `LoginPage`
/// allein zu bauen: der Bildschirm hat drei Ausgänge und einen Zurück-Weg, und
/// Navigation ist ohne Router nicht prüfbar. Der Weg über den Startbildschirm
/// prüft zusätzlich, dass dessen Knopf wirklich hier landet.
///
/// "Bewegung reduzieren" ist Vorbedingung, nicht Gegenstand: die Pins des
/// Startbildschirms animieren endlos, `pumpAndSettle` käme sonst nie zurück.
void main() {
  // Ohne echte Schriften ist jede Glyphe ein Quadrat der Schriftgröße, und die
  // Überlaufprüfung unten würde ein Layout messen, das es nicht gibt.
  setUpAll(loadAppFonts);

  late InMemoryFirstLaunchStore firstLaunch;
  late FakeAuthRepository auth;
  late DateTime now;

  setUp(() {
    now = DateTime.utc(2026, 12, 23, 12);
    firstLaunch = InMemoryFirstLaunchStore();
    auth = FakeAuthRepository();
  });

  tearDown(() async {
    await auth.close();
  });

  /// Der Bildschirm ist mit 390 x 844 gebaut, dem Rahmenmaß der PWA
  /// (`chrome.jsx:135-136`).
  void useDeviceSurface(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(390 * 3, 844 * 3)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  /// Über den `PlatformDispatcher` und **nicht** über eine eigene `MediaQuery`:
  /// die läge unter der, die das `View` anlegt, und setzte `size` und `padding`
  /// auf null. Siehe die Begründung in `splash_page_test.dart`.
  void useReducedMotion(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  void useTextScale(WidgetTester tester, double scale) {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Widget app({required AppLanguage language}) {
    return ProviderScope(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        firstLaunchStoreProvider.overrideWithValue(firstLaunch),
        authRepositoryProvider.overrideWithValue(auth),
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

  /// Startbildschirm, dann die Zeile "Schon ein Konto? Anmelden".
  Future<void> pumpLogin(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
  }) async {
    useDeviceSurface(tester);
    useReducedMotion(tester);
    await tester.pumpWidget(app(language: language));
    await tester.pumpAndSettle();
    // Eine Textzeile "Schon ein Konto? Anmelden" statt eines Knopfes.
    await tapText(
      tester,
      language == AppLanguage.de
          ? 'Schon ein Konto? Anmelden'
          : 'Already have an account? Sign in',
    );
    expect(find.byType(LoginPage), findsOneWidget);
  }

  Finder inputOf(int index) => find.descendant(
    of: find.byType(AuthField).at(index),
    matching: find.byType(TextField),
  );

  Future<void> fillCredentials(
    WidgetTester tester, {
    String email = 'jan@example.de',
    String password = 'geheim',
  }) async {
    await tester.enterText(inputOf(0), email);
    await tester.enterText(inputOf(1), password);
    await tester.pumpAndSettle();
  }

  group('Der Weg hierher', () {
    testWidgets('der Startbildschirm öffnet die Anmeldung, nicht die '
        'Registrierung', (tester) async {
      await pumpLogin(tester);

      // Beide Richtungen: ohne die zweite Zeile bleibt ein vertauschtes Ziel
      // unentdeckt.
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(SignupPage), findsNothing);
    });

    testWidgets('der Zurück-Pfeil führt auf den Startbildschirm', (
      tester,
    ) async {
      await pumpLogin(tester);

      // Der Knopf und nicht die Kopfzeile: deren Mitte liegt zwischen den
      // beiden Elementen und trifft nichts.
      await tester.tap(
        find.descendant(
          of: find.byType(AuthHeader),
          matching: find.byType(SplashPressable),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
      // Die Merkung darf dabei **nicht** gesetzt worden sein: nur eine
      // erfolgreiche Anmeldung setzt sie.
      expect(firstLaunch.hasLaunched(), isFalse);
    });

    testWidgets('"Konto erstellen" wechselt zur Registrierung', (tester) async {
      await pumpLogin(tester);

      await tapText(tester, 'Konto erstellen');

      expect(find.byType(SignupPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
    });
  });

  testWidgets('Barrierefreiheit (P20)', (tester) async {
    await pumpLogin(tester);
    await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
  });

  group('Texte', () {
    testWidgets('zeigt die Texte der Quelle auf Deutsch', (tester) async {
      await pumpLogin(tester);

      for (final text in <String>[
        // Hero. Eyebrow und Labels erscheinen großgeschrieben:
        // `text-transform: uppercase` steht am Element, nicht in der
        // Übersetzung.
        'WILLKOMMEN ZURÜCK',
        'Wieder da?',
        'Mach weiter, wo du aufgehört hast.',
        // Formular.
        'E-MAIL',
        'name@beispiel.de',
        'PASSWORT',
        '••••••••',
        'ZEIGEN',
        'Anmelden →',
        'ODER',
        'Mit Apple',
        'Mit Google',
        // Fußzeile.
        'Noch kein Konto?',
        'Konto erstellen',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('auf Englisch stehen die englischen Texte', (tester) async {
      await pumpLogin(tester, language: AppLanguage.en);

      for (final text in <String>[
        'WELCOME BACK',
        'Back again?',
        'Continue where you left off.',
        'E-MAIL',
        'name@example.com',
        'PASSWORD',
        'SHOW',
        'Sign in →',
        'With Apple',
        'With Google',
        'No account yet?',
        'Create account',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      // Dass die Sprache wirklich gewechselt hat, hängt an einer Verneinung:
      // ohne sie wäre die Liste oben auch dann grün, wenn beide Sprachen
      // dieselben Texte lieferten.
      expect(find.text('Wieder da?'), findsNothing);
      // E-33 gilt in beiden Sprachen, nicht nur in der deutschen.
      expect(find.text('Stay signed in'), findsNothing);
    });

    testWidgets('E-125: der Trenner ist auf Englisch englisch', (tester) async {
      // Die PWA schrieb "oder" direkt ins Markup. Das ist ein Defekt der
      // Quelle und keine Vorlage, am Emulator aufgefallen (P46).
      await pumpLogin(tester, language: AppLanguage.en);

      expect(find.text('OR'), findsOneWidget);
      expect(find.text('ODER'), findsNothing);
    });

    testWidgets('ein gescheiterter Link aus der Mail führt hierher', (
      tester,
    ) async {
      // P74: der Link kommt, während die App irgendwo steht. Die Anmeldung
      // ist der Ort, an dem man einen neuen anfordert.
      useDeviceSurface(tester);
      useReducedMotion(tester);
      await tester.pumpWidget(app(language: AppLanguage.de));
      await tester.pumpAndSettle();
      expect(find.byType(SplashPage), findsOneWidget);

      auth.emitPasswordResetLinkFailure(const AuthResetLinkInvalid());
      await tester.pumpAndSettle();

      expect(find.byType(LoginPage), findsOneWidget);
      expect(
        find.text(
          'Dieser Link ist abgelaufen oder wurde schon benutzt. Gib deine '
          'E-Mail ein und tippe auf „Vergessen?“, dann bekommst du einen '
          'neuen.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('auf Englisch erklärt er es englisch', (tester) async {
      await pumpLogin(tester, language: AppLanguage.en);

      auth.emitPasswordResetLinkFailure(const AuthResetLinkOtherDevice());
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Open the link on the phone where you requested it, or enter your '
          'email here and tap “Forgot?”.',
        ),
        findsOneWidget,
      );
    });
  });

  group('Passwort vergessen (P74)', () {
    testWidgets('ohne Adresse meldet es den Text der Quelle', (tester) async {
      await pumpLogin(tester);

      await tapText(tester, 'Vergessen?');

      expect(find.text('Bitte zuerst E-Mail eingeben.'), findsOneWidget);
      expect(auth.passwordResetRequests, isEmpty);
    });

    testWidgets('schickt die Mail an die eingegebene Adresse', (tester) async {
      await pumpLogin(tester);
      await tester.enterText(inputOf(0), ' jan@example.de ');
      await tester.pumpAndSettle();

      await tapText(tester, 'Vergessen?');

      expect(auth.passwordResetRequests, <String>['jan@example.de']);
      expect(
        find.text('✓ Passwort-Link an jan@example.de gesendet.'),
        findsOneWidget,
      );
      expect(auth.signInCount, 0);
    });

    testWidgets('während des Sendens sagt der Knopf das', (tester) async {
      auth.passwordResetGate = Completer<void>();
      await pumpLogin(tester);
      await tester.enterText(inputOf(0), 'jan@example.de');
      await tester.pumpAndSettle();

      await tapText(tester, 'Vergessen?');

      expect(find.text('Wird gesendet…'), findsOneWidget);
      expect(find.text('Vergessen?'), findsNothing);
      auth.passwordResetGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Vergessen?'), findsOneWidget);
    });

    testWidgets('ein Fehlschlag steht in der Fehlerbox', (tester) async {
      auth.passwordResetFailure = const AuthRateLimited();
      await pumpLogin(tester);
      await tester.enterText(inputOf(0), 'jan@example.de');
      await tester.pumpAndSettle();

      await tapText(tester, 'Vergessen?');

      expect(find.textContaining('Passwort-Link an'), findsNothing);
      expect(
        find.text(
          'Zu viele Versuche. Warte ein paar Minuten und versuch es dann '
          'noch einmal.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('eine neue Mail löscht die Meldung zum alten Link', (
      tester,
    ) async {
      await pumpLogin(tester);
      auth.emitPasswordResetLinkFailure(const AuthResetLinkInvalid());
      await tester.pumpAndSettle();
      expect(find.textContaining('abgelaufen'), findsOneWidget);

      await tester.enterText(inputOf(0), 'jan@example.de');
      await tester.pumpAndSettle();
      await tapText(tester, 'Vergessen?');

      expect(find.textContaining('abgelaufen'), findsNothing);
    });

    testWidgets('„Vergessen?“ ist mindestens 48 Pixel hoch (J46)', (
      tester,
    ) async {
      await pumpLogin(tester);

      final Finder button = find.ancestor(
        of: find.text('Vergessen?'),
        matching: find.byType(SplashPressable),
      );
      expect(tester.getSize(button.first).height, greaterThanOrEqualTo(48));
    });
  });

  group('Bestätigungsmail noch einmal senden (P117, J112)', () {
    const String button = 'Mail noch einmal senden';

    Future<void> signInUnconfirmed(
      WidgetTester tester, {
      AppLanguage language = AppLanguage.de,
    }) async {
      auth.failure = const AuthEmailNotConfirmed(code: 'email_not_confirmed');
      await fillCredentials(tester, email: ' jan@example.de ');
      await tapText(
        tester,
        language == AppLanguage.de ? 'Anmelden →' : 'Sign in →',
      );
    }

    /// Lässt die Uhr laufen, im Test und auf der Seite.
    Future<void> pass(WidgetTester tester, Duration time) async {
      now = now.add(time);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }

    testWidgets('ohne diese Meldung gibt es keinen Knopf', (tester) async {
      await pumpLogin(tester);
      expect(find.text(button), findsNothing);

      auth.failure = const AuthInvalidCredentials();
      await fillCredentials(tester);
      await tapText(tester, 'Anmelden →');

      expect(find.byType(AuthErrorBox), findsOneWidget);
      expect(find.text(button), findsNothing);
    });

    testWidgets('der Knopf steht im Bild und schickt an die Adresse des '
        'Versuchs', (tester) async {
      await pumpLogin(tester);
      await signInUnconfirmed(tester);

      expect(find.text('Bitte zuerst E-Mail bestätigen.'), findsOneWidget);
      expectInView(tester, find.text(button));

      // Das Feld danach zu ändern lenkt die Mail nicht um.
      await tester.enterText(inputOf(0), 'fremd@example.de');
      await tester.pumpAndSettle();
      await tapText(tester, button);

      expect(auth.confirmationMails, <String>['jan@example.de']);
      expect(
        find.text(
          '✓ Wenn dein Konto noch nicht bestätigt ist, kommt gleich eine neue '
          'Mail an jan@example.de. Schau auch im Spam nach.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('eine Minute lang zählt der Knopf herunter und tut nichts', (
      tester,
    ) async {
      await pumpLogin(tester);
      await signInUnconfirmed(tester);
      await tapText(tester, button);

      expect(find.text(button), findsNothing);
      expect(find.text('Noch einmal senden in 60 s'), findsOneWidget);

      await pass(tester, const Duration(seconds: 13));
      await tapText(tester, 'Noch einmal senden in 47 s');
      expect(auth.confirmationMails, hasLength(1));

      await pass(tester, const Duration(seconds: 47));
      await tapText(tester, button);
      expect(auth.confirmationMails, hasLength(2));
    });

    testWidgets('die Sperre gilt noch, wenn man die Seite verlässt und '
        'wiederkommt', (tester) async {
      await pumpLogin(tester);
      await signInUnconfirmed(tester);
      await tapText(tester, button);

      await tapText(tester, 'Konto erstellen');
      expect(find.byType(LoginPage), findsNothing);
      now = now.add(const Duration(seconds: 25));
      await tapText(tester, 'Anmelden');
      await signInUnconfirmed(tester);

      expect(find.text('Noch einmal senden in 35 s'), findsOneWidget);
    });

    testWidgets('während des Sendens sagt der Knopf das', (tester) async {
      auth.confirmationMailGate = Completer<void>();
      await pumpLogin(tester);
      await signInUnconfirmed(tester);

      await tapText(tester, button);

      expect(find.text('Wird gesendet…'), findsOneWidget);
      auth.confirmationMailGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Wird gesendet…'), findsNothing);
    });

    testWidgets('ohne Netz sagt es das, und man kann es gleich wieder '
        'versuchen', (tester) async {
      auth.confirmationMailFailure = const AuthBackendUnavailable();
      await pumpLogin(tester);
      await signInUnconfirmed(tester);

      await tapText(tester, button);

      expect(
        find.text(
          'Der Server hat nicht geantwortet. Hast du gerade Netz? Versuch es '
          'dann noch einmal.',
        ),
        findsOneWidget,
      );
      expect(find.text(button), findsOneWidget);
    });

    testWidgets('bremst der Server, sagt es das', (tester) async {
      auth.confirmationMailFailure = const AuthRateLimited();
      await pumpLogin(tester);
      await signInUnconfirmed(tester);

      await tapText(tester, button);

      expect(
        find.text(
          'Gerade geht keine weitere Mail raus. Warte ein paar Minuten und '
          'versuch es dann noch einmal.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('kommt gleich eine neue'), findsNothing);
    });

    testWidgets('ein neuer Versuch räumt die alte Meldung weg', (tester) async {
      await pumpLogin(tester);
      await signInUnconfirmed(tester);
      await tapText(tester, button);
      expect(find.byType(AuthNoticeBox), findsOneWidget);

      await tester.enterText(inputOf(0), 'zweite@example.de');
      await tapText(tester, 'Anmelden →');

      expect(find.byType(AuthNoticeBox), findsNothing);
      // Andere Adresse, eigene Sperre.
      expect(find.text(button), findsOneWidget);
    });

    testWidgets('auf Englisch, groß und ohne Überlauf', (tester) async {
      useTextScale(tester, 2);
      await pumpLogin(tester, language: AppLanguage.en);
      await signInUnconfirmed(tester, language: AppLanguage.en);

      await tapText(tester, 'Send the email again');

      expect(find.text('Send again in 60 s'), findsOneWidget);
      expect(
        find.text(
          '✓ If your account isn’t confirmed yet, a new email is on its way to '
          'jan@example.de. Check your spam folder too.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Barrierefreiheit', (tester) async {
      await pumpLogin(tester);
      await signInUnconfirmed(tester);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
      expect(
        tester
            .getSize(
              find
                  .ancestor(
                    of: find.text(button),
                    matching: find.byType(SplashPressable),
                  )
                  .first,
            )
            .height,
        greaterThanOrEqualTo(48),
      );

      await tapText(tester, button);
      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  });

  group('Eingabe', () {
    testWidgets('leere Felder melden den Pflichttext und rufen nichts auf', (
      tester,
    ) async {
      await pumpLogin(tester);

      await tapText(tester, 'Anmelden →');

      expect(find.text('E-Mail und Passwort erforderlich.'), findsOneWidget);
      expect(auth.signInCount, 0);
      expect(find.byType(LoginPage), findsOneWidget);
    });

    testWidgets('der Sichtbarkeitsschalter kippt Text und Verdeckung', (
      tester,
    ) async {
      await pumpLogin(tester);

      TextField passwordField() => tester.widget<TextField>(inputOf(1));
      expect(passwordField().obscureText, isTrue);

      await tapText(tester, 'ZEIGEN');

      expect(find.text('VERBERGEN'), findsOneWidget);
      expect(find.text('ZEIGEN'), findsNothing);
      expect(passwordField().obscureText, isFalse);
    });

    testWidgets('"Angemeldet bleiben" steht nicht auf dem Bildschirm', (
      tester,
    ) async {
      // E-33: das Kästchen ist entfernt, nicht nur unbeschriftet. Die
      // Begründung steht im Kopfkommentar von `LoginPage`; kurz: über
      // `persistSession` entscheidet `Supabase.initialize` beim Start, ein
      // Kästchen auf dieser Seite könnte es nicht umlegen.
      //
      // Zwei Zusicherungen und nicht eine: nach dem Typ, damit ein
      // wiedereingebautes Kästchen mit anderer Beschriftung auffällt, und nach
      // dem Text, damit auch ein anderes Bauteil mit demselben Wortlaut
      // auffällt.
      await pumpLogin(tester);

      expect(find.byType(AuthCheckbox), findsNothing);
      expect(find.text('Angemeldet bleiben'), findsNothing);
      // Die Gegenprobe zum Finder: dieselbe Suche findet auf der
      // Registrierung sehr wohl Kästchen, das Bauteil lebt also weiter:
      // Datenschutz und, seit P90, das Mindestalter.
      await tapText(tester, 'Konto erstellen');
      expect(find.byType(AuthCheckbox), findsNWidgets(2));
    });

    testWidgets('unter dem Passwortfeld steht der Feldabstand der Quelle', (
      tester,
    ) async {
      // Der Abstand ist mit dem Kästchen weggefallen und **nicht** durch eine
      // gewählte Zahl ersetzt worden. Am Kästchen hing `margin: '6px 0 22px'`;
      // was in der Quelle ohne das Kästchen dort stünde, ist der
      // `marginBottom: 12` des Feldes (`screen-auth.jsx:82`). Die 12 stehen
      // hier als Literal aus der Quelle und nicht als `AuthField.bottomSpacing`
      // — eine Zusicherung gegen die Konstante, die sie festnageln soll, wäre
      // immer wahr.
      await pumpLogin(tester);

      Finder boxOf(int index) => find.descendant(
        of: find.byType(AuthField).at(index),
        matching: find.byType(AnimatedContainer),
      );

      final passwordBottom = tester.getBottomLeft(boxOf(1)).dy;
      final buttonTop = tester.getTopLeft(find.byType(PrimaryButton).first).dy;
      expect(buttonTop - passwordBottom, 12);

      // Die Gegenprobe: derselbe Abstand liegt zwischen den beiden Feldern.
      // Ohne sie wäre der Test auch dann grün, wenn die 12 zufällig aus einer
      // ganz anderen Quelle stammten.
      // P74: gemessen an der Beschriftungszeile und nicht am Wort „PASSWORT“.
      // Die Zeile trägt jetzt „Vergessen?“ mit 48 Pixeln Tippfläche (J46),
      // die Beschriftung steht unten in ihr, direkt über dem Feld.
      final emailBottom = tester.getBottomLeft(boxOf(0)).dy;
      final passwordLabelTop = tester
          .getTopLeft(find.byType(AuthLabel).at(1))
          .dy;
      expect(passwordLabelTop - emailBottom, 12);
      final passwordLabelBottom = tester
          .getBottomLeft(find.text('PASSWORT'))
          .dy;
      final emailLabelBottom = tester.getBottomLeft(find.text('E-MAIL')).dy;
      expect(
        tester.getTopLeft(boxOf(1)).dy - passwordLabelBottom,
        tester.getTopLeft(boxOf(0)).dy - emailLabelBottom,
      );
    });
  });

  // P115: mit offener Tastatur bleibt etwa so viel übrig.
  group('Auf kurzer Fläche kommt die Meldung ins Bild (P115)', () {
    Future<void> pumpShort(WidgetTester tester) async {
      await pumpLogin(tester);
      tester.view.physicalSize = const Size(320 * 3, 300 * 3);
      await tester.pumpAndSettle();
    }

    testWidgets('nach „Anmelden“', (tester) async {
      await pumpShort(tester);

      await tapText(tester, 'Anmelden →');
      expectInView(tester, find.byType(AuthErrorBox));
    });

    testWidgets('nach „Vergessen?“', (tester) async {
      await pumpShort(tester);
      await fillCredentials(tester);

      await tapText(tester, 'Vergessen?');
      expectInView(tester, find.byType(AuthNoticeBox));
    });
  });

  group('Anmelden', () {
    testWidgets('Erfolg merkt den Start und landet auf der Karte', (
      tester,
    ) async {
      await pumpLogin(tester);
      await fillCredentials(tester);
      expect(firstLaunch.hasLaunched(), isFalse);

      await tapText(tester, 'Anmelden →');

      expect(auth.signInCount, 1);
      expect(firstLaunch.hasLaunched(), isTrue);
      expect(find.byType(MapPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
    });

    testWidgets('die beiden Felder gehen unvertauscht ans Repository', (
      tester,
    ) async {
      // Nachgemessen mit einer Mutation: `signIn(email: _password.text,
      // password: _email.text)` überlebte die ganze Suite. Der Bildschirm
      // navigierte weiter auf die Karte, und kein Test sah hin, **womit**
      // angemeldet wurde. Für die Registrierung war diese Stelle schon dicht
      // (`lastSignUpEmail` und `lastSignUpName`), für die Anmeldung nicht.
      //
      // Deshalb zwei Werte, die sich nicht verwechseln lassen. Das Passwort
      // trägt zusätzlich ein Leerzeichen: die Adresse kommt getrimmt an, das
      // Passwort **ungetrimmt**, wie in `screen-auth.jsx:465`.
      await pumpLogin(tester);
      await fillCredentials(
        tester,
        email: '  anmeldung@example.de  ',
        password: 'geheimes Wort ',
      );

      await tapText(tester, 'Anmelden →');

      expect(auth.lastEmail, 'anmeldung@example.de');
      expect(auth.lastPassword, 'geheimes Wort ');
    });

    testWidgets('nach Erfolg navigiert der Bildschirm selbst weg', (
      tester,
    ) async {
      // Der Test oben allein wäre schwach: bei offenem Erstlauf schickt die
      // Weiche nach dem Setzen der Merkung ohnehin auf die Karte, ein fehlendes
      // `go` fiele also nicht auf. Nachgemessen mit einer Mutation: ohne die
      // Navigation blieb `LoginPage` stehen.
      //
      // Hier ist der Erstlauf **erledigt**, die Anmeldung liegt über der Karte,
      // und die Weiche hat keinen Grund einzugreifen: `matchedLocation` ist
      // `/map`. Nur der Bildschirm selbst kann diesen Stapel abbauen.
      firstLaunch = InMemoryFirstLaunchStore(hasLaunched: true);
      useDeviceSurface(tester);
      useReducedMotion(tester);
      await tester.pumpWidget(app(language: AppLanguage.de));
      await tester.pumpAndSettle();
      expect(find.byType(MapPage), findsOneWidget);

      unawaited(
        const LoginRoute().push<void>(tester.element(find.byType(MapPage))),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);

      await fillCredentials(tester);
      await tapText(tester, 'Anmelden →');

      expect(find.byType(LoginPage), findsNothing);
      expect(find.byType(MapPage), findsOneWidget);
    });

    testWidgets('falsche Zugangsdaten zeigen den Text der Quelle', (
      tester,
    ) async {
      auth.failure = const AuthInvalidCredentials(code: 'invalid_credentials');
      await pumpLogin(tester);
      await fillCredentials(tester, password: 'falsch');

      await tapText(tester, 'Anmelden →');

      expect(find.text('E-Mail oder Passwort falsch.'), findsOneWidget);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(firstLaunch.hasLaunched(), isFalse);
    });

    testWidgets('ein unbestätigtes Konto bekommt seinen eigenen Text', (
      tester,
    ) async {
      auth.failure = const AuthEmailNotConfirmed(code: 'email_not_confirmed');
      await pumpLogin(tester);
      await fillCredentials(tester);

      await tapText(tester, 'Anmelden →');

      expect(find.text('Bitte zuerst E-Mail bestätigen.'), findsOneWidget);
    });

    testWidgets('ohne Server steht das auch da, ohne technische Angabe', (
      tester,
    ) async {
      // P40, `auth.error.network` (`screen-auth.jsx:166-169`).
      auth.failure = const AuthBackendUnavailable(code: '503');
      await pumpLogin(tester);
      await fillCredentials(tester);

      await tapText(tester, 'Anmelden →');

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
      auth.gate = Completer<void>();
      await pumpLogin(tester);
      await fillCredentials(tester);

      await tester.tap(find.text('Anmelden →'));
      await tester.pump();

      // Beschriftung gewechselt, Knopf gesperrt.
      expect(find.text('Lädt…'), findsOneWidget);
      expect(find.text('Anmelden →'), findsNothing);
      await tester.tap(find.text('Lädt…'));
      await tester.pump();
      expect(auth.signInCount, 1);

      // Der Rest des Bildschirms bleibt bedienbar, es gibt keinen Spinner.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(AuthHeader), findsOneWidget);

      auth.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(MapPage), findsOneWidget);
    });

    testWidgets('Wegnavigieren während der Anmeldung erzeugt keinen Fehler', (
      tester,
    ) async {
      // Der klassische Weg zu "setState after dispose": der Bildschirm ist weg,
      // das `Future` läuft weiter. Ohne die `mounted`-Prüfungen in `LoginPage`
      // und die `ref.mounted`-Prüfungen in `LoginNotifier` scheitert dieser
      // Test mit einem Fehler aus der Zone.
      auth.gate = Completer<void>();
      await pumpLogin(tester);
      await fillCredentials(tester);
      await tester.tap(find.text('Anmelden →'));
      await tester.pump();

      await tapText(tester, 'Konto erstellen');
      expect(find.byType(SignupPage), findsOneWidget);

      auth.gate!.complete();
      await tester.pumpAndSettle();

      // Die Anmeldung hat stattgefunden, die Merkung aber nicht: dafür hätte der
      // Bildschirm noch da sein müssen.
      expect(auth.signInCount, 1);
      expect(firstLaunch.hasLaunched(), isFalse);
      // Stattdessen greift die Weiche. Gemessen und erklärt: der
      // Startbildschirm hat die Anmeldung mit `push` geöffnet, die
      // **matchedLocation** ist deshalb weiter `/splash`, und wer angemeldet ist,
      // hat dort nichts zu suchen (`app.jsx:69`). Der Nutzer landet also auf der
      // Karte statt in der Registrierung. Das ist eine Folge der Weiche, keine
      // Navigation dieses Bildschirms, und es steht hier, damit niemand es für
      // einen Zufall hält.
      expect(find.byType(MapPage), findsOneWidget);
    });

    testWidgets('die beiden Fremdanmeldungen sind abgeschaltet', (
      tester,
    ) async {
      // Parität mit `disabled` und `title` der Quelle. Der Tooltip wandert in
      // die Semantik, weil ein `title` auf einem Touchgerät nie erscheint.
      final handle = tester.ensureSemantics();
      await pumpLogin(tester);

      for (final label in <String>['Mit Apple', 'Mit Google']) {
        final data = tester.getSemantics(find.text(label)).getSemanticsData();
        expect(data.flagsCollection.isEnabled, Tristate.isFalse, reason: label);
        expect(data.tooltip, 'Demnächst verfügbar', reason: label);
      }
      handle.dispose();
    });
  });

  group('Maße', () {
    testWidgets('läuft bei doppelter Systemschrift nicht über', (tester) async {
      // Androids Maximum. Gemessen mit echten Schriften, siehe
      // `test/support/app_fonts.dart`: ohne die wäre das Ergebnis wertlos.
      useTextScale(tester, 2);

      await pumpLogin(tester);

      expect(tester.takeException(), isNull);
    });

    testWidgets('auf einem kurzen Bildschirm bleibt alles erreichbar', (
      tester,
    ) async {
      useReducedMotion(tester);
      tester.view
        ..physicalSize = const Size(320 * 3, 480 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(language: AppLanguage.de));
      await tester.pumpAndSettle();
      await tapText(tester, 'Schon ein Konto? Anmelden');

      // Der Formularblock scrollt, die Fußzeile bleibt stehen. Ohne den
      // Scrollbereich wäre das ein Overflow-Fehler.
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Mit Google'));
      await tester.pumpAndSettle();
      expect(find.text('Noch kein Konto?'), findsOneWidget);
    });
  });
}
