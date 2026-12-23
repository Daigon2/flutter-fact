import 'dart:async';

import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_submission_repository.dart';

/// „Meine Geschichten“: was darin steht und wann die Liste neu lädt (P118).
void main() {
  const String anna = 'anna';
  late FakeSubmissionRepository server;
  late DateTime now;
  late List<String> decided;
  String? who;

  setUp(() {
    who = anna;
    now = DateTime.utc(2026, 12, 23, 12);
    decided = <String>[];
    server = FakeSubmissionRepository();
  });

  MySubmission row(
    String id,
    SubmissionState state, {
    StorySuccessor? revisedBy,
  }) => MySubmission(
    id: id,
    state: state,
    createdAt: DateTime.utc(2026, 12, 22),
    title: id,
    isReadable: true,
    place: const StoryPlace(latitude: 48.1, longitude: 11.5),
    revisedBy: revisedBy,
  );

  ProviderContainer container() {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        submissionRepositoryProvider.overrideWithValue(server),
        creatorClockProvider.overrideWithValue(() => now),
        creatorAccountProvider.overrideWith((ref) => who),
        storyDecidedProvider.overrideWithValue(decided.add),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  /// Das Reisebuch steht da, die Karte auf Wunsch auch.
  Future<ProviderContainer> book({bool hasMap = false}) async {
    final ProviderContainer c = container()
      ..listen(myStoriesProvider, (_, _) {});
    if (hasMap) {
      c.listen(storiesOnMapProvider, (_, _) {});
    }
    await pumpEventQueue();
    return c;
  }

  List<String> shown(ProviderContainer c) => <String>[
    for (final MySubmission story in c.read(myStoriesProvider)!)
      '${story.id} ${story.state.name}',
  ];

  group('E-334: von einer Geschichte steht nur die neueste Fassung da', () {
    for (final SubmissionState state in <SubmissionState>[
      SubmissionState.draft,
      SubmissionState.submitted,
      SubmissionState.approved,
      SubmissionState.rejected,
    ]) {
      test('ist die neue ${state.name}, fehlt die alte', () async {
        server.list = <MySubmission>[
          row('neu', state),
          row(
            'alt',
            SubmissionState.rejected,
            revisedBy: (id: 'neu', state: state),
          ),
          row('andere', SubmissionState.rejected),
        ];
        expect(shown(await book()), <String>[
          'neu ${state.name}',
          'andere rejected',
        ]);
      });
    }

    test('auch über mehrere Runden', () async {
      server.list = <MySubmission>[
        row('c', SubmissionState.submitted),
        row(
          'b',
          SubmissionState.rejected,
          revisedBy: (id: 'c', state: SubmissionState.submitted),
        ),
        row(
          'a',
          SubmissionState.rejected,
          revisedBy: (id: 'b', state: SubmissionState.rejected),
        ),
      ];
      expect(shown(await book()), <String>['c submitted']);
    });

    test('ist die neue zurückgezogen, steht die alte wieder da und lässt '
        'sich überarbeiten', () async {
      // Der Server nennt eine zurückgezogene Fassung nicht.
      server.list = <MySubmission>[
        row('neu', SubmissionState.withdrawn),
        row('alt', SubmissionState.rejected),
      ];
      final ProviderContainer c = await book();
      expect(shown(c), <String>['alt rejected']);
      expect(c.read(myStoriesProvider)!.single.canRevise, isTrue);
    });

    test('ist die neue am Gerät verworfen, ebenso, auch ohne Netz', () async {
      server
        ..put('neu', SubmissionState.draft)
        ..list = <MySubmission>[
          row('neu', SubmissionState.draft),
          row(
            'alt',
            SubmissionState.rejected,
            revisedBy: (id: 'neu', state: SubmissionState.draft),
          ),
        ];
      final ProviderContainer c = await book();
      expect(shown(c), <String>['neu draft']);
      server.isOffline = true;
      await c.read(creatorDraftProvider.notifier).discard('neu');
      await pumpEventQueue();
      expect(shown(c), <String>['alt rejected']);
      expect(c.read(myStoriesProvider)!.single.canRevise, isTrue);
    });

    test('fehlt die neue in der Liste, bleibt die alte stehen: nichts '
        'verschwindet ganz', () async {
      server.list = <MySubmission>[
        row(
          'alt',
          SubmissionState.rejected,
          revisedBy: (id: 'neu', state: SubmissionState.submitted),
        ),
      ];
      expect(shown(await book()), <String>['alt rejected']);
    });
  });

  group('E-333: das Reisebuch geht auf', () {
    test('die Liste lädt nach, und solange steht die alte da', () async {
      server.list = <MySubmission>[row('a', SubmissionState.submitted)];
      final ProviderContainer c = await book();
      expect(server.mineLoads, 1);

      server.list = <MySubmission>[row('a', SubmissionState.approved)];
      now = now.add(MyStoriesRefresh.pause);
      c.read(myStoriesRefreshProvider).onOpen();
      expect(shown(c), <String>['a submitted']);
      await pumpEventQueue();
      expect(shown(c), <String>['a approved']);
      expect(server.mineLoads, 2);
    });

    test('wer hin und her tippt, fragt nicht jedes Mal', () async {
      server.list = <MySubmission>[row('a', SubmissionState.submitted)];
      final ProviderContainer c = await book();
      for (int i = 0; i < 20; i++) {
        c.read(myStoriesRefreshProvider).onOpen();
        await pumpEventQueue();
      }
      expect(server.mineLoads, 1);
      now = now.add(MyStoriesRefresh.pause);
      for (int i = 0; i < 20; i++) {
        c.read(myStoriesRefreshProvider).onOpen();
      }
      await pumpEventQueue();
      expect(server.mineLoads, 2);
    });

    test('scheitert das Nachladen, bleibt die Liste stehen', () async {
      server.list = <MySubmission>[row('a', SubmissionState.submitted)];
      final ProviderContainer c = await book();
      server.isOffline = true;
      now = now.add(MyStoriesRefresh.pause);
      c.read(myStoriesRefreshProvider).onOpen();
      await pumpEventQueue();
      expect(shown(c), <String>['a submitted']);
    });

    test('ein Gast fragt nichts', () async {
      who = null;
      final ProviderContainer c = await book();
      now = now.add(const Duration(hours: 1));
      c.read(myStoriesRefreshProvider).onOpen();
      await pumpEventQueue();
      expect(server.mineLoads, 0);
    });

    test('weiß die Liste mehr als die Karte, lädt auch die Karte einmal '
        'nach, und die Coins kommen an', () async {
      server.list = <MySubmission>[
        row('a', SubmissionState.submitted),
        row('b', SubmissionState.submitted),
      ];
      final ProviderContainer c = await book(hasMap: true);
      expect((server.waitingLoads, server.mineLoads), (1, 1));

      server.list = <MySubmission>[
        row('a', SubmissionState.approved),
        row('b', SubmissionState.submitted),
      ];
      now = now.add(MyStoriesRefresh.pause);
      c.read(myStoriesRefreshProvider).onOpen();
      await pumpEventQueue();
      expect(c.read(storiesOnMapProvider).single.id, 'b');
      expect((server.waitingLoads, server.mineLoads), (2, 2));
      expect(decided, <String>[anna]);
    });

    test('hat sich nichts geändert, fragt die Karte nicht', () async {
      server.list = <MySubmission>[row('a', SubmissionState.submitted)];
      final ProviderContainer c = await book(hasMap: true);
      now = now.add(MyStoriesRefresh.pause);
      c.read(myStoriesRefreshProvider).onOpen();
      await pumpEventQueue();
      expect((server.waitingLoads, server.mineLoads), (1, 2));
    });
  });

  group('E-333: die Seite einer Geschichte weiß es schon', () {
    MyStory story(
      String id,
      SubmissionState state, {
      StorySuccessor? revisedBy,
    }) => MyStory(
      id: id,
      state: state,
      title: id,
      body: 'x' * 80,
      revisedBy: revisedBy,
    );

    Future<void> read(ProviderContainer c, String id) async {
      final sub = c.listen(myStoryProvider((account: anna, id: id)), (_, _) {});
      await pumpEventQueue();
      sub.close();
      await pumpEventQueue();
    }

    test('steht dort ein anderer Stand, lädt die Liste nach', () async {
      server.list = <MySubmission>[row('a', SubmissionState.submitted)];
      final ProviderContainer c = await book();
      server
        ..list = <MySubmission>[row('a', SubmissionState.approved)]
        ..stories['a'] = story('a', SubmissionState.approved);
      await read(c, 'a');
      expect(shown(c), <String>['a approved']);
      expect(server.mineLoads, 2);
    });

    test('gibt es dort schon eine neue Fassung, auch', () async {
      const StorySuccessor next = (id: 'b', state: SubmissionState.submitted);
      server.list = <MySubmission>[row('a', SubmissionState.rejected)];
      final ProviderContainer c = await book();
      server
        ..list = <MySubmission>[
          row('b', SubmissionState.submitted),
          row('a', SubmissionState.rejected, revisedBy: next),
        ]
        ..stories['a'] = story('a', SubmissionState.rejected, revisedBy: next);
      await read(c, 'a');
      expect(shown(c), <String>['b submitted']);
    });

    test('derselbe Stand fragt nichts', () async {
      server
        ..list = <MySubmission>[row('a', SubmissionState.submitted)]
        ..stories['a'] = story('a', SubmissionState.submitted);
      final ProviderContainer c = await book();
      await read(c, 'a');
      expect(server.mineLoads, 1);
    });

    test(
      'bleibt die Liste trotzdem alt, fragt die App nicht im Kreis',
      () async {
        server
          ..list = <MySubmission>[row('a', SubmissionState.submitted)]
          ..stories['a'] = story('a', SubmissionState.approved);
        final ProviderContainer c = await book();
        await read(c, 'a');
        expect(server.mineLoads, 2);
      },
    );

    test('ohne offene Liste lädt sie auch keiner', () async {
      server.stories['a'] = story('a', SubmissionState.approved);
      final ProviderContainer c = container();
      await read(c, 'a');
      expect(server.mineLoads, 0);
    });
  });
}
