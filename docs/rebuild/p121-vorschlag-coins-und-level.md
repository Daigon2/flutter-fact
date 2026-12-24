# Coins, Level und Kiosk: Rechnung und Vorschlag

Stand 24.12.2026, Befund 5 aus dem Spielertest (P121). Geändert ist nichts. Alle Zahlen stammen aus dem Code. Die Rätsel in München (77) sind aus der Testtabelle `munich_density.dart` gezählt. Für Göttingen (28) habe ich die Gesamtzahl des Testers (105) genommen und München abgezogen.

## Empfehlung

Die drei Teile mit unerreichbarem oder kaum erreichbarem Level auf 5 oder 6 senken (Möglichkeit A). Dazu eine kleine Belohnung für die Geschichte des Tages (Möglichkeit C). Ab dem Start jede Woche ein paar neue Geschichten veröffentlichen, das ist reine Redaktion. An den Rätseln würde ich vorerst nichts drehen.

## Was es heute gibt

| Wofür | Coins | XP | Punkte |
|---|---|---|---|
| Geschichte gesammelt | 50 | 10 | 10 |
| Rätsel gelöst | 10, je Tipp 3 weniger, mindestens 1 | 0 | 0 |
| Eigene Geschichte veröffentlicht | 50 | 0 | 0 |
| Level 2 bis 10 | 50, 100, 150, 200, 300, 400, 500, 750, 1.000 | | |
| Geschichte des Tages, Lese-Serie, Medaillen | 0 | 0 | 0 |

## Was eine Stadt hergibt

| | Geschichten | Rätsel | Level-Coins | Summe | Höchstes Level |
|---|---|---|---|---|---|
| München (50 Geschichten, 77 Rätsel) | 2.500 | 770 | 500 | 3.770 | 5 |
| München und Göttingen (60, 105) | 3.000 | 1.050 | 800 | 4.850 | 6 |

Das gilt, wenn jemand jedes Rätsel ohne Tipp löst. Ganz ohne Rätsel sind es 3.000 und 3.800.

Der Kiosk verkauft 28 Teile für zusammen 18.800 Coins. 22 davon kosten höchstens 600 und zusammen 6.800. Die sechs großen kosten 12.000. Dass niemand alles kaufen kann, halte ich für richtig. Falsch ist etwas anderes: zwei Teile kann heute niemand bekommen, und ein drittes nur, wer in zwei Städten fast alles sammelt.

| Teil | Preis | Level | Heute erreichbar |
|---|---|---|---|
| Goldschnitt | 2.000 | 7 | nein, Level 7 braucht 75 Geschichten |
| Titel „Lebende Legende“ | 2.500 | 9 | nein, Level 9 braucht 145 |
| Goldene Spur | 2.000 | 6 | erst mit 52 Geschichten, also nur mit beiden Städten |
| Entdecker-Mantel | 2.500 | 5 | mit 35 Geschichten |

Ab Gold sind auch Medaillen außer Reichweite: Geschichtensammler Gold verlangt 200 Geschichten, der Weltenbummler Silber drei Städte.

## Wie schnell es geht

| Wer | Geschichten | Coins | Level |
|---|---|---|---|
| Erster Kauf (T-Shirt, 100) | 2 | 100 bis 130 | 1 |
| Wochenende, drei Jagden wie im Test | 14 | 1.070 | 3 |
| Wochenende, sehr ehrgeizig | 22 | 1.740 | 4 |
| Aus München, 5 Geschichten je Woche: nach 1 Woche | 5 | 380 | 2 |
| nach 4 Wochen | 20 | 1.460 | 3 |
| nach 10 Wochen, München leer | 50 | 3.770 | 5 |
| nach 12 Wochen, beide Städte leer | 60 | 4.850 | 6 |
| danach je Woche | 0 | 0 | 6 |

Einzeln gerechnet, ohne vorher etwas zu kaufen: Kappe nach 3 Geschichten, Sonnenbrille nach 4, Rucksack oder Funkeln nach 6, Schal nach 7, Fußspur nach 9, Ledereinband oder goldenes T-Shirt nach 21.

Der Anfang stimmt also. Dünn wird es nach dem ersten Wochenende, und zwar aus drei Gründen. Die Geschichte des Tages ist das Einzige, was jeden Tag neu ist, und sie bringt nichts. Die Wochenliste füllt sich nur mit neuen Geschichten: wer die Stadt durch hat, steht jede Woche bei null. Und die großen Ziele im Kiosk sind zum Teil gar keine.

## Möglichkeit A: Die großen Ziele erreichbar machen

Preise bleiben, nur drei Level sinken.

