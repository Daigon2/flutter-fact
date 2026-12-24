import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/editorial/domain/story_work.dart';
import 'package:fact_app/features/editorial/domain/story_work_store.dart';

/// [StoryWorkStore] im Gerätespeicher (P141). Beim Abmelden geht der Schlüssel
/// mit (`accountScopedKeys`).
final class KeyValueStoryWorkStore implements StoryWorkStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueStoryWorkStore(this._store);

  /// Der Schlüssel für [account].
  static String storageKeyFor(String account) => 'fact_editorial_work.$account';

  final KeyValueStore _store;

  @override
  Map<String, StoryWork> read(String account) {
    try {
      final Object? decoded = jsonDecode(
        _store.readString(storageKeyFor(account)) ?? '[]',
      );
      return <String, StoryWork>{
        if (decoded is List<Object?>)
          for (final Object? entry in decoded)
            if (StoryWork.fromJson(entry) case final StoryWork work)
              work.storyId: work,
      };
    } on FormatException {
      return <String, StoryWork>{};
    }
  }

  @override
  Future<void> write(String account, Map<String, StoryWork> works) =>
      works.isEmpty
      ? _store.remove(storageKeyFor(account))
      : _store.writeString(
          storageKeyFor(account),
          jsonEncode(<Object?>[
            for (final StoryWork work in works.values) work.toJson(),
          ]),
        );
}
