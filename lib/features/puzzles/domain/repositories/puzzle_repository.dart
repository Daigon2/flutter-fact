import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_answer_result.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_hint.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';

/// Der Weg zu den Rätseln auf dem Server.
///
/// Jede Methode wirft nur [PuzzleFailure].
abstract interface class PuzzleRepository {
  /// Die Rätsel eines Fakts in [languageCode], leer, wenn es dort keine gibt.
  Future<List<Puzzle>> puzzlesOfFact(int factId, String languageCode);

  /// Was das angemeldete Konto schon gelöst hat und was gesperrt ist. Rätsel
  /// ohne Versuch fehlen.
  Future<List<PuzzleProgress>> myProgress();

  /// Lässt [answer] auswerten.
  ///
  /// [operationId] bleibt beim Wiederholen derselben Antwort gleich, sonst
  /// zählt die Wiederholung als neuer Versuch.
  Future<PuzzleAnswerResult> submitAnswer({
    required String versionId,
    required String languageCode,
    required String answer,
    required String operationId,
  });

  /// Die Tipps mit Preis, Texte nur für die schon aufgedeckten.
  Future<List<PuzzleHint>> hints({
    required String versionId,
    required String languageCode,
  });

  /// Deckt Tipp [number] auf. [shownPrice] ist der Preis, den der Spieler
  /// gesehen hat; gilt er nicht mehr, lehnt der Server ab.
  Future<PuzzleHintPurchase> revealHint({
    required String versionId,
    required String languageCode,
    required int number,
    required int shownPrice,
    required String operationId,
  });
}

/// Die Voreinstellung ohne Server.
const PuzzleRepository unavailablePuzzleRepository =
    _UnavailablePuzzleRepository();

class _UnavailablePuzzleRepository implements PuzzleRepository {
  const _UnavailablePuzzleRepository();

  static const PuzzleUnavailable _failure = PuzzleUnavailable(
    code: 'puzzle_repository_not_configured',
  );

  @override
  Future<List<Puzzle>> puzzlesOfFact(int factId, String languageCode) async =>
      throw _failure;

  @override
  Future<List<PuzzleProgress>> myProgress() async => throw _failure;

  @override
  Future<PuzzleAnswerResult> submitAnswer({
    required String versionId,
    required String languageCode,
    required String answer,
    required String operationId,
  }) async => throw _failure;

  @override
  Future<List<PuzzleHint>> hints({
    required String versionId,
    required String languageCode,
  }) async => throw _failure;

  @override
  Future<PuzzleHintPurchase> revealHint({
    required String versionId,
    required String languageCode,
    required int number,
    required int shownPrice,
    required String operationId,
  }) async => throw _failure;
}
