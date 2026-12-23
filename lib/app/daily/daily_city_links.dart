/// Was die Geschichte des Tages aus anderen Features braucht (P64): Städte
/// mit Namen und Intro, die gesammelten Fakten und den Weg in eine Stadt.
///
/// Kompositions-Adapter nach Regel 10: `daily` kennt weder `city` noch
/// `facts` noch `discovery`.
library;

import 'package:fact_app/app/city/city_flows.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_intro.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/domain/value_objects/city_point.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:fact_app/features/daily/application/daily_extras_providers.dart';
import 'package:fact_app/features/daily/presentation/daily_city_extras.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Für `dailyCitiesProvider`: jede Stadt aus `app.cities` nach Kennung, mit
/// Bild und Verlauf der Willkommenskarte ihres Intros.
Map<String, DailyCityInfo> dailyCitiesOf(Ref ref) => <String, DailyCityInfo>{
  for (final City city in ref.watch(citiesProvider).value ?? const <City>[])
    city.id.value: dailyCityInfoOf(city),
};

/// [city], wie die Geschichte des Tages sie zeigt.
DailyCityInfo dailyCityInfoOf(City city) {
  final CityIntroCard? welcome = cityIntroOf(city.slug)?.welcome;
  return welcome == null
      ? DailyCityInfo(name: city.name, names: city.names)
      : DailyCityInfo(
          name: city.name,
          names: city.names,
          hasIntro: true,
          pictureAsset: cityPictureOf(welcome)?.assetPath,
          gradientStart: welcome.gradientStart,
          gradientEnd: welcome.gradientEnd,
        );
}

/// Der Nachweis zum Bild der Stadt [cityId] im Kopf des Vollbilds (P95),
/// `null` ohne Bild.
Widget? dailyCityCredit(WidgetRef ref, String cityId) {
  final City? city = (ref.read(citiesProvider).value ?? const <City>[])
      .where((City c) => c.id.value == cityId)
      .firstOrNull;
  final CityIntroCard? welcome = city == null
      ? null
      : cityIntroOf(city.slug)?.welcome;
  final CityPicture? picture = welcome == null ? null : cityPictureOf(welcome);
  return picture == null
      ? null
      : CityPictureCreditBadge(picture: picture, tint: CityPictureTint.none);
}

/// Für `dailyCollectedFactIdsProvider`: die Sammlung des Kontos oder Gastes.
Set<int> dailyCollectedOf(Ref ref) => <int>{
  for (final FactId id in ref.watch(collectedFactsProvider)) id.value,
};

/// Öffnet die Stadt [cityId] aus dem Vollbild: ihr Intro über der
/// Geschichte, mit „Stadt für meine Reise merken“ am Ende. Führt das Intro zu
/// einem Fakt, oder hat die Stadt kein Intro, fliegt die Karte hin und es
/// geht auf die Karte ([showMap]).
///
/// Die PWA schließt dafür erst das Blatt (`daily-story.jsx:673-678`). Hier
/// bleibt die Geschichte darunter offen, wie beim Intro aus dem Reisebuch
/// (P63): wer das Intro nur durchblättert, ist danach wieder dort.
void openDailyCity(
  BuildContext context,
  WidgetRef ref,
  String cityId, {
  required VoidCallback showMap,
}) {
  final City? city = (ref.read(citiesProvider).value ?? const <City>[])
      .where((City c) => c.id.value == cityId)
      .firstOrNull;
  if (city == null) {
    return;
  }
  if (cityIntroOf(city.slug) == null) {
    final CityPoint? center = city.center;
    if (center != null) {
      ref
          .read(mapFlightRequestProvider.notifier)
          .toPlace(
            MapPosition(latitude: center.latitude, longitude: center.longitude),
          );
    }
    showMap();
    return;
  }
  reportDetached(
    openCityIntro(
      context,
      ref,
      city,
      lastCardAction: (Color accent, Color ink) =>
          TripWishIntroButton(cityId: cityId, accent: accent, ink: ink),
    ).then((bool flies) {
      if (flies && context.mounted) {
        showMap();
      }
    }),
    origin: 'app.daily.open_city',
  );
}
