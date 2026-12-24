/// Ein eigenes Foto aufnehmen, zuschneiden und an den Entwurf hängen (P127, F7).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/creator/domain/story_draft.dart';
import 'package:fact_app/features/creator/domain/story_photo.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/services/photos/photo_crop.dart';
import 'package:fact_app/services/photos/photo_files.dart';
import 'package:fact_app/services/photos/photo_preparer.dart';
import 'package:fact_app/services/photos/photo_providers.dart';
import 'package:fact_app/services/photos/photo_source.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;

/// Öffnet die Einstellungen der App, wenn die Kamera dort ausgeschaltet ist.
/// `bootstrap.dart` setzt es ein.
final creatorPhotoSettingsProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);

/// Was gerade mit einem gewählten Foto geschieht.
final class PhotoDesk {
  /// Erzeugt den Zustand.
  const PhotoDesk({this.open, this.isBusy = false, this.trouble});

  /// Das Foto beim Zuschneiden, `null` wenn keines offen ist.
  final OpenPhoto? open;

  /// Ob Kamera, Auswahl oder Aufbereitung läuft.
  final bool isBusy;

  /// Warum es zuletzt nicht ging.
  final PhotoTrouble? trouble;
}

/// Siehe [PhotoDesk].
final creatorPhotoDeskProvider = NotifierProvider<CreatorPhotoDesk, PhotoDesk>(
  CreatorPhotoDesk.new,
);

/// Besitzer von [creatorPhotoDeskProvider].
///
/// Das gewählte Bild trägt noch Aufnahmeort und Kamera. Es lebt nur hier und
/// nur, solange jemand zuschneidet; an den Entwurf kommt erst die neu
/// geschriebene Datei. Ein vorhandenes Foto bleibt, bis das neue fertig ist.
class CreatorPhotoDesk extends Notifier<PhotoDesk> {
  late PhotoSource _source;
  PickedPhoto? _picked;
  OpenPhoto? _open;

  /// Zählt mit, damit eine verspätete Antwort nichts mehr aufmacht.
  int _turn = 0;

  @override
  PhotoDesk build() {
    _source = ref.watch(photoSourceProvider);
    // Mit dem Konto geht auch, was gerade offen ist.
    ref
      ..watch(creatorAccountProvider)
      ..onDispose(_letGo);
    return const PhotoDesk();
  }

  /// Öffnet die Kamera.
  Future<void> take() => _pick((PhotoSource source) => source.take());

  /// Öffnet die Auswahl des Systems.
  Future<void> choose() => _pick((PhotoSource source) => source.choose());

  Future<void> _pick(
    Future<PickedPhoto> Function(PhotoSource source) from,
  ) async {
    if (state.isBusy || state.open != null || _account == null) {
      return;
    }
    final int turn = ++_turn;
    state = const PhotoDesk(isBusy: true);
    // Das Aufräumen vom Start darf das neue Bild nicht mitnehmen.
    await ref.read(creatorPhotoStartProvider);
    if (!_isCurrent(turn)) {
      return;
    }
    try {
      await _show(await from(_source), turn);
    } on PhotoFailure catch (failure) {
      if (_isCurrent(turn)) {
        state = PhotoDesk(
          trouble: failure.trouble == PhotoTrouble.cancelled
              ? null
              : failure.trouble,
        );
      }
    }
  }

  /// Nimmt ein Bild an, das Android über das Ende der App gerettet hat. Ohne
  /// Entwurf gehört es zu nichts mehr und geht weg.
  Future<void> _recover(PickedPhoto photo) async {
    if (_account == null || ref.read(creatorDraftProvider).isEmpty) {
      return _source.discard(photo);
    }
    final int turn = ++_turn;
    state = const PhotoDesk(isBusy: true);
    try {
      await _show(photo, turn);
    } on PhotoFailure catch (failure) {
      if (_isCurrent(turn)) {
        state = PhotoDesk(trouble: failure.trouble);
      }
    }
  }

  Future<void> _show(PickedPhoto photo, int turn) async {
    final PhotoSource source = _source;
    final OpenPhoto open;
    try {
      open = _isCurrent(turn)
          ? await ref.read(photoPreparerProvider).open(photo)
          : throw const PhotoFailure(PhotoTrouble.cancelled);
    } on PhotoFailure {
      await source.discard(photo);
      rethrow;
    }
    if (!_isCurrent(turn)) {
      open.dispose();
      return source.discard(photo);
    }
    _picked = photo;
    _open = open;
    state = PhotoDesk(open: open);
  }

