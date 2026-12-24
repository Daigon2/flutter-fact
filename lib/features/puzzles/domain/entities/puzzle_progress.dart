/// Was ein Konto mit einem Rätsel schon gemacht hat (`get_my_puzzle_progress`).
final class PuzzleProgress {
  /// Erzeugt einen Stand.
  const PuzzleProgress({
    required this.puzzleId,
    required this.isSolved,
    this.lockedUntilUtc,
    this.attemptsLeft,
  });

  /// Welches Rätsel.
  final String puzzleId;

  /// Hat der Server eine richtige Antwort von diesem Konto?
  final bool isSolved;

  /// Bis wann er keine Antwort annimmt. Kann in der Vergangenheit liegen.
  final DateTime? lockedUntilUtc;

  /// Wie viele Versuche der Server noch annimmt, `null`, wenn er dazu nichts
  /// gesagt hat oder das Rätsel gelöst ist.
  final int? attemptsLeft;

  /// Lohnt es sich gerade nicht, dieses Rätsel zu öffnen?
  bool isDoneAt(DateTime now) =>
      isSolved || (lockedUntilUtc?.isAfter(now) ?? false);

  /// Führt zwei Auskünfte zusammen, egal welche älter ist.
  ///
  /// Gelöst bleibt gelöst, eine Sperre rückt nur nach hinten, und Versuche
  /// werden nur weniger. So kann eine langsame Antwort des Servers nicht
  /// überschreiben, was seither passiert ist.
  PuzzleProgress mergedWith(PuzzleProgress? other) {
    if (other == null) {
      return this;
    }
    final DateTime? mine = lockedUntilUtc;
    final DateTime? theirs = other.lockedUntilUtc;
    final int? myAttempts = attemptsLeft;
    final int? theirAttempts = other.attemptsLeft;
    return PuzzleProgress(
      puzzleId: puzzleId,
      isSolved: isSolved || other.isSolved,
      lockedUntilUtc: mine == null || (theirs != null && theirs.isAfter(mine))
          ? theirs
          : mine,
      attemptsLeft:
          myAttempts == null ||
              (theirAttempts != null && theirAttempts < myAttempts)
          ? theirAttempts
          : myAttempts,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PuzzleProgress &&
      other.puzzleId == puzzleId &&
      other.isSolved == isSolved &&
      other.lockedUntilUtc == lockedUntilUtc &&
      other.attemptsLeft == attemptsLeft;

  @override
  int get hashCode =>
      Object.hash(puzzleId, isSolved, lockedUntilUtc, attemptsLeft);
}
