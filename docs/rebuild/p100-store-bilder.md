# P100 Store-Bilder mit Text

Stand 24.12.2026. Fünf zusammenhängende Bilder je Reihe, in Deutsch und Englisch,
für Google Play (1080×1920) und den App Store (1320×2868), seit E-822 auch für
Tablets bei Google Play: 7 Zoll (1080×1920) und 10 Zoll (1440×2560). Janek hat am 22.12.2026
die **helle** Reihe für die Stores gewählt, die dunkle bleibt fertig in Reserve
(J91). Texte, Reihenfolge und Übergänge sind von ihm angenommen.

## 1. Der Befehl

```
dart run tool/store_screenshots.dart --rows --map=<Ordner mit den Karten> --out=<Ordner außerhalb des Repos> --photo=<Ordner mit dem Foto>
```

Das nimmt 24 Bildschirme auf und setzt daraus 80 Bilder zusammen, dazu je Reihe
und Sprache ein Übersichtsblatt für Handys und eins für Tablets.

**Ohne Emulator, seit E-822.** `tool/store_capture.dart` zeichnet die App im
Testlauf mit den echten Schriften. Nur die Karte und die Figur kann der Testlauf
nicht, beide sind native Ansichten. Dafür liegen in `--map` fünf Aufnahmen vom
Emulator, alle vom 24.12.2026 (P145). Keine davon liegt im Repo:

| Datei | Was sie zeigt |
|---|---|
| `roh-handy.png` (1080×2340) | die Karte fürs Handy, Figur auf dem Marienplatz |
| `roh-tablet.png` (1600×2560) | dieselbe Stelle auf dem Tablet, daraus entstehen beide Tabletbilder |
| `hilfe-nord.png` (1600×2560) | Tablet hochkant, ein Stück weiter nördlich |
| `hilfe-quer.png` (2560×1600) | Tablet quer |
| `hilfe-ost.png` (1080×2400) | Handy, weiter östlich am Alten Rathaus |

`karten.py` schneidet Ballons, Stiele und alte Bedienung heraus, die Figur bleibt
stehen. In die Lücken kommt echte Karte aus den anderen Aufnahmen, gerade gerückt
und in der Farbe angeglichen. Neun kleine Stellen auf dem Tablet zeigt keine
Aufnahme, sie sind aus geraden Flächen nachgemalt (`MALEN`). Schmale Reste folgen
den Kanten daneben. Nur unter der Leiste der App ist die Karte verwischt, dort
liegt die neue Leiste darüber.

Alle Zahlen in `karten.py` gelten für genau diese fünf Aufnahmen. Wer die Karte
neu aufnimmt, misst sie neu, prüft das Ergebnis in voller Größe und zieht in
`szene.js` die Fußpunkte der Ballons und den Weg nach. Am einfachsten wird es,
wenn die Ballons beim Aufnehmen schon fehlen.

Ohne `--map` kommen die acht Bildschirme der Handys vom Emulator, wie früher,
Umgebung wie in `p87-screenshots.md`, Abschnitt 1. Dann entstehen keine neuen
Bilder für Tablets.

| Schalter | Wirkung |
|---|---|
| `--map` | Ordner mit den fünf Aufnahmen der Karte, siehe oben |
| `--photo` | Ordner mit `stadt.png` und `turm.png`. Ohne ihn entsteht nur die helle Reihe |
| `--skip-capture` | nimmt die Aufnahmen, die schon in `--out` liegen, und braucht keinen Emulator |
| `--skip-build` | nimmt die zuletzt gebaute App. Nur sinnvoll, wenn das die Bilder-App der Reihen war |
| `--only=01-karte` | nimmt nur Bilder neu auf, deren Pfad das enthält, zusammengesetzt wird immer alles |

Der Rechner braucht Microsoft Edge und Python mit Pillow, für `--map` dazu
`opencv-python` und Windows (dort kommt die Ersatzschrift für fehlende Zeichen her).
Die Emoji-Schrift von früher entfällt.

**Zeichen und Farben kommen aus der App.** `zeichen.dart` schreibt bei jedem Lauf
Symbole, Farben und Münze aus `FactCategory` und `AppSymbols` nach
`<out>/teile/zeichen.js`, und `szene.js` malt daraus. Ändert sich ein Symbol,
ändert es sich auf den Bildern mit. Vier Werte stehen in `zeichen.dart` ein
zweites Mal, weil das Werkzeug kein Flutter laden kann: Größe im Ballon, Farben
der Münze, die drei Knopftexte und der Kartennachweis. `test/tool/store_symbols_test.dart` vergleicht
sie mit der App.

