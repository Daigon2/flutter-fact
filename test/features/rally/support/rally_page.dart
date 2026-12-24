/// Eine Seite der Runde auf einem Handy im Widget-Test.
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/rally/application/current_round.dart';
import 'package:fact_app/features/rally/domain/round_clock.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:fact_app/map/domain/map_spot_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/accessibility.dart';
import '../../../support/text_layout.dart';
import '../../../support/unbroken_words.dart';
import 'setup_phone.dart';

/// Wie das Handy eingestellt ist.
final class PhoneLook {
  /// Erzeugt eine Einstellung.
  const PhoneLook({
    this.language = AppLanguage.de,
    this.isDark = false,
    this.size = const Size(390, 844),
    this.textScale = 1,
    this.emojiFont,
  });

  /// Klein, größte Schrift, dunkel, Englisch: T84.
  static const PhoneLook worst = PhoneLook(
    language: AppLanguage.en,
    isDark: true,
    size: Size(320, 640),
    textScale: 3,
  );

  /// Die Sprache.
  final AppLanguage language;

  /// Dunkel?
  final bool isDark;

  /// Der Bildschirm.
  final Size size;

  /// Die Schriftgröße.
  final double textScale;

  /// Eine geladene Schrift für Emojis, nur für Bilder nötig.
  final String? emojiFont;
}

/// Zeigt [page] mit den Anschlüssen von [phone] und gibt seinen Container.
///
/// [elapsed] ist die Zeit, die für die Seite seit dem letzten Stand vergangen
/// ist.
Future<ProviderContainer> showRallyPage(
  WidgetTester tester,
  SetupPhone phone,
  Widget page, {
  PhoneLook look = const PhoneLook(),
  List<Override> overrides = const <Override>[],
  Duration Function()? elapsed,
}) => showRallyWidget(
  tester,
  page,
  look: look,
  overrides: <Override>[
    ...phone.overrides,
    roundClockProvider.overrideWithValue(
      (DateTime serverNow) =>
          RoundClock(serverNow, elapsed: elapsed ?? () => Duration.zero),
    ),
    ...overrides,
  ],
);

/// Dasselbe mit [overrides] statt einem fertigen Handy.
Future<ProviderContainer> showRallyWidget(
  WidgetTester tester,
  Widget page, {
  required List<Override> overrides,
  PhoneLook look = const PhoneLook(),
}) async {
  tester.view
    ..physicalSize = look.size * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  // Dialoge schließen sich über go_router (ADR-004).
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(path: '/', builder: (BuildContext _, GoRouterState _) => page),
    ],
  );
  addTearDown(router.dispose);
  final ThemeData theme = look.isDark ? FactTheme.dark() : FactTheme.light();
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(look.language),
        ),
        ...overrides,
      ],
      child: MaterialApp.router(
        routerConfig: router,
        debugShowCheckedModeBanner: false,
        theme: theme.copyWith(
          textTheme: theme.textTheme.apply(
            fontFamilyFallback: <String>[?look.emojiFont],
          ),
        ),
        locale: Locale(look.language.code),
        supportedLocales: const <Locale>[Locale('de'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(look.textScale)),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byWidget(page)));
}

/// Holt [finder] ins Bild und tippt darauf.
Future<void> tapRound(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// T84 für die ganze Seite: nichts läuft über, bricht im Wort, ist winzig oder
/// blass, und jede Tippfläche ist groß und benannt.
Future<void> expectReadable(WidgetTester tester) async {
  final SemanticsHandle handle = tester.ensureSemantics();
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  expectNoBrokenWords(tester);
  expect(wordsBrokenApart(), isEmpty);
  expect(textsSmallerThan(11), isEmpty);
  // Auf einem so hohen Bildschirm, dass nichts gescrollt werden muss: Eine
  // halb verdeckte Tippfläche misst sich sonst zu klein.
  final Size size = tester.view.physicalSize;
  tester.view.physicalSize = Size(size.width, 4500 * 3);
  await tester.pumpAndSettle();
  await expectMeetsGuidelines(tester);
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
  handle.dispose();
}

/// Alles, was gerade an Text im Baum steht.
String shownText(WidgetTester tester) => <String>[
  for (final Text text in tester.widgetList<Text>(find.byType(Text)))
    text.data ?? '',
].join('\n');

/// Steht für die Karte und merkt sich ihren Lenker.
final class FakeMap {
  /// Lenkt die Karte.
  late MapSpotPicker picker;

  /// Für `map`.
  Widget build(MapSpotPicker picker) {
    this.picker = picker;
    return const ColoredBox(color: Color(0xFFD9D2C3));
  }

  /// Schiebt sie nach [point].
  void moveTo(RoundPoint point) => picker
    ..handleMove(
      MapCameraView(
        center: MapPosition(
          latitude: point.latitude,
          longitude: point.longitude,
        ),
        zoom: 15,
        bearing: 0,
        pitch: 0,
      ),
    )
    ..handleIdle();
}
