/// Die Reiseliste: Städte, die man sich für später merkt (P64),
/// `window.factTripWish` in `daily-story.jsx:95-105`.
///
/// Die PWA hält sie unter `fact_trip_wishlist` für das ganze Gerät, und
/// `clearUserScope` (`storage.jsx:99-103`) löscht sie beim Abmelden nicht. Wer
/// sich danach am selben Gerät anmeldet, sieht die Reiseziele des Vorgängers
/// (E-168). Hier gehört die Liste dem Gast oder einem Konto.
library;

/// [list] mit [cityId] hinten dran, oder ohne, wenn sie schon drin war.
List<String> toggleTripCity(List<String> list, String cityId) =>
    list.contains(cityId)
    ? <String>[
        for (final String city in list)
          if (city != cityId) city,
      ]
    : <String>[...list, cityId];

/// Die Liste eines Kontos nach dem Anmelden: seine Städte, dann die des
/// Gastes, die noch fehlen.
List<String> mergeTripLists({
  required List<String> account,
  required List<String> guest,
}) => <String>[
  ...account,
  for (final String city in guest)
    if (!account.contains(city)) city,
];

/// Wo die Liste liegt, je Gast oder Konto.
abstract interface class TripWishlistStore {
  /// Die Städte von [account] (`null` für den Gast), in der Reihenfolge des
  /// Merkens.
  List<String> read(String? account);

  /// Ersetzt die Liste von [account]. Eine leere Liste entfernt den Eintrag.
  Future<void> write(String? account, List<String> cities);
}

/// Ein Speicher im Arbeitsspeicher, für Tests und als Standard.
final class InMemoryTripWishlistStore implements TripWishlistStore {
  final Map<String?, List<String>> _lists = <String?, List<String>>{};

  @override
  List<String> read(String? account) =>
      List<String>.unmodifiable(_lists[account] ?? const <String>[]);

  @override
  Future<void> write(String? account, List<String> cities) async {
    if (cities.isEmpty) {
      _lists.remove(account);
    } else {
      _lists[account] = List<String>.of(cities);
    }
  }
}
