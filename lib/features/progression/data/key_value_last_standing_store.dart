import 'dart:convert';

import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/last_standing_store.dart';

/// [LastStandingStore] auf dem Gerätespeicher (P117).
///
/// Drei Schlüssel je Konto, gespeichert als `100,40,20`, `3` und JSON. Sie
/// gehören zum Konto: `accountScopedKeys` löscht sie beim Abmelden. Was sich
/// nicht lesen lässt, gilt als nie gesehen.
final class KeyValueLastStandingStore implements LastStandingStore {
  /// Baut auf dem Gerätespeicher aus `bootstrap()` auf.
  const KeyValueLastStandingStore(this._store);

  /// Schlüssel für Münzen, XP und Punkte von [account].
  static String progressKeyFor(String account) => 'fact_last_progress.$account';

  /// Schlüssel für die Zahl der Medaillen von [account].
  static String medalsKeyFor(String account) => 'fact_last_medals.$account';

  /// Schlüssel für das Outfit von [account].
  static String outfitKeyFor(String account) => 'fact_last_outfit.$account';

  final KeyValueStore _store;

  @override
  ProgressSnapshot? readProgress(String account) {
    final List<int?> parts = <int?>[
      for (final String part
          in _store.readString(progressKeyFor(account))?.split(',') ??
              const <String>[])
        _count(part),
    ];
    return switch (parts) {
      [final int coins, final int xp, final int score] => ProgressSnapshot(
        coinBalance: coins,
        xp: xp,
        score: score,
      ),
      _ => null,
    };
  }

  @override
  Future<void> writeProgress(String account, ProgressSnapshot progress) =>
      _store.writeString(
        progressKeyFor(account),
        '${progress.coinBalance},${progress.xp},${progress.score}',
      );

  @override
  int? readMedalCount(String account) =>
      _count(_store.readString(medalsKeyFor(account)) ?? '');

  @override
  Future<void> writeMedalCount(String account, int count) =>
      _store.writeString(medalsKeyFor(account), '$count');

  @override
  LastOutfit? readOutfit(String account) {
    final Object? saved;
    try {
      saved = jsonDecode(_store.readString(outfitKeyFor(account)) ?? 'null');
    } on FormatException {
      return null;
    }
    return switch (saved) {
      {
        'worn': final Map<String, dynamic> worn,
        'owned': final List<dynamic> owned,
      }
          when worn.values.every((Object? v) => v is String) &&
              owned.every((Object? v) => v is String) =>
        (
          worn: worn.cast<String, String>(),
          owned: owned.cast<String>().toSet(),
        ),
      _ => null,
    };
  }

  @override
  Future<void> writeOutfit(String account, LastOutfit outfit) =>
      _store.writeString(
        outfitKeyFor(account),
        jsonEncode(<String, Object>{
          'worn': outfit.worn,
          'owned': outfit.owned.toList(),
        }),
      );

  static int? _count(String raw) {
    final int? value = int.tryParse(raw);
    return value == null || value < 0 ? null : value;
  }
}
