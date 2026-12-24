import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/services/photos/photo_crop.dart';
import 'package:fact_app/services/photos/photo_files.dart';
import 'package:fact_app/services/photos/photo_preparer.dart';
import 'package:fact_app/services/photos/photo_source.dart';

import 'fake_submission_repository.dart';

/// Kamera und Auswahl ohne Handy.
class FakePhotoSource implements PhotoSource {
  /// Was als Nächstes kommt: ein Foto oder ein Fehler.
  PhotoTrouble? trouble;

  /// `take`, `choose`, je Aufruf.
  final List<String> calls = <String>[];

  /// Gewählte Fotos, die noch niemand hergegeben hat.
  final Set<String> alive = <String>{};

  /// Ein Foto, das über das Ende der App gerettet wurde.
  String? lost;

  /// Hält jede Auswahl an.
  Future<void>? hold;
  int _count = 0;

  Future<PickedPhoto> _pick(String call) async {
    calls.add(call);
    await hold;
    if (trouble case final PhotoTrouble trouble) {
      throw PhotoFailure(trouble);
    }
    final String path = 'pick-${_count++}';
    alive.add(path);
    return PickedPhoto(path);
  }

  @override
  Future<PickedPhoto> take() => _pick('take');

  @override
  Future<PickedPhoto> choose() => _pick('choose');

  @override
  Future<PickedPhoto?> recoverLost() async {
    final String? path = lost;
    lost = null;
    if (path == null) {
      return null;
    }
    alive.add(path);
    return PickedPhoto(path);
  }

  @override
  Future<void> discard(PickedPhoto photo) async => alive.remove(photo.path);
}

/// Öffnet jedes Foto als [picture] und macht daraus vier Bytes.
class FakePhotoPreparer implements PhotoPreparer {
  /// Erzeugt ihn. Das Bild gehört dem Test.
  FakePhotoPreparer(this.picture, {this.width = 1600, this.height = 1200});

  /// Was der Schirm zeigt.
  final ui.Image picture;

  /// Maße, in denen zugeschnitten wird.
  final int width;

  /// Siehe [width].
  final int height;

  /// Lässt das Öffnen scheitern.
  PhotoTrouble? failOpen;

  /// Lässt das Aufbereiten scheitern.
  PhotoTrouble? failPrepare;

  /// Die Ausschnitte, die fertig wurden.
  final List<PhotoCrop> crops = <PhotoCrop>[];

  /// Was als fertige Datei herauskommt, sonst Zählbytes.
  Uint8List? result;

  /// Hält das Aufbereiten an.
  Future<void>? hold;

  @override
  Future<OpenPhoto> open(PickedPhoto photo) async {
    if (failOpen case final PhotoTrouble trouble) {
      throw PhotoFailure(trouble);
    }
    return OpenPhoto(width: width, height: height, picture: picture.clone());
  }

  @override
  Future<PreparedPhoto> prepare(PickedPhoto photo, PhotoCrop crop) async {
    await hold;
    if (failPrepare case final PhotoTrouble trouble) {
      throw PhotoFailure(trouble);
    }
    crops.add(crop);
    return PreparedPhoto(
      bytes: result ?? Uint8List.fromList(<int>[255, 216, crops.length]),
      width: crop.output.width,
      height: crop.output.height,
      sha256: '${crops.length}' * 64,
    );
  }
}

/// Die Ablage im Speicher. Überlebt im Test einen „Neustart“ der App.
class FakePhotoFiles implements PhotoFiles {
  /// `<Konto>/<Name>` zu Inhalt.
  final Map<String, Uint8List> files = <String, Uint8List>{};

  /// Kein Platz mehr.
  bool isFull = false;

  /// Das Handy gibt den Ordner nicht her.
  bool isStuck = false;

  int _count = 0;

  @override
  Future<String> keep(String account, Uint8List jpeg) async {
    if (isFull) {
      throw const PhotoFailure(PhotoTrouble.notSaved);
    }
    final String name = 'foto-${_count++}.jpg';
    files['$account/$name'] = jpeg;
    return name;
  }

  @override
  Future<Uint8List?> read(String account, String file) async =>
      files['$account/$file'];

  @override
  Future<void> delete(String account, String file) async =>
      files.remove('$account/$file');

  @override
  Future<void> deleteAll(String account) async {
    if (isStuck) {
      throw const PhotoFailure(PhotoTrouble.notSaved);
    }
    files.removeWhere((String key, _) => key.startsWith('$account/'));
  }

  @override
  Future<void> sweep(String? Function(String account) inUse) async =>
      files.removeWhere((String key, _) {
        final [String account, String name] = key.split('/');
        return inUse(account) != name;
      });
}

/// An welchem Schritt [FakeSubmissionPhotoRepository] abbricht.
enum PhotoStep {
  /// Platz holen.
  reserve,

