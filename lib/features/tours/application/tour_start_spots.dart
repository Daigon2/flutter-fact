/// Die mitgelieferten Startpunkte einer Stadt, `02_Frontend/app/tour-starts.jsx`.
///
/// Sie gelten, solange der Server für die Stadt keine hat oder nicht antwortet
/// (`tour_content_providers.dart`). Wie die Datei erzeugt und geprüft wird,
/// steht in `tool/generate_curated_data.dart`; die Stadt findet sie wie die
/// Hotspots der Jagd über [FactCity.slug] (E-11).
library;

import 'package:fact_app/core/localization/apostrophe.dart';
import 'package:fact_app/features/facts/domain/value_objects/fact_city.dart';
import 'package:fact_app/features/tours/application/generated/tour_starts.g.dart';
import 'package:fact_app/features/tours/domain/entities/themed_tour_route.dart';
import 'package:fact_app/features/tours/domain/entities/tour_start_spot.dart';
import 'package:fact_app/features/tours/domain/tour_content_repository.dart';

/// Die Suche nach einem Startpunkt.
extension TourStartSpotSearch on TourStartSpot {
  /// Ob [typed] irgendwo im Namen steht. Groß und Klein zählen nicht, und
  /// welcher Apostroph auf der Tastatur lag, auch nicht.
  bool isNamedLike(String typed, String languageCode) => nameIn(
    languageCode,
  ).toLowerCase().contains(withCurlyApostrophes(typed).trim().toLowerCase());
}

/// Die Startpunkte von [city] in der Reihenfolge der Quelle, leer ohne Liste.
List<TourStartSpot> tourStartSpotsForCity(FactCity city) =>
    _spotsBySlug[city.slug] ?? const <TourStartSpot>[];

/// Der mitgelieferte Startpunkt mit dieser Kennung, sonst `null`.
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

/// Die mitgelieferte Liste als Quelle, ohne Netz. Themenrouten hat sie keine:
/// die des Prototyps waren keine festen Stopplisten (E-382, J137).
const TourContentRepository bundledTourContent = _BundledTourContent();

final class _BundledTourContent implements TourContentRepository {
  const _BundledTourContent();

  @override
  Future<List<TourStartSpot>> startSpots(String citySlug) async =>
      tourStartSpotsForCity(FactCity(citySlug));

  @override
  Future<List<ThemedTourRoute>> themedRoutes(String citySlug) async =>
      const <ThemedTourRoute>[];
}

final Map<String, List<TourStartSpot>> _spotsBySlug =
    <String, List<TourStartSpot>>{
      for (final MapEntry<String, List<TourStartRecord>> entry
          in tourStartRecordsByCityName.entries)
        FactCity(entry.key).slug: List<TourStartSpot>.unmodifiable(
          entry.value.map(
            (TourStartRecord record) => TourStartSpot(
              id: record.id,
              emoji: record.emoji,
              names: <String, String>{
                'de': withCurlyApostrophes(record.nameDe),
                'en': withCurlyApostrophes(record.nameEn),
              },
              latitude: record.latitude,
              longitude: record.longitude,
            ),
          ),
        ),
    };
