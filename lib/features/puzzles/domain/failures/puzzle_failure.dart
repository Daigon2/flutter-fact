/// Warum ein Rätselaufruf nicht durchging. Welcher Servercode welcher Fall
/// ist, steht in `SupabasePuzzleRepository`.
///
/// Einen Fehler „zu weit weg“ oder „noch nicht gesammelt“ gibt es hier nicht:
/// der Server prüft beides beim Rätsel nicht (P13), nur beim Sammeln.
sealed class PuzzleFailure implements Exception {
  /// Erzeugt einen Fehler.
  const PuzzleFailure({this.code, this.stackTrace});

  /// Technischer Code für die Diagnose.
  final String? code;

  /// Woher er kam.
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType(code: $code)';
}

/// Ohne Konto geht es nicht, auch nicht mit einem Gastkonto.
final class PuzzleSignInRequired extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleSignInRequired({super.code, super.stackTrace});
}

/// Das Rätsel gibt es gerade nicht, oder nicht in dieser Sprache.
final class PuzzleNotAvailable extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleNotAvailable({super.code, super.stackTrace});
}

/// Die Redaktion hat eine neue Fassung veröffentlicht. Neu laden.
final class PuzzleOutdated extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleOutdated({super.code, super.stackTrace});
}

/// Mit dieser Eingabe kann der Server nichts anfangen. Kostet keinen Versuch.
final class PuzzleAnswerUnreadable extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleAnswerUnreadable({super.code, super.stackTrace});
}

/// Keine Versuche mehr.
final class PuzzleAttemptsExhausted extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleAttemptsExhausted({
    this.lockedUntilUtc,
    super.code,
    super.stackTrace,
  });

  /// Ab wann es weitergeht.
  final DateTime? lockedUntilUtc;
}

/// Eine Bildstelle wird in 24 Stunden nur auf einem Weg beantwortet: auf dem
/// Bild oder aus der Liste. Dieser hier war der andere. Kostet keinen Versuch.
final class PuzzleOtherRouteChosen extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleOtherRouteChosen({this.freeAtUtc, super.code, super.stackTrace});

  /// Ab wann die Wahl wieder frei ist.
  final DateTime? freeAtUtc;
}

/// Der Tipp kostet inzwischen etwas anderes. Gekauft wurde nichts.
final class PuzzleHintPriceChanged extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleHintPriceChanged({super.code, super.stackTrace});
}

/// Die Coins reichen nicht.
final class PuzzleHintTooExpensive extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleHintTooExpensive({super.code, super.stackTrace});
}

/// Keine Antwort oder eine unbekannte. **Was der Server getan hat, ist offen**,
/// deshalb muss die Wiederholung dieselbe Operationskennung tragen.
final class PuzzleUnavailable extends PuzzleFailure {
  /// Erzeugt den Fehler.
  const PuzzleUnavailable({super.code, super.stackTrace});
}
