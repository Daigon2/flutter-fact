/// Merkt je Konto, dass der Hinweis auf den Kiosk schon da war (P131e),
/// `kiosk_nudged` in `app.jsx:318-324`.
///
/// Die PWA merkt es je Browser: der Zweite am selben Gerät bekam ihn nie.
/// Hier gehört es zum Konto und geht beim Abmelden mit (`accountScopedKeys`).
abstract interface class KioskNudgeStore {
  /// Ob [account] den Hinweis schon gesehen hat.
  bool wasShown(String account);

  /// Merkt es. Scheitert still.
  Future<void> markShown(String account);
}

/// Ein Merkzettel nur im Speicher, für Tests und als Vorgabe.
final class InMemoryKioskNudgeStore implements KioskNudgeStore {
  final Set<String> _shown = <String>{};

  @override
  bool wasShown(String account) => _shown.contains(account);

  @override
  Future<void> markShown(String account) async => _shown.add(account);
}
