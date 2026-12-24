import 'dart:async';

import 'package:fact_app/core/types/operation_id.dart';
import 'package:fact_app/features/rally/domain/failures/rally_failure.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';

/// Wie weit ein schreibender Aufruf ist.
enum SendingPhase {
  /// Nichts unterwegs.
  idle,

  /// Unterwegs, der Knopf ist gesperrt.
  sending,

  /// Länger als [RoundRules.slowAfter] unterwegs: „Noch mal versuchen“.
  slow,
}

/// Ein schreibender Aufruf, den man gefahrlos wiederholen darf.
///
/// Der Server erkennt eine Wiederholung an ihrer Vorgangskennung. Sie bleibt
/// deshalb gleich, bis er geantwortet hat. Danach, oder wenn inzwischen etwas
/// anderes gesendet werden soll, gibt es eine neue.
final class RoundSending {
  /// [onChange] läuft bei jedem Wechsel von [phase].
  RoundSending(this._onChange);

  final void Function() _onChange;

  /// Wo der Aufruf steht.
  SendingPhase get phase => _phase;
  SendingPhase _phase = SendingPhase.idle;

  Object? _content;
  String? _operationId;

  /// Kennungen, die auch nach einem anderen Aufruf noch gelten.
  final Map<Object, String> _lasting = <Object, String>{};
  Timer? _slow;
  int _run = 0;

  /// Sendet [content] über [call].
  ///
  /// `null`, wenn ein zweiter Druck diesen Aufruf überholt hat und er danach
  /// gescheitert ist: Dann zählt nur noch der zweite. Wirft sonst
  /// [RallyFailure].
  ///
  /// [addsUp]: Käme der Aufruf zweimal an, zählte er doppelt. Dann bleibt seine
  /// Kennung auch, wenn dazwischen etwas anderes gesendet wurde.
  Future<T?> run<T>(
    Object content,
    Future<T> Function(String operationId) call, {
    bool addsUp = false,
  }) async {
    if (content != _content) {
      _content = content;
      _operationId = _lasting[content];
    }
    final String operationId = _operationId ??= newOperationId();
    if (addsUp) {
      _lasting[content] = operationId;
    }
    final int run = ++_run;
    _slow?.cancel();
    _slow = Timer(RoundRules.slowAfter, () => _set(SendingPhase.slow));
    _set(SendingPhase.sending);
    try {
      final T answer = await call(operationId);
      _forget(operationId);
      return answer;
    } on RallyFailure catch (failure) {
      if (failure is! RallyOffline && failure is! RallyUnavailable) {
        _forget(operationId);
      }
      if (run != _run) {
        return null;
      }
      rethrow;
    } finally {
      if (run == _run) {
        _slow?.cancel();
        _set(SendingPhase.idle);
      }
    }
  }

  /// Nichts mehr melden.
  void dispose() {
    _run++;
    _slow?.cancel();
  }

  void _forget(String operationId) {
    _lasting.removeWhere((_, String id) => id == operationId);
    if (_operationId == operationId) {
      _operationId = null;
    }
  }

  void _set(SendingPhase phase) {
    if (_phase != phase) {
      _phase = phase;
      _onChange();
    }
  }
}
