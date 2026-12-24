import 'package:fact_app/features/editorial/domain/editorial_failure.dart';
import 'package:fact_app/features/editorial/domain/review_photo.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Ein Aufruf an den Server, wie ihn die beiden Adapter der Redaktion brauchen:
/// mit Zeitgrenze, nur für das genannte Konto, und jeder Fehler ist ein
/// [EditorialFailure].
final class EditorialCalls {
  /// Erzeugt sie. Ohne Antwort nach [timeout] gilt der Server als nicht
  /// erreichbar.
  const EditorialCalls(this._client, this.timeout);

  final SupabaseClient _client;

  /// Die Zeitgrenze.
  final Duration timeout;

  /// Ruft [function].
  Future<Object?> rpc(
    String account,
    String function,
    Map<String, Object?> params,
  ) async {
    ensureAccount(account);
    final Object? answer;
    try {
      answer = await _client
          .rpc<Object?>(function, params: params)
          .timeout(timeout);
    } on PostgrestException catch (error) {
      throw EditorialFailure(
        _kindOf(error),
        code: error.code,
        photoNow: ReviewPhotoState.ofName(error.details),
      );
    } on Exception catch (error) {
      throw EditorialFailure(
        EditorialFailureKind.offline,
        code: '${error.runtimeType}',
      );
    }
    ensureAccount(account);
    return answer;
  }

  static EditorialFailureKind _kindOf(PostgrestException error) =>
      switch (error.code) {
        // Derselbe Code für „keine Rolle“ und „gibt es nicht mehr“.
        '42501' when error.message.contains('submission not accessible') =>
          EditorialFailureKind.gone,
        '42501' => EditorialFailureKind.notAllowed,
        '40001' => EditorialFailureKind.gone,
        '22023' when error.message.contains('too far away') =>
          EditorialFailureKind.tooFar,
        // Das Foto ist nicht nur entschieden, sondern schon aufgeräumt.
        '22023' when error.message == 'photo required' =>
          EditorialFailureKind.gone,
        '22023' || '0A000' => EditorialFailureKind.refused,
        '23514' => EditorialFailureKind.incomplete,
        'PGRST202' || '42883' => EditorialFailureKind.notAvailableYet,
        _ => EditorialFailureKind.unexpected,
      };

  /// Wirft, wenn inzwischen jemand anderes angemeldet ist.
  void ensureAccount(String account) {
    if (_client.auth.currentUser?.id != account) {
      throw const EditorialFailure(
        EditorialFailureKind.notAllowed,
        code: 'account_changed',
      );
    }
  }
}
