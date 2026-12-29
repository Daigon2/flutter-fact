/// „Entdecken“, zusammengesetzt (E20): Bilder aus `city`, die Routen hinter
/// den Zielen und was die übrigen Schalter auf der Seite erlauben.
library;

import 'dart:async';

import 'package:fact_app/app/city/city_flows.dart';
import 'package:fact_app/app/daily/map_daily_composition.dart';
import 'package:fact_app/app/new_features/new_features.dart';
import 'package:fact_app/app/routing/app_routes.dart';
import 'package:fact_app/core/async/load_recovery.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/city/application/city_overview_providers.dart';
import 'package:fact_app/features/city/application/city_pictures.dart';
import 'package:fact_app/features/city/application/city_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/city_overview.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/city/domain/entities/city_picture.dart';
import 'package:fact_app/features/city/presentation/widgets/city_picture_credit.dart';
import 'package:fact_app/features/daily/application/daily_providers.dart';
import 'package:fact_app/features/discover_home/domain/discover_content.dart';
import 'package:fact_app/features/discover_home/domain/live_content.dart';
import 'package:fact_app/features/discover_home/presentation/widgets/discover_stage.dart';
import 'package:fact_app/features/discovery/domain/map_daily.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_flight_requests.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/sealed_fact_providers.dart';
import 'package:fact_app/features/facts/application/collected_facts_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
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
      unawaited(DiscoverStoryRoute(factId: factId).push<void>(context));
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
      unawaited(const DailyRoute(fromDiscover: true).push<void>(context));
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

/// Was „Entdecken“ schon echt zeigen kann (P171): nur, was die Karte ohnehin
/// lädt. Was davon statt des Beispiels erscheint, entscheidet `live_content`.
DiscoverLive discoverLiveOf(Ref ref, String languageCode) {
  // Ohne den Schalter wird nichts gelesen.
  if (!ref.watch(newFeaturesProvider).isOn(NewFeature.discover)) {
    return const DiscoverLive();
  }
  final AsyncValue<List<City>> catalog = ref.watch(citiesProvider);
  final AsyncValue<List<Fact>> facts = ref.watch(allFactsProvider);
  // Während eines neuen Versuchs bleibt der Fehler stehen, sonst blinkte es.
  final DiscoverMissing? missing = _failed(catalog)
      ? DiscoverMissing.cities
      : _failed(facts)
      ? DiscoverMissing.stories
      : null;
  final City? current = ref.watch(currentCityProvider);
  return DiscoverLive(
    missing: missing,
    isRetrying: switch (missing) {
      DiscoverMissing.cities => catalog.isLoading,
      DiscoverMissing.stories => facts.isLoading,
      null => false,
    },
    citySlug: current?.slug,
    hasAnyStories: facts.value?.isNotEmpty ?? false,
    // Dieselbe Regel wie im Stadtblatt: nur Städte mit Geschichten.
    cities: <DiscoverItem>[
      for (final CityOverviewEntry(:City city)
          in ref.watch(cityOverviewProvider).value ??
              const <CityOverviewEntry>[])
        DiscoverItem(
          id: city.slug,
          title: city.nameIn(languageCode),
          pictureId: _cityPictureIdOf(city),
          target: CityTarget(city.slug),
        ),
    ],
    stories: current == null
        ? const <DiscoverItem>[]
        : _storiesOf(ref, current, languageCode),
    withheld: current == null
        ? const <int>{}
        : <int>{
            for (final FactId id in ref.watch(collectedFactsProvider)) id.value,
            ...ref.watch(sealedFactsProvider).keys,
          },
    daily: _dailyOf(ref),
    isDailyMissing: _failed(
      ref.watch(
        dailyFeedProvider((
          account: ref.watch(dailyAccountProvider),
          languageCode: languageCode,
        )),
      ),
    ),
  );
}

bool _failed(AsyncValue<Object?> source) => source.hasError && !source.hasValue;

/// „Nochmal versuchen“ auf „Entdecken“, wie auf der leeren Karte.
void retryDiscoverLive(WidgetRef ref) {
  if (_failed(ref.read(citiesProvider))) {
    ref.invalidate(citiesProvider);
  }
  final DailyKey today = (
    account: ref.read(dailyAccountProvider),
    languageCode: ref.read(appLanguageProvider).code,
  );
  if (_failed(ref.read(dailyFeedProvider(today)))) {
    ref.invalidate(dailyFeedProvider(today));
  }
  ref
      .read(loadRecoveryProvider)
      .retryNow(
        also: _failed(ref.read(allFactsProvider)) ? allFactsProvider : null,
      );
}

String? _cityPictureIdOf(City city) {
  final String id = '${city.slug}_1';
  return cityPicturesById.containsKey(id) ? id : null;
}

List<DiscoverItem> _storiesOf(
  Ref ref,
  City city,
  String languageCode,
) => <DiscoverItem>[
  for (final Fact fact in ref.watch(allFactsProvider).value ?? const <Fact>[])
    if (fact.isApproved &&
        !fact.isArchived &&
        (fact.city?.isIn(city.id, slug: city.slug) ?? false))
      if (fact
              .contentFor(
                languageCode,
                fallbackLanguageCode: AppLanguage.fallback.code,
              )
              .title
          case final String title when title.isNotEmpty)
        DiscoverItem(
          id: 'story-${fact.id.value}',
          title: title,
          pictureUrl: fact.media?.previewUrl,
          target: StoryTarget(fact.id.value),
        ),
];

/// Titel und Bild wie auf der Karte: vor der Antwort der Teaser, und ein Bild
/// nur, wenn die Stadt nicht das Rätsel ist. Gelesen wird derselbe Feed wie
/// dort, wer zuerst da ist, lädt ihn.
DiscoverDaily? _dailyOf(Ref ref) {
  final MapDailyInvite? invite = mapDailyInviteOf(ref);
  return invite == null
      ? null
      : (
          title: invite.headline,
          pictureId: cityPicturesById.values
              .where((CityPicture p) => p.assetPath == invite.pictureAsset)
              .firstOrNull
              ?.id,
        );
}

/// Anlässe, die ohne ihren Schalter nicht erscheinen: die Rallye-Einladung und
/// „Damals und heute“ führten sonst ins Leere.
Set<NewsKind> blockedDiscoverNews(Set<NewFeature> on) => <NewsKind>{
  if (!on.isOn(NewFeature.rally)) NewsKind.rallyInvite,
  if (!on.isOn(NewFeature.thenAndNow)) NewsKind.thenAndNow,
};
