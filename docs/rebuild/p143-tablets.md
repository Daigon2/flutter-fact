# P143 Tablets

Stand 24.12.2026. Janek am selben Tag: Tablets nicht ausschließen, sondern anpassen. Gedacht ist vor allem an das Sofa:
herunterladen, stöbern, die Geschichte des Tages lesen.

**Kein echtes Tablet hat das bisher gesehen.** Alles ist im Testlauf mit echten Schriften gemessen und angesehen, ohne
echte Karte und ohne 3D-Figur. Was am Gerät zu prüfen bleibt, steht unten.

## Die Regel

Alles steht in `lib/core/theme/big_screen.dart`.

- **Tablet** heißt: die kürzeste Seite des Fensters hat mindestens 600 Punkte. Kein Handy kommt heran, auch quer nicht. Ein
  geteilter Bildschirm mit 400 oder 507 Punkten ist ein Handy, und genau so sieht er aus.
- **Schrift** ist dort 1,2-mal so groß. Das kommt zur Systemschrift und zu „Groß“ im Profil dazu, die Einstellung der Person
  zählt also weiter. Nur der Stadtname auf der Karte hört bei doppelter Größe auf zu wachsen, sonst läge er unter der
  Standortmeldung.
- **Spalte in der Mitte** (`PageColumn`): 640 zum Lesen, 760 für Listen und Kacheln. Bleibt an den Seiten weniger als 40
  frei, füllt die Seite alles. Innen ist auch `MediaQuery` so breit wie die Spalte, deshalb weiß keine Seite etwas von
  Tablets. Neben der Spalte lässt sich rollen, aber nichts antippen.
- **Karten unten, Tab-Leiste, Formulare:** höchstens 520.

### Warum nur die Schrift und kein Zoom

Ein Zoom über die ganze App wäre eine Zeile gewesen. Er verschiebt aber alles, was über der Karte an einem Ort liegt: Figur,
Ballons und Nachweis rechnen mit Bildschirmpunkten der nativen Karte. Knöpfe wachsen ohnehin mit ihrem Text, und jede Seite
ist schon bis 300 % Schrift geprüft.

## Was je Seite passiert

| Seite | Tablet |
|---|---|
| Karte | füllt alles. Hochkant steht die Karte unten in der Mitte, quer links neben der Figur (E-728) |
| Geschichte, Geschichte des Tages, Rätsel, Impressum, eigene Geschichten, Redaktion | Spalte 640 |
| Reisebuch, Spielen, Profil, Kiosk | Spalte 760, Medaillen zu dritt nebeneinander |
| Buchdeckel | so breit wie ein Buch, das hochkant steht. Breiter schnitte er die Türme ab |
| Buchseite | Spalte 640 |
| Blätter, Dialoge | höchstens 640 und 480, in der Mitte |
| Kurze Meldungen unten | 520, frei über der Tab-Leiste (`AppWindowTheme`, E-849). Handys wie bisher |
| Rundgang einrichten | Blatt 640 über der Karte |
| Geschichte schreiben | Karte beim Ort füllt alles, die übrigen Schritte Spalte 640 |
| Start, Anmelden, Stadt-Intro | Hintergrund füllt alles, Inhalt 520 |
| Rallye | nur die Hülle an den Routen, in der Rallye selbst ist nichts geändert |
| Damals und heute | unverändert, das Foto darf den Platz haben. Der Schalter ist aus |

## Drehen

Android gibt der App eine neue Größe, ohne sie neu zu bauen (`configChanges`). Rollstand, angetippte Antwort und die Antworten
beim Rundgang bleiben. Jeder Hauptbildschirm dreht sich im Test hin, zurück und in ein geteiltes Fenster. Dabei fielen zwei
Fehler auf, beide behoben: der Kartennachweis rechnete kurz mit neuer Breite und alter Lage der Pille (E-847), und bei
reduzierter Bewegung brach das Namensschild in der Vorschau den Aufbau ab (E-848).

## Tastatur und Maus

Mit der Tab-Taste kommt man auf jeder Seite an alles, was sich antippen lässt, Enter und Leertaste lösen aus (E-874). Drei
Bausteine in `lib/core/widgets/` machen das, keine Seite muss etwas davon wissen:

- `TapArea` statt eines nackten `GestureDetector` überall, wo ein Tipp etwas auslöst. Für Finger und Vorleser ist sie dasselbe.
- `FocusRing` liegt einmal über der App und rahmt ein, was gerade gewählt ist. Nur mit Tastatur: Nach einem Tipp ist er weg.
  Er lässt aus, was kein Finger trifft, etwa die Tabs dahinter, und rollt Gewähltes unter den Leisten hervor. Steht der Fokus
  noch in einem Tab, den man verlassen hat, fängt der nächste Druck auf der sichtbaren Seite an (P146).
- `FocusTrap` für Ebenen über der Seite, die keine eigene Route sind, etwa die Einführung.

`test/app/accessibility/keyboard_test.dart` geht jeden Hauptbildschirm mit der Tab-Taste durch und schlägt an, sobald etwas
Antippbares fehlt. Ballons weit weg und Haufen zeichnet die Karte selbst, sie bleiben der Maus und dem Finger. Nah am
eigenen Standort sind Ballons Widgets und erreichbar. Das Mausrad gibt
`MainActivity` direkt an Flutter, sonst schluckt es die WebView der Figur, auch in anderen Tabs (E-875).

