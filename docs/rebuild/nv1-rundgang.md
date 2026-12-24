# Rundgang (Schritte 41 bis 44): was der Prototyp kann und wie wir ihn bauen

> Das Einrichten (Abschnitte 4 und 4c, RG5) ersetzt `p133-einrichten.md`, siehe dort Abschnitt 9.

Stand 23.12.2026, am selben Tag nachgeschärft (4a bis 4c, Fälle und Tests in `nv1-rundgang-faelle.md`). RG1 bis RG4 sind gebaut, was dabei anders wurde, steht in 7a. Quelle ist der Prototyp unter `02_Frontend/app/` (Stand `e24d67d`). `sm` steht für
`screen-map.jsx`, `tp` für `tour-planner.js`. Janeks Entscheidungen vom 19.10.2026 heißen
R5, R6 und R10 (`06_Planung/Grill_Runde5` und `Grill_Runde10`). Die beiden älteren
Spezifikationen (13.05. und 28.06.) sind dort überholt, wo R5 bis R10 etwas anderes sagen.

## 1. Was er heute tut
**Hinein.** Auf der Karte liegt der Umschalter „Entdecken / Rundgang“ (`sm:5153-5193`),
während einer Schnitzeljagd ist er weg. Ein Tipp auf „Rundgang“ öffnet das Planungsblatt
(`sm:1055-1382`). Das Tutorial zeigt in Schritt 3 auf den Knopf (`screen-tour.jsx:23-28`).

**Planen.** Startpunkt ist der eigene Standort oder ein „Anderer Ort“ (`sm:1387-1555`):
bekannte Startpunkte (40 in 9 Städten, `tour-starts.jsx`), Suche nach Geschichten und
Adressen oder ein Tipp auf die Karte. Zeit: 60, 90, 120, 180 Minuten oder in
Zehnerschritten von 30 bis 300. Dazu Themen oder eine von 15 fertigen Routen
(`hunt-routes.jsx`). Das Ergebnis ist immer ein Rundweg zurück zum Start.

**Ansehen.** Nummerierte Stopps, gestrichelte Linie, „9 Stopps · 2,1 km · ca. 84 Min“.
Stopps lassen sich entfernen, mit „+ 1 Stopp“ ergänzen (R6-5) und auf der Karte zeigen.

**Gehen.** „Tour starten“ (`sm:4925`) braucht eine Ortung. Unten steht die türkise Karte
„Stopp 1 / 9“ (`sm:5897-5919`), darüber ein Abzeichen mit Metern, Stopps und Minuten
(`sm:5258`), dahinter ein Blatt mit Liste und „Beenden“ samt Rückfrage (`sm:5297-5448`).
Innerhalb von 18 m springt die Geschichte auf (`sm:2362-2391`), Einsammeln bringt 50
Münzen. Die Akte trägt „Tourstopp 2 von 9“ oder „Abstecher am Weg“
(`screen-fact.jsx:511-526`, R6-4). Rätsel sind abgeschaltet (`sm:1016`, R6-1).

**Heraus.** Nach dem letzten Stopp kommt „Tour geschafft!“ mit „Fertig“ (`sm:5770-5815`).
Der Rückweg zum Start fehlt dann. Eine Belohnung für den Rundgang selbst gibt es nicht.

**Rand.** Gäste und Konten verhalten sich gleich. Ohne Ortung lässt sich mit gewähltem
Startpunkt planen, aber nicht losgehen. Wo nichts liegt, steht `tour.noStops`; unter sechs
Geschichten im Umkreis von 1 km bietet das Blatt Startpunkte an (`sm:2555`). Ohne Netz plant
er weiter, Adresssuche und Weg fallen aus. Der Plan hält laut Code 24 Stunden (`sm:2180-2190`).

## 2. Was probiert ist und was nur gelesen
**Probiert** im Browser ohne Fenster (412 × 915, hell, Zugriffe auf Server und Routendienst
gesperrt): Umschalter, Planen, Startpunkte, Kartentipp, Vorschau, Start, kompletter Gang
über alle Stopps, Stopp 3 vor Stopp 1, Neuladen unterwegs, Wechsel zu „Entdecken“, Plan aus
München in Göttingen geöffnet, Ortung mitten im Gang weg, Englisch.

**Gerechnet** in Node mit den 827 Fakten, die der Prototyp mitbringt (München, Göttingen):
Zeiten von 30 bis 300 Minuten, Themen, Startpunkte, Wiederholbarkeit, dünne Gegenden, dazu
ein besserer Suchalgorithmus zum Vergleich. Alle diese Fakten haben weder Qualitätsnote noch
Genre. 636 von ihnen fehlt die `id`; für die Messung bekamen alle eine künstliche.

**Gemessen** ist auch der Umweg gegenüber der Luftlinie: Wegenetz aus den Kartenkacheln, 3-m-Raster,
kürzester Weg für 244 Teilstücke von acht Startpunkten. Ein Routendienst war nicht beteiligt.

**Nur gelesen:** Hinweis-Blatt mit bezahlten Hinweisen, Vorlesen ab 150 m, Adresssuche,
Jagd neben einem laufenden Rundgang, verweigerte Ortung, fertige Route im Blatt, dunkles
Design, echter Weg vom Routendienst.
**Gar nicht geprüft:** Akku, echtes Telefon, echter Spaziergang.

## 3. Fehler und Lücken
| Nr. | Befund | Beleg | Lösung |
|---|---|---|---|
| E-375 | **Derselbe Wunsch ergibt andere Routen.** Der Planer nimmt bei Gleichstand, was zuerst in der Liste steht, und plant nach 150 m Bewegung und nach jedem Start neu. | 50 Läufe mit gemischter Reihenfolge: 38 verschiedene Routen. Start um 50 m verschoben: im Mittel bleiben 12 % der Stopps gleich. | Feste Reihenfolge nach Fakt-Nummer. Ein gezeigter Vorschlag bleibt stehen, bis jemand „Neu planen“ tippt. |
| E-376 | **App geschlossen, Rundgang weg.** Nur der Wunsch wird gemerkt, nicht der Gang. Und die 24 Stunden beginnen bei jedem Öffnen neu. | Neu geladen: kein Rundgang, danach zehn andere Stopps. Ein 23 Stunden alter Plan war nach dem Öffnen 8 Sekunden alt. | Laufenden Rundgang wie die Schnitzeljagd sichern. Die Frist zählt ab der letzten eigenen Änderung. |
| E-377 | **Kein Stopp lässt sich auslassen.** Ein Stopp hinter einem Zaun verhindert den Abschluss. Wer Stopp 3 zuerst erreicht, wird zu Stopp 1 zurückgeschickt. | Durchgespielt; im Code gibt es keine Funktion dafür. | „Auslassen“, und weiter geht es immer hinter dem zuletzt erreichten Stopp. |
| E-378 | **Der Rundgang verrät die Geschichten.** Vorschau, Liste und Karte zeigen volle Titel, der Tipp auf eine Nummer öffnet die Akte mit dem ersten Absatz. Englische Nutzer lesen deutsche Titel, wenn die Übersetzung fehlt. | Aus 709 m Entfernung gelesen; `sm:1221`, `sm:4551`. | Vor dem Sammeln nur Kategorie, Entfernung und Anreißer, dieselbe Teaserkarte wie beim Entdecken. |
| E-379 | **Stillstehen zählt als Laufen.** Jede Bewegung über 2 m wird addiert (`sm:3975-3981`). | 60 Ortungen mit 4,5 m Streuung am selben Fleck: „499 m gelaufen“. | Erst ab 25 m oder der vierfachen Messungenauigkeit zählen, siehe Abschnitt 4. |
| E-380 | **Ohne Ortung und in der falschen Stadt läuft alles weiter.** | Start in Göttingen mit Münchner Plan ging, die Karte sagt „395,4 km“. Ohne Ortung stand nach zwölf Sekunden unverändert „Aktiv“. | Ab 10 km kein Start. Ohne brauchbare Ortung ruht die Anzeige und sagt warum. |
| E-381 | **Die Luftlinie gibt sich als Weg aus.** Scheitert der Routendienst, zeichnet die Karte still gerade Linien. Der Hinweistext spricht von einer blauen Linie, sie ist orange. | `sm:192`, `translations.jsx:1029`. Echte Wege sind im Mittel 1,43-mal so lang wie die Luftlinie, jedes zehnte Teilstück mindestens 1,86-mal. | „Luftlinie“ dazuschreiben, Faktor 1,35 statt 1,3, Zeiten mit „ca.“. |
| E-382 | **Themen und fertige Routen halten nicht, was sie sagen.** Unter fünf passenden Fakten verschwindet das Thema ohne ein Wort. Eine fertige Route ist nur ein Kreis auf der Karte und ignoriert die Zeit. | „Natur“ am Marktplatz Göttingen: 0 von 6 Stopps passen. „Bier & Braukunst“ hat dieselben fünf Stopps wie „Altstadt Klassiker“; einer handelt von Bier. | Ehrlich melden, wie viele Stopps passen. Fertige Routen mit fester Stoppliste (J137). |
| E-383 | **Die Karten kommen sich in die Quere.** Im Modus „Entdecken“ verdeckt die Karte zum nächsten Fakt die Stopp-Karte. Bei Ankunft gewinnt der nächste Fakt, auch wenn er nicht zum Rundgang gehört. Ein Tipp auf den Ballon eines Stopps bietet bezahlte Hinweise an, obwohl R6-1 das ausschließt. | Letzten Stopp von Hand sammeln müssen, weil ein Nachbar aufsprang; `sm:5924`, `sm:3421-3428`. | Eine Karte unten, Stopp vor Abstecher, keine Hinweise. |
| E-384 | **Suchtext und Standort gehen direkt an fremde Dienste.** Die Adresssuche fragt aus der App heraus, der Weg samt Startpunkt liegt ohne Ablauf im Gerätespeicher. | `sm:1424`, `sm:4620-4638`, `sm:161-194`. | Nur über `place-search` und `walking-route`, kein Weg wird gespeichert. |

