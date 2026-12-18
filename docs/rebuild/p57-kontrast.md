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

Die Prüfung läuft auf allen Hauptseiten als `textContrast`. Bis P58 ließen
sich einzelne Teilbäume mit `textAwaitingDecision` ausnehmen; seit J47 gebaut
ist, gibt es keine Ausnahme mehr, und der Mechanismus ist entfernt.

Nebenbei: die Kontrastprüfung braucht echte Asynchronität. Liegt die Karte
unter dem Profil, kommt dann deren Plattformansicht-Anfrage an und wirft ohne
Gegenstelle `MissingPluginException`, mit der Prüfung aus `flutter_test`
genauso. `holdPlatformViews(tester)` vor dem ersten `pump` fängt das ab.

## 4. P58: Schrift auf farbigen Markenflächen (J47)

Gebaut am 18.12.2026 nach J47, Möglichkeit 1. Vorher waren drei Teilbäume
mit `textAwaitingDecision` aus der Prüfung genommen: Kopfkarte des
Reisebuchs (orangeroter Verlauf, bis 2,0 : 1), Buchrücken (Bandnummer und
Zähler in halbtransparentem Weiß) und die Ortszeile auf dem Bild der Akte
(Weiß 40 %). Jetzt prüfen Reisebuch und Akte vollständig, im hellen und im
dunklen Theme; der Mechanismus ist aus `test/support/accessibility.dart` und
`text_contrast.dart` entfernt.

### Kopfkarte des Reisebuchs

| Teil | alt | neu | Kontrast neu |
|---|---|---|---|
| Verlauf | `#FF8A55`, `#E8380D` (55 %), `#B82707` | `#B8300A` nach `#8E1E05` | Weiß 6,1 bis 9,0 |
| Weiß auf Chip und Rang-Pille (Weiß 0x29 darüber) | 2,3 bis 4,2 | unverändert | 4,6 bis 6,3 |
| Zahlen in Titel und Chips | Gold `#FFE066` | Weiß | wie oben |
| Kopfzeile „MEIN REISEBUCH“ | Weiß 65 % | Weiß deckend | 6,1 bis 9,0 |

J47 schlug `#C0340C` als Anfang vor. Auf der Fläche reicht das (5,6), aber
die Chips legen Weiß 0x29 darüber, und ihre 11-Pixel-Schrift kam dort auf
4,3 : 1. `#B8300A` ist der kleinste Schritt dunkler, der auch dort besteht.
Der Verlauf hat zwei Stützstellen statt drei; ein Mittelwert zwischen zwei
Roten ist an keiner Stelle heller als der Anfang. Die Emoji der Chips bleiben,
wie sie sind.

### Buchrücken

`librarySpineInkOn` (`lib/features/collection/presentation/library_spine_ink.dart`)
wählt je Grundfarbe Weiß oder Dunkel `#1A1208` (das Dunkel des Goldbands),
was den höheren Kontrast gibt. Zähler und Bandnummer sind deckend, der
blassere `/gesamt`-Teil der Quelle entfällt. Bei dunkler Schrift wird die
Zählerplatte hell (Weiß 0x38 statt Schwarz 0x38) und der Titelschatten fällt
weg. Unit-Test über alle zwölf Städte und die Vorgabe, dazu je ein
Widget-Test mit der Kontrastprüfung.

| Stadt | Grundfarbe | Schrift | Kontrast Rücken | Kontrast Zählerplatte |
|---|---|---|---|---|
| München | `#1E5FAD` | Weiß | 6,4 | 8,9 |
| Rom | `#B04A18` | Weiß | 5,5 | 7,8 |
| Regensburg | `#B03018` | Weiß | 6,4 | 9,0 |
| Passau | `#1A7C6A` | Weiß | 5,1 | 7,3 |
| Weimar | `#9A7C10` | Dunkel `#1A1208` | 4,6 (Weiß wäre 4,0) | 6,6 |
| Piran | `#1F6FA0` | Weiß | 5,5 | 7,8 |
| Göttingen | `#6B3FA0` | Weiß | 7,4 | 9,9 |
| Bologna | `#A3352B` | Weiß | 6,8 | 9,4 |
| Salzburg | `#2E7D4F` | Weiß | 5,1 | 7,3 |
| Heidelberg | `#8C3A4E` | Weiß | 7,4 | 10,0 |
| Nürnberg | `#7A5230` | Weiß | 6,8 | 9,4 |
| Wien | `#9E1B32` | Weiß | 7,9 | 10,6 |
| Vorgabe | `#5C4A30` | Weiß | 8,5 | 11,0 |

Vorher: Weiß 55 % auf diesen Farben 2,7 bis 3,9.

J47 nannte als Sorge die hellen Farben Gelb `#F5C518`, Grün `#34D399` und
Hellblau `#38BDF8`. Das sind die `colorLt` der Paletten, die nur am rechten
Rand des Rückens (86 bis 100 %) stehen. Die Schrift steht mittig auf `color`,
und dort ist nur Weimar zu hell für Weiß. Mit der abgedunkelten Platte der
Quelle käme dunkle Schrift auf Weimar nur auf 3,1, deshalb die helle Platte.

### Ortszeile auf dem Bild der Akte

| | alt | neu |
|---|---|---|
| Schrift | Weiß 40 % | Weiß deckend, Schatten Schwarz 50 %, Unschärfe 2 |
| Grund | Bild oder Verlauf direkt | Unterlage Schwarz 55 % (`0x8C000000`), Rand 6 × 4, Ecken 3 |
| Kontrast im schlechtesten Fall | 2,2 | 4,7 über reinem Weiß |

Die Zeile steht 72 Pixel über dem unteren Rand und damit mitten in der
140 Pixel hohen Aufblendung zum Seitengrund. Im hellen Theme mischt sich dort
knapp die Hälfte Creme in das Bild; deckendes Weiß mit Schatten allein reicht
darauf nicht (auf den Vorgabefarben gerechnet etwa 3,9), und unter einem Foto
kann jede Farbe liegen. Gemessen wird deshalb gegen den schlechtesten Grund,
reines Weiß. Die Unterlage reicht nur so weit wie die Schrift, und die
Schrift steht an derselben Stelle wie vorher: der Rand geht von den
Abständen der Quelle ab. Im dunklen Theme ist der Grund dunkler, der
Kontrast also höher.

## Gates

Siehe Abschlussbericht des Pakets; Golden-Tests gibt es im Repository nicht,
es musste keiner angepasst werden.
