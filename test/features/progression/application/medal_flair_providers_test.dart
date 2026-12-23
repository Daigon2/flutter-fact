import 'package:fact_app/features/progression/application/medal_flair_providers.dart';
import 'package:fact_app/features/progression/application/medal_providers.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/progression/domain/entities/medal_board.dart';
import 'package:fact_app/features/progression/domain/medal_rank_up.dart';
import 'package:fact_app/features/progression/domain/medal_showcase.dart';
import 'package:fact_app/features/progression/domain/repositories/medal_seen_store.dart';
import 'package:fact_app/features/progression/domain/repositories/showcase_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_medal_repository.dart';
import '../fake_showcase_repository.dart';

/// Vitrine und Aufstiegs-Hinweis (P62).
void main() {
  late FakeMedalRepository medals;
  late FakeShowcaseRepository showcases;
  late InMemoryMedalSeenStore seen;
  late ProviderContainer container;
  String? account;

  setUp(() {
    account = 'a';
    medals = FakeMedalRepository()
      ..boards['a'] = medalBoardWith()
      ..boards['b'] = medalBoardWith(tier: MedalTier.gold);
    showcases = FakeShowcaseRepository();
    seen = InMemoryMedalSeenStore();
    container = ProviderContainer(
      overrides: [
        medalRepositoryProvider.overrideWithValue(medals),
        showcaseRepositoryProvider.overrideWithValue(showcases),
        medalSeenStoreProvider.overrideWithValue(seen),
        progressionAccountProvider.overrideWith((ref) => account),
      ],
      retry: (int count, Object error) => null,
    );
    addTearDown(container.dispose);
  });

  group('Aufstiegs-Hinweis', () {
    Future<List<MedalRankUp>> settle() async {
      final ProviderSubscription<List<MedalRankUp>> sub = container.listen(
        medalRankUpProvider,
        (_, _) {},
      );
      addTearDown(sub.close);
      await container.read(myMedalsProvider(account!).future);
      await Future<void>.delayed(Duration.zero);
      return container.read(medalRankUpProvider);
    }

    test('der erste Stand kommt still, danach meldet sich der Aufstieg '
        'genau einmal', () async {
      expect(await settle(), isEmpty);
      expect(seen.read('a'), <String, int>{'medal:collector': 0});

      medals.boards['a'] = medalBoardWith(tier: MedalTier.silver);
      container.invalidate(myMedalsProvider('a'));
      expect(await settle(), const <MedalRankUp>[
        MedalRankUp(
          kind: MedalRankUpKind.medal,
          key: 'collector',
          tier: MedalTier.silver,
        ),
      ]);

      container.read(medalRankUpProvider.notifier).dismiss();
      container.invalidate(myMedalsProvider('a'));
      expect(await settle(), isEmpty);
      expect(seen.read('a'), <String, int>{'medal:collector': 1});
    });

    test('ein Gast bekommt nichts und fragt nicht', () async {
      account = null;
      container.invalidate(progressionAccountProvider);
      expect(container.read(medalRankUpProvider), isEmpty);
      expect(medals.calls, isEmpty);
    });

    test(
      'der Merkzettel gehört dem Konto, ein Wechsel leert die Meldungen',
      () async {
        await seen.write('a', const <String, int>{});
        expect(await settle(), hasLength(1));

        account = 'b';
        container.invalidate(progressionAccountProvider);
        expect(container.read(medalRankUpProvider), isEmpty);
        expect(await settle(), isEmpty);
        expect(seen.read('b'), <String, int>{'medal:collector': 2});
      },
    );
  });

  group('Vitrine', () {
    test('wählt und nimmt heraus, mit dem gelesenen Stand', () async {
      final notifier = container.read(myShowcaseProvider('a').notifier);
      await container.read(myShowcaseProvider('a').future);

      await notifier.toggle('collector');
      expect(showcases.writes.single, ('collector', true, 0));
      expect(
        container.read(myShowcaseProvider('a')).value?.showcase.keys,
        <String>['collector'],
      );

      await notifier.toggle('collector');
      expect(showcases.writes.last, ('collector', false, 1));
      expect(
        container.read(myShowcaseProvider('a')).value?.showcase.keys,
        isEmpty,
      );
    });

    test(
      'voll heißt: nichts kommt mehr dazu, und es wird nicht gefragt',
      () async {
        showcases.byAccount['a'] = const MedalShowcase(
          keys: <String>['x', 'y', 'z'],
          version: 7,
        );
        await container.read(myShowcaseProvider('a').future);
        await container
            .read(myShowcaseProvider('a').notifier)
            .toggle('collector');
        expect(showcases.writes, isEmpty);
      },
    );

    // P115, am Emulator gesehen: Kauf und Anziehen im Kiosk zählen denselben
    // Stand hoch, danach scheiterte der erste Tipp in der Vitrine immer.
    test(
      'zählt der Kiosk den Stand hoch, geht der erste Tipp trotzdem',
      () async {
        showcases.byAccount['a'] = const MedalShowcase(
          keys: <String>['nightowl'],
          version: 1,
        );
        await container.read(myShowcaseProvider('a').future);
        showcases.byAccount['a'] = const MedalShowcase(
          keys: <String>['nightowl'],
          version: 3,
        );

        await container
            .read(myShowcaseProvider('a').notifier)
            .toggle('collector');

        final ShowcaseState? state = container
            .read(myShowcaseProvider('a'))
            .value;
        expect(state?.failed, isFalse);
        expect(state?.showcase.keys, <String>['nightowl', 'collector']);
        expect(showcases.writes, <(String, bool, int)>[
          ('collector', true, 1),
          ('collector', true, 3),
        ]);
      },
    );

    test('hat ein anderes Gerät die Vitrine geändert, wird nicht '
        'überschrieben', () async {
      await container.read(myShowcaseProvider('a').future);
      showcases.byAccount['a'] = const MedalShowcase(
        keys: <String>['nightowl'],
        version: 1,
      );

      await container
          .read(myShowcaseProvider('a').notifier)
          .toggle('collector');

      final ShowcaseState? state = container
          .read(myShowcaseProvider('a'))
          .value;
      expect(state?.failed, isTrue);
      expect(state?.showcase.keys, <String>['nightowl']);
      expect(showcases.writes, hasLength(1));
    });

    test('scheitert das Speichern, gilt der Stand des Servers und ein Hinweis '
        'steht da', () async {
      await container.read(myShowcaseProvider('a').future);
      showcases
        ..failWrite = const ShowcaseUnavailable('conflict')
        ..byAccount['a'] = const MedalShowcase(
          keys: <String>['nightowl'],
          version: 9,
        );
      await container
          .read(myShowcaseProvider('a').notifier)
          .toggle('collector');
      final ShowcaseState? state = container
          .read(myShowcaseProvider('a'))
          .value;
      expect(state?.failed, isTrue);
      expect(state?.saving, isFalse);
      expect(state?.showcase.keys, <String>['nightowl']);
    });
  });
}
