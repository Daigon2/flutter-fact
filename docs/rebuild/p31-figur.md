# P31 und P31b Spielfigur „Großkopf-Entdecker“: PWA-Stand

Gelesen am 16.12.2026 im Lese-Repo `02_Frontend/app/`: die Commits
`8631979` (neues Modell, Aufnäher, `setYaw`), `29882d3` (größere
Aufnäher-Plätze, Jubel), `cd5b640` (Lichtkegel, Figur dreht mit) und
`3c92372` (Winken), dazu `tourist-character.js` (kurz `tc`),
`screen-map.jsx` (`sm`), `kiosk.jsx`, `medals.jsx` und `wallet-colors.jsx`
am Stand `e24d67d`.

## 1. Was sich am Modell ändert

`8631979` baut eine neue Figur, `buildExplorer(THREE, female)`
(`tc:768-991`), und `mount` benutzt nur noch sie. Die alten Bauten
`buildCharacter` und `buildFemaleCharacter` bleiben in der Quelle liegen,
werden aber von nichts mehr aufgerufen.

- **Chibi-Proportionen:** Kopf mit Radius 0,52 auf einem kompakten Rumpf,
  alles um 0,92 verkleinert, Hüfthöhe `HY = 0.43` statt 0,95. Die
  Animationen lesen deshalb `joints.hipsY || 0.95` statt der festen 0,95.
- **Ausstattung:** Weste über dem Shirt, Shorts, Goldschal, Entdeckerhut,
  runde Wanderstiefel, Rucksack mit FACT-Nadel und vier Aufnäher-Plätzen.
  Das Gesicht hat Augen mit Glanzpunkt, Brauen, Wangen, Nase und Mund; die
  Fassung „female“ trägt Zopf mit Goldring und Wimpern.
- **Umrisslinie:** jedes Teil bekommt eine dunkle Hülle (`addHull`, eine
  vergrößerte Kopie mit `BackSide`), damit die Figur auch klein auf der Karte
  lesbar bleibt. Augen und Gesichtsteile sind ausgenommen. Das verdoppelt
  ungefähr die Zahl der Netze.
- **Licht und Schattierung:** heller dreistufiger Verlauf
  (`makeExplorerGradient`), Umgebungslicht 0,45 statt 0,55 und dazu ein
  warmes `HemisphereLight` 0,55.
- **Kamera:** näher und tiefer, `(0, 1.75, -5.4)` mit Blick auf
  `(0, 1.05, 0)` statt `(0, 1.8, -5.6)` auf `(0, 1.1, 0)`. Sie steht weiter
  hinter der Figur, man sieht also den **Rücken** mit dem Rucksack.
- **Kiosk-Anschluss:** Kopfteile skaliert, Rucksack und Schal umgefärbt,
  eigener Mantel. Der Neubau hat keinen Kiosk; diese Teile werden nicht
  übernommen.

## 2. Der Stadt-Aufnäher

Quelle: `kiosk.jsx:141-147` (`factAvatarOutfit`), `medals.jsx:52-83`
(`factMedalStats`), `wallet-colors.jsx:187-197` (`walletCity`),
`tc` `setPatches` und die Plätze aus `29882d3`.

```
per     = Geschichten je Stadt: { have: gesammelt, total: alle }
patches = Städte mit have >= 10
          absteigend nach have, höchstens 4
          je Stadt die Farbe walletCity(key).color
```

Die Antworten auf die Fragen aus dem Auftrag:

- **Welche Stadt?** Nicht die aktuelle, sondern **jede** Stadt, in der man
  mindestens zehn Geschichten gesammelt hat. Die Medaille „Globetrotter“
  zählt dieselben Städte (`citiesWith10`). Der Aufnäher ist also eine
  Trophäe der Mehrstädtigkeit und hängt nicht daran, wo man gerade steht.
- **Woher die Zahl?** Gesammelte Kennungen (`Storage.getCollected()`) gegen
  alle Fakten (`window.FACTS`), je Fakt die Stadt über `walletCityKey`. Im
  Neubau liegt genau diese Rechnung schon im Regal des Reiseführers:
  `libraryShelfOf` zählt `collected` und `total` je Band aus
  `allFactsProvider` und dem servergestützten `collectedFactsProvider`
  (P09b). Die Zuordnung Fakt zu Stadt geht dort über die Spalte `city`
  statt über Koordinaten; warum, steht in `library_city_key.dart`.
- **Was zeigt der Aufnäher?** Eine runde Scheibe (Radius 0,085) in der
  Hauptfarbe der Stadt (`color`, München `#1E5FAD`), auf der Rückseite des
  Rucksacks in einem 2 × 2-Raster. Die Kamera sieht den Rücken, auf der
  Karte sind die Aufnäher also das, was man von hinten sieht. Eine Stadt
  ohne eigene Palette bekommt die Vorgabefarbe, wie `walletCity` sie
  liefert.
- **Wann ändert er sich?** Die Quelle rechnet beim Aufsetzen der Figur und
  bei `fact-collected` neu (`sm:2737-2751`).

Gleichstand: die Quelle sortiert stabil über `Object.keys(per)`, also in der
Reihenfolge, in der die Städte zum ersten Mal in `window.FACTS` vorkommen.
Der Neubau nimmt bei Gleichstand die Regalfolge (`libraryShelfOf`: erst die
Städte der Regalliste, dann die übrigen in Datenfolge). Das unterscheidet
sich nur, wenn zwei Städte gleich viele Geschichten haben und mehr als vier
Städte die Schwelle erreichen.

## 3. Die Drehung in die Blickrichtung

`sm:2691-2698` (`mapUpdateAvatarYaw`, seit `89921fd`, Fassung `cd5b640`):