| Teil | Level heute | Vorschlag | Dann erreichbar mit |
|---|---|---|---|
| Goldene Spur | 6 | 5 | 35 Geschichten |
| Goldschnitt | 7 | 5 | 35 |
| „Lebende Legende“ | 9 | 6 | 52, also zwei Städten |

Wer München ganz spielt, kann sich eines der großen Teile leisten und behält etwas übrig. Alle zusammen schafft weiter niemand, man muss sich entscheiden.

- Aufwand: drei Zeilen im Katalog der Datenbank (Migration ohne neue Tabelle) und dieselben drei im mitgelieferten Katalog für Gäste.
- Risiko: keins für die Buchhaltung. Kommen später viele Städte dazu, sind die Teile leichter als geplant. Dann bekommen neue Teile die hohen Level.
- Wenn du die Level lieber lässt: Goldschnitt und „Lebende Legende“ bis dahin aus dem Verkauf nehmen, wie die Sticker.

## Möglichkeit B: Rätsel besser bezahlen

Leicht 10, mittel 15, schwer 25 Coins, dazu 5 XP je Rätsel.

- München brächte 4.900 Coins und Level 7, beide Städte rund 6.300 und Level 8. Ein Wochenende mit 14 Geschichten käme auf Level 4 statt 3.
- Dafür: Schwere Jagden lohnen sich endlich, und Goldschnitt würde ohne Änderung am Kiosk erreichbar.
- Dagegen: Es verschiebt deine Entscheidung, dass Rätsel keine XP bringen (J24). Es macht nur schneller fertig und gibt in Woche zwei keinen neuen Grund. Außerdem braucht der Server Preise je Stufe, das ist mehr als eine Zahl.
- Kleine Fassung: nur schwere Rätsel auf 20 Coins. Das sind in München 160 Coins mehr und ändert an den Leveln nichts.

## Möglichkeit C: Ein kleiner Grund für jeden Tag

Die richtige Antwort auf die Geschichte des Tages bringt 10 Coins, sieben Tage am Stück einmal 50. Kein XP, keine Punkte.

- Eine volle Woche sind 120 Coins, also eine Kappe alle neun Tage. Wer an vier Tagen schaut, bekommt 40.
- Nach 12 Wochen hat jemand aus München 6.290 statt 4.850 Coins, nach einem halben Jahr 7.970. Der Kiosk ist dann immer noch nicht leer.
- Ein neuer Bildschirm ist nicht nötig. Die Karte zur Geschichte des Tages zeigt das Ergebnis schon, dort käme eine Zeile dazu.
- Gebucht werden muss auf dem Server, mit dessen Datum. Die Lese-Serie liegt heute nur auf dem Handy und taugt dafür nicht. Für sieben Tage am Stück müsste der Server die richtigen Antworten zählen. Das ist eine neue Belohnungsregel und damit ein Vorschlag an Dairen.
- Risiko: Coins ohne Weg. 10 am Tag sind wenig genug, dass Spazierengehen sich weiter mehr lohnt (eine Geschichte ist fünf Tage wert).

## Was Woche zwei sonst trägt, ohne neue Bildschirme

1. **Neue Geschichten jede Woche.** Drei neue bringen etwa 200 Coins, 30 XP und 30 Punkte. Damit lebt auch die Wochenliste wieder, die zufällige Route nimmt neue Geschichten ohnehin zuerst. Nach einem halben Jahr läge jemand aus München bei Level 7 und 8.000 Coins. Code ist dafür keiner nötig, nur Vorrat: lieber zum Start fünf zurückhalten als alles auf einmal zeigen.
2. **Eigene Geschichten.** 50 Coins je veröffentlichter Geschichte gibt es schon. Gesagt wird es bisher nur im Creator.
3. **Gesperrte Rätsel.** Die Geschichte nennt jetzt die Uhrzeit, ab der man es noch einmal versuchen darf (E-638).

## Vergleich

| | Woche zwei | Große Ziele | Server | Neue Entscheidung nötig |
|---|---|---|---|---|
| A | nein | ja | kleine Datenänderung | drei Level |
| B | nein | teilweise | neue Preise je Stufe | hebt J24 auf |
| C | ja | nach und nach | neue Regel mit Zählung | Belohnung für tägliches Lesen |

A und C zusammen lösen beide Hälften des Befunds. A kann sofort, C braucht Dairen und kann nach dem Start kommen.

## Dabei aufgefallen

Der Schal für Rom (500 Coins) steht im Kiosk, obwohl Rom zum Start keine Geschichten hat. Er ist kaufbar und nicht falsch, wirkt aber verfrüht.
