/// Wo jemand steht, so wie der Rundgang es braucht.
///
/// Die Ortung gehört `discovery`; `lib/app/tours/` setzt sie hier ein.
library;

import 'dart:async';

import 'package:fact_app/features/tours/application/active_tour_providers.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:fact_app/map/domain/map_position.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Weiter weg vom Startpunkt geht es nicht los.
const double tourTooFarMeters = 10000;

/// Eine Ortung.
final class TourFix {
  /// Erzeugt sie.
  const TourFix({
    required this.position,
    required this.accuracyInMeters,
    required this.measuredAt,
    this.isWalking = true,
  });

  /// Bis zu dieser Genauigkeit gilt der eigene Standort als Startpunkt: ein
  /// Häuserblock.
  static const double _startAccuracyInMeters = 100;

  /// So alt darf die Ortung zum Planen und Losgehen sein.
  static const Duration freshFor = Duration(seconds: 60);

  /// Wo.
  final MapPosition position;

  /// Wie genau, in Metern.
  final double accuracyInMeters;

  /// Wann gemessen wurde.
  final DateTime measuredAt;

  /// Ob das Tempo zu Fuß möglich ist. Unbekanntes Tempo zählt als Gehen.
  final bool isWalking;

  /// Ob die Ortung jung genug zum Losgehen ist. Genau 60 Sekunden zählen noch.
  bool isFreshAt(DateTime now) => now.difference(measuredAt) <= freshFor;

  /// Ob sie genau genug für einen Startpunkt ist.
  bool get isPrecise => accuracyInMeters <= _startAccuracyInMeters;

  /// Ob hier ein Rundgang beginnen kann, ohne zu fragen.
  bool canStartAt(DateTime now) => isPrecise && isFreshAt(now);

  /// Der eigene Standort als Startpunkt.
  TourStart get asStart => TourStart(
    latitude: position.latitude,
    longitude: position.longitude,
    kind: TourStartKind.own,
  );
}

/// Ob die App den Standort lesen darf.
enum TourLocationAccess {
  /// Ja, oder es wird gerade geklärt.
  granted,

  /// Noch nicht gefragt. Der Rundgang fragt nie von selbst.
  askable,

  /// Abgelehnt oder am Gerät ausgeschaltet. Nur die Einstellungen helfen.
  off,
}

/// Ob jemand bei [at] im Sammelradius von [stop] steht.
typedef TourIsAtStop =
    bool Function(MapPosition at, double accuracyInMeters, MapPosition stop);

/// Dieselbe Regel wie beim Sammeln; sie gehört `discovery`, `lib/app/tours/`
/// setzt sie ein (P170).
final Provider<TourIsAtStop> tourIsAtStopProvider = Provider<TourIsAtStop>(
  (ref) =>
      (MapPosition at, double accuracyInMeters, MapPosition stop) => false,
);

/// Die letzte Ortung, `null` ohne.
final Provider<TourFix?> tourFixProvider = Provider<TourFix?>((ref) => null);

/// Der Standortzugriff.
final Provider<TourLocationAccess> tourLocationAccessProvider =
    Provider<TourLocationAccess>((ref) => TourLocationAccess.granted);

/// Die letzte Ortung, solange sie höchstens so alt ist wie gefragt. Kommt
/// keine neue nach, wird daraus im passenden Augenblick `null`.
final tourFreshFixProvider = Provider.autoDispose.family<TourFix?, Duration>((
  ref,
  Duration maxAge,
) {
  final TourFix? fix = ref.watch(tourFixProvider);
  if (fix == null) {
    return null;
  }
  final Duration left =
      maxAge - ref.watch(tourClockProvider)().difference(fix.measuredAt);
  if (left.isNegative) {
    return null;
  }
  final Timer timer = Timer(
    left + const Duration(milliseconds: 1),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return fix;
});
