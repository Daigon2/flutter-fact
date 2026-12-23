/// Eine Anfrage an eine der Edge Functions unter `supabase/functions/`.
library;

import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Warum eine [EdgeFunctionCall] nichts brachte.
enum EdgeFunctionTrouble {
  /// Die Anfrage kam nicht hinaus.
  offline,

  /// Keine Antwort in der Zeit, oder eine unlesbare.
  unanswered,

  /// Die Function hat abgelehnt, der Grund steht in
  /// [EdgeFunctionFailure.code].
  refused,

  /// Mit [EdgeFunctionCall.cancel] abgebrochen.
  cancelled,
}

/// Der einzige Fehler, den eine [EdgeFunctionCall] wirft.
///
/// Ohne Ursache, damit weder ein Standort noch ein Suchtext in ein Protokoll
/// oder einen Absturzbericht gerät (`docs/engineering/security.md` §6).
final class EdgeFunctionFailure implements Exception {
  /// Erzeugt den Fehler.
  const EdgeFunctionFailure(this.trouble, [this.code]);

  /// Was los war.
  final EdgeFunctionTrouble trouble;

  /// Das Kürzel der Function aus `supabase/functions/_shared/http.ts`. `null`,
  /// wenn eine andere Stelle abgelehnt hat, etwa weil es die Function noch
  /// nicht gibt.
  final String? code;

  @override
  String toString() => 'EdgeFunctionFailure(${trouble.name}, $code)';
}

/// Eine laufende Anfrage mit Zeitgrenze.
class EdgeFunctionCall {
  /// Ruft [function] mit [question] auf.
  EdgeFunctionCall(
    SupabaseClient client,
    String function, {
    required Map<String, Object?> question,
    required Duration timeout,
  }) {
    _timer = Timer(timeout, () => _fail(EdgeFunctionTrouble.unanswered));
    // Wer abbricht, hört meist nicht mehr zu. Ohne das wäre der Abbruch ein
    // unbehandelter Fehler und landete als Absturzbericht bei Sentry.
    _done.future.ignore();
    unawaited(_run(client, function, question));
  }

  final Completer<Object?> _done = Completer<Object?>();
  final Completer<void> _abort = Completer<void>();
  late final Timer _timer;

  /// Die Antwort als JSON. Scheitert nur mit [EdgeFunctionFailure].
  Future<Object?> get answer => _done.future;

  /// Bricht ab. Danach scheitert [answer], falls es nicht schon fertig war.
  void cancel() => _fail(EdgeFunctionTrouble.cancelled);

  Future<void> _run(
    SupabaseClient client,
    String function,
    Map<String, Object?> question,
  ) async {
    try {
      final FunctionResponse response = await client.functions.invoke(
        function,
        body: question,
        abortSignal: _abort.future,
      );
      if (!_done.isCompleted) {
        _timer.cancel();
        _done.complete(response.data);
      }
    } on FunctionsFetchException {
      _fail(EdgeFunctionTrouble.offline);
    } on FunctionException catch (refusal) {
      final Object? details = refusal.details;
      final Object? code = details is Map ? details['error'] : null;
      _fail(EdgeFunctionTrouble.refused, code is String ? code : null);
    } on Object {
      // Abbruch, Verbindungsende mitten in der Antwort oder kein JSON.
      _fail(EdgeFunctionTrouble.unanswered);
    }
  }

  void _fail(EdgeFunctionTrouble trouble, [String? code]) {
    _timer.cancel();
    if (!_done.isCompleted) {
      _done.completeError(EdgeFunctionFailure(trouble, code));
    }
    if (!_abort.isCompleted) {
      _abort.complete();
    }
  }
}
