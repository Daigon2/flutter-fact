/// Pille und Erklärkarte über der Karte (P36), `docs/rebuild/p36-gps.md`.
///
/// Liest die Zustände und reicht fertige Texte an die beiden Flächen in
/// `widgets/location_status_views.dart`. Entschieden wird in
/// `domain/location_status.dart`.
library;

import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/application/location_prime_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/map_stories_missing.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die GPS-Status-Pille oben und die Erklärkarte unten.
class LocationStatusLayer extends ConsumerWidget {
  /// Erzeugt die Schicht.
  const LocationStatusLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LocationPhase phase = ref.watch(locationAccessProvider);
    final bool hasFix = ref.watch(
      userLocationProvider.select((UserLocationState s) => s.fix != null),
    );
    // Blatt und Karte des Rundgangs sagen selbst, was mit dem Standort ist.
    // Zwei Karten unten wären eine zu viel.
    final bool huntActive =
        ref.watch(huntRunningProvider) || ref.watch(mapHasTourProvider);
    final bool held = ref.watch(locationPrimeHeldProvider);
    final AppStrings strings = ref.watch(appStringsProvider);
    final LocationStatusPalette palette = LocationStatusPalette.of(
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    final LocationAccessNotifier access = ref.read(
      locationAccessProvider.notifier,
    );

    final GpsPill pill = gpsPillOf(
      phase: phase,
      hasFix: hasFix,
      huntActive: huntActive,
    );
    final bool card = showsLocationPrimeCard(
      phase: phase,
      held: held,
      huntActive: huntActive,
    );

    void openSettings() => reportDetached(
      access.openSettings(),
      origin: 'discovery.location_status.settings',
    );

    // Mit der Erklärkarte unten wartet der Hinweis, bei großer Schrift füllt
    // jede von beiden den Schirm. Der Rundgang wartet mit einer eigenen Karte.
    final bool storiesMissing =
        ref.watch(storiesMissingProvider) &&
        !card &&
        !ref.watch(mapHasTourProvider);

    final Widget? pillView = switch (pill) {
      GpsPill.none => null,
      // Ohne Geschichten ist die Suche nach dem Standort Nebensache.
      GpsPill.searching when storiesMissing => null,
      GpsPill.searching => GpsStatusPill(
        text: strings.text('map.gps.searching'),
        palette: palette,
      ),
      GpsPill.offTap => GpsStatusPill(
        text: strings.text('map.gps.offTap'),
        palette: palette,
        onTap: access.showCard,
      ),
      // Die Quelle zeigt „Standort aus“ als Anzeige ohne Tipp; der Browser
      // kann keine Einstellungen öffnen. Hier führt der Tipp dorthin, wohin
      // der Text schickt.
      GpsPill.denied || GpsPill.serviceOff => GpsStatusPill(
        text: strings.text('map.gps.denied'),
        palette: palette,
        alert: true,
        onTap: openSettings,
      ),
    };

    final EdgeInsets safe = MediaQuery.paddingOf(context);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (pillView != null || storiesMissing)
          Positioned(
            // Wie das Chrome der Karte unter der Statusleiste, sonst läge die
            // Pille auf dem Kompass (E-113).
            top: safe.top + GpsStatusPill.top,
            left: 14,
            right: 14,
            bottom: LocationPrimeCard.bottomOffsetFor(safe.bottom),
            child: Align(
              alignment: Alignment.topCenter,
              // Bei großer Schrift höher als der Platz.
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: <Widget>[
                    ?pillView,
                    if (storiesMissing) MapStoriesMissing(palette: palette),
                  ],
                ),
              ),
            ),
          ),
        if (card)
          Positioned(
            left: 10,
            right: 10,
            bottom: LocationPrimeCard.bottomOffsetFor(safe.bottom),
            child: LocationPrimeCard(
              title: strings.text('map.locPrime.title'),
              body: strings.text('map.locPrime.bodyTrue'),
              allowLabel: strings.text('map.locPrime.allow'),
              laterLabel: strings.text('map.locPrime.later'),
              palette: palette,
              onAllow: () => reportDetached(
                access.allow(),
                origin: 'discovery.location_status.allow',
              ),
              onLater: () => reportDetached(
                access.later(),
                origin: 'discovery.location_status.later',
              ),
            ),
          ),
      ],
    );
  }
}
