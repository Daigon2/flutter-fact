import 'dart:async';
import 'dart:typed_data';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/creator/domain/submission_photo_repository.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:fact_app/services/supabase/edge_function_call.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter für Fotos zu Einreichungen (P127, F8).
///
/// Der Vertrag steht als Vorschlag in `20261223150000_story_photos.sql` und in
/// der Edge Function `submission-photo`. Ein Server ohne beides antwortet mit
/// „gibt es nicht“; daraus wird [SubmissionFailureKind.photoOff], und die
/// Geschichte lässt sich ohne Foto abschicken.
class SupabaseSubmissionPhotoRepository implements SubmissionPhotoRepository {
  /// Erzeugt den Adapter. [_uploadTimeout] ist länger: zwei Megabyte brauchen
  /// im Funkloch ihre Zeit.
  SupabaseSubmissionPhotoRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
    this._uploadTimeout = const Duration(seconds: 60),
  });

  /// Holt einen Platz.
  static const String reserveFunction = 'reserve_submission_photo';

  /// Wie es um den Platz steht.
  static const String checkFunction = 'photo_to_check';

  /// Die eigenen Fotos.
  static const String listFunction = 'get_my_submission_photos';

  /// Nimmt eines weg.
  static const String removeFunction = 'remove_submission_photo';

  /// Prüft die hochgeladene Datei.
  static const String confirmFunction = 'submission-photo';

  /// Der Eingang.
  static const String bucket = 'submission-photos';

  final SupabaseClient _client;
  final Duration _timeout;
  final Duration _uploadTimeout;

  @override
  Future<void> upload(
    String account, {
    required String submissionId,
    required Uint8List jpeg,
    required String sha256,
    required String rightsVersion,
    required String operation,
  }) async {
    final ({String media, String path}) place = _placeOf(
      await _rpc(account, reserveFunction, <String, Object?>{
        'p_submission_id': submissionId,
        'p_byte_size': jpeg.length,
        'p_sha256': sha256,
        'p_rights_version': rightsVersion,
        'p_operation': operation,
      }),
    );
    // Eine Wiederholung bekommt den Platz von damals. Vielleicht liegt das Foto
    // schon dort, oder er gilt nicht mehr. Ein Hochladen, das der Speicher
    // ablehnt, hält die Verbindung fest (E-536), darum vorher fragen.
    final Object? now = await _rpc(account, checkFunction, <String, Object?>{
      'p_media_id': place.media,
    });
    if (_isThere(now is Map ? now['state'] : null)) {
      return;
    }
    await _put(account, place, jpeg);
    try {
      await _confirm(account, place.media);
    } on _WrongFile {
      // Unterwegs beschädigt. Der Server hat sie verworfen, der Platz gilt noch.
      await _put(account, place, jpeg);
      try {
        await _confirm(account, place.media);
      } on _WrongFile {
        throw const SubmissionFailure(SubmissionFailureKind.photoRefused);
      }
    }
  }

  @override
  Future<void> remove(String account, {required String submissionId}) async {
    for (final _Row row in await _rows(account)) {
      if (row.submission == submissionId &&
          row.photo.state != SubmissionPhotoState.rejected &&
          row.photo.state != SubmissionPhotoState.removed) {
        await _rpc(account, removeFunction, <String, Object?>{
          'p_media_id': row.media,
          'p_operation': newOperationId(),
        });
      }
    }
  }

  @override
  Future<void> withdraw(String account, {required String photoId}) async {
    final Object? answer;
    try {
      answer = await _rpc(account, removeFunction, <String, Object?>{
        'p_media_id': photoId,
        // Der Server nimmt es auch ein zweites Mal hin. Eine feste Kennung für
        // die Wiederholung braucht es deshalb nicht.
        'p_operation': newOperationId(),
      });
    } on SubmissionFailure catch (failure) {
      // 42501 heißt fremd oder längst gelöscht. Nennt die eigene Liste es
      // nicht, gibt es nichts mehr zu entfernen.
      if (failure.kind == SubmissionFailureKind.photoRefused &&
          !(await _rows(account)).any((_Row row) => row.media == photoId)) {
        return;
      }
      rethrow;
    }
    if (answer case {'data': {'state': 'removed'}}) {
      return;
    }
    throw const SubmissionFailure(
      SubmissionFailureKind.unavailable,
      'unreadable',
    );
  }

  @override
  Future<Map<String, SubmissionPhoto>> mine(String account) async =>
      <String, SubmissionPhoto>{
        for (final _Row row in await _rows(account)) row.submission: row.photo,
      };

  Future<List<_Row>> _rows(String account) async {
    final Object? answer;
    try {
      answer = await _rpc(account, listFunction, const <String, Object?>{});
    } on SubmissionFailure catch (failure) {
      if (failure.kind == SubmissionFailureKind.photoOff) {
        // Der Server kennt keine Fotos, also hat dort auch niemand eines.
        return const <_Row>[];
      }
      rethrow;
    }
    return <_Row>[
      if (answer is List<Object?>)
        for (final Object? row in answer)
          if (row case {
            'media_id': final String media,
            'submission_id': final String submission,
          })
            (
              media: media,
              submission: submission,
              photo: (
                id: media,
                state: SubmissionPhotoState.ofName(row['state']),
                reason: SubmissionPhotoReason.ofName(row['reject_reason']),
                isReplaced: row['replaced_by_editors'] == true,
              ),
            ),
    ];
  }

  static ({String media, String path}) _placeOf(Object? answer) =>
      switch (answer) {
        {'data': {'media_id': final String media, 'path': final String path}} =>
          (media: media, path: path),
        _ => throw const SubmissionFailure(
          SubmissionFailureKind.unavailable,
          'unreadable',
        ),
      };

  /// Ob ein Foto mit [state] angekommen ist. `false`, solange die Datei fehlt.
  static bool _isThere(Object? state) =>
      switch (SubmissionPhotoState.ofName(state)) {
        SubmissionPhotoState.reserved => false,
        SubmissionPhotoState.uploaded ||
        SubmissionPhotoState.approved ||
        SubmissionPhotoState.published ||
        SubmissionPhotoState.hidden => true,
        // Ersetzt, entfernt oder abgelehnt: dieser Platz ist verbraucht.
        SubmissionPhotoState.rejected || SubmissionPhotoState.removed =>
          throw const SubmissionFailure(SubmissionFailureKind.photoExpired),
        SubmissionPhotoState.unknown => throw const SubmissionFailure(
          SubmissionFailureKind.unavailable,
          'unreadable',
        ),
      };

  /// Lädt hoch. Danach liegt die Datei dort, oder es kommt ein Fehler.
  Future<void> _put(
    String account,
    ({String media, String path}) place,
    Uint8List jpeg,
  ) async {
    _ensureAccount(account);
    SubmissionFailureKind failure;
    try {
      await _client.storage
          .from(bucket)
          .uploadBinary(
            place.path,
            jpeg,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          )
          .timeout(_uploadTimeout);
      return;
    } on StorageException catch (error) {
      if (error.statusCode == '409' || error.error == 'Duplicate') {
        // Beim letzten Mal kam sie an, nur die Antwort nicht.
        return;
      }
      failure = switch (error.statusCode) {
        '401' || '403' => SubmissionFailureKind.photoExpired,
        '413' || '415' => SubmissionFailureKind.photoRefused,
        _ => SubmissionFailureKind.unavailable,
      };
    } on Exception {
      failure = SubmissionFailureKind.unavailable;
    }
    if (failure == SubmissionFailureKind.unavailable &&
        await _isUploaded(account, place.media)) {
      return;
    }
    throw SubmissionFailure(failure, 'upload');
  }

  /// Ob eine Datei trotz Fehler ankam. Sonst scheiterte jede Wiederholung an ihr.
  Future<bool> _isUploaded(String account, String media) async {
    try {
      await _confirm(account, media);
      return true;
    } on _WrongFile {
      return false;
    } on SubmissionFailure {
      return false;
    }
  }

  Future<void> _confirm(String account, String media) async {
    _ensureAccount(account);
    final Object? answer;
    try {
      answer = await EdgeFunctionCall(
        _client.functions,
        confirmFunction,
        question: <String, Object?>{'action': 'confirm', 'media_id': media},
        timeout: _uploadTimeout,
      ).answer;
    } on EdgeFunctionFailure catch (failure) {
      if (failure.code == 'wrong_file') {
        throw const _WrongFile();
      }
      throw SubmissionFailure(switch (failure.code) {
        'not_a_jpeg' ||
        'rotated_picture' ||
        'wrong_dimensions' ||
        'invalid_request' ||
        'forbidden' => SubmissionFailureKind.photoRefused,
        'conflict' => SubmissionFailureKind.photoExpired,
        'sign_in_required' => SubmissionFailureKind.account,
        null when failure.status == 404 => SubmissionFailureKind.photoOff,
        _ => SubmissionFailureKind.unavailable,
      }, 'confirm ${failure.status} ${failure.code}');
    }
    _ensureAccount(account);
    if (!_isThere(answer is Map ? answer['state'] : null)) {
      throw const SubmissionFailure(
        SubmissionFailureKind.unavailable,
        'still_reserved',
      );
    }
  }

  Future<Object?> _rpc(
    String account,
    String function,
    Map<String, Object?> params,
  ) async {
    _ensureAccount(account);
    final Object? answer;
    try {
      answer = await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error) {
      throw SubmissionFailure(switch (error.code) {
        // Das Konto stimmt, siehe oben: diese Geschichte nimmt hier keines.
        '42501' || '22023' => SubmissionFailureKind.photoRefused,
        '40001' => SubmissionFailureKind.photoExpired,
        '54000' => SubmissionFailureKind.photoLimit,
        // Schon eingereicht: `_Sending` fragt nach, was daraus wurde.
        '55000' => SubmissionFailureKind.conflict,
        // Die Funktion gibt es nicht.
        'PGRST202' || '42883' => SubmissionFailureKind.photoOff,
        _ => SubmissionFailureKind.unavailable,
      }, '$function ${error.code}');
    } on Exception {
      throw SubmissionFailure(SubmissionFailureKind.unavailable, function);
    }
    _ensureAccount(account);
    return answer;
  }

  void _ensureAccount(String account) {
    if (_client.auth.currentUser?.id != account) {
      throw const SubmissionFailure(
        SubmissionFailureKind.account,
        'account_changed',
      );
    }
  }
}

typedef _Row = ({String media, String submission, SubmissionPhoto photo});

/// Die Datei fehlt oder ist nicht die angekündigte.
class _WrongFile implements Exception {
  const _WrongFile();
}
