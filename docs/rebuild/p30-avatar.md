# P30 Avatar-Verhalten: PWA-Stand

Gelesen am 16.12.2026 im Lese-Repo, `02_Frontend/app/screen-map.jsx` (kurz
`sm`) und `tourist-character.js` (kurz `tc`) am Stand `e24d67d`, sofern nicht
anders angegeben. Die Bestandsaufnahme (`pwa-delta-2026-10.md`, Zeile „Avatar
auf der Karte“) nennt elf Commits; im Diff gelesen wurden alle elf. `5b60ae8`
fasst den Avatar nicht an (Tourplanung), `b54d859` und `7b63092` sind
Zwischenstände der Größe, die `7e9be61` und `168abf0` ersetzt haben.

## 1. Gedämpftes Wachsen mit dem Zoom

`sm:751-766`, eingeführt mit `7e9be61`, Heimatzoom auf 17,4 mit `168abf0`:

```
MAP_HOME_ZOOM     = 17.4
MAP_AVATAR_SCALE  = 0.75   // Anteil der 96 × 132-Box beim Heimatzoom
MAP_AVATAR_GROWTH = 1.3    // Faktor je Zoomstufe
MAP_AVATAR_MIN    = 0.55
MAP_AVATAR_MAX    = 1.55
scale(z) = runde3(clamp(0.75 · 1.3^(z − 17.4), 0.55, 1.55)), nicht endlich → 0.75
```

| Zoom | Faktor | Figur in Punkten |
|---|---|---|
| ≤ 16,2 | 0,55 (Untergrenze) | 53 × 73 |
| 17,4 | 0,75 | 72 × 99 |
| 18 | 0,878 | 84 × 116 |
| 19 | 1,141 | 110 × 151 |
| ≥ 20,2 | 1,55 (Obergrenze) | 149 × 205 |

Die Untergrenze greift ab `17,4 + log(0,55/0,75)/log(1,3) ≈ 16,22`, die
Obergrenze ab `≈ 20,17`. Skaliert wird die ganze `.arrow-shell` (Kegel,
Pulsring, Figur) mit CSS `scale` um die Fußmitte (`transformOrigin: '50%
100%'`, `sm:3055-3069`), neu gesetzt nur, wenn sich der gerundete Wert
ändert (`avatarScaleNow`). Die Box ist seit `29882d3` 96 × 132 statt 72 × 100
(`sm:806`).

Die Vorgeschichte zeigt, warum die Kurve gedämpft ist: erst 45 bis 100 %
(`b54d859`), dann fest 60 % (`7b63092`), fest 68 % (`1d38606`), fest bis
Zoom 18 und dann bis aufs Doppelte (`cd5b640`), zuletzt die Potenzkurve.

## 2. Vor den Pins

`MAP_AVATAR_Z = 500` (`sm:767-768`), gesetzt auf das Marker-Element
(`sm:3049`, `1d38606`). Die Fakten-Pins haben keinen eigenen z-index, die
Figur liegt also über jedem Pin. Der Ziel-Pin der Übersicht „Weg zeigen“
liegt bei `MAP_AVATAR_Z - 50` (`sm:2665`), also **unter** der Figur.
Münzflug (`zIndex 70`) und die Karte unten liegen außerhalb des
Kartencontainers und damit über der Figur.

## 3. Kein Entfernungsschild

Bis `1d38606` stand über dem Kopf eine dunkle Pille `.dist-badge`
(JetBrains Mono 12, `rgba(20,8,6,0.92)`, oranger Rand) mit der Entfernung zum
nächsten Fakt, sonst `···`. Der Commit nimmt sie heraus: „zeigte dieselbe
Zahl wie die Teaser-Karte und war das auffälligste Element der Karte“. Am
Stand `e24d67d` gibt es `dist-badge` in `screen-map.jsx` nicht mehr (nur
noch in der Altdatei `screen-map.original.jsx`). Der Neubau hat sie nie
gebaut; `user_marker_overlay.dart` führte sie bis P30 als offene Lücke.

## 4. Lichtkegel für die Blickrichtung

`cd5b640`. Form (`sm:787-797`): ein SVG-Keil mit der Spitze an den Füßen,
`M0 0 L-50 -107 A118 118 0 0 1 50 -107 Z`, also Radius 118 und halber
Öffnungswinkel `atan(50/107) ≈ 25°` (gesamt rund 50°). Füllung radialer
Verlauf um die Spitze, Radius 118, `#FF7A1A` mit Deckkraft 0,85 → 0,4 (bei
50 %) → 0. Die Spitze sitzt 18 px über dem Fuß (`bottom:18px`), liegt hinter
Pulsring und Figur (`z-index:0`, im DOM vor dem Ring), fängt keine Gesten
(`pointer-events:none`) und skaliert mit der Shell.

