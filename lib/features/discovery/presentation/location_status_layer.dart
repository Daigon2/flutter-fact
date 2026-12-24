/// Pille und Erklärkarte über der Karte (P36), `docs/rebuild/p36-gps.md`.
///
/// Liest die Zustände und reicht fertige Texte an die beiden Flächen in
/// `widgets/location_status_views.dart`. Entschieden wird in
/// `domain/location_status.dart`.
library;

import 'package:fact_app/core/anchors/anchor_target.dart';
import 'package:fact_app/core/async/detached_work.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/features/challenges/application/active_hunt_providers.dart';
import 'package:fact_app/features/discovery/application/location_prime_providers.dart';
import 'package:fact_app/features/discovery/domain/location_status.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/map_credit.dart';
import 'package:fact_app/features/discovery/presentation/map_stories_missing.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/location_access_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/map_mode_providers.dart';
import 'package:fact_app/features/discovery/presentation/notifiers/user_location_providers.dart';
import 'package:fact_app/features/discovery/presentation/widgets/location_status_views.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/map/domain/map_card_room.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Die GPS-Status-Pille oben.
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
    final bool hasTour = ref.watch(mapHasTourProvider);
    final bool isHunting = ref.watch(huntRunningProvider);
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
      huntActive: isHunting,
      hasTour: hasTour,
    );
    void turnOn() => reportDetached(
      access.turnOn(),
      origin: 'discovery.location_status.turn_on',
    );

    // Mit der Erklärkarte unten wartet der Hinweis, bei großer Schrift füllt
    // jede von beiden den Schirm. Der Rundgang wartet mit einer eigenen Karte.
    final bool storiesMissing =
        ref.watch(storiesMissingProvider) &&
        !hasTour &&
        !showsLocationPrimeCard(
          phase: phase,
          held: ref.watch(locationPrimeHeldProvider),
          huntActive: isHunting,
        );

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
      GpsPill.denied ||
      GpsPill.approximate ||
      GpsPill.serviceOff => GpsStatusPill(
        text: strings.text(switch (pill) {
          GpsPill.approximate => 'map.gps.approximate',
          GpsPill.serviceOff => 'map.gps.serviceOff',
          _ => 'map.gps.denied',
        }),
        palette: palette,
        alert: true,
        onTap: turnOn,
      ),
    };

    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final bool isLarge = MediaQuery.textScalerOf(context).scale(10) > 14;
    // Der Hinweis auf fehlende Geschichten braucht mehr als den Streifen.
    final bool fitsStrip = isLarge && !storiesMissing;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (pillView != null || storiesMissing)
          Positioned(
            // Wie das Chrome der Karte unter der Statusleiste, sonst läge die
            // Pille auf dem Kompass (E-113).
            //
            // Bei großer Schrift ist sie höher und breiter. Dann steht sie links
            // neben dem Kompass in dem Streifen, den die Karten unten frei
            // lassen (E-615).
            top: isLarge
                ? mapCardHeaderHeight + 12
                : safe.top + GpsStatusPill.top,
            height: fitsStrip ? mapCardFreeStrip - 16 : null,
            left: 14,
            right: isLarge ? 74 : 14,
            // Bis zum Kartennachweis hinunter.
            bottom: fitsStrip
                ? null
                : safe.bottom + MapCredit.maxHeight + 2 * MapCredit.gap,
            child: Align(
              alignment: Alignment.topCenter,
              child: AnchorTarget(
                anchorId: DiscoveryAnchors.locationStatus,
                child: fitsStrip
                    ? pillView!
                    // Bei großer Schrift höher als der Platz.
                    : SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 10,
                          children: <Widget>[
                            ?pillView,
                            if (storiesMissing)
                              MapStoriesMissing(palette: palette),
                          ],
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Die Erklärkarte unten. Über allem anderen auf der Karte: bei großer Schrift
/// reicht sie bis unter die Uhr, und Coins oder Kompass lägen sonst auf ihrem
/// Text (J173).
class LocationPrimeLayer extends ConsumerWidget {
  /// Erzeugt die Schicht.
  const LocationPrimeLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool card = showsLocationPrimeCard(
      phase: ref.watch(locationAccessProvider),
      held: ref.watch(locationPrimeHeldProvider),
      // Zwei Karten unten wären eine zu viel.
      huntActive:
          ref.watch(huntRunningProvider) || ref.watch(mapHasTourProvider),
    );
    if (!card) {
      return const SizedBox.shrink();
    }
    final AppStrings strings = ref.watch(appStringsProvider);
    final LocationStatusPalette palette = LocationStatusPalette.of(
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    final LocationAccessNotifier access = ref.read(
      locationAccessProvider.notifier,
    );
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final Size screen = MediaQuery.sizeOf(context);
    final ({double left, double right}) sides = mapCardSides(
      screenWidth: screen.width,
      screenHeight: screen.height,
      inset: 10,
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned(
          left: sides.left,
          right: sides.right,
          // Höchstens bis unter die Uhr und den Kartennachweis, dann rollt der
          // Text darin.
          top: safe.top + MapAttribution.infoSize + 2 * MapCredit.gap,
          bottom: mapCardBottom(safe.bottom),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: AnchorTarget(
              anchorId: DiscoveryAnchors.locationQuestion,
              child: LocationPrimeCard(
                title: strings.text('map.locPrime.title'),
                body: strings.text('map.locPrime.short'),
                detailsLabel: strings.text('map.locPrime.detailsLink'),
                allowLabel: strings.text('map.locPrime.allow'),
                laterLabel: strings.text('map.locPrime.later'),
                palette: palette,
                onDetails: () => reportDetached(
                  showLocationDetails(
                    context,
                    title: strings.text('map.locPrime.detailsLink'),
                    paragraphs: strings
                        .text('map.locPrime.details')
                        .split('\n\n'),
                    closeLabel: strings.text('common.close'),
                  ),
                  origin: 'discovery.location_status.details',
                ),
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
          ),
        ),
      ],
    );
  }
}
