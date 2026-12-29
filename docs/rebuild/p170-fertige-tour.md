# P170 Eine fertige Tour gehen

Plan vom 29.12.2026. Grundlage: E20 und E21 in `queue.md`, der Rundgang aus `nv1-rundgang.md` (Kürzel wie U13
und L22 stehen dort) und der Tabellenvorschlag D133. Hinter den Schaltern `discover` und `walking-tour`, beide ab
Werk aus.

## Was es gibt und was nicht passt

`TourPlan` und `TourRun` (`lib/features/tours/`) kennen nur den Rundweg: Start, Halte, wieder Start. Für eine
fertige Tour stören fünf Dinge.

| Heute | Fertige Tour |
|---|---|
| Ankunft heißt: wieder am Start (`isAtStart`, 50 m) | Die Tour hat ein eigenes Ziel |
| `TourPlan.ring` und `WalkingQuestion.tour` schließen den Kreis | Der Weg endet am Ziel. Die Funktion `walking-route` kann das schon, sie nimmt jede Punktfolge |
| `setOff` wirft bereits Gesammeltes aus der Route | Die Halte stehen fest, auch wer drei davon kennt, geht sie |
| `TourCollectionSynced` hakt jeden gesammelten Halt sofort ab | Ein schon gesammelter Halt ist erst erreicht, wenn man dort war |
| Dauer und Länge rechnet der Planer | Beides kommt fertig aus der Redaktion |

Gleich bleiben: der Speicher je Konto, die Fristen (24 Stunden, 7 Tage), Auslassen und Zurückholen, Abstecher, das
Ergebnis, „Weitergehen?“ nach einem Tag und die Regel „Schnitzeljagd oder Rundgang, nie beides“.

## Bau

**a) Modell und Zustand**
- `TourRun` bekommt zwei Felder, die fehlen dürfen: das Ziel (`goal`, Ort mit Namen) und die Kennung der fertigen
  Tour (`curatedId`). Ohne beide verhält sich alles wie heute, und ein gespeicherter Rundgang von gestern bleibt
  lesbar. Die Version der gespeicherten Form bleibt deshalb 1.
- Ankunft misst gegen das Ziel, sonst gegen den Start.
- Neues Ereignis „am Halt gewesen“: Bei einer fertigen Tour ist ein schon gesammelter Halt erreicht, sobald eine
  brauchbare Ortung in seinem Sammelradius liegt. Die Sammlung hakt dort nichts von selbst ab.
- `ActiveTourNotifier.startCurated(...)` geht ohne Vorschlag direkt los. Läuft schon ein Rundgang, passiert nichts:
  Die Frage stellt die Oberfläche vorher.
- `WalkingQuestion.tour` bekommt ein Ziel, die Karte zeichnet die offene Linie. Der Rundweg fragt wie bisher.

**b) Unterwegs**
- Nach dem letzten Halt heißt die Karte „Zum Ziel“ mit dem Namen des Ziels, nicht „Zum Startpunkt“.
- **Der nächste Halt bleibt zu, bis man da ist** (E20). Das gilt für alle offenen Halte einer fertigen Tour, die
  man noch nicht gesammelt hat: Vorschau und Akte zeigen Bild, Kategorie und „Öffnet sich, wenn du da bist“, nicht
  Titel und Text. Darunter steht „Trotzdem lesen“, damit schlechter Empfang niemanden aussperrt. Außerhalb einer
  laufenden fertigen Tour ändert sich nichts. Es ist eine Regel der App, keine Sperre auf dem Server.
- Die Liste aller Halte nennt offene Halte mit Nummer und Kategorie, ohne den Anreißer.
- Die eine Zeile vor dem Halt (`intro_line` in D133) steht auf der Karte unten, sobald man da ist.
- „Tour beenden“ steht ausgeschrieben, mit der vorhandenen Rückfrage.

**c) Tourseite**
- Der Knopf „Tour starten“ steht nur da, wenn die Tour gehbar ist: Schalter `walking-tour` an, mindestens drei
  Halte mit vorhandenen Fakten, ein Start und ein Ziel. Die Beispieltouren haben keine Fakten, dort fehlt er.
- Läuft schon etwas anderes, fragt derselbe Dialog wie vor einer Schnitzeljagd.
- Danach wechselt die App auf den Reiter Karte.
- `discover_home` und `tours` kennen sich nicht. Die Verbindung steht in `lib/app/`.

## Fälle

1. Start fern vom Halt 1: Die Tour läuft, die Karte führt zu Halt 1.
2. Alle Halte schon gesammelt: Die Tour lässt sich trotzdem gehen, Coins gibt es keine zweiten.
3. Ein Fakt der Tour ist archiviert: Der Halt gilt als weg, die Nummern bleiben (K6, L26).
4. Weniger als drei Fakten übrig: kein Knopf. Verschwinden sie unterwegs, greift `hasOnlyLostStops`.
5. Letzter Halt gleich Ziel: angekommen ohne weiteren Weg.
6. Ziel gleich Start: verhält sich wie der Rundweg.
7. Am Ziel vorbeigelaufen, bevor alle Halte dran waren: noch nicht fertig.
8. App beendet und wieder geöffnet: Halte, Ziel und Kennung sind noch da.
9. Gast meldet sich unterwegs an: Die Tour geht mit (wie heute).
10. Kein Standort oder nur ungefährer: Halte lassen sich über „Trotzdem lesen“ öffnen und auslassen.
11. „Trotzdem lesen“ öffnet die Geschichte, sammelt sie nicht und rückt den Zeiger nicht vor.
12. Schrift 2 auf 320 Pixel, Deutsch und Englisch: nichts abgeschnitten, Knöpfe mindestens 48 Pixel.
13. Vorlesehilfe: Der geschlossene Halt sagt Nummer, Kategorie und dass er sich vor Ort öffnet, nicht den Titel.
14. Schalter aus: kein Knopf, kein gelesener Stand, keine Anfrage (A1).

## Nicht hier

Ton, Meldungen am Halt (Stufe 1, eigenes Paket), echte Touren (D133), der Satz von einem Halt zum nächsten
(noch nicht entschieden).