Wann und wie (`mapUpdateAvatarYaw`, `sm:2690-2705`):

- `rel = heading − map.getBearing()`, Kegel `rotateX(pitch) rotateZ(rel)`:
  liegt flach auf dem Boden, gekippt mit der Kartenneigung.
- **Nur mit Kompass:** `headingRef.current == null` → `display:none`.
  Kommentar: „Ohne Kompass kein Kegel: er würde eine Richtung behaupten.“
  `headingRef` ist der geglättete Kompasswert (`sm:4319`), gesetzt nur aus
  absoluten Orientierungsereignissen (`sm:4298-4306`).
- In **beiden** Ausrichtungen. Bei „mitdrehen“ ist `rel ≈ 0`, der Kegel zeigt
  nach vorn; bei „Norden oben“ (seit `cd5b640` Vorgabe, `storage.jsx:242`)
  zeigt er die echte Richtung.
- Neu berechnet bei jedem Kopfwert (`sm:4326`), Drehen (`sm:3073-3078`) und
  Neigen der Karte (`sm:3069`).

Im selben Commit dreht sich die **Figur** in die Blickrichtung
(`tr.setYaw(-rel·π/180)`, `sm:2696-2697`; ohne Kompass gilt Norden). Das
steht nicht in der Queue-Zeile und ist in P30 nicht gebaut, siehe unten.

## 5. Jubel beim Sammeln und beim Antippen

Animation `cheer`, `tc:1338-1356` (`29882d3`): einmalig **1,3 s**, zwei
Hüpfer (0,32 dann 0,12), Arme im breiten V mit Zittern, Kopf in den Nacken,
Beine angezogen. `play('cheer')` merkt sich die laufende Animation und kehrt
nach 1,3 s zu ihr zurück (`tc:1588`, `:1596`, `:1611-1613`); ein zweites
`play('cheer')` startet den Jubel neu.

Auslöser:

- **Sammeln:** `triggerCollect`, im Erfolgszweig direkt nach
  `setCollectAnim` (`sm:4906`), also zugleich mit dem Münzflug.
- **Antippen** (`91459e0`, `sm:3036-3047`): nur die Figurenbox ist antippbar
  (`pointer-events:auto`), Ring und Kegel nicht; `aria-label`
  `map.avatarTapAria`. **Folgt die Kamera nicht** (verschoben oder
  Übersicht), holt der Tipp zurück (`recenterRef.current?.()`) und jubelt
  nicht; sonst Jubel.

`3c92372` („winkt richtig“) korrigiert das Vorzeichen von `wave` für das neue
Modell. Auf der Karte ruft niemand `wave` (`screen-profil.jsx:335`, Kiosk).

## 6. Kein zweiter Sky-Fall beim Tabwechsel

`5e06a2f`, `sm:3940-3960`. Beim ersten echten Fix bekommt die Figurenbox die
CSS-Animation `touristDropIn` (0,75 s, `sm:3711-3717`), und die Kamera fliegt
ein (`skyFallRef`). Der Fehler: die Animation blieb am Element stehen, und
Browser starten eine CSS-Animation neu, wenn ein Element von `display:none`
wieder sichtbar wird, also bei jeder Rückkehr auf die Karte. Die Lösung
entfernt die Animation nach `animationend`. Der Kamera-Sky-Fall selbst lief
immer nur einmal je Montage (`!posRef.current`).

## Abgleich mit dem Neubau und was P30 baut

| Punkt | Neubau vor P30 | P30 |
|---|---|---|
| 1 Zoomkurve | feste 72 × 100, Ring 118 unskaliert | Kurve als reine Funktion, Shell 96 × 132 um den Fuß skaliert |
| 2 vor den Pins | Figur **unter** den nahen Ballons (`map_page.dart`) | Figur über Ballons und Ziel-Pin, unter Münzflug und Karte |
| 3 Schild | nie gebaut, als Lücke geführt | Lücke gestrichen, Test hält fest, dass es kein Schild gibt |
| 4 Kegel | fehlt | Kegel in Flutter, sichtbar nur mit lebendem Kompass |
| 5 Jubel | fehlt, Figur `IgnorePointer` | Zähler über die Brücke, `FactAvatar.cheer()`; Tipp jubelt oder holt zurück |
| 6 Sky-Fall | einmal je `MapPage`-State, kein Einflug der Figur | Regressionstest für hin und zurück; nichts zu beheben |

### Abweichungen mit Grund

