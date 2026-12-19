import 'package:fact_app/features/daily/domain/entities/daily_story.dart';
import 'package:fact_app/features/daily/domain/failures/daily_failure.dart';
import 'package:fact_app/features/daily/domain/repositories/daily_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Die Geschichte des Tages über die RPCs aus `20261209120552_daily_content`
/// und `20261218090000_daily_feed` (P22).
class SupabaseDailyRepository implements DailyRepository {
  /// Erzeugt den Adapter.
  SupabaseDailyRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// Heute, Feed und Kurzverlauf.
  static const String feedFunction = 'get_daily_feed';

  /// Abgabe eines Kontos.
  static const String submitFunction = 'submit_daily_action';

  /// Raten als Gast.
  static const String guessFunction = 'reveal_daily_guess';

  /// Der Leseverlauf eines Kontos (P63), nur mit Konto aufrufbar.
  static const String historyFunction = 'get_daily_history';

  /// Die Zone des Kontos (P64), nur mit Konto aufrufbar.
  static const String timezoneFunction = 'set_daily_timezone';

  /// Das Höchste, was `get_daily_history` annimmt (`between 1 and 100`).
  /// Ältere Einträge fehlen in „Schon gelesen“; siehe `p63-reisebuch.md`.
  static const int historyLimit = 100;

  /// So viele offene Geschichten holt ein Aufruf, die Obergrenze des Servers.
  static const int feedLimit = 50;

  /// So viele ausgelassene Geschichten nimmt der Server an.
  static const int excludeLimit = 500;

  final SupabaseClient _client;
  final Duration _timeout;

  @override
  Future<DailyFeed> feed({
    required String languageCode,
    Set<String> exclude = const <String>{},
  }) async {
    final Object? answer = await _call(feedFunction, <String, dynamic>{
      'p_language': languageCode,
      'p_exclude': exclude.take(excludeLimit).toList(),
      'p_limit': feedLimit,
    });
    return _read(feedFunction, () {
      final Map<String, Object?> data = answer! as Map<String, Object?>;
      final Map<String, Object?>? today =
          data['today'] as Map<String, Object?>?;
      final List<Object?>? answered = data['answered'] as List<Object?>?;
      return DailyFeed(
        serverDay: _day(data['server_day'])!,
        today: today == null ? null : _entry(today),
        next: <DailyQuestion>[
          for (final Object? row in data['next']! as List<Object?>)
            ?_question(row! as Map<String, Object?>),
        ],
        answered: answered == null
            ? null
            : <DailyRecord>[
                for (final Object? row in answered)
                  ?_record(row! as Map<String, Object?>),
              ],
        timezone: data['timezone'] as String?,
      );
    });
  }

  @override
  Future<int> setTimezone({
    required String zone,
    required int expectedVersion,
    required String operationId,
  }) async {
    final Object? answer = await _call(timezoneFunction, <String, dynamic>{
      'p_zone': zone,
      'p_expected_version': expectedVersion,
      'p_operation': operationId,
    });
    return _read(
      timezoneFunction,
      () =>
          ((answer! as Map<String, Object?>)['entity_version']! as num).toInt(),
    );
  }

  @override
  Future<DailyOutcome> submit({
    required String versionId,
    required DailyAction action,
    required String operationId,
    String? choiceId,
    num? number,
    DateTime? recordedAt,
  }) async {
    final Object? answer = await _call(submitFunction, <String, dynamic>{
      'p_version': versionId,
      'p_action': action.code,
      'p_choice': choiceId,
      'p_number': number,
      'p_client_recorded_at': recordedAt?.toUtc().toIso8601String(),
      'p_operation': operationId,
    });
    return _read(submitFunction, () {
      final Map<String, Object?> data =
          (answer! as Map<String, Object?>)['data']! as Map<String, Object?>;
      return _outcome(data);
    });
  }

  @override
  Future<DailyOutcome> guess({
    required String versionId,
    required DailyAction action,
    String? choiceId,
    num? number,
  }) async {
    final Object? answer = await _call(guessFunction, <String, dynamic>{
      'p_version': versionId,
      'p_action': action.code,
      'p_choice': choiceId,
      'p_number': number,
    });
    return _read(
      guessFunction,
      () => _outcome(answer! as Map<String, Object?>),
    );
  }

  @override
  Future<List<DailyEntry>> history({required String languageCode}) async {
    final Object? answer = await _call(historyFunction, <String, dynamic>{
      'p_language': languageCode,
      'p_limit': historyLimit,
    });
    return _read(
      historyFunction,
      () => <DailyEntry>[
        for (final Object? row in answer! as List<Object?>)
          ?_entry(row! as Map<String, Object?>),
      ],
    );
  }

