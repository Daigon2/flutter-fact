import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/failures/puzzle_failure.dart';

/// Woher die Bildrätsel kommen (F4).
///
/// Getrennt von `PuzzleRepository`, weil auch der Server sie getrennt liefert:
/// eine App, die sie nicht kennt, bekommt sie so nie zu sehen. Beantwortet
/// werden sie wie alle anderen.
abstract interface class PicturePuzzleRepository {
  /// Die Bildrätsel eines Fakts in [languageCode], leer, wenn es keine gibt.
  /// Wirft nur [PuzzleFailure].
  Future<List<Puzzle>> picturePuzzlesOfFact(int factId, String languageCode);
}

/// Der Stand mit ausgeschaltetem Schalter: keine, und niemand wird gefragt.
const PicturePuzzleRepository noPicturePuzzles = _NoPicturePuzzles();

final class _NoPicturePuzzles implements PicturePuzzleRepository {
  const _NoPicturePuzzles();

  @override
  Future<List<Puzzle>> picturePuzzlesOfFact(
    int factId,
    String languageCode,
  ) async => const <Puzzle>[];
}
