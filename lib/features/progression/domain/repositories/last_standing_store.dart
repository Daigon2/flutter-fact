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

  /// Was [account] zuletzt trug und besaß, oder `null` (P121, E-554).
  LastOutfit? readOutfit(String account);

  /// Merkt sich [outfit].
  Future<void> writeOutfit(String account, LastOutfit outfit);
}

/// Schlüssel des Teils je Platz und aller Teile im Besitz.
typedef LastOutfit = ({Map<String, String> worn, Set<String> owned});

/// Vergisst beim Beenden alles. Für Tests und als Vorgabe ohne Komposition.
final class InMemoryLastStandingStore implements LastStandingStore {
  final Map<String, ProgressSnapshot> _progress = <String, ProgressSnapshot>{};
  final Map<String, int> _medals = <String, int>{};
  final Map<String, LastOutfit> _outfits = <String, LastOutfit>{};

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

  @override
  LastOutfit? readOutfit(String account) => _outfits[account];

  @override
  Future<void> writeOutfit(String account, LastOutfit outfit) async {
    _outfits[account] = outfit;
  }
}
