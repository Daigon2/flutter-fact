import 'package:fact_app/features/facts/domain/failures/save_fact_failure.dart';
import 'package:fact_app/features/facts/domain/repositories/saved_facts_repository.dart';
import 'package:fact_app/services/supabase/key_pages.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [SavedFactsRepository] über `public.saved_facts` und `public.set_saved`.
class SupabaseSavedFactsRepository implements SavedFactsRepository {
  /// Erzeugt den Adapter.
  SupabaseSavedFactsRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// Die Merkliste, jedes Konto sieht nur die eigene.
  static const String savedView = 'saved_facts';

  /// Merken und zurücknehmen.
  static const String setFunction = 'set_saved';

  final SupabaseClient _client;
  final Duration _timeout;

  @override
  Future<List<int>> savedFactIds(String userId) => _guarded(() async {
    final List<Map<String, dynamic>> rows = await readAllByKey(
      key: 'fact_id',
      fetchPage: (int? after) {
        final own = _client
            .from(savedView)
            .select('fact_id,saved_at')
            .eq('user_id', userId);
        return (after == null ? own : own.gt('fact_id', after))
            .order('fact_id', ascending: true)
            .limit(keyPageSize)
            .timeout(_timeout);
      },
    );
    return factIdsByTime(rows, timeColumn: 'saved_at');
  });

  @override
  Future<void> setSaved({
    required int factId,
    required bool saved,
    required String operationId,
  }) => _guarded(
    () => _client
        .rpc<Object?>(
          setFunction,
          params: <String, dynamic>{
            'p_fact_id': factId,
            'p_saved': saved,
            'p_operation': operationId,
          },
        )
        .timeout(_timeout),
  );

  static Future<T> _guarded<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (error, stackTrace) {
      // Wortlaut aus `private.set_saved`, `20261022102352`.
      throw error.code == '22023' && error.message == 'published fact required'
          ? SaveFactGone(code: '22023', stackTrace: stackTrace)
          : SaveFactUnavailable(
              code: error.code ?? 'unknown',
              stackTrace: stackTrace,
            );
    } on Object catch (error, stackTrace) {
      throw SaveFactUnavailable(
        code: error.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
  }
}
