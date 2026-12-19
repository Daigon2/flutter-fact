import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/progression/domain/entities/leaderboard_filter.dart';
import 'package:fact_app/features/progression/domain/entities/ranked_player.dart';
import 'package:fact_app/features/progression/domain/repositories/leaderboard_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Liest `get_ranking` und `get_my_ranking` (P24,
/// `20261218110000_ranking_city_week.sql`) und `get_player_card`, schreibt
/// die eigene Sichtbarkeit über `set_rankings_visibility`
/// (`20261023094152_public_progression_foundation.sql`).
class SupabaseLeaderboardRepository implements LeaderboardRepository {
  /// Liest über den Client, meldet an die Diagnosesenke.
  SupabaseLeaderboardRepository(
    this._client, {
    this._diagnostics = const SilentDiagnosticSink(),
    this._visibilityTimeout = const Duration(seconds: 10),
  });

  /// Die Liste je Stadt und Zeitraum.
  static const String listFunction = 'get_ranking';

  /// Der eigene Platz je Stadt und Zeitraum.
  static const String ownFunction = 'get_my_ranking';

  /// Ein einzelner Eintrag.
  static const String cardFunction = 'get_player_card';

  /// Setzt `show_in_rankings` am eigenen Konto, mit erwarteter Version.
  static const String visibilityFunction = 'set_rankings_visibility';

  /// Die View mit der eigenen Profilzeile.
  static const String profileView = 'profiles';

  /// Gemeldet, wenn eine Antwort fehlte oder unlesbar war.
  static const String unavailableEvent = 'progression.leaderboard_unavailable';

  final SupabaseClient _client;
  final DiagnosticSink _diagnostics;

  /// Ohne Grenze bliebe der Schalter bei totem Netz für immer gesperrt.
  final Duration _visibilityTimeout;

  @override
  Future<List<RankedPlayer>> top({
    required LeaderboardFilter filter,
    required int limit,
  }) => _guard(() async {
    final Object? answer = await _client.rpc<Object?>(
      listFunction,
      params: <String, dynamic>{..._filter(filter), 'p_limit': limit},
    );
    if (answer is! List<Object?>) {
      throw const LeaderboardUnavailable('unreadable_list');
    }
    return List<RankedPlayer>.unmodifiable(answer.map(_player));
  });

  @override
  Future<RankedPlayer?> card(String handle) => _guard(() => _card(handle));

  /// Der Server nimmt das Konto aus dem Token. Gilt gerade ein anderes als
  /// [userId], vor oder nach der Frage, wäre die Antwort dessen Platz.
  @override
  Future<RankedPlayer?> own(
    String userId, {
    required LeaderboardFilter filter,
  }) => _guard(() async {
    _requireAccount(userId);
    final Object? answer = await _client.rpc<Object?>(
      ownFunction,
      params: _filter(filter),
    );
    _requireAccount(userId);
    return answer == null ? null : _player(answer);
  });

  void _requireAccount(String userId) {
    if (_client.auth.currentUser?.id != userId) {
      throw const LeaderboardUnavailable('account_changed');
    }
  }

  static Map<String, dynamic> _filter(LeaderboardFilter filter) =>
      <String, dynamic>{
        'p_city': filter.city?.value,
        'p_period': switch (filter.period) {
          RankingPeriod.week => 'week',
          RankingPeriod.allTime => 'all',
        },
      };

  @override
  Future<bool> isVisible(String userId) => _guard(
    () async => (await _visibility(userId).timeout(_visibilityTimeout)).visible,
  );

  @override
  Future<bool> setVisible(String userId, {required bool visible}) => _guard(
    () =>
        _writeVisibility(userId, visible: visible).timeout(_visibilityTimeout),
  );

  Future<bool> _writeVisibility(String userId, {required bool visible}) async {
    final int version = (await _visibility(userId)).version;
    // Der Server nimmt das Konto aus dem Token, das jetzt gilt, und nicht aus
    // [userId]. Nach einem Kontowechsel träfe es den Falschen.
    if (_client.auth.currentUser?.id != userId) {
      throw const LeaderboardUnavailable('account_changed');
    }
    final Object? answer = await _client.rpc<Object?>(
      visibilityFunction,
      params: <String, dynamic>{
        'p_visible': visible,
        'p_expected_version': version,
        'p_operation': newOperationId(),
      },
    );
    if (answer case {'data': {'visible': final bool confirmed}}) {
      return confirmed;
    }
    throw const LeaderboardUnavailable('unreadable_visibility');
  }

  Future<({bool visible, int version})> _visibility(String userId) async {
    final List<Map<String, dynamic>> rows = await _client
        .from(profileView)
        .select('show_in_rankings,version')
        .eq('id', userId)
        .limit(1);
    if (rows.isEmpty) {
      throw const LeaderboardUnavailable('profile_missing');
    }
    if (rows.first case {
      'show_in_rankings': final bool visible,
      'version': final int version,
    }) {
      return (visible: visible, version: version);
    }
    throw const LeaderboardUnavailable('unreadable_visibility');
  }

  Future<RankedPlayer?> _card(String handle) async {
    final Object? answer = await _client.rpc<Object?>(
      cardFunction,
      params: <String, dynamic>{'p_public_handle': handle},
    );
    return answer == null ? null : _player(answer);
  }

  Future<T> _guard<T>(Future<T> Function() read) async {
    try {
      return await read();
    } on LeaderboardUnavailable catch (error, stackTrace) {
      throw _report(error, stackTrace);
    } on PostgrestException catch (error, stackTrace) {
      throw _report(
        LeaderboardUnavailable(error.code ?? 'unknown'),
        stackTrace,
      );
    } catch (error, stackTrace) {
      throw _report(
        LeaderboardUnavailable(error.runtimeType.toString()),
        stackTrace,
      );
    }
  }

  LeaderboardUnavailable _report(
    LeaderboardUnavailable error,
    StackTrace stackTrace,
  ) {
    _diagnostics.report(
      DiagnosticEvent(unavailableEvent, <String, String>{
        'code': error.code,
      }, stackTrace),
    );
    return error;
  }

  /// Ein Eintrag. Ein unlesbares Pflichtfeld verwirft die ganze Antwort: eine
  /// Liste, in der still jemand fehlt, wäre falsch. Eine unlesbare Medaille
  /// ist nur Zierde und fällt weg.
  static RankedPlayer _player(Object? row) {
    if (row is! Map<String, Object?>) {
      throw const LeaderboardUnavailable('unreadable_row');
    }
    return RankedPlayer(
      handle: _text(row, 'public_handle'),
      username: _text(row, 'username'),
      score: _count(row, 'score', min: 0),
      rank: _count(row, 'rank', min: 1),
      medals: _medals(row['medals']),
    );
  }

  static List<RankedMedal> _medals(Object? raw) => raw is! List<Object?>
      ? const <RankedMedal>[]
      : List<RankedMedal>.unmodifiable(<RankedMedal>[
          for (final Object? medal in raw)
            if (medal case {
              'key': final String key,
              'title': final String title,
            } when key.trim().isNotEmpty && title.trim().isNotEmpty)
              RankedMedal(key: key, title: title),
        ]);

  static String _text(Map<String, Object?> row, String field) {
    final Object? value = row[field];
    if (value is String && value.trim().isNotEmpty) {
      return value;
    }
    throw LeaderboardUnavailable('unreadable_$field');
  }

  static int _count(
    Map<String, Object?> row,
    String field, {
    required int min,
  }) {
    final Object? value = row[field];
    if (value is int && value >= min) {
      return value;
    }
    throw LeaderboardUnavailable('unreadable_$field');
  }
}
