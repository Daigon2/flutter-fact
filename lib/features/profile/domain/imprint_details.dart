/// Wer FACT anbietet, für das Impressum in der App (P83).
///
/// Die Angaben folgen dem Entwurf `docs/legal/impressum.de.md` (P89) und den
/// Entscheidungen J70 und J71. Die Mailadresse steht nicht hier, sondern als
/// `supportEmailAddress` in `lib/services/links/legal_links.dart`, weil Hilfe,
/// Löschmail und Impressum dieselbe nennen.
///
/// Die Seite selbst baut `ImprintPage`; die Überschriften kommen über
/// `AppStrings`. Name und Anschrift sind keine Übersetzung und stehen deshalb
/// als Werte hier.
library;

/// Betreiber und Verantwortlicher (J70).
const String imprintOperatorName = 'Janek Postpischil';

/// Die ladungsfähige Anschrift für das Impressum.
///
/// Von Janek am 22.12.2026 bestätigt und gleich mit dem Impressum der Website.
/// Sie darf öffentlich sein (J70). Bei einem Umzug hier und in `docs/legal/`
/// ändern. [imprintAddressIsPlaceholder] meldet, falls sie wieder fehlt.
const String imprintPostalAddress = '$imprintStreetAndCity\nDeutschland';

/// Dieselbe Anschrift ohne Land. Das heißt je nach Sprache anders und steht
/// als `imprint.country` in den Texten (P121, E-561).
const String imprintStreetAndCity = 'Deisenhofener Straße 47\n81539 München';

/// Ob [imprintPostalAddress] noch der Platzhalter ist.
///
/// Für eine spätere Sperre vor dem Release-Build (P82): ein Impressum ohne
/// Anschrift darf nicht in den Store.
bool get imprintAddressIsPlaceholder =>
    imprintPostalAddress.trim().isEmpty ||
    imprintPostalAddress.contains('[ADRESSE]');
