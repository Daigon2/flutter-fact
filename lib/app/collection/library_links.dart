/// Was das Reisebuch aus anderen Features braucht (P63): Städte, Intros, den
/// Leseverlauf der Geschichte des Tages und den Flug der Karte.
///
/// Das Reisebuch kennt nur seine Bandschlüssel (`libraryCityKeyOfName`), die
/// Städte hängen an `app.cities`. Die Brücke steht hier auf App-Ebene, damit
/// `collection` weder `city` noch `daily` noch `discovery` importiert
/// (Regel 8).
library;

import 'package:fact_app/app/city/city_flows.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/collection/application/library_city_key.dart';
import 'package:fact_app/features/daily/presentation/daily_read_list.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die Stadt zu einem Bandschlüssel, oder `null`.
City? cityOfLibraryKey(Iterable<City> cities, String cityKey) => cities
    .where((City city) => libraryCityKeyOfName(city.slug) == cityKey)
    .firstOrNull;

/// Die Bandschlüssel der Städte, die ein Willkommens-Intro haben.
Set<String> libraryIntroKeys(Iterable<City> cities) => <String>{
  for (final City city in cities)
    if (cityIntroOf(city.slug) != null) libraryCityKeyOfName(city.slug),
};

/// „Schon gelesen“ für einen Band, `null` ohne bekannte Stadt.
Widget? libraryReadSlot(Iterable<City> cities, String cityKey) =>
    switch (cityOfLibraryKey(cities, cityKey)) {
      final City city => DailyReadList(cityId: city.id.value),
      null => null,
    };

/// „Auf der Karte suchen“: die Karte fliegt zur Stadt des Bands, dann geht
/// es auf den Karten-Reiter ([showMap]).
///
/// Die PWA wechselt nur den Reiter (`onNav('map')`). Wer in München steht und
/// den Band Göttingen offen hat, sähe dort keine der fehlenden Geschichten
/// (E-165). Ohne Mittelpunkt bleibt es beim Wechsel.
void findVolumeOnMap(
  WidgetRef ref,
  Iterable<City> cities,
  String cityKey, {
  required VoidCallback showMap,
}) {
  final CityPoint? center = cityOfLibraryKey(cities, cityKey)?.center;
  if (center != null) {
    ref
        .read(mapFlightRequestProvider.notifier)
        .toPlace(
          MapPosition(latitude: center.latitude, longitude: center.longitude),
        );
  }
  showMap();
}

/// Das Intro eines Bands noch einmal (`screen-wallet.jsx:566-582`). Führt
/// es zu einem Fakt, geht es auf die Karte, sonst bleibt das Buch offen.
void replayVolumeIntro(
  BuildContext context,
  WidgetRef ref,
  Iterable<City> cities,
  String cityKey, {
  required VoidCallback showMap,
}) {
  final City? city = cityOfLibraryKey(cities, cityKey);
  if (city == null) {
    return;
  }
  reportDetached(
    openCityIntro(context, ref, city).then((bool flies) {
      if (flies && context.mounted) {
        showMap();
      }
    }),
    origin: 'app.library.intro_replay',
  );
}
