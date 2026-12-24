/// Wie weit der Server mit dem Löschen eines Kontos gekommen ist (P79).
enum AccountDeletionOutcome {
  /// Daten und Login sind weg.
  deleted,

  /// Das Konto ist endgültig geschlossen. Den Rest löscht der Server von
  /// selbst, spätestens mit seinem nächsten geplanten Lauf.
  closed,
}
