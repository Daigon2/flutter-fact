import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/city/domain/city_intro_seen_store.dart';

/// [CityIntroSeenStore] auf dem Gerätespeicher (P43).
///
/// Eine JSON-Liste wie in der Quelle, aber mit Slugs statt deutscher Namen.
/// Ein unlesbarer Wert zählt als „noch nichts gesehen“: schlimmstenfalls
/// erscheint eine Einladung ein zweites Mal.
final class KeyValueCityIntroSeenStore implements CityIntroSeenStore {
  /// [_store] ist der geladene Gerätespeicher aus `bootstrap()`.
  const KeyValueCityIntroSeenStore(this._store);

  /// Schlüssel wie in der Quelle (`storage.jsx:223-235`).
  static const String storageKey = 'fact_seen_city_intros';

  final KeyValueStore _store;

  @override
  Set<String> readSeen() {
    final String? raw = _store.readString(storageKey);
    if (raw == null) {
      return const <String>{};
    }
    try {
      final Object? decoded = jsonDecode(raw);
      return decoded is List<Object?>
          ? decoded.whereType<String>().toSet()
          : const <String>{};
    } on FormatException {
      return const <String>{};
    }
  }

  @override
  Future<void> writeSeen(Set<String> slugs) =>
      _store.writeString(storageKey, jsonEncode(slugs.toList()..sort()));
}