**Kleineres, gleich mit erledigt.** 300 Minuten ergeben 20 Stopps und nur 234 Minuten, weil
bei 20 Schluss ist. „+ 1 Stopp“ sprengt die Zeit: 60 Minuten plus fünf Stopps sind 86.
Die Zeit umstellen löscht alle Handänderungen. Liegt ein Stopp am Start, verdeckt seine
Nummer die Startfahne. „Rundgang“, „Tour“ und „Stadtführung“ stehen nebeneinander.

**Kein Weg zum Schummeln oder für doppelte Belohnung.** Münzen kommen allein vom Einsammeln, und
darüber entscheidet in der App `collect_fact`. Ein Rundgang verdient nichts dazu.

**Der Algorithmus selbst ist gut genug.** Eine aufwendigere Suche fand über 33 Fälle 5,5 %
mehr Stopps (362 statt 343) bei 3 % weniger Weg und brauchte bis zu 300 ms statt 13 bis 63.
Das lohnt nicht. Wir übernehmen das Verfahren und beseitigen seine Fehler.

## 4. Wie wir es besser bauen
**Begriffe, überall gleich.**

| Begriff | Bedeutung |
|---|---|
| Rundgang | Der Modus und das Ergebnis: ein Weg über mehrere Stopps, zurück zum Startpunkt |
| Startpunkt | Wo der Rundweg beginnt und endet; eigener Standort, bekannter Ort, Suche oder Kartenpunkt |
| Vorschlag | Eine berechnete Route, noch nicht begonnen; sie ändert sich nur auf Wunsch |
| Laufender Rundgang | Ein begonnener Vorschlag mit dem Stand jedes Stopps |
| Stopp | Ein Fakt auf der Route: offen, erreicht oder ausgelassen |
| Abstecher | Ein Fakt am Weg, der kein Stopp ist |
| Themenroute | Von der Redaktion festgelegte Stoppliste mit Namen |

„Tour“ heißt im Code heute das Tutorial (`lib/app/onboarding/tour_*.dart`). Diese Klassen
heißen künftig `Tutorial…`, damit das Wort dem Feature `tours` gehört.

**Planen**

1. Umschalter, Planungsblatt, Vorschau und Stopp-Karte sehen aus wie im Prototyp.
2. Zeiten 60, 90, 120, 180 bleiben, der Regler geht von 30 bis **240** statt 300. Vier Stunden
   füllt der Planer noch (gemessen 218 Minuten), fünf nicht mehr.
3. Rechnung: 4,2 km/h, Luftlinie mal **1,35**, **6 Minuten** je Stopp, höchstens 20 Stopps.
   Mit 1,3 lag die Ansage bei 17 Rundwegen in München und Göttingen zwischen 9 % über und
   10 % unter dem gemessenen Weg, am Englischen Garten rund 20 % darunter.
4. In den Topf kommen freigegebene, nicht archivierte Fakten mit Ort. Gesammelte und eigene in
   Prüfung bleiben draußen, wie heute (`sm:2509-2512`), dazu solche, deren Sammeln noch wartet.
5. Abstände, Teilstücke und Umkreis stehen genau in Abschnitt 4a.
6. **Neu:** Fakten nach Nummer sortieren, bei Gleichstand gewinnt die kleinere. Nach dem
   Glätten der Reihenfolge noch einmal auffüllen. Endet der Ring höchstens 50 m vor dem Start,
   wird er umgedreht, dann ist dieser Stopp die Nummer 1.
7. Ab drei Stopps gibt es einen Rundgang. Reicht nur die Zeit nicht, steht da: „In 30 Minuten
   geht hier kein Rundgang. Ab 60 Minuten schon“, mit Knopf dafür. Sonst: „Hier liegen zu wenige Geschichten
   für einen Rundgang“, mit den drei nächsten Startpunkten. In Göttingen passiert das 3 km
   vom Marktplatz in 21 von 24 Richtungen, bei 2 km in einer.
8. Bleibt der Vorschlag über 15 % unter der gewünschten Zeit, sagt das Blatt es: „Mehr als 82
   Minuten geben die Geschichten hier nicht her.“ Bei Themen: „3 von 6 Stopps passen zu Natur.“
9. „+ 1 Stopp“ bleibt und zeigt die neue Zeit. Wer die Zeit umstellt, nachdem er Stopps
   geändert hat, wird gefragt, ob neu geplant werden soll.

**Losgehen und unterwegs**

1. Es geht immer gleich zum ersten Stopp, wie im Prototyp (`tour.start.awayNote`). Liegt der
   Startpunkt über 800 m weg, sagt das Blatt vorher, wie weit. Ab 10 km lässt sich der
   Vorschlag ansehen, aber nicht starten, mit Angebot „Hier neu planen“.
2. Nächster Stopp ist der erste offene **hinter dem zuletzt erreichten**, dann von vorn. Wer
   zuerst bei 3 ist, geht zu 4; 1 und 2 kommen am Ende. „Auslassen“ steht auf der Karte und
   im Blatt und lässt sich dort zurücknehmen.
3. Erreicht heißt gesammelt oder ohne Netz vorgemerkt, und dabei bleibt es (4b). Das Aufspringen bleibt bei 18 m und
   Schritttempo, die Grenze von 50 m und 30 m Genauigkeit beim Sammeln auch.
4. Liegt ein offener Stopp in den 18 m, gewinnt er vor jedem Nachbarn. Der Nachbar springt
   erst auf, wenn die Akte des Stopps zu ist.
