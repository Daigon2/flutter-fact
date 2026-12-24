/// Der Weg eines Fotos zur Redaktion und zurück (P127, F8).
library;

import 'dart:typed_data';

import 'package:fact_app/features/creator/domain/submission_repository.dart';

/// Wo ein eingereichtes Foto steht. Der Server sagt es getrennt von der
/// Geschichte: beide werden einzeln entschieden.
enum SubmissionPhotoState {
  /// Der Platz ist vergeben, die Datei fehlt noch.
  reserved,

  /// Angekommen, die Redaktion entscheidet.
  uploaded,

  /// Freigegeben, die Geschichte noch nicht.
  approved,

  /// Zu sehen.
  published,

  /// Nach einer Meldung vorerst ausgeblendet.
  hidden,

  /// Von der Redaktion abgelehnt.
  rejected,

  /// Von der Redaktion wieder entfernt. Selbst entfernte nennt der Server nicht.
  removed,

  /// Ein Zustand, den diese Fassung der App nicht kennt.
  unknown;

  /// Der Zustand zu einem Namen des Servers.
  static SubmissionPhotoState ofName(Object? name) =>
      values.asNameMap()[name] ?? unknown;
}

/// Warum die Redaktion ein Foto nicht nahm.
enum SubmissionPhotoReason {
  /// Jemand ist zu erkennen.
  person,

  /// Ein Kennzeichen ist zu lesen.
  plate,

  /// Nicht dieser Ort.
  wrongPlace,

  /// Von jemand anderem.
  notOwn,

  /// Unscharf.
  blurry,

  /// Passt nicht.
  unsuitable;

  /// Der Grund zu einem Namen des Servers, `null` wenn keiner oder ein neuer
  /// dasteht.
  static SubmissionPhotoReason? ofName(Object? name) => switch (name) {
    'wrong_place' => wrongPlace,
    'not_own' => notOwn,
    _ => values.asNameMap()[name],
  };
}

/// Der Stand eines Fotos zu einer eigenen Geschichte.
typedef SubmissionPhoto = ({
  SubmissionPhotoState state,
  SubmissionPhotoReason? reason,

  /// Ob die Redaktion an der Stelle ein eigenes Bild zeigt.
  bool isReplaced,
});

/// Fotos zu Einreichungen. Jede Methode scheitert nur mit [SubmissionFailure].
abstract interface class SubmissionPhotoRepository {
  /// Bringt [jpeg] zu [submissionId]: Platz holen, hochladen, prüfen lassen.
  ///
  /// Mit derselben [operation] darf man das beliebig oft wiederholen; was schon
  /// geschehen ist, geschieht kein zweites Mal. Ist der Platz inzwischen
  /// verfallen, kommt [SubmissionFailureKind.photoExpired], und der nächste
  /// Versuch braucht eine neue Kennung.
  Future<void> upload(
    String account, {
    required String submissionId,
    required Uint8List jpeg,
    required String sha256,
    required String rightsVersion,
    required String operation,
  });

  /// Nimmt das Foto von [submissionId] weg. Ist dort keines, ist das kein
  /// Fehler.
  Future<void> remove(String account, {required String submissionId});

  /// Der Stand aller eigenen Fotos, nach Einreichung.
  Future<Map<String, SubmissionPhoto>> mine(String account);
}

/// Der untätige Standard: Fotos nimmt niemand an, und es gibt keine.
const SubmissionPhotoRepository unavailableSubmissionPhotoRepository =
    _UnavailableSubmissionPhotoRepository();

class _UnavailableSubmissionPhotoRepository
    implements SubmissionPhotoRepository {
  const _UnavailableSubmissionPhotoRepository();

  @override
  Future<void> upload(
    String account, {
    required String submissionId,
    required Uint8List jpeg,
    required String sha256,
    required String rightsVersion,
    required String operation,
  }) async => throw const SubmissionFailure(SubmissionFailureKind.photoOff);

  @override
  Future<void> remove(String account, {required String submissionId}) async {}

  @override
  Future<Map<String, SubmissionPhoto>> mine(String account) async =>
      const <String, SubmissionPhoto>{};
}