Zum Nachsehen am Emulator: `adb shell input keyevent` zeigt den Rahmen nie, Android meldet die Tasten ohne Gerät. Es braucht
eine Tastatur über `uinput`. Das Mausrad geht mit `adb shell input mouse scroll <x> <y> --axis VSCROLL,-3`.

## Android und iOS

**Android.** Bisher war die App überall hochkant gesperrt, auf Tablets über eine Ausnahme, die mit targetSdk 37 endet. Jetzt
sperrt das Manifest weiter hochkant, und `MainActivity` hebt das ab 600 Punkten auf. Handys bleiben, wie sie waren. Ein
Klapphandy darf sich drehen, solange es aufgeklappt ist. Tablets sind im Manifest nicht ausgeschlossen, `supports-screens`
fehlt und wird nicht gebraucht.

**iOS bleibt unverändert.** `TARGETED_DEVICE_FAMILY = 1`: Auf dem iPad läuft die iPhone-Fassung im kleinen Fenster. Die
Drehrichtungen für das iPad stehen schon in der `Info.plist`, `UIRequiresFullScreen` fehlt, wie es für geteilte Fenster sein
muss. Eine iPad-Fassung hieße `1,2` an drei Stellen im Xcode-Projekt, dazu der Test „nur iPhone“ in
`test/app/release_config_test.dart`. Umkehren lässt sich das nach der Veröffentlichung nicht (J300).

**Bilder für die Stores** (aus dem Gedächtnis, vor dem Einreichen dort nachsehen):

- App Store: mit iPad-Fassung sind Bilder für 13 Zoll Pflicht (2064 × 2752 oder 2048 × 2732), ohne braucht es keine.
- Google Play: Bilder für 7 und 10 Zoll sind freiwillig. Ohne sie warnt Play auf Tablets, und die App wird dort seltener
  empfohlen (J302). Seit E-822 entstehen sie mit den anderen Store-Bildern, siehe `p100-store-bilder.md`.

## Die schwarze Figur (E-727)

Im Code ist keine Ursache klar zu sehen, deshalb ist nichts geändert. Die Seite der Figur ist durchsichtig, passt sich jeder
neuen Größe an und zeichnet weiter. Eine angehaltene Figur wäre leer und nicht schwarz. Übrig bleiben zwei Vermutungen:
Android legt beim Drehen die Fläche der WebView neu an und zeigt sie schwarz, oder die WebView verliert dabei ihren
Grafikkontext.

So lässt es sich am Emulator auseinanderhalten:

1. Pixel Tablet, API 36, Debug-Build. Karte öffnen und warten, bis die Figur steht.
2. Zehnmal drehen, dann `adb shell wm size 1600x2560` und `adb shell wm size reset`, dann geteilten Bildschirm auf und zu.
3. Wird sie schwarz: `chrome://inspect` am Rechner öffnen und in der Seite der Figur `FactAvatar.isReady()` aufrufen.
   - Antwortet niemand, ist der Prozess der Seite weg. `adb logcat` zeigt dann „Render process“.
   - `true`: im selben Fenster `document.querySelector('canvas').getContext('webgl2').isContextLost()` fragen. `true` heißt
     Kontext verloren. `false` heißt, die Seite zeichnet richtig und die Fläche von Android ist schuld.
4. Dasselbe einmal mit Software-Grafik (`emulator -gpu swiftshader_indirect`). Nur dort schwarz heißt: Fehler des Emulators.

Hilft in allen Fällen: die WebView nach einer neuen Fenstergröße einmal neu aufbauen. Das kostet die Figur etwa eine Sekunde,
deshalb erst bauen, wenn es auf einem echten Gerät vorkommt.

## Am echten Tablet prüfen

1. Figur und Standortknopf nach dem Drehen, nach dem Teilen und nach dem Zurückziehen des Teilers (E-682, E-727).
2. Karte unten quer: Die Figur bleibt frei, auch bei herangezoomter Karte.
3. Eine Geschichte lesen: Ist 1,2 die richtige Größe, auf dem Sofa und auf dem Tisch?
4. Am Rand neben der Seite rollen.
5. Schreiben mit offener Tastatur, quer: Feld und „Weiter“ bleiben erreichbar.
6. Tastatur und Maus: Tab-Taste durch Anmelden und Profil, Mausrad auf Karte und Listen.
7. Ein Klapphandy auf- und zuklappen, während eine Geschichte offen ist.

## Tests

`test/app/big_screen_test.dart` (alle Hauptbildschirme in sieben Fenstern, Karte unten, Drehen),
`test/core/widgets/page_column_test.dart`, `test/map/domain/map_card_room_test.dart`, `test/app/theme/app_text_scale_test.dart`,
`test/app/release_config_test.dart`. Dass Handys gleich bleiben, prüfen die drei mittleren mit Breiten von 320 bis 507. Dazu
waren 138 Bilder in 390 × 844, 400 × 800 und 507 × 1024 vorher und nachher Punkt für Punkt gleich.