  /// Schneidet zu und hängt das Foto an den Entwurf. Wer das ruft, hat den
  /// Haken gesehen. Klappt es nicht, bleibt alles offen, und ein Foto von vorher
  /// bleibt am Entwurf.
  Future<void> keep(PhotoCrop crop) async {
    final PickedPhoto? picked = _picked;
    final OpenPhoto? open = state.open;
    final String? account = _account;
    if (picked == null || open == null || account == null || state.isBusy) {
      return;
    }
    final int turn = _turn;
    state = PhotoDesk(open: open, isBusy: true);
    final PhotoFiles files = ref.read(photoFilesProvider);
    try {
      final PreparedPhoto ready = await ref
          .read(photoPreparerProvider)
          .prepare(picked, crop);
      if (!_isCurrent(turn)) {
        return;
      }
      final String file = await files.keep(account, ready.bytes);
      if (!_isCurrent(turn)) {
        // Inzwischen abgemeldet: die Ablage des Kontos ist schon geräumt.
        return files.delete(account, file);
      }
      await ref
          .read(creatorDraftProvider.notifier)
          .edit(
            (StoryDraft draft) => draft.copyWith(
              photo: StoryPhoto(
                file: file,
                sha256: ready.sha256,
                rightsVersion: storyPhotoRightsVersion,
              ),
            ),
          );
      if (_isCurrent(turn)) {
        cancel();
      }
    } on PhotoFailure catch (failure) {
      if (_isCurrent(turn)) {
        state = PhotoDesk(open: open, trouble: failure.trouble);
      }
    }
  }

  /// Schließt das Zuschneiden und wirft das gewählte Bild weg.
  void cancel() {
    _letGo();
    state = const PhotoDesk();
  }

  /// Der Hinweis ist gelesen.
  void acknowledge() => state = PhotoDesk(open: state.open);

  String? get _account => ref.read(creatorAccountProvider);

  bool _isCurrent(int turn) => ref.mounted && turn == _turn;

  void _letGo() {
    _turn++;
    if (_picked case final PickedPhoto picked) {
      unawaited(_source.discard(picked));
    }
    _open?.dispose();
    _picked = null;
    _open = null;
  }
}

/// Einmal nach dem Start: Dateien löschen, auf die kein Entwurf mehr zeigt, und
/// ein Bild holen, das ankam, während Android die App beendet hatte. Die
/// App-Wurzel hält den Provider wach (`lib/app/app.dart`).
///
/// Geräumt wird auch bei ausgeschaltetem Schalter: Fotos von vorher blieben
/// sonst für immer liegen. Das Future endet immer ohne Fehler; ein Handy, das
/// nicht aufräumen kann, soll trotzdem fotografieren dürfen.
final Provider<Future<void>> creatorPhotoStartProvider = Provider<Future<void>>(
  (ref) {
    final Future<void> run = _tidyAndRecover(ref);
    reportDetached(run, origin: 'creator.photo.start');
    return run.onError<Object>((_, _) {});
  },
);

Future<void> _tidyAndRecover(Ref ref) async {
  final CreatorDraftStore store = ref.read(creatorDraftStoreProvider);
  await ref
      .read(photoFilesProvider)
      .sweep((String account) => creatorPhotoFileOf(store, account));
  if (!ref.mounted || !ref.read(creatorPhotosAreOnProvider)) {
    return;
  }
  final PickedPhoto? lost = await ref.read(photoSourceProvider).recoverLost();
  if (lost != null && ref.mounted) {
    await ref.read(creatorPhotoDeskProvider.notifier)._recover(lost);
  }
}

/// Der Inhalt eines eigenen Fotos am Gerät, `null` wenn die Datei fehlt.
final FutureProviderFamily<Uint8List?, String> creatorPhotoBytesProvider =
    FutureProvider.autoDispose.family<Uint8List?, String>((
      Ref ref,
      String file,
    ) async {
      final String? account = ref.watch(creatorAccountProvider);
      return account == null
          ? null
          : ref.watch(photoFilesProvider).read(account, file);
    });

/// Was gerade zurückgezogen wird und was schon weg ist, je Kennung.
typedef PhotoRemovals = ({Set<String> running, Set<String> gone});

/// Was beim Entfernen eines eigenen Fotos herauskam (E-816).
enum PhotoRemoval {
  /// Es ist weg.
  done,

  /// Es blieb, oder die Antwort fehlt.
  failed,

  /// Dasselbe Foto geht gerade noch einmal zur Redaktion.
  sending,

  /// Inzwischen ist niemand oder jemand anderes angemeldet. Ob es noch ankam,
  /// weiß die App dann nicht.
  account,
}

/// Sagt der Anzeige der Geschichten, dass ein Foto weg ist. `lib/app/` setzt sie
/// aus `facts` ein.
final creatorPhotoGoneProvider = Provider<void Function(String photoId)>(
  (ref) => (String photoId) {},
);

/// Das Entfernen eingereichter Fotos.
final creatorPhotoRemovalsProvider =
    NotifierProvider<CreatorPhotoRemovals, PhotoRemovals>(
      CreatorPhotoRemovals.new,
    );

/// Besitzer von [creatorPhotoRemovalsProvider].
///
/// Ohne Netz merkt sich die App nichts vor: das Foto wäre weiter für alle zu
/// sehen, und wer es loswerden will, muss das wissen.
class CreatorPhotoRemovals extends Notifier<PhotoRemovals> {
  static const PhotoRemovals _none = (running: <String>{}, gone: <String>{});