5. „Weg zeigen“ holt den Fußweg zum nächsten Stopp und nur zu diesem. Ohne Tipp geht
   unterwegs kein Standort hinaus. Den Weg über alle Stopps holt die App schon beim Planen
   (P142, `p142-rundgang-fussweg.md`).
6. Nach dem letzten Stopp heißt das Ziel „Zum Startpunkt“. Innerhalb von 50 m wird die Karte
   unten zu „Geschafft!“ mit „Ergebnis ansehen“. Von selbst springt nichts auf, sonst läge der
   Abschluss über der Akte des letzten Stopps. „Hier beenden“ geht jederzeit. Der Abschluss
   zeigt Stopps, Abstecher, Meter, geplante und echte Zeit.
7. **Gelaufene Meter:** nur Ortungen bis 30 m Genauigkeit, neuer Punkt erst ab 25 m oder der
   **vierfachen** Ungenauigkeit, Sprünge über 200 m zählen nicht. Die Anzeige sagt „ca.“. Je 500 Läufe
   mit unabhängigen Fehlern (ungünstigster Fall): Beim Doppelten kamen in zehn Minuten Stillstand bei 10 m
   Genauigkeit im Mittel 479 m zusammen, beim Vierfachen in 95 von 100 Läufen 0 m, und aus 720 m Weg wurden
   741 m. Die gemeldete Genauigkeit umfasst nämlich nur etwa zwei Drittel der Messungen.
8. **Ortung weg:** nach 20 Sekunden ohne brauchbare Ortung „Standort wird gesucht“, die letzte
   Entfernung wird blass, die Uhr läuft weiter. Die Liste der Stopps bleibt bedienbar.
9. **App beendet:** Beim Öffnen ist der Rundgang da, wo er war, mit einer Zeile „Weiter bei
   Stopp 4 von 9“. Ist die letzte Bewegung über 24 Stunden her, fragt die App einmal:
   weitergehen oder beenden. Verschwindet ein Fakt, führt der Weg an ihm vorbei (4b).
10. Während einer Schnitzeljagd lässt sich kein Rundgang starten und umgekehrt. Beide fragen,
    ob der andere beendet werden soll.
11. **Akku:** Die Ortung läuft auf der Karte schon heute in höchster Genauigkeit und stoppt im
    Hintergrund (P36). Der Rundgang fügt nichts hinzu. In der Hosentasche springt nichts auf (J138).

**Was ohne Fußweg vom Server fehlt.** Der Rundgang funktioniert ganz: planen, gehen, sammeln,
abschließen. Es fehlt die gezeichnete Straße, und Meter und Minuten sind geschätzt. Reihenfolge und Zeit beruhen ohnehin auf der
Luftlinie; ein Umweg über eine Brücke oder um einen Park fällt erst unterwegs auf. Kurze
Teilstücke halten den Fehler klein, der längste gemessene Umweg war das 3,2-Fache.

**Lassen wir weg:** Rätsel und Hinweise (R6-1, damit entfällt Schritt 44), Belohnung für den
Abschluss, Sprachführung, Teilen eines Rundgangs, Ziehen der Reihenfolge, Öffnungszeiten.
Vorlesen vor der Ankunft (heute ab 150 m) entfällt auch: Es nimmt die Geschichte vorweg.

## 4a. Der Planer, genau (RG2)
Diese Regeln gehen vor, wo der Prototyp etwas anderes tut. Fertige Routen entfallen (J137).

| Regel | Wert |
|---|---|
| Umkreis der Kandidaten | `Minuten × 70 / 1,35 / 2,4` m Luftlinie um den Start, mindestens 450, höchstens 3000 |
| Mindestabstand zweier Stopps | `max(35, 60 + 0,6 × Minuten)` m |
| Teilstück | bis 900 m am Start und am Ende, dazwischen bis 650 m, die Grenze selbst zählt noch mit |
| Dünne Lage, unter 3 Stopps | zweiter Lauf: Teilstücke × 1,5, Abstand × 0,7; dritter: × 2 und × 0,5; vierter: × 2 und nur noch 35 m; Abstand nie unter 35 m |
| Viel Zeit übrig, unter 85 % (J265) | der Abstand sinkt in denselben Stufen, solange dadurch Stopps dazukommen, die Teilstücke bleiben |
| Trotzdem unter 3 Stopps (J265) | die nächstkürzere Zeit in Zehnern, die einen Rundgang ergibt |
| Wert eines Fakts | `(Thema passt ? 1,6 : 1) × (1 + 0,15 × Güte)`, Güte 1 bis 3, ohne Angabe 0 |
| Auswahl | höchster `Wert / (Zusatzminuten + 1)`, bei Gleichstand die kleinere Nummer |
| Zeit | wird nie überschritten, gerechnet ohne Runden; „+ 1 Stopp“ darf sie überschreiten |
| Themen | ab 5 passenden im Umkreis nur diese, sonst alle mit Bonus und dem ehrlichen Satz |
| Hinweis „mehr geben die Geschichten nicht her“ | unter 85 % der gewünschten Zeit, bei genau 85 % nicht |

- **Glätten hält die Teilstücke ein (E-431).** Der Prototyp tauscht beim Entkreuzen ohne Blick auf
  die eigene Grenze. In 23 von 792 Läufen war danach ein Teilstück zu lang. Ein Tausch zählt nur,
  wenn beide neuen Teilstücke erlaubt sind.
- **Auffüllen** wechselt mit dem Glätten, bis nichts mehr dazukommt.
- **Stopp am Start:** Nur der letzte Stopp dreht den Ring. Liegt so ein Stopp mitten im Ring (6 von
  792), bleibt er dort. Umhängen würde den Weg verlängern.
- **Zu wenig Zeit ist nicht zu wenige Geschichten (E-432).** Bei 30 Minuten blieben 189 von 264
  Startpunkten unter drei Stopps, 182 davon hatten mit mehr Zeit genug. Der Planer probiert darum
  Längeres in Zehnerschritten bis 240 Minuten (seit P133, vorher nur 60, 90, 120, 180 und 240):
  `TooFewStories(found, enoughFromMinutes)`. Nur bei `null` steht der Satz über zu wenige Geschichten.
- **`TourPlan` trägt alles, was `editTour` braucht:** Start, Minuten, Themen, Stopps in Reihenfolge und
  die entfernten Nummern. „+ 1“ holt nichts Entferntes zurück. Erst „Neu planen“ vergisst sie.
- **Entfernen** geht bis zu einem Stopp, der letzte bleibt. **„+ 1“**: Abstand 70 m, Teilstücke erst × 1,
  dann × 1,5, dann × 2, höchstens 20 Stopps (im Prototyp fehlt diese Grenze hier). Geht nichts, kommt
  derselbe Plan zurück und das Blatt sagt „Hier passt kein Stopp mehr dazu“.
- **Wer in den Topf darf,** ist eine eigene reine Funktion: mit Ort, freigegeben, nicht archiviert, nicht
  gesammelt oder vorgemerkt. Eigene veröffentlichte Geschichten dürfen, eigene in Prüfung nicht.

**Feste Erwartungen.** Die Zahlen des Prototyps passen wegen des Faktors 1,35 nicht mehr. Diese hier
kommen aus einer nachgebauten Referenz mit erfundenen Fakten: Zufall `s = s × 16807 mod 2147483647`,
Wert `s / 2147483647`, Startwert 7. Je Fakt drei Züge: Winkel `2π × z`, Abstand `√z × 2500` m, Güte `⌊4z⌋`.
Mitte und Start 48.1374, 11.5755, ein Grad sind 111320 m (Länge mal cos der Breite), Nummern 1 bis 300.

