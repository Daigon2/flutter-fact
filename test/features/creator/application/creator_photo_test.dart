import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:fact_app/features/creator/application/creator_photo_providers.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_photo.dart';
import 'package:fact_app/features/creator/domain/story_place.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/services/photos/photo_crop.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fake_photos.dart';
import '../fake_submission_repository.dart';

/// Ein eigenes Foto am Entwurf (F7) und auf dem Weg zur Redaktion (F8).
void main() {
  const String anna = 'anna';
  late FakeSubmissionRepository server;
  late FakeSubmissionPhotoRepository photos;
  late InMemoryCreatorDraftStore store;
  late FakePhotoSource source;
  late FakePhotoPreparer preparer;
  late FakePhotoFiles files;
  late DateTime now;
  late int ids;
  String? who;
  late bool isOn;

  setUp(() async {
    who = anna;
    isOn = true;
    ids = 0;
    now = DateTime.utc(2026, 12, 24, 12);
    server = FakeSubmissionRepository();
    photos = FakeSubmissionPhotoRepository(server);
    store = InMemoryCreatorDraftStore();
    source = FakePhotoSource();
    files = FakePhotoFiles();
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawPaint(ui.Paint());
    preparer = FakePhotoPreparer(await recorder.endRecording().toImage(4, 3));
  });

  /// Die App auf demselben Handy. Ein zweiter Aufruf ist ein Neustart.
  ProviderContainer start() {
    final ProviderContainer c = ProviderContainer(
      overrides: [
        submissionRepositoryProvider.overrideWithValue(server),
        submissionPhotoRepositoryProvider.overrideWithValue(photos),
        creatorDraftStoreProvider.overrideWithValue(store),
        creatorOperationIdProvider.overrideWithValue(() => 'op-${ids++}'),
        creatorClockProvider.overrideWithValue(() => now),
        creatorCityAtProvider.overrideWithValue(
          (double lat, double lng) => (cityId: 'muc', name: 'München'),
        ),
        creatorAccountProvider.overrideWith((ref) => who),
        creatorPhotosAreOnProvider.overrideWith((ref) => isOn),
        photoSourceProvider.overrideWithValue(source),
        photoPreparerProvider.overrideWithValue(preparer),
        photoFilesProvider.overrideWithValue(files),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  StoryDraft draftOf(ProviderContainer c) => c.read(creatorDraftProvider);
  CreatorPhotoDesk deskOf(ProviderContainer c) =>
      c.read(creatorPhotoDeskProvider.notifier);
  PhotoDesk deskNow(ProviderContainer c) => c.read(creatorPhotoDeskProvider);
  final PhotoCrop crop = PhotoCrop.whole(1600, 1200);

  Future<void> write(ProviderContainer c) => c
      .read(creatorDraftProvider.notifier)
      .edit(
        (StoryDraft d) => d.copyWith(
          title: 'Titel',
          body: 'x' * 80,
          categoryId: 'hist',
          place: const StoryPlace(latitude: 48.1, longitude: 11.5),
        ),
      );

  Future<void> addPhoto(ProviderContainer c) async {
    await deskOf(c).choose();
    await deskOf(c).keep(crop);
  }

  Future<SubmissionFailureKind?> send(ProviderContainer c) =>
      c.read(creatorSubmitProvider.notifier).submit(languageCode: 'de');

  Future<void> dropPhoto(ProviderContainer c) => c
      .read(creatorDraftProvider.notifier)
      .edit((StoryDraft d) => d.copyWith(clearPhoto: true));

  group('der Entwurf', () {
    test('ohne Foto steht am Gerät derselbe Eintrag wie vorher', () async {
      await write(start());
      expect(store.read(anna)!.containsKey('photo'), isFalse);
    });

    test('ein Versuch ohne Foto auch', () {
      const SubmissionAttempt attempt = SubmissionAttempt(
        payload: '{}',
        saveOperation: 'a',
        submitOperation: 'b',
        submissionId: 's',
        version: 1,
      );
      expect(attempt.toJson().containsKey('photo'), isFalse);
      expect(
        SubmissionAttempt.fromJson(
          attempt.withPhoto(mayHavePhoto: true).toJson(),
        )!.mayHavePhoto,
        isTrue,
      );
    });

    test('ein unlesbarer Eintrag kostet nur das Foto, nicht den Text', () {
      final StoryDraft draft = StoryDraft.fromJson(<String, Object?>{
        ...const StoryDraft(title: 'Titel').toJson(),
        'photo': <String, Object?>{'file': 7},
      });
      expect(draft.title, 'Titel');
      expect(draft.photo, isNull);
    });

    test('C1: ohne Netz bleibt das Foto über einen Neustart', () async {
      server.isOffline = true;
      ProviderContainer c = start();
      await write(c);
      await addPhoto(c);
      c.dispose();
      c = start();
      await c.read(creatorPhotoStartProvider);
      final StoryPhoto photo = draftOf(c).photo!;
      expect(photo.rightsVersion, storyPhotoRightsVersion);
      expect(await c.read(creatorPhotoBytesProvider(photo.file).future), [
        255,
        216,
        1,
      ]);
      expect(jsonEncode(store.read(anna)), isNot(contains('pick-')));
    });

    test('ein Foto allein ist schon etwas Geschriebenes', () {
      const StoryDraft draft = StoryDraft(
        photo: StoryPhoto(file: 'f', sha256: 's', rightsVersion: 'r'),
      );
      expect(draft.hasStory, isTrue);
      expect(draft.isEmpty, isFalse);
    });
  });

  group('wählen und zuschneiden', () {
    test(
      'das gewählte Bild ist weg, sobald das fertige am Entwurf hängt',
      () async {
        final ProviderContainer c = start();
        await write(c);
        await deskOf(c).take();
        expect(deskNow(c).open, isNotNull);
        expect(source.alive, hasLength(1));
        expect(draftOf(c).photo, isNull);
        await deskOf(c).keep(crop);
        expect(deskNow(c).open, isNull);
        expect(source.alive, isEmpty);
        expect(files.files.keys, <String>['anna/foto-0.jpg']);
        expect(draftOf(c).photo?.file, 'foto-0.jpg');
      },
    );

    test('abgebrochen sagt nichts, gesperrt schon', () async {
      final ProviderContainer c = start();
      await write(c);
      source.trouble = PhotoTrouble.cancelled;
      await deskOf(c).take();
      expect(deskNow(c).trouble, isNull);
      expect(deskNow(c).isBusy, isFalse);
      source.trouble = PhotoTrouble.deniedForever;
      await deskOf(c).take();
      expect(deskNow(c).trouble, PhotoTrouble.deniedForever);
      deskOf(c).acknowledge();
      expect(deskNow(c).trouble, isNull);
    });

    test('ein unlesbares Bild bleibt nicht liegen', () async {
      final ProviderContainer c = start();
      await write(c);
      preparer.failOpen = PhotoTrouble.unreadable;
      await deskOf(c).choose();
      expect(deskNow(c).trouble, PhotoTrouble.unreadable);
      expect(source.alive, isEmpty);
    });

    test('C5: B ersetzt A, und A ist gelöscht', () async {
      final ProviderContainer c = start();
      await write(c);
      await addPhoto(c);
      await addPhoto(c);
      expect(draftOf(c).photo?.file, 'foto-1.jpg');
      expect(files.files.keys, <String>['anna/foto-1.jpg']);
    });

    test('C5: B abgebrochen, A bleibt', () async {
      final ProviderContainer c = start();
      await write(c);
      await addPhoto(c);
      await deskOf(c).choose();
      deskOf(c).cancel();
      expect(draftOf(c).photo?.file, 'foto-0.jpg');
      expect(files.files.keys, <String>['anna/foto-0.jpg']);
      expect(source.alive, isEmpty);
    });

    test('C6: kein Platz, dann bleiben Text und altes Foto', () async {
      final ProviderContainer c = start();
      await write(c);
      await addPhoto(c);
      files.isFull = true;
      await deskOf(c).choose();
      await deskOf(c).keep(crop);
      expect(deskNow(c).trouble, PhotoTrouble.notSaved);
      expect(deskNow(c).open, isNotNull);
      expect(draftOf(c).title, 'Titel');
      expect(draftOf(c).photo?.file, 'foto-0.jpg');
      deskOf(c).cancel();
      expect(source.alive, isEmpty);
    });

    test('ein zweiter Tipp während der Auswahl öffnet nichts', () async {
      final Completer<void> hold = Completer<void>();
      source.hold = hold.future;
      final ProviderContainer c = start();
      await write(c);
      final Future<void> first = deskOf(c).take();
      await deskOf(c).choose();
      hold.complete();
      await first;
      expect(source.calls, <String>['take']);
    });

    test('abgemeldet während der Auswahl: nichts geht mehr auf', () async {
      final Completer<void> hold = Completer<void>();
      source.hold = hold.future;
      final ProviderContainer c = start();
      await write(c);
      final Future<void> picking = deskOf(c).take();
      await pumpEventQueue();
      who = null;
      c.invalidate(creatorAccountProvider);
      deskNow(c);
      hold.complete();
      await picking;
      expect(deskNow(c).open, isNull);
      expect(source.alive, isEmpty);
    });

    test('abgemeldet beim Fertigmachen: es bleibt keine Datei', () async {
      final Completer<void> hold = Completer<void>();
      final ProviderContainer c = start();
      await write(c);
      await deskOf(c).take();
      preparer.hold = hold.future;
      final Future<void> keeping = deskOf(c).keep(crop);
      who = 'bert';
      c.invalidate(creatorAccountProvider);
      deskNow(c);
      hold.complete();
      await keeping;
      expect(files.files, isEmpty);
      expect(source.alive, isEmpty);
      expect(draftOf(c).photo, isNull);
    });
  });

  group('nach dem Start', () {
    test('C3: Android hat die App beendet, das Bild kommt zurück', () async {
      await write(start());
      source.lost = 'gerettet';
      final ProviderContainer c = start();
      await c.read(creatorPhotoStartProvider);
      expect(deskNow(c).open, isNotNull);
      expect(draftOf(c).title, 'Titel');
    });

    test('C3: ohne Entwurf wird es weggeworfen', () async {
      source.lost = 'gerettet';
      final ProviderContainer c = start();
      await c.read(creatorPhotoStartProvider);
      expect(deskNow(c).open, isNull);
      expect(source.alive, isEmpty);
    });

    test('C9: eine Datei ohne Entwurf geht, auch bei ausgeschaltetem '
        'Schalter', () async {
      await addPhoto(start()..read(creatorDraftProvider));
      await files.keep('bert', files.files.values.first);
      isOn = false;
      await start().read(creatorPhotoStartProvider);
      expect(files.files.keys, <String>['anna/foto-0.jpg']);
    });
  });

  group('abschicken', () {
    Future<ProviderContainer> ready() async {
      final ProviderContainer c = start();
      await write(c);
      await addPhoto(c);
      return c;
    }

    test('ohne Foto geht dieselbe Folge hinaus wie immer', () async {
      final ProviderContainer c = start();
      await write(c);
      expect(await send(c), isNull);
      expect(server.calls, <String>['save op-0', 'submit op-1']);
      expect(photos.calls, isEmpty);
    });

    test('erst das Foto, dann einreichen, dann ist die Datei weg', () async {
      final ProviderContainer c = await ready();
      server.afterSave = () => expect(photos.calls, isEmpty);
      expect(await send(c), isNull);
      expect(photos.photos, <String, String>{'s1': '1' * 64});
      expect(server.stateOf('s1'), SubmissionState.submitted);
      expect(files.files, isEmpty);
      expect(store.read(anna), isNull);
    });

    test('C7: Schalter inzwischen aus, dann fragt die App erst', () async {
      await ready();
      isOn = false;
      final ProviderContainer c = start();
      expect(await send(c), SubmissionFailureKind.photoOff);
      expect(server.calls, isEmpty);
      expect(draftOf(c).photo, isNotNull);
      await dropPhoto(c);
      expect(await send(c), isNull);
      expect(photos.calls, isEmpty);
    });

    test('U1: ohne Netz bleibt alles, später geht es', () async {
      final ProviderContainer c = await ready();
      server.isOffline = true;
      expect(await send(c), SubmissionFailureKind.unavailable);
      expect(draftOf(c).photo, isNotNull);
      expect(files.files, hasLength(1));
      server.isOffline = false;
      expect(await send(c), isNull);
      expect(server.submitted, 1);
      expect(photos.reserved, 1);
    });

    for (final PhotoStep step in PhotoStep.values) {
      test('U2, U3: Antwort weg nach ${step.name} und App beendet: eine '
          'Geschichte, ein Foto', () async {
        ProviderContainer c = await ready();
        photos.losesAnswerAfter = step;
        expect(await send(c), SubmissionFailureKind.unavailable);
        expect(server.submitted, 0);
        c.dispose();
        c = start();
        await c.read(creatorPhotoStartProvider);
        expect(await send(c), isNull);
        expect(server.created, 1);
        expect(server.submitted, 1);
        expect(photos.reserved, 1);
        expect(photos.photos, hasLength(1));
      });
    }

    for (final bool atSave in <bool>[true, false]) {
      test('U2, U3: Antwort weg beim ${atSave ? 'Speichern' : 'Einreichen'} '
          'und App beendet', () async {
        ProviderContainer c = await ready();
        if (atSave) {
          server.failSave = SubmissionFailureKind.unavailable;
        } else {
          server.failSubmit = SubmissionFailureKind.unavailable;
        }
        expect(await send(c), SubmissionFailureKind.unavailable);
        server
          ..failSave = null
          ..failSubmit = null;
        c.dispose();
        c = start();
        await c.read(creatorPhotoStartProvider);
        expect(await send(c), isNull);
        expect(server.created, 1);
        expect(server.submitted, 1);
        expect(photos.reserved, 1);
        expect(photos.photos, hasLength(1));
      });
    }

    test('U4: abgebrochen beim Hochladen, nichts ist eingereicht', () async {
      final ProviderContainer c = await ready();
      photos.losesAnswerAfter = PhotoStep.reserve;
      expect(await send(c), SubmissionFailureKind.unavailable);
      expect(server.stateOf('s1'), SubmissionState.draft);
      expect(draftOf(c).body, 'x' * 80);
      expect(files.files, hasLength(1));
    });

    for (final SubmissionFailureKind kind in <SubmissionFailureKind>[
      SubmissionFailureKind.photoRefused,
      SubmissionFailureKind.photoLimit,
      SubmissionFailureKind.photoOff,
    ]) {
      test('U5: ${kind.name}: nichts eingereicht, ohne Foto geht es', () async {
        final ProviderContainer c = await ready();
        photos.refuses = kind;
        expect(await send(c), kind);
        expect(kind.isAboutPhoto, isTrue);
        expect(server.submitted, 0);
        expect(draftOf(c).photo, isNotNull);
        await dropPhoto(c);
        expect(await send(c), isNull);
        expect(server.created, 1);
        expect(server.submitted, 1);
      });
    }

    test('die Datei ist weg: nicht still ohne Foto', () async {
      final ProviderContainer c = await ready();
      files.files.clear();
      expect(await send(c), SubmissionFailureKind.photoMissing);
      expect(server.submitted, 0);
    });

    test('U6: der Platz ist verfallen, dieselbe Geschichte', () async {
      final ProviderContainer c = await ready();
      photos.losesAnswerAfter = PhotoStep.reserve;
      await send(c);
      now = now.add(const Duration(hours: 24));
      expect(await send(c), isNull);
      expect(server.created, 1);
      expect(photos.reserved, 2);
      expect(photos.photos, hasLength(1));
    });

    test('U6: auch wenn nur der Server es weiß', () async {
      final ProviderContainer c = await ready();
      photos.losesAnswerAfter = PhotoStep.reserve;
      await send(c);
      photos.expireAll();
      expect(await send(c), isNull);
      expect(photos.reserved, 2);
      expect(server.submitted, 1);
    });

    test('ein weggelassenes Foto geht nicht doch noch mit', () async {
      final ProviderContainer c = await ready();
      server.failSubmit = SubmissionFailureKind.limitReached;
      expect(await send(c), SubmissionFailureKind.limitReached);
      expect(photos.photos, hasLength(1));
      server.failSubmit = null;
      await dropPhoto(c);
      expect(await send(c), isNull);
      expect(photos.photos, isEmpty);
      expect(server.submitted, 1);
    });

    test('und bleibt es dort, reicht die App nicht ein', () async {
      final ProviderContainer c = await ready();
      server.failSubmit = SubmissionFailureKind.limitReached;
      await send(c);
      server.failSubmit = null;
      await dropPhoto(c);
      photos.failRemove = SubmissionFailureKind.unavailable;
      expect(await send(c), SubmissionFailureKind.unavailable);
      expect(server.submitted, 0);
    });

    test('Einreichen kam an, dann ein anderes Foto: eine Geschichte mit dem '
        'neuen', () async {
      final ProviderContainer c = await ready();
      server.failSubmit = SubmissionFailureKind.unavailable;
      await send(c);
      server.failSubmit = null;
      await addPhoto(c);
      expect(await send(c), isNull);
      expect(server.submitted, 1);
      expect(photos.photos['s2'], '2' * 64);
    });

    test('nur der Text geändert: das Foto wird nicht noch einmal '
        'hochgeladen', () async {
      final ProviderContainer c = await ready();
      server.failSubmit = SubmissionFailureKind.limitReached;
      await send(c);
      server.failSubmit = null;
      await c
          .read(creatorDraftProvider.notifier)
          .edit((StoryDraft d) => d.copyWith(title: 'Anders'));
      expect(await send(c), isNull);
      expect(photos.calls, hasLength(1));
      expect(server.created, 1);
    });
  });
}
