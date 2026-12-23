# P123c: Spielen, Karte, Fakt-Seite, Rätsel und Geschichte des Tages wie im Prototyp

Stand: 23.12.2026. Grundlage ist der Vergleich P119. Diese Datei behandelt den Bereich C.

## Kurz gesagt

Der Spielen-Tab heißt jetzt „Spielen“ und benutzt die aktuellen Texte des Prototyps. Die Geschichte
des Tages hat ihren Kopf mit dem Stadtbild. Auf der Karte steht die Figur weiter unten, und der
Kompass hat eine gezeichnete Nadel. Nach dem Sammeln erscheint das dunkle Blatt mit der Belohnung,
das bisher ganz fehlte.

Auf einem Gerät ist davon noch nichts gelaufen. Das betrifft vor allem die Lage der Figur, siehe
unten.

## Was sich geändert hat

| Punkt aus P119 | Ergebnis |
|---|---|
| 3 Spielen-Tab | Titel, Texte und Größen wie im Prototyp |
| 4 Geschichte des Tages | Kopf mit Stadtbild, 230 hoch, Name der Stadt und Bildnachweis. Ohne Bild steht dort ein Farbverlauf |
| 4 „Mehr aus einer Stadt“ | Aussehen angeglichen, erscheint weiter erst nach der Antwort (J134) |
| 6 kleine Schrift | in diesem Bereich mindestens 11 |
| 8 Kompass | gezeichnete Nadel, Fadenkreuz oder Blickrichtung, je nach Zustand |
| 9 Lage der Figur | bei 64 % der Höhe |
| 17 Startpunkt | Texte aus `hunt.spot.*` |
| 19 Jagd-Pille | gezeichneter Pfeil, „57 m“ mit Leerzeichen, im Deutschen „2,3 km“ mit Komma |
| 20 Nummer am Fakt | bleibt, siehe unten |
| E-348 | „Schnitzeljagd“ bricht bei größter Schrift auf 320 nicht mehr mitten im Wort |
| E-349 | Der Satz auf der Karte zum Ballon wächst bei großer Schrift mit |

### Bewegung

- Stempel der Tagesgeschichte 0,42 s, Wechsel zur nächsten Geschichte 0,32 s.
- Die Fakt-Seite fährt in 0,55 s von unten ein, das Rätsel in 0,32 s, die Tagesgeschichte in 0,34 s.
- Der Ballon dreht sich beim Einsammeln, danach springt die Belohnung auf.
- Wer in den Einstellungen des Handys weniger Bewegung wählt, sieht alles sofort.

Der Prototyp schließt diese Seiten ohne Bewegung. Die App lässt sie in 0,22 s nach unten gleiten, das
ist eine eigene Entscheidung.

### Lage der Figur

Der Wert steht in einer Konstante, `mapFocusHeightShare` in `lib/map/domain/map_viewport.dart`. Mit
0,5 ist die alte Lage zurück. Es ist ein Anteil und kein fester Abstand, weil die Figur auf einem
640 hohen Handy sonst hinter der Karte zum Ballon stünde. Horizont, Ballongruppen und die Übersicht
über einen Weg rechnen den Versatz mit. Die Karte im Creator ist unverändert.

## Was anders bleibt und warum

- **Nummer am Fakt:** Der Server liefert keine Nummer wie „GOE-004“. Die App zeigt deshalb die
  Kennung des Fakts.
- Kein Schritt „Allein oder mit Freunden“ (E3, J35), kein Thema „Wissenschaft“ (D15), Fließtext
  linksbündig (E-132).
- „Tipp anzeigen“ trägt kein „kostenlos“, weil ein Tipp hier Coins kostet (J30, J78).
- Die Farbe der Coins und der gesperrte Knopf im Rätsel sind dunkler, damit man sie lesen kann.
- Die kleinen runden Stadtbilder tragen keinen eigenen Nachweis. Er steht am großen Bild.
- Herzen, Kommentare und das große Foto auf der Fakt-Seite gehören nicht zu diesem Paket.
- Der Knopf „Kompass aus“ aus dem Prototyp fehlt weiter, er steht schon in der `queue.md` (Rest von
  P26e).

## Funde

| Nr. | Fund | Stand |
|---|---|---|
| E-370 | Die Quellenziffer im Fakttext wurde bei großer Schrift zweimal vergrößert | behoben |
| E-371 | Titel der Fakt-Seite, Name der Rätselart und Titel im Ergebnis der Jagd brachen bei größter Schrift mitten im Wort | behoben |
| E-372 | Der Prototyp schneidet den Textauszug auf dem Blatt nach dem Sammeln mitten im Wort ab und zeigt „[1]“ mit an | in der App richtig gebaut |
| E-373 | Kurze Namen wurden bei größter Schrift auf 320 gekürzt, oben auf der Karte „Mün…“ und auf der Karte zum Ballon „HISTORIS…“ | behoben |

## Fragen

- **J134:** Der Prototyp zeigt „Mehr aus einer Stadt“ schon vor der Antwort. Die App wartet, weil man
  die Frage von heute sonst überspringt (P64). Empfehlung: so lassen.
- **J135:** Fakt-Seite, Rätsel und Tagesgeschichte kommen jetzt von unten. Dafür geht auf dem iPhone
  das Zurückwischen vom linken Rand auf diesen drei Seiten nicht mehr, der Knopf bleibt. Android ist
  nicht betroffen, dort fehlt nur die Vorschau beim Zurückwischen. Empfehlung: so lassen und am
  Handy ausprobieren.

## Nicht geprüft

- Alles, was die echte Karte zeichnet: Lage der Figur, Tipps auf Ballons, Mitlaufen, Jagd und
  Übersicht mit dem neuen Versatz. Getestet ist die Rechnung, gesehen hat es noch niemand.
- Wie sich die Bewegungen auf einem Handy anfühlen und ob sie flüssig laufen.
- Die Bilder zum Vergleich kommen aus Tests mit den echten Schriften. Emojis erscheinen dort als
  Kästchen. Für Pause, Ergebnis, gelöste Tagesgeschichte und das Blatt nach dem Sammeln gab es kein
  Bild des Prototyps, dort wurde mit dem Quelltext verglichen.
