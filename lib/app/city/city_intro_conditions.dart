/// Was über die Einladung zum Stadt-Intro entscheidet (P43).
///
/// In der App-Komposition, weil Tutorial (`app/onboarding`), Standortkarte
/// (`discovery`) und Stadt (`city`) zusammenkommen. Die Regel selbst steht in
/// `city/domain/city_intro_rule.dart`, den Zeitpunkt führt `CityIntroHost`.
library;

import 'package:fact_app/app/discover/discover_sheet_situation.dart';
import 'package:fact_app/app/onboarding/onboarding_providers.dart';
import 'package:fact_app/features/city/application/city_intro_providers.dart';
import 'package:fact_app/features/city/application/current_city_providers.dart';
import 'package:fact_app/features/city/domain/entities/city.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_settle_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Alle Bedingungen außer „die Karte liegt oben“: die kennt nur ein Widget.
typedef CityIntroConditions = ({
  /// Die Stadt, in der jemand **steht**, nicht die der Kartenmitte.
  City? city,
  bool hasIntro,
  bool seen,
  bool newcomer,
  bool tutorialPending,
  bool mapSettled,
  bool locationCardShown,
});

/// Der jetzige Stand.
final Provider<CityIntroConditions> cityIntroConditionsProvider =
    Provider<CityIntroConditions>((ref) {
      final City? city = ref.watch(positionCityProvider);
      // Wer einen Rundgang plant oder geht, wird danach begrüßt (N10).
      final bool hasTour = ref.watch(mapHasTourProvider);
      return (
        city: city,
        hasIntro: city != null && cityIntroOf(city.slug) != null,
        seen: ref.watch(cityIntroSeenProvider).contains(city?.slug),
        newcomer:
            ref.watch(tutorialNewcomerProvider) &&
            !ref.watch(accountHasProgressProvider),
        tutorialPending: ref.watch(tutorialPendingProvider),
        // P173: über dem vollen Blatt wartet sie ebenso.
        mapSettled:
            !hasTour &&
            !ref.watch(discoverSheetBlocksCityInviteProvider) &&
            ref.watch(mapSettledProvider),
        locationCardShown:
            ref.watch(locationAccessProvider) == LocationPhase.primeCard,
      );
    });
