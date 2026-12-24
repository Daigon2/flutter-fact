/// Was ein Rallyeplan über einen Fakt wissen muss.
///
/// `rally` kennt keine Fakten. Der Server liefert das hier zu jedem
/// gespeicherten Plan, der Editor baut es für neue Stationen aus den geladenen
/// Fakten. Eine Lösung steht nirgends darin (E-440).
library;

import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';

/// Findet den heutigen Stand eines Fakts, `null`, wenn es ihn nicht gibt.
///
/// Erst fragen, wenn die Fakten geladen sind: Ein noch unbekannter sähe sonst
/// aus wie ein gelöschter.
typedef StationFacts = StationFact? Function(int factId);

/// Taugt ein Rätsel für eine Runde?
enum PuzzleFit {
  /// Ja.
  good,

  /// Es fehlt in einer Sprache der App.
  missingLanguage,

  /// Schätzfrage, Foto oder vor Ort nicht zu finden. Eine Schätzfrage von FACT
  /// verriete im Finale ihre Lösung (J165).
  notForRounds,
}

/// Ein Fakt als Ort einer Station, so wie er heute ist.
final class StationFact {
  /// Erzeugt einen Fakt.
  const StationFact({
    required this.factId,
    required this.place,
    required this.point,
    required this.puzzles,
    this.isArchived = false,
  });

  /// Der Fakt.
  final int factId;

  /// Wie der Ort heißt.
  final String place;

  /// Wo er liegt. Bleibt auch bei einem archivierten bekannt, daran hängt der
  /// Vorschlag für einen Ersatz.
  final RoundPoint point;

  /// Seine Rätsel in der gültigen Fassung.
  final List<StationPuzzle> puzzles;

  /// Hat die Redaktion ihn herausgenommen?
  final bool isArchived;

  /// Die Rätsel, die man für eine Station wählen kann.
  Iterable<StationPuzzle> get choosable => puzzles.where(
    (StationPuzzle p) => !isArchived && p.fit == PuzzleFit.good,
  );

  /// Das Rätsel [puzzleId], `null`, wenn es nicht mehr dazugehört.
  StationPuzzle? puzzle(String puzzleId) {
    for (final StationPuzzle puzzle in puzzles) {
      if (puzzle.id == puzzleId) {
        return puzzle;
      }
    }
    return null;
  }
}

/// Ein Rätsel von FACT, ohne Lösung.
final class StationPuzzle {
  /// Erzeugt ein Rätsel.
  const StationPuzzle({
    required this.id,
    required this.question,
    this.hint,
    this.fit = PuzzleFit.good,
  });

  /// Die Kennung über alle Fassungen hinweg.
  final String id;

  /// Die Frage in der Sprache dieser Person.
  final String question;

  /// Der erste Hinweis.
  final String? hint;

  /// Taugt es für eine Runde?
  final PuzzleFit fit;
}
