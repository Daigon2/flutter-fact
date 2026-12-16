# P33 Tutorial neu

Spezifikation für P33 aus `docs/rebuild/queue.md`. Quelle ist die PWA am
Stand HEAD (16.12.2026), Pfade relativ zu `02_Frontend/app/`. Die vier
Commits: `f1265cf` (6 statt 9 Schritte, zeigt auf Ballons), `7ec853f`
(Spotlight, Start erst nach dem Sky-Fall, 4 Schritte, Knöpfe in der Blase),
`178702c` (nur für Neulinge und nur einmal), `35d734b` (Schritt 3 erklärt
den Rundgang statt der Münzen). Der Code steht in `screen-tour.jsx`
(419 Zeilen), die Neulingsregel in `app.jsx:80-104`, `:201`, `:928-933`.

Ersetzt wird das Tutorial mit neun Schritten aus Schritt 11 (Goethe-Hero,
Pfeile, Tipp-Hinweis, Schrittanzeige „SCHRITT n VON 9“). Davon bleibt nur
der Speicherschlüssel `fact_tour_shown`.

## Die vier Schritte

| # | Kennung | Ziel (Anker) | Spot | Texte |
|---|---|---|---|---|
| 1 | `you` | `DiscoveryAnchors.userMarker`, die Figurenbox | Kreis, Rand 16 | `tour.v3.you.title`, `.body` |
| 2 | `balloon` | `DiscoveryAnchors.balloon`, sonst `balloonPlaceholder` mit Muster-Ballon | Kreis, Rand 10 (Muster: 104 Durchmesser) | `tour.v3.balloon.title`, `.body`, `{m}` = 50 |
| 3 | `play` (v1) | `ShellTab.challenges.anchorId`, der Spielen-Tab | Pille, Rand 6 | `tour.step7.title`, `.body` (siehe unten) |
| 4 | `more` | Vereinigung aus `ShellTab.collection` und `ShellTab.challenges` | Pille, Rand 6 | `tour.v3.more.title`, `.body`, `{tabFacts}`, `{tabHunt}` |

Spot nach `tourSpotFromRect` (`screen-tour.jsx:44-52`): Kreis heißt
Durchmesser `max(b, h) + 2 * Rand`, Pille heißt Rechteck plus Rand mit Radius
`min(b, h) / 2`. Ring 2,5 Punkte `#E8380D`, 3 Punkte außerhalb des Lochs,
pulsiert in 1,8 s (`index.html:89`). Maske `rgba(14, 11, 9, 0.66)`.

**Schritt 1 fällt weg**, wenn die Figur beim Start der Tour nicht im Bild
steht (`screen-tour.jsx:165-173`), etwa ohne Ortung. Dann sind es drei
Schritte, und die Anzeige sagt „1 von 3“.

**Schritt 2 hat immer einen Ballon im Kreis** (`7ec853f`). Steht ein echter
Ballon im Bild, meldet `DiscoveryBalloonAnchor` ihn unter `balloon` an. Steht
keiner, meldet dasselbe Widget sein Ersatzrechteck unter der neuen Kennung
`balloonPlaceholder` an, und die Tour malt einen Muster-Ballon (Kategorie
Geschichte, `#E8380D`, `🏛️`) in den Kreis. Die Quelle legt den
Muster-Ballon rechts über die Figur; hier liegt er auf dem vorhandenen
Ersatzrechteck (45 % Breite, 55 % Höhe). Abweichung mit Grund: eine zweite
Platzregel neben der von `discovery_balloon_anchor.dart` wäre eine zweite
Wahrheit über dieselbe Stelle.

**Die Ziele werden laufend nachgemessen**, alle 120 ms wie in der Quelle
(`screen-tour.jsx:257-262`), weil Figur und Ballon sich mit der Kamera
bewegen. Ein fehlendes Ziel zeichnet den Schritt ohne Loch und ohne Ring,
die Blase steht dann in der Mitte (`:311-315`).

## Schritt 3 in v1: der Spielen-Tab

