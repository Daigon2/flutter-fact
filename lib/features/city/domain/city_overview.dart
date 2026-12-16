import 'package:fact_app/features/city/domain/entities/city.dart';

/// Eine Zeile des Städte-Blatts (P42).
final class CityOverviewEntry {
  /// [storyCount] ist `null`, solange die Anzahl unbekannt ist.
  const CityOverviewEntry({required this.city, required this.storyCount});

  /// Die Stadt.
  final City city;

  /// Geschichten in dieser Stadt, oder `null`, wenn die Fakten fehlen.
  final int? storyCount;

  /// Ob die Karte hinfliegen kann. Ohne Mittelpunkt gibt es kein Ziel.
  bool get canFly => city.center != null;
}

/// Was das Städte-Blatt zeigt, `mapCityList` (`screen-map.jsx:835-847`).
///
/// [storyCounts] zählt je Slug. Mit Zahlen stehen nur Städte mit mindestens
/// einer Geschichte da, die meisten zuerst. Die Länge dieser Liste ist das N
/// in „FACT gibt es in N Städten“, es gibt keine zweite Rechnung dafür.
///
/// Ohne Zahlen (`null`, die Fakten ließen sich nicht laden) stehen alle Städte
/// da. Dass es sie gibt, weiß die App trotzdem, und hinfliegen geht auch.
///
/// Bei Gleichstand entscheidet der Slug, damit die Reihenfolge nicht an der
/// Antwort des Servers hängt.
List<CityOverviewEntry> cityOverviewOf(
  Iterable<City> cities, {
  required Map<String, int>? storyCounts,
}) {
  final List<CityOverviewEntry> entries = <CityOverviewEntry>[
    for (final City city in cities)
      if (storyCounts == null)
        CityOverviewEntry(city: city, storyCount: null)
      else if ((storyCounts[city.slug] ?? 0) > 0)
        CityOverviewEntry(city: city, storyCount: storyCounts[city.slug]),
  ];
  entries.sort((CityOverviewEntry a, CityOverviewEntry b) {
    final int byCount = (b.storyCount ?? 0).compareTo(a.storyCount ?? 0);
    return byCount != 0 ? byCount : a.city.slug.compareTo(b.city.slug);
  });
  return List<CityOverviewEntry>.unmodifiable(entries);
}

/// Die Flagge zu einem Ländercode aus zwei Buchstaben, sonst `null`.
///
/// Die PWA trägt sie je Stadt fest ein (`screen-map.jsx:325`). Hier kommt sie
/// aus `country_code`: zwei „regionale Buchstaben“ ergeben die Flagge.
String? countryFlagOf(String? countryCode) {
  final String code = (countryCode ?? '').toUpperCase();
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(code)) {
    return null;
  }
  return String.fromCharCodes(
    code.codeUnits.map((int unit) => 0x1F1E6 + unit - 0x41),
  );
}
