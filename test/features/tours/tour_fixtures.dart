/// Erfundene Fakten für den Rundgang.
///
/// [referenceFacts] erzeugt genau den Bestand aus Abschnitt 4a von
/// `docs/rebuild/nv1-rundgang.md`: Zufall `s * 16807 mod 2147483647`, je Fakt
/// drei Züge (Winkel, Abstand, Güte). Die Erwartungen dort stammen aus einem
/// unabhängigen Programm in JavaScript, nicht aus diesem Code.
library;

import 'dart:math' as math;

import 'package:fact_app/features/facts/domain/entities/fact.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_id.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_text.dart';
import 'package:fact_app/features/tours/application/generated/highlights.g.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';

const double centerLatitude = 48.1374;
const double centerLongitude = 11.5755;

/// So rechnet die Referenz Meter in Grad um.
const double metersPerDegree = 111320;

/// Die Mitte des erfundenen Bestands.
const TourStart center = TourStart(
  latitude: centerLatitude,
  longitude: centerLongitude,
  kind: TourStartKind.own,
);

/// Ein freigegebener Fakt, [north] und [east] Meter neben der Mitte.
Fact factAt(
  int id, {
  double north = 0,
  double east = 0,
  int? quality,
  String categoryId = 'hist',
}) => Fact(
  id: FactId(id),
  content: FactText(title: 'Fakt $id'),
  coordinates: FactCoordinates(
    latitude: centerLatitude + north / metersPerDegree,
    longitude:
        centerLongitude +
        east / (metersPerDegree * math.cos(centerLatitude * math.pi / 180)),
  ),
  categoryId: categoryId,
  qualityScore: quality,
  isApproved: true,
);

/// Ein erfundener bestätigter Highlight-Ort, [north] und [east] Meter neben der
/// Mitte.
TourHighlightRecord highlightAt({
  double north = 0,
  double east = 0,
  bool? isConfirmed = true,
}) {
  final FactCoordinates at = factAt(1, north: north, east: east).coordinates!;
  return (
    name: 'Ort',
    wikidataId: 'Q1',
    latitude: at.latitude,
    longitude: at.longitude,
    languages: 8,
    isConfirmed: isConfirmed,
  );
}

/// [count] Fakten bis [spread] Meter um die Mitte, Nummern ab 1.
///
/// Nummern mit `(Nummer - 1) mod 3 = 1` sind Mythen, alle anderen Geschichte.
List<Fact> referenceFacts(int count, double spread, {required int seed}) {
  int state = seed;
  double next() => (state = state * 16807 % 2147483647) / 2147483647;
  return <Fact>[for (int i = 0; i < count; i++) _reference(i, spread, next)];
}

Fact _reference(int index, double spread, double Function() next) {
  final double angle = next() * math.pi * 2;
  final double distance = math.sqrt(next()) * spread;
  return factAt(
    index + 1,
    north: distance * math.sin(angle),
    east: distance * math.cos(angle),
    quality: (next() * 4).floor(),
    categoryId: index % 3 == 1 ? 'myth' : 'hist',
  );
}
