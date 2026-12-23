/// Das Bild eines Bildrätsels (F4), in der Sprache des Rätsels.
final class PuzzleImage {
  /// Erzeugt das Bild.
  const PuzzleImage({
    required this.small,
    required this.large,
    required this.width,
    required this.height,
    required this.altText,
    this.title,
    this.author,
    this.license,
    this.licenseUrl,
    this.sourceUrl,
    this.changes,
    this.creditRevealsAnswer = true,
    this.solvableWithoutPicture = false,
  }) : assert(width > 0 && height > 0, 'ohne Maße gibt es keinen Rahmen');

  /// Die Fassung mit 480 Pixeln, sie steht zuerst da.
  final Uri small;

  /// Die Fassung mit 1600 Pixeln.
  final Uri large;

  /// Breite des Bildes.
  final int width;

  /// Höhe des Bildes.
  final int height;

  /// Was zu sehen ist, ohne die Lösung zu nennen.
  final String altText;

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

  /// Was am Bild geändert ist.
  final String? changes;

  /// Ob Titel oder Quelle die Lösung nennen (E-413). Sagt der Server nichts,
  /// gilt ja.
  final bool creditRevealsAnswer;

  /// Ob sich das Rätsel mit [altText] allein lösen lässt. Sagt der Server
  /// nichts, gilt nein: lieber ein Hinweis zu viel als ein verlorener Versuch.
  final bool solvableWithoutPicture;
}
