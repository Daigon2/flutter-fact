/// In welcher Stadt eine Schnitzeljagd entsteht, und wie ihre Stadt heißt.
///
/// Die Städte selbst gehören `features/city`. Hier steht nur, welche davon die
/// Jagd meint, und das ist eine Regel der Jagd: „GPS-Stadt, sonst Stadt der
/// Kartenmitte" (`screen-challenge.jsx:2568-2569`). Die Karte sieht es
/// umgekehrt.
library;

import 'package:fact_app/features/challenges/application/hunt_plan.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Stadt für die nächste Jagd, `null`, wenn man in keiner ist.
final Provider<City?> huntCityProvider = Provider<City?>(
  (ref) => ref.watch(positionCityProvider) ?? ref.watch(currentCityProvider),
);

/// Die Fakten aus [facts], die in [city] liegen (`hunt-generator.jsx:174`).
///
/// [generateHuntRoute] verlangt die Liste bereits eingegrenzt. Ein Fakt ohne
/// Stadt fällt heraus: die Quelle rät dann die nächste Pilotstadt, und eine
/// erratene Stadt im Kandidatenpool ist schlechter als ein Fakt weniger.
List<Fact> factsInCity(List<Fact> facts, City city) => facts
    .where((Fact fact) => fact.city?.isIn(city.id, slug: city.slug) ?? false)
    .toList();

/// Der Name der Stadt, in der [plan] läuft, oder `null`.
///
/// Aus der ersten Station und nicht aus [huntCityProvider]: die Jagd bleibt in
/// ihrer Stadt, auch wenn der Nutzer die Karte woandershin schiebt
/// (`hunt.city`, `screen-challenge.jsx:975`). Übersetzt wird über [cities];
/// fehlt die Stadt dort, gilt der Name am Fakt.
String? huntCityName(HuntPlan plan, List<City> cities, String languageCode) {
  final FactCity? factCity = plan.stops.isEmpty
      ? null
      : plan.stops.first.fact.city;
  if (factCity == null) {
    return null;
  }
  for (final City city in cities) {
    if (factCity.isIn(city.id, slug: city.slug)) {
      return city.nameIn(languageCode);
    }
  }
  return factCity.displayName;
}
