import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/domain/trip_wishlist.dart';

/// [TripWishlistStore] im Gerätespeicher (P64).
///
/// Der Gast unter dem Schlüssel der PWA, `fact_trip_wishlist`, als
/// JSON-Liste. Ein Konto unter `fact_trip_wishlist.<Konto>`; diesen Schlüssel
/// löscht das Abmelden (`accountScopedKeys`). Ein kaputter Eintrag liest
/// sich wie eine leere Liste.
final class KeyValueTripWishlistStore implements TripWishlistStore {
  /// Erzeugt den Speicher über [_store].
  const KeyValueTripWishlistStore(this._store);

  /// Der Schlüssel des Gastes, wie in der PWA (`daily-story.jsx:16`).
  static const String storageKey = 'fact_trip_wishlist';

  /// Der Schlüssel für [account], `null` für den Gast.
  static String storageKeyFor(String? account) =>
      account == null ? storageKey : '$storageKey.$account';

  final KeyValueStore _store;

  @override
  List<String> read(String? account) {
    final String? raw = _store.readString(storageKeyFor(account));
    if (raw == null) {
      return const <String>[];
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List<Object?>) {
        return const <String>[];
      }
      return List<String>.unmodifiable(decoded.whereType<String>());
    } on FormatException {
      return const <String>[];
    }
  }

  @override
  Future<void> write(String? account, List<String> cities) async {
    final String key = storageKeyFor(account);
    if (cities.isEmpty) {
      await _store.remove(key);
    } else {
      await _store.writeString(key, jsonEncode(cities));
    }
  }
}
