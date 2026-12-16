/// Für welche Städte auf diesem Gerät schon eine Einladung erschien (P43).
///
/// Entspricht `fact_seen_city_intros` (`storage.jsx:223-235`). Gehört dem
/// Gerät und nicht dem Konto; Begründung in
/// `docs/rebuild/p42-p43-staedte.md`.
///
/// Lesen ist synchron, weil `bootstrap()` den Gerätespeicher vorlädt.
abstract interface class CityIntroSeenStore {
  /// Die Slugs der Städte.
  Set<String> readSeen();

  /// Ersetzt die Liste.
  Future<void> writeSeen(Set<String> slugs);
}

/// Flüchtiger Speicher, Vorgabe für Tests.
class InMemoryCityIntroSeenStore implements CityIntroSeenStore {
  /// [seen] sind schon gezeigte Städte.
  InMemoryCityIntroSeenStore([Set<String> seen = const <String>{}])
    : _seen = Set<String>.of(seen);

  Set<String> _seen;

  @override
  Set<String> readSeen() => Set<String>.of(_seen);

  @override
  Future<void> writeSeen(Set<String> slugs) async {
    _seen = Set<String>.of(slugs);
  }
}
