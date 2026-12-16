# P36 Standort und GPS-Zustände: PWA-Stand

Gelesen am 16.12.2026 im Lese-Repo, `02_Frontend/app/screen-map.jsx` (kurz
`sm`) am Stand `e24d67d`, sofern nicht anders angegeben. Die Regeln kamen mit
`d555f66` (17.10.2026, „GPS-Status-Pill“, „Akku: Avatar und Animationen
pausieren, GPS stoppt im Hintergrund“), `d6ab624` (18.10.2026,
„Standort-Erklärkarte vor der Systemabfrage“, „Karte folgt dem Dark Mode mit
Nacht-Palette“) und `12f154f` (17.10.2026, „Gesperrter Sammel-Knopf deckend
und verständlich“).

## 1. Die Erklärkarte vor der Systemabfrage (G2)

Zustand `locPrime` (`sm:2250-2252`): `null` heißt „Standort läuft oder ist
nicht nötig“, `'card'` heißt „Karte zeigen“, `'later'` heißt „Später gewählt“.
Gemerkt wird die Wahl unter `localStorage['fact_loc_primed']` mit den Werten
`'asked'` und `'later'`.

Der Start (`sm:4142-4175`) fragt zuerst die Berechtigung ab, **ohne** die
Systemabfrage auszulösen (`navigator.permissions.query`):

| Berechtigung | `fact_loc_primed` | Folge |
|---|---|---|
| `granted` | egal | GPS startet sofort, keine Karte |
| `denied` | egal | `gpsError = 'denied'`, Pille „Standort aus“ |
| `prompt` | `'asked'` | GPS startet, der Browser fragt selbst („Erklärung schon gesehen“) |
| `prompt` | `'later'` | `locPrime = 'later'`, Pille zum Antippen |
| `prompt` | nichts | `locPrime = 'card'`, Erklärkarte |

Die Karte (`sm:5855-5894`) erscheint nur, wenn `locPrime === 'card'`, das
Tutorial durch ist (`mapTourDone`, `sm:2253`, `:4179-4190`), kein Fakt-Blatt
offen und keine Jagd aktiv ist. Inhalt: 📍, Titel `map.locPrime.title`, Text
`map.locPrime.body`, Knopf `map.locPrime.allow`, darunter flach
`map.locPrime.later`.

* **„Standort erlauben“** schreibt `'asked'` und ruft `enableGeo`
  (`sm:4144-4149`): `locPrime = null`, Suche an, `watchPosition` startet,
  der Browser zeigt seine Abfrage. Lehnt der Nutzer dort ab, kommt
  `err.code === 1` und damit `gpsError = 'denied'` (`sm:4129`).
* **„Später“** schreibt `'later'` und setzt `locPrime = 'later'`. Die Karte
  geht, die Pille „Standort aus · antippen zum Einschalten“ kommt. Ein Tipp
  darauf zeigt die Karte wieder (`setLocPrime('card')`, `sm:5831`), ohne die
  Merkung zu ändern.

Texte (`translations.jsx:1197-1201`, `:2624-2628`):

| Schlüssel | DE | EN |
|---|---|---|
| `map.locPrime.title` | Geschichten in deiner Nähe | Stories near you |
| `map.locPrime.body` | Damit FACT dir zeigt, was um dich herum passiert ist, braucht die App deinen Standort. Er bleibt auf deinem Gerät. | To show you what happened right where you are standing, FACT needs your location. It stays on your device. |
| `map.locPrime.allow` | Standort erlauben | Allow location |
| `map.locPrime.later` | Später | Not now |

## 2. Die GPS-Status-Pille

`sm:5825-5853`. Sichtbar, solange **keine Position** da ist, keine Jagd läuft
und `locPrime !== 'card'`. Oben mittig (`top:196`, links und rechts 14,
höchstens 340 breit), Rolle `status`, nicht antippbar außer im Fall „Später“.

| Lage | Text | Rand |
|---|---|---|
| `locPrime === 'later'` | `map.gps.offTap`, als Knopf | gewöhnlich |
| `gpsError === 'denied'` | `map.gps.denied` | rot `rgba(232,56,13,0.45)` |
| sonst (auch `'unavailable'`) | `map.gps.searching` | gewöhnlich |

Texte (`translations.jsx:997-998`, `:1197`, `:2424-2425`, `:2624`):
„Standort wird gesucht …“ / „Finding your location …“, „Standort aus: In den
Einstellungen erlauben, um Geschichten in deiner Nähe zu sammeln.“ /
„Location is off. Allow it in your settings to collect stories near you.“,
„Standort aus · antippen zum Einschalten“ / „Location off · tap to turn it on“.

