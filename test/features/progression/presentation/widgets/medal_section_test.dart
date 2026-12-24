import 'dart:async';

import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/symbols/app_symbols.dart';
import 'package:fact_app/core/symbols/text_symbols.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/core/widgets/longest_word.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/presentation/widgets/medal_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/app_fonts.dart';
import '../../../../support/symbols.dart';
import '../../fake_medal_repository.dart';

/// Die Medaillen in Profil und Reisebuch, `ProfMedalBoard` in
/// `screen-profil.jsx:880-1064` (P23).
void main() {
  setUpAll(loadAppFonts);

  const CityMedalProgress goettingen = CityMedalProgress(
    slug: 'goettingen',
    names: <String, String>{'de': 'Göttingen', 'en': 'Goettingen'},
    have: 10,
    total: 10,
    percent: 100,
    sealed: true,
    tier: MedalTier.platinum,
  );
  const CityMedalProgress muenchen = CityMedalProgress(
    slug: 'muenchen',
    names: <String, String>{'de': 'München', 'en': 'Munich'},
    have: 12,
    total: 100,
    percent: 12,
    sealed: false,
    tier: MedalTier.bronze,
  );
  const CityMedalProgress koeln = CityMedalProgress(
    slug: 'koeln',
    names: <String, String>{'de': 'Köln'},
    have: 0,
    total: 40,
    percent: 0,
    sealed: false,
  );

  late FakeMedalRepository repository;
  String? account;

  setUp(() {
    account = 'konto-1';
    repository = FakeMedalRepository()
      ..boards['konto-1'] = medalBoardWith(
        cities: const <CityMedalProgress>[goettingen, muenchen, koeln],
      );
  });

  Future<void> pump(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    bool showHeading = true,
    bool settle = true,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 1400) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final ProviderContainer container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        loadRecoveryProbeProvider.overrideWithValue(() async => false),
        medalRepositoryProvider.overrideWithValue(repository),
        progressionAccountProvider.overrideWith((ref) => account),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (context, state) => Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: MedalSection(showHeading: showHeading),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    }
  }

  testWidgets('ohne Konto ein Satz statt der Medaillen, und keine Anfrage', (
    tester,
  ) async {
    account = null;
    await pump(tester);

    expect(
      find.text('Medaillen verdienst du mit einem Konto.'),
      findsOneWidget,
    );
    expect(find.byKey(MedalSection.cardKey('collector')), findsNothing);
    expect(repository.calls, isEmpty);
  });

  testWidgets('zeigt beim Laden, dass es lädt', (tester) async {
    repository.gate = Completer<void>();
    await pump(tester, settle: false);
    await tester.pump();

    expect(find.byKey(MedalSection.loadingKey), findsOneWidget);
    expect(find.byKey(MedalSection.cardKey('collector')), findsNothing);

    repository.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(MedalSection.cardKey('collector')), findsOneWidget);
  });

  testWidgets('sagt, wenn es nicht geht, und lädt auf Wunsch neu', (
    tester,
  ) async {
    repository.error = StateError('offline');
    await pump(tester);

    expect(
      find.text('Die Medaillen ließen sich nicht laden. Hast du gerade Netz?'),
      findsOneWidget,
    );
    expect(find.byKey(MedalSection.cardKey('collector')), findsNothing);

    repository.error = null;
    await tester.tap(find.byKey(MedalSection.retryKey));
    await tester.pumpAndSettle();

    expect(find.byKey(MedalSection.cardKey('collector')), findsOneWidget);
    expect(repository.calls, hasLength(2));
  });

  testWidgets('Überschrift mit verdienten von gezeigten Medaillen', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Medaillen'), findsOneWidget);
    expect(find.byKey(MedalSection.countKey), findsOneWidget);
    expect(
      tester.widget<WholeWordText>(find.byKey(MedalSection.countKey)).text,
      // P121, Fund 7: der Sammler und zweimal Stadtkenner, von zwei Medaillen
      // und zwei angefangenen Städten. Köln ohne Fund zählt nicht mit.
      '3 / 4',
    );
  });

  testWidgets('ohne Überschrift, wenn der Rahmen sie schon trägt', (
    tester,
  ) async {
    await pump(tester, showHeading: false);

    expect(find.byKey(MedalSection.countKey), findsNothing);
    expect(
      find.text('Medaillen verdienst du unterwegs. Kaufen kann man sie nicht.'),
      findsOneWidget,
    );
  });

  testWidgets('jede Karte nennt Name, Stufe und Weg zur nächsten', (
    tester,
  ) async {
    await pump(tester);

    final Finder collector = find.byKey(MedalSection.cardKey('collector'));
    expect(
      find.descendant(of: collector, matching: find.text('Geschichtensammler')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: collector, matching: find.text('Bronze')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: collector,
        matching: find.text('12 / 50 Geschichten'),
      ),
      findsOneWidget,
    );
    final Finder owl = find.byKey(MedalSection.cardKey('nightowl'));
    expect(
      find.descendant(of: owl, matching: find.text('Noch keine Stufe')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: owl,
        matching: find.text('0 / 1 Geschichte nach 22 Uhr'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Platin sagt, dass es nichts mehr gibt', (tester) async {
    repository.boards['konto-1'] = medalBoardWith(
      tier: MedalTier.platinum,
      value: 800,
    );
    await pump(tester);

    expect(find.text('Platin erreicht'), findsOneWidget);
    expect(find.text('Platin'), findsOneWidget);
  });

  testWidgets('Antippen öffnet die Stufen mit dem Stand des Servers', (
    tester,
  ) async {
    repository.boards['konto-1'] = medalBoardWith(
      tier: MedalTier.silver,
      value: 30,
    );
    await pump(tester);

    await tester.tap(find.byKey(MedalSection.cardKey('collector')));
    await tester.pumpAndSettle();

    final Finder sheet = find.byKey(MedalSection.sheetKey);
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(
        of: sheet,
        matching: find.text('Dein Stand: 30 Geschichten'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('750 Geschichten')),
      findsOneWidget,
    );
    // P121, Fund 1: das Buch zählt auch Funde ohne Konto oder ohne Netz.
    expect(
      find.descendant(
        of: sheet,
        matching: find.text(
          'Hier zählen nur Geschichten, die du mit deinem Konto und mit Netz '
          'gesammelt hast. Deshalb kann die Zahl kleiner sein als in deinem '
          'Buch.',
        ),
      ),
      findsOneWidget,
    );
    // Silber steht, obwohl der Zähler unter 50 gesunken ist: die Stufe bleibt.
    expect(
      find.descendant(of: sheet, matching: find.bySemanticsLabel('Erreicht')),
      findsNWidgets(2),
    );
    expect(
      find.descendant(of: sheet, matching: find.bySemanticsLabel('Noch offen')),
      findsNWidgets(2),
    );

    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

  testWidgets('Stadtkenner klappt auf, unberührte Städte erst auf Wunsch', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Stadtkenner'), findsOneWidget);
    expect(find.text('2 Städte angefangen'), findsOneWidget);
    expect(find.text('Göttingen'), findsNothing);

    await tester.tap(find.byKey(MedalSection.citiesToggleKey));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Wie viel du von jeder Stadt kennst. Ab 80 % bekommst du das Stadtsiegel.',
      ),
      findsOneWidget,
    );
    expect(find.text('Göttingen'), findsOneWidget);
    expect(find.text('Platin · 10 von 10'), findsOneWidget);
    expect(findSymbolText('Stadtsiegel'), findsOneWidget);
    expect(
      find.text('Bronze · 12 von 100 · nächste Stufe ab 25 %'),
      findsOneWidget,
    );
    expect(find.text('Köln'), findsNothing);

    await tester.tap(find.text('1 weitere Stadt entdecken'));
    await tester.pumpAndSettle();
    expect(find.text('Köln · 40'), findsOneWidget);
  });

  testWidgets('bei reduzierter Bewegung kippt der Pfeil ohne Drehung (P98)', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pump(tester);

    await tester.tap(find.byKey(MedalSection.citiesToggleKey));
    await tester.pump();

    expect(
      tester
          .widget<RotationTransition>(
            find.ancestor(
              of: findSymbol(TextSymbols.chevronDown),
              matching: find.byType(RotationTransition),
            ),
          )
          .turns
          .value,
      0.5,
    );
  });

  testWidgets('ohne angefangene Stadt sagt es das', (tester) async {
    repository.boards['konto-1'] = medalBoardWith(
      cities: const <CityMedalProgress>[koeln],
    );
    await pump(tester);

    expect(find.text('Noch keine Stadt angefangen'), findsOneWidget);
  });

  testWidgets('auf Englisch', (tester) async {
    await pump(tester, language: AppLanguage.en);

    expect(find.text('Medals'), findsOneWidget);
    expect(find.text('Story Collector'), findsOneWidget);
    expect(find.text('12 / 50 stories'), findsOneWidget);
    await tester.tap(find.byKey(MedalSection.citiesToggleKey));
    await tester.pumpAndSettle();
    expect(find.text('Munich'), findsOneWidget);
    expect(find.text('Bronze · 12 of 100 · next tier at 25%'), findsOneWidget);
  });

  group('ein Stück steht in der Einzahl (E-635)', () {
    for (final (
          AppLanguage language,
          String key,
          int value,
          String now,
          String bronze,
          String silver,
          String note,
        )
        in <(AppLanguage, String, int, String, String, String, String)>[
          (
            AppLanguage.de,
            'earlybird',
            1,
            'Dein Stand: 1 Geschichte vor 8 Uhr',
            '1 Geschichte vor 8 Uhr',
            '10 Geschichten vor 8 Uhr',
            'Es zählt die Uhr der Stadt, in der du sammelst: von Mitternacht '
                'bis 8 Uhr.',
          ),
          (
            AppLanguage.en,
            'nightowl',
            1,
            'You’re at 1 story after 10 pm',
            '1 story after 10 pm',
            '10 stories after 10 pm',
            'What counts is the local time in the city where you collect: '
                'from 10 pm to midnight.',
          ),
          (
            AppLanguage.de,
            'nightowl',
            10,
            'Dein Stand: 10 Geschichten nach 22 Uhr',
            '1 Geschichte nach 22 Uhr',
            '10 Geschichten nach 22 Uhr',
            'Es zählt die Uhr der Stadt, in der du sammelst: von 22 Uhr bis '
                'Mitternacht.',
          ),
        ]) {
      testWidgets('${language.code}, $key mit $value', (tester) async {
        repository.boards['konto-1'] = MedalBoard(
          medals: <MedalProgress>[
            MedalProgress(
              key: key,
              title: 'x',
              thresholds: const <int>[1, 10, 30, 100],
              value: value,
              tier: MedalTier.bronze,
            ),
          ],
          cities: const <CityMedalProgress>[],
          citySteps: const <int>[10, 25, 50, 80],
        );
        await pump(tester, language: language);
        await tester.tap(find.byKey(MedalSection.cardKey(key)));
        await tester.pumpAndSettle();

        final Finder sheet = find.byKey(MedalSection.sheetKey);
        for (final String text in <String>[now, bronze, silver]) {
          expect(
            find.descendant(of: sheet, matching: find.text(text)),
            findsOneWidget,
            reason: text,
          );
        }
        // Wann „früh“ und „spät“ ist, sagt der Server: Ortszeit der Stadt.
        expect(
          find.descendant(of: sheet, matching: find.text(note)),
          findsOneWidget,
        );
      });
    }
  });

  testWidgets('eine Medaille, die die App nicht kennt, zeigt ihren Titel', (
    tester,
  ) async {
    repository.boards['konto-1'] = const MedalBoard(
      medals: <MedalProgress>[
        MedalProgress(
          key: 'neu',
          title: 'Neue Medaille',
          thresholds: <int>[1, 2, 3, 4],
          value: 1,
          tier: MedalTier.bronze,
        ),
      ],
      cities: <CityMedalProgress>[],
      citySteps: <int>[10, 25, 50, 80],
    );
    await pump(tester);

    expect(find.text('Neue Medaille'), findsOneWidget);
    expect(find.text('1 / 2'), findsNWidgets(1));
    expect(findSymbol(AppSymbols.medal), findsOneWidget);
  });
}
