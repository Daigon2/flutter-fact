/// Wie der Creator einen Ort nennt (P99, P107).
library;

import 'package:fact_app/core/localization/app_language.dart';
import 'package:fact_app/core/localization/app_strings.dart';
import 'package:fact_app/map/domain/map_spot_name.dart';

/// Überschrift und zweite Zeile zu einem Ort.
typedef CreatorPlaceTitle = ({String heading, String detail});

/// Breite und Länge mit Himmelsrichtung, vier Nachkommastellen.
///
/// Die Quelle schreibt immer „° N“ und „° E“ (`screen-creator.jsx:304`), auch
/// südlich des Äquators und westlich von Greenwich; dort stünde ein Minus vor
/// „N“ (E-176).
String creatorCoordinates(double latitude, double longitude) =>
    '${latitude.abs().toStringAsFixed(4)}° ${latitude < 0 ? 'S' : 'N'} · '
    '${longitude.abs().toStringAsFixed(4)}° ${longitude < 0 ? 'W' : 'E'}';

/// Der Name aus der Karte: eine Straße heißt, wie sie heißt, ein Ort in der
/// Nähe wird zu „Bei Andechs“.
String? creatorSpotName(MapSpotName? spot, AppStrings strings) =>
    switch (spot) {
      null => null,
      (:final String name, kind: MapSpotNameKind.street) => name,
      (:final String name, kind: MapSpotNameKind.place) => strings.text(
        'creator.where.near',
        params: <String, String>{'place': name},
      ),
    };

/// Wie ein Ort überschrieben wird.
///
/// [name] kommt aus der Suche oder von der Karte, [city] aus dem eigenen
/// Katalog. Ist beides unbekannt, stehen die Koordinaten da: sie sind immer
/// wahr.
CreatorPlaceTitle creatorPlaceTitle(
  AppStrings strings, {
  required double latitude,
  required double longitude,
  String? name,
  String? city,
}) {
  final String coordinates = creatorCoordinates(latitude, longitude);
  if (name != null) {
    return (
      heading: name,
      detail: city == null || city == name ? coordinates : city,
    );
  }
  return (
    heading: city ?? strings.text('creator.where.here'),
    detail: coordinates,
  );
}

/// Eine Entfernung: „320 m“, „1,4 km“, ab hundert Kilometern ohne Komma.
String formatCreatorDistance(double meters, AppLanguage language) {
  if (meters < 999.5) {
    return '${meters.round()} m';
  }
  final double kilometers = (meters / 100).round() / 10;
  final bool whole = kilometers >= 100 || kilometers == kilometers.round();
  final String number = kilometers.toStringAsFixed(whole ? 0 : 1);
  return '${language == AppLanguage.de ? number.replaceAll('.', ',') : number}'
      ' km';
}
