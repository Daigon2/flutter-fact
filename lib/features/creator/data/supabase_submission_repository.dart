import 'dart:convert';

import 'package:fact_app/features/creator/domain/submission_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Der Adapter auf die Einreichungen (P66).
///
/// Schreiben über `public.save_submission` und
/// `public.transition_submission` (Migration `20261021225158`), lesen über
/// `public.list_my_submissions` und `public.get_my_submission` (Migration
/// `20261212084716`). Alle vier verlangen ein Konto; wie bei der Vitrine prüft
/// der Adapter vor und nach jeder Anfrage, dass die Sitzung noch dem Konto
/// gehört (E-100).
class SupabaseSubmissionRepository implements SubmissionRepository {
  /// Erzeugt den Adapter. Nach [_timeout] ohne Antwort gilt der Server als
  /// nicht erreichbar, wie bei den anderen Adaptern.
  SupabaseSubmissionRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// Anlegen oder Ändern eines Entwurfs.
  static const String saveFunction = 'save_submission';

  /// Zustandswechsel, hier nur `submit`.
  static const String transitionFunction = 'transition_submission';

  /// Die eigene Liste.
  static const String listFunction = 'list_my_submissions';

  /// Eine eigene Einreichung mit Entwurf.
  static const String getFunction = 'get_my_submission';

  /// So viele zeigt „Meine Geschichten“, der Standard des Servers.
  static const int pageSize = 20;

  final SupabaseClient _client;
  final Duration _timeout;

  @override
  Future<SubmissionReceipt> save(
    String account, {
    required String? submissionId,
    required int expectedVersion,
    required String payload,
    required String operation,
  }) => _command(account, saveFunction, <String, Object?>{
    'p_id': submissionId,
    'p_target': null,
    'p_base_version': null,
    'p_payload': jsonDecode(payload),
    'p_expected_version': expectedVersion,
    'p_operation': operation,
  });

  @override
  Future<SubmissionReceipt> submit(
    String account, {
    required String submissionId,
    required int expectedVersion,
    required String operation,
  }) => _command(account, transitionFunction, <String, Object?>{
    'p_id': submissionId,
    'p_action': 'submit',
    'p_note': null,
    'p_expected_version': expectedVersion,
    'p_operation': operation,
  });

  @override
  Future<List<MySubmission>> mine(String account) async {
    final Object? answer = await _call(account, listFunction, <String, Object?>{
      'p_limit': pageSize,
    });
    final List<({String id, SubmissionState state, DateTime createdAt})> rows;
    try {
      rows = <({String id, SubmissionState state, DateTime createdAt})>[
        for (final Object? item
            in (answer! as Map<String, Object?>)['items']! as List<Object?>)
          _row(item! as Map<String, Object?>),
      ];
    } on Object {
      throw const SubmissionFailure(
        SubmissionFailureKind.unavailable,
        'unreadable',
      );
    }
    // Die Liste nennt keinen Titel; er steht nur im Entwurf. Fehlt er, bleibt
    // der Eintrag mit „Ohne Titel“ stehen (D27).
    return Future.wait(<Future<MySubmission>>[
      for (final row in rows) _detailed(account, row),
    ]);
  }

  Future<MySubmission> _detailed(
    String account,
    ({String id, SubmissionState state, DateTime createdAt}) row,
  ) async {
    String? title;
    String? note;
    try {
      final Map<String, Object?> detail =
          (await _call(account, getFunction, <String, Object?>{
                'p_id': row.id,
              }))!
              as Map<String, Object?>;
      title = _titleOf(detail['draft_payload']);
      final Object? rawNote = detail['review_note'];
      note = rawNote is String && rawNote.trim().isNotEmpty
          ? rawNote.trim()
          : null;
    } on SubmissionFailure catch (failure) {
      if (failure.kind == SubmissionFailureKind.account) {
        rethrow;
      }
    } on Object {
      // Unlesbarer Entwurf: der Eintrag bleibt ohne Titel.
    }
    return MySubmission(
      id: row.id,
      state: row.state,
      createdAt: row.createdAt,
      title: title,
      reviewNote: row.state == SubmissionState.rejected ? note : null,
    );
  }

  static String? _titleOf(Object? payload) {
    if (payload is! Map<String, Object?>) {
      return null;
    }
    final Object? texts = payload['texts'];
    if (texts is! List<Object?>) {
      return null;
    }
    for (final Object? text in texts) {
      if (text is Map<String, Object?>) {
        final Object? title = text['title'];
        if (title is String && title.trim().isNotEmpty) {
          return title.trim();
        }
      }
    }
    return null;
  }

  static ({String id, SubmissionState state, DateTime createdAt}) _row(
    Map<String, Object?> item,
  ) => (
    id: item['id']! as String,
    state: SubmissionState.ofName(item['state'])!,
    createdAt: DateTime.parse(item['created_at']! as String).toUtc(),
  );

  Future<SubmissionReceipt> _command(
    String account,
    String function,
    Map<String, Object?> params,
  ) async {
    final Object? answer = await _call(account, function, params);
    try {
      final Map<String, Object?> map = answer! as Map<String, Object?>;
      final Map<String, Object?> data = map['data']! as Map<String, Object?>;
      return SubmissionReceipt(
        submissionId: data['submission_id']! as String,
        state: SubmissionState.ofName(data['state'])!,
        version: (map['entity_version']! as num).toInt(),
      );
    } on Object {
      throw const SubmissionFailure(
        SubmissionFailureKind.unavailable,
        'unreadable',
      );
    }
  }

  Future<Object?> _call(
    String account,
    String function,
    Map<String, Object?> params,
  ) async {
    _ensureAccount(account);
    final Object? answer;
    try {
      answer = await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error) {
      throw SubmissionFailure(switch (error.code) {
        '42501' => SubmissionFailureKind.account,
        '22023' => SubmissionFailureKind.invalid,
        '40001' => SubmissionFailureKind.conflict,
        _ => SubmissionFailureKind.unavailable,
      }, '${error.code}');
    } on Exception catch (error) {
      // Netzfehler oder keine Antwort: der Befehl ist vielleicht angekommen. Wer erneut sendet,
      // nimmt dieselbe Kennung, und der Server antwortet aus dem Beleg.
      throw SubmissionFailure(SubmissionFailureKind.unavailable, '$error');
    }
    _ensureAccount(account);
    return answer;
  }

  void _ensureAccount(String account) {
    if (_client.auth.currentUser?.id != account) {
      throw const SubmissionFailure(
        SubmissionFailureKind.account,
        'account_changed',
      );
    }
  }
}
