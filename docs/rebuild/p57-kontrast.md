# P57 Kontrast und Tippflächen

Stand 18.12.2026. Baut J45 (eigene Textfarben) und J46 (unsichtbare
48-Pixel-Tippflächen). Danach laufen auf allen sechs Hauptseiten und auf der
Registrierung alle vier Prüfungen aus `test/support/accessibility.dart`;
`guidelinesAwaitingDecision` ist leer.

## 1. Textfarben (J45)

Vier neue Tokens in `FactColors` (`lib/core/theme/colors.dart`). Flächen,
Knöpfe ohne Schrift, Punkte und Marker behalten die Markenfarben. Gemessen
mit `test/core/theme/text_contrast_test.dart` gegen `bg`, `surface` und
`surface2` beider Themes; WCAG verlangt 4,5 : 1.

| Rolle | alt | neu hell | Kontrast hell (bg / surface2) | neu dunkel | Kontrast dunkel (bg / surface2) |
|---|---|---|---|---|---|
| `ink3Text`, leise Schrift | `ink3` `#A08860` (3,1 / 2,9), dunkel `#706860` (3,5 / 3,0) | `#745E3E` | 5,7 / 5,3 | `#958C82` | 5,7 / 4,9 |
| `redText`, rote Schrift | `red` `#E8380D` (3,9 / 3,6) | `#C02E0A` | 5,3 / 4,9 | `#F2522A` | 5,4 / 4,7 |
| `goldText`, goldene Schrift | `goldDark` `#C49A0A` (2,4 / 2,3) | `#846500` | 5,1 / 4,7 | `#C49A0A` (wie bisher) | 7,2 / 6,2 |
| `redFill`, rote Fläche mit weißer Schrift | `red`, Weiß darauf 4,2 | `#DC360D` | Weiß 4,6 | `#DC360D` | Weiß 4,6 |

Abweichungen von den Werten aus J45, jeweils minimal:

- `ink3Text` hell `#745E3E` statt `#7A6440`: mit `#7A6440` maß der Titel der
  Registrierung auf seinem rötlich getönten Grund `#FADAC9` 4,3 : 1, und auf
  `surface3` 4,35. `#745E3E` besteht beide (4,7 und 4,75).
- `goldText` hell `#846500` statt `#8A6A00`: `#8A6A00` misst auf `surface2`
  4,3.
- Weiß auf Rot: kein größerer oder fetterer Text, sondern `redFill`, ein um
  wenige Prozent dunkleres Rot nur für Flächen, die weiße Schrift tragen
  (`PrimaryButton`, gewählter Wahlchip im Profil). Mit bloßem Auge kaum von
  `#E8380D` zu unterscheiden; größere Schrift hätte das Layout geändert.

Umgestellt sind alle Stellen, an denen diese Farben Schrift sind (rund 80):
Text-Stile, `foregroundColor` von Text- und Rahmenknöpfen, die aktive
Beschriftung der Tab-Leiste, Stempel der Daily, Hinweise und Symbole, die wie
Schrift gelesen werden (Chevron, Status-Glyphen der Jagd). Ränder, Füllungen,
Cursor, Schalter und Fortschrittsbalken behalten `red`, `ink3` und Gold.

Weitere Schriftfarben, die die Prüfung fand und die nicht über die Tokens
laufen:

| Stelle | alt | neu | Kontrast neu |
|---|---|---|---|
| Akte, leise Schrift (`FactDetailPalette.ink3`) | hell `#A08860`, dunkel Weiß 35 % | `#745E3E`, Weiß 50 % | 5,3 / 5,1 auf der Karte |
| Akte, Zitat-Hochziffer | `#E8380D` in beiden | wie `redText` je Helligkeit | 5,3 |
| Karte, Münzzahl der Coin-Pille, hell | `#F5C518` (1,6) | `#7A5C00`, das Gold der Level-Ziffer | über 6 |
| Reisebuch, Leerplatz „Nächste Stadt …“ | `rgba(255,200,120,0.3)` (2,2) | Alpha 0,65 | 5,4 |
| Registrierung, Zusatz „· OPTIONAL“ | Deckkraft 0,5 (2,0) | volle Farbe der Beschriftung | 5,7 |

## 2. Tippflächen (J46)

