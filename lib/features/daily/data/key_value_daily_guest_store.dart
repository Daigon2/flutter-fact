import 'dart:convert';

import 'package:fact_app/core/diagnostics/diagnostic_sink.dart';
import 'package:fact_app/core/preferences/key_value_store.dart';
import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';

/// Die Einträge eines Gastes am Gerät, als JSON-Liste.
///
/// Der Schlüssel heißt wie in der PWA (`DAILY_KEY_ANSWERS`,
/// `daily-story.jsx:14`), das Format ist ein eigenes: hier liegt nur, was ein
/// Gast getippt hat, mit Kennung und Zeitpunkt für die Übergabe. Ein Konto hat
/// am Gerät keine Daily-Einträge, seine Wahrheit liegt auf dem Server.
final class KeyValueDailyGuestStore implements DailyGuestStore {
  /// Erzeugt den Speicher.
  const KeyValueDailyGuestStore(
    this._store, {
    this._sink = const SilentDiagnosticSink(),
  });

  /// Der Schlüssel.
  static const String storageKey = 'fact_daily_answers';

  final KeyValueStore _store;
  final DiagnosticSink _sink;

  @override
  List<DailyRecord> read() {
    final String? raw = _store.readString(storageKey);
    if (raw == null) {
      return const <DailyRecord>[];
    }
    try {
      return <DailyRecord>[
        for (final Object? item in jsonDecode(raw) as List<Object?>)
          ?_decode(item! as Map<String, Object?>),
      ];
    } on Object catch (error) {
      // Ein kaputter Eintrag soll die Seite nicht sperren. Verloren ist dann
      // nur der Verlauf eines Gastes, kein Konto.
      _sink.report(
        DiagnosticEvent('daily_guest_store_unreadable', <String, String>{
          'error': error.runtimeType.toString(),
        }),
      );
      return const <DailyRecord>[];
    }
  }

  @override
  Future<void> replace(List<DailyRecord> records) async {
    if (records.isEmpty) {
      await _store.remove(storageKey);
      return;
    }
    await _store.writeString(
      storageKey,
      jsonEncode(<Map<String, Object?>>[
        for (final DailyRecord record in records) _encode(record),
      ]),
    );
  }

  static Map<String, Object?> _encode(DailyRecord record) => <String, Object?>{
    'story_id': record.storyId,
    'version_id': record.versionId,
    'action': record.action.code,
    'choice_id': record.choiceId,
    'number': record.number,
    'correct': record.correct,
    'near': record.near,
    'day': record.day.toIso8601String(),
    'city_id': record.cityId,
    'fact_id': record.factId,
    'operation_id': record.operationId,
    'recorded_at': record.recordedAt?.toUtc().toIso8601String(),
  };

  static DailyRecord? _decode(Map<String, Object?> row) {
    final DailyAction? action = DailyAction.fromCode(row['action'] as String?);
    if (action == null) {
      return null;
    }
    final String? recordedAt = row['recorded_at'] as String?;
    return DailyRecord(
      storyId: row['story_id']! as String,
      versionId: row['version_id']! as String,
      action: action,
      day: DateTime.parse(row['day']! as String),
      choiceId: row['choice_id'] as String?,
      number: row['number'] as num?,
      correct: row['correct'] as bool?,
      near: row['near'] as bool? ?? false,
      cityId: row['city_id'] as String?,
      factId: row['fact_id'] as int?,
      operationId: row['operation_id'] as String?,
      recordedAt: recordedAt == null ? null : DateTime.parse(recordedAt),
    );
  }
}