| Eingabe | Stopps in Reihenfolge | Minuten |
|---|---|---|
| 30 | 235, 40, 106 | 26,69 |
| 60 | 106, 84, 107, 198, 40 | 55,58 |
| 90 | 106, 84, 107, 174, 256, 198, 40 | 78,10 |
| 120 | 106, 159, 84, 107, 174, 61, 231, 256, 198, 40 | 117,51 |
| 180 | 106, 159, 236, 132, 269, 261, 173, 230, 107, 174, 231, 256, 198, 40 | 169,37 |
| 240 | 106, 159, 236, 295, 254, 132, 269, 267, 262, 127, 170, 279, 74, 261, 173, 230, 107, 40 | 232,15 |
| 90, nur Nummern mit `(Nummer − 1) mod 3 = 1` im Thema | 236, 269, 140, 173, 230, 107 | 82,33 |
| 90, dann 107 entfernt | 106, 84, 174, 256, 198, 40 | 71,58 |
| danach „+ 1“ | 106, 84, 174, 231, 256, 198, 40 | 85,23 |
| 90, dann „+ 1“, bis nichts geht | 13-mal, 20 Stopps | 209,69 |
| 60, Start 0,0002° nördlich von Fakt 40 | 40, 198, 256, 107, 84 | 55,81 |
| 30, Start 48.1224, 11.5615 | zu wenige: 2, genug ab 60 | |
| 60, nur 8 Fakten bis 900 m, Startwert 3 | 7, 3, 4, 6 | 53,73 |

## 4b. Der laufende Rundgang, genau (RG4)
**Phasen.** Sie werden abgeleitet, nicht gespeichert. Aus jeder führt ein Weg hinaus.

| Phase | gilt, wenn | weiter mit |
|---|---|---|
| unterwegs | mindestens ein erreichbarer Stopp offen | alle erreicht oder ausgelassen: Rückweg; „Beenden“: beendet |
| Rückweg | kein Stopp mehr offen, noch nicht am Start | Ortung bis 50 m (Genauigkeit bis 30 m): angekommen; Stopp zurückgeholt: unterwegs |
| angekommen | `arrivedAt` gesetzt | „Ergebnis ansehen“: beendet; Stopp zurückgeholt: unterwegs, `arrivedAt` leer |
| beendet | `endedAt` gesetzt | „Fertig“ löscht den Eintrag; sonst nichts mehr |

Wer beim letzten Stopp schon am Start steht, ist sofort angekommen. Das prüft der Rundgang bei jedem
Ereignis mit der letzten brauchbaren Ortung, denn im Stehen kommt vielleicht keine neue.

**Ereignisse**

| Ereignis | Wirkung |
|---|---|
| hier eingesammelt | Stopp (auch ein ausgelassener) wird erreicht, der Zeiger springt auf ihn. Kein Stopp: Abstecher, je Fakt einmal |
| Sammlung abgeglichen | Stopps, die ein anderes Gerät gesammelt hat, werden erreicht. **Der Zeiger bleibt**, kein Abstecher (E-433) |
| ausgelassen, zurückgeholt | nur offen und ausgelassen wechseln; erreicht bleibt erreicht, auch wenn der Server das Sammeln später ablehnt |
| Fakten geladen | Stopps ohne Fakt sind nicht erreichbar und werden übersprungen. Das wird nicht gespeichert: Kommt der Fakt wieder, ist der Stopp wieder da. Eine leere oder gescheiterte Liste ändert nichts |
| Ortung | zählt Meter, setzt `lastSeenAt`, prüft die Ankunft am Start |
| beendet | aus jeder Phase, mit Zeitpunkt |

**Nächster Stopp:** der erste offene, erreichbare hinter dem Zeiger, dann von vorn. Ohne Zeiger der erste
der Liste. Die Nummer bleibt die Stelle in der Route, „Stopp 5 von 9“ heißt also nicht „vier geschafft“.

**Losgehen:** Was seit dem Planen gesammelt wurde oder verschwunden ist, fällt vorher aus der Route:
„2 Stopps hast du schon, die Route ist kürzer.“ Bleibt keiner, wird neu geplant.

**Meter:** Anker ist die letzte gezählte Ortung. Genauigkeit über 30 m: nichts. Näher als
`max(25, 4 × Genauigkeit)`: nichts. Über 200 m oder schneller als 2 m/s (Bahn, Auto): Anker versetzen,
nicht zählen. Sonst addieren. Der Anker wird nicht gespeichert, nach einem Neustart setzt ihn die erste
Ortung neu. Unbekanntes Tempo zählt als Gehen, wie beim Sammeln.

**Zeit:** in UTC, von `startedAt` bis `arrivedAt`, sonst bis `endedAt`. Negativ (Uhr verstellt) gilt als null.
Über 24 Stunden zeigt der Abschluss keine Zeit. Die Frage „weitergehen oder beenden“ kommt bei mehr als
24 Stunden seit `lastSeenAt`, bei genau 24 nicht, bei einer Uhr in der Zukunft auch nicht.

**Speicher.** Ein Schlüssel je Konto mit genau einem von zwei Inhalten, so gibt es nie beides:

- **Vorschlag:** Startpunkt (Koordinaten, Art, Kennung des bekannten Orts, nie der Suchtext), Minuten,
  Themen, Stopp-Nummern, entfernte Nummern, `changedAt`. Nach 24 Stunden still verworfen. Der Prototyp
  hält ihn ebenso lange (`sm:2184`), im Plan fehlte er.
- **Rundgang:** Start, geplante Minuten und Meter, Stopps mit Stand, Zeiger, Abstecher, Meter,
  `startedAt`, `lastSeenAt`, `arrivedAt`, `endedAt`.
- Verworfen und gemeldet wird: fremde Version, 0 oder über 20 Stopps, doppelte Nummer, Zeiger außerhalb,
  Koordinate oder Meter nicht endlich, `endedAt` vor `startedAt`.
- Geschrieben wird bei jeder Änderung und nur dann. Schreibaufträge laufen nacheinander, ein spätes
  Schreiben darf einen beendeten Rundgang nicht zurückholen. Scheitert das Schreiben (Speicher voll), geht
  der Rundgang im Arbeitsspeicher weiter und die Diagnose erfährt es.
- **Abmelden löscht den Eintrag (E-434).** Der Plan ließ ihn liegen. Die Jagd wird beim Abmelden gelöscht
  (`accountScopedKeys`, `forgetAccount`), und hier steht zusätzlich ein Ort drin. Wer sich als Gast
  anmeldet, nimmt Vorschlag oder Rundgang mit, der Gastschlüssel wird geleert.
- **Ohne Netz neu gestartet** gibt es keine Fakten, denn die App speichert sie nicht. Der Eintrag bleibt,
  die Karte sagt „Dein Rundgang wartet auf eine Verbindung“, und mit den Fakten geht es weiter.

## 4c. Blatt, Karte und Nachbarn, genau (RG3, RG5 bis RG9)
**Startpunkte (RG3).** 40 Orte in 9 Städten, Kennungen einmalig, die zwei nächsten liegen 158 m auseinander
(nachgerechnet). Das Werkzeug lehnt ab: doppelte Kennung, fehlender deutscher oder englischer Name, zwei Orte
einer Stadt unter 150 m, unbekannte Stadt. Die Stadt findet es wie bei den Hotspots über `FactCity`.

