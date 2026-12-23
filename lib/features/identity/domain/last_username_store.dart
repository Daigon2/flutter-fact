/// Der Benutzername eines Kontos, wie der Server ihn zuletzt genannt hat
/// (P117, E-330). Ohne Netz bleibt der Pass im Profil damit nicht namenlos.
abstract interface class LastUsernameStore {
  /// Der Name von [account], oder `null`: nie gesehen oder nie gewählt.
  String? read(String account);

  /// Merkt sich [username], `null` vergisst ihn.
  Future<void> write(String account, String? username);
}

/// Vergisst beim Beenden alles. Für Tests und als Vorgabe ohne Komposition.
final class InMemoryLastUsernameStore implements LastUsernameStore {
  final Map<String, String> _names = <String, String>{};

  @override
  String? read(String account) => _names[account];

  @override
  Future<void> write(String account, String? username) async {
    if (username == null) {
      _names.remove(account);
    } else {
      _names[account] = username;
    }
  }
}
