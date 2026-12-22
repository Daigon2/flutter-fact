import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `public.report_content` und `public.block_user` (P84,
/// `20261222120000_report_block.sql`).
///
/// Bis Dairen den Stand einspielt, fehlen beide Funktionen in der
/// Produktion. PostgREST antwortet dann mit `PGRST202`, und die App sagt
/// „noch nicht verfügbar“, statt still zu scheitern.
class SupabaseModerationRepository implements ModerationRepository {
  /// Erzeugt den Adapter.
  SupabaseModerationRepository(
    this._client, {
    this._diagnostics = const SilentDiagnosticSink(),
  });

  /// Meldet eine Geschichte oder eine Spielerin.
  static const String reportFunction = 'report_content';

  /// Blockiert, wer hinter dem Ziel steht.
  static const String blockFunction = 'block_user';

  /// Die Funktion fehlt im Schema-Cache von PostgREST.
  static const String functionMissingCode = 'PGRST202';

  /// Gemeldet, wenn eine Anfrage scheiterte.
  static const String failedEvent = 'moderation.request_failed';

  final SupabaseClient _client;
  final DiagnosticSink _diagnostics;

  @override
  Future<ReportOutcome> report(
    ModerationTarget target,
    ReportReason reason, {
    String? details,
  }) async {
    final String? trimmed = details?.trim();
    final Object? answer = await _call(reportFunction, <String, dynamic>{
      'p_target_type': target.wireType,
      'p_target_id': target.wireId,
      'p_reason': reason.wireName,
      'p_details': trimmed == null || trimmed.isEmpty ? null : trimmed,
      'p_operation': newOperationId(),
    });
    if (answer case {'data': {'duplicate': final bool duplicate}}) {
      return duplicate ? ReportOutcome.alreadyReported : ReportOutcome.reported;
    }
    throw _report(
      const ModerationFailure(
        ModerationFailureKind.unavailable,
        'unreadable_report',
      ),
    );
  }

  @override
  Future<void> block(ModerationTarget target) async {
    final Object? answer = await _call(blockFunction, <String, dynamic>{
      'p_target_type': target.wireType,
      'p_target_id': target.wireId,
      'p_operation': newOperationId(),
    });
    if (answer case {'data': {'block_id': String _}}) {
      return;
    }
    throw _report(
      const ModerationFailure(
        ModerationFailureKind.unavailable,
        'unreadable_block',
      ),
    );
  }

  Future<Object?> _call(String function, Map<String, dynamic> params) async {
    try {
      return await _client.rpc<Object?>(function, params: params);
    } on PostgrestException catch (error) {
      throw _report(failureOf(error.code));
    } catch (error) {
      throw _report(
        ModerationFailure(
          ModerationFailureKind.unavailable,
          error.runtimeType.toString(),
        ),
      );
    }
  }

  /// Übersetzt einen PostgREST- oder SQL-Code in den Fall für den Nutzer.
  static ModerationFailure failureOf(String? code) =>
      ModerationFailure(switch (code) {
        functionMissingCode => ModerationFailureKind.notAvailableYet,
        '42501' => ModerationFailureKind.accountRequired,
        '54000' => ModerationFailureKind.limitReached,
        '22023' => ModerationFailureKind.targetGone,
        _ => ModerationFailureKind.unavailable,
      }, code ?? 'unknown');

  ModerationFailure _report(ModerationFailure failure) {
    _diagnostics.report(
      DiagnosticEvent(failedEvent, <String, String>{
        'kind': failure.kind.name,
        'code': failure.code,
      }, StackTrace.current),
    );
    return failure;
  }
}
