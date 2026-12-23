/// Die Stadt am Ort einer eigenen Geschichte, aus `city` für `creator`
/// (P66).
///
/// Die Quelle hängt an die Einreichung keine Stadt, nur eine Adresse von
/// Nominatim (`screen-creator.jsx:104-117`). Die Freigabe auf dem Server
/// braucht aber `city_id` (`approve_new_fact_submission`). Hier gilt dieselbe
/// Regel wie überall: die nächste Stadt mit Mittelpunkt, höchstens 30 km
/// entfernt (`cityAt`). Außerhalb davon bleibt die Stadt leer, ohne Rückfall
/// auf München (`screen-creator.jsx:4`). Das sperrt nichts: eingereicht wird
/// auch ohne Stadt (Janek, 22.12.2026; D36).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/city_at.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/creator/application/creator_providers.dart';
import 'package:fact_app/features/discovery/presentation/pages/map_page.dart';
import 'package:fact_app/map/domain/map_camera.dart';
import 'package:fact_app/map/domain/map_position.dart';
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

/// Für `creatorCitiesKnownProvider`: ob die Städteliste geladen ist.
bool creatorCitiesKnownOf(Ref ref) => ref.watch(citiesProvider).hasValue;

/// So lange wartet das Abschicken auf die Städteliste, wie die Adapter auf eine
/// Antwort.
const Duration creatorCitiesPatience = Duration(seconds: 15);

/// Für `creatorCitiesLoadProvider`. Nach einem Fehler fragt sie sofort noch
/// einmal, statt auf die nächste stille Wiederholung zu warten.
Future<bool> Function() creatorCitiesLoadOf(Ref ref) => () async {
  final AsyncValue<List<City>> now = ref.read(citiesProvider);
  if (now.hasValue) {
    return true;
  }
  if (now.hasError) {
    ref.invalidate(citiesProvider);
  }
  // Der Zustand und nicht `.future`: das bliebe über alle stillen
  // Wiederholungen offen, und ohne Netz drehte sich der Knopf die ganze Frist.
  // Das Lesen stößt den neuen Versuch an, gehört wird also erst sein Ausgang.
  ref.read(citiesProvider);
  final Completer<bool> outcome = Completer<bool>();
  final ProviderSubscription<AsyncValue<List<City>>> cities = ref.listen(
    citiesProvider,
    (_, AsyncValue<List<City>> next) {
      if (!outcome.isCompleted && (next.hasValue || next.hasError)) {
        outcome.complete(next.hasValue);
      }
    },
  );
  try {
    return await outcome.future.timeout(
      creatorCitiesPatience,
      onTimeout: () => false,
    );
  } finally {
    cities.close();
  }
};

/// Für `creatorMapStartProvider` (P99): wo die Karte zum Wählen beginnt, wenn
/// der Creator den eigenen Standort nicht hat.
///
/// Zuerst die letzte Ortung der Karte, dann die Stadt, die die Karte zeigt,
/// sonst alle FACT-Städte auf einen Blick. Steht die Karte noch auf ihrem
/// Platzhalter, zählt der nicht: sonst begänne jemand in Hamburg ohne Standort
/// in München, nur weil FACT dort startet.
MapCameraView creatorMapStartOf(Ref ref) {
  final CityPoint? last = ref.watch(cityPositionProvider);
  if (last != null) {
    return _view(last, zoom: 17);
  }
  final MapPosition placeholder = MapPage.placeholderCamera.center;
  final CityPoint? shown = ref.watch(cityMapCenterProvider);
  final bool moved =
      shown != null &&
      shown.distanceInMetersTo(
            CityPoint(
              latitude: placeholder.latitude,
              longitude: placeholder.longitude,
            ),
          ) >
          50;
  final CityPoint? city = moved ? ref.watch(currentCityProvider)?.center : null;
  if (city != null) {
    return _view(city, zoom: 13);
  }
  final List<CityPoint> centers = <CityPoint>[
    for (final City city in ref.watch(citiesProvider).value ?? const <City>[])
      ?city.center,
  ];
  if (centers.isEmpty) {
    return creatorWorldView;
  }
  double middle(double Function(CityPoint) of) =>
      (centers.map(of).reduce(math.min) + centers.map(of).reduce(math.max)) / 2;
  return _view(
    CityPoint(
      latitude: middle((CityPoint c) => c.latitude),
      longitude: middle((CityPoint c) => c.longitude),
    ),
    zoom: 4,
  );
}

MapCameraView _view(CityPoint center, {required double zoom}) => MapCameraView(
  center: MapPosition(latitude: center.latitude, longitude: center.longitude),
  zoom: zoom,
  bearing: 0,
  pitch: 0,
);
