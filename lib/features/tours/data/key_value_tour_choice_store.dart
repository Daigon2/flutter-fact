import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/tours/domain/tour_choice_store.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_choice.dart';

/// [TourChoiceStore] auf dem Gerätespeicher, ein Schlüssel je Konto. Das
/// Abmelden löscht den des Kontos (`accountScopedKeys`).
///
/// Ein kaputter Eintrag liest sich wie keiner, der nächste Rundgang
/// überschreibt ihn.
final class KeyValueTourChoiceStore implements TourChoiceStore {
  /// [account] ist das Konto, `null` der Gast.
  const KeyValueTourChoiceStore(this._store, {this._account});

  /// Der Schlüssel des Gastes.
  static const String storageKey = 'fact_tour_choice';

  /// Der Schlüssel für [account].
  static String storageKeyFor(String? account) =>
      account == null ? storageKey : '$storageKey.$account';

  final KeyValueStore _store;
  final String? _account;

  @override
  TourChoice? read() {
    final String? raw = _store.readString(storageKeyFor(_account));
    if (raw == null) {
      return null;
    }
    try {
      return TourChoice.tryFromPayload(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> write(TourChoice choice) => _store.writeString(
    storageKeyFor(_account),
    jsonEncode(choice.toPayload()),
  );
}
