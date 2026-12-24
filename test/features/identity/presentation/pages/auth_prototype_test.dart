import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbol.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/core/widgets/primary_button.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/repositories/city_repository.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/notifiers/username_check_notifier.dart';
import 'package:fact_app/features/identity/presentation/pages/login_page.dart';
import 'package:fact_app/features/identity/presentation/pages/new_password_page.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/identity/presentation/pages/splash_page.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_header.dart';
import 'package:fact_app/features/identity/presentation/widgets/auth_top_glow.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_backdrop.dart';
import 'package:fact_app/features/identity/presentation/widgets/username_field.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../fake_auth_repository.dart';

/// Start, Anmeldung, Registrierung und „Neues Passwort“ gegen den
/// Oktober-Stand des Prototyps (`screen-auth.jsx`), P123.
///
/// Was für alle vier gleich gilt, steht hier einmal: der Grund reicht hinter
/// Status- und Gestenleiste, keine Schrift ist kleiner als 11 Pixel, und bei
/// doppelter Schrift auf 320 Pixeln bricht kein Wort mittendrin.
void main() {
  setUpAll(loadAppFonts);

  late FakeAuthRepository auth;

  setUp(() => auth = FakeAuthRepository());
  tearDown(() => auth.close());

  const double statusBar = 47;
  const double gestureBar = 24;

  final Map<String, Widget> pages = <String, Widget>{
    'Start': SplashPage(
      onAudioGuidePressed: () {},
      onDone: () {},
      onOpenLogin: () {},
      onOpenSignup: () {},
    ),
    'Anmeldung': LoginPage(
      onBackToStart: () {},
      onDone: () {},
      onOpenSignup: () {},
    ),
    'Registrierung': SignupPage(
      onBackToStart: () {},
      onDone: () {},
      onOpenLogin: () {},
    ),
    'Neues Passwort': NewPasswordPage(onDone: () {}),
  };

  Future<void> pump(
    WidgetTester tester,
    String page, {
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(
        top: statusBar * 3,
        bottom: gestureBar * 3,
      );
    tester.platformDispatcher
      ..textScaleFactorTestValue = textScale
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          firstLaunchStoreProvider.overrideWithValue(
            InMemoryFirstLaunchStore(),
          ),
          authRepositoryProvider.overrideWithValue(auth),
          cityRepositoryProvider.overrideWithValue(const _OneCity()),
          allFactsProvider.overrideWith((ref) async => const <Fact>[]),
        ],
        child: MaterialApp(
          theme: theme ?? FactTheme.light(),
          home: pages[page],
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('23: der Grund reicht hinter die Leisten', () {
    testWidgets('Start: bis an alle vier Kanten', (tester) async {
      await pump(tester, 'Start');
      expect(
        tester.getRect(find.byType(SplashBackdrop)),
        const Rect.fromLTRB(0, 0, 390, 844),
      );
    });

    for (final String page in <String>[
      'Anmeldung',
      'Registrierung',
      'Neues Passwort',
    ]) {
      testWidgets('$page: der Lichtkegel beginnt oben, der Kopf bleibt unter '
          'der Statusleiste', (tester) async {
        await pump(tester, page);
        final Rect glow = tester.getRect(find.byType(AuthTopGlow));
        expect(glow.top, 0);
        // Er endet an derselben Stelle des Inhalts wie im Prototyp.
        expect(glow.bottom, statusBar + 220);
        expect(
          tester.getTopLeft(find.byType(AuthHeader)).dy,
          statusBar + LoginPage.topInset,
        );
      });
    }

    testWidgets('Registrierung: ganz unten steht nichts hinter der '
        'Gestenleiste', (tester) async {
      await pump(tester, 'Registrierung', size: const Size(390, 640));
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -3000),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text('Anmelden')).dy,
        lessThanOrEqualTo(640 - gestureBar),
      );
    });
  });

  group('6: keine Schrift unter 11 Pixeln', () {
    for (final String page in pages.keys) {
      testWidgets(page, (tester) async {
        await pump(tester, page, size: const Size(390, 1600));
        if (page == 'Registrierung') {
          await tester.enterText(find.byType(TextField).at(2), 'abc');
          await tester.pump();
        }
        final List<String> small = <String>[];
        for (final RenderParagraph text
            in tester.renderObjectList<RenderParagraph>(
              find.byType(RichText),
            )) {
          text.text.visitChildren((InlineSpan span) {
            final double? size = span.style?.fontSize;
            if (span is TextSpan &&
                // Die Zeichen in den Ballons sind Bilder, keine Schrift.
                RegExp(r'\w').hasMatch(span.text ?? '') &&
                size != null &&
                size < 11) {
              small.add('${span.text} ($size)');
            }
            return true;
          });
        }
        expect(small, isEmpty);
      });
    }
  });

  group('320 Pixel und doppelte Schrift: kein Überlauf, kein Wort bricht '
      'mittendrin', () {
    for (final String page in <String>[
      'Anmeldung',
      'Registrierung',
      'Neues Passwort',
    ]) {
      for (final AppLanguage language in AppLanguage.values) {
        testWidgets('$page (${language.code})', (tester) async {
          await pump(
            tester,
            page,
            language: language,
            size: const Size(320, 3000),
            textScale: 2,
          );
          expect(tester.takeException(), isNull);
          for (final RenderParagraph text
              in tester.renderObjectList<RenderParagraph>(
                find.byType(RichText),
              )) {
            if (text.maxLines == 1) continue;
            expect(
              text.size.width + 0.01,
              greaterThanOrEqualTo(text.getMinIntrinsicWidth(double.infinity)),
              reason: text.text.toPlainText(),
            );
          }
        });
      }
    }
  });

  group('7: keine Fremdanmeldungen, keine Fortschrittsleiste', () {
    for (final String page in <String>['Anmeldung', 'Registrierung']) {
      testWidgets(page, (tester) async {
        await pump(tester, page, size: const Size(390, 1600));
        expect(find.textContaining('Apple'), findsNothing);
        expect(find.textContaining('Google'), findsNothing);
        expect(find.text('ODER'), findsNothing);
        // Unter dem Knopf kommt gleich der Wechsel zur anderen Seite.
        final String link = page == 'Anmeldung'
            ? 'Noch kein Konto?'
            : 'Bereits Mitglied?';
        final double gap =
            tester.getTopLeft(find.text(link)).dy -
            tester.getBottomLeft(find.byType(PrimaryButton)).dy;
        expect(gap, inInclusiveRange(22, 40));
      });
    }

    testWidgets('Registrierung: unter dem Kopf steht gleich die Überschrift', (
      tester,
    ) async {
      await pump(tester, 'Registrierung');
      expect(
        tester.getTopLeft(find.text('KOSTENLOSES KONTO')).dy -
            tester.getBottomLeft(find.byType(AuthHeader)).dy,
        inInclusiveRange(20, 26),
      );
    });
  });

  group('Maße der Bausteine wie im Prototyp', () {
    double sizeOf(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).style!.fontSize!;

    testWidgets('Beschriftungen 11, Eingaben 16, Kästchentext 14', (
      tester,
    ) async {
      await pump(tester, 'Registrierung', size: const Size(390, 1600));
      for (final String label in <String>[
        'KONTO ERSTELLEN',
        'BENUTZERNAME',
        'E-MAIL',
        'PASSWORT',
        'ZEIGEN',
      ]) {
        expect(sizeOf(tester, label), 11, reason: label);
      }
      for (final TextField field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.style!.fontSize, 16);
      }
      expect(sizeOf(tester, 'Ich bin mindestens 16 Jahre alt.'), 14);
      expect(sizeOf(tester, 'Bereits Mitglied?'), 14);
    });

    testWidgets('der Zurück-Knopf ist 44 groß und nimmt 48 an (J46)', (
      tester,
    ) async {
      await pump(tester, 'Anmeldung');
      final Finder button = find.byKey(AuthHeader.backButtonKey);
      expect(tester.getSize(button), const Size.square(44));
      expect(tester.getTopLeft(button), const Offset(20, statusBar + 60));
      // Allein gebaut: der Weg zurück der Seite braucht den Router.
      int backTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: FactTheme.light(),
          home: AuthHeader(onBack: () => backTaps++),
        ),
      );
      await tester.tapAt(tester.getTopLeft(button) - const Offset(1.5, 1.5));
      await tester.pumpAndSettle();
      expect(backTaps, 1);
    });
  });

  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('hell', FactTheme.light()),
    ('dunkel', FactTheme.dark()),
  ]) {
    testWidgets('das Abzeichen am Benutzernamen ist lesbar ($name)', (
      tester,
    ) async {
      await pump(tester, 'Registrierung', theme: theme);
      for (final (String input, AppSymbol symbol) in <(String, AppSymbol)>[
        ('stadtfuchs_m', TextSymbols.check),
        ('a!', TextSymbols.cross),
      ]) {
        await tester.enterText(find.byType(TextField).first, input);
        await tester.pump(UsernameCheckNotifier.checkDelay);
        await tester.pump();
        final Color ink = tester
            .widget<SymbolIcon>(
              find.descendant(
                of: find.byType(UsernameField),
                matching: findSymbol(symbol),
              ),
            )
            .colors
            .main;
        final Color ground =
            (tester
                        .widget<AnimatedContainer>(
                          find.descendant(
                            of: find.byType(UsernameField),
                            matching: find.byType(AnimatedContainer),
                          ),
                        )
                        .decoration!
                    as BoxDecoration)
                .color!;
        expect(
          contrastBetween(ink, ground),
          greaterThanOrEqualTo(4.5),
          reason: symbol.name,
        );
      }
    });
  }
}

class _OneCity implements CityRepository {
  const _OneCity();

  @override
  Future<List<City>> fetchCities() async => <City>[
    City(
      id: CityId('00000000-0000-4000-8000-000000000001'),
      slug: 'muenchen',
      name: 'München',
      names: const <String, String>{'de': 'München', 'en': 'Munich'},
      countryCode: 'DE',
    ),
  ];
}
