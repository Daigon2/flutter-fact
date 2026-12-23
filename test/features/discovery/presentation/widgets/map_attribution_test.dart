import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/discovery/application/way_route.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/map/domain/map_credit_button.dart';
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

  testWidgets('nennt OpenStreetMap-Mitwirkende und OpenFreeMap', (
    WidgetTester tester,
  ) async {
    await pumpAttribution(tester);

    expect(
      find.text('© OpenStreetMap-Mitwirkende · OpenFreeMap · © OpenMapTiles'),
      findsOneWidget,
    );
  });

  testWidgets('P41: solange ein Fußweg zu sehen ist, steht sein Dienst '
      'dabei', (WidgetTester tester) async {
    await pumpAttribution(tester, route: const WayRoute(WayRouteKind.onFoot));
    expect(
      find.text(
        '© openrouteservice by HeiGIT · © OpenStreetMap-Mitwirkende · '
        'OpenFreeMap · © OpenMapTiles',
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
    testWidgets('E-248: neben dem Knopf der Karte passt er auf 390 in eine '
        'Zeile, ${language.code}', (WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(
          390 -
              MapAttribution.sideInset -
              mapCreditButtonInset -
              mapCreditButtonSize,
          400,
        )
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpAttribution(tester, language: language);
      expect(
        tester.getSize(find.textContaining('OpenFreeMap')).height,
        lessThan(20),
      );
    });
  }

  testWidgets('auf Englisch: OpenStreetMap contributors', (
    WidgetTester tester,
  ) async {
    await pumpAttribution(tester, language: AppLanguage.en);

    expect(
      find.text('© OpenStreetMap contributors · OpenFreeMap · © OpenMapTiles'),
      findsOneWidget,
    );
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
        label: '© OpenStreetMap-Mitwirkende · OpenFreeMap · © OpenMapTiles',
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
      find.text('© OpenStreetMap contributors · OpenFreeMap · © OpenMapTiles'),
    );
    expect(text.maxLines, isNull);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
  });
}
