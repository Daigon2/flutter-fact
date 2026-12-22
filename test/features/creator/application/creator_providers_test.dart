import 'dart:async';
import 'dart:convert';

import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_submission_repository.dart';

/// Entwurf je Konto und Einreichen ohne Doppel (P66).
void main() {
  const String anna = 'anna';
  late FakeSubmissionRepository server;
  late InMemoryCreatorDraftStore store;
  String? who = anna;

  ProviderContainer container() {
    server = FakeSubmissionRepository();
    store = InMemoryCreatorDraftStore();
    int n = 0;
    final ProviderContainer c = ProviderContainer(
      overrides: [
        submissionRepositoryProvider.overrideWithValue(server),
        creatorDraftStoreProvider.overrideWithValue(store),
        creatorOperationIdProvider.overrideWithValue(() => 'op-${n++}'),
        creatorCityAtProvider.overrideWithValue(
          (double lat, double lng) =>
              lat > 40 ? (cityId: 'muc', name: 'München') : null,
        ),
        creatorAccountProvider.overrideWith((ref) => who),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => who = anna);

  Future<void> fill(ProviderContainer c) => c
      .read(creatorDraftProvider.notifier)
      .edit(
        (StoryDraft d) =>
            d.copyWith(title: 'Titel', body: 'x' * 80, categoryId: 'hist'),
      );

  const StoryPlace here = StoryPlace(latitude: 48.1, longitude: 11.5);

  Future<SubmissionFailureKind?> send(
    ProviderContainer c, {
    StoryPlace? own = here,
  }) => c
      .read(creatorSubmitProvider.notifier)
      .submit(ownPlace: own, languageCode: 'de');

  Future<void> choose(ProviderContainer c, StoryPlace? place) => c
      .read(creatorDraftProvider.notifier)
      .edit(
        (StoryDraft d) => place == null
            ? d.copyWith(clearPlace: true)
            : d.copyWith(place: place),
      );

  Map<String, Object?> sent(int index) =>
      jsonDecode(server.payloads[index]) as Map<String, Object?>;

  test('Entwurf liegt je Konto am Gerät, ein leerer wird entfernt', () async {
    final ProviderContainer c = container();
    await fill(c);
    expect(store.read(anna)?['title'], 'Titel');
    await c.read(creatorDraftProvider.notifier).edit((_) => const StoryDraft());
    expect(store.read(anna), isNull);
  });

  test('ein Gast hat keinen Entwurf und schreibt nichts', () async {
    who = null;
    final ProviderContainer c = container();
    await fill(c);
    expect(c.read(creatorDraftProvider), const StoryDraft());
    expect(await send(c), SubmissionFailureKind.account);
    expect(server.calls, isEmpty);
  });

  test('speichert, reicht ein und räumt den Entwurf ab', () async {
    final ProviderContainer c = container();
    await fill(c);
    expect(await send(c), isNull);
    expect(server.calls, <String>['save op-0', 'submit op-1']);
    final Map<String, Object?> payload =
        jsonDecode(server.payloads.single) as Map<String, Object?>;
    expect(payload['city_id'], 'muc');
    expect(server.versionsSent, <int>[0, 1]);
    expect(c.read(creatorDraftProvider), const StoryDraft());
    expect(store.read(anna), isNull);
    expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.done);
  });

  test('Netzfehler nach dem Speichern: erneut nur einreichen, gleiche '
      'Kennung', () async {
    final ProviderContainer c = container();
    await fill(c);
    server.failSubmit = SubmissionFailureKind.unavailable;
    expect(await send(c), SubmissionFailureKind.unavailable);
    expect(store.read(anna)?['attempt'], isNotNull);
    expect(c.read(creatorDraftProvider).attempt?.isSaved, isTrue);
    server.failSubmit = null;
    expect(await send(c), isNull);
    expect(server.calls, <String>['save op-0', 'submit op-1', 'submit op-1']);
    expect(server.created, 1);
  });

  test('Netzfehler beim Speichern: erneut mit derselben Kennung', () async {
    final ProviderContainer c = container();
    await fill(c);
    server.failSave = SubmissionFailureKind.unavailable;
    await send(c);
    server.failSave = null;
    await send(c);
    expect(server.calls.where((s) => s.startsWith('save')), <String>[
      'save op-0',
      'save op-0',
    ]);
    expect(server.created, 1);
  });

  test(
    'geänderter Text nach dem Speichern ändert dieselbe Einreichung',
    () async {
      final ProviderContainer c = container();
      await fill(c);
      server.failSubmit = SubmissionFailureKind.unavailable;
      await send(c);
      server.failSubmit = null;
      await c
          .read(creatorDraftProvider.notifier)
          .edit((StoryDraft d) => d.copyWith(title: 'Neu'));
      await send(c);
      expect(server.calls, <String>[
        'save op-0',
        'submit op-1',
        'save op-2',
        'submit op-3',
      ]);
      expect(server.idsSent, <String?>[null, 's1', 's1', 's1']);
      expect(server.created, 1);
    },
  );

  group('gewählter Ort (P99)', () {
    const StoryPlace village = StoryPlace(latitude: 39.5, longitude: 2.7);

    test('geht statt des eigenen Standorts hinaus, ohne Stadt ohne '
        'city_id', () async {
      final ProviderContainer c = container();
      await fill(c);
      await choose(c, village);
      expect(await send(c), isNull);
      expect(sent(0)['latitude'], 39.5);
      expect(sent(0)['longitude'], 2.7);
      expect(sent(0).containsKey('city_id'), isFalse);
      expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.done);
    });

    test('reicht auch ganz ohne eigenen Standort', () async {
      final ProviderContainer c = container();
      await fill(c);
      expect(await send(c, own: null), SubmissionFailureKind.invalid);
      expect(server.calls, isEmpty);
      await choose(c, village);
      expect(await send(c, own: null), isNull);
      expect(server.created, 1);
    });

    test('liegt im Gerätespeicher und ist nach einem Neustart da', () async {
      final ProviderContainer c = container();
      await choose(c, village);
      expect(store.read(anna)?['place'], <String, Object?>{
        'latitude': 39.5,
        'longitude': 2.7,
      });
      c.invalidate(creatorDraftProvider);
      expect(c.read(creatorDraftProvider).place, village);
      await choose(c, null);
      expect(store.read(anna), isNull);
    });

    test('nach dem Speichern geändert: neue Kennungen, dieselbe '
        'Einreichung', () async {
      final ProviderContainer c = container();
      await fill(c);
      server.failSubmit = SubmissionFailureKind.unavailable;
      await send(c);
      server.failSubmit = null;
      await choose(c, village);
      expect(await send(c), isNull);
      expect(server.calls, <String>[
        'save op-0',
        'submit op-1',
        'save op-2',
        'submit op-3',
      ]);
      expect(server.idsSent, <String?>[null, 's1', 's1', 's1']);
      expect(server.created, 1);
      expect(sent(1)['latitude'], 39.5);
    });

    test('unverändert nach einem Netzfehler: dieselbe Kennung, auch wenn die '
        'Ortung inzwischen woanders steht', () async {
      final ProviderContainer c = container();
      await fill(c);
      await choose(c, village);
      server.failSave = SubmissionFailureKind.unavailable;
      await send(c);
      server.failSave = null;
      await send(c, own: const StoryPlace(latitude: 50, longitude: 8));
      expect(server.calls.where((s) => s.startsWith('save')), <String>[
        'save op-0',
        'save op-0',
      ]);
      expect(server.created, 1);
    });
  });

  test('ein zweiter Tipp während des Sendens schickt nichts', () async {
    final ProviderContainer c = container();
    await fill(c);
    final Completer<void> gate = Completer<void>();
    server.hold = gate.future;
    final Future<SubmissionFailureKind?> first = send(c);
    expect(c.read(creatorSubmitProvider), CreatorSubmitStatus.sending);
    expect(await send(c), isNull);
    gate.complete();
    await first;
    expect(server.calls, <String>['save op-0', 'submit op-1']);
  });

  test('ein Konflikt verwirft den Versuch, der nächste ist neu', () async {
    final ProviderContainer c = container();
    await fill(c);
    server.failSubmit = SubmissionFailureKind.conflict;
    expect(await send(c), SubmissionFailureKind.conflict);
    expect(c.read(creatorDraftProvider).attempt, isNull);
    expect(c.read(creatorDraftProvider).title, 'Titel');
  });

  test('unvollständig: nichts geht raus', () async {
    final ProviderContainer c = container();
    expect(await send(c), SubmissionFailureKind.invalid);
    expect(server.calls, isEmpty);
  });

  test('Meine Geschichten: leer für den Gast, sonst vom Server', () async {
    final ProviderContainer c = container();
    server.list = <MySubmission>[
      MySubmission(
        id: 's9',
        state: SubmissionState.submitted,
        createdAt: DateTime.utc(2026, 12, 19),
      ),
    ];
    expect((await c.read(mySubmissionsProvider.future))?.single.id, 's9');
    who = null;
    final ProviderContainer guest = container();
    expect(await guest.read(mySubmissionsProvider.future), isNull);
  });
}