Die Quelle zeigt in Schritt 3 auf den Rundgang-Knopf im Modus-Umschalter
(`mode-tour`, Text `tour.v3.route.*`). Nach J6 ist der Umschalter in v1 aus
(`MapMode.switcherVisible = false`), es gibt den Knopf also nicht. Gebaut
ist die Empfehlung aus J6: Schritt 3 zeigt auf den Spielen-Tab.

Für einen Spielen-Schritt hat die PWA-Tour mit vier Schritten keinen
Wortlaut. Es gibt aber einen in der Quelle, der genau das sagt: Schritt 7 der
alten Tour, `tour.step7.title` „Gegen Freunde.“ / „Versus friends.“ und
`tour.step7.body` „„Spielen“ unten startet eine Schnitzeljagd mit deinen
Leuten.“ / „“Play” at the bottom starts a scavenger hunt with your crew.“
Beide Schlüssel stehen in `translations.jsx` in beiden Sprachen und kommen
über den Generator. Es ist also kein neuer Text erfunden und kein
Ergänzungsschlüssel nötig.

Der Haken war: Schritt 4 der Quelle nennt Spielen ein zweites Mal. Seit P47 (J10,
16.12.2026) heißt er `TourSteps.journal` und handelt nur vom Reisebuch:

| | DE | EN |
|---|---|---|
| Loch | nur der Reiter Reisebuch | |
| Titel `tab.facts` | Reisebuch | Travel Book |
| Text `tour.journal.body` | Im Reisebuch findest du jede Geschichte wieder, die du gesammelt hast. | Your Travel Book keeps every story you've collected. |

Den Text hat Janek entschieden. Der Titel ist der vorhandene Name des Reiters, weil
der alte („Reisebuch und Spiele“) nicht mehr passte. Im Englischen heißt der Reiter
„Travel Book“ und der Satz sagt „travel journal“: Frage J32.

Schaltet jemand `MapMode.switcherVisible` an, kommt Schritt 3 der Quelle
zurück (`route`, Anker `DiscoveryAnchors.modeTour`, Text `tour.v3.route.*`
mit `{tabTour}` = `map.mode.tour`), und mit ihm der alte Schritt 4 (`more`), weil
sonst niemand das Spielen erklärte. `TourSteps.forSwitcher` hält beide Fälle.

## Sprechblase

`screen-tour.jsx:303-416`.

| Teil | Wert |
|---|---|
| Breite | `min(Rahmen - 32, 320)`, links mindestens 16 vom Rand |
| Lage | Spot in der oberen Hälfte: darunter, sonst darüber, Abstand 16; ohne Spot mittig |
| Spitze | 16 x 16, um 45° gedreht, 7 über den Rand, waagerecht 22 bis Breite - 22 auf die Spotmitte |
| Fläche | `#FFFDF9`, Radius 20, Innenabstand 16 / 18 / 14 |
| Anzeige | `tour.v3.stepOf` („1 von 4“), JetBrains Mono 11, 600, `#B83A2E`, Großbuchstaben, Laufweite 0,08 em |
| Titel | `tour.v3.<id>.title`, Nunito 900, 20, `#15171A`, Zeilenhöhe 1,18 |
| Text | DM Sans 500, 15, Zeilenhöhe 1,45, `#3A332C` |
| Punkte | 6 x 6, aktiv 18 breit `#E8380D`, sonst `rgba(21, 23, 26, 0.18)` |
| Überspringen | `tour.skip`, Textknopf `#7A6F64`, DM Sans 600, 14, mindestens 44 hoch, fehlt im letzten Schritt |
| Weiter | `tour.v3.next`, im letzten Schritt `tour.v3.done`; Pille `#E8380D`, weiß, Nunito 900, 16, Schatten `0 3 0 #A82508`, mindestens 44 hoch |

Für große Schrift (2,0 bei 320 Punkten Breite) brechen Punkte und Knöpfe in
eine zweite Zeile um, und die Blase scrollt in sich, wenn sie höher wird als
der Platz neben dem Spot. Die Quelle kennt keinen der beiden Fälle.