| Teil | Wo |
|---|---|
| Aufnahmen und Ablauf | `tool/store_screenshots.dart` |
| Bilder-App mit mehr Ballons und Städten | `tool/store_mockup_main.dart` |
| Aufnahme im Testlauf | `tool/store_capture.dart` |
| Karte von alten Ballons befreien | `tool/store_bilder/karten.py` |
| Zeichen und Farben der App | `tool/store_bilder/zeichen.dart` |
| Anordnung, Texte, Farben | `tool/store_bilder/szene.js` und `szene.css` |
| Stadt und Türme der hellen Reihe | `tool/store_bilder/karte.js` |
| Rendern, Schneiden, Übersicht | `tool/store_bilder/bauen.py` |
| Nachmessen der Geräte | `tool/store_bilder/messen.py` (braucht `opencv-python`) |

Figur, Schriften und `three.min.js` kommen aus `assets/`.

## 2. Warum die Handys zu breit waren

Die Aufnahmen waren 16:9, und der Rahmen rechnete seine Höhe aus demselben
Verhältnis. Ein Handy war damit nur 1,73-mal so hoch wie breit. Heutige Geräte
liegen bei etwa 2,1. Jetzt gibt es ein eigenes Ziel `mockup` mit 1080×2340
(19,5 zu 9), und der Rahmen folgt der Aufnahme. Was nicht ins Bild passt, läuft
unten hinaus.

`messen.py` sucht die Aufnahme im fertigen Bild wieder und bestimmt Breite und
Höhe getrennt. In allen 32 Bildern mit Handy kommt heraus: Bildschirm 1 zu
2,17, Handy mit Rahmen 1 zu 2,10 (Google) und 2,11 (Apple). Auf Bild 1 ist vom Handy nur die Kante zu
sehen. Es ist dasselbe wie auf Bild 2.

Seit E-822 misst es die Tablets mit: 64 Bilder, keins gestaucht, der Bildschirm
der Tablets überall 1 zu 1,60.

## 3. Was auf den Bildern steht

| Bild | Deutsch | Englisch |
|---|---|---|
| `01-auftakt` | Man sieht nur, was man weiß. Ein Stadtführer zum Spielen | You only see what you know. A city guide you can play |
| `02-karte` | Unter jedem Ballon ist was passiert. | There’s a story under every balloon. |
| `03-geschichte` | Lesen geht nur vor Ort. | To read it, go there. |
| `04-raetsel` | Manche Orte fragen zurück. | Some places ask questions. |
| `05-reisebuch` | Für jede Stadt ein Band im Regal. | A volume for every city on your shelf. |
| `04-tagesgeschichte`, nur Tablet | Jeden Morgen eine neue Geschichte. | A new story every morning. |

Die englischen Titel sind neu und noch nicht von Janek gelesen. Knopf und Aufgabe
stehen so in der App (`fact.collect`, `puzzle.task`, `daily.fmt.truefalse`).
Der Titel zur Tagesgeschichte ist der Satz der App aus `daily.circle.intro`,
gekürzt. Janek hat ihn noch nicht gelesen (J309).

**Echt aufgenommen** sind die vier Bildschirme. **Nachgezeichnet**, damit sie groß
scharf bleiben: Ballons, Entfernung, Sammelknopf, Aufgabe, Münzen und der
Buchrücken von München. Die Ballons auf der Karte stehen an den Stellen, an denen
die App sie zeigt. Weiter entfernte blendet die App blasser ein, auf dem Bild sind
sie kräftig und größer. Die Ballons außerhalb des Handys und die Stadt dahinter
sind Dekoration und keine echte Geografie.

**Der Spielstand ist erfunden**, wie in P87, und passt in sich zusammen: 20
Geschichten in fünf Städten. Die Geschichten und ihre Quellen sind die aus P87.
Die zusätzlichen Orte auf der Karte (Bayerischer Hof, Fünf Höfe, Literaturhaus)
kommen mit Lage und Kategorie aus den Beispieldaten des
Projekts, ihr Text ist nirgends zu lesen.

**Die Karte ist seit E-866 von heute.** Die Figur steht auf Handy und Tablet auf
dem Marienplatz und so tief im Bild, wie die App sie jetzt setzt. Der nächste
Ballon ist das Rathaus, 63 m entfernt. Die Pille mit der Entfernung sitzt auf den
Handys und dem großen Tablet etwas höher als in der App, sonst wäre sie
abgeschnitten oder läge auf der Leiste.

Auf dem Tablet stehen die Türme bei „Jeden Morgen“ tiefer, damit alle Knöpfe frei
sind. Das Gerät mit 7 Zoll ist dort etwas kleiner als auf den anderen Bildern,
sonst wären von den Türmen nur die Spitzen übrig.

