/// Die rechtlichen Seiten, die die App öffnet, P72.
///
/// Eine Stelle für Profil und Registrierung: beide zeigen auf dieselbe Seite,
/// und zwei Features dürfen sich nicht gegenseitig importieren.
library;

/// Die Datenschutzerklärung, dieselbe Seite wie `privacy.html` in der PWA
/// (`screen-profil.jsx:2157`), so geschrieben, wie das Profil sie zeigt.
const String privacyPolicyAddress = 'fact-cityguide.netlify.app/privacy.html';

/// [privacyPolicyAddress] als Adresse zum Öffnen, über https.
final Uri privacyPolicyUri = Uri.parse('https://$privacyPolicyAddress');
