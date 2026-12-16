import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/kernel/city_id.dart';

/// Eine Stadt, in der es FACT gibt, eine Zeile aus `public.cities`.
final class City {
  /// Erzeugt eine Stadt.
  const City({
    required this.id,
    required this.slug,
    required this.name,
    this.names = const <String, String>{},
    this.countryCode,
    this.center,
  });

  /// Die Kennung, dieselbe wie an jedem Fakt dieser Stadt.
  final CityId id;

  /// Der feste Schlüssel, `muenchen`. Für kuratierte Inhalte im Bundle, die
  /// keine Kennung kennen.
  final String slug;

  /// Der Grundname: deutsch, oder was die View stattdessen liefert. Nie leer.
  final String name;

  /// Name je Sprachkürzel. Für Anzeigen [nameIn] nehmen.
  final Map<String, String> names;

  /// Land nach ISO 3166-1, `DE`. Für die Flagge im Städte-Blatt (P42).
  final String? countryCode;

  /// Der Mittelpunkt. `null`, solange keiner gepflegt ist; die Stadt steht
  /// dann in der Liste, kann aber nie die aktuelle sein.
  final CityPoint? center;

  /// Der Name in [languageCode], sonst der Grundname.
  ///
  /// Nimmt ein Kürzel und kein `AppLanguage`, wie `Fact.contentFor`: die
  /// Domäne darf `lib/app/` nicht kennen.
  String nameIn(String languageCode) => names[languageCode] ?? name;

  @override
  bool operator ==(Object other) =>
      other is City &&
      other.id == id &&
      other.slug == slug &&
      other.name == name &&
      other.countryCode == countryCode &&
      other.center == center &&
      other.names.length == names.length &&
      names.entries.every(
        (MapEntry<String, String> entry) =>
            other.names[entry.key] == entry.value,
      );

  @override
  int get hashCode => Object.hash(id, slug, name, countryCode, center);

  @override
  String toString() => 'City($slug)';
}
