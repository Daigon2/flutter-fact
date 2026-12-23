import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/data/key_value_creator_draft_store.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_submission_repository.dart';

/// Was mit einem verworfenen Entwurf auf dem Server geschieht (P110, E-295).
void main() {
  const String anna = 'anna';
  const StoryPlace here = StoryPlace(latitude: 48.1, longitude: 11.5);
  const StoryDraft fresh = StoryDraft(place: here, step: StoryStep.write);
  late FakeSubmissionRepository server;
  late InMemoryKeyValueStore device;
  late KeyValueCreatorDraftStore store;
  late ProviderContainer c;
  String? who;

  setUp(() {
    who = anna;
    server = FakeSubmissionRepository();
    device = InMemoryKeyValueStore();
    store = KeyValueCreatorDraftStore(device);
    int n = 0;
    c = ProviderContainer(
      overrides: [
        submissionRepositoryProvider.overrideWithValue(server),
        creatorDraftStoreProvider.overrideWithValue(store),
        creatorOperationIdProvider.overrideWithValue(() => 'op-${n++}'),
        creatorAccountProvider.overrideWith((ref) => who),
      ],
    );
    addTearDown(c.dispose);
  });

  CreatorDraft drafts() => c.read(creatorDraftProvider.notifier);

  Future<void> settle() => pumpEventQueue();

  /// Gespeichert, aber nicht eingereicht: die Nummer [id] auf dem Server.
  Future<void> leaveOnServer({
    StoryRevision? revision,
    SubmissionFailureKind failure = SubmissionFailureKind.invalid,
  }) async {
    await drafts().replace(
      StoryDraft(
        title: 'Titel',
        body: 'x' * 80,
        place: here,
        revision: revision,
      ),
    );
    server.failSubmit = failure;
    await c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de');
    server
      ..failSubmit = null
      ..calls.clear();
  }

  MySubmission row(
    String id,
    SubmissionState state, {
    StorySuccessor? revisedBy,
    bool isReadable = true,
  }) => MySubmission(
    id: id,
    state: state,
    createdAt: DateTime.utc(2026, 12, 22),
    title: id,
    isReadable: isReadable,
    revisedBy: revisedBy,
  );

  Future<List<MySubmission>?> stories() async {
    final sub = c.listen(myStoriesProvider, (_, _) {});
    addTearDown(sub.close);
    await settle();
    return c.read(myStoriesProvider);
  }

  test(
    'wer etwas Neues anfängt, zieht den gespeicherten Entwurf zurück',
    () async {
      await leaveOnServer();
      await drafts().replace(fresh);
      expect(c.read(creatorDraftProvider), fresh);
      await settle();
      expect(server.calls, <String>['status s1', 'withdraw s1']);
      expect(server.stateOf('s1'), SubmissionState.withdrawn);
      expect(c.read(creatorDiscardsProvider.notifier).hasOpen, isFalse);
      expect(store.readDiscarded(anna), isEmpty);
      expect(store.read(anna)?['stage'], 'write');
    },
  );

  test('ein Entwurf nur am Gerät fragt den Server nicht', () async {
    await drafts().edit((StoryDraft d) => d.copyWith(title: 'Titel'));
    await drafts().replace(fresh);
    await settle();
    expect(server.calls, isEmpty);
    expect(c.read(creatorDiscardsProvider), isEmpty);
  });

  test('kam das Einreichen doch an, bleibt die Geschichte bei der '
      'Redaktion', () async {
    await leaveOnServer(failure: SubmissionFailureKind.unavailable);
    expect(server.stateOf('s1'), SubmissionState.submitted);
    await drafts().replace(fresh);
    await settle();
    expect(server.calls, <String>['status s1']);
    expect(server.stateOf('s1'), SubmissionState.submitted);
    expect(c.read(creatorDiscardsProvider), isEmpty);
  });

  test('ohne Netz steht der neue Entwurf sofort, und später geht der alte '
      'weg', () async {
    await leaveOnServer();
    server.isOffline = true;
    await drafts().replace(fresh);
    await settle();
    expect(c.read(creatorDraftProvider), fresh);
    expect(store.readDiscarded(anna), <String>{'s1'});
    expect(server.stateOf('s1'), SubmissionState.draft);

    // Auch nach einem Neustart: das nächste geglückte Laden holt es nach.
    c
      ..invalidate(creatorDiscardsProvider)
      ..invalidate(creatorDraftProvider);
    server
      ..isOffline = false
      ..list = <MySubmission>[row('s1', SubmissionState.draft)];
    await stories();
    expect(server.stateOf('s1'), SubmissionState.withdrawn);
    expect(store.readDiscarded(anna), isEmpty);
    expect(c.read(creatorDraftProvider), fresh);
  });

  test('ging nur die Antwort verloren, ist es beim nächsten Mal '
      'erledigt', () async {
    await leaveOnServer();
    server.failWithdraw = SubmissionFailureKind.unavailable;
    await drafts().replace(fresh);
    await settle();
    expect(store.readDiscarded(anna), <String>{'s1'});
    server.failWithdraw = null;
    await c.read(creatorDiscardsProvider.notifier).flush();
    expect(server.calls, <String>['status s1', 'withdraw s1', 'status s1']);
    expect(store.readDiscarded(anna), isEmpty);
  });

  test('was der Server ablehnt, hält das Nächste nicht auf', () async {
    server
      ..put('a', SubmissionState.draft)
      ..put('b', SubmissionState.draft)
      ..failWithdraw = SubmissionFailureKind.conflict;
    await c.read(creatorDiscardsProvider.notifier).add('a');
    await c.read(creatorDiscardsProvider.notifier).add('b');
    await settle();
    expect(server.calls, <String>[
      'status a',
      'withdraw a',
      'status b',
      'withdraw b',
    ]);
    expect(store.readDiscarded(anna), <String>{'a', 'b'});
  });

  test('Verworfenes und Gelöschtes steht nicht in der Liste, und die alte '
      'Fassung ist wieder frei', () async {
    server
      ..isOffline = false
      ..put('s4', SubmissionState.draft)
      ..failWithdraw = SubmissionFailureKind.conflict
      ..list = <MySubmission>[
        row('s4', SubmissionState.draft),
        row('s5', SubmissionState.withdrawn),
        row(
          's9',
          SubmissionState.rejected,
          revisedBy: (id: 's4', state: SubmissionState.draft),
        ),
        row(
          's8',
          SubmissionState.rejected,
          revisedBy: (id: 's7', state: SubmissionState.submitted),
        ),
      ];
    expect((await stories())!.map((MySubmission s) => s.id), <String>[
      's4',
      's8',
    ]);
    await drafts().discard('s4');
    await settle();
    final List<MySubmission> left = c.read(myStoriesProvider)!;
    expect(left.map((MySubmission s) => s.id), <String>['s9', 's8']);
    expect(left.first.canRevise, isTrue);
    expect(left.last.canRevise, isFalse);
  });

  test('zurückgezogen, aber die Liste ist noch die alte: die Zeile kommt '
      'nicht wieder', () async {
    server
      ..put('s4', SubmissionState.draft)
      ..list = <MySubmission>[
        row('s4', SubmissionState.draft),
        row(
          's9',
          SubmissionState.rejected,
          revisedBy: (id: 's4', state: SubmissionState.draft),
        ),
      ];
    await stories();
    await drafts().discard('s4');
    await settle();
    expect(server.stateOf('s4'), SubmissionState.withdrawn);
    expect(store.readDiscarded(anna), isEmpty);
    final MySubmission left = c.read(myStoriesProvider)!.single;
    expect(left.id, 's9');
    expect(left.canRevise, isTrue);
  });

  test('kam die verworfene Fassung doch bei der Redaktion an, bleibt die alte '
      'vergeben', () async {
    server
      ..put('s4', SubmissionState.submitted)
      ..list = <MySubmission>[
        row('s4', SubmissionState.submitted),
        row(
          's9',
          SubmissionState.rejected,
          revisedBy: (id: 's4', state: SubmissionState.submitted),
        ),
      ];
    await stories();
    await drafts().discard('s4');
    await settle();
    expect(c.read(myStoriesProvider)!.single.id, 's4');
  });

  test('beim Server vor P108 bleibt die Liste, wie sie war', () async {
    server.list = <MySubmission>[
      row('s4', SubmissionState.draft, isReadable: false),
      row('s5', SubmissionState.withdrawn, isReadable: false),
    ];
    final List<MySubmission> shown = (await stories())!;
    expect(shown, hasLength(2));
    expect(shown.first.isUnsent, isFalse);
  });

  test('löschen räumt auch den Entwurf am Gerät ab, aber nur den '
      'eigenen', () async {
    await leaveOnServer();
    server.put('s4', SubmissionState.draft);
    await drafts().discard('s4');
    await settle();
    expect(c.read(creatorDraftProvider).title, 'Titel');
    expect(server.stateOf('s4'), SubmissionState.withdrawn);

    await drafts().discard('s1');
    await settle();
    expect(c.read(creatorDraftProvider), const StoryDraft());
    expect(store.read(anna), isNull);
    expect(server.stateOf('s1'), SubmissionState.withdrawn);
  });

  test('eine verworfene Überarbeitung sperrt die nächste nicht', () async {
    const StoryRevision old = (id: 's9', note: null);
    await leaveOnServer(revision: old);
    server.isOffline = true;
    await drafts().replace(
      StoryDraft(title: 'Neu', body: 'y' * 80, place: here, revision: old),
    );
    await settle();
    server.isOffline = false;
    expect(
      await c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de'),
      isNull,
    );
    expect(server.stateOf('s1'), SubmissionState.withdrawn);
    expect(server.stateOf('s2'), SubmissionState.submitted);
  });

  test('klemmt das Zurückziehen, heißt es „noch einmal“ und nicht „gibt es '
      'schon“', () async {
    const StoryRevision old = (id: 's9', note: null);
    await leaveOnServer(revision: old);
    server.failWithdraw = SubmissionFailureKind.conflict;
    await drafts().replace(
      StoryDraft(title: 'Neu', body: 'y' * 80, place: here, revision: old),
    );
    await settle();
    Future<SubmissionFailureKind?> send() =>
        c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de');
    expect(await send(), SubmissionFailureKind.unavailable);
    expect(c.read(creatorDraftProvider).title, 'Neu');
    server.failWithdraw = null;
    expect(await send(), isNull);
    expect(server.submitted, 1);
  });

  test('nach einem Kontowechsel bleibt das Vorgemerkte beim alten '
      'Konto', () async {
    await leaveOnServer();
    server.isOffline = true;
    await drafts().replace(fresh);
    await settle();
    who = 'bert';
    c.invalidate(creatorAccountProvider);
    server
      ..isOffline = false
      ..calls.clear();
    expect(c.read(creatorDiscardsProvider), isEmpty);
    await c.read(creatorDiscardsProvider.notifier).flush();
    expect(server.calls, isEmpty);
    expect(store.readDiscarded(anna), <String>{'s1'});
    expect(store.readDiscarded('bert'), isEmpty);
  });

  group('E-345: ohne Antwort auf das erste Speichern kennt die App die '
      'Nummer nicht', () {
    /// Der Entwurf liegt auf dem Server, die App weiß es nur nicht.
    Future<void> loseAnswer({StoryRevision? revision}) async {
      await drafts().replace(
        StoryDraft(
          title: 'Titel',
          body: 'x' * 80,
          place: here,
          revision: revision,
        ),
      );
      server.failSave = SubmissionFailureKind.unavailable;
      await c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de');
      server
        ..failSave = null
        ..calls.clear();
      expect(c.read(creatorDraftProvider).attempt!.submissionId, isNull);
      expect(server.stateOf('s1'), SubmissionState.draft);
    }

    bool hasOpen() => c.read(creatorDiscardsProvider.notifier).hasOpen;

    test('dasselbe Speichern noch einmal nennt sie, dann geht der Entwurf '
        'weg', () async {
      await loseAnswer();
      await drafts().replace(fresh);
      expect(c.read(creatorDraftProvider), fresh);
      await settle();
      expect(server.calls, <String>['save op-0', 'status s1', 'withdraw s1']);
      expect(server.created, 1);
      expect(server.stateOf('s1'), SubmissionState.withdrawn);
      expect(hasOpen(), isFalse);
      expect(store.readLostSaves(anna), isEmpty);
    });

    test('ohne Netz wartet das bis nach dem Neustart', () async {
      await loseAnswer();
      server.isOffline = true;
      await drafts().replace(fresh);
      await settle();
      expect(c.read(creatorDraftProvider), fresh);
      expect(store.readLostSaves(anna), hasLength(1));

      c
        ..invalidate(creatorDiscardsProvider)
        ..invalidate(creatorDraftProvider);
      server
        ..isOffline = false
        ..list = <MySubmission>[row('s1', SubmissionState.draft)];
      expect(await stories(), isEmpty);
      expect(server.stateOf('s1'), SubmissionState.withdrawn);
      expect(server.created, 1);
      expect(store.readLostSaves(anna), isEmpty);
    });

    test('scheitert erst das Zurückziehen, beginnt es beim nächsten Mal von '
        'vorn, ohne etwas anzulegen', () async {
      await loseAnswer();
      server.failWithdraw = SubmissionFailureKind.unavailable;
      await drafts().replace(fresh);
      await settle();
      expect(hasOpen(), isTrue);
      server.failWithdraw = null;
      await c.read(creatorDiscardsProvider.notifier).flush();
      expect(server.created, 1);
      expect(server.stateOf('s1'), SubmissionState.withdrawn);
      expect(hasOpen(), isFalse);
    });

    test('beim anderen Konto geschieht nichts', () async {
      await loseAnswer();
      server.isOffline = true;
      await drafts().replace(fresh);
      await settle();
      who = 'bert';
      c.invalidate(creatorAccountProvider);
      server
        ..isOffline = false
        ..calls.clear();
      await c.read(creatorDiscardsProvider.notifier).flush();
      expect(server.calls, isEmpty);
      expect(store.readLostSaves('bert'), isEmpty);
      expect(store.readLostSaves(anna), hasLength(1));
    });

    test(
      'kam das Speichern nie an, bleibt am Ende auch nichts liegen',
      () async {
        await drafts().replace(
          StoryDraft(title: 'Titel', body: 'x' * 80, place: here),
        );
        server.isOffline = true;
        await c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de');
        server.isOffline = false;
        await drafts().replace(fresh);
        await settle();
        expect(server.stateOf('s1'), SubmissionState.withdrawn);
        expect(server.submitted, 0);
        expect(hasOpen(), isFalse);
      },
    );

    test('lehnt der Server das alte Speichern ab, ist es erledigt', () async {
      await drafts().replace(
        StoryDraft(title: 'Titel', body: 'x' * 80, place: here),
      );
      server.isOffline = true;
      await c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de');
      server
        ..isOffline = false
        ..failSave = SubmissionFailureKind.invalid;
      await drafts().replace(fresh);
      await settle();
      expect(server.created, 0);
      expect(hasOpen(), isFalse);
    });

    test('wer genau diesen Entwurf aus der Liste weiterschreibt, behält '
        'ihn', () async {
      await loseAnswer();
      await drafts().replace(
        StoryDraft(
          title: 'Titel',
          body: 'x' * 80,
          place: here,
          attempt: const SubmissionAttempt(
            payload: '{}',
            saveOperation: 'neu',
            submitOperation: 'neu-2',
            submissionId: 's1',
            version: 1,
            isSaved: true,
          ),
        ),
      );
      await settle();
      expect(server.stateOf('s1'), SubmissionState.draft);
      expect(hasOpen(), isFalse);
      expect(c.read(creatorDiscardsProvider), isEmpty);
    });

    test('hat ihn jemand anderswo weitergeschrieben, bleibt er auch', () async {
      await loseAnswer();
      server.put('s1', SubmissionState.draft, version: 2);
      await drafts().replace(fresh);
      await settle();
      expect(server.stateOf('s1'), SubmissionState.draft);
      expect(hasOpen(), isFalse);
      expect(c.read(creatorDiscardsProvider), isEmpty);
    });

    test('eine verworfene Überarbeitung sperrt die nächste nicht', () async {
      const StoryRevision old = (id: 's9', note: null);
      await loseAnswer(revision: old);
      server.isOffline = true;
      await drafts().replace(
        StoryDraft(title: 'Neu', body: 'y' * 80, place: here, revision: old),
      );
      await settle();
      server.isOffline = false;
      expect(
        await c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de'),
        isNull,
      );
      expect(server.stateOf('s1'), SubmissionState.withdrawn);
      expect(server.stateOf('s2'), SubmissionState.submitted);
    });

    test('ein kaputter Eintrag am Gerät heißt: nichts vorgemerkt', () async {
      for (final String raw in <String>[
        'kein JSON',
        '{"a":1}',
        '["s1",{"operation":1,"payload":"{}"},{"operation":"a"}]',
      ]) {
        await device.writeString(
          KeyValueCreatorDraftStore.lostSavesKeyFor(anna),
          raw,
        );
        expect(store.readLostSaves(anna), isEmpty, reason: raw);
      }
    });
  });

  test('ein kaputter Eintrag am Gerät heißt: nichts vorgemerkt', () async {
    for (final String raw in <String>['kein JSON', '{"a":1}', '[1,null]']) {
      await device.writeString(
        KeyValueCreatorDraftStore.discardedKeyFor(anna),
        raw,
      );
      expect(store.readDiscarded(anna), isEmpty, reason: raw);
    }
  });
}