Sichtbar bleibt alles 44 Pixel groß, die Tippfläche misst 48.

| Element | Umsetzung | sichtbare Verschiebung |
|---|---|---|
| Standort-Knopf (Karte) | Rand oben und unten 2, links 4; der Abstand darüber wird um 2 kleiner | keine, Oberkante bleibt 148 |
| Zurück und Merken (Akte) | Rand 2 rundum, `Positioned` um 2 nach außen | keine |
| Wahlchips im Profil | Rand 2 rundum, Wrap-Abstand 6 auf 2 | Block 4 Pixel höher |
| E-Mail und Passwort (`AuthField`) | Innenabstand des Feldes 13 auf 14 | Box 2 Pixel höher |
| „ZEIGEN“, Link „Konto erstellen“ | Mindestfläche 48, Linkrand 13 auf 15 | keine |
| Benutzername (`UsernameField`) | Innenabstand ins Feld statt in die Box, 12 auf 14 | Box 4 Pixel höher |
| Stadtsuche (`CityPicker`) | Feld reicht 3,5 Pixel über die sichtbare Box | Abstände je 3,5 größer |
| „×“ der Stadtsuche | Mindestfläche 48, Zeichen bleibt rechts | keine |
| Link „Anmelden“ der Registrierung | Rand 15 oben und unten, Abstand darüber 26 auf 11 | Schrift 1 Pixel höher |

## 3. Die Kontrastprüfung misst jetzt die gesetzte Farbe

`textContrastGuideline` aus `flutter_test` liest auch die Schriftfarbe aus
einem Bildschirmfoto in logischer Auflösung. Mit den echten Schriften aus
`test/support/app_fonts.dart` sind Striche kleiner Schrift dort kaum ein
Pixel breit, und die Prüfung nimmt eine Mischung aus Schrift und Grund als
Schriftfarbe. Gemessen: `ink2` (`#5C4A30`, auf Creme 7,8 : 1) kam bei 14
Pixeln als 3,5 : 1 heraus, `ink3Text` bei 9 Pixeln als 3,1 : 1. Bestanden
hätte nur fast schwarze Schrift.

`test/support/text_contrast.dart` misst stattdessen, was WCAG verlangt: die
Farbe aus dem `TextStyle` (mit Alpha und `Opacity`-Vorfahren) gegen die
häufigste Farbe auf einem Rand 2 bis 3 Pixel um den Textkasten. Große Schrift
ab 18 Pixeln oder ab 14 Pixeln fett (ab `w700`, nicht nur genau `bold`).
Nicht geprüft werden Piktogramme ohne Buchstaben und Ziffern, Text verdeckter
Seiten und Text in Bedienelementen mit `enabled: false`. Geprüft wird jeder
sichtbare Text, nicht nur der mit Semantik.

Die Prüfung läuft auf allen Hauptseiten als `textContrast`. Einzelne
Teilbäume lassen sich mit `textAwaitingDecision` und Verweis auf eine Frage
ausnehmen; die übrige Seite wird weiter geprüft.

Nebenbei: die Kontrastprüfung braucht echte Asynchronität. Liegt die Karte
unter dem Profil, kommt dann deren Plattformansicht-Anfrage an und wirft ohne
Gegenstelle `MissingPluginException`, mit der Prüfung aus `flutter_test`
genauso. `holdPlatformViews(tester)` vor dem ersten `pump` fängt das ab.

## 4. Offen: J47

Weiße und goldene Schrift auf farbigen Markenflächen besteht nicht und lässt
sich nicht über eine Textfarbe lösen, ohne die Fläche zu ändern: die
Kopfkarte des Reisebuchs (orangeroter Verlauf, bis 2,0 : 1), die Buchrücken
(Bandnummer und Zähler in halbtransparentem Weiß, und auf den hellen
Städtefarben wie Gelb wäre auch volles Weiß zu blass) und die Ortszeile auf
dem Bild der Akte (Weiß 40 %). Diese drei Teilbäume sind in ihren Tests mit
`textAwaitingDecision` und Verweis auf J47 ausgenommen.

## Gates

Siehe Abschlussbericht des Pakets; Golden-Tests gibt es im Repository nicht,
es musste keiner angepasst werden.
