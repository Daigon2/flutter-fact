/// Warum sich ein Fakt nicht merken ließ. Trägt nur einen Code, nie die Meldung
/// des Servers.
sealed class SaveFactFailure implements Exception {
  /// Erzeugt einen Fehlschlag.
  const SaveFactFailure({required this.code, this.stackTrace});

  /// Technischer Code für die Diagnose.
  final String code;

  /// Wo es passiert ist.
  final StackTrace? stackTrace;

  @override
  String toString() => '$runtimeType($code)';
}

/// Den Fakt gibt es nicht mehr.
final class SaveFactGone extends SaveFactFailure {
  /// Erzeugt den Fehlschlag.
  const SaveFactGone({required super.code, super.stackTrace});
}

/// Kein Netz, keine Antwort oder eine unlesbare. Ob der Server gebucht hat, ist
/// offen; beim nächsten Abgleich steht es fest.
final class SaveFactUnavailable extends SaveFactFailure {
  /// Erzeugt den Fehlschlag.
  const SaveFactUnavailable({required super.code, super.stackTrace});
}