  /// Datei hochladen.
  put,

  /// Prüfen lassen.
  confirm,
}

/// Ein Server für Fotos nach dem Vertrag aus P127: dieselbe Kennung bekommt
/// denselben Platz, ein neuer Platz ersetzt das alte Foto, und an einer
/// eingereichten Geschichte lässt sich nichts mehr reservieren.
class FakeSubmissionPhotoRepository implements SubmissionPhotoRepository {
  /// Erzeugt ihn zu den Geschichten von [_stories].
  FakeSubmissionPhotoRepository(this._stories);

  final FakeSubmissionRepository _stories;

  /// `upload <Einreichung> <Kennung>` und `remove <Einreichung>`.
  final List<String> calls = <String>[];

  /// Was der Server je Einreichung als Foto hat, nach der Prüfsumme.
  final Map<String, String> photos = <String, String>{};

  /// Wie viele Plätze vergeben wurden.
  int reserved = 0;

  /// Eine Ablehnung für jedes Hochladen.
  SubmissionFailureKind? refuses;

  /// Verliert die Antwort nach diesem Schritt.
  PhotoStep? losesAnswerAfter;

  /// Lässt das Entfernen scheitern.
  SubmissionFailureKind? failRemove;

  /// Lässt das Zurückziehen scheitern.
  SubmissionFailureKind? failWithdraw;

  /// Hält das Zurückziehen an.
  Future<void>? holdWithdraw;

  /// Das nächste Zurückziehen kommt an, nur die Antwort nicht.
  bool losesWithdrawAnswer = false;

  /// Alle vergebenen Plätze sind verfallen.
  void expireAll() => _expired.addAll(_places.keys);

  final Map<String, PhotoStep> _places = <String, PhotoStep>{};
  final Set<String> _expired = <String>{};

  /// Was [mine] liefert.
  Map<String, SubmissionPhoto> states = <String, SubmissionPhoto>{};

  /// Wie oft danach gefragt wurde.
  int loads = 0;

  @override
  Future<void> upload(
    String account, {
    required String submissionId,
    required Uint8List jpeg,
    required String sha256,
    required String rightsVersion,
    required String operation,
  }) async {
    calls.add('upload $submissionId $operation');
    if (_stories.isOffline) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    if (refuses case final SubmissionFailureKind kind) {
      throw SubmissionFailure(kind);
    }
    if (!_places.containsKey(operation)) {
      if (_stories.stateOf(submissionId) != SubmissionState.draft) {
        throw const SubmissionFailure(SubmissionFailureKind.conflict);
      }
      reserved++;
      photos.remove(submissionId);
      _places[operation] = PhotoStep.reserve;
    }
    _mayLose(PhotoStep.reserve);
    if (_places[operation] == PhotoStep.confirm) {
      return;
    }
    if (_expired.contains(operation)) {
      throw const SubmissionFailure(SubmissionFailureKind.photoExpired);
    }
    _places[operation] = PhotoStep.put;
    _mayLose(PhotoStep.put);
    _places[operation] = PhotoStep.confirm;
    photos[submissionId] = sha256;
    states = <String, SubmissionPhoto>{
      ...states,
      submissionId: (
        id: 'p$reserved',
        state: SubmissionPhotoState.uploaded,
        reason: null,
        isReplaced: false,
      ),
    };
    _mayLose(PhotoStep.confirm);
  }

  void _mayLose(PhotoStep step) {
    if (losesAnswerAfter == step) {
      losesAnswerAfter = null;
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
  }

  @override
  Future<void> remove(String account, {required String submissionId}) async {
    calls.add('remove $submissionId');
    if (_stories.isOffline) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    if (failRemove case final SubmissionFailureKind kind) {
      throw SubmissionFailure(kind);
    }
    photos.remove(submissionId);
  }

  @override
  Future<void> withdraw(String account, {required String photoId}) async {
    calls.add('withdraw $photoId');
    await holdWithdraw;
    if (_stories.isOffline) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    if (failWithdraw case final SubmissionFailureKind kind) {
      throw SubmissionFailure(kind);
    }
    final Set<String> gone = <String>{
      for (final MapEntry<String, SubmissionPhoto> entry in states.entries)
        if (entry.value.id == photoId) entry.key,
    };
    photos.removeWhere((String story, _) => gone.contains(story));
    states = <String, SubmissionPhoto>{...states}
      ..removeWhere((String story, _) => gone.contains(story));
    if (losesWithdrawAnswer) {
      losesWithdrawAnswer = false;
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
  }

  @override
  Future<Map<String, SubmissionPhoto>> mine(String account) async {
    loads++;
    if (_stories.isOffline) {
      throw const SubmissionFailure(SubmissionFailureKind.unavailable);
    }
    return states;
  }
}
