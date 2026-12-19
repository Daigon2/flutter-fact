import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/theme/readable_ink.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/city_overview.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/city/presentation/widgets/city_overview_sheet.dart';
import 'package:fact_app/kernel/city_id.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../support/app_fonts.dart';
import '../../../support/text_contrast.dart';

const City _muenchen = City(
  id: CityId('m'),
  slug: 'muenchen',
  name: 'München',
  names: <String, String>{'en': 'Munich'},
  countryCode: 'DE',
  center: CityPoint(latitude: 48.1351, longitude: 11.582),
);
const City _wien = City(
  id: CityId('w'),
  slug: 'wien',
  name: 'Wien',
  names: <String, String>{'en': 'Vienna'},
  countryCode: 'AT',
  center: CityPoint(latitude: 48.2082, longitude: 16.3738),
);

/// Ohne Mittelpunkt, ohne Land und ohne Intro.
const City _dachau = City(id: CityId('d'), slug: 'dachau', name: 'Dachau');

void main() {
  setUpAll(loadAppFonts);

  CityOverviewChoice? choice;
  var closed = false;

  Future<void> pumpSheet(
    WidgetTester tester, {
    AsyncValue<List<CityOverviewEntry>>? overview,
    City? mapCity,
    City? positionCity,
    AppLanguage language = AppLanguage.de,
    Size size = const Size(390, 844),
    double textScale = 1,
    Future<List<City>> Function()? cities,
    ThemeData? theme,
  }) async {
    choice = null;
    closed = false;
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          if (overview != null)
            cityOverviewProvider.overrideWithValue(overview),
          if (cities != null) citiesProvider.overrideWith((ref) => cities()),
          currentCityProvider.overrideWithValue(mapCity),
          positionCityProvider.overrideWithValue(positionCity),
        ],
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (context, state) => Scaffold(
                  body: Center(
                    child: TextButton(
                      onPressed: () async {
                        choice = await showCityOverviewSheet(context);
                        closed = true;
                      },
                      child: const Text('öffnen'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();
  }

  AsyncValue<List<CityOverviewEntry>> rows(Map<City, int?> counts) =>
      AsyncValue<List<CityOverviewEntry>>.data(<CityOverviewEntry>[
        for (final MapEntry<City, int?> entry in counts.entries)
          CityOverviewEntry(city: entry.key, storyCount: entry.value),
      ]);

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
      testWidgets('$name, Liste mit Ortung und Intro-Knopf', (tester) async {
        await pumpSheet(
          tester,
          overview: rows(<City, int?>{
            _muenchen: 1023,
            _wien: 1,
            _dachau: null,
          }),
          mapCity: _wien,
          positionCity: _muenchen,
          theme: theme(),
        );
        expect(find.text('Du bist hier'), findsOneWidget);
        await expectReadable(tester);

        // E-191: die Prüfung nimmt die häufigste Farbe um den Text als
        // Grund und übersieht so das helle Ende eines Verlaufs. Deshalb hier
        // jede Stützstelle unter der weißen Schrift des Intro-Knopfs.
        final Iterable<Gradient> gradients = tester
            .widgetList<Container>(
              find.ancestor(
                of: find.textContaining('Stadt-Intro'),
                matching: find.byType(Container),
              ),
            )
            .map((Container c) => c.decoration)
            .whereType<BoxDecoration>()
            .map((BoxDecoration d) => d.gradient)
            .whereType<Gradient>();
        expect(gradients, isNotEmpty);
        for (final Gradient gradient in gradients) {
          for (final Color stop in gradient.colors) {
            expect(
              contrastBetween(const Color(0xFFFFFFFF), stop),
              // 15 Pixel in `w900` sind große Schrift.
              greaterThanOrEqualTo(readableLargeTextContrast),
              reason: '$stop',
            );
          }
        }
      });

      testWidgets('$name, gescheitert', (tester) async {
        await pumpSheet(
          tester,
          cities: () async => throw StateError('offline'),
          theme: theme(),
        );
        expect(find.byKey(CityOverviewSheet.retryKey), findsOneWidget);
        await expectReadable(tester);
      });

      testWidgets('$name, lädt noch', (tester) async {
        await pumpSheet(
          tester,
          overview: const AsyncValue<List<CityOverviewEntry>>.loading(),
          theme: theme(),
        );
        await expectReadable(tester);
      });
    }
  });

  testWidgets('Titel mit der Zahl der Zeilen, je Zeile Flagge und Anzahl', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      overview: rows(<City, int?>{_muenchen: 1023, _wien: 1}),
    );

    expect(find.text('FACT gibt es in 2 Städten'), findsOneWidget);
    expect(
      find.text('Tipp auf eine Stadt, und die Karte fliegt hin.'),
      findsOneWidget,
    );
    expect(find.text('🇩🇪'), findsOneWidget);
    expect(find.text('1023 Geschichten'), findsOneWidget);
    expect(find.text('1 Geschichte'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('München')).dy,
      lessThan(tester.getTopLeft(find.text('Wien')).dy),
    );
  });

  testWidgets('genau eine Stadt steht in der Einzahl, in beiden Sprachen', (
    tester,
  ) async {
    await pumpSheet(tester, overview: rows(<City, int?>{_muenchen: 3}));
    expect(find.text('FACT gibt es in 1 Stadt'), findsOneWidget);

    await pumpSheet(
      tester,
      overview: rows(<City, int?>{_muenchen: 3}),
      language: AppLanguage.en,
    );
    expect(find.text('Munich'), findsOneWidget);
    expect(find.textContaining('Stadt'), findsNothing);
    expect(find.textContaining('1'), findsOneWidget);
  });

  testWidgets('ein Tipp auf eine Stadt schließt und meldet den Flug', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      overview: rows(<City, int?>{_muenchen: 3, _wien: 2}),
    );

    await tester.tap(find.text('Wien'));
    await tester.pumpAndSettle();

    expect(find.byType(CityOverviewSheet), findsNothing);
    expect(choice, isA<CityFlightChoice>());
    expect(choice?.city, _wien);
  });

  testWidgets('eine Stadt ohne Mittelpunkt steht da, ist aber kein Knopf', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pumpSheet(tester, overview: rows(<City, int?>{_wien: 5, _dachau: 2}));

    expect(find.text('FACT gibt es in 2 Städten'), findsOneWidget);
    await tester.tap(find.text('Dachau'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(CityOverviewSheet), findsOneWidget);
    expect(closed, isFalse);
    expect(
      tester.getSemantics(find.text('Dachau')),
      matchesSemantics(label: 'Dachau, 2 Geschichten'),
    );
    // Nur die Zeile mit Ziel hat den Pfeil.
    expect(find.text('›'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('„Du bist hier“ steht an der Stadt der Ortung, nicht an der '
      'Kartenmitte', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await pumpSheet(
      tester,
      overview: rows(<City, int?>{_muenchen: 3, _wien: 2}),
      mapCity: _wien,
      positionCity: _muenchen,
    );

    expect(find.text('Du bist hier'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('München')),
      matchesSemantics(
        label: 'München, Du bist hier, 3 Geschichten',
        isButton: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });

  group('Der Knopf zum Stadt-Intro', () {
    testWidgets('nennt die Stadt der Kartenmitte und meldet sie', (
      tester,
    ) async {
      await pumpSheet(
        tester,
        overview: rows(<City, int?>{_muenchen: 3}),
        mapCity: _wien,
        language: AppLanguage.en,
      );

      await tester.tap(find.textContaining('Vienna'));
      await tester.pumpAndSettle();

      expect(choice, isA<CityIntroChoice>());
      expect(choice?.city, _wien);
    });

    testWidgets('fehlt ohne Intro und ohne Stadt', (tester) async {
      for (final City? city in <City?>[_dachau, null]) {
        await pumpSheet(
          tester,
          overview: rows(<City, int?>{_muenchen: 3}),
          mapCity: city,
        );
        expect(find.textContaining('Stadt-Intro'), findsNothing);
      }
    });
  });

  group('Ohne Liste', () {
    testWidgets('leer: ein Satz statt „0 Städte“', (tester) async {
      await pumpSheet(tester, overview: rows(const <City, int?>{}));

      expect(find.text('Unsere Städte'), findsOneWidget);
      expect(find.textContaining('Noch ist keine Stadt'), findsOneWidget);
      expect(find.textContaining('0'), findsNothing);
    });

    testWidgets('gescheitert: Hinweis, und der Knopf lädt neu', (tester) async {
      var calls = 0;
      await pumpSheet(
        tester,
        language: AppLanguage.en,
        cities: () async {
          calls++;
          throw StateError('offline');
        },
      );

      expect(find.text('Our cities'), findsOneWidget);
      expect(find.textContaining("can't load the cities"), findsOneWidget);
      expect(calls, 1);

      await tester.tap(find.byKey(CityOverviewSheet.retryKey));
      await tester.pumpAndSettle();
      expect(calls, 2);
    });

    testWidgets('lädt noch: sagt das, ohne Zahl', (tester) async {
      await pumpSheet(
        tester,
        overview: const AsyncValue<List<CityOverviewEntry>>.loading(),
      );
      expect(find.text('Unsere Städte'), findsOneWidget);
      expect(find.text('Lädt …'), findsOneWidget);
    });

    testWidgets('ohne Anzahl steht die Stadt trotzdem da', (tester) async {
      await pumpSheet(
        tester,
        overview: rows(<City, int?>{_muenchen: null, _wien: null}),
      );
      expect(find.text('FACT gibt es in 2 Städten'), findsOneWidget);
      expect(find.textContaining('Geschicht'), findsNothing);
    });
  });

  testWidgets('✕ schließt ohne Wahl', (tester) async {
    await pumpSheet(tester, overview: rows(<City, int?>{_muenchen: 3}));
    await tester.tap(find.bySemanticsLabel('Schließen'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(choice, isNull);
  });

  testWidgets('320 breit mit Schrift 2.0: nichts läuft über, alles ab 44', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      overview: rows(<City, int?>{_muenchen: 1023, _wien: 17, _dachau: 1}),
      mapCity: _muenchen,
      positionCity: _muenchen,
      size: const Size(320, 568),
      textScale: 2,
    );

    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.ensureVisible(find.text('Dachau'));
    await tester.pumpAndSettle();
    expect(find.text('Dachau').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
