/// Der Platz des Kartennachweises auf der Hauptkarte (P83, E-754).
///
/// Ohne Karte unten steht er links knapp über der Tab-Leiste. Liegt dort eine,
/// rückt er über sie. Über dem Blatt „Entdecken“ und seiner Pille steht er
/// immer (P173). Neben einer schmalen Pille bleibt er unten, wenn auch
/// sein längster Text daneben passt: so springt er nicht, wenn der Text nach
/// fünf Sekunden zum „i“ wird.
library;

import 'dart:math' as math;

import 'package:fact_app/features/discovery/presentation/discovery_anchors.dart';
import 'package:fact_app/features/discovery/presentation/map_daily_circle.dart';
import 'package:fact_app/features/discovery/presentation/map_neighbours.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_attribution.dart';
import 'package:fact_app/features/discovery/presentation/widgets/map_top_chrome.dart';
import 'package:flutter/material.dart';

/// [bottom] zählt ab der Oberkante der Tab-Leiste, [right] ab dem rechten Rand.
typedef _Place = ({double bottom, double right, double maxHeight});

/// Siehe Bibliothek.
class MapCredit extends StatefulWidget {
  /// Erzeugt ihn.
  const MapCredit({super.key});

  /// Abstand über der Tab-Leiste und über einer Karte.
  static const double gap = 4;

  /// Abstand zu dem, was rechts neben ihm steht.
  static const double sideGap = 8;

  /// So hoch darf er über der Tab-Leiste werden. Daneben steht höchstens die
  /// Pille, und der Tageskreis beginnt erst darüber.
  static const double maxHeight = 60;

  /// So hoch darf er über einer Karte werden, wo auch anderes Platz braucht.
  static const double maxHeightAboveCard = 48;

  @override
  State<MapCredit> createState() => _MapCreditState();
}

class _MapCreditState extends State<MapCredit>
    with FollowsMapNeighbours<MapCredit> {
  static const _Place _aboveBar = (
    bottom: MapCredit.gap,
    right: MapAttribution.sideInset,
    maxHeight: MapCredit.maxHeight,
  );

  _Place? _place;

  /// Beim ersten Mal steht er gleich richtig, danach rückt er sichtbar.
  bool _isMoving = false;

  /// Für welche Breite und Schrift zuletzt gerechnet wurde, und was herauskam.
  ({double width, TextScaler scaler, bool fits})? _beside;

  @override
  void onNeighbours(MapNeighbours near) {
    final _Place place = _placeAmong(near);
    if (place != _place) {
      setState(() {
        // Dem Blatt folgt er ohne eigene Fahrt, sonst läge er beim Ziehen
        // darunter.
        _isMoving = _place != null && near.sheetTop == null;
        _place = place;
      });
    }
  }

  _Place _placeAmong(MapNeighbours near) {
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    // Ganz oben deckt das Blatt die Karte, dann braucht sie keinen Nachweis.
    final double? sheet = switch (near.sheetTop) {
      final double top
          when top - padding.top >
              MapAttribution.infoSize + 2 * MapCredit.gap =>
        top,
      _ => null,
    };
    if (near.cards.isEmpty && sheet == null) {
      return _aboveBar;
    }
    final double width = near.screen.width;
    final double cardLeft = near.cards.fold(
      width,
      (double left, Rect card) => math.min(left, card.left),
    );
    if (sheet == null &&
        _fitsIn(cardLeft - MapCredit.sideGap - MapAttribution.sideInset)) {
      return (
        bottom: MapCredit.gap,
        // Beim Drehen ist die Breite schon neu und die Lage der Pille noch alt
        // (P143). Dann käme hier etwas Negatives heraus.
        right: math.max(
          MapAttribution.sideInset,
          width - cardLeft + MapCredit.sideGap,
        ),
        maxHeight: MapCredit.maxHeight,
      );
    }

    double foot = math.min(near.cardTop, sheet ?? near.cardTop) - MapCredit.gap;
    double right = MapAttribution.sideInset;
    void keepLeftOf(Rect? rect, {double outline = 0}) {
      if (rect != null) {
        right = math.max(
          right,
          width - rect.left + outline + MapCredit.sideGap,
        );
      }
    }

    keepLeftOf(near.dailyCircle, outline: MapDailyCircle.outline);
    if (near.compass case final Rect compass
        when compass.bottom > foot - MapCredit.maxHeightAboveCard) {
      keepLeftOf(compass);
    }
    double room = foot - math.max(padding.top, near.headerBottom);
    if (room < MapAttribution.infoSize) {
      // Kleiner Bildschirm oder große Schrift: Die Karte reicht bis an den Kopf
      // heran. Frei ist dann nur der Streifen zwischen Uhr und Stadt.
      foot = <double>[
        foot,
        // Die Tippfläche der Coins steht etwas über ihre Pille hinaus.
        padding.top + MapTopChrome.cityTop - MapCredit.sideGap,
        for (final Rect rect in near.header) rect.top - MapCredit.sideGap,
      ].reduce(math.min);
      right = MapAttribution.sideInset;
      room = foot - padding.top;
    }
    return (
      bottom: near.screen.height - foot - padding.bottom,
      right: right,
      maxHeight: room.clamp(
        MapAttribution.infoSize,
        MapCredit.maxHeightAboveCard,
      ),
    );
  }

  bool _fitsIn(double width) {
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    if (_beside case final last?
        when last.width == width && last.scaler == scaler) {
      return last.fits;
    }
    final bool fits = MapAttribution.fitsIn(
      context,
      Size(width, MapCredit.maxHeight),
    );
    _beside = (width: width, scaler: scaler, fits: fits);
    return fits;
  }

  @override
  Widget build(BuildContext context) {
    final _Place place = _place ?? _aboveBar;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: AnimatedPadding(
        duration: _isMoving && !MediaQuery.disableAnimationsOf(context)
            ? MapDailyCircle.moveDuration
            : Duration.zero,
        curve: Curves.easeOut,
        padding: EdgeInsets.only(bottom: math.max(0, place.bottom)),
        child: Padding(
          padding: EdgeInsets.only(
            left: MapAttribution.sideInset,
            right: place.right,
          ),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: place.maxHeight),
              child: const MapAttribution(anchorId: DiscoveryAnchors.mapCredit),
            ),
          ),
        ),
      ),
    );
  }
}