**Eine Stufe „schwaches GPS“ gibt es nicht.** Zu ungenaue Ortungen werden
still verworfen, und die Pille sagt weiter „wird gesucht“. Die Schwelle ist
seit `d555f66` zweistufig (`sm:4105-4119`): bis 35 m sofort; kam 8 s lang
keine so gute Ortung, gilt bis 100 m („Altstadtgassen, Innenräume“). Die 8 s
laufen ab dem Start der Suche und ab jeder angenommenen Ortung.

## 3. Der gesperrte Sammelknopf

Zwei Stellen in der Quelle:

* **Die Akte** (`screen-fact.jsx:875-901`): im Radius „Einsammeln“, mit GPS
  und weit weg „Noch {dist} · Hinlaufen“, ohne GPS ein deckend gefüllter,
  gesperrter Knopf `fact.gpsRequired` („📍 Sammeln geht nur vor Ort
  (Standort ist aus)“). `12f154f` machte ihn deckend (`#ECE5D8` hell,
  `#2B251E` dunkel), damit der Fließtext nicht durchschimmert. Im Neubau hat
  die Akte noch keinen Sammelknopf; der kommt mit P38. Der Text steht schon
  als Pille unter dem Titel (`fact_page.dart`).
* **Das Sammeln per Tipp** (`triggerCollect`, `sm:4870-4922`): nach Jagd und
  „schon gesammelt“ sperrt die Geschwindigkeit, `speedRef > 2` m/s, mit dem
  Hinweis `map.tooFast` („Du bist gerade zu schnell unterwegs. Sammeln geht
  nur zu Fuß.“, `translations.jsx:999`, `:2426`) als Toast unter der
  Münzpille (`sm:4864-4868`, `:6052-6083`, 4 s, Tipp schließt).

## 4. Die Nachtkarte

* **Schalter:** allein das App-Theme, `mapDark = theme === 'dark'`
  (`sm:2168`). Keine Uhrzeit und kein Systemwert: `theme` kommt aus
  `fact_theme` (`storage.jsx:237`, Standard `'light'`) und wird im Profil
  umgeschaltet (`app.jsx:882-886`, `:1660`).
* **Stil:** derselbe für Tag und Nacht, OpenFreeMap Liberty
  (`makeMapStyle`, `sm:394-401`, „kostenlos, kein API-Key“). Die Nacht ist
  nur eine andere Palette (`mapGamePalette`, `sm:403-415`):

  | Feld | Tag | Nacht |
  |---|---|---|
  | `greenBase` | `#97D26E` | `#22402C` |
  | `greenPark` | `#6CB845` | `#1A5233` |
  | `water` | `#46A8E2` | `#1E4A7A` |
  | `building` | `#F1EBDB` | `#454A57` |
  | `buildingEdge` | `#D2C6AC` | `#2C3039` |
  | `buildingOp` | 0,72 | 0,85 |
  | `road` | `#FFFDF7` | `#4E5869` |
  | `roadEdge` | `#E3CD93` | `#97A3B8` |

* **Wechsel:** beim Stilladen voll (`applyGameStyle(map, dark)`, `sm:3679`),
  beim Umschalten nur die Farben per `setPaintProperty`, ohne `setStyle`
  (`sm:3926-3935`, `mapApplyGameColors` `sm:707-737`).

## 5. Akku: Avatar und GPS im Hintergrund

* **GPS** (`sm:4137-4140`): bei `document.hidden` `clearWatch`, beim
  Zurückkommen `startWatch`, aber nur, wenn GPS vorher freigegeben war
  (`geoEnabled`). Die letzte Position bleibt stehen.
* **Avatar und Münz-Animation** (`sm:4214-4230`): pausiert, wenn die Karte
  nicht sichtbar ist (anderer Reiter) oder die Seite verborgen ist. Bei
  unsichtbarer Karte wird die Figur ausgebaut (`mapUnmountTourist`,
  `sm:2907-2911`), bei verborgener Seite drosselt der Browser
  `requestAnimationFrame` selbst. Zurück: `mapMountTourist` und
  `_resumeCoinRaf` (`sm:3624-3631`).

## Was der Neubau daraus macht

* **Die Systemabfrage gehört allein der Karte.** Bis P36 fragte
  `GeolocatorLocationService.positionUpdates` beim ersten Abonnieren selbst,
  die Erklärkarte wäre also immer zu spät gekommen. Jetzt gibt es dafür einen
  eigenen Dienst (`LocationPermissionService`), und der Strom fragt nie.
