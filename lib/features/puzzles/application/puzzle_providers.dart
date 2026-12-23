import 'package:fact_app/features/puzzles/domain/entities/puzzle.dart';
import 'package:fact_app/features/puzzles/domain/repositories/picture_puzzle_repository.dart';
import 'package:fact_app/features/puzzles/domain/repositories/puzzle_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Der Weg zum Server. `bootstrap.dart` setzt die echte Umsetzung ein.
final puzzleRepositoryProvider = Provider<PuzzleRepository>(
  (ref) => unavailablePuzzleRepository,
);

/// Woher Bildrätsel kommen (F4). `bootstrap.dart` setzt die echte Umsetzung nur
/// ein, wenn der Schalter an ist; sonst fragt niemand danach.
final picturePuzzleRepositoryProvider = Provider<PicturePuzzleRepository>(
  (ref) => noPicturePuzzles,
);

/// Die Uhr für Sperren, in Tests fest.
final puzzleClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// Zu welchem Fakt und in welcher Sprache.
typedef FactPuzzlesKey = ({int factId, String languageCode});

/// Die Rätsel eines Fakts in einer Sprache, ohne die mit Bild.
///
/// Die Sprache gehört zum Schlüssel: wer umschaltet, lädt neu und sieht nie
/// eine deutsche Frage unter englischen Knöpfen. Ein Konto gehört nicht dazu,
/// die Fragen sind für alle gleich.
///
/// Ohne stille Wiederholung, der Bildschirm zeigt den Fehler und einen Knopf.
final factPuzzlesProvider = FutureProvider.autoDispose
    .family<List<Puzzle>, FactPuzzlesKey>(
      (ref, key) => ref
          .watch(puzzleRepositoryProvider)
          .puzzlesOfFact(key.factId, key.languageCode),
      retry: (int retryCount, Object error) => null,
    );

/// Die Bildrätsel eines Fakts (F4), für sich geladen: scheitern sie, bleiben
/// die anderen spielbar.
final factPicturePuzzlesProvider = FutureProvider.autoDispose
    .family<List<Puzzle>, FactPuzzlesKey>(
      (ref, key) => ref
          .watch(picturePuzzleRepositoryProvider)
          .picturePuzzlesOfFact(key.factId, key.languageCode),
      retry: (int retryCount, Object error) => null,
    );
