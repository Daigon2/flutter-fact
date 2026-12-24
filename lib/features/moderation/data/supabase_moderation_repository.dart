import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/moderation/data/blocked_entry_mapper.dart';
import 'package:fact_app/features/moderation/domain/moderation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf `report_content`, `block_user`, `get_my_blocks` und
/// `unblock_user` (P84 und P98, `20261222120000_report_block.sql`).
///
/// Bis Dairen den Stand einspielt, fehlen die Funktionen in der
/// Produktion. PostgREST antwortet dann mit `PGRST202`, und die App sagt
/// „noch nicht verfügbar“, statt still zu scheitern.
class SupabaseModerationRepository implements ModerationRepository {
  /// Erzeugt den Adapter.
  SupabaseModerationRepository(
    this._client, {
    this._diagnostics = const SilentDiagnosticSink(),
    this._timeout = const Duration(seconds: 15),
  });

  /// Meldet eine Geschichte oder eine Spielerin.
  static const String reportFunction = 'report_content';

  /// Meldet ein Foto (P127). Der Vertrag steht als Vorschlag in
  /// `20261223150000_story_photos.sql`.
  static const String reportPhotoFunction = 'report_submission_photo';

  /// Blockiert, wer hinter dem Ziel steht.
  static const String blockFunction = 'block_user';

  /// Die eigenen Blocks.
  static const String listBlocksFunction = 'get_my_blocks';

  /// Hebt einen Block auf.
  static const String unblockFunction = 'unblock_user';

  /// Die Funktion fehlt im Schema-Cache von PostgREST.
  static const String functionMissingCode = 'PGRST202';

  /// Gemeldet, wenn eine Anfrage scheiterte.
  static const String failedEvent = 'moderation.request_failed';

  /// Gemeldet, wenn einzelne Blocks nicht zu lesen waren.
  static const String unreadableBlocksEvent = 'moderation.unreadable_blocks';

  final SupabaseClient _client;
  final DiagnosticSink _diagnostics;
  final Duration _timeout;

  @override
  Future<ReportOutcome> report(
    ModerationTarget target,
    ReportReason reason, {
    String? details,
  }) async {
    final String? trimmed = details?.trim();
    final bool isPhoto = target is PhotoTarget;
    final Object? answer = await _call(
      isPhoto ? reportPhotoFunction : reportFunction,
      <String, dynamic>{
        if (isPhoto)
          'p_media_id': target.wireId
        else ...<String, dynamic>{
          'p_target_type': target.wireType,
          'p_target_id': target.wireId,
        },
        'p_reason': reason.wireName,
        'p_details': trimmed == null || trimmed.isEmpty ? null : trimmed,
        'p_operation': newOperationId(),
      },
    );
    if (answer case {'data': {'hidden': true}}) {
      return ReportOutcome.hidden;
    }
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

  @override
  Future<List<BlockedEntry>> myBlocks() async {
    final Object? answer = await _call(listBlocksFunction);
    if (answer is List<Object?>) {
      final List<BlockedEntry> blocks = answer
          .map(blockedEntryFrom)
          .nonNulls
          .toList();
      if (blocks.length == answer.length) {
        return blocks;
      }
      if (blocks.isNotEmpty) {
        _diagnostics.report(
          DiagnosticEvent(unreadableBlocksEvent, <String, String>{
            'skipped': '${answer.length - blocks.length}',
          }),
        );
        return blocks;
      }
    }
    // Eine leere Liste hieße „niemand blockiert“, und das stimmte nicht.
    throw _report(
      const ModerationFailure(
        ModerationFailureKind.unavailable,
        'unreadable_blocks',
      ),
    );
  }

  @override
  Future<void> unblock(String blockId, {required String operationId}) async {
    final Object? answer = await _call(unblockFunction, <String, dynamic>{
      'p_block_id': blockId,
      'p_operation': operationId,
    });
    // `removed: false` heißt: den Block gibt es schon nicht mehr.
    if (answer case {
      'data': {'block_id': final String id, 'removed': bool _},
    } when id == blockId) {
      return;
    }
    throw _report(
      const ModerationFailure(
        ModerationFailureKind.unavailable,
        'unreadable_unblock',
      ),
    );
  }

  Future<Object?> _call(String function, [Map<String, dynamic>? params]) async {
    try {
      return await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error) {
      // Bei Fotos steht 22023 auch für ein eigenes oder einen Grund, den ein
      // älterer Server nicht kennt. Dann ist es noch zu sehen.
      if (function == reportPhotoFunction &&
          error.code == '22023' &&
          error.message != 'published photo required') {
        throw _report(
          const ModerationFailure(ModerationFailureKind.unavailable, '22023'),
        );
      }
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
