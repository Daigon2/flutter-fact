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
/// TODO(Janek): echte Anschrift eintragen (J70, Platzhalter `[ADRESSE]` in
/// `docs/legal/README.md`). Sie darf öffentlich sein und muss vor dem ersten
/// Upload stehen. Zeilen mit `\n` trennen, etwa
/// `'Musterstraße 1\n12345 Musterstadt\nDeutschland'`.
///
/// Bis dahin zeigt das Impressum diesen Platzhalter sichtbar an, damit er bei
/// keiner Prüfung übersehen wird. [imprintAddressIsPlaceholder] meldet ihn.
const String imprintPostalAddress = '[ADRESSE]';

/// Ob [imprintPostalAddress] noch der Platzhalter ist.
///
/// Für eine spätere Sperre vor dem Release-Build (P82): ein Impressum ohne
/// Anschrift darf nicht in den Store.
bool get imprintAddressIsPlaceholder =>
    imprintPostalAddress.trim().isEmpty ||
    imprintPostalAddress.contains('[ADRESSE]');
