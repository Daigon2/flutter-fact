/// Die rechtlichen Seiten, die die App öffnet (P72), und die Mail zum
/// Löschen des Kontos (P73).
///
/// Eine Stelle für Profil und Registrierung: beide zeigen auf dieselbe Seite,
/// und zwei Features dürfen sich nicht gegenseitig importieren.
library;

/// Die Datenschutzerklärung, dieselbe Seite wie `privacy.html` in der PWA
/// (`screen-profil.jsx:2157`), so geschrieben, wie das Profil sie zeigt.
const String privacyPolicyAddress = 'fact-cityguide.netlify.app/privacy.html';

/// [privacyPolicyAddress] als Adresse zum Öffnen, über https.
final Uri privacyPolicyUri = Uri.parse('https://$privacyPolicyAddress');

/// Wohin man schreibt, um das Konto löschen zu lassen (P73).
///
/// **Platzhalter für `[Kontakt-E-Mail]`** aus `docs/store/konto-loeschen.md`,
/// offen an Janek als J72. Die Endung `.invalid` ist nach RFC 2606 reserviert
/// und wird nie zugestellt: Solange die echte Adresse fehlt, landet keine
/// Löschanfrage bei einer fremden Domain.
const String accountDeletionEmailAddress = 'support@fact-guide.com';

/// Eine vorbereitete Mail an [accountDeletionEmailAddress] (P73).
///
/// Betreff und Text werden einzeln mit `Uri.encodeComponent` kodiert, nicht
/// über `queryParameters`: das setzt Leerzeichen als `+`, und viele
/// Mailprogramme zeigen das wörtlich an (RFC 6068, Abschnitt 5).
Uri accountDeletionMailUri({required String subject, required String body}) =>
    Uri(
      scheme: 'mailto',
      path: accountDeletionEmailAddress,
      query:
          'subject=${Uri.encodeComponent(subject)}'
          '&body=${Uri.encodeComponent(body)}',
    );
