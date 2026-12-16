/// Was ein Konto mit einem Rätsel schon gemacht hat (`get_my_puzzle_progress`).
final class PuzzleProgress {
  /// Erzeugt einen Stand.
  const PuzzleProgress({
    required this.puzzleId,
    required this.isSolved,
    this.lockedUntilUtc,
  });

  /// Welches Rätsel.
  final String puzzleId;

  /// Hat der Server eine richtige Antwort von diesem Konto?
  final bool isSolved;

  /// Bis wann er keine Antwort annimmt. Kann in der Vergangenheit liegen.
  final DateTime? lockedUntilUtc;

  /// Lohnt es sich gerade nicht, dieses Rätsel zu öffnen?
  bool isDoneAt(DateTime now) =>
      isSolved || (lockedUntilUtc?.isAfter(now) ?? false);

  /// Führt zwei Auskünfte zusammen, egal welche älter ist.
  ///
  /// Gelöst bleibt gelöst, und eine Sperre rückt nur nach hinten. So kann eine
  /// langsame Antwort des Servers nicht überschreiben, was seither passiert ist.
  PuzzleProgress mergedWith(PuzzleProgress? other) {
    if (other == null) {
      return this;
    }
    final DateTime? mine = lockedUntilUtc;
    final DateTime? theirs = other.lockedUntilUtc;
    return PuzzleProgress(
      puzzleId: puzzleId,
      isSolved: isSolved || other.isSolved,
      lockedUntilUtc: mine == null || (theirs != null && theirs.isAfter(mine))
          ? theirs
          : mine,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PuzzleProgress &&
      other.puzzleId == puzzleId &&
      other.isSolved == isSolved &&
      other.lockedUntilUtc == lockedUntilUtc;

  @override
  int get hashCode => Object.hash(puzzleId, isSolved, lockedUntilUtc);
}