**Zu entscheiden:** Im Regal stehen München, Regensburg, Passau, Weimar und
Göttingen. Die App bringt für alle fünf Farben und Einführung mit, zum Start ist
aber nur München live. Wer das Bild sieht, erwartet die anderen Städte. Sind sie
beim Einreichen noch nicht da, gehört die Liste `_otherCities` in
`tool/store_mockup_main.dart` gekürzt und das Bild neu gebaut. Die Zahlen auf den
Rücken sind ebenfalls erfunden.

## 4. App Store

- Kein Statusbalken und keine Android-Leiste: die Aufnahmen laufen im Vollbild,
  das Handy im Bild ist ein schlichter Rahmen ohne Marke.
- Das hohe Format ist neu angeordnet und nicht gestreckt. Die Handys sind größer,
  Stadt und Figur stehen tiefer, die Stadt ist nach unten weitergerendert.
- Emojis gibt es in den Bildern nicht mehr. Die Karte stammt aber von Android, und
  Apple will keine Bilder anderer Plattformen. Vor dem Einreichen gehören die vier Aufnahmen
  deshalb vom iPhone oder aus dem iOS-Simulator nach `<out>/quelle/{de,en}/`,
  1080×2340 groß, danach derselbe Befehl mit `--skip-capture`. **Nicht
  ausprobiert**, dafür fehlt der Mac.

- Bilder fürs iPad fehlen. Sie braucht es nur, wenn die App dort als
  iPad-Fassung erscheint, siehe `p143-tablets.md`.

## 5. Regeln von Google

**Tablets:** Die Maße 1080×1920 und 1440×2560 halten 9 zu 16 ein. Dass Google für
7 und 10 Zoll je bis zu acht Bilder in diesen Größen nimmt, steht hier **aus dem
Gedächtnis. Vor dem Hochladen in der Play Console nachsehen.** Die Tablets im Bild
sind 16 zu 10, 600×960 und 800×1280 Punkte. Das Bild vom Rätsel ersetzt dort die
Geschichte des Tages.

Google rät in den Regeln aus P87 von Geräterahmen ab und will Text auf höchstens
20 Prozent der Fläche. Die Bilder haben beides: Rahmen und große Titel. Das kann
kosten, dass Google sie auf großen Empfehlungsflächen zeigt. Janek hat sich in J91
trotzdem für Text entschieden. Ob die Stores die Dateien annehmen, ist nicht
geprüft, hochgeladen wurde nichts.

## 6. Rechte

- **Das Foto der dunklen Reihe bleibt aus dem Repo.** Es stammt aus dem
  Pixabay-Video 278524 (<https://pixabay.com/videos/id-278524/>). Archivierte
  Lizenzseite und Name des Urhebers fehlen noch. Dieses Repo ist öffentlich. Bis
  beides geklärt ist, kommen weder Foto noch fertige dunkle Bilder hinein. Das
  Werkzeug lehnt einen Zielordner im Repo ab.
- Karte: „© OpenStreetMap“ und „© OpenMapTiles“, derselbe Wortlaut wie in der App
  und in beiden Sprachen gleich. Der Nachweis steht auf Bild 2 und seit E-866 auch
  auf Bild 1, dort ragt das Gerät mit der Karte herein. Auf den Bildern 3 bis 5
  ist keine Karte zu sehen. OpenFreeMap bittet nur um die Nennung und steht
  deshalb nicht mehr da, so wie in der App (`map_attribution.dart`).
- Das Foto von München im Gerät ist von Andrew Parlette, CC BY 2.0. Auf den großen
  Titelbildern der Tablets steht das schon in der App dabei. Auf Bild 5 zeigt die
  App es nur als kleine Vorschau ohne Namen. Dort steht seit E-915 unten am Rand
  „Foto: Andrew Parlette, CC BY 2.0“, im Englischen „Photo: …“. Urheber und Lizenz
  holt `zeichen.dart` aus `city_pictures.dart`, sie stehen kein zweites Mal da.
- Hell: Stadt und Türme sind selbst gezeichnet, die Figur ist die der App.

## 7. Wenn die helle Reihe endgültig ist

Dann kommen die fünf Bilder je Sprache aus `<out>/hell/google-play/{de,en}/` (Tablets:
`tablet-7`, `tablet-10`) nach
`docs/store/screenshots/google-play/{de,en}/`. Der Satz für Apple bleibt wie in
P87 außerhalb. Zwei Dinge sind vorher zu klären:

- Dort liegen heute die acht Bilder ohne Text, noch mit Emojis und altem
  Kirchenblau, und
  `test/tool/store_screenshots_test.dart` verlangt genau diese acht. Entweder
  ersetzen die neuen sie, oder sie bekommen einen eigenen Unterordner.
- Google nimmt höchstens acht Bilder je Sprache.
