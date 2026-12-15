# P26 Kamera: PWA-Stand und Abstand zum Neubau

Gelesen am 15.12.2026 im Lese-Repo, Stand `e24d67d`, Datei
`02_Frontend/app/screen-map.jsx`, sofern nicht anders angegeben. Quelle
sind die Diffs von `7e9be61`, `a93995f`, `168abf0`, `89921fd`, `cd5b640`
und `b22338b` und der Code an HEAD.

## PWA heute

- **Start:** Zoom 14, Neigung 35, Richtung 0 (`:2924-2937`), an der
  zuletzt bekannten Position `fact_last_pos`, sonst München.
- **Heimatzoom** `MAP_HOME_ZOOM = 17.4` (`:753`). Die Geschichte:
  16,5, dann 17, dann 17,15, dann 17,4.
- **Sky-Fall:** nach 60 ms `flyTo` auf Heimatzoom, Neigung 58, Richtung 0,
  `speed 4.2`, `curve 1.2` (`:2989-3004`). Einmal je Start.
- **„Zurück zu mir“** (`recenter`, `:4717-4734`): Zoom ist der vor der
  Übersicht gemerkte oder der Heimatzoom (früher `max(zoom, 15)`), 500 ms,
  Richtung 0 bei Norden oben, sonst die Blickrichtung. Kamera folgt danach
  wieder.
- **Kameramodus** `follow | free | overview` (`:2116`). Ziehen mit dem
  Finger schaltet auf `free`, ebenso der Flug zu einem Fakt (Zoom 17,
  1200 ms) und der Flug zu einer Stadt (Zoom 14,5, 1600 ms).
- **GPS folgt** nur außerhalb von `free`: mehr als 12 m seit der letzten
  Kamerafahrt, mehr als 800 ms seit der letzten Fahrt, 900 ms Fahrt
  (`:4008-4028`). Vor `89921fd` riss die Karte auch nach dem Verschieben
  zurück.
- **Ausrichtung** `orient`: `north | heading`, gespeichert unter
  `fact_map_orient` (`storage.jsx:242-243`), **ohne Eintrag Norden**
  (seit `cd5b640`). Nur bei `follow` und `heading` dreht der Kompass die
  Karte (Totzone 1,5°, Glättung 0,25).
- **Kompass-Knopf** (`:4738-4749`): nicht im Folgemodus (oder von Hand
  gedreht) heißt „zurück zu mir“; im Folgemodus schaltet er zwischen
  Norden und Blickrichtung um, speichert die Wahl und dreht in 500 ms.
  Kein langer Druck mehr. Beschriftung `map.myLocation`, im Folgemodus
  `map.compass.toNorth` bzw. `map.compass.toHeading`
  (`translations.jsx:147-149`).
- **Antippen der Figur:** nicht im Folgemodus „zurück zu mir“, sonst Jubel.
- **Übersicht** gehört zu „Weg zeigen“ (P27, P41), nicht zu P26.

## Neubau vorher

- `skyFallZoom = 16.5`, Sky-Fall 900 ms ohne Verzögerung
  (`map_camera_intents.dart:58`, `:93`).
- Zurück zu mir `max(zoom, 15)` in 400 ms, ohne Richtung (`:105`, `:108`).
- Langer Druck setzt hart auf Zoom 15, Neigung 30 zurück (`:111-117`).
- Kein `free`-Modus: GPS folgt auch nach dem Verschieben
  (`map_page.dart:961`). Keine gespeicherte Ausrichtung, die Karte dreht
  praktisch immer mit.

## Schnitt

- **P26a** Werte: Heimatzoom 17,4 für Sky-Fall und „zurück zu mir“,
  500 ms, Richtung 0.
- **P26b** Modus `free`: Ziehen hält die Kamera fest, „zurück zu mir“ und
  die Figur holen sie zurück.
- **P26c** Ausrichtung Norden/Blickrichtung je Gerät, Kompass-Knopf wie
  oben, langer Druck entfällt, Beschriftungen.