  Future<Object?> _call(String function, Map<String, dynamic> params) async {
    try {
      return await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error, stackTrace) {
      throw _translate(error, stackTrace);
    } catch (error, stackTrace) {
      throw DailyUnavailable(
        code: error.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
  }

  /// Eine unlesbare Antwort gilt wie keine: was gespeichert wurde, ist offen.
  static T _read<T>(String function, T Function() read) {
    try {
      return read();
    } on Object catch (_, stackTrace) {
      throw DailyUnavailable(
        code: '${function}_unreadable',
        stackTrace: stackTrace,
      );
    }
  }

  static DailyOutcome _outcome(Map<String, Object?> data) {
    final Map<String, Object?> reveal = data['reveal']! as Map<String, Object?>;
    final Map<String, DailyReveal> reveals = <String, DailyReveal>{
      for (final MapEntry<String, Object?> entry in reveal.entries)
        if (entry.value case final Map<String, Object?> value)
          entry.key: _reveal(value),
    };
    final DailyRecord record = _record(
      data['history']! as Map<String, Object?>,
      cityId: reveals.values.firstOrNull?.cityId,
    )!;
    return DailyOutcome(record: record, reveals: reveals);
  }

  static DailyEntry? _entry(Map<String, Object?> row) {
    final DailyQuestion? question = _question(
      row['question']! as Map<String, Object?>,
    );
    if (question == null) {
      return null;
    }
    final DailyReveal? reveal = switch (row['reveal']) {
      final Map<String, Object?> value => _reveal(value),
      _ => null,
    };
    final DailyRecord? record = switch (row['history']) {
      final Map<String, Object?> value => _record(
        value,
        cityId: reveal?.cityId,
      ),
      _ => null,
    };
    return DailyEntry(question: question, record: record, reveal: reveal);
  }

  /// `null` für eine Frageart, die diese App nicht kennt. Eine fremde darf
  /// die anderen nicht mitreißen.
  static DailyQuestion? _question(Map<String, Object?> row) {
    final DailyFormat? format = DailyFormat.fromCode(row['format'] as String?);
    if (format == null) {
      return null;
    }
    return DailyQuestion(
      storyId: row['story_id']! as String,
      versionId: row['version_id']! as String,
      format: format,
      teaser: row['teaser']! as String,
      question: row['question']! as String,
      choices: <DailyChoice>[
        for (final Object? option in row['options']! as List<Object?>)
          if (option case {'id': final String id, 'label': final String label})
            DailyChoice(id: id, label: label),
      ],
      unit: row['unit'] as String?,
      minimum: row['minimum'] as num?,
      maximum: row['maximum'] as num?,
      step: row['step'] as num?,
      cityId: row['city_id'] as String?,
    );
  }

  static DailyReveal _reveal(Map<String, Object?> row) => DailyReveal(
    title: row['title']! as String,
    body: row['body']! as String,
    source: row['source']! as String,
    answerLabel: row['answer_label'] as String?,
    correctChoiceId: row['correct_choice_id'] as String?,
    expectedNumber: row['expected_number'] as num?,
    cityId: row['city_id'] as String?,
    factId: (row['fact_id'] as num?)?.toInt(),
  );

  static DailyRecord? _record(Map<String, Object?> row, {String? cityId}) {
    final DailyAction? action = DailyAction.fromCode(row['action'] as String?);
    if (action == null) {
      return null;
    }
    return DailyRecord(
      storyId: row['story_id']! as String,
      versionId: row['version_id']! as String,
      action: action,
      day: _day(row['server_day'])!,
      choiceId: row['choice_id'] as String?,
      number: row['number_value'] as num?,
      correct: row['correct'] as bool?,
      near: row['near'] as bool? ?? false,
      cityId: row['city_id'] as String? ?? cityId,
    );
  }

  static DateTime? _day(Object? value) {
    if (value is! String) {
      return null;
    }
    final DateTime parsed = DateTime.parse(value);
    return DateTime.utc(parsed.year, parsed.month, parsed.day);
  }

  /// Codes und Wortlaute aus den beiden Migrationen. Alles Unbekannte ist
  /// [DailyUnavailable], denn dann ist offen, was passiert ist.
  static DailyFailure _translate(PostgrestException error, StackTrace s) {
    final String code = error.code ?? 'unknown';
    return switch ((code, error.message)) {
      ('42501', _) => DailyWrongIdentity(code: code, stackTrace: s),
      ('22023', 'Daily not issued') ||
      ('22023', 'Daily unavailable') ||
      (
        '22023',
        'published Daily version required',
      ) => DailyStoryGone(code: code, stackTrace: s),
      ('22023', _) => DailyInputRejected(code: code, stackTrace: s),
      ('40001', _) => DailyVersionConflict(code: code, stackTrace: s),
      _ => DailyUnavailable(code: code, stackTrace: s),
    };
  }
}