| Planungsblatt (RG5) | Regel |
|---|---|
| Vorbelegt | eigener Standort, wenn eine Ortung bis 100 m Genauigkeit und 60 Sekunden Alter da ist (Setzung: ein Häuserblock). Sonst ist nichts gewählt, und das Blatt bietet Orte, Suche und Karte an. Es fragt nie von selbst nach der Erlaubnis |
| Bekannte Orte | nur die der Stadt aus `positionCity`, sonst `currentCity`, wie bei der Jagd. Nur mit mindestens einer freien Geschichte im Umkreis von 500 m, die meisten zuerst, dann nach Kennung. Eine Stadt ohne Liste zeigt keine leere Überschrift |
| Suche | `place-search`, 3 bis 120 Zeichen, sechs Treffer. **Keine Geschichten als Treffer** wie im Prototyp, denn das verriete ihre Titel (E-378) |
| Kein Netz | Suche sagt es. Orte und Kartenpunkt gehen weiter, solange die Fakten geladen sind |
| Fakten laden noch, laden nicht | Warteanzeige; Satz mit „Nochmal“. Nie der Satz über zu wenige Geschichten |
| „Neu planen“ | steht nur da, wenn sich Wunsch, Stopps oder Fakten geändert haben. Der gleiche Wunsch ergibt jetzt immer die gleiche Route, der Knopf wirkte sonst kaputt |
| Startpunkt mitten in der Eingabe verlassen | Zurück behält den alten Startpunkt |

**Vorschau (RG6).** Sie zeigt je Stopp Kategorie, Anreißer und Entfernung vom vorigen Stopp. Unter der Zusammenfassung
stehen immer drei Hinweise, ohne eigenen Merker: Die Route ist ein Vorschlag, achte auf Verkehr und Wege. Die Meter sind
aus der Luftlinie geschätzt (seit P142 nur, bis der echte Weg da ist). Unterwegs muss die App offen sein (J138). „Losgehen“ geht bis genau 10 km vor dem Start und
nur mit einer Ortung, die höchstens 60 Sekunden alt ist. Wer keine hat, sieht statt des Knopfs den Grund.

**Unterwegs (RG7).** Der Umschalter ist weg wie bei der Jagd. Damit gibt es nur eine Karte unten, und E-383 kann nicht
wieder auftreten. Fakten am Weg bleiben sichtbar und lassen sich sammeln.

| Lage | Verhalten |
|---|---|
| alle übrigen Stopps nicht mehr da, keiner je erreicht | nicht „Zum Startpunkt“, sondern „Diese Geschichten gibt es nicht mehr“ mit „Beenden“ und „Neu planen“ |
| App nach „Beenden“ und vor „Fertig“ geschlossen | beim Öffnen steht das Ergebnis noch einmal da. Nach 24 Stunden löscht die App es still |
| laufend, aber 7 Tage nicht bewegt | wird beim Öffnen still gelöscht, denn der Eintrag enthält einen Ort (Setzung) |
| „Beenden“ | eine Rückfrage. Null erreichte Stopps: kein Abschluss, direkt zurück zur Karte |
| Stopp-Liste | jede Zeile hat Nummer, Kategorie, Entfernung, Richtung und „Auslassen“. Sie ist der ganze Rundgang ohne Karte, für Screenreader wie für alle anderen |

**Zusammenspiel (RG8)**

| Nachbar | während des Rundgangs |
|---|---|
| Aufspringen in 18 m | der Stopp, der dran ist, dann andere offene Stopps nach Nähe, dann alles übrige. Ausgelassene zählen als übriges |
| Schild in der Akte | „Stopp 2 von 9“, sonst „Abstecher am Weg“, englisch „Stop 2 of 9“ und „Detour on the way“. Ohne Rundgang kein Schild |
| Rätsel, Hinweise | nicht angeboten (R6-1), danach wieder wie sonst |
| „Weg zeigen“ | gilt dem Ziel, auf dem man tippt. Ist der Stopp erreicht oder ausgelassen, verschwindet der Weg. Der nächste braucht einen neuen Tipp |
| Weg zurück zum Start | Entfernung und Richtung, dazu seit P142 „Weg zeigen“ wie bei einem Stopp (J161 b). Der Startpunkt geht gerundet hinaus, er kann die eigene Haustür sein |
| Schnitzeljagd | Ihr Start fragt „Rundgang beenden?“. Erst den Rundgang löschen, dann die Jagd schreiben. Umgekehrt gibt es nichts zu fragen, während einer Jagd fehlt der Umschalter (E-482). Liegen doch beide da, gewinnt die Jagd und der Rundgang wartet |
| Tagesgeschichte, Stadt-Begrüßung | Ballon und Karte sind weg, die Begrüßung kommt danach |
| Creator | langer Druck legt nichts an, eigene Geschichten in Prüfung sind ausgeblendet, wie bei der Jagd |
| Sammeln scheitert am Server | der Stopp bleibt erreicht wie der Fakt in der Sammlung (E-481), die Meldung kommt aus dem Sammeln selbst |
| Fakt gemeldet, Person blockiert | der Stopp ist nach dem nächsten Laden nicht mehr erreichbar (4b) |

**Schalter und Texte (RG9).** Ist `walking-tour` aus, fehlen Umschalter und Tutorial-Schritt, und nichts liest den
Speicher. Ein liegen gebliebener Eintrag schadet nicht: Abmelden löscht ihn trotzdem, und beim Wiedereinschalten greifen
die Fristen oben. Im Datenschutztext sind vier Stellen zu ändern, Wortlaut bei Janek (J161): der Startpunkt und der Stand
am Gerät, der Rundgang in der Liste „Auf deinem Gerät“, die Adresssuche auch für Startpunkte (9.8, heute nur „beim
Einreichen“) und der Weg zum Startpunkt in Fall 3. Das Letzte und der Weg über alle Stopps stehen seit P142 im Text.

## 5. Vorschlag für die Datenbank (Dairen)
**Für den Rundgang selbst brauchen wir nichts.** Planen und Gehen laufen auf dem Gerät, Münzen
bucht `collect_fact`, ohne Netz `record_offline_collection`. `offline-and-sync.md` sieht für
Tours eine Warteschlange mit Serverstand vor. Unsere Empfehlung ist, darauf zu verzichten:
Ein gespeicherter Rundgang wäre ein Bewegungsprofil, und kein Nutzen steht dagegen. Damit gibt
es bei Kontolöschung und Blockieren auf dem Server nichts Neues zu tun.

**Vorhanden:** `app.cities`, `city_texts`, `facts`, `categories`, `genres`, `private.app_languages()`,
`private.command_receipts`, `private.audit_log`, das Muster der Redaktionsverträge (P93).

**Vorschlag, nur für Inhalte (D40).** Seit dem 24.12.2026 gebaut, was dabei anders wurde, steht in 7c:

| Tabelle | Spalten | Regeln |
|---|---|---|
| `app.tour_starts` | `id uuid`, `city_id`, `slug`, `location geography(point,4326)`, `sort_order`, `status`, `version` | `slug` eindeutig über alle Städte und unveränderlich, Status `draft/published/archived` |
| `app.tour_start_texts` | `tour_start_id`, `language_code`, `name` | Schlüssel auf beide, Name 1 bis 60 Zeichen |
| `app.tour_routes` | `id uuid`, `city_id`, `slug`, `tour_start_id`, `sort_order`, `status`, `version` | wie oben |
| `app.tour_route_texts` | `route_id`, `language_code`, `name`, `description` | 1 bis 60 und 1 bis 300 Zeichen |
| `app.tour_route_stops` | `route_id`, `position smallint`, `fact_id` | `unique(route_id, fact_id)`, `on delete restrict`, Position 1 bis 20 |

- **Lesen:** Views `public.tour_starts` und `public.tour_routes`, `security_invoker`, für
  `anon` und `authenticated`, nur veröffentlichte Zeilen aus Städten mit Status `live`, Texte
  in der Form `_i18n` wie bei `public.cities`. Die Route liefert `fact_ids` in Reihenfolge und lässt
  zurückgezogene Fakten weg. Bleiben unter drei, erscheint sie nicht.
- **Blockieren:** Die App zeigt nur Stopps, die sie aus `public.facts` kennt. Geschichten
  blockierter Personen fallen dadurch heraus, ohne eigene Regel.
