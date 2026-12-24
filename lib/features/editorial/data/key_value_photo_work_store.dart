import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/editorial/domain/editorial_photo_repository.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';

/// [PhotoWorkStore] im Gerätespeicher (P127, F11). Darin stehen Urteil und
/// Beschreibungen, nie das Foto. Beim Abmelden geht der Schlüssel mit
/// (`accountScopedKeys`).
final class KeyValuePhotoWorkStore implements PhotoWorkStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValuePhotoWorkStore(this._store);

  /// Der Schlüssel für [account].
  static String storageKeyFor(String account) =>
      'fact_editorial_photos.$account';

  final KeyValueStore _store;

  @override
  Map<String, PhotoWork> read(String account) {
    try {
      final Object? decoded = jsonDecode(
        _store.readString(storageKeyFor(account)) ?? '[]',
      );
      return <String, PhotoWork>{
        if (decoded is List<Object?>)
          for (final Object? entry in decoded)
            if (PhotoWork.fromJson(entry) case final PhotoWork work)
              work.photoId: work,
      };
    } on FormatException {
      return <String, PhotoWork>{};
    }
  }

  @override
  Future<void> write(String account, Map<String, PhotoWork> works) =>
      works.isEmpty
      ? _store.remove(storageKeyFor(account))
      : _store.writeString(
          storageKeyFor(account),
          jsonEncode(<Object?>[
            for (final PhotoWork work in works.values) work.toJson(),
          ]),
        );
}
