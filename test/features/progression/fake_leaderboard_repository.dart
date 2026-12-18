import 'dart:async';

import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';

/// Rangliste ohne Server. Antworten lassen sich anhalten und scheitern.
class FakeLeaderboardRepository implements LeaderboardRepository {
  /// Die Liste für jeden Filter ohne eigenen Eintrag in [boards].
  List<RankedPlayer> players = <RankedPlayer>[];

  /// Listen je Filter (P24).
  Map<LeaderboardFilter, List<RankedPlayer>> boards =
      <LeaderboardFilter, List<RankedPlayer>>{};

  /// Der eigene Eintrag für jeden Filter ohne eigenen Eintrag in [ownBoards].
  Map<String, RankedPlayer?> ownByAccount = <String, RankedPlayer?>{};

  /// Eigene Einträge je Konto und Filter (P24).
  Map<(String, LeaderboardFilter), RankedPlayer?> ownBoards =
      <(String, LeaderboardFilter), RankedPlayer?>{};

  /// Abweichende Karten; ohne Eintrag gilt, was oben steht.
  Map<String, RankedPlayer?> cards = <String, RankedPlayer?>{};
  bool offline = false;

  /// Hält `own` für ein Konto an, bis der Test es freigibt.
  final Map<String, Completer<void>> holdOwn = <String, Completer<void>>{};

  /// Hält `top` an, bis der Test es freigibt.
  Completer<void>? holdTop;

  /// Konten, die der Server ausgeblendet hat.
  final Set<String> hidden = <String>{};

  /// Jeder angekommene Schreibversuch des Schalters.
  final List<(String, bool)> visibilityWrites = <(String, bool)>[];

  /// Halten Lesen und Schreiben des Schalters an.
  Completer<void>? holdRead;
  Completer<void>? holdWrite;

  /// Der Server schreibt, die Antwort kommt nicht an.
  bool loseNextVisibilityAnswer = false;

  /// Der Server antwortet mit dem alten Stand.
  bool confirmInstead = false;

  /// Nach dem Schreiben ist das Netz weg.
  bool offlineAfterWrite = false;

  int topReads = 0;
  final List<LeaderboardFilter> topFilters = <LeaderboardFilter>[];
  final List<LeaderboardFilter> ownFilters = <LeaderboardFilter>[];
  int visibilityReads = 0;
  final List<String> ownReads = <String>[];
  final List<String> cardReads = <String>[];

  void _checkNetwork() {
    if (offline) {
      throw const LeaderboardUnavailable('SocketException');
    }
  }

  @override
  Future<List<RankedPlayer>> top({
    required LeaderboardFilter filter,
    required int limit,
  }) async {
    topReads++;
    topFilters.add(filter);
    await holdTop?.future;
    _checkNetwork();
    return (boards[filter] ?? players).take(limit).toList();
  }

  @override
  Future<RankedPlayer?> card(String handle) async {
    cardReads.add(handle);
    _checkNetwork();
    return cards.containsKey(handle)
        ? cards[handle]
        : <RankedPlayer>[
            ...players,
            ...ownByAccount.values.nonNulls,
          ].where((p) => p.handle == handle).firstOrNull;
  }

  @override
  Future<RankedPlayer?> own(
    String userId, {
    required LeaderboardFilter filter,
  }) async {
    ownReads.add(userId);
    ownFilters.add(filter);
    await holdOwn[userId]?.future;
    _checkNetwork();
    if (hidden.contains(userId)) {
      return null;
    }
    return ownBoards.containsKey((userId, filter))
        ? ownBoards[(userId, filter)]
        : ownByAccount[userId];
  }

  @override
  Future<bool> isVisible(String userId) async {
    visibilityReads++;
    await holdRead?.future;
    _checkNetwork();
    return !hidden.contains(userId);
  }

  @override
  Future<bool> setVisible(String userId, {required bool visible}) async {
    visibilityWrites.add((userId, visible));
    await holdWrite?.future;
    _checkNetwork();
    if (confirmInstead) {
      return !visible;
    }
    visible ? hidden.remove(userId) : hidden.add(userId);
    offline = offlineAfterWrite;
    if (loseNextVisibilityAnswer) {
      loseNextVisibilityAnswer = false;
      throw const LeaderboardUnavailable('SocketException');
    }
    return visible;
  }
}
