/// Der Weg zur nächsten Station, `RallyPlayWay` im Prototyp
/// (`rally-play.jsx:1432-1517`).
library;

import 'dart:math' as math;

import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/core/localization/distance_text.dart';
import 'package:fact_app/core/localization/localization_providers.dart';
import 'package:fact_app/core/theme/colors.dart';
import 'package:fact_app/core/theme/typography.dart';
import 'package:fact_app/features/rally/domain/arrival_rule.dart';
import 'package:fact_app/features/rally/domain/entities/round_snapshot.dart';
import 'package:fact_app/features/rally/domain/round_rules.dart';
import 'package:fact_app/features/rally/presentation/widgets/play_parts.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Ob die App den Standort hat.
enum PlayerLocationAccess {
  /// Ja, oder die Antwort steht noch aus.
  on,

  /// Noch nicht gefragt.
  askable,

  /// Abgelehnt oder am Gerät ausgeschaltet.
  off,
}

/// Wo das Handy ist, soweit bekannt.
final class PlayerLocation {
  /// Erzeugt den Wert.
  const PlayerLocation({
    this.position,
    this.accuracyMeters = 0,
    this.access = PlayerLocationAccess.on,
  });

  /// Die letzte Ortung.
  final MapPosition? position;

  /// Wie ungenau sie ist.
  final double accuracyMeters;

  /// Ob die App ihn haben darf.
  final PlayerLocationAccess access;

  /// Fehlt der Standort? Dann zählt auch [position] nicht mehr.
  bool get isOff => access != PlayerLocationAccess.on;
}

/// Ort, Entfernung, Karte und der Ausweg.
class WayCard extends ConsumerWidget {
  /// Erzeugt die Karte.
  const WayCard({
    required this.round,
    required this.station,
    required this.location,
    required this.map,
    required this.onTurnLocationOn,
    required this.onOpenMaps,
    required this.onCannotReach,
    super.key,
  });

  /// Die Runde.
  final RoundSnapshot round;

  /// Wohin es geht.
  final RoundStation station;

  /// Wo das Handy ist.
  final PlayerLocation location;

  /// Die kleine Karte.
  final Widget map;

  /// Führt zur Freigabe des Standorts.
  final VoidCallback onTurnLocationOn;

  /// Öffnet die Karten-App.
  final VoidCallback onOpenMaps;

  /// Öffnet den Ausweg.
  final VoidCallback onCannotReach;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppStrings strings = ref.watch(appStringsProvider);
    final FactColors colors = context.factColors;
    final MapPosition? here = location.isOff ? null : location.position;
    final MapPosition there = positionOf(station.point);
    final double? distance = here?.distanceInMetersTo(there);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: <Widget>[
        PlayCard(
          accent: colors.red,
          children: <Widget>[
            PlayKicker(
              strings.text(
                'rally.play.way.kicker',
                params: <String, String>{
                  'n': '${placeInRoute(round, station)}',
                  'total': '${round.stationCount}',
                },
              ),
            ),
            const SizedBox(height: 6),
            PlayTitle(station.place),
            const SizedBox(height: 12),
            if (distance == null)
              PlayText(
                strings.text(switch (location.access) {
                  PlayerLocationAccess.on => 'rally.play.way.noPos',
                  PlayerLocationAccess.askable => 'rally.way.locationAsk',
                  PlayerLocationAccess.off => 'rally.way.locationOff',
                }),
                isStrong: true,
              )
            else
              Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (distance > RoundRules.arrivalRadiusMeters)
                    _Arrow(here!.bearingInDegreesTo(there), strings),
                  Text(
                    distanceText(distance, strings.language),
                    style: FactTypography.mono.copyWith(
                      fontSize: 34,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: colors.ink,
                    ),
                  ),
                  PlayText(
                    strings.text(
                      hasArrived(
                            distanceMeters: distance,
                            accuracyMeters: location.accuracyMeters,
                          )
                          ? 'rally.play.way.near'
                          : 'rally.play.way.toGo',
                    ),
                    isStrong: true,
                  ),
                ],
              ),
            if (location.isOff)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: PlayLink(
                  strings.text(
                    location.access == PlayerLocationAccess.askable
                        ? 'map.locPrime.allow'
                        : 'rally.way.openSettings',
                  ),
                  onPressed: onTurnLocationOn,
                ),
              )
            else ...<Widget>[
              const SizedBox(height: 10),
              PlayText(
                strings.text(
                  station.question == null
                      ? 'rally.way.hintNoQuestion'
                      : 'rally.play.way.hint',
                  params: <String, String>{
                    'r': '${RoundRules.arrivalRadiusMeters.round()}',
                  },
                ),
              ),
            ],
          ],
        ),
        ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          child: map,
        ),
        PlayOutlineButton(
          strings.text('rally.play.way.maps'),
          key: RoundPageKeys.maps,
          onPressed: onOpenMaps,
        ),
        PlayOutlineButton(
          strings.text('rally.way.cannotReach'),
          key: RoundPageKeys.cannotReach,
          onPressed: onCannotReach,
        ),
      ],
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow(this.bearing, this.strings);

  final double bearing;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => Semantics(
    label: strings.text(
      'puzzle.compass.${compassCodes[(bearing / 45).round() % 8]}',
    ),
    child: ExcludeSemantics(
      child: Transform.rotate(
        angle: bearing * math.pi / 180,
        child: Icon(
          Icons.navigation_rounded,
          size: MediaQuery.textScalerOf(context).scale(28),
          color: context.factColors.red,
        ),
      ),
    ),
  );
}

/// Was hinter „Wir kommen nicht hin“ steckt.
enum CannotReachChoice {
  /// Wir stehen davor.
  arrived,

  /// Weiter ohne diese Station.
  skip,
}

/// Fragt, ob das Team doch da ist oder auslassen will.
Future<CannotReachChoice?> showCannotReachSheet(
  BuildContext context,
  AppStrings strings, {
  required bool hasQuestion,
}) => showModalBottomSheet<CannotReachChoice>(
  context: context,
  // Sonst liest ein Vorleser auf Deutsch „Gitter“ (P121, E-621).
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.factColors.surface,
  builder: (BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: <Widget>[
          PlayTitle(strings.text('rally.way.cannotReach'), size: 20),
          PlayText(
            strings.text(
              hasQuestion
                  ? 'rally.way.cannotBody'
                  : 'rally.way.cannotBodyNoQuestion',
            ),
          ),
          PlayMainButton(
            strings.text('rally.play.way.arrived'),
            key: RoundPageKeys.arrived,
            onPressed: () => context.pop(CannotReachChoice.arrived),
          ),
          PlayText(strings.text('rally.way.reportedNote')),
          PlayOutlineButton(
            strings.text('rally.way.skip'),
            key: RoundPageKeys.skip,
            onPressed: () => context.pop(CannotReachChoice.skip),
          ),
        ],
      ),
    ),
  ),
);
