import 'dart:typed_data';

import 'package:fact_app/features/editorial/data/editorial_calls.dart';
import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter für Fotos in der Redaktion (P127, F11).
///
/// Der Vertrag steht als Vorschlag in `20261223150000_story_photos.sql`. Die
/// Datei ist privat und kommt mit dem Token im Kopf der Anfrage. Signierte
/// Adressen gibt es nicht, also kann auch keine in ein Protokoll geraten.
class SupabaseEditorialPhotoRepository implements EditorialPhotoRepository {
  /// Erzeugt den Adapter.
  SupabaseEditorialPhotoRepository(
    this._client, {
    Duration timeout = const Duration(seconds: 15),
    this._pictureTimeout = const Duration(seconds: 30),
  }) : _calls = EditorialCalls(_client, timeout);

  /// Mehr gibt der Server nicht her, und einen Zeiger für weitere kennt er
  /// nicht. Entschiedene machen Platz für die nächsten.
  static const int listLimit = 200;

  final SupabaseClient _client;
  final Duration _pictureTimeout;
  final EditorialCalls _calls;

  @override
  Future<List<ReviewPhoto>> photosToReview(String account) async {
    final Object? answer = await _call(
      account,
      'list_submission_photos',
      const <String, Object?>{'p_limit': listLimit},
    );
    return answer is List<Object?>
        ? <ReviewPhoto>[for (final Object? row in answer) ?_photoFrom(row)]
        : throw const EditorialFailure(
            EditorialFailureKind.unexpected,
            code: 'unreadable',
          );
  }

  /// `null`, wenn sich darüber nichts entscheiden ließe.
  static ReviewPhoto? _photoFrom(Object? row) {
    if (row case {
      'media_id': final String id,
      'submission_id': final String submissionId,
      'path': final String path,
      'changed_at': final String changed,
    }) {
      final DateTime? changedAt = DateTime.tryParse(changed);
      final ReviewPhotoState? state = ReviewPhotoState.ofName(row['state']);
      if (changedAt == null ||
          state == null ||
          state == ReviewPhotoState.rejected ||
          state == ReviewPhotoState.removed) {
        return null;
      }
      final (int width, int height) = switch ((row['width'], row['height'])) {
        (final int width, final int height) when width > 0 && height > 0 => (
          width,
          height,
        ),
        _ => (4, 3),
      };
      return ReviewPhoto(
        id: id,
        submissionId: submissionId,
        path: path,
        state: state,
        isStoryOpen: row['submission_state'] == 'submitted',
        width: width,
        height: height,
        changedAt: changedAt,
        altTexts: photoTextsOf(row['alt_texts']),
        wasRestored: row['restored_at'] != null,
        reports: <PhotoReport>[
          if (row['reports'] case final List<Object?> reports)
            for (final Object? report in reports)
              if (report case {'reason': final String reason})
                PhotoReport(
                  reason: reason,
                  details: switch (report['details']) {
                    final String details when details.trim().isNotEmpty =>
                      details.trim(),
                    _ => null,
                  },
                ),
        ],
      );
    }
    return null;
  }

  @override
  Future<Uint8List> picture(String account, String path) async {
    _calls.ensureAccount(account);
    final Uint8List bytes;
    try {
      // Der Server lässt nur den Weg `/object/authenticated/…` zu. Mit diesem
      // Namen statt eines Speichers baut die Bibliothek genau ihn.
      bytes = await _client.storage
          .from('authenticated')
          .download(path)
          .timeout(_pictureTimeout);
    } on StorageException catch (error) {
      // Der Server sagt nicht, ob eine Datei fehlt oder nur nicht mehr gezeigt
      // werden darf.
      throw EditorialFailure(switch (error.statusCode) {
        '400' || '403' || '404' => EditorialFailureKind.gone,
        _ => EditorialFailureKind.offline,
      }, code: 'picture ${error.statusCode}');
    } on Exception catch (error) {
      throw EditorialFailure(
        EditorialFailureKind.offline,
        code: 'picture ${error.runtimeType}',
      );
    }
    _calls.ensureAccount(account);
    return bytes.isEmpty
        ? throw const EditorialFailure(
            EditorialFailureKind.gone,
            code: 'picture empty',
          )
        : bytes;
  }

  @override
  Future<void> review(
    String account,
    PhotoReview review, {
    required String operation,
  }) => _call(account, 'review_submission_photo', <String, Object?>{
    'p_media_id': review.photo.id,
    'p_decision': review.action.name,
    'p_reason': review.reason?.serverName,
    'p_texts': review.action == PhotoAction.approve
        ? <Object?>[
            for (final MapEntry(key: code, value: text)
                in review.altTexts.entries)
              <String, Object?>{'language_code': code, 'alt_text': text},
          ]
        : null,
    'p_operation': operation,
  });

  /// Eine blanke 404 heißt hier dasselbe wie eine unbekannte Funktion.
  Future<Object?> _call(
    String account,
    String function,
    Map<String, Object?> params,
  ) async {
    try {
      return await _calls.rpc(account, function, params);
    } on EditorialFailure catch (failure) {
      if (failure.code == '404') {
        throw const EditorialFailure(
          EditorialFailureKind.notAvailableYet,
          code: '404',
        );
      }
      rethrow;
    }
  }
}
