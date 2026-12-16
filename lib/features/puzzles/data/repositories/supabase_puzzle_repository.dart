import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:fact_app/features/puzzles/domain/repositories/puzzle_repository.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Rätsel über die RPCs aus P13 und P15.
class SupabasePuzzleRepository implements PuzzleRepository {
  /// Erzeugt den Adapter.
  SupabasePuzzleRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// Rätsel eines Fakts je Sprache.
  static const String listFunction = 'get_fact_puzzles';

  /// Gelöst und gesperrt, nur das eigene Konto (P52).
  static const String progressFunction = 'get_my_puzzle_progress';

  /// Antwort auswerten.
  static const String submitFunction = 'submit_puzzle_answer';

  /// Tipps mit Preis.
  static const String hintsFunction = 'get_puzzle_hints';

  /// Tipp aufdecken.
  static const String revealFunction = 'buy_puzzle_hint';

  final SupabaseClient _client;

  /// Wer am Rand eines Funklochs steht, soll nicht minutenlang warten. Die
  /// Wiederholung trägt dieselbe Kennung, zu früh aufzugeben kostet nichts.
  final Duration _timeout;

  @override
  Future<List<Puzzle>> puzzlesOfFact(int factId, String languageCode) async {
    final Object? answer = await _call(listFunction, <String, dynamic>{
      'p_fact_id': factId,
      'p_language': languageCode,
    });
    return _read(listFunction, () {
      final List<Puzzle> puzzles = <Puzzle>[];
      for (final Object? row in answer! as List<Object?>) {
        final Puzzle? puzzle = _puzzle(row! as Map<String, Object?>);
        if (puzzle != null) {
          puzzles.add(puzzle);
        }
      }
      return puzzles;
    });
  }

  @override
  Future<List<PuzzleProgress>> myProgress() async {
    final Object? answer = await _call(
      progressFunction,
      const <String, dynamic>{},
    );
    return _read(progressFunction, () {
      return <PuzzleProgress>[
        for (final Object? row in answer! as List<Object?>)
          if (row case {
            'puzzle_id': final String puzzleId,
            'solved': final bool solved,
          })
            PuzzleProgress(
              puzzleId: puzzleId,
              isSolved: solved,
              lockedUntilUtc: _time(row['locked_until']),
            )
          else
            throw const FormatException('progress'),
      ];
    });
  }

  @override
  Future<PuzzleAnswerResult> submitAnswer({
    required String versionId,
    required String languageCode,
    required String answer,
    required String operationId,
  }) async {
    final Object? response = await _call(submitFunction, <String, dynamic>{
      'p_puzzle_version_id': versionId,
      'p_language': languageCode,
      'p_answer': answer,
      'p_operation': operationId,
    });
    return _read(submitFunction, () {
      final Map<String, Object?> data = _data(response);
      return PuzzleAnswerResult(
        correct: data['correct']! as bool,
        alreadySolved: data['already_solved']! as bool,
        creditedCoins: (data['credited_coins']! as num).toInt(),
        coinBalance: (data['coin_balance']! as num).toInt(),
        xp: (data['xp']! as num).toInt(),
        score: (data['score']! as num).toInt(),
        attemptsLeft: (data['attempts_left'] as num?)?.toInt(),
        lockedUntilUtc: _time(data['locked_until']),
        explanation: data['explanation'] as String?,
      );
    });
  }

  @override
  Future<List<PuzzleHint>> hints({
    required String versionId,
    required String languageCode,
  }) async {
    final Object? answer = await _call(hintsFunction, <String, dynamic>{
      'p_puzzle_version_id': versionId,
      'p_language': languageCode,
    });
    return _read(hintsFunction, () {
      return <PuzzleHint>[
        for (final Object? row in answer! as List<Object?>)
          if (row case {
            'number': final num number,
            'price': final num price,
            'bought': final bool bought,
          })
            PuzzleHint(
              number: number.toInt(),
              price: price.toInt(),
              isOpen: bought,
              text: row['text'] as String?,
            )
          else
            throw const FormatException('hint'),
      ];
    });
  }

