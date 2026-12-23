import 'package:fact_app/app/moderation/moderation_composition.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/language_preference_store.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/app_theme.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/application/fact_speech_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/moderation/application/moderation_providers.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:fact_app/features/moderation/presentation/moderation_actions.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../features/moderation/fake_moderation_repository.dart';

/// Nach einem Block laden auch die archivierten Fakten neu (P111). Dort steht
/// `author_name` genauso wie in `public.facts`, und beide Listen lassen
/// blockierte Geschichten weg.
void main() {
  const Fact story = Fact(
    id: FactId(1),
    content: FactText(title: 'Die Nachbarin'),
    isUserCreated: true,
  );
  const RankedPlayer bert = RankedPlayer(
    handle: 'h',
    username: 'bert',
    score: 5,
    rank: 1,
  );

  late int archivedLoads;
  late int publishedLoads;
  late ProviderContainer container;

  setUp(() {
    archivedLoads = 0;
    publishedLoads = 0;
    container = ProviderContainer(
      overrides: [
        languagePreferenceStoreProvider.overrideWithValue(
          InMemoryLanguagePreferenceStore(AppLanguage.de),
        ),
        moderationRepositoryProvider.overrideWithValue(
          FakeModerationRepository(),
        ),
        moderationReloadProvider.overrideWith(reloadHiddenByBlock),
        allFactsProvider.overrideWith((ref) async {
          publishedLoads++;
          return const <Fact>[];
        }),
        myArchivedFactsProvider.overrideWith((ref) async {
          archivedLoads++;
          return const <Fact>[];
        }),
      ],
    );
    addTearDown(container.dispose);
  });

  for (final BlockScope scope in BlockScope.values) {
    test('beim Block und beim Aufheben, ${scope.name}', () async {
      container.listen(travelBookFactsProvider, (_, _) {});
      await container.read(travelBookFactsProvider.future);
      expect((publishedLoads, archivedLoads), (1, 1));
      container.read(moderationReloadProvider)(scope);
      await container.read(travelBookFactsProvider.future);
      expect((publishedLoads, archivedLoads), (2, 2));
    });
  }

  for (final (String name, Widget Function(BuildContext, WidgetRef) actions)
      in <(String, Widget Function(BuildContext, WidgetRef))>[
        (
          'an der Akte',
          (BuildContext context, WidgetRef ref) => storyModerationActions(
            context,
            ref,
            story,
            account: 'a',
            onSignIn: () {},
          )!,
        ),
        (
          'im Leser',
          (_, WidgetRef ref) => readerStoryModerationActions(
            ref,
            story,
            account: 'a',
            onSignIn: () {},
          )!,
        ),
        (
          'auf der Spielerkarte',
          (BuildContext context, WidgetRef ref) =>
              playerModerationActions(context, ref, bert, onSignIn: () {}),
        ),
      ]) {
    testWidgets('nach einem Block $name', (WidgetTester tester) async {
      container.listen(travelBookFactsProvider, (_, _) {});
      final GoRouter router = GoRouter(
        initialLocation: '/davor',
        routes: <RouteBase>[
          GoRoute(path: '/davor', builder: (_, _) => const Text('davor')),
          GoRoute(
            path: '/seite',
            builder: (_, _) => Scaffold(
              body: Consumer(
                builder: (BuildContext context, WidgetRef ref, _) =>
                    actions(context, ref),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            theme: FactTheme.light(),
            routerConfig: router,
          ),
        ),
      );
      router.push<void>('/seite').ignore();
      await tester.pumpAndSettle();
      expect((publishedLoads, archivedLoads), (1, 1));
      await container
          .read(factSpeechProvider.notifier)
          .read(story, whole: true);
      tester
          .widget<ModerationActions>(find.byType(ModerationActions))
          .onBlocked!();
      await tester.pumpAndSettle();
      expect((publishedLoads, archivedLoads), (2, 2));
      // P131b: und niemand liest seine Geschichte weiter vor.
      expect(container.read(factSpeechProvider).isOpen, isFalse);
    });
  }
}
