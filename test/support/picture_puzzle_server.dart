/// Ein Server für Bildrätsel im Speicher, mit den Regeln aus
/// `docs/rebuild/nv1-fotos.md` 4e: Versuche in 24 Stunden, Quittungen,
/// Fassungen (F4).
library;

import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_image.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';
import 'package:fact_app/features/puzzles/domain/repositories/picture_puzzle_repository.dart';
import 'package:fact_app/features/puzzles/domain/repositories/puzzle_repository.dart';

/// Das Bild der erfundenen Rätsel, geladen aus `PictureServer` (4:3 quer).
PuzzleImage puzzleImage({
  bool creditRevealsAnswer = true,
  bool solvableWithoutPicture = true,
}) => PuzzleImage(
  small: Uri.parse('https://bilder.invalid/damals_480.png'),
  large: Uri.parse('https://bilder.invalid/damals_1600.png'),
  width: 1600,
  height: 1200,
  altText: 'Vier Häuser mit spitzen Dächern',
  title: 'Blick zum Alten Turm',
  author: 'Erika Beispiel',
  license: 'CC BY-SA 4.0',
  sourceUrl: Uri.parse('https://commons.wikimedia.org/wiki/File:X.jpg'),
  creditRevealsAnswer: creditRevealsAnswer,
  solvableWithoutPicture: solvableWithoutPicture,
);

/// Ein Rätsel mit dem, was nur der Server weiß.
final class ServedPuzzle {
  /// Erzeugt es.
  ServedPuzzle(this.puzzle, {required this.solution, this.explanation});

  /// Was die App bekommt.
  Puzzle puzzle;

  /// Die richtige Antwort oder Kennung.
  final String solution;

  /// Die Erklärung, nur nach der richtigen Antwort.
  final String? explanation;
}

/// Der Server.
final class PicturePuzzleServer
    implements PuzzleRepository, PicturePuzzleRepository {
  /// Erzeugt ihn mit [pictures] als Bildrätseln eines Fakts.
  PicturePuzzleServer(this.pictures);

  /// Die Bildrätsel.
  final List<ServedPuzzle> pictures;

  /// Die gewöhnlichen Rätsel desselben Fakts.
  List<Puzzle> plain = const <Puzzle>[];

  /// Die Uhr des Servers.
  DateTime now = DateTime.utc(2026, 12, 16, 12);

  /// Ohne Netz kommt keine Frage an.
  bool offline = false;

  /// Die nächste Antwort wird gebucht, aber die Verbindung reißt vorher ab.
  bool losesNextReply = false;

  /// Bildrätsel ließen sich nicht laden, gewöhnliche schon.
  bool pictureListFails = false;

  /// Welche Fakten nach Bildrätseln gefragt wurden.
  final List<(int, String)> pictureLoads = <(int, String)>[];

  /// Alles, was ankam, samt Wiederholungen.
  final List<({String answer, String operationId})> received =
      <({String answer, String operationId})>[];

  final Map<String, PuzzleAnswerResult> _receipts =
      <String, PuzzleAnswerResult>{};
  final List<_Attempt> _attempts = <_Attempt>[];

  /// Wie viele Versuche gezählt haben.
  int get countedAttempts => _attempts.length;

  @override
  Future<List<Puzzle>> puzzlesOfFact(int factId, String languageCode) async {
    if (offline) {
      throw const PuzzleUnavailable();
    }
    return plain;
  }

  @override
  Future<List<Puzzle>> picturePuzzlesOfFact(
    int factId,
    String languageCode,
  ) async {
    pictureLoads.add((factId, languageCode));
    if (offline || pictureListFails) {
      throw const PuzzleUnavailable();
    }
    return <Puzzle>[
      for (final ServedPuzzle served in pictures)
        if (served.puzzle.languageCode == languageCode) served.puzzle,
    ];
  }

  @override
  Future<List<PuzzleProgress>> myProgress() async => <PuzzleProgress>[
    for (final ServedPuzzle served in pictures)
      if (_of(served.puzzle.id).isNotEmpty)
        PuzzleProgress(
          puzzleId: served.puzzle.id,
          isSolved: _isSolved(served.puzzle.id),
          lockedUntilUtc: _lockedUntil(served),
        ),
  ];

  @override
  Future<PuzzleAnswerResult> submitAnswer({
    required String versionId,
    required String languageCode,
    required String answer,
    required String operationId,
  }) async {
    if (offline) {
      throw const PuzzleUnavailable();
    }
    received.add((answer: answer, operationId: operationId));
    final PuzzleAnswerResult result = _receipts[operationId] ??= _evaluate(
      versionId,
      answer,
    );
    if (losesNextReply) {
      losesNextReply = false;
      throw const PuzzleUnavailable();
    }
    return result;
  }

  PuzzleAnswerResult _evaluate(String versionId, String answer) {
    final ServedPuzzle? served = pictures
        .where((ServedPuzzle s) => s.puzzle.versionId == versionId)
        .firstOrNull;
    if (served == null) {
      throw const PuzzleOutdated();
    }
    final String id = served.puzzle.id;
    final bool already = _isSolved(id);
    final bool correct = served.solution == answer;
    if (!already) {
      if (_lockedUntil(served) case final DateTime until) {
        throw PuzzleAttemptsExhausted(lockedUntilUtc: until);
      }
      _attempts.add(_Attempt(id, now, correct: correct));
    }
    final bool failed = !correct && !already;
    return PuzzleAnswerResult(
      correct: correct,
      alreadySolved: already,
      creditedCoins: correct && !already ? 10 : 0,
      coinBalance: _attempts.where((_Attempt a) => a.correct).length * 10,
      xp: 0,
      score: 0,
      attemptsLeft: failed ? _allowed(served) - _recent(id).length : null,
      lockedUntilUtc: failed ? _lockedUntil(served) : null,
      explanation: correct ? served.explanation : null,
    );
  }

  int _allowed(ServedPuzzle served) =>
      served.puzzle.form == PuzzleForm.choice ? 1 : 2;

  Iterable<_Attempt> _of(String id) =>
      _attempts.where((_Attempt a) => a.puzzleId == id);

  List<_Attempt> _recent(String id) => <_Attempt>[
    ..._of(id).where((_Attempt a) => a.at.isAfter(now.subtract(_window))),
  ];

  bool _isSolved(String id) => _of(id).any((_Attempt a) => a.correct);

  DateTime? _lockedUntil(ServedPuzzle served) {
    final List<_Attempt> recent = _recent(served.puzzle.id);
    final int allowed = _allowed(served);
    return _isSolved(served.puzzle.id) || recent.length < allowed
        ? null
        : recent[recent.length - allowed].at.add(_window);
  }

  static const Duration _window = Duration(hours: 24);

  @override
  Future<List<PuzzleHint>> hints({
    required String versionId,
    required String languageCode,
  }) async => const <PuzzleHint>[];

  @override
  Future<PuzzleHintPurchase> revealHint({
    required String versionId,
    required String languageCode,
    required int number,
    required int shownPrice,
    required String operationId,
  }) async => throw const PuzzleNotAvailable();
}

final class _Attempt {
  _Attempt(this.puzzleId, this.at, {required this.correct});

  final String puzzleId;
  final DateTime at;
  final bool correct;
}
