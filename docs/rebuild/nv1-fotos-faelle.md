# Fotos, Bildrätsel, Damals/Heute: Fälle und Tests

Gehört zu `nv1-fotos.md`, Stand 23.12.2026. Regeln und Zahlen stehen dort in 4 und 4d, hier steht, was in
welcher Lage passiert und welcher Test es beweist.

## 1. Tests für Nachweis und Damals/Heute (F1 bis F3)

**F1, Naht: das Nachweis-Widget und die Fakt-Seite.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| N1 | CC BY-SA 4.0 mit Urheber, Lizenzlink, Quelle, Änderung | gezeigt | alles da, beide Links öffnen, kein „©“ |
| N2 | gemeinfrei ohne Urheber | gezeigt | „Urheber unbekannt“, „gemeinfrei“ |
| N3 | unbekannter Lizenztext | gezeigt | Text ohne Link, kein Fehler |
| N4 | Link lässt sich nicht öffnen | getippt | Satz mit der Adresse, wie bei den Stadtbildern |
| N5 | Nachweis verrät die Lösung, Rätsel offen | getippt | erst der Warnsatz, dann die Quelle |
| N6 | dasselbe, Rätsel gelöst | gezeigt | alles sofort |
| N7 | Titelbild ohne Unterschrift und ohne Rolle `historical` | Fakt-Seite offen | kein „Historisches Foto“, kein „© Wikimedia“ |

**F2, Naht: Fakt-Seite und Route, Ersatz hinter `ThenAndNowRepository`, Bilder aus dem Test.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| H1 | gesammelter Fakt mit Damals-Bild | Fakt-Seite offen | Knopf „Damals & Heute“, darunter „So sah es hier früher aus“ |
| H2 | kein Bild; Frage gescheitert; Schalter aus; Fakt nicht gesammelt | Fakt-Seite offen | je kein Knopf und keine Meldung |
| H3 | Adresse direkt geöffnet, Fakt nicht gesammelt oder ohne Bild | geladen | Fakt-Seite |
| H4 | Schalter aus | Adresse direkt geöffnet | Karte |
| H5 | nur Damals-Bild | geöffnet | Bild, Jahr, Bildtext, Nachweis, kein Griff |
| H6 | Heute-Bild zugeordnet | Griff auf 20 % gezogen | Vorhang bei 20 %, Zoom unverändert |
| H7 | Heute-Bild mit anderem Seitenverhältnis | geöffnet | gleicher Rahmen, nichts verzerrt |
| H8 | zugeordnetes Heute-Bild lädt nicht | geöffnet | Damals-Bild ohne Griff |
| H9 | Damals-Bild lädt nicht | „Nochmal“ getippt, Netz ist da | Bild erscheint; vorher Text und Nachweis lesbar |
| H10 | Querbild | „Drehen“ | Bild um 90° gedreht, Knöpfe bleiben erreichbar |
| H11 | Zoom 4 | Plus getippt, Doppeltipp | bleibt 4, zurück auf 1 |
| H12 | Screenreader | Griff erhöht | Schritt von 10 %, Alternativtext am Bild, Schließen erreichbar |
| H13 | 320 dp und Schrift 3,0, langer Bildtext | geöffnet | kein Überlauf, Bild mindestens 40 % hoch |
| H14 | Englisch | geöffnet | Jahr, Bildtext und Knöpfe englisch |
| H15 | Fakt wird archiviert, während die Ansicht offen ist | neu geladen | Ansicht bleibt bis zum Schließen, danach wie die Fakt-Seite |

**F3, Naht: `viewingGuide` und `deviceHeadingOf`, reine Funktionen. Die Anzeige einmal als Widget (V13, V14).**

| Nr. | Gegeben | Dann |
|---|---|---|
| V1 | 1000 m, 1001 m | `walk`, `far` |
| V2 | von außen 16 m und 15 m; von innen 25 m und 26 m | `walk`, am Standpunkt; am Standpunkt, `walk` |
| V3 | Abweichung 16° und 15°; vorher passend 20° und 21° | `turn`, `aligned`; `aligned`, `turn` |
| V4 | Soll 350°, Ist 5° und umgekehrt | 15°, `aligned`, einmal je Richtung |
| V5 | Soll 90°, Ist 0° und 180° | nach rechts, nach links |
| V6 | Abweichung genau 180° | nach rechts, immer gleich |
| V7 | am Standpunkt, 0,7 m/s, 0,8 m/s, unbekannt | `turn`, `hold`, `turn` |
| V8 | 40 m weg, 1,4 m/s | `walk`, nie `hold` |
| V9 | Genauigkeit 30 m und 31 m; Ortung 60 und 61 Sekunden alt | gilt, `unknown` |
| V10 | Uhr zurückgestellt, Ortung aus der Zukunft | gilt |
| V11 | kein Kompass | am Standpunkt „Schau nach Nordosten“ |
| V12 | alle 45°, Handy um 0, 30, 60, 80, 90 und 100° gekippt, dazu gerade oder 10 und 20° schief; Handy auf der langen Seite | gerade genau, flach wie bisher, schief höchstens 15° daneben; keine Richtung |
| V13 | Zugriff während der Ansicht entzogen; App im Hintergrund | kein Pfeil; Kompass hört auf und läuft danach weiter |
| V14 | zweimal hintereinander `aligned` | eine Ansage, Haken und Text neben der Farbe |

**Nur am echten Handy zu sehen.** Kein Test im Repository kann das zeigen, weil der Sensor fehlt:

- Stimmt die Reihenfolge der Achsen? Flach nach Norden, Osten, Süden und Westen halten, dann dasselbe hochgehalten,
  einmal Android und einmal iPhone. Die Karte und der Pfeil müssen beide Male in dieselbe Richtung zeigen.
- Dreht sich die Karte mit? Bis zum 23.12. war der Kompass in der App gar nicht angeschlossen (E-425).
- Zappelt der Rahmen, wenn man still am Standpunkt steht?
