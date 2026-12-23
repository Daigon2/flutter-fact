/// Schließt die Seiten vor der Runde an Konto, Fakten und Ortung an.
///
/// R7 hängt [roundSetupConnections] in `bootstrap.dart` ein und gibt
/// [askForRoundLocation] als `onAllowLocation` weiter.
library;

import 'package:fact_app/app/rally/round_route_planner.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/facts/application/fact_providers.dart';
import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/identity/presentation/notifiers/auth_providers.dart';
import 'package:fact_app/features/rally/application/round_setup_providers.dart';
import 'package:fact_app/features/rally/domain/round_route.dart';
import 'package:fact_app/features/rally/domain/value_objects/round_ids.dart';
import 'package:fact_app/services/location/device_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Alles, was `round_setup_providers.dart` offen lässt.
final List<Override> roundSetupConnections = <Override>[
  roundAccountProvider.overrideWith(
    (ref) => ref.watch(authSessionProvider).userId,
  ),
  roundPositionProvider.overrideWith(_positionOf),
  roundRoutePlannerProvider.overrideWith(_plannerOf),
];

RoundPosition _positionOf(Ref ref) {
  switch (ref.watch(locationAccessProvider)) {
    case LocationPhase.checking || LocationPhase.requesting:
      return const PositionSearching();
    case LocationPhase.primeCard || LocationPhase.later:
      return const PositionMissing(canAsk: true);
    // Der letzte Fund kann noch dastehen. Er gilt nicht mehr: Die Freigabe
    // ist weg, und wo die Gruppe jetzt steht, weiß niemand.
    case LocationPhase.denied || LocationPhase.serviceOff:
      return const PositionMissing(canAsk: false);
    case LocationPhase.active:
      final DevicePosition? fix = ref.watch(
        userLocationProvider.select((UserLocationState state) => state.fix),
      );
      return fix == null
          ? const PositionSearching()
          : PositionKnown(
              RoundPoint(fix.latitude, fix.longitude),
              accuracyMeters: fix.accuracyInMeters,
            );
  }
}

AsyncValue<RoundRoutePlanner> _plannerOf(Ref ref) {
  final String language = ref.watch(appLanguageProvider).code;
  return ref
      .watch(allFactsProvider)
      .whenData(
        (List<Fact> facts) => roundRoutePlanner(
          facts: facts,
          appLanguages: <String>[
            for (final AppLanguage each in AppLanguage.values) each.code,
          ],
          languageCode: language,
        ),
      );
}

/// „Standort erlauben“ auf der Seite der Runde: dieselbe Frage wie auf der
/// Karte, auch wenn dort schon „Später“ gewählt war.
void askForRoundLocation(WidgetRef ref) {
  final LocationAccessNotifier access = ref.read(
    locationAccessProvider.notifier,
  )..showCard();
  reportDetached(access.allow(), origin: 'rally.setup.allow_location');
}
