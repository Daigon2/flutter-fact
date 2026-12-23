import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/last_standing_store.dart';

/// [LastStandingStore] auf dem Gerätespeicher (P117).
///
/// Zwei Schlüssel je Konto, gespeichert als `100,40,20` und `3`. Beide gehören
/// zum Konto: `accountScopedKeys` löscht sie beim Abmelden. Was sich nicht
/// lesen lässt, gilt als nie gesehen.
final class KeyValueLastStandingStore implements LastStandingStore {
  /// Baut auf dem Gerätespeicher aus `bootstrap()` auf.
  const KeyValueLastStandingStore(this._store);

  /// Schlüssel für Münzen, XP und Punkte von [account].
  static String progressKeyFor(String account) => 'fact_last_progress.$account';

  /// Schlüssel für die Zahl der Medaillen von [account].
  static String medalsKeyFor(String account) => 'fact_last_medals.$account';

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

  static int? _count(String raw) {
    final int? value = int.tryParse(raw);
    return value == null || value < 0 ? null : value;
  }
}
