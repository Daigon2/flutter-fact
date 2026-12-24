import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/features/progression/application/progress_providers.dart';
import 'package:fact_app/features/puzzles/application/puzzle_providers.dart';
import 'package:fact_app/features/puzzles/domain/entities/puzzle_progress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Was die App über die Rätsel eines Kontos weiß.
final class PuzzleProgressBook {
  /// Erzeugt einen Stand.
  const PuzzleProgressBook({
    this.byPuzzleId = const <String, PuzzleProgress>{},
    this.isComplete = false,
  });

  /// Je Rätsel, das das Konto schon versucht hat.
  final Map<String, PuzzleProgress> byPuzzleId;

  /// Hat der Server einmal geantwortet? Vorher heißt ein fehlender Eintrag nur
  /// „unbekannt“, nicht „ungelöst“.
  final bool isComplete;
}

/// Der Stand je Konto (E-100). Für Gäste bleibt er leer und vollständig, sie
/// können nichts lösen.
final puzzleProgressProvider =
    NotifierProvider.family<
      PuzzleProgressNotifier,
      PuzzleProgressBook,
      String?
    >(PuzzleProgressNotifier.new);

/// Holt den Stand des angemeldeten Kontos, beim Start, nach dem Anmelden und
/// bei jedem Kontowechsel. Die App-Wurzel hält ihn wach (`lib/app/app.dart`).
///
/// Scheitert das Lesen, wird es nachgeholt, sobald der Server wieder zu
/// erreichen ist. Bis dahin kann man alles spielen, der Server lehnt ab, was
/// gesperrt ist.
final puzzleProgressSyncProvider = FutureProvider<void>((ref) async {
  final String? account = ref.watch(progressionAccountProvider);
  if (account == null) {
    return;
  }
  final List<PuzzleProgress> known = await loadWithRecovery(
    ref,
    () => ref.watch(puzzleRepositoryProvider).myProgress(),
  );
  if (ref.mounted) {
    ref.read(puzzleProgressProvider(account).notifier).complete(known);
  }
}, retry: leaveToLoadRecovery);

/// Besitzer von [puzzleProgressProvider].
class PuzzleProgressNotifier extends Notifier<PuzzleProgressBook> {
  /// Erzeugt den Notifier für [account].
  PuzzleProgressNotifier(this.account);

  /// Wessen Stand das ist, `null` für Gäste.
  final String? account;

  @override
  PuzzleProgressBook build() => PuzzleProgressBook(isComplete: account == null);

  /// Übernimmt die Liste des Servers.
  void complete(List<PuzzleProgress> known) => _merge(known, isComplete: true);

  /// Trägt nach, was eine Antwort gerade ergeben hat.
  void record(PuzzleProgress progress) =>
      _merge(<PuzzleProgress>[progress], isComplete: state.isComplete);

  void _merge(List<PuzzleProgress> news, {required bool isComplete}) {
    state = PuzzleProgressBook(
      byPuzzleId: Map<String, PuzzleProgress>.unmodifiable(
        <String, PuzzleProgress>{
          ...state.byPuzzleId,
          for (final PuzzleProgress entry in news)
            entry.puzzleId: entry.mergedWith(state.byPuzzleId[entry.puzzleId]),
        },
      ),
      isComplete: isComplete,
    );
  }
}
