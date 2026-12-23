import 'dart:convert';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/rally/domain/entities/round_action.dart';
import 'package:fact_app/features/rally/domain/entities/waiting_action.dart';
import 'package:fact_app/features/rally/domain/round_queue_store.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// [RoundQueueStore] auf dem Gerätespeicher, ein Schlüssel je Konto.
///
/// Das Abmelden löscht ihn mit (`accountScopedKeys`).
final class KeyValueRoundQueueStore implements RoundQueueStore {
  /// [account] ist die Kennung der Sitzung, `null` ohne eine. [sink] erfährt
  /// von unlesbaren Einträgen, ohne deren Inhalt.
  KeyValueRoundQueueStore(
    this._store, {
    this._account,
    this._sink = const SilentDiagnosticSink(),
  });

  /// Der Schlüssel ohne Konto.
  static const String storageKey = 'fact_round_queue';

  /// Der Schlüssel für [account].
  static String storageKeyFor(String? account) =>
      account == null ? storageKey : '$storageKey.$account';

  /// So heißt die Meldung über Einträge, die niemand mehr lesen kann.
  static const String discardedEventName = 'rally.queue_entry_discarded';

  final KeyValueStore _store;
  final DiagnosticSink _sink;
  final String? _account;

  /// Der letzte Auftrag. Jeder neue wartet auf ihn, auch wenn er scheitert.
  Future<void> _last = Future<void>.value();

  String get _key => storageKeyFor(_account);

  @override
  List<WaitingAction> read() {
    final String? raw = _store.readString(_key);
    if (raw == null) {
      return const <WaitingAction>[];
    }
    final Object? entries = _tryDecode(raw);
    if (entries is! List<Object?>) {
      _sink.report(DiagnosticEvent(discardedEventName));
      return const <WaitingAction>[];
    }
    final List<WaitingAction> queue = <WaitingAction>[
      for (final Object? entry in entries) ?_tryRead(entry),
    ];
    if (queue.length < entries.length) {
      _sink.report(DiagnosticEvent(discardedEventName));
    }
    return queue;
  }

  @override
  Future<void> write(List<WaitingAction> queue) {
    if (queue.isEmpty) {
      return _enqueue(() => _store.remove(_key));
    }
    final String raw = jsonEncode(<Object?>[
      for (final WaitingAction entry in queue) _toJson(entry),
    ]);
    return _enqueue(() => _store.writeString(_key, raw));
  }

  Future<void> _enqueue(Future<void> Function() task) {
    final Future<void> done = _last.then((_) => task());
    _last = done.then((_) {}, onError: (_) {});
    return done;
  }

  static Map<String, Object?> _toJson(WaitingAction entry) => <String, Object?>{
    'round': entry.round.value,
    'operation': entry.operationId,
    'station': entry.action.station,
    ...switch (entry.action) {
      ReportArrival(:final ArrivalKind kind) => <String, Object?>{
        'kind': 'arrival',
        'arrival': kind.name,
      },
      AnswerStation(
        :final int attempt,
        :final String languageCode,
        :final String answer,
      ) =>
        <String, Object?>{
          'kind': 'answer',
          'attempt': attempt,
          'language': languageCode,
          'answer': answer,
        },
      SkipStation() => <String, Object?>{'kind': 'skip'},
      TakeHint() => throw ArgumentError.value(entry, 'entry', 'braucht Netz'),
    },
  };

  static WaitingAction? _tryRead(Object? entry) {
    if (entry case {
      'round': final String round,
      'operation': final String operation,
      'station': final int station,
      'kind': final String kind,
    }) {
      final StationAction? action = switch ((kind, entry)) {
        ('arrival', {'arrival': 'located'}) => ReportArrival(
          station,
          ArrivalKind.located,
        ),
        ('arrival', {'arrival': 'reported'}) => ReportArrival(
          station,
          ArrivalKind.reported,
        ),
        (
          'answer',
          {
            'attempt': final int attempt,
            'language': final String language,
            'answer': final String answer,
          },
        ) =>
          AnswerStation(
            station,
            attempt: attempt,
            languageCode: language,
            answer: answer,
          ),
        ('skip', _) => SkipStation(station),
        _ => null,
      };
      return action == null
          ? null
          : WaitingAction(
              round: RoundId(round),
              action: action,
              operationId: operation,
            );
    }
    return null;
  }

  static Object? _tryDecode(String raw) {
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }
}
