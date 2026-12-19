import 'package:fact_app/features/collection/domain/entities/collect_attempt.dart';
import 'package:fact_app/features/collection/domain/entities/collect_outcome.dart';
import 'package:fact_app/features/collection/domain/failures/collect_failure.dart';
import 'package:fact_app/features/collection/domain/repositories/collection_repository.dart';
import 'package:fact_app/services/supabase/key_pages.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [CollectionRepository] über `public.collect_fact`.
///
/// ADR-001: der Vendor-Client bleibt in der Datenschicht. Jede Ausnahme wird
/// hier zu einer [CollectFailure]; die Meldung des Servers geht nie mit.
class SupabaseCollectionRepository implements CollectionRepository {
  /// [_client] kommt aus `supabaseClientProvider`.
  SupabaseCollectionRepository(this._client);

  /// Name der RPC.
  static const String collectFunction = 'collect_fact';

  /// Die RPC für offline Gesammeltes, P09b.
  static const String recordOfflineFunction = 'record_offline_collection';

  /// Die View mit der Sammlung des eigenen Kontos.
  static const String collectedView = 'collected_facts';

  /// `22023` heißt bei `collect_fact` sechs verschiedene Dinge. Unterschieden
  /// wird über den Text, den die Migration festlegt; ein Test liest jeden
  /// Schlüssel dieser Tabelle aus den Migrationen nach. Ein Text, der hier
  /// fehlt, wird [CollectUnavailable] und nicht geraten.
  static final Map<String, CollectFailure Function(String code, StackTrace)>
  messageFailures = <String, CollectFailure Function(String, StackTrace)>{
    'outside 50 metre collection radius': (c, s) =>
        CollectOutOfRange(code: c, stackTrace: s),
    'GPS accuracy must be between 0 and 30 metres': (c, s) =>
        CollectGpsTooInaccurate(code: c, stackTrace: s),
    'GPS measurement exceeds 30s age or 5s future skew': (c, s) =>
        CollectMeasurementStale(code: c, stackTrace: s),
    'finite latitude/longitude required': (c, s) =>
        CollectInvalidPosition(code: c, stackTrace: s),
    'published located fact required': (c, s) =>
        CollectFactUnavailable(code: c, stackTrace: s),
    // `record_offline_collection` sagt es ohne „located".
    'published fact required': (c, s) =>
        CollectFactUnavailable(code: c, stackTrace: s),
    'live city required': (c, s) =>
        CollectFactUnavailable(code: c, stackTrace: s),
    'operation_id payload conflict': (c, s) =>
        CollectOperationConflict(code: c, stackTrace: s),
  };

  final SupabaseClient _client;

  @override
  Future<CollectOutcome> collect(CollectAttempt attempt) async {
    final Object? answer;
    try {
      answer = await _client.rpc<Object?>(
        collectFunction,
        params: <String, dynamic>{
          'p_fact_id': attempt.factId,
          'p_lat': attempt.latitude,
          'p_lng': attempt.longitude,
          'p_accuracy_m': attempt.accuracyMeters,
          'p_measured_at': attempt.measuredAtUtc.toIso8601String(),
          'p_operation': attempt.operationId,
        },
      );
    } on PostgrestException catch (error, stackTrace) {
      throw _translate(error, stackTrace);
    } catch (error, stackTrace) {
      throw CollectUnavailable(
        code: error.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
    return _outcome(answer);
  }

  @override
  Future<List<int>> collectedFactIds(String userId) async {
    try {
      final List<Map<String, dynamic>> rows = await readAllByKey(
        key: 'fact_id',
        fetchPage: (int? after) {
          final own = _client
              .from(collectedView)
              .select('fact_id,first_recorded_at')
              .eq('user_id', userId);
          return (after == null ? own : own.gt('fact_id', after))
              .order('fact_id', ascending: true)
              .limit(keyPageSize);
        },
      );
      return factIdsByTime(rows, timeColumn: 'first_recorded_at');
    } on PostgrestException catch (error, stackTrace) {
      throw _translate(error, stackTrace);
    } catch (error, stackTrace) {
      throw CollectUnavailable(
        code: error.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
  }

  @override
  Future<void> recordOffline({
    required int factId,
    required String operationId,
  }) async {
    try {
      await _client.rpc<Object?>(
        recordOfflineFunction,
        params: <String, dynamic>{
          'p_fact_id': factId,
          'p_operation': operationId,
        },
      );
    } on PostgrestException catch (error, stackTrace) {
      throw _translate(error, stackTrace);
    } catch (error, stackTrace) {
      throw CollectUnavailable(
        code: error.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
  }

  static CollectFailure _translate(PostgrestException error, StackTrace s) {
    final String code = error.code ?? 'unknown';
    if (code == '42501') {
      return CollectAccountRequired(code: code, stackTrace: s);
    }
    if (code == '22023') {
      final factory = messageFailures[error.message];
      if (factory != null) {
        return factory(code, s);
      }
    }
    return CollectUnavailable(code: code, stackTrace: s, reachedServer: true);
  }

  static CollectOutcome _outcome(Object? answer) {
    final Object? data = answer is Map ? answer['data'] : null;
    if (data is! Map) {
      throw const CollectUnavailable(
        code: 'collect_fact_without_data',
        reachedServer: true,
      );
    }
    try {
      return CollectOutcome(
        factId: (data['fact_id'] as num).toInt(),
        confirmedAtUtc: DateTime.parse(data['confirmed_at'] as String).toUtc(),
        rewarded: data['rewarded'] as bool,
        alreadyClaimed: data['already_claimed'] as bool,
        creditedCoins: (data['credited_coins'] as num).toInt(),
        creditedXp: (data['credited_xp'] as num).toInt(),
        creditedScore: (data['credited_score'] as num).toInt(),
        coinBalance: (data['coin_balance'] as num).toInt(),
        xp: (data['xp'] as num).toInt(),
        score: (data['score'] as num).toInt(),
      );
    } on Object catch (_, stackTrace) {
      // Ein fehlendes oder falsch getyptes Feld. Der Server hat gebucht, die
      // App versteht die Antwort nicht: kein Erfolg, den sie anzeigen könnte.
      throw CollectUnavailable(
        code: 'collect_fact_unreadable',
        stackTrace: stackTrace,
        reachedServer: true,
      );
    }
  }
}