- **Schreiben:** `save_editor_tour_start(p_id, p_expected_version, p_payload, p_operation)`,
  `save_editor_tour_route(…)` mit denselben Parametern, `publish_…` und `archive_…` mit `p_reason`. Rolle
  `editor` oder `admin`, Quittung und Protokollzeile wie in P93.
- **Fehler:** `42501 editor role required`, `22023 operation_id required`, `22023 operation_id
  payload conflict`, `40001 tour route state/version conflict`, `23514 approved complete text
  required in every app language`, `23514 route needs 3 to 20 published facts of its city`.

**Fußweg über alle Stopps (D41, gebaut mit P142, eingespielt am 24.12.2026):** `walking-route` nahm nur `from` und `to`. Ein Feld
`stops` (1 bis 21 Punkte, sonst `400`, aufeinanderfolgende höchstens 10 km auseinander, sonst `422 too_far`) holte
den ganzen Rundweg in **einer** Anfrage statt in bis zu zwölf. Bei 2000 freien Anfragen am Tag ist
das der Unterschied zwischen rund 170 und 2000 Rundgängen, ohne Neuberechnungen. Zu prüfen
bleibt, ob der Dienst so viele Zwischenpunkte annimmt.
Der ganze Plan geht damit hinaus, das steht jetzt in der Datenschutzerklärung.

## 6. Aufbau in der App
Drei Module in `lib/features/tours/` tragen fast alles:

**Planer** (`application/tour_planner.dart`), reine Funktion ohne Uhr, Zufall und Netz:

```dart
TourProposal planTour(TourWish wish, Iterable<Fact> facts);
TourPlan editTour(TourPlan plan, TourEdit edit, Iterable<Fact> facts);
```

`TourProposal` ist versiegelt: `TourPlanned(plan)` oder `TooFewStories(found, enoughFromMinutes)`.
`fallsShort` und `matchingStops` rechnet der `TourPlan` selbst aus, so stimmen sie auch nach einer Änderung. Suche, Lockerung, Glätten und Auffüllen bleiben innen. Vorbild ist
`hunt_route_generator.dart`.

**Laufender Rundgang** (`domain/entities/tour_run.dart`), unveränderlicher Zustand:
`run.apply(event, at)` liefert den neuen Stand. Ereignisse, Phasen und Zahlen stehen in 4b und nur hier.
`ActiveTourNotifier` (`application/active_tour_providers.dart`) hält Vorschlag oder Rundgang, rechnet Ortungen um und speichert.

**Speicher** (`domain/active_tour_store.dart`), Port mit zwei Adaptern: Schlüsselspeicher und
Arbeitsspeicher, nach `key_value_active_hunt_store.dart`. Inhalt und Regeln in 4b.

**Startpunkte und Themenrouten** (`domain/tour_content_repository.dart`), Port mit zwei Adaptern: mitgelieferte
Liste und Supabase. Siehe 7c.

| Stelle | Wiederverwendet |
|---|---|
| Startpunkte | `tool/generate_curated_data.dart` erzeugt `tour_starts.g.dart`, Muster `hunt_hotspots.g.dart` |
| Startpunkt suchen, Karte antippen | `creator/domain/place_search.dart`, `map/domain/map_spot_picker.dart` |
| Fußweg | `discovery/domain/walking_routes.dart`, `application/way_route.dart` mit „m zu Fuß“ und „m Luftlinie“ |
| Linie und Nummern | `map/domain/map_route_line.dart`, `map_camera_fit.dart` |
| Ankunft | `discovery/domain/fact_arrival.dart`, neu: bevorzugte Fakten |
| Themen | `facts/application/fact_topic.dart`, früher `challenge_genre.dart` |
| Umschalter | `map_mode.dart`, `MapTopChrome`, `tutorial_steps.dart` |

**Wer kennt wen.** `tours` liest Fakten, Discovery liest vom Rundgang `tours/application/tour_on_map.dart`
und meldet beim Buchen den gesammelten Fakt, so wie heute bei der Jagd (ADR-007). Standort, Karte und Suche
reicht `lib/app/tours/` herein. Weg und Einsammeln erbittet die Stopp-Karte über `tour_stop_requests.dart`,
damit es für beides nur eine Regel gibt. Blatt und Unterwegs-Karte liegen als `tourOverlay` auf der
Kartenseite wie `huntOverlay`; eine eigene Route braucht nur der Startpunkt-Picker.

## 7. Arbeitspakete
Jedes Paket läuft mit `mattpocock-skills:tdd`, getestet wird nur an der genannten Naht. Alle
bis RG9 gehen ohne Server.

| Paket | Liefert | Naht und Tests | Braucht |
|---|---|---|---|
| RG1 | Tutorial-Klassen umbenannt, Themenzuordnung nach `facts` gezogen | vorhandene Tests bleiben grün, kein neues Verhalten, Tests T1 und T2 | nichts |
| RG2 | Planer | `planTour`, `editTour`, Tests P1 bis P17: feste Erwartungen aus 4a, gemischte Eingabe gibt dieselbe Route | RG1 |
| RG3 | Startpunkte als erzeugte Liste | Werkzeug mit `--check`, Tests S1 bis S6 | nichts |
| RG4 | Laufender Rundgang und Speicher | `TourRun.apply` und Port-Vertrag für beide Adapter, Löschen beim Abmelden, Tests L1 bis L26 | RG2 |
| RG5 | Planungsblatt und Startpunkt-Wahl | Widget: Wunsch hinein, Vorschlag heraus, Tests B1 bis B15 | RG2, RG3 |
| RG6 | Vorschau auf der Karte, Stopps ändern | Widget und Kartenaufträge; vor dem Sammeln erscheint kein Titel, Tests K1 bis K12 | RG5 |
| RG7 | Unterwegs: Stopp-Karte, Abzeichen, Blatt, Rückweg, Abschluss, Fortsetzen | Widget mit Ersatz-Ortung und Ersatz-Uhr, Tests U1 bis U14 | RG4, RG6 |
| RG8 | Zusammenspiel mit der Karte: Stopp vor Abstecher, Schild in der Akte, eine Karte unten, Jagd und Rundgang schließen sich aus, Fußweg zum nächsten Stopp | Ankunftsregel als reine Funktion, sonst Kartenseite mit Ersatz hinter `WalkingRoutes`, Tests N1 bis N12 | RG7 |
| RG9 | Schalter: Umschalter sichtbar, Tutorial-Schritt 3, Texte DE und EN, vier Stellen in der Datenschutzerklärung (4c), Lauf im Emulator mit aufgezeichnetem Weg | Tutorial und Kopfzeile in beiden Stellungen, Tests A1 bis A5; ein echter Spaziergang mit Akkumessung | RG8, J161 |
| RG10 | Themenrouten vom Server | Vertragstest der Views, Port für Startpunkte und Routen mit zweitem Adapter, Tests R1 bis R6 | **Dairen, D40** |
| RG11 | Ganzer Fußweg in einer Anfrage | Vertragstest der Function gegen Ersatzdienst, Tests W1 bis W4 | gebaut (P142), Einspielen offen |

Vor RG9 bleibt der Schalter `walking-tour` aus, kein Nutzer sieht etwas. Umgeschaltet
wird nach einem echten Spaziergang.

## 7a. Stand nach RG1 bis RG4
Gebaut und getestet, noch ohne Oberfläche. Zu sehen ist nur E-430: Die Spur auf der Karte wächst im Stehen kaum noch.

**Beim Bauen entschieden**

