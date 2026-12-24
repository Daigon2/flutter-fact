import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:fact_app/app/app.dart';
import 'package:fact_app/app/shell/floating_tab_bar.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/symbol_painter.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/identity/domain/first_launch_store.dart';
import 'package:fact_app/features/identity/presentation/notifiers/first_launch_providers.dart';
import 'package:fact_app/features/identity/presentation/pages/login_page.dart';
import 'package:fact_app/features/identity/presentation/pages/signup_page.dart';
import 'package:fact_app/features/identity/presentation/pages/splash_page.dart';
import 'package:fact_app/features/identity/presentation/widgets/bubble_pin.dart';
import 'package:fact_app/features/identity/presentation/widgets/fact_wordmark.dart';
import 'package:fact_app/features/identity/presentation/widgets/flag_mark.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_ghost_button.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_language_row.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pin_field.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_pressable.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_quote.dart';
import 'package:fact_app/features/identity/presentation/widgets/splash_stats_strip.dart';
import 'package:fact_app/features/settings/application/appearance_providers.dart';
import 'package:fact_app/features/settings/domain/appearance.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../../../support/text_contrast.dart';

/// Der Startbildschirm und die Weiche, die beim Erstlauf dorthin führt.
///
/// Gepumpt wird die ganze `FactApp` und nicht nur `SplashPage`: die drei
/// Ausgänge des Bildschirms sind Navigation, und Navigation ist ohne Router
/// nicht prüfbar.
///
/// "Bewegung reduzieren" ist in den meisten Tests Vorbedingung, nicht
/// Gegenstand: die Pins der Quelle animieren endlos, und `pumpAndSettle` käme
/// sonst nie zurück. Ein eigener Test unten prüft genau diesen Zusammenhang.
void main() {
  // Ohne die echten Schriften messen alle Maßprüfungen unten ein Layout, das es
  // auf keinem Gerät gibt, siehe `test/support/app_fonts.dart`. Der Kommentar
  // in `SplashPage` über die unbrauchbaren Breitenmessungen bezog sich auf
  // genau diesen Zustand.
  setUpAll(loadAppFonts);

  late InMemoryFirstLaunchStore firstLaunch;

  setUp(() {
    firstLaunch = InMemoryFirstLaunchStore();
  });

  /// Der Bildschirm ist mit 390 x 844 gebaut, dem Rahmenmaß der PWA
  /// (`chrome.jsx:135-136`). Die Testfläche von 800 x 600 ist dafür zu flach,
  /// die unteren Knöpfe lägen außerhalb des Sichtfensters.
  void useDeviceSurface(WidgetTester tester) {
    tester.view
      ..physicalSize = const Size(390 * 3, 844 * 3)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  /// Zwölf veröffentlichte Fakten in zwei Städten: der Streifen zeigt
  /// `10+` und `2` (P34, Zahlen aus den Daten).
  final List<Fact> twelveFactsInTwoCities = <Fact>[
    for (var i = 0; i < 12; i++)
      Fact(
        id: FactId(i + 1),
        content: const FactText(title: 'T'),
        city: FactCity(i.isEven ? 'München' : 'Regensburg'),
        coordinates: const FactCoordinates(latitude: 48.1, longitude: 11.5),
        isApproved: true,
      ),
  ];

  Widget app({
    required AppLanguage language,
    Future<List<Fact>> Function()? facts,
    ThemeChoice theme = ThemeChoice.light,
  }) {
    return ProviderScope(
      overrides: [
        themeChoiceStoreProvider.overrideWithValue(
          InMemoryThemeChoiceStore(choice: theme),
        ),
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        firstLaunchStoreProvider.overrideWithValue(firstLaunch),
        allFactsProvider.overrideWith(
          (ref) => facts == null
              ? Future<List<Fact>>.value(twelveFactsInTwoCities)
              : facts(),
        ),
      ],
      child: const FactApp(),
    );
  }

  /// Schaltet die Systemeinstellung "Bewegung reduzieren" ein.
  ///
  /// Über den `PlatformDispatcher` und **nicht** über eine `MediaQuery` um
  /// `FactApp`. Das ist keine Geschmacksfrage: `pumpWidget` steckt das Widget in
  /// ein `View`, und erst dieses `View` legt `MediaQuery.fromView` an
  /// (`app.dart:369`: "WidgetsApp never introduces its own MediaQuery; the View
  /// widget takes care of that"). Eine eigene `MediaQuery` **darunter** verdeckt
  /// sie vollständig, und weil `MediaQueryData(disableAnimations: true)` alle
  /// übrigen Felder auf ihren Vorgaben lässt, wären `size` und `padding` dann
  /// null. Gemessen: mit Wrapper meldet `MediaQuery.paddingOf` 0 statt der
  /// gesetzten 47. Der Safe-Area-Test unten wäre damit stillschweigend
  /// wirkungslos gewesen.
  void useReducedMotion(WidgetTester tester) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }

  /// Stellt die Systemschriftgröße ein, wie der Nutzer es täte.
  ///
  /// Über den `PlatformDispatcher`, aus demselben Grund wie
  /// [useReducedMotion].
  void useTextScale(WidgetTester tester, double scale) {
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<void> pumpSplash(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    Future<List<Fact>> Function()? facts,
    ThemeChoice theme = ThemeChoice.light,
  }) async {
    useDeviceSurface(tester);
    useReducedMotion(tester);
    await tester.pumpWidget(
      app(language: language, facts: facts, theme: theme),
    );
    await tester.pumpAndSettle();
  }

  /// „Schon ein Konto? Anmelden“ ist eine Textzeile aus zwei
  /// Teilen; getippt wird die ganze Zeile, wie der `<button>` der Quelle.
  Future<void> tapLogin(WidgetTester tester) async {
    final finder = find.byType(SplashLoginLink);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, String label) async {
    final finder = find.text(label);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('P67: jede Schrift ist auf ihrem Grund lesbar', () {
    for (final ThemeChoice theme in ThemeChoice.values) {
      for (final AppLanguage language in <AppLanguage>[
        AppLanguage.de,
        AppLanguage.en,
      ]) {
        testWidgets('${theme.name}, ${language.code}', (tester) async {
          await pumpSplash(tester, language: language, theme: theme);
          // Hoch genug für alles ohne Scrollen: Text unter dem Rand des
          // Scrollbereichs prüft die Kontrastprüfung nicht (P66).
          tester.view.physicalSize = const Size(390 * 3, 1200 * 3);
          await tester.pumpAndSettle();
          expect(find.byType(SplashPage), findsOneWidget);
          final Evaluation r = await specifiedTextContrastGuideline.evaluate(
            tester,
          );
          expect(r.passed, isTrue, reason: r.reason);
        });
      }
    }
  });

  group('Die Weiche beim Erstlauf', () {
    testWidgets('offener Erstlauf führt auf den Startbildschirm', (
      tester,
    ) async {
      await pumpSplash(tester);

      expect(find.byType(SplashPage), findsOneWidget);
      // Der Startbildschirm liegt außerhalb der Shell, also ohne Tab-Leiste.
      expect(find.byType(FloatingTabBar), findsNothing);
    });

    testWidgets('erledigter Erstlauf führt direkt auf die Karte', (
      tester,
    ) async {
      firstLaunch = InMemoryFirstLaunchStore(hasLaunched: true);

      await pumpSplash(tester);

      expect(find.byType(MapPage), findsOneWidget);
      expect(find.byType(SplashPage), findsNothing);
    });
  });

  group('Die Weiche reagiert auf Zustandsänderungen', () {
    testWidgets('eine Merkung von außen führt weg vom Startbildschirm', (
      tester,
    ) async {
      // Prüft die Verdrahtung in `app_router.dart`: das `ref.listen` stößt
      // `router.refresh()` an, und erst dadurch wertet go_router die Weiche neu
      // aus. Ohne diese Zeile bliebe der Bildschirm stehen, bis der Nutzer von
      // sich aus navigiert.
      await pumpSplash(tester);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SplashPage)),
      );

      await container.read(firstLaunchProvider.notifier).markLaunched();
      await tester.pumpAndSettle();

      expect(find.byType(MapPage), findsOneWidget);
      expect(find.byType(SplashPage), findsNothing);
    });
  });

  group('Texte', () {
    testWidgets('zeigt die Texte aus den Sprachdateien auf Deutsch', (
      tester,
    ) async {
      await pumpSplash(tester);

      // Die Kennzahlen-Beschriftungen und der Untertitel erscheinen
      // großgeschrieben: `text-transform: uppercase` steht am Element, nicht in
      // der Übersetzung.
      for (final text in <String>[
        'STADTFÜHRER',
        'Geschichten über die Orte um dich herum. Geh hin und sammle sie.',
        '„Man sieht nur, was man weiß.“',
        'frei nach Goethe',
        'FAKTEN',
        'STÄDTE',
        'Audio-Guide',
        'Jetzt registrieren $symbolPlace',
        'Ohne Konto erkunden',
        ('Dein Fortschritt bleibt auf diesem Gerät gespeichert. Mit einem '
            'Konto kannst du ihn später sichern.'),
        'Schon ein Konto? Anmelden',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('ein Sprachwechsel auf Englisch tauscht sie aus', (
      tester,
    ) async {
      await pumpSplash(tester);

      await tapButton(tester, 'English');

      for (final text in <String>[
        'CITY GUIDE',
        'Stories about the places around you. Walk over and collect them.',
        '“We only see what we know.”',
        'adapted from Goethe',
        'STORIES',
        'CITIES',
        'Audio guide',
        'Create account $symbolPlace',
        'Explore without an account',
        ('Your progress is saved on this device. You can back it up with an '
            'account later.'),
        'Already have an account? Sign in',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Ohne Konto erkunden'), findsNothing);
      // Kein deutscher Rest auf Englisch, auch nicht im Zitat (P34b).
      expect(find.textContaining('Man sieht nur'), findsNothing);
      expect(find.textContaining('Stadtführer'), findsNothing);
    });

    testWidgets('die Sprachkarten bleiben in ihrer eigenen Sprache', (
      tester,
    ) async {
      // `window.t('splash.langContinue', code)`: jede Karte liest den Untertitel
      // in ihrer eigenen Sprache. Ein Sprachwechsel ändert die vier Texte nicht.
      await pumpSplash(tester, language: AppLanguage.en);

      for (final text in <String>[
        'Deutsch',
        'App auf Deutsch',
        'English',
        'App in English',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });
  });

  group('Zahlen aus den Daten (P34)', () {
    testWidgets('zeigt die Zahlen der geladenen Fakten, nicht 950+ und 4', (
      tester,
    ) async {
      await pumpSplash(tester);
      expect(find.text('10+'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('950+'), findsNothing);
    });

    testWidgets(
      'solange die Fakten laden, fehlt der Streifen, danach steht er',
      (tester) async {
        final pending = Completer<List<Fact>>();
        await pumpSplash(tester, facts: () => pending.future);

        expect(find.text('FAKTEN'), findsNothing);
        // Der Bildschirm ist trotzdem vollständig bedienbar.
        expect(find.text('Ohne Konto erkunden'), findsOneWidget);

        pending.complete(twelveFactsInTwoCities);
        await tester.pumpAndSettle();
        expect(find.text('10+'), findsOneWidget);
        expect(find.text('FAKTEN'), findsOneWidget);
      },
    );

    testWidgets('ohne veröffentlichte Fakten kein Streifen und keine Null', (
      tester,
    ) async {
      await pumpSplash(
        tester,
        facts: () => Future<List<Fact>>.value(const <Fact>[]),
      );
      expect(find.text('FAKTEN'), findsNothing);
      expect(find.text('0'), findsNothing);
    });

    testWidgets('auf Englisch mit denselben Zahlen', (tester) async {
      await pumpSplash(tester, language: AppLanguage.en);
      expect(find.text('10+'), findsOneWidget);
      expect(find.text('STORIES'), findsOneWidget);
      expect(find.text('CITIES'), findsOneWidget);
    });
  });

  group('Aufbau wie im Oktober (P34b)', () {
    /// Oberkante eines Elements, für den Vergleich der Reihenfolge.
    double topOf(WidgetTester tester, Finder finder) =>
        tester.getTopLeft(finder).dy;

    Future<void> pumpAt(
      WidgetTester tester,
      Size size, {
      AppLanguage language = AppLanguage.de,
      double scale = 1,
    }) async {
      tester.view
        ..physicalSize = size * 3
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      useReducedMotion(tester);
      useTextScale(tester, scale);
      await tester.pumpWidget(app(language: language));
      await tester.pumpAndSettle();
    }

    testWidgets('von oben: Wortmarke, Satz, Zitat, Zahlen, Sprachen, '
        'Konto, Gast mit Hinweis, Anmelden', (tester) async {
      await pumpSplash(tester);

      final order = <Finder>[
        find.byType(FactWordmark),
        find.textContaining('Geschichten über die Orte'),
        find.byType(SplashQuote),
        find.byType(SplashStatsStrip),
        find.byType(SplashLanguageRow),
        findTextWithSymbolAfter('Jetzt registrieren'),
        find.byType(SplashGhostButton),
        find.textContaining('Dein Fortschritt bleibt'),
        find.byType(SplashLoginLink),
      ];
      for (var i = 1; i < order.length; i++) {
        expect(
          topOf(tester, order[i]),
          greaterThan(topOf(tester, order[i - 1])),
          reason: '${order[i]} nach ${order[i - 1]}',
        );
      }
      // Der Gast-Weg ist ein Knopf, die Anmeldung keiner mehr: es gibt genau
      // einen durchscheinenden Knopf, und das ist „Ohne Konto erkunden“.
      expect(
        find.descendant(
          of: find.byType(SplashGhostButton),
          matching: find.text('Ohne Konto erkunden'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('die Ballons hängen an der Wortmarke und scrollen mit ihr', (
      tester,
    ) async {
      // Der Grund der Quelle für den Umbau (`screen-auth.jsx:381-383`): fest
      // stehende Ballons schoben sich beim Scrollen in den Schriftzug.
      await pumpAt(tester, const Size(320, 480), scale: 2);

      double gap() =>
          topOf(tester, find.byType(FactWordmark)) -
          topOf(tester, find.byType(BubblePin).first);
      final before = gap();
      final wordmarkBefore = topOf(tester, find.byType(FactWordmark));

      await tester.drag(find.byType(FactWordmark), const Offset(0, -150));
      await tester.pumpAndSettle();

      expect(
        topOf(tester, find.byType(FactWordmark)),
        lessThan(wordmarkBefore),
        reason: 'der Bildschirm hat gescrollt',
      );
      expect(gap(), closeTo(before, 0.01));
      expect(before, closeTo(-splashPins.first.top, 0.01));
    });

    testWidgets('die Ballons sind weder antippbar noch ansagbar', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSplash(tester);

      expect(
        find.ancestor(
          of: find.byType(BubblePin).first,
          matching: find.byType(IgnorePointer),
        ),
        findsWidgets,
      );
      expect(
        find.ancestor(
          of: find.byType(BubblePin).first,
          matching: find.byType(ExcludeSemantics),
        ),
        findsWidgets,
      );
      // Ein Tipp auf einen Ballon trifft nichts, was ihn auswertet: das
      // Pin-Feld steht nicht im Trefferpfad.
      final hits = tester.hitTestOnBinding(
        tester.getCenter(find.byType(BubblePin).at(1)),
      );
      final pinField = tester.renderObject(find.byType(SplashPinField));
      expect(
        hits.path.where((entry) => identical(entry.target, pinField)),
        isEmpty,
      );

      handle.dispose();
    });

    testWidgets(
      '„Schon ein Konto? Anmelden“ ist ein Knopf mit dem ganzen Satz',
      (tester) async {
        final handle = tester.ensureSemantics();
        await pumpSplash(tester);

        final node = tester.getSemantics(find.byType(SplashLoginLink));
        expect(node.label, 'Schon ein Konto? Anmelden');
        expect(node.flagsCollection.isButton, isTrue);
        expect(
          tester.getSize(find.byType(SplashLoginLink)).height,
          greaterThanOrEqualTo(SplashLoginLink.minHeight),
        );
        expect(
          tester.getSize(find.byType(SplashGhostButton)).height,
          greaterThanOrEqualTo(SplashGhostButton.minHeight),
        );

        handle.dispose();
      },
    );

    test('die Abstände folgen der Fensterhöhe wie die Media Queries', () {
      expect(SplashLayout.forHeight(844), same(SplashLayout.regular));
      expect(SplashLayout.forHeight(761), same(SplashLayout.regular));
      // `max-height: 760px` schließt 760 ein.
      expect(SplashLayout.forHeight(760), same(SplashLayout.compact));
      expect(SplashLayout.forHeight(691), same(SplashLayout.compact));
      expect(SplashLayout.forHeight(690), same(SplashLayout.short));
      expect(SplashLayout.regular.showsQuote, isTrue);
      expect(SplashLayout.compact.showsQuote, isTrue);
      expect(SplashLayout.short.showsQuote, isFalse);
    });

    testWidgets('auf 360 x 700 enger, mit Zitat', (tester) async {
      await pumpAt(tester, const Size(360, 700));

      const layout = SplashLayout.compact;
      expect(
        topOf(tester, find.byType(FactWordmark)),
        layout.contentPadding.top + layout.markTop,
      );
      expect(find.byType(SplashQuote), findsOneWidget);
    });

    testWidgets('auf 360 x 640 ohne Zitat, alles andere bleibt', (
      tester,
    ) async {
      await pumpAt(tester, const Size(360, 640));

      expect(find.byType(SplashQuote), findsNothing);
      expect(find.textContaining('Geschichten über die Orte'), findsOneWidget);
      expect(find.textContaining('Dein Fortschritt bleibt'), findsOneWidget);
      expect(find.byType(SplashLoginLink), findsOneWidget);
    });

    for (final language in AppLanguage.values) {
      testWidgets('320 Pixel bei doppelter Schrift auf ${language.code}: kein '
          'Überlauf, alle Wege erreichbar', (tester) async {
        // Ein Overflow liefe als `FlutterError` auf, `testWidgets` lässt
        // keinen durch. Darüber hinaus muss jeder Ausgang per Scrollen
        // erreichbar und antippbar sein.
        await pumpAt(
          tester,
          const Size(320, 568),
          language: language,
          scale: 2,
        );

        for (final finder in <Finder>[
          find.byType(SplashGhostButton),
          find.byType(SplashLoginLink),
        ]) {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          final rect = tester.getRect(finder);
          expect(rect.left, greaterThanOrEqualTo(0));
          expect(rect.right, lessThanOrEqualTo(320));
          expect(rect.bottom, lessThanOrEqualTo(568));
        }
      });
    }
  });

  group('Die drei Ausgänge', () {
    testWidgets('"Ohne Konto erkunden" merkt den Start und öffnet die Karte', (
      tester,
    ) async {
      await pumpSplash(tester);
      expect(firstLaunch.hasLaunched(), isFalse);

      await tapButton(tester, 'Ohne Konto erkunden');

      expect(firstLaunch.hasLaunched(), isTrue);
      expect(find.byType(MapPage), findsOneWidget);
      expect(find.byType(SplashPage), findsNothing);
      // Ab hier ist die Tab-Leiste wieder da: die Karte liegt in der Shell.
      expect(find.byType(FloatingTabBar), findsOneWidget);
    });

    testWidgets('"Jetzt registrieren" öffnet die Registrierung und der '
        'Zurück-Weg führt zurück', (tester) async {
      await pumpSplash(tester);

      await tapButton(tester, 'Jetzt registrieren $symbolPlace');

      // Beide Richtungen: das erwartete Ziel ist da, das verwechselbare nicht.
      // Ohne die zweite Zeile bleibt ein vertauschtes Ziel unentdeckt, weil
      // beide Seiten den Startbildschirm gleichermaßen verdecken.
      expect(find.byType(SignupPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
      // `push` und nicht `go`: der Startbildschirm bleibt im Stapel darunter.
      // Und die Merkung darf hier noch **nicht** stehen, anders als in der PWA.
      expect(firstLaunch.hasLaunched(), isFalse);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(SignupPage), findsNothing);
    });

    testWidgets('"Anmelden" öffnet die Anmeldung und der Zurück-Weg führt '
        'zurück', (tester) async {
      await pumpSplash(tester);

      await tapLogin(tester);

      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(SignupPage), findsNothing);
      expect(find.byType(SplashPage), findsNothing);
      expect(firstLaunch.hasLaunched(), isFalse);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);
    });
  });

  group('Barrierefreiheit', () {
    testWidgets('die aktive Sprachkarte ist als ausgewählt ansagbar', (
      tester,
    ) async {
      // Bewusst über die Quelle hinaus, siehe `SplashPressable.selected`. Ohne
      // das ist für einen Screenreader nicht feststellbar, welche Sprache
      // aktiv ist: die Auswahl steckt sonst nur in Farbe und Rahmen.
      // Freigabe am Ende des Rumpfes und nicht per `addTearDown`:
      // `flutter_test` prüft offene Handles noch **vor** den Teardowns.
      final handle = tester.ensureSemantics();
      await pumpSplash(tester);

      SemanticsNode cardOf(String label) => tester.getSemantics(
        find.ancestor(
          of: find.text(label),
          matching: find.byType(SplashPressable),
        ),
      );

      // `flagsCollection` statt des seit 3.32 veralteten `hasFlag`. Der
      // Auswahlzustand ist dreiwertig: `none` heißt "kein Auswahlzustand", und
      // genau das melden Knöpfe ohne `selected`.
      expect(cardOf('Deutsch').flagsCollection.isSelected, Tristate.isTrue);
      expect(cardOf('English').flagsCollection.isSelected, Tristate.isFalse);

      await tapButton(tester, 'English');

      expect(cardOf('English').flagsCollection.isSelected, Tristate.isTrue);
      expect(cardOf('Deutsch').flagsCollection.isSelected, Tristate.isFalse);

      handle.dispose();
    });

    testWidgets('der Kopfhörer-Knopf hat das aria-label der Quelle', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpSplash(tester);

      // `aria-label={window.t('audio.splash.button')}` und derselbe Text als
      // Beschriftung. Das Label ersetzt den Inhalt, statt ihn zu ergänzen,
      // deshalb wird "Audio-Guide" genau einmal angesagt.
      expect(find.bySemanticsLabel('Audio-Guide'), findsOneWidget);

      handle.dispose();
    });
  });

  group('Maße der Inhaltsspalte', () {
    testWidgets('die Wortmarke sitzt 56 plus 64 Pixel unter der Safe Area', (
      tester,
    ) async {
      // `.splash-content { padding-top: 56px }` und `.splash-mark
      // { margin-top: 64px }` (`styles.css:195-196`), geometrisch statt als
      // Zahlenvergleich festgenagelt.
      await pumpSplash(tester);

      const layout = SplashLayout.regular;
      expect(
        tester.getTopLeft(find.byType(FactWordmark)).dy,
        layout.contentPadding.top + layout.markTop,
      );
      expect(layout.contentPadding.top, 56);
      expect(layout.markTop, 64);
    });

    testWidgets('der Inhalt hält seitlich 22 Pixel Abstand', (tester) async {
      await pumpSplash(tester);

      expect(
        tester.getTopLeft(find.byType(SplashGhostButton)).dx,
        SplashLayout.regular.contentPadding.left,
      );
      expect(SplashLayout.regular.contentPadding.left, 22);
      expect(SplashLayout.regular.contentPadding.bottom, 28);
    });
  });

  group('Safe Area', () {
    testWidgets('das Geräte-Inset verschiebt Inhalt und Pins gemeinsam', (
      tester,
    ) async {
      // Die Zusicherung zum Inset. In der Quelle ist das Inset ein `padding`
      // des `body` (`index.html:101-107`), es verschiebt also den ganzen
      // Bildschirm. Eine `SafeArea` nur um die Inhaltsspalte setzt die
      // Wortmarke richtig und die Pins 47 dp zu hoch. Ohne diesen Test fällt
      // das durch kein Gate, weil die Testumgebung standardmäßig gar kein
      // Inset hat.
      const inset = 47.0;
      useDeviceSurface(tester);
      tester.view.padding = const FakeViewPadding(top: inset * 3);
      useReducedMotion(tester);

      await tester.pumpWidget(app(language: AppLanguage.de));
      await tester.pumpAndSettle();

      const layout = SplashLayout.regular;
      final markTop = inset + layout.contentPadding.top + layout.markTop;
      expect(
        tester.getTopLeft(find.byType(FactWordmark)).dy,
        markTop,
        reason: 'Wortmarke: 47 + 56 + 64',
      );
      expect(
        tester.getTopLeft(find.byType(BubblePin).first).dy,
        markTop + splashPins.first.top,
        reason: 'Pin 1: 52 über der Wortmarke',
      );
    });
  });

  group('Überlauf', () {
    testWidgets('ein flacher Bildschirm scrollt statt überzulaufen', (
      tester,
    ) async {
      // Die bewusste Abweichung von der Quelle, siehe `SplashPage`. Ein
      // Overflow würde hier als Fehler auflaufen, `testWidgets` lässt keinen
      // `FlutterError` durch.
      //
      // Die Breite bleibt bei den 390 der Quelle. Schmaler geht dieser
      // Bildschirm auch in der PWA nicht auf: dort verhindert `min-width: auto`
      // das Schrumpfen der Sprachkarten und `#root { overflow: hidden }`
      // schneidet den Rest ab. Siehe Bericht.
      tester.view
        ..physicalSize = const Size(390, 520)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      useReducedMotion(tester);

      await tester.pumpWidget(app(language: AppLanguage.de));
      await tester.pumpAndSettle();

      final scrollable = find.descendant(
        of: find.byType(SplashPage),
        matching: find.byType(Scrollable),
      );
      expect(scrollable, findsOneWidget);
      expect(
        tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        greaterThan(0),
      );
    });

    testWidgets('auf einem hohen Bildschirm bleibt der Abstandhalter wirksam', (
      tester,
    ) async {
      await pumpSplash(tester);

      // Der letzte Knopf sitzt unten, nicht direkt unter den Kennzahlen: der
      // `flex: 1`-Abstandhalter der Quelle wirkt.
      expect(
        tester.getRect(find.text('Ohne Konto erkunden')).bottom,
        greaterThan(844 * 0.7),
      );
    });
  });

  group('Bewegung reduzieren', () {
    testWidgets('bei reduzierter Bewegung läuft keine Animation weiter', (
      tester,
    ) async {
      useDeviceSurface(tester);
      useReducedMotion(tester);

      await tester.pumpWidget(app(language: AppLanguage.de));
      // Käme der Bildschirm nicht zur Ruhe, liefe dieser Aufruf in eine
      // Zeitüberschreitung.
      await tester.pumpAndSettle();

      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(find.byType(SplashPage), findsOneWidget);
    });

    testWidgets('ohne die Einstellung animieren die Pins endlos', (
      tester,
    ) async {
      // Die Gegenprobe. Ohne sie könnte der Test darüber auch dann grün sein,
      // wenn es gar keine Animation gibt.
      // Bewusst ohne `useReducedMotion`, das ist der Gegenstand des Tests.
      useDeviceSurface(tester);

      await tester.pumpWidget(app(language: AppLanguage.de));
      await tester.pump(const Duration(seconds: 5));

      expect(tester.binding.hasScheduledFrame, isTrue);
    });
  });
  group('Große Systemschrift', () {
    testWidgets('die Wortmarke bleibt bei doppelter Schrift gleich groß', (
      tester,
    ) async {
      // Die Entscheidung aus `FactWordmark`: das Logo folgt der
      // Textgrößen-Einstellung nicht. Ohne diese Zusicherung lief die Zeile bei
      // Skalierung 2.0 auf 390 Pixeln um 65 Pixel nach rechts über, und zwar
      // erst mit echten Schriften sichtbar.
      await pumpSplash(tester);
      final normal = tester.getSize(find.byType(FactWordmark));

      useTextScale(tester, 2.0);
      await tester.pumpAndSettle();

      expect(tester.getSize(find.byType(FactWordmark)), normal);
    });

    testWidgets('alles andere auf dem Bildschirm skaliert weiter', (
      tester,
    ) async {
      // Die Gegenprobe. Ohne sie wäre der Test darüber auch dann grün, wenn der
      // ganze Bildschirm die Systemschriftgröße ignoriert, und das wäre eine
      // echte Barrierefreiheits-Lücke statt einer begründeten Ausnahme.
      await pumpSplash(tester);
      final finder = find.text('Ohne Konto erkunden');
      final normal = tester.getSize(finder).height;

      useTextScale(tester, 2.0);
      await tester.pumpAndSettle();

      expect(tester.getSize(finder).height, greaterThan(normal));
    });

    testWidgets('die Zeichen in den Ballons wachsen nicht mit (P123)', (
      tester,
    ) async {
      // Sie sind ein Bild in einem Ballon fester Größe. Bis P123 wuchsen sie
      // mit der Schrift und wurden vom Rand des Ballons abgeschnitten.
      await pumpSplash(tester);
      Finder glyph() => find.descendant(
        of: find.byType(BubblePin).first,
        matching: find.byType(SymbolIcon),
      );
      final Size normal = tester.getSize(glyph());

      useTextScale(tester, 2);
      await tester.pumpAndSettle();

      expect(tester.getSize(glyph()), normal);
    });

    testWidgets('der Bildschirm läuft bei 1.0 und 2.0 nirgends über', (
      tester,
    ) async {
      // Androids Systemmaximum ist 2.0. Geprüft auf dem Rahmenmaß der Quelle,
      // auf dem Maß des Emulators, auf dem verbreitetsten kleinen
      // Android-Format und auf einem, das für diese Zeile zu schmal ist. Ein
      // Overflow würde hier als `FlutterError` auflaufen; `testWidgets` lässt
      // keinen durch.
      for (final size in <Size>[
        const Size(411, 914),
        const Size(390, 844),
        const Size(360, 640),
        const Size(320, 568),
      ]) {
        for (final scale in <double>[1.0, 2.0]) {
          tester.view
            ..physicalSize = size * 3
            ..devicePixelRatio = 3;
          useReducedMotion(tester);
          useTextScale(tester, scale);
          addTearDown(tester.view.reset);

          await tester.pumpWidget(app(language: AppLanguage.de));
          await tester.pumpAndSettle();

          expect(
            find.byType(SplashPage),
            findsOneWidget,
            reason: '$size @$scale',
          );
        }
      }
    });
  });

  group('Die Breiten der Sprachzeile', () {
    /// Wie viele Zeilen [text] auf dem Bildschirm tatsächlich belegt.
    ///
    /// **Warum das nötig ist:** ein Zeilenumbruch ist **kein** Overflow.
    /// Flutter meldet ihn nicht, es bricht einfach um. Die Prüfungen dieser
    /// Zeile achteten bis hierher nur auf Overflow, und deshalb ist der
    /// zweizeilige Kartentitel "Deutsc / h" erst am Emulator aufgefallen,
    /// obwohl es Tests für die Zeile gab.
    ///
    /// Gezählt werden die unterschiedlichen Oberkanten der Auswahlrechtecke des
    /// ganzen Textes. Eine Zeile, eine Oberkante.
    int renderedLines(WidgetTester tester, String text) {
      final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
      return paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: text.length),
          )
          .map((box) => box.top)
          .toSet()
          .length;
    }

    /// Der Startbildschirm auf einem Gerät von [width] logischen Pixeln.
    Future<void> pumpWidth(WidgetTester tester, double width) async {
      tester.view
        ..physicalSize = Size(width * 3, 900 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      useReducedMotion(tester);
      await tester.pumpWidget(app(language: AppLanguage.de));
      await tester.pumpAndSettle();
    }

    // Ohne [text] der Knopf mit dem Kopfhörer.
    Finder content(String? text) =>
        text == null ? findSymbol(AppSymbols.headphones) : find.text(text);

    RenderBox fieldOf(WidgetTester tester, String? text) {
      return tester.renderObject<RenderBox>(
        find.ancestor(
          of: content(text),
          matching: find.byType(SplashPressable),
        ),
      );
    }

    Rect rectOf(WidgetTester tester, String? text) => tester.getRect(
      find.ancestor(of: content(text), matching: find.byType(SplashPressable)),
    );

    testWidgets('die Kartentitel stehen einzeilig', (tester) async {
      // Der Defekt aus dem ersten Gerätelauf. 411 ist das Maß des Emulators
      // (Pixel 8: 1080 Pixel bei Dichte 420), 390 das Rahmenmaß der Quelle
      // (`chrome.jsx:135`), 600 ein Format, auf dem reichlich Platz ist.
      for (final width in <double>[600, 411, 390]) {
        await pumpWidth(tester, width);

        expect(renderedLines(tester, 'Deutsch'), 1, reason: 'bei $width');
        expect(renderedLines(tester, 'English'), 1, reason: 'bei $width');
      }
    });

    testWidgets('der Zeilenzähler erkennt einen Umbruch', (tester) async {
      // Die Gegenprobe zum Test darüber: ohne sie wäre er auch dann grün, wenn
      // [renderedLines] immer 1 liefert. Der Satz unter der Wortmarke steht auf
      // 390 Pixeln in zwei Zeilen.
      await pumpWidth(tester, 390);

      expect(
        renderedLines(
          tester,
          'Geschichten über die Orte um dich herum. Geh hin und sammle sie.',
        ),
        greaterThan(1),
      );
    });

    testWidgets('die Karten bekommen ihre min-content-Breite, der Knopf den '
        'Rest', (tester) async {
      // Die Regel aus der Quelle: `flex: 1` heißt `flex-basis: 0%`, und ein
      // Flex-Kind mit dieser Basis schrumpft nicht unter seine automatische
      // Mindestbreite. Der Knopf ohne Breitenangabe gibt nach.
      //
      // Gemessen wird bei 390, dem Rahmenmaß der Quelle, und nicht mehr bei
      // 411: seit E-38 (Materials Laufweite raus) reicht die Zeile auf dem
      // Emulator aus, der Knopf muss dort nicht mehr zurücktreten, und die
      // Regel wäre bei 411 nicht mehr beobachtbar. Neu gemessen statt
      // aufgeweicht: bei 390 sind es 346 Pixel Zeile, 125,35 Mindestbreite je
      // Karte und 96,92 Wunschbreite des Knopfes, der auf 78 gedrückt wird.
      // Der Zustand bei 411 steht im Test darunter.
      await pumpWidth(tester, 390);

      final german = fieldOf(tester, 'Deutsch');
      final english = fieldOf(tester, 'English');
      final audio = fieldOf(tester, null);

      expect(
        german.size.width,
        greaterThanOrEqualTo(german.getMinIntrinsicWidth(double.infinity)),
      );
      expect(english.size.width, german.size.width, reason: 'beide gleich');
      expect(
        audio.size.width,
        lessThan(audio.getMaxIntrinsicWidth(double.infinity)),
        reason: 'der Knopf tritt zurück, statt die Karten zu drängen',
      );
      expect(renderedLines(tester, 'Audio-Guide'), 2, reason: 'er bricht um');
    });

    testWidgets('auf dem Emulatormaß passt die Zeile seit E-38 vollständig', (
      tester,
    ) async {
      // 411 ist das Maß des Emulators (Pixel 8: 1080 Pixel bei Dichte 420) und
      // die Breite, bei der die Zeile im ersten Gerätelauf brach. Materials
      // Laufweite hat jede Beschriftung um 0,25 Pixel je Zeichen verbreitert,
      // beim Knopf also um 2,75 auf 99,67. Ohne sie will er 96,92 und bekommt
      // sie: die Zeile geht auf, und "Audio-Guide" steht einzeilig.
      //
      // Diese Zusicherung ist die Gegenprobe zu E-38. Käme Materials Laufweite
      // zurück, stünde hier wieder 95 statt 96,92 und zwei Zeilen statt einer.
      await pumpWidth(tester, 411);

      final german = fieldOf(tester, 'Deutsch');
      final audio = fieldOf(tester, null);

      expect(
        audio.size.width,
        audio.getMaxIntrinsicWidth(double.infinity),
        reason: 'der Knopf bekommt seine Wunschbreite',
      );
      expect(
        german.size.width,
        greaterThan(german.getMinIntrinsicWidth(double.infinity)),
        reason: 'und die Karten trotzdem mehr als ihr Minimum',
      );
      expect(renderedLines(tester, 'Audio-Guide'), 1);
    });

    testWidgets('alle drei Felder sind gleich hoch', (tester) async {
      // `align-items: stretch`, die Vorgabe eines Flex-Containers: die Rahmen
      // der drei Felder stehen auf einer Linie, obwohl die Karten mehr Inhalt
      // haben als der Knopf. Ohne diese Zusicherung überlebte eine Fassung des
      // Layouts, die jedes Feld nur so hoch macht wie sein Inhalt.
      await pumpWidth(tester, 411);

      final german = fieldOf(tester, 'Deutsch');
      final english = fieldOf(tester, 'English');
      final audio = fieldOf(tester, null);

      expect(german.size.height, audio.size.height);
      expect(english.size.height, audio.size.height);
      // Die Gegenprobe: von sich aus wäre der Knopf flacher (seit P123, die
      // Untertitel der Karten sind größer). Ohne sie wäre der Test auch dann
      // grün, wenn alle drei denselben Inhalt hätten.
      expect(
        audio.getMaxIntrinsicHeight(audio.size.width),
        lessThan(german.getMaxIntrinsicHeight(german.size.width)),
      );
    });

    testWidgets('wo Platz ist, bemisst sich der Knopf an seinem Inhalt', (
      tester,
    ) async {
      // Die Quelle gibt ihm keine Breite. Ohne diesen Test wäre auch eine
      // Lösung grün, die ihn dauerhaft klein hält und den Karten Platz
      // schenkt, den sie nicht brauchen.
      await pumpWidth(tester, 600);

      final audio = fieldOf(tester, null);

      expect(audio.size.width, audio.getMaxIntrinsicWidth(double.infinity));
      expect(renderedLines(tester, 'Audio-Guide'), 1);
    });

    testWidgets('bei 360 Pixeln passt die Zeile wieder in ihre Breite', (
      tester,
    ) async {
      // E-36: unterhalb einer Breitenschwelle wird die Flagge kleiner. Mit
      // voller Flagge passen die drei Felder auf 360 logischen Pixeln in
      // **keiner** Aufteilung nebeneinander: zwei Karten mit ihrer
      // Mindestbreite von je 125,348, der Knopf mit seiner Untergrenze 63,961
      // und zweimal 8 Pixel Abstand (`gap: 8`, `screen-auth.jsx:331`) sind
      // 330,657 gegen 316 verfügbare Pixel. Die Karten schrumpften unter ihre
      // Mindestbreite, und beide Titel brächen um.
      //
      // **Geprüft wird die Ursache und nicht die Folge.** "Es läuft nichts
      // über" wäre wertlos, ein Umbruch ist kein Überlauf; hier steht, dass die
      // gebrauchte Breite wieder in die Zeile passt, und um wie viel. Wer eine
      // Maßangabe der Quelle oder die Flaggenregel ändert, sieht es an dieser
      // Zahl und nicht erst am Gerät.
      await pumpWidth(tester, 360);

      final row = tester.getSize(find.byType(SplashLanguageRow)).width;
      final card = fieldOf(tester, 'Deutsch');
      final audio = fieldOf(tester, null);
      // Die 8 kommen aus der Quelle und nicht aus
      // `SplashLanguageRow.fieldSpacing`: eine Zusicherung gegen die Konstante,
      // die sie festnageln soll, ist immer wahr.
      final needed =
          2 * card.getMinIntrinsicWidth(double.infinity) +
          audio.getMinIntrinsicWidth(double.infinity) +
          2 * 8;

      expect(row, 360 - SplashLayout.regular.contentPadding.horizontal);
      expect(needed, lessThan(row));
      expect(
        row - needed,
        greaterThan(4),
        reason:
            'und zwar mit Spielraum: bei einer Flagge von 22 ginge die Rechnung '
            'mit 0,039 Pixeln auf, das wäre Zufall und kein Ergebnis',
      );
      expect(renderedLines(tester, 'Deutsch'), 1);
      expect(renderedLines(tester, 'English'), 1);
    });

    testWidgets('die kleinere Flagge gilt nur unterhalb der Schwelle', (
      tester,
    ) async {
      // Die zweite Hälfte von E-36: der Eingriff darf nur schmale Geräte
      // betreffen. Die 30 ist der Wert der Quelle (`<Flag size={30}/>`,
      // `screen-auth.jsx:348`) und steht hier als Literal; gegen
      // `SplashLanguageRow.flagSize` geprüft wäre die Zusicherung immer wahr.
      //
      // Gemessen wird das gezeichnete Rechteck und nicht der Parameter, damit
      // auch eine Änderung in `FlagMark` selbst anschlägt.
      double flagWidth() => tester.getSize(find.byType(FlagMark).first).width;

      await pumpWidth(tester, 411);
      expect(flagWidth(), 30, reason: 'Emulatormaß, unverändert');

      await pumpWidth(tester, 390);
      expect(flagWidth(), 30, reason: 'Rahmenmaß der Quelle, unverändert');
      // Und "unverändert" heißt hier das ganze Bild und nicht nur die Flagge.
      // Die Zahlen sind mit den Innenabständen vom Oktober gemessen (P123): je
      // Karte 4 Pixel weniger als davor, der Knopf bekommt sie.
      expect(fieldOf(tester, 'Deutsch').size.width, 122);
      expect(fieldOf(tester, null).size.width, 86);
      expect(renderedLines(tester, 'Audio-Guide'), 2);

      await pumpWidth(tester, 360);
      expect(flagWidth(), lessThan(30), reason: 'erst hier gibt sie nach');
    });

    testWidgets('bei 320 Pixeln steht der Kopfhörer-Knopf unter den Karten, '
        'und kein Name bricht mittendrin (P123)', (tester) async {
      // E-36 löst 360, nicht 320: dort reicht auch die kleinere Flagge nicht
      // für drei Felder nebeneinander. Bis P123 stand dann „Deuts / ch“ da.
      await pumpWidth(tester, 320);

      final Rect german = rectOf(tester, 'Deutsch');
      final Rect english = rectOf(tester, 'English');
      final Rect audio = rectOf(tester, null);
      expect(german.top, english.top);
      expect(german.width, english.width);
      expect(audio.top, german.bottom + 8);
      expect(audio.left, german.left);
      expect(audio.right, english.right);
      expect(renderedLines(tester, 'Deutsch'), 1);
      expect(renderedLines(tester, 'English'), 1);
    });

    testWidgets('bei doppelter Schrift stehen alle drei untereinander, jeder '
        'Name in einer Zeile (P123)', (tester) async {
      useTextScale(tester, 2);
      for (final double width in <double>[390, 320]) {
        await pumpWidth(tester, width);
        final Rect german = rectOf(tester, 'Deutsch');
        final Rect english = rectOf(tester, 'English');
        final Rect audio = rectOf(tester, null);
        expect(german.width, width - 2 * 22);
        expect(english.top, german.bottom + 8);
        expect(audio.top, english.bottom + 8);
        for (final String text in <String>[
          'Deutsch',
          'English',
          'Audio-Guide',
        ]) {
          expect(renderedLines(tester, text), 1, reason: '$text, $width');
        }
      }
    });
  });
}
