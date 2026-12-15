import 'package:fact_app/features/progression/domain/entities/progress_snapshot.dart';
import 'package:fact_app/features/progression/domain/repositories/progress_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Liest `public.wallet_balance` und `public.progress_totals`.
///
/// Beide Views hängen an `app.profiles` (left join), jedes Konto sieht dort
/// seine eigene Zeile, auch ohne Buchung (dann 0). Keine Zeile heißt: das
/// Profil entsteht gerade; der Stand ist dann ebenfalls 0.
class SupabaseProgressRepository implements ProgressRepository {
  /// Erzeugt den Adapter.
  SupabaseProgressRepository(this._client);

  /// Die View mit dem Münzstand.
  static const String walletView = 'wallet_balance';

  /// Die View mit XP und Ranglistenpunkten.
  static const String progressView = 'progress_totals';

  final SupabaseClient _client;

  @override
  Future<ProgressSnapshot> read(String userId) async {
    try {
      final List<Map<String, dynamic>> wallet = await _client
          .from(walletView)
          .select('coin_balance')
          .eq('user_id', userId)
          .limit(1);
      final List<Map<String, dynamic>> progress = await _client
          .from(progressView)
          .select('xp,score')
          .eq('user_id', userId)
          .limit(1);
      return ProgressSnapshot(
        coinBalance: _count(wallet, 'coin_balance'),
        xp: _count(progress, 'xp'),
        score: _count(progress, 'score'),
      );
    } on ProgressUnavailable {
      rethrow;
    } on PostgrestException catch (error) {
      throw ProgressUnavailable(error.code ?? 'unknown');
    } catch (error) {
      throw ProgressUnavailable(error.runtimeType.toString());
    }
  }

  static int _count(List<Map<String, dynamic>> rows, String column) {
    if (rows.isEmpty) {
      return 0;
    }
    final Object? value = rows.first[column];
    if (value is int && value >= 0) {
      return value;
    }
    throw ProgressUnavailable('unreadable_$column');
  }
}
