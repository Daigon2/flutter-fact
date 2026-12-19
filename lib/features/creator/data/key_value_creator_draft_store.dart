import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/creator/domain/submission_repository.dart';

/// [CreatorDraftStore] im Gerätespeicher (P66).
///
/// Die PWA legt den Entwurf unter `fact_creator_draft` ab, ohne Konto
/// (`screen-creator.jsx:18`), und `clearUserScope` nimmt ihn beim Abmelden
/// nicht mit (`storage.jsx:99-103`): der Nächste am Gerät sah Titel, Text und
/// Quelle des Vorgängers (E-174). Hier liegt er unter
/// `fact_creator_draft.<Konto>`, und das Abmelden löscht diesen Schlüssel
/// (`accountScopedKeys`). Einen Entwurf des Gastes gibt es nicht: ohne Konto
/// öffnet der Creator gar nicht.
final class KeyValueCreatorDraftStore implements CreatorDraftStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueCreatorDraftStore(this._store);

  /// Der Schlüssel der PWA, hier nur als Präfix.
  static const String storageKey = 'fact_creator_draft';

  /// Der Schlüssel für [account].
  static String storageKeyFor(String account) => '$storageKey.$account';

  final KeyValueStore _store;

  @override
  Map<String, Object?>? read(String account) {
    final String? raw = _store.readString(storageKeyFor(account));
    if (raw == null) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      return decoded is Map<String, Object?> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(String account, Map<String, Object?>? draft) async {
    final String key = storageKeyFor(account);
    if (draft == null) {
      await _store.remove(key);
    } else {
      await _store.writeString(key, jsonEncode(draft));
    }
  }
}