- **Kegel auch bei totem Kompass aus.** Die Quelle blendet ihn nur aus,
  solange nie ein Kopfwert kam; danach behält `headingRef` den letzten Wert
  für immer. Ihr eigener Satz („würde eine Richtung behaupten“) gilt genauso
  für einen Wert, der seit fünf Sekunden nicht mehr kommt. Der Neubau nimmt
  dafür den vorhandenen Kompass-Wachhund (`compassStaleAfter`).
- **Ein Wechsel der Animation während des Jubels wartet.** In der Quelle
  bricht `play('walk')` den Jubel ab. Hier merkt sich `play` die neue
  Animation und spielt sie nach den 1,3 s; ein Jubel endet also nie nach
  einem halben Hüpfer, nur weil gerade eine Ortung kam.
- **Jubel auf dem alten Modell.** Der Neubau trägt noch die Figur von vor
  `8631979`. `cheer` ist wörtlich übernommen: der rechte Arm sitzt in beiden
  Modellen bei `+x` (`makeArm(1)`), die Vorzeichen stimmen also. Ergänzt
  sind nur das Zurücksetzen von Unterarmen und Kopfneigung (die `wave`
  verstellt hinterlässt) und die feste Hüfthöhe 0,95 (das alte Modell kennt
  kein `hipsY`). Jede Änderung an `tourist-character.js` trägt die Marke
  „FACT P30“. Gemessen nebenbei: `wave` in der Kopie hat noch den Fehler,
  den `3c92372` behebt (rechter Arm `-2.0`, also nach innen); auf der Karte
  ruft es niemand, P31 bringt die korrigierte Fassung mit.
- **Sky-Fall:** Der Fehler der Quelle war eine CSS-Eigenart, und die
  Einflug-Animation der Figur gibt es im Neubau nicht. Die Kamera hängt am
  Riegel `_skyFallDone` im `State` von `MapPage`, und `go_router` hält diesen
  `State` beim Tabwechsel (`Offstage` im `IndexedStack`). Den Riegel in einen
  sitzungsweiten Provider zu legen wäre falsch: entsteht `MapPage` neu (etwa
  nach Abmelden und Anmelden), entsteht auch eine neue Karte auf der
  Rückfallkamera, und die braucht ihren Sky-Fall.
- **Antippen außerhalb des Folgens** nimmt denselben Weg wie die
  Stadt-Pille (`recenterIntent`). Beobachtet und nicht behoben: am Stand
  `e24d67d` setzt `recenter` selbst `manualBearingRef.current = false`
  (`sm:4718`); der Kommentar an `recenterIntent` sagt noch, die Pille fasse
  das Einrasten nicht an. Gehört zu P26/P36.

### Nicht in P30

- **Figur dreht sich in die Blickrichtung** (`setYaw`, `cd5b640`). Steht nicht
  in der Queue-Zeile; braucht einen weiteren Brückenaufruf je Kopfwert mit
  Totzone. Vorschlag: eigenes Kleinpaket nach P31, weil das neue Modell die
  Drehung mitbringt (`tc:1620`).
- **Einflug der Figur** (`touristDropIn`) gibt es im Neubau nicht; das ist
  eine Lücke aus Schritt 18, keine aus P30.
- **Stadt-Aufnäher und Modell** gehören zu P31.

### Nur auf dem Gerät prüfbar

WebGL im WebView, der Jubel selbst, die Skalierung eines Plattform-Views
unter `Transform.scale` (Android TLHC und iOS), die Schärfe bei 1,55 und
ob der Tipp auf die Figur sicher vor der Karte ankommt. Offen ist auch, ob
ein Wischen, das auf der Figur beginnt, die Karte noch verschiebt: die
Figurenbox nimmt die Geste in Flutter an und gibt sie nicht an die Karte
weiter. Dass `AvatarView` den Jubelzähler nach dem ersten Abgleich merkt,
prüft kein Test, weil im Test kein WebView entsteht.

## Tests

`avatar_scale_test.dart` (Kurve, Grenzen, NaN, Heimatzoom gleich
`mapHomeZoom`), `avatar_beam_test.dart` (Drehung, Neigung, Reihenfolge,
Keil), `avatar_bridge_test.dart` (Jubel-Aufruf, Zähler, kein Nachspielen nach
dem Laden, Vertrag zu `index.html` und `cheer` in der Figur),
`user_marker_overlay_test.dart` (Größe, Fuß bleibt stehen, Kegel, kein
Schild, Tipp nur auf der Figur), `map_page_test.dart` (Kegel nur mit
lebendem Kompass, Tipp jubelt oder holt zurück, Sammeln jubelt,
Malreihenfolge, Sky-Fall bleibt einer bei zweimal Tab hin und zurück),
`app_routes_test.dart` (der Adapter reicht alles durch).
