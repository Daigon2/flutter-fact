import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:fact_app/features/moderation/presentation/pages/blocked_people_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../fake_moderation_repository.dart';

/// Melden und Blockieren an einem Kommentar (P129d, D6 bis D8).
void main() {
  late FakeModerationRepository repository;
  setUp(() => repository = FakeModerationRepository());

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool withComments = true,
  }) async {
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) =>
              Scaffold(body: child),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            InMemoryLanguagePreferenceStore(AppLanguage.de),
          ),
          moderationRepositoryProvider.overrideWithValue(repository),
          moderationAccountProvider.overrideWithValue('anna'),
          moderationCoversCommentsProvider.overrideWithValue(withComments),
        ],
        child: MaterialApp.router(
          theme: FactTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ModerationActions actions({String? name}) => ModerationActions(
    target: const CommentTarget('c1'),
    onSignIn: () {},
    playerName: name,
  );

  Future<void> tapOn(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  test('„Das stimmt nicht“ gibt es nur für eine Geschichte (E-657)', () {
    expect(
      ReportReason.forTarget(
        const StoryTarget(7),
      ).map((ReportReason reason) => reason.wireName),
      contains('incorrect'),
    );
    expect(
      ReportReason.forTarget(
        const PlayerTarget('h'),
      ).map((ReportReason reason) => reason.wireName),
      isNot(contains('incorrect')),
    );
  });

  test(
    'ein Kommentar blendet die Person aus und nimmt jeden anderen Grund',
    () {
      const CommentTarget target = CommentTarget('c1');
      expect(target.scope, BlockScope.player);
      expect((target.wireType, target.wireId), ('comment', 'c1'));
      expect(ReportReason.forTarget(target), <ReportReason>[
        for (final ReportReason reason in ReportReason.values)
          if (!<String>{
            'incorrect',
            'depicts_me',
            'my_photo',
          }.contains(reason.wireName))
            reason,
      ]);
    },
  );

  testWidgets('melden: Blatt mit Titel, Grund, Dank', (
    WidgetTester tester,
  ) async {
    await pump(tester, actions(name: 'bert'));
    await tapOn(tester, ModerationActions.reportButtonKey);
    expect(find.text('Kommentar melden'), findsOneWidget);
    await tapOn(tester, const Key('moderation-reason-spam'));
    await tapOn(tester, ModerationActions.sendButtonKey);
    expect(repository.reports.single.$1, const CommentTarget('c1'));
    expect(
      find.text('Danke für deine Meldung. Wir sehen sie uns an.'),
      findsOneWidget,
    );
  });

  testWidgets('inzwischen entfernt: „gibt es nicht mehr“ (D8)', (
    WidgetTester tester,
  ) async {
    repository.failure = const ModerationFailure(
      ModerationFailureKind.targetGone,
    );
    await pump(tester, actions(name: 'bert'));
    await tapOn(tester, ModerationActions.reportButtonKey);
    await tapOn(tester, const Key('moderation-reason-spam'));
    await tapOn(tester, ModerationActions.sendButtonKey);
    expect(find.text('Das gibt es nicht mehr.'), findsOneWidget);
  });

  testWidgets('blockieren sagt, dass auch die Kommentare verschwinden', (
    WidgetTester tester,
  ) async {
    await pump(tester, actions(name: 'bert'));
    await tapOn(tester, ModerationActions.blockButtonKey);
    expect(find.text('bert blockieren?'), findsOneWidget);
    expect(
      find.textContaining('Du siehst keine Kommentare von bert mehr'),
      findsOneWidget,
    );
    await tapOn(tester, ModerationActions.confirmBlockKey);
    expect(repository.blocks.single, const CommentTarget('c1'));
    expect(find.textContaining('bert ist blockiert.'), findsOneWidget);
  });

  testWidgets('ohne Namen bleibt kein Loch im Satz', (
    WidgetTester tester,
  ) async {
    await pump(tester, actions());
    await tapOn(tester, ModerationActions.blockButtonKey);
    expect(find.text('Person blockieren?'), findsOneWidget);
    expect(
      find.textContaining('Du siehst keine Kommentare dieser Person mehr'),
      findsOneWidget,
    );
    await tapOn(tester, ModerationActions.confirmBlockKey);
    expect(find.textContaining('Die Person ist blockiert.'), findsOneWidget);
  });

  testWidgets('Rangliste und Liste der Blocks nennen die Kommentare nur, wenn '
      'es welche gibt', (WidgetTester tester) async {
    repository.blocked = const <BlockedEntry>[
      BlockedPlayer(blockId: 'b1', username: 'bert'),
    ];
    for (final bool withComments in <bool>[true, false]) {
      final Matcher shown = withComments ? findsOneWidget : findsNothing;
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        ModerationActions(
          target: const PlayerTarget('h'),
          onSignIn: () {},
          playerName: 'bert',
        ),
        withComments: withComments,
      );
      await tapOn(tester, ModerationActions.blockButtonKey);
      expect(find.textContaining('Kommentare'), shown);

      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        BlockedPeoplePage(onClose: () {}, onSignIn: () {}),
        withComments: withComments,
      );
      expect(find.text('In Rangliste und Kommentaren ausgeblendet'), shown);
      await tester.tap(find.text('Aufheben'));
      await tester.pumpAndSettle();
      expect(find.textContaining('und auch ihre Kommentare'), shown);
    }
  });
}
