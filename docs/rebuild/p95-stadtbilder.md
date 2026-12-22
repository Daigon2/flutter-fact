# P95 Stadtbilder mit der App

Stand 22.12.2026. Entscheidung J20 (Janek): die 16 Bilder der Stadt-Intros
kommen verkleinert mit der App, mit Bildnachweis, ohne Abruf bei Wikimedia.
Funde: E-239 behoben, neu E-265 bis E-268. Offene Fragen: J89 und J90. Kein neues
Paket, keine Migration.

## 1. Was gebaut ist

| Teil | Wo | Verhalten |
|---|---|---|
| Bilder | `assets/city/<slug>_<Karte>.jpg` | 16 JPEG, 1080 Pixel breit, zusammen 2,9 MB, angemeldet als Verzeichnis in `pubspec.yaml`. |
| Nachweise | `lib/features/city/application/city_pictures.dart` | Titel, Urheber, Bearbeiter, Lizenz, Fundstelle, Original bei Flickr, gewünschte Nachweiszeile, Hinweis auf Kennzeichen. |
| Karte | `CityIntroPicture` | `AssetImage` statt `NetworkImage`, auch beim Vorladen. Lässt sich ein Bild nicht lesen, bleibt der Verlauf. |
| Kurzer Nachweis | `CityPictureCreditBadge` | „Urheber · Lizenz“ auf dem Bild, Tippfläche ab 48 Pixeln, für Vorleser ein Knopf „Bildnachweis: …“. |
| Voller Nachweis | `CityPictureAttribution`, als Blatt | Titel, Urheber, Änderungen, Links zu Fundstelle und Lizenz über `LinkOpener`, nur auf Tipp. Geht kein Browser auf, steht die Adresse darunter. |
| Alle Nachweise | `CityPictureCreditsPage`, Route `/profile/image-credits` | Eintrag „Bildnachweise“ unter Rechtliches, nach Städten geordnet. |
| Lizenzseite | `lib/app/licenses/bundled_licenses.dart` | DM Sans, JetBrains Mono, Nunito (OFL) und three.js (MIT) stehen jetzt in Flutters Lizenzseite. |

Die Bilder zu München (Karte 5), Rom und Weimar sind durch gemeinfreie Bilder
ersetzt. Die übrigen 13 sind dieselben wie in der PWA.

## 2. Entscheidungen, die ich getroffen habe

1. **Die Nachweise pflegt die App von Hand.** Die PWA kennt weder Titel noch
   Fundstelle noch Lizenzadresse, und drei Bilder sind andere. Der Generator
   schreibt deshalb nur noch `pictureId: '<slug>_<Karte>'` an jede Karte mit
   Bild; Adresse und Kurznachweis der Quelle übernimmt er nicht mehr.
   `--check` bleibt grün. Bekommt die PWA eine Karte mit neuem Bild dazu, ist
   `city_pictures_test.dart` rot, bis Datei und Nachweis da sind. Tauscht die
   PWA nur das Bild einer Karte aus, merkt das niemand: hier gilt die App.
2. **Einfärben nur ohne „SA“.** Karten ohne eigenes Bild zeigen das Stadtbild im
   Ton der Karte. Für Bilder unter CC BY-SA (Wien, Regensburg, Nürnberg,
   Heidelberg, Bologna) bleibt es unverändert (`CityPictureLicense.allowsTint`).
   Angesehen in Hell und Dunkel für Wien und Regensburg: das ungefärbte Bild
   wirkt voller als der leere Verlauf, und der Text steht ohnehin darunter.
3. **Hinweis auf Änderungen.** „Ausschnitt, verkleinert“ steht überall. Auf
   eingefärbten Karten kommt „eingefärbt“ dazu, in der Liste „auf manchen Karten
   eingefärbt“.
4. **Autokennzeichen.** Auf München, Karte 3, waren bei 1080 Pixeln einige
   Kennzeichen zu erahnen. Sie sind unkenntlich gemacht, und der Nachweis sagt es
   (E-266).
5. **„Wikimedia Commons“ fehlt im kurzen Nachweis.** Schon ohne den Zusatz füllt
   das Schild bei doppelter Schrift auf 320 Pixeln fast die ganze Breite. Die
   Fundstelle steht einen Tipp weiter, als Link.
6. **Gemeinfrei ohne Lizenztext.** Für das Bild zu München, Karte 5, gibt es keine
   Lizenz, nur die Erklärung des Urhebers. Der Link führt zur Vorlage `PD-self`
   bei Commons, die diese Erklärung enthält.
7. **Kopfzeile geteilt.** Zurück-Knopf und Titel des Impressums liegen jetzt in
   `lib/core/widgets/page_back_header.dart`. Passt der Titel bei großer Schrift
   nicht daneben, rückt er in eine eigene Zeile.

## 3. Größe der App

Die 16 Dateien sind 2.935.520 Bytes groß. JPEG lässt sich kaum weiter packen,
also wächst das AAB um rund 2,9 MB. Bezogen auf die 78,6 MB aus
`docs/store/release-builds.md` sind das knapp 4 Prozent. Gerechnet, nicht gebaut.
Kein Bild darf über 320 KB liegen, das prüft ein Test.

## 4. Tests

- `test/features/city/application/city_pictures_test.dart`: jede Karte mit Bild
  hat Datei und Nachweis, nichts ist übrig, Lizenzadresse passt zum Kurznamen,
  kein Netzbild mehr unter `lib/features/city` und `lib/app/city`.
- `test/features/city/presentation/city_picture_credit_test.dart`: Bild aus dem
  Bundle, Vorladen, Einfärben, Verlauf ohne Datei, Kontrast auf den echten
  Bildern, Knopf, Blatt, Links, Englisch, 320 Pixel mit doppelter Schrift, die
  Seite im Profil.
- `test/app/licenses/bundled_licenses_test.dart`: vier Lizenztexte, jede
  Schriftfamilie aus `pubspec.yaml` ist dabei.
- Ergänzt: `city_intro_host_test.dart` (nach dem Nachweis steht die Einladung
  wieder da), `profile_page_test.dart`, `generate_curated_data_test.dart`.

Zwei Mutationsproben, beide rot: CC BY-SA 4.0 darf eingefärbt werden; die Datei
zu Rom fehlt.

## 5. Was offen bleibt

- Wortlaut der neuen Texte (J89) und das Motiv zu „Surfen mitten in der Stadt“
  (J90).
- Bilder zu Fakten (`hint_media`) lädt die Akte aus dem Netz, sobald der Server
  welche liefert. Heute liefert er keine. Vorher braucht es dort einen
  vollständigen Nachweis (E-268).
- Am Gerät nicht angesehen, nur gerendert. Die Links sind nicht im Browser
  geprüft.
