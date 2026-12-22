import 'dart:async';

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/pages/blocked_people_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../../support/accessibility.dart';
import '../../../../support/app_fonts.dart';
import '../../fake_moderation_repository.dart';

/// „Blockierte Personen“ (P98, E-245).
void main() {
  setUpAll(loadAppFonts);

  const BlockedPlayer bert = BlockedPlayer(blockId: 'b1', username: 'bert');
  const BlockedStoryAuthor author = BlockedStoryAuthor(
    blockId: 'b2',
    titles: <String, String>{'de': 'Der Mönch', 'en': 'The monk'},
  );
  const String unavailable =
      'Das hat nicht geklappt. Prüf deine Verbindung und versuch es noch einmal.';

  late FakeModerationRepository repository;
  late List<BlockScope> reloads;
  late int signIns;

  setUp(() {
    repository = FakeModerationRepository()
      ..blocked = <BlockedEntry>[bert, author];
    reloads = <BlockScope>[];
    signIns = 0;
  });

  Future<GoRouter> pump(
    WidgetTester tester, {
    String? account = 'user-a',
    AppLanguage language = AppLanguage.de,
    ThemeMode mode = ThemeMode.light,
    Size screen = const Size(390, 844),
    double textScale = 1,
    bool settle = true,
  }) async {
    tester.view
      ..physicalSize = screen * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final GoRouter router = GoRouter(
      initialLocation: '/blocked',
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) =>
              const Text('Profil'),
        ),
        GoRoute(
          path: '/blocked',
          builder: (BuildContext context, GoRouterState state) =>
              BlockedPeoplePage(
                onClose: () => context.go('/'),
                onSignIn: () => signIns++,
              ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(language),
          ),
          moderationRepositoryProvider.overrideWithValue(repository),
          moderationAccountProvider.overrideWithValue(account),
          moderationReloadProvider.overrideWithValue(reloads.add),
        ],
        child: MaterialApp.router(
          theme: FactTheme.light(),
          darkTheme: FactTheme.dark(),
          themeMode: mode,
          routerConfig: router,
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    }
    return router;
  }

  Finder liftButton(String name) =>
      find.bySemanticsLabel('Block aufheben: $name');

  Future<void> lift(WidgetTester tester, String name) async {
    await tester.tap(liftButton(name));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(BlockedPeoplePage.confirmKey));
  }

  group('Was da steht', () {
    testWidgets('Spieler mit Namen, Verfasser nur mit Titel', (tester) async {
      await pump(tester);

      expect(find.text('Blockierte Personen'), findsOneWidget);
      expect(find.text('bert'), findsOneWidget);
      expect(find.text('In deiner Rangliste ausgeblendet'), findsOneWidget);
      expect(find.text('Verfasser von „Der Mönch“'), findsOneWidget);
      expect(find.text('Geschichten ausgeblendet'), findsOneWidget);
    });

    testWidgets('ohne Namen und ohne Titel gibt es einen Ersatz', (
      tester,
    ) async {
      repository.blocked = const <BlockedEntry>[
        BlockedPlayer(blockId: 'b1'),
        BlockedStoryAuthor(blockId: 'b2'),
      ];
      await pump(tester);

      expect(find.text('Person ohne Namen'), findsOneWidget);
      expect(find.text('Verfasser einer Geschichte'), findsOneWidget);
    });

    testWidgets('auf Englisch alles auf Englisch', (tester) async {
      await pump(tester, language: AppLanguage.en);

      expect(find.text('Blocked people'), findsOneWidget);
      expect(find.text('Author of “The monk”'), findsOneWidget);
      expect(find.text('Unblock'), findsNWidgets(2));
      expect(find.bySemanticsLabel('Unblock: bert'), findsOneWidget);
    });

    testWidgets('niemand blockiert', (tester) async {
      repository.blocked = <BlockedEntry>[];
      await pump(tester);

      expect(find.text('Du hast niemanden blockiert.'), findsOneWidget);
    });

    testWidgets('während des Ladens steht das da', (tester) async {
      repository.gate = Completer<void>();
      await pump(tester, settle: false);
      await tester.pump();
      expect(find.text('Lädt …'), findsOneWidget);

      repository.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Lädt …'), findsNothing);
      expect(find.text('bert'), findsOneWidget);
    });

    testWidgets('ohne Netz: Satz und noch einmal versuchen', (tester) async {
      repository.failure = const ModerationFailure(
        ModerationFailureKind.unavailable,
      );
      await pump(tester);
      expect(find.text(unavailable), findsOneWidget);
      expect(find.text('Du hast niemanden blockiert.'), findsNothing);

      repository.failure = null;
      await tester.tap(find.text('Nochmal versuchen'));
      await tester.pumpAndSettle();
      expect(find.text('bert'), findsOneWidget);
    });

    testWidgets('ohne Konto: Hinweis und Anmelden, keine Anfrage', (
      tester,
    ) async {
      await pump(tester, account: null);

      expect(repository.listCalls, 0);
      await tester.tap(find.text('Anmelden'));
      expect(signIns, 1);
    });
  });

  group('Aufheben', () {
    testWidgets('fragt erst, hebt dann auf und sagt es', (tester) async {
      await pump(tester);

      await tester.tap(liftButton('bert'));
      await tester.pumpAndSettle();
      expect(find.text('Block aufheben: bert'), findsOneWidget);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(repository.unblocks, isEmpty);

      await lift(tester, 'bert');
      await tester.pumpAndSettle();

      expect(repository.unblocks.single.$1, 'b1');
      expect(find.text('Der Block ist aufgehoben.'), findsOneWidget);
      expect(reloads, <BlockScope>[BlockScope.player]);
      await tester.tap(find.text('Schließen'));
      await tester.pumpAndSettle();
      expect(find.text('bert'), findsNothing);
      expect(find.text('Verfasser von „Der Mönch“'), findsOneWidget);
    });

    testWidgets(
      'klappt es nicht, bleibt der Eintrag und der Satz ist ehrlich',
      (tester) async {
        await pump(tester);
        repository.failure = const ModerationFailure(
          ModerationFailureKind.unavailable,
        );

        await lift(tester, 'bert');
        await tester.pumpAndSettle();

        expect(find.text(unavailable), findsOneWidget);
        await tester.tap(find.text('Schließen'));
        await tester.pumpAndSettle();
        expect(find.text('bert'), findsOneWidget);
        expect(reloads, isEmpty);

        repository.failure = null;
        await lift(tester, 'bert');
        await tester.pumpAndSettle();
        expect(repository.unblocks, hasLength(2));
        expect(repository.unblocks.first, repository.unblocks.last);
      },
    );

    testWidgets('wer die Seite dabei verlässt, sieht die Inhalte trotzdem '
        'wieder', (tester) async {
      final GoRouter router = await pump(tester);
      repository.gate = Completer<void>();
      await lift(tester, 'Verfasser von „Der Mönch“');
      await tester.pumpAndSettle();

      router.go('/');
      await tester.pumpAndSettle();
      expect(find.byType(BlockedPeoplePage), findsNothing);
      repository.gate!.complete();
      await tester.pumpAndSettle();

      expect(reloads, <BlockScope>[BlockScope.stories]);
      expect(find.text('Der Block ist aufgehoben.'), findsNothing);
    });

    testWidgets('während der Anfrage sind die Knöpfe gesperrt', (tester) async {
      await pump(tester);
      repository.gate = Completer<void>();
      await lift(tester, 'bert');
      await tester.pumpAndSettle();

      expect(
        tester
            .widgetList<OutlinedButton>(find.byType(OutlinedButton))
            .map((OutlinedButton b) => b.enabled),
        everyElement(isFalse),
      );
      repository.gate!.complete();
      await tester.pumpAndSettle();
    });
  });

  group('Barrierefreiheit', () {
    for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
      for (final (Size screen, double scale) in const <(Size, double)>[
        (Size(390, 844), 1),
        (Size(320, 700), 2),
      ]) {
        testWidgets('${mode.name}, ${screen.width.toInt()} breit, '
            'Schrift mal ${scale.toInt()}', (tester) async {
          repository.blocked = const <BlockedEntry>[
            BlockedPlayer(blockId: 'b1', username: 'ein_langer_name_mit_24_z'),
            author,
          ];
          await pump(tester, mode: mode, screen: screen, textScale: scale);

          expect(tester.takeException(), isNull);
          await expectMeetsGuidelines(tester);

          await tester.tap(find.text('Aufheben').first);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await expectMeetsGuidelines(tester);
        });
      }
    }
  });
}
