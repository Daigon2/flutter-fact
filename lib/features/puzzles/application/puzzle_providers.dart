import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/repositories/puzzle_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Weg zum Server. `bootstrap.dart` setzt die echte Umsetzung ein.
final puzzleRepositoryProvider = Provider<PuzzleRepository>(
  (ref) => unavailablePuzzleRepository,
);

/// Die Uhr für Sperren, in Tests fest.
final puzzleClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Die Rätsel eines Fakts in einer Sprache.
///
/// Die Sprache gehört zum Schlüssel: wer umschaltet, lädt neu und sieht nie
/// eine deutsche Frage unter englischen Knöpfen. Ein Konto gehört nicht dazu,
/// die Fragen sind für alle gleich.
///
/// Ohne stille Wiederholung, der Bildschirm zeigt den Fehler und einen Knopf.
final factPuzzlesProvider = FutureProvider.autoDispose
    .family<List<Puzzle>, ({int factId, String languageCode})>(
      (ref, key) => ref
          .watch(puzzleRepositoryProvider)
          .puzzlesOfFact(key.factId, key.languageCode),
      retry: (int retryCount, Object error) => null,
    );
