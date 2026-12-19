# P68 Die Kontrastprüfung misst Verläufe (E-191)

Stand 19.12.2026. Bis P67 nahm `specifiedTextContrastGuideline`
(`test/support/text_contrast.dart`) als Grund die häufigste Farbe auf einem
Rand 2 bis 3 Pixel um den Textkasten. Unter einem Verlauf ist das eine Farbe
von vielen, und ein zu helles Ende ging durch (E-191, Intro-Knopf der
Stadtübersicht). P67 half sich dort mit einem eigenen Stützstellen-Test.
P68 baut die Prüfung selbst um. Schwellen (4,5 und 3 : 1) und die Regel für
große Schrift bleiben.

## Wie sie jetzt misst

1. Beim Gang durch den Renderbaum sammelt die Prüfung neben den Absätzen jede
   `RenderDecoratedBox` mit Verlauf (`BoxDecoration` oder `ShapeDecoration`
   mit `gradient`). Die Reihenfolge des Gangs ist die Malreihenfolge.
2. Liegt ein Absatz über einer solchen Fläche, wird die Fläche allein gemalt,
   mit ihrer Transformation an derselben Stelle wie auf dem Bildschirm und in
   derselben Auflösung wie das Bildschirmfoto.
3. Ob der Text wirklich auf diesem Verlauf steht, entscheidet das
   Bildschirmfoto: auf dem Rand um den Textkasten muss mindestens die Hälfte
   der Pixel mit der allein gemalten Fläche übereinstimmen (bis 4/255 je
   Kanal), und ebenso die Hälfte der Randpixel, an denen sich der Verlauf
   von der häufigsten Farbe unterscheidet. Ohne die zweite Bedingung ging
   eine deckende Karte in der Hauptfarbe des Verlaufs als Verlauf durch
   (gemessen im Test „verdeckter Verlauf“). Vorfahren, die ihren Verlauf
   als Vordergrund malen, zählen nicht.
4. Gründe sind dann alle deckenden Farben des Verlaufs in den Pixeln unter
   den Glyphen des Textstücks (`getBoxesForSelection` für den Bereich des
   `TextSpan`), nicht im ganzen Absatz. Ein breiter Absatz mit Schrift links
   wird nicht am hellen Ende rechts gemessen.
5. Die schlechteste Farbe entscheidet. Die Meldung trägt dann den Zusatz
   „(Verlauf)“, etwa `"1": 2.36 statt 3.0, Schrift #FFFFFF auf #F2920E
   (Verlauf), 18.0 px fett`.

Halbdurchsichtige Stellen eines Verlaufs (ein Schleier über einem Foto)
misst die Prüfung nicht: ihr Grund hängt vom Bild darunter ab. Verläufe, die
ein `CustomPainter` mit `Shader` malt, sieht sie ebenfalls nicht; unter Text
liegt im Moment keiner.

Test: `test/support/text_contrast_gradient_test.dart`. Vier Fälle: helles
Ende unter der Schrift fällt durch (vor dem Umbau grün durchgelaufen, also
rot), ein Verlauf, der überall reicht, besteht, das helle Ende neben der
Schrift zählt nicht, ein verdeckter Verlauf zählt nicht.

## Was durchfiel

Volle Suite nach dem Umbau: 26 Tests rot, alle aus drei Stellen.

| Stelle | gemessen | gebaut | neu | Fund |
|---|---|---|---|---|
| Zahl der Stadtkugel (Karte) | Weiß auf `#F2920E` 2,36, „120“ 2,31 | Lichtpunkt `#CF850C` statt `#F39C0E` | 3,16 / 3,11 | E-197, J65 |
| Unterzeile der Jagd-Blase | Weiß 88 % auf `#DC350C` 3,86 | deckendes Weiß | 4,61 | E-198 |
| Stationszeile im Kopf des Rätsels | Weiß auf `#EA3D11` 4,06 | `redFill` bei 70 statt `red` bei 60 Prozent | 4,74 | E-199, J65 |

Der Intro-Knopf aus E-191 misst in der neuen Prüfung 3,69 auf seinem
schlechtesten Stück unter der Schrift und besteht.

Den Lichtpunkt der Kugel hat die Prüfung in Schritten von 5 Prozent zu
Schwarz gefunden, wie `readableInkOn`; 15 Prozent ist der erste Schritt, der
besteht. `readableInkOn` selbst hilft hier nicht: Weiß ist auf Rot und Orange
schon die hellste Schrift, ändern lässt sich nur der Grund. Ob die Verläufe
so bleiben oder die Schrift dunkel wird, ist J65.

## Mutationsproben

Von Hand, jeweils rot, danach wiederhergestellt:

- Verlaufsfarben nicht berücksichtigt: „helles Ende unter der Schrift“ rot.
- Ganzer Absatz statt der Glyphen: „helles Ende neben der Schrift“ rot.
- Ohne die Bedingung für die unterscheidenden Randpixel: „verdeckter
  Verlauf“ rot (so beim Bauen gemessen).
- Die drei Korrekturen in `lib/` sind die Lage vor dem Umbau der Suite: 2
  Tests der Kugel, 6 der Jagd-Blase, 18 des Rätsels rot.