| Lücke | Regel |
|---|---|
| Schreiben „bei jeder Änderung“, aber jede Sekunde kommt eine Ortung | `lastSeenAt` rückt im Stehen höchstens einmal je Minute vor |
| Meter nach der Ankunft | zählen nicht mehr, der Heimweg gehört nicht zum Rundgang. Wird ein Stopp zurückgeholt, zählt es wieder |
| Uhr zurückgestellt | Ankunft und Ende liegen nie vor dem Beginn, sonst verwürfe der nächste Start den Rundgang |
| Sammlung meldet den Fund, bevor die Karte „hier gesammelt“ sagt | der Zeiger rückt trotzdem vor |
| Beenden, solange der Rundgang auf Fakten wartet | geht |
| Frist des Vorschlags | läuft ab der letzten Änderung durch die Person. Ein verschwundener Stopp oder das Anmelden verlängert sie nicht |
| Abmelden, ohne dass jemand den Rundgang geöffnet hat | löscht den Schlüssel, ohne die Fakten zu laden |
| Gast und Konto haben beide einen Stand | beim Anmelden gewinnt der des Gastes, wie bei der Jagd |

**Fristen aus dem Hintergrund:** RG4 prüfte 24 Stunden und 7 Tage nur beim Start der App. Seit RG7 auch, wenn sie
zurückkommt (7b).

**E-430, Spur und Meter.** `walkedStep` in `map/domain` ist die eine Regel für beide, mit zwei Grenzen. Gezählt wird ab
der vierfachen Messungenauigkeit, gezeichnet ab der dreifachen, jeweils mindestens 25 m. Mit dem Vierfachen fehlten der Linie bei
15 m Genauigkeit und 40-m-Blöcken 19 bis 29 % des Wegs. Zwischen zwei Schritten bleiben die Punkte ab 5 m erhalten,
Ecken bleiben also Ecken, und die Linie reicht bis an die Figur. Nachgestellt, je 100 bis 200 Läufe:

| zehn Minuten im Stehen | vorher | Spur jetzt | gezählt |
|---|---|---|---|
| Straße, 10 m genau, Fehler wandern langsam | 367 m | 9 m | 0 m |
| Altstadt, 15 m genau, ebenso | 606 m | 13 m | 1 m |
| ungünstigster Fall, Fehler springen, 10 und 15 m genau | über 4 km | 115 und 175 m | 1 m |
| nach 240 m Gehen stehen geblieben, 10 und 15 m genau | nicht gemessen | 27 bis 333 m | 22 bis 39 m, meist der letzte echte Rest |

Von 719 m geradeaus zählt die Regel 697 bis 743 m. Auf engen, eckigen Wegen zählt sie zu wenig: von 599 m um 40-m-Blöcke
bei 15 m Genauigkeit nur 359 bis 554 m. „ca.“ in der Anzeige ist also nötig.

**Rechenzeit des Planers** im Test auf dem Entwicklungsrechner, 5.000 Fakten im Umkreis von 1.500 m: 12 ms für 60 Minuten,
28 ms für 120, 47 ms für 240. Auf einem einfachen Handy ist das nicht gemessen (Handliste, Punkt 3).

## 7b. Stand nach RG5 bis RG8
Ein ganzer Rundgang lässt sich planen, gehen und beenden, hinter `walking-tour`. Bei ausgeschaltetem Schalter liest niemand
den gespeicherten Stand, und Karte, Akte und Jagd verhalten sich wie vorher (Test A1). Auf einem echten Gerät und mit
echter Ortung ist noch nichts davon gelaufen. Es fehlen RG9 und die Handliste.

**Beim Bauen entschieden**

| Lücke | Regel |
|---|---|
| Was zeigt die Karte in der Vorschau? | nur Route und Nummern. Die übrigen Fakten sind so lange weg, sonst findet man seine Stopps nicht |
| Etwas aufspringen lassen, während jemand plant | nein, und ein Tipp auf einen Ballon öffnet nichts hinter dem Blatt. Ebenso wenig, solange das Ergebnis zu sehen ist |
| „− 1 Stopp“ | gibt es nicht. Jede Zeile hat ein ✕, damit bestimmt die Person, welcher geht |
| „Losgehen“ doppelt getippt | der Knopf wartet nach dem Aufgehen der Vorschau 500 ms, sonst trifft der zweite Tipp auf „Planen“ ihn |
| Rückfrage bei „Beenden“ | in der Karte selbst, kein Dialog. „Beenden“ nach 24 Stunden Pause fragt nicht noch einmal |
| Beim Losgehen schon am ersten Stopp | er springt mit der nächsten Ortung auf, auch wenn er seit dem App-Start vorgemerkt ist. Nach einem Neustart der App nicht, da gilt die Regel für alle Fakten |
| Nachbar eines Stopps | der Stopp merkt nur sich selbst vor. Der Nachbar kommt dran, sobald die Akte zu ist. Ohne Rundgang bleibt es bei einem Fakt je Fleck |
| Ballon angetippt | dessen Karte ersetzt die des Rundgangs und lässt sich immer schließen, auch im Sammelradius. Eine offene Stopp-Liste geht dabei zu |
| „Weg zeigen“ auf der Stopp-Karte | bringt keine zweite Karte mit. Die Übersicht der Karte endet mit dem Weg |
| Hinweis auf den Kiosk (P131e) | wartet bis nach dem Rundgang und gilt bis dahin nicht als gezeigt |
| Kartenwechsel | in keinem Bild liegen zwei Karten übereinander. Die zum Ballon erscheint erst, wenn die des Rundgangs weicht |
| Schild „Abstecher am Weg“ | nur an Fakten, die auf diesem Rundgang gesammelt wurden. Sonst trüge es jede alte Geschichte aus der Sammlung |
| Standort-Pille und Erklärkarte | ruhen beim Planen und unterwegs. Blatt und Karte haben eine eigene Zeile dafür |
| Jagd beginnt, während ein Vorschlag bereitliegt | keine Frage, der Vorschlag wartet seine 24 Stunden |
| Ein anderer Tab oder eine Akte liegt oben | Meter zählen erst nach der Rückkehr weiter, und nur Lücken bis 200 m |

**Abweichungen vom Plan, mit Grund**

- **E-481, N9.** „Vom Server abgelehnt, Stopp offen“ widerspricht 4b („erreicht bleibt erreicht“) und dem Sammeln selbst:
  `CollectedFactsNotifier.collect` behält den Fakt am Gerät, die Ablehnung zeigt nur eine Meldung. Ein wieder offener Stopp
  ließe sich also nie mehr einsammeln, und der Rundgang bliebe an ihm hängen. Er bleibt erreicht.
- **E-482, N5.** Einen Rundgang während einer Jagd zu beginnen ist unmöglich, weil der Umschalter fehlt. Gefragt wird nur
  vor der Jagd. Der Satz dazu heißt jetzt „Eine Schnitzeljagd und ein Rundgang gehen nicht gleichzeitig.“
- Der Umschalter sitzt 2 px tiefer (138 statt 136), weil seine Knöpfe 48 px Tippfläche brauchen.

**Funde**

| Nr. | Fund | Stand |
|---|---|---|
| E-480 | `PrimaryButton` sieht gesperrt genauso aus wie bereit. Im Rundgang steht darum statt eines gesperrten Knopfs der Grund | offen, betrifft die ganze App |
| E-481 | N9 im Fallplan war falsch, siehe oben | behoben im Plan |
| E-482 | N5 verlangte eine Frage, die nie gestellt werden kann | behoben im Plan |
| E-483 | RG4 ließ verschwundene Stopps still aus dem Vorschlag fallen. Die Vorschau sagt es jetzt | behoben |
| E-484 | RG4 prüfte Fristen nur beim Start, und eine Ortung hätte die Frage „weitergehen?“ nach 24 Stunden von selbst beantwortet | behoben |

## 7c. Stand nach RG10 und RG11 (24.12.2026)