  @override
  Future<PuzzleHintPurchase> revealHint({
    required String versionId,
    required String languageCode,
    required int number,
    required int shownPrice,
    required String operationId,
  }) async {
    final Object? response = await _call(revealFunction, <String, dynamic>{
      'p_puzzle_version_id': versionId,
      'p_language': languageCode,
      'p_number': number,
      'p_shown_price': shownPrice,
      'p_operation': operationId,
    });
    return _read(revealFunction, () {
      final Map<String, Object?> data = _data(response);
      return PuzzleHintPurchase(
        number: (data['number']! as num).toInt(),
        text: data['text']! as String,
        paidCoins: (data['paid_coins']! as num).toInt(),
        coinBalance: (data['coin_balance']! as num).toInt(),
      );
    });
  }

  Future<Object?> _call(String function, Map<String, dynamic> params) async {
    try {
      return await _client
          .rpc<Object?>(function, params: params)
          .timeout(_timeout);
    } on PostgrestException catch (error, stackTrace) {
      throw _translate(error, stackTrace);
    } catch (error, stackTrace) {
      throw PuzzleUnavailable(
        code: error.runtimeType.toString(),
        stackTrace: stackTrace,
      );
    }
  }

  /// Eine unlesbare Antwort gilt wie keine: was gebucht wurde, ist offen.
  static T _read<T>(String function, T Function() read) {
    try {
      return read();
    } on Object catch (_, stackTrace) {
      throw PuzzleUnavailable(
        code: '${function}_unreadable',
        stackTrace: stackTrace,
      );
    }
  }

  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String).toUtc();

  static Map<String, Object?> _data(Object? response) =>
      (response! as Map<String, Object?>)['data']! as Map<String, Object?>;

  /// `null` für ein Rätsel ohne brauchbare Frage. Ein defektes darf die
  /// anderen nicht mitreißen.
  static Puzzle? _puzzle(Map<String, Object?> row) {
    final String? question = puzzleQuestionWithoutAnswer(
      row['question'] as String?,
    );
    final List<Object?> labels =
        row['choices'] as List<Object?>? ?? const <Object?>[];
    final List<Object?> ids =
        row['choice_ids'] as List<Object?>? ?? const <Object?>[];
    if (question == null || labels.length != ids.length) {
      return null;
    }
    return Puzzle(
      id: row['puzzle_id']! as String,
      versionId: row['puzzle_version_id']! as String,
      languageCode: row['language']! as String,
      question: question,
      type: row['type'] as String?,
      difficulty: PuzzleDifficulty.fromCode(row['difficulty'] as String?),
      choices: <PuzzleChoice>[
        for (int i = 0; i < ids.length; i++)
          PuzzleChoice(id: ids[i]! as String, label: labels[i]! as String),
      ],
    );
  }

  /// Codes und Wortlaute aus `20261216110000_puzzle_answers.sql` und
  /// `20261216130000_puzzle_hints.sql`. Alles Unbekannte ist
  /// [PuzzleUnavailable], denn dann ist offen, was passiert ist.
  static PuzzleFailure _translate(PostgrestException error, StackTrace s) {
    final String code = error.code ?? 'unknown';
    return switch ((code, error.message)) {
      ('42501', _) => PuzzleSignInRequired(code: code, stackTrace: s),
      ('40001', 'puzzle version is no longer current') => PuzzleOutdated(
        code: code,
        stackTrace: s,
      ),
      ('40001', 'hint price changed') => PuzzleHintPriceChanged(
        code: code,
        stackTrace: s,
      ),
      ('55000', 'puzzle attempts exhausted') => PuzzleAttemptsExhausted(
        lockedUntilUtc: DateTime.tryParse('${error.details}')?.toUtc(),
        code: code,
        stackTrace: s,
      ),
      ('55000', 'not enough coins') => PuzzleHintTooExpensive(
        code: code,
        stackTrace: s,
      ),
      ('22023', 'answer does not fit this puzzle') ||
      (
        '22023',
        'puzzle version, language and bounded answer required',
      ) => PuzzleAnswerUnreadable(code: code, stackTrace: s),
      ('22023', _) ||
      ('0A000', _) => PuzzleNotAvailable(code: code, stackTrace: s),
      _ => PuzzleUnavailable(code: code, stackTrace: s),
    };
  }
}
