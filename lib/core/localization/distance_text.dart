import 'package:fact_app/core/localization/app_language.dart';

/// Eine Entfernung für Karte, Fakt und Schnitzeljagd, `formatDist` in
/// `screen-map.jsx:319` und `sfFmtDist` in `screen-fact.jsx`: unter einem
/// Kilometer in ganzen Metern, darüber mit einer Stelle, auf Deutsch mit
/// Komma.
String distanceText(double meters, AppLanguage language) {
  if (meters < 1000) {
    return '${meters.round()} m';
  }
  final String km = (meters / 1000).toStringAsFixed(1);
  return '${language == AppLanguage.de ? km.replaceFirst('.', ',') : km} km';
}
