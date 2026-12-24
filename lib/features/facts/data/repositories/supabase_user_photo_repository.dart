import 'dart:typed_data';

import 'package:fact_app/features/facts/domain/entities/user_photo.dart';
import 'package:fact_app/features/facts/domain/repositories/user_photo_repository.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `get_story_photo` und die Datei dahinter (P127, F14).
///
/// Der Vertrag steht als Vorschlag in `20261223150000_story_photos.sql`. Der
/// Zugang steht im Kopf der Anfrage, nie in der Adresse.
class SupabaseUserPhotoRepository implements UserPhotoRepository {
  /// Erzeugt den Adapter.
  SupabaseUserPhotoRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
    this._pictureTimeout = const Duration(seconds: 30),
  });

  /// Welches Foto eine Geschichte hat.
  static const String functionName = 'get_story_photo';

  /// Nur diese Form: was sonst in der Antwort stünde, wird nie zur Adresse.
  static final RegExp _path = RegExp(r'^story-photos/[0-9a-f-]{36}\.jpg$');

  final SupabaseClient _client;
  final Duration _timeout;
  final Duration _pictureTimeout;

  /// Der Server kennt keine Fotos. Gilt bis zum nächsten Start, sonst fragte
  /// die App bei jeder Geschichte vergeblich.
  bool _isMissing = false;

  @override
  Future<UserPhoto?> of(FactId id) async {
    if (_isMissing) {
      return null;
    }
    final Object? answer;
    try {
      answer = await _client
          .rpc<Object?>(
            functionName,
            params: <String, Object?>{'p_fact_id': id.value},
          )
          .timeout(_timeout);
    } on PostgrestException catch (error) {
      if (error.code case 'PGRST202' || '42883' || '404') {
        _isMissing = true;
        return null;
      }
      throw UserPhotoFailure(error.code ?? 'unknown');
    } on Exception catch (error) {
      throw UserPhotoFailure('${error.runtimeType}');
    }
    return switch (answer) {
      {'media_id': final String media, 'path': final String path}
          when _path.hasMatch(path) =>
        UserPhoto(
          id: media,
          path: path,
          altTexts: <String, String>{
            if (answer['alt_texts'] case final Map<Object?, Object?> texts)
              for (final MapEntry<Object?, Object?> text in texts.entries)
                if ((text.key, text.value) case (
                  final String code,
                  final String words,
                ) when words.trim().isNotEmpty)
                  code: words.trim(),
          },
          authorName: switch (answer['author_name']) {
            final String name when name.trim().isNotEmpty => name.trim(),
            _ => null,
          },
        ),
      _ => null,
    };
  }

  @override
  Future<Uint8List?> picture(String path) async {
    try {
      // Der Server lässt nur den Weg `/object/authenticated/…` zu. Mit diesem
      // Namen statt eines Speichers baut die Bibliothek genau ihn.
      final Uint8List bytes = await _client.storage
          .from('authenticated')
          .download(path)
          .timeout(_pictureTimeout);
      return bytes.isEmpty ? null : bytes;
    } on StorageException catch (error) {
      // Ob die Datei fehlt oder nur nicht mehr gezeigt werden darf, sagt der
      // Server nicht.
      if (error.statusCode case '400' || '401' || '403' || '404') {
        return null;
      }
      throw UserPhotoFailure('picture ${error.statusCode}');
    } on Exception catch (error) {
      throw UserPhotoFailure('picture ${error.runtimeType}');
    }
  }
}