## Bedienung

- **Tipp neben die Blase** schaltet weiter (`:325`), im letzten Schritt
  beendet er die Tour.
- **Weiter** schaltet weiter, **Los geht’s** beendet.
- **Überspringen** beendet sofort (`:396-404`).
- Beide Enden schreiben `fact_tour_shown = true` (`:276-280`). Danach kommt
  die Tour nie wieder.
- Während die Tour steht, ist die Tab-Leiste nicht bedienbar; der Tipp
  landet auf der Tour.
- Fokus liegt bei jedem Schritt auf „Weiter“ (`:268-272`).

## Auslöser

Die Tour erscheint, wenn alles zugleich gilt:

1. `fact_tour_shown` ist nicht gesetzt.
2. **Neuling** (siehe unten).
3. **Die Karte steht nach dem Sky-Fall.** Die Quelle wartet, bis die Figur
   600 ms ruhig steht und der Zoom mindestens 15 ist, spätestens 8 s
   (`useTourMapSettled`, `:107-145`). Der Neubau hat keinen Leerlauf-Strom
   der Kamera; `MapPage` meldet deshalb `mapSettledProvider`, sobald der
   Sky-Fall abgegeben ist und seine Dauer (900 ms) plus 600 ms Ruhe vorbei
   sind. Ohne Ortung gibt es keinen Sky-Fall; dann meldet `MapPage` 8 s,
   nachdem die Karte lebt, wie die Quelle. Liegt der Kartenzweig dann
   nicht vorn, wartet die Meldung, bis er wieder vorn liegt.
4. Die Sammlung ist leer. Ein Konto mit Fortschritt ist nie Neuling
   (`app.jsx:928-933`); kommt eine Sammlung an, merkt sich die App beides,
   Tour gesehen und Neuling beendet.

### Wer ist Neuling

`178702c`, `app.jsx:80-104`, übernommen mit denselben Schlüsseln:

- Beim Start schreibt `bootstrap()` einmal je Gerät `fact_device_seen`. War
  das Gerät vorher unbenutzt (keiner der Schlüssel `fact_has_launched`,
  `fact_tour_shown`, `fact_collected`), schreibt es zusätzlich
  `fact_first_launch_at` mit der Zeit in Millisekunden.
- Neuling ist, wessen `fact_first_launch_at` weniger als drei Tage alt ist.
  Wer zwischendurch schließt, bekommt die Tour beim nächsten Start noch.
- `fact_device_seen` überlebt das Abmelden; ein Bestandsgerät wird nie
  wieder Neuling.
- Die Quelle prüft zusätzlich `fact_user`. Den Schlüssel gibt es im Neubau
  nicht; die Sitzung liegt bei Supabase. Wer sich auf einem frischen Gerät
  mit einem alten Konto anmeldet, ist also zunächst Neuling, bis seine
  Sammlung vom Server kommt (Punkt 4). Das ist dieselbe Regel wie in der
  Quelle, nur ohne die Abkürzung über `fact_user`.

**Weggefallen:** das erneute Abspielen aus dem Profil (`app.jsx:1297-1302`).
Der Neubau hat den Profilpunkt nicht; wenn er kommt, setzt er die Merkung
zurück und braucht dafür ein Gegenstück zu `markTourSeen`.

## Bewegung reduzieren

Ohne Pulsieren des Rings, ohne Gleiten des Spots, ohne Einblenden der Blase
(`:317`, `:340`, `:360`). Die Tour selbst erscheint trotzdem.

## Was wegfällt

`TourHeroStep`, `TourAnchoredStep`, Pfeil und Pfeilgeometrie, Hero-Ansicht,
das untere Chrome mit Tipp-Hinweis und Punktreihe, das Überspringen oben
rechts und die Ergänzungsschlüssel `tour.stepCounter`, `tour.step1.meta`,
`tour.step9.meta`. Die alten Texte `tour.step1` bis `tour.step9` bleiben in
den erzeugten Tabellen, weil die PWA sie noch führt; benutzt wird davon nur
noch `tour.step7`.