Beides ist ein Vorschlag, nicht angenommen und nirgends eingespielt: `supabase/migrations/20261223170000_tour_content.sql`, Text für
Dairen in `p125-vorschlag-themenrouten.md`. Die Fälle R1 und R3 bis R6 prüft `99_themenrouten.test.sql`, W1 bis W4
`walking-route-test.ts` (seit P142 in `main`). R2 braucht die Oberfläche.

**Was die App jetzt kann.** Startpunkte kommen vom Server, sobald er für die Stadt welche hat, und ersetzen dann die mitgelieferten ganz:
in der Frage „Wo geht’s los?“, in der Suche und in der Übersicht. Lädt er noch, fällt er aus oder hat er keine, bleibt die mitgelieferte
Liste. Gefragt wird, sobald das Blatt aufgeht. Antwortet er erst, wenn die Frage schon offen ist, bleiben ihre Zeilen bis zum nächsten Öffnen
stehen (E-525). Ohne Schalter `walking-tour` fragt niemand.

**Anders als geplant**

- **Die Kennung gilt über alle Städte und bleibt.** Ein gespeicherter Rundgang merkt sich nur sie.
- **Kein Symbolfeld.** Der erste Entwurf hatte ein Emoji je Startpunkt. Seit Janek eigene Zeichen will (J187, P140), gibt die App
  Startpunkten und Routen ihr Zeichen selbst.
- **Veröffentlichtes lässt sich ändern** und ist danach wieder Entwurf. Eine Route hat niemand gesammelt, sie muss nicht unveränderlich sein.
- **Ein Startpunkt mit veröffentlichter Route lässt sich nicht archivieren.** Sonst verschwände die Route mit, und keiner merkte es.
- **`get_editor_tour_content`** zeigt der Redaktion auch, welche Route die App nicht mehr bekommt.
- **W2 ergibt `too_far` (422) statt 400.** Denselben Grund beantwortet die Function heute schon so.
- **Der Rückweg zum Start geht mit vier Stellen hinaus**, wie der Start. Mit fünf verriete das Ende, was der Anfang verschweigt (E-603).

**Themenrouten** liest die App über `TourContentRepository.themedRoutes`, gezeigt werden sie nirgends. Ihre Oberfläche kommt nach einer
neuen Skizze (E10). Die Regeln stehen fest: Gesammelte Stopps fallen weg, die Reihenfolge der Redaktion bleibt, und hat jemand einen
geänderten Vorschlag offen, wird vorher gefragt (K12). Für „Diese Route kennst du schon“ (R2) fehlt der Text auf Deutsch und Englisch.
Ein erster Bau dieser Regeln für das alte Blatt steht in Commit `ed9c466f`.

## 8. Harte Fragen an den Entwurf
**Produkt: Anfangs gibt es wenige Fakten. Fällt das nicht auseinander?** Es wird enger. Mit den
alten Daten kamen 1 km neben dem Göttinger Marktplatz noch 6 bis 7 Stopps in 90 Minuten
zusammen, 2 km daneben meist 3. Darum die Grenze bei drei Stopps und der Verweis auf Startpunkte.
Für den neuen Bestand muss die Messung wiederholt werden, sobald er steht.

**Produkt: Warum darf der Rundgang keine Titel zeigen?** Das ist seit Runde 9 entschieden, der
Titel kommt erst mit dem Sammeln. Fehlt einem Fakt der Anreißer (J127), stehen Kategorie und Entfernung da.

**Spieler, der schummelt: Kann ich mit dem Rundgang Münzen holen?** Nein. Er sendet nichts und
verdient nichts. Eine vorgetäuschte Ortung hilft beim Sammeln so viel oder wenig wie ohne ihn. Wer alles
auslässt, liest am Ende „0 von 9 Stopps“.

**Eltern: Schickt die App mein Kind nachts durch den Park oder über eine Schnellstraße?** Der Planer
kennt weder Tageszeit noch Verkehr. In jeder Vorschau steht deshalb ein Satz: Die Route
ist ein Vorschlag, achte auf Verkehr und Wege. Niemand sonst sieht, wo jemand geht.

**Datenschutz: Was entsteht neu?** Am Gerät Startpunkt, Stopp-Nummern, Zeiten und Metersumme,
aber kein aufgezeichneter Weg. „Fertig“, Abmelden und Kontolöschung löschen sie; RG4 prüft das. An den Server geht, was
„Weg zeigen“ und die Adresssuche schon schicken, und seit P142 beim Planen der gerundete Startpunkt mit den Stopps.

**Dairen: Was passiert bei zwei Geräten?** Jedes hat seinen eigenen Rundgang. Sammelt eines
einen Stopp, gilt er am anderen nach dem nächsten Abgleich als erreicht. Doppelte Münzen
verhindert `collect_fact`.

**Dairen: Reicht das freie Kontingent?** Je „Weg zeigen“ sind es bis zu zehn Anfragen, bei zwölf
Stopps im schlechtesten Fall 120. Meist wird es eine je Stopp sein. Der Zähler gegen Missbrauch (J102) wird
mit dem Rundgang dringender. Das Planen braucht seit P142 eine Anfrage je Vorschlag und höchstens zehn je Einrichten.

**Führt die Luftlinie nicht über die Isar?** Doch. Der Planer kennt keine Brücken. Von 244
Teilstücken waren 20 mehr als doppelt so lang wie die Luftlinie. „Auslassen“ fängt das auf,
beheben könnte es nur ein Routendienst schon bei der Auswahl, und der kostet Kontingent. Seit P142 zeigt
die Übersicht wenigstens den wirklichen Weg und sagt es, wenn er deutlich länger dauert.

## 9. Offene Fragen
**Entschieden am 23.12.2026** (je Empfehlung a): **J136** deutsch „Rundgang“, englisch „Tour“, der Tutorial-Satz „eine Tour
zusammen“ wird zu „einen Rundgang“. **J137** keine fertigen Routen, bis es kuratierte mit fester Stoppliste gibt. **J138**
nur mit offener App, ein Satz dazu in der Vorschau. **J139** kostenlos und unbegrenzt, keine Sperre vorbereitet.

**J161 Datenschutztext für den Rundgang, und ein Fußweg zurück zum Start?** Der Text nennt „genau drei Fälle“, in denen ein
Standort hinausgeht, und beim Weg nur „den Ort des Fakts“. Der Startpunkt kann die eigene Haustür sein. a) Rückweg nur als
Luftlinie, und im Text kommen nur Speicherung am Gerät und Adresssuche dazu; b) auch der Rückweg als Fußweg, dann steht
zusätzlich „oder deines Startpunkts“ in Fall 3. **Empfehlung: a.** Zurück findet man meist auch so, und die Zusage bleibt
klein. Gebaut wird bis zur Antwort a, RG1 bis RG8 warten nicht darauf. Den Wortlaut liest du vor RG9 gegen.
**Entschieden am 24.12.2026: b**, und der ganze Rundgang samt Startpunkt darf an openrouteservice gehen. Gebaut mit P142.

**D40 (offen) Tabellen für Startpunkte und Themenrouten, und kein Serverstand für den Rundgang?**
a) beides wie in Abschnitt 5; b) Inhalte dauerhaft in der App mitliefern; c) auch den laufenden
Rundgang speichern. **Empfehlung: a.** Bis die Tabellen da sind, liefert die App die Startpunkte
mit. Die Zeile „Tours“ in `offline-and-sync.md` wäre dann anzupassen.

**D41 (entschieden am 24.12.2026: b, gebaut mit P142) `walking-route` um `stops` erweitern?** a) jetzt nicht, je Teilstück fragen; b) gleich
erweitern. **Empfehlung: a**, bis der Schlüssel eingerichtet ist und echte Zahlen da sind. Wird
das Kontingent knapp, ist b der erste Hebel.
