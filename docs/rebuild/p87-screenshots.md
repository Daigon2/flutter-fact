# P87 Screenshots für beide Stores

Stand 22.12.2026. Acht Bildschirme je Sprache für Google Play und den App Store,
dazu Googles Feature-Grafik. Alles entsteht mit einem Befehl aus der echten App.
Funde: E-269 behoben, E-270 bis E-272 offen. Fragen: J91 und J92.

**Diese Bilder sind vorläufig.** Sobald der neue Server mit echten Inhalten läuft
(T0), werden sie neu aufgenommen. Bis dahin stehen Beispielgeschichten darin.
Der Satz für den App Store kommt vom Android-Emulator und gehört vor dem
Einreichen auf ein iPhone oder in den iOS-Simulator, siehe Abschnitt 5.

## 1. Der Befehl

```
dart run tool/store_screenshots.dart
```

Vorher muss ein Android-Emulator laufen (hier `Pixel_8`, Start in
`p46-emulator.md`), mit Netz, weil die Karte ihre Kacheln lädt. Auf Janeks
Rechner braucht der Build zusätzlich
`JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\gtmp`. Den Kurzpfad zum
Android-SDK setzt das Werkzeug unter Windows selbst.

Schalter: `--only=google-play/de` erzeugt nur Bilder, deren Pfad den Text
enthält, `--skip-build` nimmt die letzte App, `--device=emulator-5556` wählt einen
anderen Emulator. Ein echtes Handy lehnt das Werkzeug ab, denn es ändert
Auflösung und Dichte. Am Ende stellt es beides zurück. Wer es mittendrin
abbricht, tippt `adb shell wm size reset` und `adb shell wm density reset`.
Danach ist die Bilder-App unter `com.factguide.app` installiert; wer dort eine
eigene Testversion hatte, spielt sie neu auf. Meldet die Installation
`INSTALL_FAILED_INSUFFICIENT_STORAGE` (hier nach fünf Läufen passiert), hilft
`adb uninstall com.factguide.app`; das löscht auch deren Daten auf dem Emulator.

| Teil | Wo |
|---|---|
| Werkzeug: baut, stellt Größen ein, nimmt auf, schreibt PNG ohne Alpha | `tool/store_screenshots.dart` |
| Startpunkt der Bilder-App | `test/store_screenshots/store_main.dart` |
| Szenen: öffnen, tippen, scrollen | `test/store_screenshots/store_scenes.dart` |
| Spielstand und Ersatz für Server und Ortung | `test/store_screenshots/store_fixture.dart` |
| Geschichten, Rätsel, Tagesfrage | `test/store_screenshots/store_stories.dart` |
| Feature-Grafik | `test/store_screenshots/store_feature_graphic.dart` |

Die Bilder liegen unter `docs/store/screenshots/<Store>/<Sprache>/`. Im Repo ist
nur der Satz für Google Play. Beide zusammen wären über 8 MB groß, und der Satz
für Apple wird ohnehin ersetzt; `.gitignore` hält ihn draußen, der Befehl erzeugt
ihn neu.

## 2. Regeln der Stores

Gelesen am 22.12.2026.

