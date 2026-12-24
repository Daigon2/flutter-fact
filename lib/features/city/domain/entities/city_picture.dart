/// Unter welcher Lizenz ein Stadtbild steht (P95).
enum CityPictureLicense {
  /// Vom Urheber in die Gemeinfreiheit entlassen. [url] führt zu seiner
  /// Erklärung.
  publicDomain(
    shortName: 'Public domain',
    url: 'https://commons.wikimedia.org/wiki/Template:PD-self',
  ),

  /// CC0 1.0, Verzicht auf alle Rechte.
  cc0(
    shortName: 'CC0',
    url: 'https://creativecommons.org/publicdomain/zero/1.0/',
  ),

  /// CC BY 2.0.
  ccBy20(
    shortName: 'CC BY 2.0',
    url: 'https://creativecommons.org/licenses/by/2.0/',
  ),

  /// CC BY 2.5.
  ccBy25(
    shortName: 'CC BY 2.5',
    url: 'https://creativecommons.org/licenses/by/2.5/',
  ),

  /// CC BY 4.0.
  ccBy40(
    shortName: 'CC BY 4.0',
    url: 'https://creativecommons.org/licenses/by/4.0/',
  ),

  /// CC BY-SA 3.0.
  ccBySa30(
    shortName: 'CC BY-SA 3.0',
    url: 'https://creativecommons.org/licenses/by-sa/3.0/',
    allowsTint: false,
  ),

  /// CC BY-SA 4.0.
  ccBySa40(
    shortName: 'CC BY-SA 4.0',
    url: 'https://creativecommons.org/licenses/by-sa/4.0/',
    allowsTint: false,
  );

  const CityPictureLicense({
    required this.shortName,
    required this.url,
    this.allowsTint = true,
  });

  /// Der übliche Kurzname. Für [publicDomain] hat die Oberfläche ein eigenes
  /// Wort je Sprache.
  final String shortName;

  /// Adresse des Lizenztexts.
  final String url;

  /// Ob die App das Bild im Ton einer Karte einfärben darf.
  ///
  /// Bilder unter CC BY-SA bleiben, wie sie sind: „Weitergabe unter gleichen
  /// Bedingungen“ knüpft an Bearbeitungen an.
  final bool allowsTint;
}

/// Ein Stadtbild, das mit der App kommt, samt vollständigem Nachweis (P95).
final class CityPicture {
  /// Erzeugt den Eintrag.
  const CityPicture({
    required this.id,
    required this.title,
    required this.author,
    required this.license,
    required this.source,
    this.editor,
    this.original,
    this.requestedCredit,
    this.numberPlatesObscured = false,
    this.showsWholeCity = true,
  });

  /// Kennung und Dateiname ohne Endung: Slug der Stadt und Nummer der Karte.
  final String id;

  /// Titel des Werks, wie ihn die Fundstelle nennt.
  final String title;

  /// Urheber, in seiner eigenen Schreibweise.
  final String author;

  /// Wer das Bild vor uns bearbeitet hat, sonst `null`.
  final String? editor;

  /// Lizenz.
  final CityPictureLicense license;

  /// Fundstelle bei Wikimedia Commons.
  final String source;

  /// Erste Veröffentlichung bei Flickr, falls die Fundstelle eine nennt.
  final String? original;

  /// Die Nachweiszeile, die der Urheber wörtlich verlangt, sonst `null`.
  final String? requestedCredit;

  /// Ob Autokennzeichen im Bild unkenntlich gemacht sind.
  final bool numberPlatesObscured;

  /// Ob das Bild von oben über die Stadt blickt. Nur dann darf „Blick über
  /// München“ darauf stehen (J172). Gefragt wird nur beim Bild der
  /// Willkommenskarte.
  final bool showsWholeCity;

  /// Der Slug der Stadt.
  String get citySlug => id.substring(0, id.lastIndexOf('_'));

  /// Ort der Datei im Bundle.
  String get assetPath => 'assets/city/$id.jpg';

  /// [source] als Adresse zum Öffnen.
  Uri get sourceUri => Uri.parse(source);

  /// [original] als Adresse zum Öffnen.
  Uri? get originalUri => switch (original) {
    final String address => Uri.parse(address),
    null => null,
  };

  /// Der Lizenztext als Adresse zum Öffnen.
  Uri get licenseUri => Uri.parse(license.url);
}
