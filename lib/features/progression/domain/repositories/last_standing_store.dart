import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';

/// Der letzte Stand eines Kontos, den der Server genannt hat (P117, E-330).
///
/// Ohne Netz zeigt die App ihn statt einer Null. Er ist nur eine Anzeige:
/// gerechnet, gebucht und verglichen wird weiter mit dem, was der Server sagt.
abstract interface class LastStandingStore {
  /// Münzen, XP und Punkte von [account], oder `null`, wenn dieses Gerät sie
  /// noch nie gesehen hat.
  ProgressSnapshot? readProgress(String account);

  /// Merkt sich [progress].
  Future<void> writeProgress(String account, ProgressSnapshot progress);

  /// Wie viele Medaillen [account] verdient hat, oder `null`.
  int? readMedalCount(String account);

  /// Merkt sich [count].
  Future<void> writeMedalCount(String account, int count);
}

/// Vergisst beim Beenden alles. Für Tests und als Vorgabe ohne Komposition.
final class InMemoryLastStandingStore implements LastStandingStore {
  final Map<String, ProgressSnapshot> _progress = <String, ProgressSnapshot>{};
  final Map<String, int> _medals = <String, int>{};

  @override
  ProgressSnapshot? readProgress(String account) => _progress[account];

  @override
  Future<void> writeProgress(String account, ProgressSnapshot progress) async {
    _progress[account] = progress;
  }

  @override
  int? readMedalCount(String account) => _medals[account];

  @override
  Future<void> writeMedalCount(String account, int count) async {
    _medals[account] = count;
  }
}
