/// „Entdecken“, zusammengesetzt (E20): Bilder aus `city`, die Routen hinter
/// den Zielen und was die übrigen Schalter auf der Seite erlauben.
library;

import 'dart:async';

import 'package:fact_app/app/city/city_flows.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Übersetzt das Ziel einer Karte in eine typisierte Route.
void openDiscoverTarget(
  BuildContext context,
  WidgetRef ref,
  DiscoverTarget target,
) {
  switch (target) {
    case TourTarget(:final String id):
      unawaited(DiscoverTourRoute(id: id).push<void>(context));
    case ThemeTarget(:final String id):
      unawaited(DiscoverTopicRoute(id: id).push<void>(context));
    case DistrictTarget(:final String id):
      unawaited(DiscoverDistrictRoute(id: id).push<void>(context));
    case StoryTarget(:final int factId):
      openDiscoverStory(context, factId);
    case CityTarget(:final String slug):
      final City? city = (ref.read(citiesProvider).value ?? const <City>[])
          .where((City city) => city.slug == slug)
          .firstOrNull;
      // Derselbe Weg wie nach der Wahl in der Stadtübersicht. Ohne Stadt im
      // Katalog oder ohne Mittelpunkt öffnet sich diese.
      if (city != null &&
          flyToCity(ref.read(mapFlightRequestProvider.notifier), city)) {
        const MapRoute().go(context);
      } else {
        unawaited(openCitiesFromDiscover(context, ref));
      }
    case DailyTarget():
      unawaited(const DailyRoute().push<void>(context));
    case PlayTarget():
      const ChallengesRoute().go(context);
    case BookTarget():
      const CollectionRoute().go(context);
  }
}

/// Die Stadtübersicht. Ihre Wahl bewegt die Karte, also dorthin (J402).
Future<void> openCitiesFromDiscover(BuildContext context, WidgetRef ref) async {
  if (await openCityOverview(context, ref) && context.mounted) {
    const MapRoute().go(context);
  }
}

/// Das mitgelieferte Stadtbild [pictureId] samt Nachweis, `null` ohne.
DiscoverPicture? discoverPictureOf(String pictureId) {
  final CityPicture? picture = cityPicturesById[pictureId];
  return picture == null
      ? null
      : (
          asset: picture.assetPath,
          credit: CityPictureCreditBadge(
            picture: picture,
            tint: CityPictureTint.none,
          ),
        );
}

/// Anlässe, die ohne ihren Schalter nicht erscheinen: die Rallye-Einladung und
/// „Damals und heute“ führten sonst ins Leere.
Set<NewsKind> blockedDiscoverNews(Set<NewFeature> on) => <NewsKind>{
  if (!on.isOn(NewFeature.rally)) NewsKind.rallyInvite,
  if (!on.isOn(NewFeature.thenAndNow)) NewsKind.thenAndNow,
};
