import 'dart:async';
import 'dart:typed_data';

import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_photo.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_photos.dart';
import '../fake_submission_repository.dart';

/// Das eigene Foto wieder entfernen (E-816): vor der Prüfung, währenddessen und
/// nach dem Erscheinen.
void main() {
  const String anna = 'anna';
  late FakeSubmissionRepository server;
  late FakeSubmissionPhotoRepository photos;
  late InMemoryCreatorDraftStore store;
  late FakePhotoFiles files;
  late List<String> gone;
  late int ids;
  String? who;

  setUp(() {
    who = anna;
    ids = 0;
    gone = <String>[];
    server = FakeSubmissionRepository()
      ..list = <MySubmission>[
        MySubmission(
          id: 's9',
          state: SubmissionState.approved,
          createdAt: DateTime.utc(2026, 12, 19),
          title: 'Das Klavier im Hof',
          isReadable: true,
        ),
      ];
    photos = FakeSubmissionPhotoRepository(server)
      ..states = const <String, SubmissionPhoto>{
        's9': (
          id: 'p9',
          state: SubmissionPhotoState.published,
          reason: null,
          isReplaced: false,
        ),
      };
    store = InMemoryCreatorDraftStore();
    files = FakePhotoFiles();
  });

  /// Die App auf demselben Handy, mit offenem Reisebuch. Ein zweiter Aufruf ist
  /// ein Neustart.
  Future<ProviderContainer> start() async {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        submissionRepositoryProvider.overrideWithValue(server),
        submissionPhotoRepositoryProvider.overrideWithValue(photos),
        creatorDraftStoreProvider.overrideWithValue(store),
        creatorOperationIdProvider.overrideWithValue(() => 'op-${ids++}'),
        creatorClockProvider.overrideWithValue(
          () => DateTime.utc(2026, 12, 24, 12),
        ),
        creatorCityAtProvider.overrideWithValue(
          (double lat, double lng) => (cityId: 'muc', name: 'München'),
        ),
        creatorAccountProvider.overrideWith((ref) => who),
        creatorPhotosAreOnProvider.overrideWithValue(true),
        creatorPhotoGoneProvider.overrideWithValue(gone.add),
        photoFilesProvider.overrideWithValue(files),
      ],
    );
    addTearDown(c.dispose);
    c.listen(myStoryPhotosProvider, (_, _) {});
    await pumpEventQueue();
    return c;
  }

  Future<PhotoRemoval?> remove(ProviderContainer c, [String id = 'p9']) =>
      c.read(creatorPhotoRemovalsProvider.notifier).remove(anna, id);

  Map<String, SubmissionPhoto> shown(ProviderContainer c) =>
      c.read(myStoryPhotosProvider);

  test('es verschwindet sofort, auch wenn die Liste noch die alte ist, und '
      'die Geschichte sagt es weiter', () async {
    final ProviderContainer c = await start();
    expect(shown(c).keys, <String>['s9']);
    final Future<PhotoRemoval?> removal = remove(c);
    expect(await removal, PhotoRemoval.done);
    expect(shown(c), isEmpty);
    expect(gone, <String>['p9']);
    await pumpEventQueue();
    // Und die App hat noch einmal gefragt.
    expect(photos.loads, 2);
    expect(shown(c), isEmpty);
    // Neu gestartet: der Server weiß es.
    expect(shown(await start()), isEmpty);
  });

  test('zweimal getippt: ein Aufruf, und nur einer bekommt eine '
      'Antwort', () async {
    final Completer<void> hold = Completer<void>();
    photos.holdWithdraw = hold.future;
    final ProviderContainer c = await start();
    final Future<PhotoRemoval?> first = remove(c);
    expect(c.read(creatorPhotoRemovalsProvider).running, <String>{'p9'});
    expect(await remove(c), isNull);
    hold.complete();
    expect(await first, PhotoRemoval.done);
    expect(c.read(creatorPhotoRemovalsProvider).running, isEmpty);
    expect(await remove(c), isNull);
    expect(photos.calls, <String>['withdraw p9']);
  });

  test('kein Netz: es bleibt stehen, nichts behauptet das Gegenteil, und '
      'später geht es', () async {
    final ProviderContainer c = await start();
    server.isOffline = true;
    expect(await remove(c), PhotoRemoval.failed);
    await pumpEventQueue();
    expect(shown(c).keys, <String>['s9']);
    expect(c.read(creatorPhotoRemovalsProvider).running, isEmpty);
    expect(gone, isEmpty);
    server.isOffline = false;
    expect(await remove(c), PhotoRemoval.done);
    expect(shown(c), isEmpty);
  });

  test('die Antwort geht verloren: die Liste zeigt, dass es weg ist', () async {
    final ProviderContainer c = await start();
    photos.losesWithdrawAnswer = true;
    expect(await remove(c), PhotoRemoval.failed);
    await pumpEventQueue();
    expect(shown(c), isEmpty);
  });

  test('App mittendrin beendet: danach gilt, was der Server hat', () async {
    for (final bool hasArrived in <bool>[true, false]) {
      setUpServer(photos);
      final Completer<void> hold = Completer<void>();
      photos.holdWithdraw = hold.future;
      final ProviderContainer c = await start();
      unawaited(remove(c));
      await pumpEventQueue();
      c.dispose();
      if (hasArrived) {
        hold.complete();
        await pumpEventQueue();
      }
      expect(shown(await start()).isEmpty, hasArrived);
    }
  });

  test(
    'inzwischen abgemeldet oder jemand anderes: nichts geht hinaus',
    () async {
      for (final String? now in <String?>[null, 'berta']) {
        final ProviderContainer c = await start();
        who = now;
        c.invalidate(creatorAccountProvider);
        expect(await remove(c), PhotoRemoval.account);
        expect(photos.calls, isEmpty);
        who = anna;
      }
    },
  );

  test('abgemeldet, während es unterwegs ist: das neue Konto erbt '
      'nichts', () async {
    final Completer<void> hold = Completer<void>();
    photos.holdWithdraw = hold.future;
    final ProviderContainer c = await start();
    final Future<PhotoRemoval?> removal = remove(c);
    who = 'berta';
    c.invalidate(creatorAccountProvider);
    expect(c.read(creatorPhotoRemovalsProvider).running, isEmpty);
    hold.complete();
    expect(await removal, PhotoRemoval.done);
    final PhotoRemovals now = c.read(creatorPhotoRemovalsProvider);
    expect(now.running, isEmpty);
    expect(now.gone, isEmpty);
    // Weg ist es trotzdem für alle.
    expect(gone, <String>['p9']);
  });

  group('liegt es noch am Entwurf, weil die Antwort auf das Abschicken '
      'fehlte', () {
    Future<ProviderContainer> sentWithoutAnswer() async {
      final String file = await files.keep(anna, Uint8List.fromList(<int>[1]));
      await store.write(
        anna,
        StoryDraft(
          title: 'Titel',
          body: 'x' * 80,
          categoryId: 'hist',
          place: const StoryPlace(latitude: 48.1, longitude: 11.5),
          photo: StoryPhoto(file: file, sha256: 'a' * 64, rightsVersion: 'v'),
        ).toJson(),
      );
      server.failSubmit = SubmissionFailureKind.unavailable;
      final ProviderContainer c = await start();
      expect(
        await c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de'),
        SubmissionFailureKind.unavailable,
      );
      server.failSubmit = null;
      expect(photos.states['s1']?.id, 'p1');
      photos.calls.clear();
      return c;
    }

    test('geht es auch dort, samt Datei, und kommt nicht zurück', () async {
      final ProviderContainer c = await sentWithoutAnswer();
      expect(await remove(c, 'p1'), PhotoRemoval.done);
      expect(c.read(creatorDraftProvider).photo, isNull);
      expect(store.read(anna)!.containsKey('photo'), isFalse);
      expect(files.files, isEmpty);
      // Mit geändertem Text zieht die App die alte Fassung zurück und schickt
      // eine neue. Ohne das Foto.
      await c
          .read(creatorDraftProvider.notifier)
          .edit((StoryDraft draft) => draft.copyWith(title: 'Anders'));
      expect(
        await c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de'),
        isNull,
      );
      expect(server.submitted, 1);
      expect(photos.photos, isEmpty);
    });

    test('ein anderes Foto am Entwurf bleibt', () async {
      final ProviderContainer c = await sentWithoutAnswer();
      expect(await remove(c), PhotoRemoval.done);
      expect(c.read(creatorDraftProvider).photo, isNotNull);
      expect(files.files, hasLength(1));
    });

    test('ist es gerade wieder unterwegs, wartet das Entfernen', () async {
      final ProviderContainer c = await sentWithoutAnswer();
      final Completer<void> hold = Completer<void>();
      server.hold = hold.future;
      final Future<SubmissionFailureKind?> sending = c
          .read(creatorSubmitProvider.notifier)
          .submit(languageCode: 'de');
      expect(await remove(c, 'p1'), PhotoRemoval.sending);
      expect(c.read(creatorPhotoRemovalsProvider).running, isEmpty);
      expect(photos.calls, isEmpty);
      hold.complete();
      expect(await sending, isNull);
      expect(await remove(c, 'p1'), PhotoRemoval.done);
      expect(photos.photos, isEmpty);
    });

    test('ohne Netz bleibt auch das am Entwurf', () async {
      final ProviderContainer c = await sentWithoutAnswer();
      server.isOffline = true;
      expect(await remove(c, 'p1'), PhotoRemoval.failed);
      expect(c.read(creatorDraftProvider).photo, isNotNull);
    });
  });
}

/// Das erschienene Foto, wie am Anfang.
void setUpServer(FakeSubmissionPhotoRepository photos) =>
    photos.states = const <String, SubmissionPhoto>{
      's9': (
        id: 'p9',
        state: SubmissionPhotoState.published,
        reason: null,
        isReplaced: false,
      ),
    };