* **Vier Zustände statt drei:** zur Berechtigung kommt „Ortung am Gerät
  aus“. Der Browser meldet das als `code 2` und die Pille sagt dann „wird
  gesucht“, was falsch ist; hier zeigt sie den Text von „Standort aus“.
  Antippen öffnet bei abgelehnter Berechtigung die App-Einstellungen, bei
  abgeschalteter Ortung die Ortungseinstellungen. Beides kann der Browser
  nicht, die Texte sagen es schon.
* **Beim Zurückkommen wird die Berechtigung neu gelesen.** Wer in den
  Einstellungen erlaubt und zurückkommt, sucht sofort. Eine neue
  Systemabfrage löst das nicht aus.
* **Tutorial vor Karte:** die Karte wartet, solange das Tutorial noch kommen
  kann (nicht gesehen, Neuling, nichts gesammelt). `mapTourDone` der PWA ist
  `fact_tour_shown`; ein Bestandsgerät ohne gesehene Tour sähe die Karte dort
  nie. Hier kommt die Komposition (`bootstrap.dart`) dafür auf.
* **„Kein Fakt-Blatt offen“ entfällt:** die Akte ist hier eine eigene Route
  über der Karte und verdeckt die Karte ohnehin.
* **Gesperrt mit Grund, Tempo eingeschlossen.** Die Tempo-Sperre beim Tipp
  (P29 offen) ist gebaut, aber nicht als Toast unter der Münzpille, sondern
  als Zeile der Fakten-Karte, wie schon „GPS zu ungenau“ (E2): Knopf
  „Einsammeln“, Zeile `map.tooFast`, Tipp sammelt nicht. Der Toast hätte
  eine zweite Hinweisfläche nur für diesen einen Satz gebraucht, und die
  Karte steht beim Tipp auf einen Ballon im Radius ohnehin offen.
* **Nachtkarte gebacken.** `maplibre_gl 0.26.2` hat kein `setPaintProperty`
  (siehe `tool/bake_map_style.dart`), also backt das Werkzeug einen zweiten
  Stil mit der Nachtpalette, `assets/map/fact_map_style_night.json`. Gleiche
  Quellen (`tiles.openfreemap.org`), **kein Schlüssel**. Die Kartenfläche
  wählt nach `Theme.brightness`; beim Wechsel lädt sie den anderen Stil und
  legt die eigenen Ebenen danach neu auf. Die App steht heute fest auf hell
  (`app.dart`, `ThemeMode.light`), bis ein Theme-Schalter kommt; die
  Nachtkarte ist also verdrahtet, aber noch nicht zu sehen.
* **Avatar pausiert statt Ausbau.** Ausbauen hieße beim Zurückkommen
  700 KB Skript und eine neue WebGL-Szene. Pause hält die Schleife an
  (`FactAvatar.setPaused`), wenn der Kartenreiter nicht vorn ist oder die
  App im Hintergrund.
* **GPS stoppt im Hintergrund**, über `appForegroundProvider` in
  `lib/core/lifecycle/`. Auch der Strom des Startpunkt-Pickers der Jagd hält
  an.

## Befund

**E-85: „Er bleibt auf deinem Gerät“ stimmt nicht.** `collect_fact` bekommt
bei jedem Sammeln Breite und Länge (`supabase_collection_repository.dart`,
`p_lat`, `p_lng`) und prüft sie auf dem Server; gespeichert wird nur ein
Hash der Nutzlast (`private.command_begin`). Der Satz ist also schon heute
falsch. **Behoben mit P47 (J13):** die Karte zeigt `map.locPrime.bodyTrue` aus der
Ergänzung, DE „… Er geht nur beim Sammeln an FACT und wird dort nicht
gespeichert.“, EN „… It is only sent to FACT when you collect a story and is not
stored.“ Ein Test verbietet den alten Schlüssel im Code. Weder `Info.plist` noch
`AndroidManifest.xml` behaupten etwas Ähnliches. **Vorsicht bei P41:** schickt die
App den Standort für den Fußweg an den Server, ist auch dieser Satz wieder falsch.

## Am Gerät zu prüfen

Systemabfrage erst nach „Standort erlauben“; „Nur ungefähr“ unter Android
(dann bleibt die Genauigkeit über 100 m und die Pille sucht weiter); Rückweg
aus den Einstellungen; Stilwechsel hell/dunkel mit Ballons und Weglinie
(heute nicht auslösbar); Avatar-Schleife steht im Hintergrund (Akku); Ortung
steht im Hintergrund (Android-Symbol in der Statusleiste).
