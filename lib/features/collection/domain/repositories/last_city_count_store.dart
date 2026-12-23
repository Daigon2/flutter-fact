/// Wie viele Städte im Reisebuch zuletzt einen Band hatten (P117, E-330).
///
/// Die Zahl folgt aus den Fakten, und die gibt es ohne Netz nicht (E-142).
/// `null` als Konto ist der Gast.
abstract interface class LastCityCountStore {
  /// Die Zahl für [account], oder `null`, wenn sie nie berechnet wurde.
  int? read(String? account);

  /// Merkt sich [count].
  Future<void> write(String? account, int count);
}

/// Vergisst beim Beenden alles. Für Tests und als Vorgabe ohne Komposition.
final class InMemoryLastCityCountStore implements LastCityCountStore {
  final Map<String?, int> _counts = <String?, int>{};

  @override
  int? read(String? account) => _counts[account];

  @override
  Future<void> write(String? account, int count) async {
    _counts[account] = count;
  }
}
