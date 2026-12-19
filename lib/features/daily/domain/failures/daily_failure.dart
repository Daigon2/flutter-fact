/// Warum ein Daily-Aufruf nicht durchging. Welcher Servercode welcher Fall ist,
/// steht in `SupabaseDailyRepository`.
sealed class DailyFailure implements Exception {
  /// Erzeugt einen Fehler.
  const DailyFailure({this.code, this.stackTrace});

  /// Technischer Code für die Diagnose.
  final String? code;

  /// Woher er kam.
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType(code: $code)';
}

/// Kein Netz, Zeitüberschreitung oder eine unlesbare Antwort. Was passiert
/// ist, ist offen; eine Wiederholung mit derselben Kennung zählt nicht doppelt.
final class DailyUnavailable extends DailyFailure {
  /// Erzeugt den Fehler.
  const DailyUnavailable({super.code, super.stackTrace});
}

/// Die Geschichte gibt es nicht oder noch nicht.
final class DailyStoryGone extends DailyFailure {
  /// Erzeugt den Fehler.
  const DailyStoryGone({super.code, super.stackTrace});
}

/// Der Server lehnt die Eingabe ab. Ein Fehler der App, nicht des Nutzers.
final class DailyInputRejected extends DailyFailure {
  /// Erzeugt den Fehler.
  const DailyInputRejected({super.code, super.stackTrace});
}

/// Falscher Weg: ein Konto rät nicht als Gast, ein Gast gibt nicht ab.
final class DailyWrongIdentity extends DailyFailure {
  /// Erzeugt den Fehler.
  const DailyWrongIdentity({super.code, super.stackTrace});
}

/// Der Server kennt einen anderen Stand als den erwarteten (`40001`), etwa
/// weil ein anderes Gerät die Zone des Kontos schon gesetzt hat (P64).
final class DailyVersionConflict extends DailyFailure {
  /// Erzeugt den Fehler.
  const DailyVersionConflict({super.code, super.stackTrace});
}
