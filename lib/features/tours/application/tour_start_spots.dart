/// Die bekannten Startpunkte einer Stadt, `02_Frontend/app/tour-starts.jsx`.
///
/// Mitgeliefert, bis es die Tabellen aus D40 gibt. Ein Port wäre bis dahin
/// eine leere Naht. Wie die Datei erzeugt und geprüft wird, steht in
/// `tool/generate_curated_data.dart`; die Stadt findet sie wie die Hotspots
/// der Jagd über [FactCity.slug] (E-11).
library;

import 'package:fact_app/core/localization/apostrophe.dart';
import 'package:fact_app/core/localization/search_text.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/tours/application/generated/tour_starts.g.dart';
import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';

/// Ein Ort, an dem sich ein Rundgang lohnt.
final class TourStartSpot {
  const TourStartSpot._(this._record);

  final TourStartRecord _record;

  /// Feste Kennung, etwa `muc-marienplatz`.
  String get id => _record.id;

  /// Der Name in [languageCode]. Nur Deutsch bekommt den deutschen, jede
  /// andere Sprache den englischen.
  String nameIn(String languageCode) => withCurlyApostrophes(
    languageCode == 'de' ? _record.nameDe : _record.nameEn,
  );

  /// Der Ort als Startpunkt.
  TourStart get start => TourStart(
    latitude: _record.latitude,
    longitude: _record.longitude,
    kind: TourStartKind.spot,
    spotId: id,
  );
}

/// Die Startpunkte von [city] in der Reihenfolge der Quelle, leer ohne Liste.
List<TourStartSpot> tourStartSpotsForCity(FactCity city) =>
    _spotsBySlug[city.slug] ?? const <TourStartSpot>[];

/// Die [spots], deren Name in [languageCode] zu [typed] passt, das Beste
/// zuerst (P174 S1). Ohne Text sind es alle.
List<TourStartSpot> tourStartSpotsNamedLike(
  Iterable<TourStartSpot> spots,
  String typed,
  String languageCode,
) => searchByName(
  spots,
  typed,
  nameOf: (TourStartSpot spot) => spot.nameIn(languageCode),
);

/// Der Startpunkt mit dieser Kennung, `null` wenn es ihn nicht mehr gibt.
TourStartSpot? tourStartSpotOf(String id) {
  for (final List<TourStartSpot> spots in _spotsBySlug.values) {
    for (final TourStartSpot spot in spots) {
      if (spot.id == id) {
        return spot;
      }
    }
  }
  return null;
}

final Map<String, List<TourStartSpot>> _spotsBySlug =
    <String, List<TourStartSpot>>{
      for (final MapEntry<String, List<TourStartRecord>> entry
          in tourStartRecordsByCityName.entries)
        FactCity(entry.key).slug: List<TourStartSpot>.unmodifiable(
          entry.value.map(TourStartSpot._),
        ),
    };
