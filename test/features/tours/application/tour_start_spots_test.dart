import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/tours/application/generated/tour_starts.g.dart';
import 'package:fact_app/features/tours/application/tour_start_spots.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';
import 'package:flutter_test/flutter_test.dart';

/// Die bekannten Startpunkte (RG3). Ob die Liste zur PWA passt, prüft
/// `dart run tool/generate_curated_data.dart --check`.
void main() {
  test('S6: 40 Orte in 9 Städten, am 23.12.2026 an der Quelle gezählt', () {
    expect(tourStartRecordsByCityName, hasLength(9));
    expect(
      tourStartRecordsByCityName.values.expand(
        (List<TourStartRecord> list) => list,
      ),
      hasLength(40),
    );
  });

  test('die Schreibweise der Stadt ist egal, unbekannte sind leer', () {
    for (final String name in <String>['München', 'münchen', 'muenchen']) {
      expect(tourStartSpotsForCity(FactCity(name)), hasLength(9));
    }
    expect(tourStartSpotsForCity(const FactCity('Salzburg')), isEmpty);
  });

  test('der Name kommt in der Sprache der App', () {
    final TourStartSpot spot = tourStartSpotsForCity(
      const FactCity('München'),
    ).firstWhere((TourStartSpot spot) => spot.id == 'muc-isartor');
    expect(spot.nameIn('de'), 'Isartor');
    expect(spot.nameIn('en'), 'Isar Gate');
    // Eine dritte Sprache liest eher Englisch als Deutsch.
    expect(spot.nameIn('fr'), 'Isar Gate');
  });

  test('E-738: gezeigt wird ’, gefunden wird er mit beiden Apostrophen', () {
    final TourStartSpot spot = tourStartSpotOf('rom-petersplatz')!;
    expect(spot.nameIn('en'), 'St Peter’s Square');
    for (final String typed in <String>["st peter's", ' ST PETER’S ', '']) {
      expect(spot.isNamedLike(typed, 'en'), isTrue, reason: typed);
    }
    expect(spot.isNamedLike('st paul', 'en'), isFalse);
  });

  test('als Startpunkt trägt er seine Kennung', () {
    final TourStart start = tourStartSpotsForCity(
      const FactCity('Piran'),
    ).first.start;
    expect(start.kind, TourStartKind.spot);
    expect(start.spotId, 'pir-tartini');
  });
}
