/// Was gerade oben und unten auf der Karte steht, gemessen statt geschätzt.
///
/// Der Kreis der Tagesgeschichte (P134) und der Kartennachweis (E-754) rücken
/// danach.
library;

import 'dart:math' as math;

import 'package:fact_app/core/anchors/anchor_id.dart';
import 'package:fact_app/core/anchors/anchor_registry.dart';
import 'package:fact_app/core/anchors/anchor_scope.dart';
import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:flutter/widgets.dart';

/// Eine Messung, in Bildschirmpunkten.
final class MapNeighbours {
  MapNeighbours._(this.screen, this._rectOf);

  /// `null`, solange die Karte verdeckt ist: dort hat nichts eine Lage.
  static MapNeighbours? of(BuildContext context) {
    final AnchorRegistry? anchors = AnchorScope.maybeOf(context);
    bool isThere(AnchorId id) => anchors?.isRegistered(id) ?? false;
    Rect? rectOf(AnchorId id) => isThere(id) ? anchors!.rectOf(id) : null;
    if (isThere(DiscoveryAnchors.compass) &&
        rectOf(DiscoveryAnchors.compass) == null) {
      return null;
    }
    return MapNeighbours._(
      anchors?.frameSize ?? MediaQuery.sizeOf(context),
      rectOf,
    );
  }

  /// Der ganze Bildschirm.
  final Size screen;
  final Rect? Function(AnchorId id) _rectOf;

  /// Der Knopf rechts oben.
  late final Rect? compass = _rectOf(DiscoveryAnchors.compass);

  /// Die Standort-Anzeige oben.
  late final Rect? locationStatus = _rectOf(DiscoveryAnchors.locationStatus);

  /// Die Frage nach dem Standort, auch eine der [cards].
  late final Rect? locationQuestion = _rectOf(
    DiscoveryAnchors.locationQuestion,
  );

  /// Der Platz des Tageskreises.
  late final Rect? dailyCircle = _rectOf(DiscoveryAnchors.dailyCircle);

  /// Der sichtbare Kartennachweis.
  late final Rect? credit = _rectOf(DiscoveryAnchors.mapCredit);

  /// Die höchste Oberkante des Blatts „Entdecken“ und seiner Pille, `null`,
  /// wenn es weg ist (P173).
  late final double? sheetTop =
      <Rect>[
            ?_rectOf(DiscoveryAnchors.sheet),
            ?_rectOf(DiscoveryAnchors.sheetPill),
          ]
          .map((Rect rect) => rect.top)
          .fold<double?>(
            null,
            (double? top, double next) =>
                top == null ? next : math.min(top, next),
          );

  /// Was unten über der Tab-Leiste steht.
  late final List<Rect> cards = <Rect>[
    for (final Rect? rect in <Rect?>[
      _rectOf(DiscoveryAnchors.bottomCard),
      _rectOf(DiscoveryAnchors.gameCard),
      _rectOf(DiscoveryAnchors.tourCard),
      locationQuestion,
    ])
      if (rect != null && !rect.isEmpty) rect,
  ];

  /// Die höchste Oberkante der [cards], ohne Karte der untere Rand.
  late final double cardTop = cards.fold(
    screen.height,
    (double top, Rect card) => math.min(top, card.top),
  );

  /// Stadt und Coins.
  late final List<Rect> header = <Rect>[
    ?_rectOf(DiscoveryAnchors.city),
    ?_rectOf(DiscoveryAnchors.coins),
  ];

  /// Bis wohin links und in der Mitte etwas über der Karte liegt: Stadt, Coins,
  /// Umschalter und Standort-Anzeige.
  late final double headerBottom = <Rect>[
    ...header,
    ?_rectOf(DiscoveryAnchors.modeFactFinder),
    ?_rectOf(DiscoveryAnchors.modeTour),
    ?locationStatus,
  ].fold(0, (double bottom, Rect rect) => math.max(bottom, rect.bottom));
}

/// Misst nach jedem Bild, das ohnehin gezeichnet wird, und fordert selbst keins
/// an. So folgt [T] auch einer Karte, die nur ihre Höhe ändert.
mixin FollowsMapNeighbours<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  void _follow(Duration _) {
    if (!mounted) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback(_follow);
    if (MapNeighbours.of(context) case final MapNeighbours near) {
      onNeighbours(near);
    }
  }

  /// Nach jedem Bild, solange die Karte zu sehen ist.
  void onNeighbours(MapNeighbours near);
}