  @override
  PhotoRemovals build() {
    ref.watch(creatorAccountProvider);
    return _none;
  }

  /// Entfernt das Foto [photoId] von [account], dem Konto, das gefragt wurde.
  /// Wer das ruft, hat vorher gefragt. `null` bei einem zweiten Tipp: die
  /// Antwort bekommt der erste.
  Future<PhotoRemoval?> remove(String account, String photoId) async {
    if (!_isFor(account)) {
      return PhotoRemoval.account;
    }
    if (state.running.contains(photoId) || state.gone.contains(photoId)) {
      return null;
    }
    state = (running: <String>{...state.running, photoId}, gone: state.gone);
    PhotoRemoval result = PhotoRemoval.failed;
    try {
      if (await _dropFromDraft(account, photoId)) {
        await ref
            .read(submissionPhotoRepositoryProvider)
            .withdraw(account, photoId: photoId);
        result = PhotoRemoval.done;
      } else {
        result = PhotoRemoval.sending;
      }
    } on SubmissionFailure catch (failure) {
      if (failure.kind == SubmissionFailureKind.account) {
        result = PhotoRemoval.account;
      }
    } finally {
      if (ref.mounted) {
        _settle(account, photoId, isGone: result == PhotoRemoval.done);
      }
    }
    return result;
  }

  void _settle(String account, String photoId, {required bool isGone}) {
    if (_isFor(account)) {
      state = (
        running: state.running.difference(<String>{photoId}),
        gone: isGone ? <String>{...state.gone, photoId} : state.gone,
      );
    }
    if (isGone) {
      ref.read(creatorPhotoGoneProvider)(photoId);
    }
    // Auch nach einem Fehler: vielleicht kam es an, nur die Antwort nicht.
    ref.invalidate(_photosOfProvider(account));
  }

  /// Nimmt das Foto auch vom Entwurf, falls es dort noch liegt. So weit kommt
  /// es, wenn die Antwort auf das Abschicken fehlte; der nächste Versuch brächte
  /// es sonst zurück. `false`, solange genau dieser läuft.
  ///
  /// Vor dem Server: wird die App dazwischen beendet, entfernt der nächste
  /// Versuch es dort ([SubmissionAttempt.mayHavePhoto]).
  Future<bool> _dropFromDraft(String account, String photoId) async {
    String? storyOf(StoryDraft draft) => draft.photo?.sending?.submissionId;
    final String? story = storyOf(ref.read(creatorDraftProvider));
    if (story == null) {
      return true;
    }
    final Map<String, SubmissionPhoto> mine = await ref
        .read(submissionPhotoRepositoryProvider)
        .mine(account);
    if (!ref.mounted || !_isFor(account) || mine[story]?.id != photoId) {
      return true;
    }
    if (ref.read(creatorSubmitProvider) == CreatorSubmitStatus.sending) {
      return false;
    }
    await ref
        .read(creatorDraftProvider.notifier)
        .edit(
          (StoryDraft draft) => storyOf(draft) == story
              ? draft.copyWith(clearPhoto: true)
              : draft,
        );
    return true;
  }

  bool _isFor(String account) => ref.read(creatorAccountProvider) == account;
}

final FutureProviderFamily<Map<String, SubmissionPhoto>, String>
_photosOfProvider = FutureProvider.autoDispose
    .family<Map<String, SubmissionPhoto>, String>((
      Ref ref,
      String account,
    ) async {
      // Einmal je geladener Liste: über beides entscheidet dieselbe Hand.
      final List<MySubmission>? stories = ref.watch(
        mySubmissionsProvider.select(
          (AsyncValue<List<MySubmission>?> list) => list.value,
        ),
      );
      if (stories == null || stories.isEmpty) {
        return const <String, SubmissionPhoto>{};
      }
      return loadWithRecovery(
        ref,
        () => ref.watch(submissionPhotoRepositoryProvider).mine(account),
      );
    }, retry: leaveToLoadRecovery);

/// Der Stand der eigenen Fotos, nach Einreichung. Leer für den Gast, bei
/// ausgeschaltetem Schalter und solange nichts geladen ist: dann steht unter
/// „Meine Geschichten“ nur, was dort immer stand.
final myStoryPhotosProvider =
    Provider.autoDispose<Map<String, SubmissionPhoto>>((ref) {
      final String? account = ref.watch(creatorAccountProvider);
      if (account == null || !ref.watch(creatorPhotosAreOnProvider)) {
        return const <String, SubmissionPhoto>{};
      }
      final Set<String> gone = ref.watch(
        creatorPhotoRemovalsProvider.select((PhotoRemovals now) => now.gone),
      );
      return <String, SubmissionPhoto>{
        ...?ref.watch(_photosOfProvider(account)).value,
      }..removeWhere((_, SubmissionPhoto photo) => gone.contains(photo.id));
    });
