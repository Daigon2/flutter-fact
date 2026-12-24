/// Das Konto, das an diesem Handy zuletzt angemeldet war (P121, E-690).
///
/// Geschrieben beim Anmelden, gelöscht nur, wenn jemand mit Absicht geht:
/// Abmelden, Konto löschen, oder den Hinweis „neu anmelden“ wegtippen. Steht
/// hier ein Konto und niemand ist angemeldet, hat die Sitzung also von außen
/// geendet. Daran erkennt die App es auch, wenn es passierte, bevor jemand
/// zuhörte: Supabase erneuert den Schlüssel schon während des Starts.
abstract interface class SignedInAccountStore {
  /// Die Kennung, `null` ohne Eintrag.
  String? read();

  /// Merkt [userId].
  Future<void> write(String userId);

  /// Vergisst den Eintrag. Danach gilt das Ende der Sitzung als gewollt.
  Future<void> clear();
}

/// Flüchtige Umsetzung für Tests und als Standard des Providers.
class InMemorySignedInAccountStore implements SignedInAccountStore {
  /// [account] ist der Eintrag zu Beginn.
  InMemorySignedInAccountStore([this._account]);

  String? _account;

  @override
  String? read() => _account;

  @override
  Future<void> write(String userId) async => _account = userId;

  @override
  Future<void> clear() async => _account = null;
}
