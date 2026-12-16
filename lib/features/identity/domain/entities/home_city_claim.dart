/// Wie das Nachtragen des Heimatorts ausging (P12b).
///
/// Ein Fehlschlag, der einen weiteren Versuch verdient, ist kein Wert hier,
/// sondern eine `AuthFailure`. Ablauf und Begründung stehen in
/// `docs/rebuild/p12b-heimatort.md`.
enum HomeCityClaim {
  /// Das Konto hat bei der Registrierung keine Stadt gewählt, oder sie ist
  /// längst eingetragen.
  nothingPending,

  /// Die Stadt steht jetzt in den Einstellungen des Kontos.
  stored,

  /// Das Konto hatte schon einen Heimatort. Er bleibt.
  alreadySet,

  /// Die gewählte Stadt ist nicht mehr freigeschaltet. Es wird nicht noch
  /// einmal versucht.
  cityUnavailable,
}
