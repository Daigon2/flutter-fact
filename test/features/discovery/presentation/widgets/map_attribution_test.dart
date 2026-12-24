import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/services/links/legal_links.dart';
import 'package:fact_app/services/links/link_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../services/links/fake_link_opener.dart';
import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';

/// Der Kartennachweis auf der Karte (P83). Die Kartendaten stehen unter der
/// Open Database License, die einen sichtbaren Hinweis verlangt; die PWA
/// schaltet ihn auf der Hauptkarte ab (E-247).
void main() {
  setUpAll(loadAppFonts);

  late FakeLinkOpener links;

  Future<void> pumpAttribution(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    bool linkOpens = true,
    Brightness brightness = Brightness.light,
    WayRoute route = WayRoute.none,
  }) async {
    links = FakeLinkOpener(succeeds: linkOpens);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          linkOpenerProvider.overrideWithValue(links),
          wayRouteProvider.overrideWithBuild((_, _) => route),
        ],
        child: MaterialApp(
          theme: brightness == Brightness.dark
              ? FactTheme.dark()
              : FactTheme.light(),
          home: const Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: MapAttribution(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('nennt OpenStreetMap und OpenMapTiles', (
    WidgetTester tester,
  ) async {
    await pumpAttribution(tester);

    expect(
      find.text('©\u00A0OpenStreetMap · ©\u00A0OpenMapTiles'),
      findsOneWidget,
    );
  });

  testWidgets('P41: solange ein Fußweg zu sehen ist, steht sein Dienst '
      'dabei', (WidgetTester tester) async {
    await pumpAttribution(tester, route: const WayRoute(WayRouteKind.onFoot));
    expect(
      find.text(
        '©\u00A0openrouteservice by HeiGIT · ©\u00A0OpenStreetMap · ©\u00A0OpenMapTiles',
      ),
      findsOneWidget,
    );
  });

  testWidgets('P41: die Luftlinie kommt nicht von dort', (
    WidgetTester tester,
  ) async {
    await pumpAttribution(tester, route: const WayRoute(WayRouteKind.beeline));
    expect(find.textContaining('openrouteservice'), findsNothing);
  });

  for (final AppLanguage language in AppLanguage.values) {
    testWidgets('kurz und auf 320 in einer Zeile, ${language.code}', (
      WidgetTester tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320 - 2 * MapAttribution.sideInset, 400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpAttribution(tester, language: language);
      expect(
        tester
            .getSize(find.text('©\u00A0OpenStreetMap · ©\u00A0OpenMapTiles'))
            .height,
        lessThan(20),
      );
    });
  }

  testWidgets('nach fünf Sekunden bleibt nur das „i“, ein Tipp holt den Text '
      'zurück', (WidgetTester tester) async {
    await pumpAttribution(tester);
    final Finder info = find.bySemanticsLabel('Kartenquellen anzeigen');

    await tester.pump(const Duration(milliseconds: 4500));
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('OpenStreetMap'), findsNothing);
    expect(tester.getSize(info), const Size.square(48));

    await tester.tap(info);
    await tester.pump();
    expect(links.opened, isEmpty);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    await tester.pump(MapAttribution.readingTime);
    expect(info, findsOneWidget);
  });

  testWidgets('beim Vorlesen bleibt der Text stehen', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpAttribution(tester);
    await tester.pump(MapAttribution.readingTime);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
  });

  testWidgets('ein neuer Fußweg zeigt den Text mit seinem Dienst wieder', (
    WidgetTester tester,
  ) async {
    await pumpAttribution(tester);
    await tester.pump(MapAttribution.readingTime);
    expect(find.textContaining('OpenStreetMap'), findsNothing);

    ProviderScope.containerOf(
      tester.element(find.byType(MapAttribution)),
    ).read(wayRouteProvider.notifier).state = const WayRoute(
      WayRouteKind.onFoot,
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('openrouteservice'), findsOneWidget);
    await tester.pump(MapAttribution.readingTime);
  });

  testWidgets('ein Tipp öffnet die Urheberrechtsseite von OpenStreetMap', (
    WidgetTester tester,
  ) async {
    await pumpAttribution(tester);

    await tester.tap(find.byType(MapAttribution));
    await tester.pumpAndSettle();

    expect(links.opened, <Uri>[openStreetMapCopyrightUri]);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('ohne Browser nennt eine Meldung die Adresse', (
    WidgetTester tester,
  ) async {
    await pumpAttribution(tester, linkOpens: false);

    await tester.tap(find.byType(MapAttribution));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Die Seite ließ sich nicht öffnen. Du findest sie unter '
        '$openStreetMapCopyrightAddress.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('ist für einen Screenreader ein Link mit Ziel', (
    WidgetTester tester,
  ) async {
    await pumpAttribution(tester);

    expect(
      tester.getSemantics(find.byType(MapAttribution)),
      isSemantics(
        label: '©\u00A0OpenStreetMap · ©\u00A0OpenMapTiles',
        hint: 'Öffnet die Urheberrechtsseite von OpenStreetMap',
        isLink: true,
        hasTapAction: true,
      ),
    );
  });

  for (final Brightness brightness in Brightness.values) {
    testWidgets('erfüllt die Prüfungen für Barrierefreiheit ($brightness)', (
      WidgetTester tester,
    ) async {
      await pumpAttribution(tester, brightness: brightness);

      await expectMeetsGuidelines(tester, skip: guidelinesAwaitingDecision);
    });
  }

  testWidgets('bei doppelter Schrift bricht es um, statt zu kürzen', (
    WidgetTester tester,
  ) async {
    tester.view
      ..physicalSize = const Size(320, 568) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await pumpAttribution(tester, language: AppLanguage.en);

    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(MapAttribution)).width,
      lessThanOrEqualTo(320),
    );
    final Text text = tester.widget<Text>(
      find.text('©\u00A0OpenStreetMap · ©\u00A0OpenMapTiles'),
    );
    expect(text.maxLines, isNull);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
  });
}
