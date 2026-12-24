import 'package:fact_app/features/tours/domain/value_objects/tour_start.dart';

/// Ein Ort, an dem sich ein Rundgang lohnt.
final class TourStartSpot {
  /// Erzeugt einen Ort. [names] hat mindestens Deutsch oder Englisch.
  const TourStartSpot({
    required this.id,
    required this.emoji,
    required this.names,
    required this.latitude,
    required this.longitude,
  });

  /// Feste Kennung, etwa `muc-marienplatz`. Gespeicherte Rundgänge merken sich
  /// nur sie.
  final String id;

  /// Das Zeichen in der Liste.
  final String emoji;

  /// Name je Sprachkürzel. Für Anzeigen [nameIn] nehmen.
  final Map<String, String> names;

  /// Breitengrad.
  final double latitude;

  /// Längengrad.
  final double longitude;

  /// Der Name in [languageCode], sonst der englische.
  String nameIn(String languageCode) =>
      names[languageCode] ?? names['en'] ?? names['de']!;

  /// Der Ort als Startpunkt.
  TourStart get start => TourStart(
    latitude: latitude,
    longitude: longitude,
    kind: TourStartKind.spot,
    spotId: id,
  );
}