**Google Play**
(<https://support.google.com/googleplay/android-developer/answer/9866151?hl=en>)

- 2 bis 8 Bilder je Gerätetyp, JPEG oder PNG mit 24 Bit ohne Alpha, höchstens
  8 MB, jede Seite 320 bis 3840 Pixel, lange Seite höchstens 2,3-mal die kurze.
- Für große Empfehlungsflächen mindestens 4 Bilder ab 1080 Pixeln, im Hochformat
  9:16 ab 1080×1920. Daran halten sich unsere: **1080×1920, acht Stück**.
- Die App selbst zeigen, keine Geräterahmen, nichts über Rang, Preis oder
  „Jetzt laden“. Text auf dem Bild nur, wenn nötig, und auf höchstens 20 Prozent
  der Fläche. Alternativtext bis 140 Zeichen.
- Feature-Grafik ist Pflicht: **1024×500**, JPEG oder PNG mit 24 Bit ohne Alpha.
  Wichtiges in die Mitte, das App-Icon nicht wiederholen.

**App Store**
(<https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/>,
<https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots/>)

- 1 bis 10 Bilder je Gerätegröße und Sprache, JPEG oder PNG, ohne Transparenz.
- Es reicht die größte Größe, Apple rechnet die kleineren herunter: iPhone mit
  Dynamic Island (groß), 1260×2736, 1290×2796 oder **1320×2868**. Wir nehmen die
  letzte.
- iPad-Bilder nur für Apps, die auf dem iPad laufen. FACT ist nur für das iPhone.
- Ab April 2027 verlangt Apple Bilder für das iPhone Duo (1398×2034 und
  2007×2853) von Apps, die mit dem iOS-SDK 27.1 oder neuer gebaut sind.
- Nach der ersten Freigabe lassen sich Bilder nur mit einer neuen Version ändern.
- Richtlinien 2.3.3, 2.3.8 bis 2.3.10
  (<https://developer.apple.com/app-store/review/guidelines/>): die App in
  Benutzung zeigen, erfundene statt echter Kontodaten, keine Bilder anderer
  Mobilplattformen.

## 3. Was zu sehen ist

Auf den Bildern steht kein zusätzlicher Text (J91). Der Spielstand ist erfunden
und passt in sich zusammen: sechs gesammelte Geschichten geben 60 Punkte, 40 von
300 Münzen sind ausgegeben. Alle Spielernamen sind erfunden.

| Datei | Bildschirm | Alternativtext Deutsch | Alternativtext Englisch |
|---|---|---|---|
| `01-karte` | Karte | Karte der Münchner Altstadt mit Spielfigur und Ballons an den Orten, zu denen es eine Geschichte gibt | Map of Munich’s old town with the player figure and balloons at the places that have a story |
| `02-geschichte` | Akte vor Ort | Geschichte über die Alte Pinakothek mit Quellen und dem Knopf zum Sammeln | Story about the Alte Pinakothek with its sources and the button to collect it |
| `03-reisebuch` | Reisebuch | Reisebuch mit sechs Geschichten und einem Bücherregal, in dem der Band München steht | Travel book with six stories and a bookshelf holding the Munich volume |
| `04-raetsel` | Rätsel | Rätsel zur Frauenkirche: Welcher Turm ist höher? Drei Antworten stehen zur Wahl | Puzzle about the Frauenkirche: which tower is taller? Three answers to choose from |
| `05-schnitzeljagd` | Spielen | Start einer Schnitzeljagd in München mit drei Schwierigkeitsstufen | Setting up a scavenger hunt in Munich with three levels of difficulty |
| `06-tagesgeschichte` | Geschichte des Tages | Geschichte des Tages, richtig beantwortet: Der Chinesische Turm hat ein Vorbild in London | Story of the day, answered correctly: the Chinese Tower was modelled on one in London |
| `07-stadt` | Stadt-Intro | Einführung zu München mit einem Blick über die Dächer auf die Frauenkirche | Introduction to Munich with a view across the roofs to the Frauenkirche |
| `08-rangliste` | Rangliste im Profil | Rangliste der Woche, das eigene Konto steht auf Platz vier | This week’s ranking with your own account in fourth place |
| `feature-grafik` | nur Google | Geschichten über die Orte um dich herum. Bunte Ballons wie auf der Karte | Stories about the places around you. Colourful balloons like the ones on the map |

Die Karte ist die echte MapLibre-Ansicht mit sichtbarem Nachweis „©
OpenStreetMap-Mitwirkende · OpenFreeMap · © OpenMapTiles“. Das Stadtfoto zeigt
seinen Nachweis „Andrew Parlette · CC BY 2.0“. Bilder unter CC BY-SA kommen nicht
vor. Die Feature-Grafik besteht aus den Ballons der Karte und dem Satz vom
Startbildschirm (`splash.pitch`).

## 4. Belege für die Geschichten

Alle Seiten gelesen am 22.12.2026. Jede Aussage auf den Bildern steht in zwei
Quellen; was nur eine hatte oder strittig ist, fehlt im Text.

| Geschichte | Quellen |
|---|---|
| Alte Pinakothek: im Krieg schwer beschädigt, bis 1957 von Hans Döllgast mit unverputzten Ziegeln geschlossen | <https://www.muenchen.de/alte-pinakothek>, <https://de.wikipedia.org/wiki/Alte_Pinakothek>, <https://de.wikipedia.org/wiki/Hans_D%C3%B6llgast> |
| Chinesischer Turm: Vorbild ist die doppelt so hohe Pagode in Kew Gardens, mehrmals abgebrannt, seit 1952 wieder da | <https://www.muenchen.de/sehenswuerdigkeiten/top-sehenswuerdigkeiten/chinesischer-turm>, <https://de.wikipedia.org/wiki/Chinesischer_Turm_(M%C3%BCnchen)> |
| Glockenspiel: Ritterturnier zur Hochzeit von 1568, der Bayer gewinnt, 43 Glocken | <https://www.muenchen.de/sehenswuerdigkeiten/glockenspiel>, <https://de.wikipedia.org/wiki/Neues_Rathaus_(M%C3%BCnchen)> |
| Frauenkirche: Nordturm 98,57 m, Südturm 98,45 m, Hauben um 1525 | <https://www.muenchen.de/sehenswuerdigkeiten/top-sehenswuerdigkeiten/frauenkirche>, <https://de.wikipedia.org/wiki/Frauenkirche_(M%C3%BCnchen)> |
| Siegestor: Inschrift auf der Südseite seit dem Wiederaufbau | <https://www.muenchen.de/sehenswuerdigkeiten/siegestor>, <https://de.wikipedia.org/wiki/Siegestor> |
| Viktualienmarkt: am 2. Mai 1807 verlegt, weil es auf dem heutigen Marienplatz zu eng war | <https://www.muenchen.de/sehenswuerdigkeiten/top-sehenswuerdigkeiten/viktualienmarkt>, <https://de.wikipedia.org/wiki/Viktualienmarkt> |
| Friedensengel: Nike nach antikem Vorbild, 1899 eingeweiht, 38 m | <https://www.muenchen.de/sehenswuerdigkeiten/aussichtspunkte/friedensengel>, <https://de.wikipedia.org/wiki/Friedensengel_(M%C3%BCnchen)> |
| Müller’sches Volksbad: 1901 eröffnet, ermöglicht von Karl Müller für Leute ohne Geld | <https://www.swm.de/baeder/muellersches-volksbad>, <https://de.wikipedia.org/wiki/M%C3%BCllersches_Volksbad> |
| Alter Peter: älteste Pfarrkirche der Stadt, rund 300 Stufen, Blick zu den Alpen | Seite zum Viktualienmarkt auf muenchen.de (oben), <https://de.wikipedia.org/wiki/St._Peter_(M%C3%BCnchen)>; die genaue Zahl 306 steht nur bei Wikipedia und ist auf keinem Bild zu lesen |

Der Text der Stadtkarte kommt aus der App. Geprüft an
<https://de.wikipedia.org/wiki/M%C3%BCnchen>,
<https://en.wikipedia.org/wiki/Munich> und
<https://stadt.muenchen.de/infos/stadtgeschichte.html>: Einwohner, Rang unter den
deutschen Städten, Wittelsbacher von 1180 bis 1918, Sitz von BMW und Siemens. Für
„gegründet 1158“ gilt eine Einschränkung: das Jahr ist die erste urkundliche
Erwähnung. Die Stadt feiert danach ihren Geburtstag
(<https://www.muenchen.de/veranstaltungen/stadtgruendungsfest>), ob sie älter ist,
weiß niemand. Siehe J92.

Die beiden Beispiele aus dem Store-Text waren Kandidaten. Die Alte Pinakothek ist
dabei, Lenin in Schwabing nicht.

## 5. Entscheidungen, die ich getroffen habe

1. **Emulator statt Widget-Test.** `flutter test` kennt keine Emoji-Schrift, und
   FACT zeigt Emojis auf Ballons, Rätseln und Medaillen. Dort stünden Kästchen.
   Dazu ist die Karte eine native Ansicht. Auf dem Emulator ist beides echt,
   auch die Spielfigur.
2. **Der Satz für Apple ist ein Platzhalter.** Größe, freie Ränder und Inhalt
   stimmen, aber Emojis und Schriftkanten sind die von Android. Apple will keine
   Bilder anderer Plattformen sehen. Die App ist noch nie für iOS gebaut worden,
   deshalb geht es heute nicht besser. Beim ersten Build am Mac: dieselbe
   Startdatei im Simulator „iPhone 17 Pro Max“ öffnen (Startroute wie in
   `store_main.dart` beschrieben) und mit `xcrun simctl io booted screenshot`
   aufnehmen. **Dieser Weg ist nicht ausprobiert.** Danach Alpha entfernen und mit
   `test/tool/store_screenshots_test.dart` prüfen.
3. **Oben kein Statusbalken.** Uhrzeit, Akku und Netz sind ausgeblendet, der
   Platz dafür bleibt leer. Google will die Leiste aufgeräumt.
4. **Die Figur steht am Viktualienmarkt, nicht auf dem Marienplatz.** Dort liegt
   auf unserer Karte ein Gebäude, das es nicht gibt (E-270).
5. **Der nahe Ballon wird angehalten.** Er dreht sich in der App wie eine Münze
   und wäre auf manchen Aufnahmen nur als Strich zu sehen. Die Bilder-App wartet
   die Karte ab und hält die Zeit an, sobald er nach vorn zeigt.
6. **PNG selbst geschrieben.** `screencap` liefert immer einen Alphakanal, und das
   Paket `image` ist keine direkte Abhängigkeit. Der Schreiber steht im Werkzeug
   und ist gegen den Decoder von Flutter getestet.

## 6. Tests

- `test/store_screenshots/store_scenes_test.dart`: jede Szene öffnet sich in
  beiden Sprachen und beiden Größen ohne Überlauf, alle Texte gibt es doppelt,
  Werkzeug und Szenen kennen dieselben Namen. Läuft in etwa sieben Sekunden ohne
  Emulator.
- `test/tool/store_screenshots_test.dart`: PNG hin und zurück, Ausschnitt,
  Store-Regeln als Zahlen, und die fertigen Dateien selbst (vollständig, exakt
  groß, 24 Bit ohne Alpha, unter 8 MB). Fehlt der Satz für Apple, wird nur dieser
  eine Test übersprungen.

Alle 34 Bilder sind angesehen, in beiden Sprachen; der Satz für Apple und ein Teil
des Satzes für Google verkleinert nebeneinander. Lange Seiten laufen unten aus dem
Bild, wie beim Scrollen. Unschön ist das an einer Stelle: `app-store/en/06`
schneidet die Beschriftung unter den drei Zahlen an. Das Bild wird für Apple
ohnehin neu aufgenommen, dann ein Stück weiter scrollen. Nicht geprüft: ob die
Stores die Dateien annehmen, denn hochgeladen wurde nichts.

## 7. Was noch zu tun ist

- Nach T0 mit echten Inhalten neu aufnehmen. Dann entscheidet sich auch, ob die
  Akte ein Foto zeigt; heute steht oben nur ein Farbverlauf.
- Den Satz für Apple am Mac neu aufnehmen.
- J91 (Text auf den Bildern) und J92 (Stadtkarte München).
- E-270 (Gebäude auf dem Marienplatz), E-271 (Ballons bewegen sich trotz
  reduzierter Bewegung), E-272 (zwei Sätze der Stadt-Einführung).
