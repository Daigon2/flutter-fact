# P65 Kartenbild: Himmel, Vignette, Stadtkugeln, Ring am Ziel

Stand 19.12.2026. Quelle in der PWA (Stand 25.10.2026): `screen-map.jsx:5001-5017`
(Himmel und Vignette), `:3090-3118` und `:3641-3675` (Stadtkugeln),
`:4955-4966` (Ring), `:2966-2985` (Kachelfehler). Zeilen im Abgleich:
`p55-abgleich.md`, Karte.

## Was gebaut ist

- **Himmel und Vignette** (`map_atmosphere.dart`). Ein Zeichner über der
  Kartenfläche: oben der dunstige Himmel, der bei 58 % der Höhe ausläuft,
  darüber die elliptische Vignette um 50 % / 52 %. Hell 70 % mal 55 % mit
  grünlichem Rand, dunkel 65 % mal 50 % mit fast schwarzem Rand. Die Farben
  stehen in `lib/core/theme/map_colors.dart` (`FactMapColors`), die Fassung
  wählt allein das Theme. Fängt keinen Tipp ab.
- **Stadtkugeln** (`map_city_orbs.dart`). Unter Zoom 11, genau wo die Ballons
  verschwinden, steht je Stadt eine Kugel mit der Zahl ihrer Geschichten, 50,
  58 oder 64 Pixel groß, darunter Flagge und Name in der Sprache der App. Die
  Kugel atmet (1 auf 1,04 in 2,4 s), bei „Bewegung reduzieren“ steht sie
  still. Ein Tipp fliegt in die Stadt. Über Zoom 11 wird die Städteliste
  nicht einmal angefragt.
- **Ring am Ziel.** Der Ballon des Fakts, auf den unten Karte oder Pille
  zeigen, trägt einen weißen und einen roten Ring
  (`0 0 0 3px #fff, 0 0 0 6px #E8380D`), der wie in der Quelle jeden anderen
  Schatten des Kopfes ersetzt. Lebende Ballons malen ihn selbst; im
  Kartenbild bekommt der Punkt ein eigenes Bild (`factBalloonTargetStyleId`,
  `factOverlayWithTarget`), weil `maplibre_gl` keine Malwerte zur Laufzeit
  ändern kann. Welcher Fakt das ist, entscheidet `FactCollectOverlay` und
  meldet es über `factCardTargetProvider` nach dem Bild.

## Nicht gebaut

- **Rückfall bei Kachelfehlern.** `maplibre_gl` 0.26.2 und 0.27.0 melden
  keinen Kachel- oder Stilfehler an Dart, es gibt also nichts zu zählen
  (E-170). Wer das Ereignis einmal hat, lädt den Stil zum Theme neu und nicht,
  wie die Quelle, immer den hellen.

## Abweichungen von der PWA

- **Der Dunst liegt unter den lebenden Ballons.** In der Quelle liegen Himmel
  und Vignette über allen DOM-Markern. Hier liegen sie über dem Kartenbild
  (also über den Ballons darin) und unter allem, was Flutter auf die Karte
  setzt: Ballons in den 150 Metern, Figur, Karte unten. Ein naher Ballon am
  oberen Rand steht dadurch klar (J57).
- **Kein Ring, wenn unten die Geschichte des Tages steht** (E-171).
- **Städte vom Server, gezählt je Stadt** statt fest verdrahteter
  Pilotstädte und Zählung nach Nähe (E-172).
- **Der Flug der Kugel lässt die Kamera frei**, es ist der Flug des
  Städte-Blatts mit Zoom 14,5 statt 15 und ohne Neigung 60 (E-173).
- **Vorlesetext an der Kugel**, die Quelle hat keinen.
- **Der Ring erscheint ein Bild nach der Karte unten**, weil ein Provider
  nicht während eines Aufbaus geschrieben werden darf.

## Neue Texte

| Schlüssel | Deutsch | Englisch |
|---|---|---|
| `map.cityOrb.aria` | {city}, {stories}. Tippen, um hinzufliegen | {city}, {stories}. Tap to fly there |

`{stories}` kommt aus `map.cities.count` mit Einzahl.

## Am Gerät ungeprüft

- Ob das Ringbild im Kartenbild am richtigen Ballon erscheint und beim
  Wechsel der Karte unten sauber zurückspringt (nur im Widget-Test gegen einen
  Doppelgänger des Hosts geprüft).
- Lage der Stadtkugeln über die echte Projektion und ihr Flug.
- Wie Himmel und Vignette über dem echten Kartenstil wirken, hell und dunkel.

## Prüfungen

Bildtests hell und dunkel sind Pixelmessungen an gerenderten Bildern, keine
Golden-Dateien: das Repository hat keine, und Golden-Bilder unterscheiden sich
zwischen Windows und dem Linux der CI.

- `map_atmosphere_test.dart`: Ellipse hell und dunkel, Pixel oben, Mitte und
  Ecke je Fassung, Theme wählt die Fassung, kein Tipp wird geschluckt.
- `map_city_orbs_test.dart`: Grenze Zoom 11, Größenstufen, Auswahl der Städte,
  Lage, Flug, Liste nach dem Herauszoomen, Bewegung reduzieren, Vorlesetext,
  alle vier Barrierefreiheitsprüfungen hell und dunkel.
- `fact_balloon_images_test.dart`, `fact_overlay_test.dart`,
  `fact_balloon_overlay_test.dart`, `fact_collect_overlay_test.dart`,
  `map_page_test.dart`: Ringbild, Austausch nur am Ziel, lebender Ballon,
  Ziel aus Karte und Pille, kein Ziel bei der Geschichte des Tages, Ring in
  der nativen Liste.
- Mutationsproben von Hand, alle gefangen: Ring zu schmal, Austausch nie,
  Ziel nie gesetzt, Kugeln ohne Neuaufbau nach dem Herauszoomen, Atmen trotz
  reduzierter Bewegung, Himmel ohne `IgnorePointer`.
