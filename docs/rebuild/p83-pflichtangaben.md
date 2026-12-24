# P83 Pflichtangaben in der App

Stand 22.12.2026. Grundlage: Entwürfe in `docs/legal/` (P89), Entscheidungen
J70 und J71, Plan in `docs/store/go-live.md`. Wortlaut: J84. Funde: E-238
(behoben), E-247 bis E-250. Kein neues Paket, keine Migration, keine Adresse
auf der eigenen Website (J81 ist offen).

Die PWA zeigt kein Impressum (`FACT_IMPRESSUM_READY` steht in `index.html:18`
auf `false`), keinen Support-Weg, keine Lizenzseite und keine Version, und auf
ihrer Hauptkarte fehlt der Kartennachweis (E-247, E-249). Was hier steht, ist
deshalb nicht aus der Quelle übernommen.

## 1. Was gebaut ist

| Teil | Wo | Verhalten |
|---|---|---|
| Impressum | `ImprintPage`, Route `/profile/imprint` im Zweig des Profils | Betreiber, Anschrift, Mailadresse, Verantwortlicher nach MStV, Streitbeilegung, Kartendaten. Alles markierbar (`SelectionArea`), „‹ Profil“ führt zurück, die Tab-Leiste bleibt. |
| Hilfe und Kontakt | Eintrag unter „Rechtliches & Konto“ | öffnet über `LinkOpener` eine Mail an `support@fact-guide.com` mit Betreff und der Version im Text. Geht kein Mailprogramm auf, nennt eine Meldung die Adresse. |
| Lizenzen | Eintrag „Open-Source-Lizenzen“ | Flutters `showLicensePage` über dem ganzen Bildschirm, mit `FACT`, Version und dem Satz zu den Kartendaten als `applicationLegalese`. |
| Bildnachweise | Eintrag „Bildnachweise“, seit P95 | alle Nachweise der Stadtbilder, `p95-stadtbilder.md`. Die Lizenzseite nennt seit P95 auch die Schriften und three.js. |
| Version | letzte Zeile unter Rechtliches | „Version 1.0.0 (1)“. |
| Kartennachweis | `MapAttribution` auf der Karte | „© OpenStreetMap · © OpenMapTiles“, unten links über der Tab-Leiste, nach fünf Sekunden nur noch ein „i“ (E-753). Ein Tipp auf den Text öffnet `www.openstreetmap.org/copyright`. |
| Standort-Satz | `map.locPrime.details`, seit J173 hinter dem Link auf der Erklärkarte | nennt Sammeln und Einreichen, verspricht kein „nicht gespeichert“ mehr (E-238). |

Alle Texte DE und EN in `lib/core/localization/app_strings_supplement.dart`,
vorläufig (J84). Der Eintrag „Impressum“ nutzt den PWA-Schlüssel
`profil.imprint`.

## 2. Entscheidungen, die ich getroffen habe

1. **Impressum in der App statt als Link.** Ein Link bräuchte eine Adresse auf
   `www.fact-guide.com`, und die entscheidet J81. Ein Impressum in der App ist
   ohne Netz erreichbar und muss nicht nachgezogen werden, wenn sich die
   Website ändert. Kommt J81, kann die App zusätzlich die Seite verlinken.
2. **Was aus dem Entwurf fehlt.** Telefon, Umsatzsteuer und
   Geschäftsbezeichnung sind im Entwurf `[PRÜFEN]` und stehen nicht in der
   App. Die Anschrift stand hier zunächst als sichtbarer Platzhalter und ist
   seit dem 22.12.2026 eingetragen, in
   `lib/features/profile/domain/imprint_details.dart` (E-250).
3. **Version als Konstante.** Zur Laufzeit lesen ginge nur mit
   `package_info_plus`, einem neuen Paket. Flutter gibt `--build-name` nicht
   an den Dart-Code weiter (nachgelesen in `flutter_tools`: nur Gradle und
   Xcode bekommen es). `lib/app/app_version.dart` trägt sie,
   `test/app/app_version_test.dart` hält sie an `version:` in `pubspec.yaml`.
   Folge für P82: die Version immer in `pubspec.yaml` heben, nie nur per
   `--build-name`.
4. **Kartennachweis als eigene Zeile** (seit dem 24.12.2026 klappt sie zu einem eigenen „i“ zusammen, E-753)**.** MapLibre zeigt nur
   einen Knopf „i“ mit Dialog, und der liegt unter der Tab-Leiste (E-248).
   Abschalten lässt er sich aus Dart nicht. Die eigene Zeile verdoppelt ihn
   nicht, sie zeigt, was er verbirgt. `© OpenMapTiles` steht mit, weil die
   TileJSON von OpenFreeMap es selbst nennt (gelesen am 22.12.2026).
5. **Lage des Nachweises.** Unteres `MediaQuery`-Padding plus 4, links 12. Das
   Padding ist auf der Karte die Höhe der Tab-Leiste (`Scaffold.extendBody`).
   Die Tippfläche ist 48 hoch, sichtbar ist nur die schmale Zeile; die Karten
   zum Ballon, die Jagd-Pille und die Standort-Karte liegen höher und
   verdecken sie nicht. Bei großer Schrift bricht die Zeile um, statt den
   Nachweis zu kürzen.
6. **Support-Mail mit Version.** Die Hilfe-Seite (`docs/legal/support.de.md`)
   fragt nach der Version; die Mail bringt sie schon mit. Mehr nicht: kein
   Gerät, kein Konto, nichts, was der Mensch nicht selbst sieht und löschen
   kann.

## 3. Tests

- `test/services/links/legal_links_test.dart`: Support-Mail, Adresse der
  OpenStreetMap-Seite, und keine Adresse auf der eigenen Website.
- `test/app/app_version_test.dart`: Version gleich `pubspec.yaml`.
- `test/features/profile/presentation/pages/imprint_page_test.dart`: Inhalt DE
  und EN, Zurück, Überschrift, Barrierefreiheit, 320 px mit doppelter Schrift.
- `test/features/profile/presentation/pages/profile_page_test.dart`, Gruppe
  „Pflichtangaben (P83)“: Einträge, Impressum hin und zurück, Mail DE und EN,
  Mail ohne Mailprogramm, Lizenzseite, Barrierefreiheit aufgeklappt.
- `test/features/discovery/presentation/widgets/map_attribution_test.dart` und
  ein Test in `map_page_test.dart`: Text DE und EN, Tipp, Meldung ohne Browser,
  Semantik als Link, Barrierefreiheit hell und dunkel, Umbruch statt Kürzen,
  Lage über der Leiste, Tipp trifft den Nachweis.
- `test/core/localization/app_strings_supplement_test.dart`, Gruppe „P83“: der
  Standort-Satz nennt beide Fälle und verspricht nichts Falsches.

## 4. Was offen bleibt

- Anschrift (J70, E-250) und eine Sperre vor dem Release-Build (P82).
- Wortlaut aller neuen Texte und der Hinweis im Creator (J84).
- Datenschutz, Bedingungen und Löschseite als Adressen (J81).
- Der Knopf „i“ am Gerät ansehen (E-248).
