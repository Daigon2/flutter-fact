import 'package:fact_app/features/city/domain/entities/city.dart';

/// Wie viele Städte die Auswahl höchstens zeigt, `.slice(0, 5)`
/// (`screen-auth.jsx:717`). Den Rest findet die Suche.
const int homeCityChoicesLimit = 5;

/// Die Städte, die der Picker der Registrierung zu [query] zeigt (P12b).
///
/// Gesucht wird wie in der PWA (`screen-auth.jsx:713-717`): ohne Leerzeichen
/// am Rand, ohne Groß und Klein, irgendwo im Namen. Anders als dort zählt
/// jeder Name der Stadt, „Munich“ findet also auch in der deutschen App
/// München.
///
/// [selected] steht immer dabei, auch wenn sie nicht zur Suche passt. Sonst
/// ginge beim Abschicken eine Stadt mit, die gerade niemand sieht.
List<City> homeCityChoices(
  List<City> cities, {
  required String query,
  City? selected,
}) {
  final String needle = query.trim().toLowerCase();
  final List<City> matches = <City>[
    for (final City city in cities)
      if (<String>[
        city.name,
        ...city.names.values,
      ].any((String name) => name.toLowerCase().contains(needle)))
        city,
  ].take(homeCityChoicesLimit).toList();
  return <City>[
    if (selected != null && !matches.contains(selected)) selected,
    ...matches,
  ];
}
