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

  /// Der Schlüssel der verworfenen Einreichungen von [account] (P110). Auch ihn
  /// löscht das Abmelden: was dann noch offen ist, steht wieder als „Nicht
  /// abgeschickt“ in „Meine Geschichten“ und lässt sich dort löschen.
  static String discardedKeyFor(String account) =>
      'fact_creator_discarded.$account';

  /// Der Schlüssel der verworfenen Entwürfe ohne Nummer (E-345). Darin steht
  /// auch ihr Text, also geht er beim Abmelden mit.
  static String lostSavesKeyFor(String account) =>
      'fact_creator_lost_saves.$account';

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
  Set<String> readDiscarded(String account) {
    try {
      final Object? decoded = jsonDecode(
        _store.readString(discardedKeyFor(account)) ?? '[]',
      );
      return <String>{
        if (decoded is List<Object?>) ...decoded.whereType<String>(),
      };
    } on FormatException {
      return const <String>{};
    }
  }

  @override
  Future<void> writeDiscarded(String account, Set<String> ids) => ids.isEmpty
      ? _store.remove(discardedKeyFor(account))
      : _store.writeString(discardedKeyFor(account), jsonEncode(ids.toList()));

  @override
  List<LostSave> readLostSaves(String account) {
    try {
      final Object? decoded = jsonDecode(
        _store.readString(lostSavesKeyFor(account)) ?? '[]',
      );
      return <LostSave>[
        if (decoded is List<Object?>)
          for (final Object? entry in decoded)
            if (entry case {
              'operation': final String operation,
              'payload': final String payload,
            })
              (operation: operation, payload: payload),
      ];
    } on FormatException {
      return const <LostSave>[];
    }
  }

  @override
  Future<void> writeLostSaves(String account, List<LostSave> saves) =>
      saves.isEmpty
      ? _store.remove(lostSavesKeyFor(account))
      : _store.writeString(
          lostSavesKeyFor(account),
          jsonEncode(<Map<String, String>>[
            for (final LostSave save in saves)
              <String, String>{
                'operation': save.operation,
                'payload': save.payload,
              },
          ]),
        );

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
