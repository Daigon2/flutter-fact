import 'package:fact_app/features/facts/domain/value_objects/fact_coordinates.dart';

/// Ein historisches Bild des Orts und, wenn die Redaktion eines dazugelegt
/// hat, dieselbe Ansicht von heute (F2).
final class ThenAndNow {
  /// Erzeugt das Paar.
  const ThenAndNow({required this.then, this.now, this.standpoint});

  /// Das alte Bild.
  final PlacePicture then;

  /// Dieselbe Ansicht heute. Nie das Titelbild des Fakts, das ist oft nur
  /// thematisch.
  final PlacePicture? now;

  /// Wo die Kamera von [then] stand, wenn die Redaktion es geprüft hat.
  final Standpoint? standpoint;
}

/// Ein Bild mit Maßen, Texten und Nachweis.
final class PlacePicture {
  /// Erzeugt das Bild.
  const PlacePicture({
    required this.small,
    required this.large,
    required this.width,
    required this.height,
    required this.texts,
    this.title,
    this.author,
    this.license,
    this.licenseUrl,
    this.sourceUrl,
  }) : assert(width > 0 && height > 0, 'ohne Maße gibt es keinen Rahmen');

  /// Die Fassung mit 480 Pixeln, sie steht zuerst da.
  final Uri small;

  /// Die Fassung mit 1600 Pixeln.
  final Uri large;

  /// Breite des Bildes, für das Seitenverhältnis.
  final int width;

  /// Höhe des Bildes.
  final int height;

  /// Die Texte je Sprache, `de` ist die Grundsprache.
  final Map<String, PlacePictureText> texts;

  /// Titel des Werks.
  final String? title;

  /// Urheber.
  final String? author;

  /// Kurzname der Lizenz.
  final String? license;

  /// Der Lizenztext.
  final Uri? licenseUrl;

  /// Die Fundstelle.
  final Uri? sourceUrl;

  /// Breite durch Höhe.
  double get aspectRatio => width / height;

  /// Die Texte in [languageCode], sonst die deutschen.
  PlacePictureText textIn(String languageCode) =>
      texts[languageCode] ?? texts['de'] ?? const PlacePictureText();
}

/// Was zu einem Bild in einer Sprache dasteht.
final class PlacePictureText {
  /// Erzeugt die Texte.
  const PlacePictureText({this.year, this.altText, this.caption, this.changes});

  /// Das Jahr als Text, „um 1890“ oder „around 1890“.
  final String? year;

  /// Was zu sehen ist, für Bildschirmleser.
  final String? altText;

  /// Der Bildtext.
  final String? caption;

  /// Was am Bild geändert ist.
  final String? changes;

  @override
  bool operator ==(Object other) =>
      other is PlacePictureText &&
      other.year == year &&
      other.altText == altText &&
      other.caption == caption &&
      other.changes == changes;

  @override
  int get hashCode => Object.hash(year, altText, caption, changes);
}

/// Der Ort der Kamera und ihre Blickrichtung (F3).
final class Standpoint {
  /// Erzeugt den Standpunkt.
  const Standpoint({required this.at, required this.bearing});

  /// Wo die Kamera stand.
  final FactCoordinates at;

  /// Wohin sie schaute, 0 bis 359, gegen geografisch Nord.
  final double bearing;
}
