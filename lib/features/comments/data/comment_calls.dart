import 'dart:io';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/features/comments/domain/comment_failure.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Ruft die Funktionen für Kommentare und Herzen auf und übersetzt jeden
/// Fehler (P129).
///
/// Der Grund steht in `message`, nicht im Code: `55000` heißt je nach Name
/// etwas anderes. Der Code entscheidet nur, wenn der Name fehlt.
final class CommentCalls {
  /// Erzeugt den Weg zum Server.
  const CommentCalls(this._client, this._diagnostics, this._timeout);

  /// Gemeldet, wenn eine Anfrage scheiterte. Nie mit dem Text der Person.
  static const String failedEvent = 'comments.request_failed';

  /// Gemeldet, wenn einzelne Zeilen nicht zu lesen waren.
  static const String unreadableRowsEvent = 'comments.unreadable_rows';

  final SupabaseClient _client;
  final DiagnosticSink _diagnostics;
  final Duration _timeout;

  /// Ruft [function] auf und liest die Antwort mit [read].
  ///
  /// [writes]: eine fehlende oder unlesbare Antwort heißt dann „vielleicht
  /// angekommen“ statt „kein Netz“. [onBadValue] und [onLimit] sind die
  /// Gründe zu `22023` und `54000` ohne bekannten Namen.
  Future<T> call<T>(
    String function,
    Map<String, dynamic> params, {
    required T Function(Object? answer) read,
    required bool writes,
    CommentFailureKind onBadValue = CommentFailureKind.invalid,
    CommentFailureKind onLimit = CommentFailureKind.invalid,
  }) async {
    final CommentFailureKind lost = writes
        ? CommentFailureKind.unclear
        : CommentFailureKind.offline;
    final Object? answer;
    try {
      answer = await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error, stackTrace) {
      throw _reported(
        CommentFailure(
          CommentFailureKind.ofName(error.message) ??
              switch (error.code) {
                '22023' => onBadValue,
                '54000' => onLimit,
                // Ohne Konto endet der Aufruf am Recht auf die Funktion, noch
                // vor der ersten Prüfung darin.
                '42501'
                    when error.message.startsWith(
                      'permission denied for function',
                    ) =>
                  CommentFailureKind.accountRequired,
                final String? code => _kindOfCode(code, lost: lost),
              },
          until: timeOf(error.details),
          code: error.code ?? 'unknown',
        ),
        stackTrace,
      );
    } on Object catch (error, stackTrace) {
      throw _reported(
        CommentFailure(
          _neverLeft(error) ? CommentFailureKind.offline : lost,
          code: error.runtimeType.toString(),
        ),
        stackTrace,
      );
    }
    try {
      return read(answer);
    } on FormatException catch (_, stackTrace) {
      throw _reported(
        CommentFailure(lost, code: 'unreadable_answer'),
        stackTrace,
      );
    }
  }

  /// Liest jede Zeile aus [rows] mit [read]. Eine unlesbare fehlt, statt die
  /// ganze Liste zu verlieren, und wird gemeldet.
  List<T> rows<T extends Object>(Object? rows, T? Function(Object? row) read) {
    if (rows is! List<Object?>) {
      throw const FormatException('rows');
    }
    final List<T> readable = rows.map(read).nonNulls.toList();
    if (readable.length < rows.length) {
      _diagnostics.report(
        DiagnosticEvent(unreadableRowsEvent, <String, String>{
          'skipped': '${rows.length - readable.length}',
        }),
      );
    }
    return readable;
  }

  /// Ein Text des Servers, `null` wenn er fehlt oder leer ist.
  static String? textOf(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  /// Ein Zeitpunkt des Servers, `null` wenn es keiner ist.
  static DateTime? timeOf(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toUtc() : null;

  CommentFailure _reported(CommentFailure failure, StackTrace stackTrace) {
    _diagnostics.report(
      DiagnosticEvent(failedEvent, <String, String>{
        'kind': failure.kind.name,
        'code': failure.code,
      }, stackTrace),
    );
    return failure;
  }

  static CommentFailureKind _kindOfCode(
    String? code, {
    required CommentFailureKind lost,
  }) => switch (code) {
    'PGRST202' => CommentFailureKind.notAvailableYet,
    // Der Ausweis fehlt, ist abgelaufen oder ungültig.
    'PGRST301' ||
    'PGRST302' ||
    'PGRST303' ||
    '401' => CommentFailureKind.accountRequired,
    '42501' => CommentFailureKind.notAllowed,
    '40001' => CommentFailureKind.conflict,
    // Ein Gateway weiß nicht, was dahinter noch ankam.
    '502' || '504' => lost,
    // PostgREST ohne Datenbank, eine abgebrochene oder abgewiesene Anfrage:
    // geantwortet, aber nichts gebucht.
    'PGRST000' ||
    'PGRST001' ||
    'PGRST002' ||
    'PGRST003' ||
    '57014' ||
    '429' => CommentFailureKind.offline,
    final String c when RegExp(r'^5\d\d$').hasMatch(c) =>
      CommentFailureKind.offline,
    _ => CommentFailureKind.invalid,
  };

  /// Ob [error] beweist, dass die Anfrage das Gerät nie verlassen hat: Name
  /// nicht aufgelöst, Verbindung abgelehnt, Netz oder Rechner nicht erreichbar.
  static bool _neverLeft(Object error) =>
      error is AuthRetryableFetchException ||
      (error is SocketException &&
          (error.message.startsWith('Failed host lookup') ||
              _unreachableCodes.contains(error.osError?.errorCode)));

  /// Android, iOS und Windows (nur für die Entwicklung).
  static const Set<int> _unreachableCodes = <int>{
    100, 101, 111, 113, //
    50, 51, 61, 65,
    10050, 10051, 10061, 10065,
  };
}
