import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/medal_rank_up.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_seen_store.dart';
import 'package:fact_app/features/progression/domain/repositories/showcase_repository.dart';
import 'package:fact_app/features/progression/presentation/widgets/medal_rank_up_toast.dart';
import 'package:fact_app/features/progression/presentation/widgets/medal_section.dart';
import 'package:fact_app/features/progression/presentation/widgets/showcase_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../fake_medal_repository.dart';
import '../../fake_showcase_repository.dart';

/// Vitrine im Profil und Hinweis beim Aufstieg (P62).
void main() {
  setUpAll(loadAppFonts);

  late FakeMedalRepository medals;
  late FakeShowcaseRepository showcases;
  late InMemoryMedalSeenStore seen;
  late ProviderContainer container;

  MedalBoard threeEarned() => const MedalBoard(
    medals: <MedalProgress>[
      MedalProgress(
        key: 'collector',
        title: 'Geschichtensammler',
        thresholds: <int>[10, 50, 200, 750],
        value: 60,
        tier: MedalTier.silver,
      ),
      MedalProgress(
        key: 'riddler',
        title: 'Rätselfuchs',
        thresholds: <int>[5, 25, 100, 400],
        value: 5,
        tier: MedalTier.bronze,
      ),
      MedalProgress(
        key: 'earlybird',
        title: 'Frühaufsteher',
        thresholds: <int>[1, 10, 30, 100],
        value: 1,
        tier: MedalTier.bronze,
      ),
      MedalProgress(
        key: 'nightowl',
        title: 'Nachteule',
        thresholds: <int>[1, 10, 30, 100],
        value: 1,
        tier: MedalTier.bronze,
      ),
      MedalProgress(
        key: 'globetrotter',
        title: 'Weltenbummler',
        thresholds: <int>[2, 3, 5, 10],
        value: 0,
      ),
    ],
    cities: <CityMedalProgress>[],
    citySteps: <int>[10, 25, 50, 80],
  );

  setUp(() {
    medals = FakeMedalRepository()..boards['a'] = threeEarned();
    showcases = FakeShowcaseRepository();
    seen = InMemoryMedalSeenStore();
  });

  Future<void> pump(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.de,
    ThemeData? theme,
    Widget? child,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 1600) * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(language),
        ),
        medalRepositoryProvider.overrideWithValue(medals),
        showcaseRepositoryProvider.overrideWithValue(showcases),
        medalSeenStoreProvider.overrideWithValue(seen),
        progressionAccountProvider.overrideWith((ref) => 'a'),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: theme ?? FactTheme.light(),
          routerConfig: GoRouter(
            routes: <RouteBase>[
              GoRoute(
                path: '/',
                builder: (context, state) => Scaffold(
                  body:
                      child ??
                      const SingleChildScrollView(
                        padding: EdgeInsets.all(16),
                        child: MedalSection(
                          showHeading: false,
                          showShowcase: true,
                        ),
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('drei freie Plätze, auswählen über den Server, voll sperrt den '
      'vierten', (tester) async {
    await pump(tester);
    expect(find.text('Vitrine'), findsOneWidget);
    expect(find.bySemanticsLabel('Freier Platz'), findsNWidgets(3));

    await tester.tap(find.byKey(ShowcaseCard.editKey));
    await tester.pumpAndSettle();
    expect(find.text('Medaillen für die Vitrine'), findsOneWidget);
    // Nur verdiente Medaillen stehen zur Wahl.
    expect(find.byKey(ShowcaseCard.pickKey('globetrotter')), findsNothing);

    for (final String key in <String>['collector', 'riddler', 'earlybird']) {
      await tester.tap(find.byKey(ShowcaseCard.pickKey(key)));
      await tester.pumpAndSettle();
    }
    expect(showcases.writes.map((w) => w.$1), <String>[
      'collector',
      'riddler',
      'earlybird',
    ]);
    await tester.tap(find.byKey(ShowcaseCard.pickKey('nightowl')));
    await tester.pumpAndSettle();
    expect(showcases.writes, hasLength(3));
    expect(
      tester.getSemantics(find.byKey(ShowcaseCard.pickKey('nightowl'))),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );

    await tester.tap(find.byKey(ShowcaseCard.doneKey));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Freier Platz'), findsNothing);
    expect(find.text('Geschichtensammler'), findsWidgets);
  });

  testWidgets('herausnehmen gibt den Platz frei', (tester) async {
    showcases.byAccount['a'] = const MedalShowcase(
      keys: <String>['riddler'],
      version: 2,
    );
    await pump(tester);
    expect(find.bySemanticsLabel('Freier Platz'), findsNWidgets(2));
    await tester.tap(find.byKey(ShowcaseCard.editKey));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byKey(ShowcaseCard.pickKey('riddler'))),
      isSemantics(isButton: true, hasSelectedState: true, isSelected: true),
    );
    await tester.tap(find.byKey(ShowcaseCard.pickKey('riddler')));
    await tester.pumpAndSettle();
    expect(showcases.writes.single, ('riddler', false, 2));
  });

  testWidgets('ohne verdiente Medaille kein Knopf, nur der Satz', (
    tester,
  ) async {
    medals.boards['a'] = medalBoardWith(tier: null);
    await pump(tester);
    expect(
      find.text('Sobald du eine Medaille hast, kannst du sie hier zeigen.'),
      findsOneWidget,
    );
    expect(find.byKey(ShowcaseCard.editKey), findsNothing);
  });

  testWidgets('scheitert das Speichern, steht es da', (tester) async {
    showcases.failWrite = const ShowcaseUnavailable('conflict');
    await pump(tester, language: AppLanguage.en);
    await tester.tap(find.byKey(ShowcaseCard.editKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ShowcaseCard.pickKey('collector')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Your showcase couldn’t be saved. '
        'That’s on our side, not your connection.',
      ),
      findsWidgets,
    );
  });

  for (final (String name, ThemeData theme) in <(String, ThemeData)>[
    ('hell', FactTheme.light()),
    ('dunkel', FactTheme.dark()),
  ]) {
    testWidgets('Vitrine und Auswahl lesbar ($name)', (tester) async {
      showcases.byAccount['a'] = const MedalShowcase(
        keys: <String>['collector'],
        version: 1,
      );
      await pump(tester, theme: theme);
      await expectMeetsGuidelines(tester);
      await tester.tap(find.byKey(ShowcaseCard.editKey));
      await tester.pumpAndSettle();
      await expectMeetsGuidelines(tester);
    });
  }

  group('Hinweis beim Aufstieg', () {
    Widget host() =>
        const Stack(children: <Widget>[SizedBox.expand(), MedalRankUpToast()]);

    testWidgets(
      'zeigt jede neue Stufe einmal, nacheinander, und verschwindet',
      (tester) async {
        await seen.write('a', const <String, int>{'medal:collector': 0});
        await pump(tester, child: host());
        // Silber beim Sammler, Bronze bei drei weiteren: vier Meldungen.
        expect(find.text('NEUE MEDAILLE: SILBER'), findsOneWidget);
        expect(find.text('Geschichtensammler'), findsOneWidget);
        await expectMeetsGuidelines(tester);

        await tester.pump(MedalRankUpToast.visibleFor);
        await tester.pumpAndSettle();
        expect(find.text('Rätselfuchs'), findsOneWidget);
        for (int i = 0; i < 3; i++) {
          await tester.pump(MedalRankUpToast.visibleFor);
          await tester.pumpAndSettle();
        }
        expect(find.byType(MedalRankUpToast), findsOneWidget);
        expect(find.textContaining('MEDAILLE'), findsNothing);
        expect(container.read(medalRankUpProvider), isEmpty);
      },
    );

    testWidgets('ein Stadtkenner heißt nach seiner Stadt', (tester) async {
      await seen.write('a', const <String, int>{
        'medal:collector': 1,
        'medal:riddler': 0,
        'medal:earlybird': 0,
        'medal:nightowl': 0,
      });
      medals.boards['a'] = MedalBoard(
        medals: threeEarned().medals,
        cities: const <CityMedalProgress>[
          CityMedalProgress(
            slug: 'muenchen',
            names: <String, String>{'de': 'München', 'en': 'Munich'},
            have: 30,
            total: 100,
            percent: 30,
            sealed: false,
            tier: MedalTier.silver,
          ),
        ],
        citySteps: const <int>[10, 25, 50, 80],
      );
      await pump(tester, language: AppLanguage.en, child: host());
      expect(find.text('NEW MEDAL: SILVER'), findsOneWidget);
      expect(find.text('Munich expert'), findsOneWidget);
      expect(
        container.read(medalRankUpProvider).single.kind,
        MedalRankUpKind.city,
      );
    });
  });
}
