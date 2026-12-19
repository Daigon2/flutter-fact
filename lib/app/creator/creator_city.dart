/// Die Stadt am Ort einer eigenen Geschichte, aus `city` für `creator`
/// (P66).
///
/// Die Quelle hängt an die Einreichung keine Stadt, nur eine Adresse von
/// Nominatim (`screen-creator.jsx:104-117`). Die Freigabe auf dem Server
/// braucht aber `city_id` (`approve_new_fact_submission`). Hier gilt dieselbe
/// Regel wie überall: die nächste Stadt mit Mittelpunkt, höchstens 30 km
/// entfernt (`cityAt`). Außerhalb davon bleibt die Stadt leer, ohne Rückfall
/// auf München (`screen-creator.jsx:4`).
library;

import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/city_at.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Für `creatorCityAtProvider`.
CreatorPlace? Function(double latitude, double longitude) creatorCityAtOf(
  Ref ref,
) {
  final List<City> cities = ref.watch(citiesProvider).value ?? const <City>[];
  final String language = ref.watch(appLanguageProvider).code;
  return (double latitude, double longitude) {
    final City? city = cityAt(
      CityPoint(latitude: latitude, longitude: longitude),
      cities,
    );
    return city == null
        ? null
        : (cityId: city.id.value, name: city.nameIn(language));
  };
}