```
rel = (headingRef.current ?? 0) − map.getBearing()   // Grad
tr.setYaw(−rel · π / 180)                              // Bogenmaß
```

- **Glättung:** keine eigene. `headingRef` ist schon der geglättete
  Kompasswert (`smoothBearing += diff · 0.25`, `sm:4313-4319`), derselbe,
  mit dem Karte und Lichtkegel drehen.
- **Ohne Kopfwert gilt Norden.** Kommentar der Quelle: „Ohne Kompass gilt
  Norden, damit sie sich beim Drehen der Karte trotzdem mitdreht.“ Bei
  „Norden oben“ heißt das: keine Drehung, die Figur zeigt den Rücken. Dreht
  man die Karte, steht die Figur fest in der Welt.
- **Wann:** bei jedem Kopfwert, jedem Drehen und jedem Neigen der Karte.
  In der Figur setzt `setYaw` nur `opts.yaw`; die Bildschleife schreibt es in
  jedem Bild auf `tourist.rotation.y` (`tc:1600-1601`).
- **0 heißt Rücken zur Kamera**, `π` heißt Gesicht (`tc:1618-1619`).

Geprüft, dass Kegel und Figur dasselbe zeigen: die Kamera steht bei
`z = −5.4` und blickt nach `+z`, die Figur schaut bei Drehung 0 nach `+z`,
also auf dem Bildschirm nach oben. Bildschirm-rechts ist in dieser Szene
`−x`. Eine Drehung um `−rel` um die y-Achse dreht die Blickrichtung zu
`(−sin rel, 0, cos rel)`; für ein positives `rel` zeigt sie also nach
rechts. Der Kegel dreht mit `rotateZ(rel)` im Uhrzeigersinn, also ebenfalls
nach rechts. Beide teilen `rel`.

### Abweichungen mit Grund

- **Toter Kompass heißt Norden, nicht der letzte Wert.** Dieselbe Abweichung
  wie beim Kegel in P30: die Quelle behält den letzten Kopfwert für immer.
  Der Neubau nimmt für Kegel und Figur **dieselbe** Quelle,
  `UserMarkerCues.headingDegrees`, `null` ohne lebenden Kompass. Damit kann
  die Figur nie in eine Richtung schauen, die der Kegel nicht zeigt.
- **Ganze Grad und nur bei Änderung.** Die Quelle ruft `setYaw` bis zu
  sechzigmal je Sekunde, im selben Prozess fast kostenlos. Hier ist jeder
  Aufruf ein Weg über den Plattformkanal. Die Drehung wird auf ganze Grad
  gerundet und nur geschickt, wenn sich der Grad ändert. Ein Grad an einer
  Figur von 53 bis 149 Punkten ist nicht sichtbar.

## 4. Das Winken

`3c92372`, `tc:1358-1373`. Beim neuen Modell sitzt der rechte Arm bei
`+x` (`makeArm(1)`), positives `rotation.z` hebt ihn also nach außen. Das
alte `armR.rotation.z = -2.0` drehte ihn nach innen hinter den großen Kopf,
das Winken war unsichtbar. Neu: `armR.rotation.z = 2.2` und
`armL.rotation.z = -0.08` (vorher `+0.08`). Auf der Karte ruft niemand
`wave`; es gilt für jede Stelle, die es künftig benutzt.

## 5. Was der Neubau baut

| Punkt | Bau |
|---|---|
| Modell | `buildExplorer` aus `tc:768-991` in `assets/avatar/tourist-character.js`, Animationen mit `hipsY`, Kamera und Licht wie die Quelle. Die unerreichbaren alten Bauten und die Kiosk-Teile fliegen heraus. Jede Änderung trägt „FACT P31“, die P30-Stellen behalten „FACT P30“. |
| Aufnäher | Reine Funktion `avatarPatchColorsOf` über das Regal (`collection/application/avatar_patches.dart`), Provider daneben, der App-Adapter reicht die Farben an die Figur. Brückenaufruf `FactAvatar.setPatches([...])` mit Zahlen, nur bei geänderter Liste. |
| Drehung | Reine Funktion `avatarFigureYawDegrees` aus derselben Rechnung wie der Kegel, Brückenaufruf `FactAvatar.setYaw(rad)` nur bei geändertem ganzen Grad. |
| Winken | Fix aus `3c92372` wörtlich. |
| Jubel (P30) | Bleibt, `cheer` liest jetzt `hipsY` statt der festen 0,95. |

`index.html` merkt sich Drehung und Aufnäher und setzt beide nach einem
Neuaufsetzen der Szene (Fassungswechsel) wieder.

## Nur auf dem Gerät prüfbar

- Wie das neue Modell im 96 × 132-Kasten sitzt (Kamera näher, Figur kleiner)
  und ob der Hut oben abgeschnitten wird.
- Die Kosten der Umrisslinie: etwa doppelt so viele Netze und Zeichenaufrufe
  je Bild, auf einem schwachen Android-Gerät messen.
- Ob die Aufnäher bei Faktor 0,55 (53 × 73 Punkte) noch als Farbe erkennbar
  sind.
- Die Drehrichtung am echten Kompass: Kegel und Figur müssen in dieselbe
  Richtung zeigen. Die Rechnung oben sagt ja, gesehen hat es niemand.
- Das Winken selbst; auf der Karte ruft es niemand.

## Größe der Figur-Datei

Zeichenzahl von `assets/avatar/tourist-character.js` je Paket (aus dem
Kommentar in `avatar_bridge_test.dart` übernommen, P25): Port 29.916, nach
P30 32.500, nach P31 24.823 (alte, unerreichbare Bauten entfernt), nach P36
25.330.
