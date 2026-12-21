# P72 Datenschutz-Link mit `url_launcher`

Stand 21.12.2026. Grundlage ist D6: Dairen hat `url_launcher` als direkt
deklarierte, fest gepinnte Abhängigkeit freigegeben
(`antworten-dairen-2026-12-21.md`). Register: E-206 und E-207, Textfrage J68.

## Was sich geändert hat

- **Registrierung:** „Datenschutzerklärung“ in der Einwilligung ist rot, fett,
  unterstrichen und öffnet die Seite im Browser. Ein Tipp daneben setzt wie
  bisher das Kästchen, ein Tipp auf den Link nicht. So macht es auch
  `AuthPrivacyLink` der PWA (`screen-auth.jsx:191-199`, `stopPropagation`).
  Screenreader bekommen den Link als eigene Aktion am Kästchen (E-207).
- **Profil, Rechtliches:** die Adresse ist ein Link mit 48 Pixeln Tippfläche
  statt markierbaren Texts. Sie bleibt sichtbar, damit man sie abschreiben kann.
- **Kein Browser:** statt eines Absturzes eine kurze Meldung mit der Adresse,
  Schlüssel `legal.privacyOpenFailed` (Deutsch und Englisch, vorläufig, J68).

Die Adresse ist die, die das Profil schon zeigte:
`https://fact-cityguide.netlify.app/privacy.html`, jetzt an einer Stelle in
`lib/services/links/legal_links.dart`.

## Bauform

`lib/services/links/` ist das einzige Verzeichnis, das `url_launcher` kennt
(Regel 28, `tool/check_architecture.dart`, Test in
`test/tool/check_architecture_test.dart`). Der Vertrag `LinkOpener.open(Uri)`
liefert `bool` und wirft nie. Der Adapter `UrlLauncherLinkOpener` setzt
`lib/app/bootstrap.dart` per Override ein; der Standard
`unavailableLinkOpener` meldet `false`, damit ein Test ohne Override keine
offene Seite vortäuscht.

Zwei Entscheidungen im Adapter, beide im Quelltext des Pakets nachgelesen:

1. **Kein `canLaunchUrl` vorher.** `launchUrl` fängt auf Android
   `ActivityNotFoundException` selbst ab und meldet `false`
   (`UrlLauncher.java` in `url_launcher_android 6.3.32`). `canLaunchUrl`
   bräuchte auf iOS einen Eintrag in `LSApplicationQueriesSchemes` und liefert
   auf Android ab 11 ohne `<queries>` immer `false`.
2. **`LaunchMode.externalApplication`.** Der Standard öffnet auf Android einen
   Custom Tab, der für die Paketsuche einen eigenen `<queries>`-Eintrag bräuchte
   und sonst still auf eine eingebaute WebView zurückfällt.

## Plattformen

- **Android:** `<queries>` um `VIEW` mit Schema `https` ergänzt, wie die
  Paketbeschreibung es für Android 11+ empfiehlt. Für `launchUrl` allein wäre
  er nicht nötig.
- **iOS:** nichts. `LSApplicationQueriesSchemes` braucht es nur für
  `canLaunchUrl`, und das benutzt die App nicht.

Am Gerät nicht geprüft: ob ein echtes Telefon ohne Browser die Meldung zeigt.
Die Tests decken das über den Fake und über die Ausnahmen des Adapters ab.

## Tests

- `test/services/links/url_launcher_link_opener_test.dart`: Erfolg, `false`,
  `PlatformException`, `MissingPluginException`, der stille Standard und die
  Adresse.
- `test/features/identity/presentation/pages/signup_page_test.dart`: Tipp auf
  den Link öffnet und setzt das Kästchen nicht, Tipp daneben setzt es, die
  Screenreader-Aktion öffnet, ohne Browser erscheint die Meldung.
- `test/features/profile/presentation/pages/profile_page_test.dart`: Tipp auf
  die Adresse öffnet, Semantik „Link“, ohne Browser erscheint die Meldung.
