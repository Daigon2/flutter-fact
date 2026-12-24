import 'package:fact_app/features/facts/domain/entities/fact_puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/image_point.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_image.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:fact_app/features/puzzles/domain/repositories/picture_puzzle_repository.dart';
import 'package:fact_app/features/puzzles/domain/repositories/puzzle_repository.dart';
import 'package:fact_app/kernel/puzzle_difficulty.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Rätsel über die RPCs aus P13 und P15.
///
/// Bildrätsel kommen über eine eigene Funktion. Es gibt sie auf dem Server erst
/// nach D47, der Vertrag steht in `docs/rebuild/nv1-fotos.md` unter 4e.
class SupabasePuzzleRepository
    implements PuzzleRepository, PicturePuzzleRepository {
  /// Erzeugt den Adapter.
  SupabasePuzzleRepository(
    this._client, {
    this._timeout = const Duration(seconds: 15),
  });

  /// Rätsel eines Fakts je Sprache.
  static const String listFunction = 'get_fact_puzzles';

  /// Bildrätsel eines Fakts je Sprache (F10).
  static const String pictureListFunction = 'get_fact_picture_puzzles';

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
  Future<List<Puzzle>> puzzlesOfFact(int factId, String languageCode) =>
      _list(listFunction, factId, languageCode, _puzzle);

  @override
  Future<List<Puzzle>> picturePuzzlesOfFact(int factId, String languageCode) =>
      _list(pictureListFunction, factId, languageCode, _picturePuzzle);

  Future<List<Puzzle>> _list(
    String function,
    int factId,
    String languageCode,
    Puzzle? Function(Map<String, Object?> row) read,
  ) async {
    final Object? answer = await _call(function, <String, dynamic>{
      'p_fact_id': factId,
      'p_language': languageCode,
    });
    return _read(
      function,
      () => <Puzzle>[
        for (final Object? row in answer! as List<Object?>)
          ?read(row! as Map<String, Object?>),
      ],
    );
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
              attemptsLeft: (row['attempts_left'] as num?)?.toInt(),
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
        region: data['correct'] == true
            ? _region(data['region'])
            : const <List<ImagePoint>>[],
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

  /// Die Auswertungen, für die es ohne Antwortliste ein Feld gibt.
  static const Set<String> _typedKinds = <String>{
    'text',
    'number',
    'count',
    'estimate',
  };

  /// Ein Rätsel ohne Bild. Heute nennt der Server hier keine Auswertung; nennt
  /// er eine, muss die App sie können, sonst stünde da ein leeres Textfeld.
  static Puzzle? _puzzle(Map<String, Object?> row) {
    if (row['image'] != null ||
        (row['evaluation_type'] != null && !_canAnswer(row))) {
      return null;
    }
    return _withQuestion(row);
  }

  /// Ein Rätsel mit Bild, nur vollständig und nur, wenn die App es kann.
  static Puzzle? _picturePuzzle(Map<String, Object?> row) {
    final PuzzleImage? image = _image(row['image']);
    final bool asksForSpot = row['evaluation_type'] == 'region';
    final bool canAnswer = asksForSpot
        ? (row['choices'] as List<Object?>? ?? const []).length >= _listLength
        : _canAnswer(row);
    return image == null || !canAnswer
        ? null
        : _withQuestion(row, image: image, asksForSpot: asksForSpot);
  }

  /// So viele Antworten braucht die Liste einer Bildstelle mindestens. Mit
  /// weniger träfe man blind zu leicht.
  static const int _listLength = 5;

  /// Vielecke aus `[[[x, y], …], …]` in Promille. Unlesbares fehlt einfach:
  /// die Antwort ist gebucht, ein Fehler wäre hier gelogen.
  static List<List<ImagePoint>> _region(Object? raw) => <List<ImagePoint>>[
    if (raw is List<Object?>)
      for (final Object? polygon in raw)
        if (polygon is List<Object?>)
          if (<ImagePoint?>[
                for (final Object? corner in polygon)
                  if (corner case [final int x, final int y])
                    ImagePoint.tryParse('$x;$y')
                  else
                    null,
              ]
              case final List<ImagePoint?> corners
              when corners.length >= 3 && !corners.contains(null))
            corners.nonNulls.toList(growable: false),
  ];

  static bool _canAnswer(Map<String, Object?> row) =>
      switch (row['evaluation_type']) {
        'choice' => (row['choices'] as List<Object?>? ?? const []).isNotEmpty,
        final Object? kind => _typedKinds.contains(kind),
      };

  static PuzzleImage? _image(Object? raw) {
    if (raw is! Map<String, Object?>) {
      return null;
    }
    final Uri? small = _webAddress(raw['small']);
    final Uri? large = _webAddress(raw['large']);
    final Object? width = raw['width'];
    final Object? height = raw['height'];
    final String? altText = _filled(raw['alt_text']);
    if (small == null ||
        large == null ||
        width is! int ||
        height is! int ||
        width <= 0 ||
        height <= 0 ||
        altText == null) {
      return null;
    }
    return PuzzleImage(
      small: small,
      large: large,
      width: width,
      height: height,
      altText: altText,
      title: _filled(raw['title']),
      author: _filled(raw['author']),
      license: _filled(raw['license']),
      licenseUrl: _webAddress(raw['license_url']),
      sourceUrl: _webAddress(raw['source_url']),
      changes: _filled(raw['changes_note']),
      creditRevealsAnswer: raw['credit_reveals_answer'] != false,
      solvableWithoutPicture: raw['solvable_without_picture'] == true,
    );
  }

  static String? _filled(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static Uri? _webAddress(Object? value) {
    final Uri? address = value is String ? Uri.tryParse(value) : null;
    return address != null && address.isScheme('https') ? address : null;
  }

  /// `null` für ein Rätsel ohne brauchbare Frage. Ein defektes darf die
  /// anderen nicht mitreißen.
  static Puzzle? _withQuestion(
    Map<String, Object?> row, {
    PuzzleImage? image,
    bool asksForSpot = false,
  }) {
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
      image: image,
      asksForSpot: asksForSpot,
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
      // Der Wortlaut ist unser Vorschlag für D47.
      ('55000', 'puzzle answer route already chosen') => PuzzleOtherRouteChosen(
        freeAtUtc: DateTime.tryParse('${error.details}')?.toUtc(),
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
