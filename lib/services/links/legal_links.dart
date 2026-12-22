/// Die rechtlichen Seiten, die die App öffnet (P72), die Mail zum Löschen des
/// Kontos (P73), die Support-Mail und der Kartennachweis (P83).
///
/// Eine Stelle für Profil, Registrierung und Karte: alle zeigen auf dieselben
/// Adressen, und Features dürfen sich nicht gegenseitig importieren.
///
/// **Keine Seite der eigenen Website**, solange J81 offen ist. Wo die
/// Rechtstexte dort liegen, entscheidet Janek; eine einmal eingereichte
/// Adresse ändert sich nur mit einem neuen Build. Impressum und Hilfe zeigt
/// die App deshalb selbst an (P83). `test/services/links/legal_links_test.dart`
/// hält das fest.
library;

/// Die Datenschutzerklärung, dieselbe Seite wie `privacy.html` in der PWA
/// (`screen-profil.jsx:2157`), so geschrieben, wie das Profil sie zeigt.
const String privacyPolicyAddress = 'fact-cityguide.netlify.app/privacy.html';

/// [privacyPolicyAddress] als Adresse zum Öffnen, über https.
final Uri privacyPolicyUri = Uri.parse('https://$privacyPolicyAddress');

/// Die Support-Adresse (J70, J71), dieselbe wie im Impressum und in den
/// Entwürfen unter `docs/legal/`.
const String supportEmailAddress = 'support@fact-guide.com';

/// Wohin man schreibt, um das Konto löschen zu lassen (P73, J72): an den
/// Support.
const String accountDeletionEmailAddress = supportEmailAddress;

/// Eine vorbereitete Mail an [accountDeletionEmailAddress] (P73).
Uri accountDeletionMailUri({required String subject, required String body}) =>
    _mailUri(accountDeletionEmailAddress, subject: subject, body: body);

/// Eine vorbereitete Mail an [supportEmailAddress] (P83).
Uri supportMailUri({required String subject, required String body}) =>
    _mailUri(supportEmailAddress, subject: subject, body: body);

/// Betreff und Text werden einzeln mit `Uri.encodeComponent` kodiert, nicht
/// über `queryParameters`: das setzt Leerzeichen als `+`, und viele
/// Mailprogramme zeigen das wörtlich an (RFC 6068, Abschnitt 5).
Uri _mailUri(String address, {required String subject, required String body}) =>
    Uri(
      scheme: 'mailto',
      path: address,
      query:
          'subject=${Uri.encodeComponent(subject)}'
          '&body=${Uri.encodeComponent(body)}',
    );

/// Die Urheberrechtsseite von OpenStreetMap, so geschrieben, wie eine
/// Meldung sie nennt, wenn kein Browser aufgeht (P83).
///
/// Auf sie verweist der Kartennachweis: die Kartendaten stehen unter der Open
/// Database License, und die verlangt einen sichtbaren Hinweis mit Weg zur
/// Lizenz.
const String openStreetMapCopyrightAddress = 'www.openstreetmap.org/copyright';

/// [openStreetMapCopyrightAddress] als Adresse zum Öffnen, über https.
final Uri openStreetMapCopyrightUri = Uri.parse(
  'https://$openStreetMapCopyrightAddress',
);
