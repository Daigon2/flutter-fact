# Rundgang: Fälle und Tests

Gehört zu `nv1-rundgang.md`, Stand 23.12.2026. Regeln und Zahlen stehen dort in 4 und 4a bis 4c, hier steht,
was in welcher Lage passiert und welcher Test es beweist. Das Einrichten läuft seit P133 Frage für Frage; dessen eigene Fälle
(F und G) stehen in `p133-einrichten.md`, hier ist angepasst, was dadurch anders ausgeht.

## 1. Tests für den Planer (RG2)
Naht: `planTour` und `withoutTourStop`, reine Funktionen. Keine Uhr, kein Netz.

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| P1 | die 300 erfundenen Fakten aus 4a | geplant für 30 (gespeicherte Vorschläge), 60, 90, 120, 180, 240 | genau die Stopps der Tabelle, Minuten auf 0,1 gleich |
| P2 | dieselben Fakten in gemischter Reihenfolge | geplant | dieselbe Route |
| P3 | zwei Fakten mit gleichem Wert am selben Ort | geplant | die kleinere Nummer ist dabei, die andere nicht |
| P4 | jeder Startpunkt und jede Zeit aus P1 | geplant | nie über der Zeit, kein Teilstück über der Grenze seiner Stufe, auch nach dem Glätten |
| P5 | Fakt genau 900 m vom Start, genau 650 m zum nächsten | geplant | erlaubt; einen Meter weiter erst in der gelockerten Stufe |
| P6 | letzter Stopp 22 m vor dem Start | geplant | er ist Nummer 1, der Weg ist gleich lang |
| P7 | 30 Minuten, wo erst 40 reichen | geplant | `TooFewStories(2, enoughFromMinutes: 40)`, gesucht wird in Zehnern bis 240 (P133) |
| P8 | zwei Fakten in ganz Reichweite | geplant | `TooFewStories(2, enoughFromMinutes: null)` |
| P9 | keine Fakten, Fakten ohne Ort | geplant | `TooFewStories(0, null)`, kein Fehler |
| P10 | vier passende Fakten, fünf passende | geplant mit Thema | bei vier gemischte Route mit `matchingStops`, bei fünf nur passende |
| P11 | zwei Themen | geplant | ein Fakt aus einem von beiden passt |
| P12 | Vorschlag genau bei 85 % und knapp darunter | geplant | kein Hinweis, Hinweis |
| P13 | Route mit 7 Stopps | Stopp entfernt | sechs Stopps, übrige gleich, die Nummer ist gesperrt |
| P16 | drei Stopps | entfernt | derselbe Plan (P133) |
| P17 | gesammelt, vorgemerkt, archiviert, ohne Ort, eigene in Prüfung, eigene veröffentlichte | Topf gebildet | nur die letzte ist drin |
| P19 | vier Geschichten in 400 m; hundert dünne Gegenden | geplant für jeden Zehner von 40 bis 240 | reicht eine Zeit, reicht auch jede längere, und bleibt viel Zeit übrig, liegen die Stopps enger (J265, E-795) |

## 2. Tests für den laufenden Rundgang und den Speicher (RG4)
Naht: `TourRun.apply`, der Port-Vertrag (derselbe Testsatz gegen beide Adapter), der Notifier mit
Ersatz-Uhr und Ersatz-Konto, `accountScopedKeys`.

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| L1 | neun offene Stopps | Stopp 3 hier gesammelt | nächster ist 4, am Ende 1 und 2 |
| L2 | neun offene Stopps | ein anderes Gerät hat 7 gesammelt | 7 erreicht, nächster bleibt 1 |
| L3 | Stopp 4 ist dran | 4 ausgelassen, dann zurückgeholt | 5 ist dran, dann wieder 4 |
| L4 | Stopp 2 ausgelassen | trotzdem hier gesammelt | erreicht, zählt mit |
| L5 | Stopp erreicht | ausgelassen, oder die Sammlung verliert ihn | bleibt erreicht |
| L6 | Fakt außerhalb der Route | zweimal gesammelt gemeldet | ein Abstecher |
| L7 | alle bis auf Stopp 9 erledigt, 9 nicht mehr geladen | Fakten geladen | Rückweg; kommt 9 wieder: unterwegs |
| L8 | laufend | Fakten sind leer oder gescheitert | nichts ändert sich |
| L9 | letzter Stopp erledigt, 51 m und 50 m vom Start | Ortung | Rückweg, dann angekommen |
| L10 | letzter Stopp liegt am Start | gesammelt, danach keine Ortung | angekommen |
| L11 | angekommen | Stopp zurückgeholt | unterwegs, `arrivedAt` leer |
| L12 | Ortung 31 m ungenau am Start | Rückweg | nicht angekommen, keine Meter |
| L13 | zehn Minuten im Stehen, eine Ortung je Sekunde, 10 m genau, 4,5 m Streuung, fester Zufall mit Startwert | Ortungen | 0 m |
| L14 | 720 m gerade, gleiche Streuung | Ortungen | zwischen 650 und 790 m |
| L15 | Sprung 201 m; Fahrt mit 10 m/s | Ortungen | nichts gezählt, danach normal weiter |
| L16 | Ortung mit 20 m Genauigkeit, 79 m und 80 m weiter | Ortung | nichts, dann 80 m |
| L17 | `lastSeenAt` genau 24 Stunden her, eine Sekunde mehr, in der Zukunft | geöffnet | weiter, Frage, weiter |
| L18 | Uhr zurückgestellt | beendet | Zeit null, kein Fehler |
| L19 | jeder Stand aller Phasen, dazu ein Vorschlag | geschrieben und gelesen | gleich, der Anker fehlt |
| L20 | jede kaputte Form aus 4b | gelesen | nichts, Eintrag weg, eine Meldung ohne Ort und Nummern |
| L21 | Schreiben hängt noch | beendet und „Fertig“ | der Schlüssel bleibt leer |
| L22 | Schreiben scheitert | Stopp gesammelt | der Rundgang läuft im Speicher weiter |
| L23 | Gast mit Rundgang | meldet sich an, ab | liegt beim Konto und nicht mehr beim Gast; beim Abmelden weg |
| L24 | Vorschlag 24 Stunden alt, eine Sekunde älter | geöffnet | da, weg |
| L25 | zwei Stopps seit dem Planen gesammelt | losgegangen | Route ohne sie; alle gesammelt: neu planen |
| L26 | Konto gewechselt, während Fakten laden | geladen | der alte Rundgang erscheint nicht beim neuen Konto |

## 3. Handlung mal Lage
„Wie sonst“ heißt: Die Lage ändert hier nichts. Nummern verweisen auf die Tests. Wo etwas nicht vorkommen kann, steht der Grund.

| Lage | Planen und Vorschau | Losgehen und gehen | Am Stopp sammeln | Beenden und Ergebnis |
|---|---|---|---|---|
| **Person:** Gast | wie sonst, unbegrenzt (J139) | wie sonst | merkt am Gerät wie jeder Fakt, Stopp erreicht | wie sonst |
| Konto | wie sonst | Stand je Konto | `collect_fact` | wie sonst |
| neues Konto, erster Start | Tutorial-Schritt nur bei Schalter an (A2) | wie sonst | wie sonst | wie sonst |
| meldet sich mittendrin an | Vorschlag geht mit (L23) | läuft weiter (L23) | gilt fürs Konto | Ergebnis geht mit |
| meldet sich mittendrin ab | Vorschlag weg (L23) | weg, Karte normal | wie sonst als Gast | Ergebnis weg |
| Konto gelöscht | wie Abmelden | wie Abmelden | geht nicht, das Konto ist zu | wie Abmelden |
| blockiert jemanden | dessen Geschichten fehlen im Topf | Stopp fällt nach dem Laden heraus (L7) | geht nicht, der Fakt ist weg | zählt nur, wenn vorher erreicht |
| Redaktion, minderjährig | wie sonst | wie sonst, Hinweis auf Verkehr für alle | wie sonst | wie sonst |
| **Gerät:** App beendet | Vorschlag 24 Stunden da (L24) | „Weiter bei Stopp 4 von 9“ (U5) | gesammelt bleibt gesammelt, Stand folgt dem Abgleich | Ergebnis kommt wieder (U7) |
| Hintergrund, Bildschirm aus | bleibt | Ortung ruht, nichts springt auf (J138), Zeit läuft | geht nicht ohne offene App | bleibt |
| Drehen | geht nicht, die App ist auf Hochformat festgelegt | ebenso | ebenso | ebenso |
| Uhr falsch | Frist nie negativ (L17) | Frage höchstens einmal zu viel (L17) | Server entscheidet mit seiner Uhr | Zeit null oder keine (L18) |
| Speicher voll | Vorschlag lebt bis zum Beenden der App | ebenso (L22) | wie sonst | ebenso |
| alte Fassung liest neuen Stand | verworfen (L20) | verworfen (L20) | wie sonst | verworfen |
| zweites Gerät | jedes plant für sich | Stopp gilt nach dem Abgleich (L2) | Münzen nur einmal, `collect_fact` | jedes für sich |
| 320 dp, Schrift 3,0 | Blatt scrollt, Knopf bleibt stehen, die Frage wächst nur bis 1,4 (B12) | Karte wächst, Liste im Blatt (U12) | wie sonst | scrollt (U12) |
| Screenreader | Liste statt Karte (K8) | Ansage bei Ankunft, Liste mit allem (U11) | wie sonst | Zahlen als ein Satz |
| weniger Bewegung | Karte springt statt zu fliegen (K7) | ebenso | wie sonst | keine Feier-Animation |
| Dunkel | Farben aus den Marken (K9) | ebenso | wie sonst | ebenso |
| **Netz:** von Anfang an keins | keine Fakten: Satz mit „Nochmal“ (B8) | „wartet auf eine Verbindung“ (4b) | vorgemerkt, zählt | wie sonst |
| reißt mittendrin ab | Planen geht weiter, Suche nicht (B7) | geht weiter, Weg bleibt stehen | vorgemerkt, zählt (N9) | wie sonst |
| langsam | Suche zeigt Warten, alte Antwort wird verworfen (B6) | Luftlinie, bis der Weg da ist | wie sonst | wie sonst |
| Antwort geht nach dem Buchen verloren | nichts wird gebucht | nichts wird gebucht | Wiederholung mit gleicher Kennung, Stopp erst dann erreicht | nichts wird gebucht |
| Server lehnt ab, Wartung | Satz in der Suche | nur Luftlinie | Stopp bleibt erreicht (N9) | wie sonst |
| **Ort:** verweigert | statt „Hier, wo ich bin“ steht „Standort freigeben“ (B2) | kein Start, Grund steht da (K5) | geht nicht | jederzeit |
| mittendrin entzogen | wie verweigert | „Standort wird gesucht“, Liste bleibt (U3) | geht nicht | jederzeit |
| ungenau | über 100 m kein eigener Standort als Start, auf der Karte kein schwarzer Punkt (B2) | über 30 m keine Meter, keine Ankunft (L12) | Grenze 30 m wie überall | „Hier beenden“ |
| springt | Vorschlag bleibt stehen (B5) | über 200 m zählt nicht (L15) | Tempo- und Abstandsregel wie überall | wie sonst |
| gefälscht | nutzlos | kein Gewinn | so gut oder schlecht wie ohne Rundgang | Zahlen sieht nur die Person |
| weit weg | Planen für andere Städte geht | bis 10 km, darüber „Hier neu planen“ (K4) | geht nicht | jederzeit |
| **Daten:** keine | zu wenige Geschichten (P9) | geht nicht ohne Vorschlag | geht nicht | geht nicht |
| eine, zwei | Satz, „Weiter“ gesperrt (B3) | nur wenn nach dem Planen welche gesammelt oder archiviert wurden, einer reicht | wie sonst | „1 von 1“ |
| sehr viele | höchstens 20 Stopps, Rechenzeit in der Handliste | wie sonst | wie sonst | wie sonst |
| inzwischen archiviert | beim Öffnen und Losgehen heraus (K6, L25) | übersprungen (L7), alle weg: eigener Satz (U8) | geht nicht | erreichte zählen |
| inzwischen geändert, verschoben | neue Werte beim Laden | Ziel ist der neue Ort | wie sonst | wie sonst |
| Übersetzung fehlt | Kategorie statt Anreißer, nie der deutsche Satz auf Englisch (K2) | ebenso | wie sonst | wie sonst |
| sehr lange Texte | Anreißer zwei Zeilen (K2) | ebenso | wie sonst | wie sonst |
| Bild fehlt | es gibt keins | es gibt keins | wie sonst | wie sonst |
| **Zeit:** zweimal schnell getippt | ein Schritt weiter, nie gleich los (B9) | ein Rundgang (K10) | Sperre des Sammelns | eine Rückfrage (U6) |
| in falscher Reihenfolge | späte Antwort verworfen (B6) | Stopp 3 vor 1 (L1) | wie sonst | geht jederzeit |
| Frist vorbei | nach 24 Stunden weg (L24) | Frage nach 24 Stunden (L17), nach 7 Tagen weg (U9) | wie sonst | Ergebnis nach 24 Stunden weg (U7) |
| Mitternacht, Zeitzone | gerechnet in UTC | gerechnet in UTC | wie sonst | gerechnet in UTC |
| **Missbrauch:** wiederholen für Münzen | verdient nichts | verdient nichts | nur einmal je Fakt | verdient nichts |
| veränderte App | rechnet nur bei sich | sendet nichts | Server prüft wie immer | nichts geht hinaus |
| fremde Kennung, Spam, Anstößiges | keine Eingabe wird gespeichert oder gezeigt | ebenso | wie sonst | wird nicht geteilt |
| Abschöpfen der Suche | Grenzen von `place-search`, Zähler J102 offen | Grenzen von `walking-route`, höchstens 10 je Ziel | wie sonst | nichts geht hinaus |
| **Leben:** Abbruch bei jedem Schritt | Zurück behält die Antworten (B10), beendet sind sie weg, der Vorschlag bleibt | bleibt gespeichert | Akte zu, Stopp offen | Rückfrage verneint: läuft weiter (U6) |
| Schnitzeljagd läuft | Umschalter weg, ein offenes Blatt fährt hinaus | Frage, erst löschen, dann schreiben (N5) | Jagd-Regeln | wie sonst |
| Schalter aus, Stand liegt da | nichts zu sehen (A1) | nichts zu sehen, Karte normal (A1) | wie sonst | Abmelden löscht (A3) |
| Sprache gewechselt | gleiche Stopps, andere Texte (K2) | ebenso | wie sonst | wie sonst |

## 4. Tests für RG1, RG3 und RG5 bis RG11
**RG1, vorhandene Tests.** T1: Die Schlüssel `fact_tour_shown`, `fact_device_seen` und `fact_first_launch_at` heißen nach dem
Umbenennen gleich, sonst sieht jeder das Tutorial noch einmal. T2: Jede Kategorie landet im selben Thema wie vorher, `heute`
in keinem.

**RG3, Naht: das Werkzeug.** S1: `--check` meldet eine geänderte Quelle. S2: doppelte Kennung, S3: Name fehlt in einer Sprache,
S4: 149 m und 150 m Abstand, S5: unbekannte Stadt, jeweils Abbruch mit Grund (bei 150 m keiner). S6: 40 Orte in 9 Städten.

**RG5, Naht: die Fragen als Widget, Fakten, Ortung und Suche als Ersatz.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| B1 | allererster Rundgang | Blatt offen | „Worauf hast du Lust?“, 60 Minuten, nichts gewählt oder nur „Highlights“ (P133, Abschnitt 5) |
| B2 | Ortung 101 m genau; 61 Sekunden alt; Zugriff verweigert | Startfrage | „Hier, wo ich bin“ fehlt oder sagt den Grund, „Woanders“ geht immer, keine Systemabfrage |
| B3 | dünne Gegend | Zeitfrage | ein Satz, „Weiter“ gesperrt, „Zurück“ führt zum Start |
| B4 | 40 Minuten, 70 reichen | Regler losgelassen | „In 40 Minuten geht hier kein Rundgang. Ab 70 Minuten schon.“ Beim Ziehen fehlt der zweite Satz |
| B5 | Vorschlag da | 150 m gelaufen, Fakten neu sortiert | derselbe Vorschlag |
| B6 | zwei Suchen, die erste antwortet später | beide fertig | Treffer der zweiten |
| B7 | Suche ohne Netz; 2 und 3 Zeichen | getippt | Satz, Orte bleiben; keine Anfrage, eine Anfrage |
| B8 | Fakten laden; scheitern | Blatt offen | Warten; „Nochmal“, nie „zu wenige“ |
| B9 | „Weiter“ zweimal schnell getippt | bei der Zeitfrage | ein Vorschlag, „Losgehen“ ist nicht mitgetippt |
| B10 | Suche oder Nadel offen | Zurück; „Entdecken“ | Startfrage, alter Startpunkt; Blatt zu, der Umschalter bleibt auch über der Nadel frei |
| B11 | Orte mit 0, 3 und 3 freien Geschichten | Liste offen | zwei Orte, bei Gleichstand nach Kennung |
| B12 | 320 dp, Schrift 3,0 | Blatt offen | kein Überlauf, Knopf erreichbar |
| B13 | „Natur“, 3 von 6 passen; keiner passt; 85 % und 84 % der Zeit | Zeitfrage | Satz mit 3 von 6; „Davon liegt hier nichts am Weg“; kein Satz, Satz mit den echten Minuten |
| B14 | Vorschlag da, ein Stopp entfernt | Lust, Start oder Zeit geändert | Rückfrage, siehe K12; ohne entfernten Stopp keine |
| B15 | Englisch | Blatt offen | „Tour“, Ortsnamen englisch, nichts Deutsches |

**RG6, Naht: Übersicht und Stopps als Widget, Kartenaufträge aufgezeichnet.** „Vorschau“ meint beide Blätter.

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| K1 | neun Stopps | Vorschau offen | Nummern 1 bis 9, geschlossene Linie, Startfahne sichtbar |
| K2 | Fakt ohne Anreißer, ohne Englisch, mit 300 Zeichen | gezeigt | Kategorie; Kategorie; zwei Zeilen. Nirgends ein Titel, auch nicht nach Tipp auf Nummer oder Zeile. Farbpunkte sind gar nicht antippbar (G1) |
| K3 | Stopp am Start | gezeigt | Fahne und Nummer nebeneinander |
| K4 | Start 801 m, 10.000 m, 10.001 m weg | „Losgehen“ | Entfernung steht da; geht; gesperrt mit „Hier neu planen“ |
| K5 | keine Ortung, Ortung 61 Sekunden alt | Vorschau offen | Grund statt Knopf |
| K6 | gespeicherter Vorschlag, ein Stopp archiviert | App geöffnet | Stopp fehlt, Zeit neu gerechnet, ein Satz dazu |
| K7 | weniger Bewegung | Stopp gezeigt | Karte springt |
| K8 | Screenreader | Vorschau offen | jede Zeile sagt Nummer, Kategorie, Entfernung, Knöpfe einzeln benannt |
| K9 | dunkel, 320 dp | gezeigt | lesbar, kein Überlauf |
| K10 | Vorschau offen | „Losgehen“ zweimal schnell getippt | ein Rundgang |
| K11 | noch drei Stopps | „Stopps“ offen | Kreuze gesperrt, ein Satz darüber sagt, warum |
| K12 | Stopps geändert | Lust, Start oder Zeit umgestellt, Frage verneint | Stopps und alte Antwort bleiben |

**RG7, Naht: Unterwegs-Ansicht mit Ersatz für Ortung, Uhr und Speicher.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| U1 | laufend | nächster Stopp | „Stopp 4 von 9“, Entfernung, Richtung, kein Titel |
| U2 | Stopp 4 | „Auslassen“, dann im Blatt zurückgeholt | 5, dann 4 |
| U3 | laufend | 19 und 20 Sekunden ohne Ortung; Zugriff entzogen | nichts; Satz und blasse Meter; Satz mit Weg in die Einstellungen |
| U4 | letzter Stopp erledigt | 50 m vor dem Start | „Geschafft!“, nichts springt auf, auch nicht bei offener Akte |
| U5 | gespeichert bei Stopp 4 | App geöffnet | „Weiter bei Stopp 4 von 9“ |
| U6 | „Beenden“ | verneint, bejaht, zweimal getippt | läuft weiter; Ergebnis; eine Rückfrage |
| U7 | beendet, 24 Stunden her, eine Sekunde mehr | App geöffnet | Ergebnis; Eintrag weg |
| U8 | kein Stopp erreicht, alle archiviert | Fakten geladen | „Diese Geschichten gibt es nicht mehr“ |
| U9 | 7 Tage ohne Bewegung, eine Sekunde mehr | App geöffnet | Frage; Eintrag weg |
| U10 | über 24 Stunden unbewegt | „Weitergehen“ | läuft, die Frage kommt nicht gleich wieder |
| U11 | Screenreader | Stopp erreicht, Start erreicht | je eine Ansage |
| U12 | 320 dp, Schrift 3,0, langer Anreißer | gezeigt | kein Überlauf, „Auslassen“ und „Beenden“ erreichbar |
| U13 | 0 von 9 erreicht | beendet | kein Ergebnis, Karte |
| U14 | Ergebnis mit zwei Abstechern, 26 Stunden Dauer | gezeigt | „9 von 9“, 2 Abstecher, keine Zeit, keine Münzen versprochen |

**RG8, Naht: Ankunftsregel als reine Funktion (N1 bis N3), sonst Kartenseite mit Ersatz hinter `WalkingRoutes`.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| N1 | Stopp 17 m, fremder Fakt 5 m entfernt | Ortung | Stopp; Fremder erst nach dem Schließen der Akte |
| N2 | Stopp 4 ist dran, 4 und 6 in Reichweite; nur 6 und 7 | Ortung | 4; der nähere |
| N3 | ausgelassener Stopp näher als ein offener | Ortung | der offene |
| N4 | Stopp, Abstecher, kein Rundgang | Akte offen | Schild, Schild, keins; kein Rätsel während des Rundgangs |
| N5 | Rundgang läuft; Jagd läuft | Jagd gestartet, bejaht und verneint; Rundgang gesucht | erst gelöscht, dann geschrieben; nichts geändert; Umschalter fehlt (E-482) |
| N6 | beide Stände liegen da | App geöffnet | Jagd läuft, Rundgang danach |
| N7 | Weg wird gezeigt | Stopp erreicht, ausgelassen | Weg weg, keine neue Anfrage |
| N8 | Rückweg | Karte offen; „Weg zeigen“ getippt; beendet | Luftlinie und Richtung, keine Anfrage; Fußweg zum gerundeten Start (P142); Weg weg |
| N9 | Stopp in Reichweite | Sammeln vorgemerkt; vom Server abgelehnt | erreicht; erreicht wie der Fakt selbst (E-481) |
| N10 | laufend | Tagesgeschichte, Begrüßung, Creator-Druck, eigene Geschichten | nichts davon auf der Karte, nach dem Ende wieder da |
| N11 | laufend | Ballon eines Stopps getippt | Teaserkarte ohne Kaufhinweis |
| N12 | laufend | Karte unten | genau eine |

**RG9.** A1: Schalter aus, gespeicherter Stand: Karte wie ohne Rundgang, kein Lesen des Schlüssels. A2: Tutorial-Schritt nur bei
Schalter an, sein Anker existiert. A3: Schalter aus, Abmelden löscht den Schlüssel. A4: jeder neue Text auf Deutsch und Englisch,
keine zwei Namen für dasselbe (J136). A5: Prüfliste Datenschutztext gegen das, was die App sendet.

**RG10, pgTAP und Vertragstest.** R1: Route mit zurückgezogenem Fakt kommt ohne ihn, unter drei gar nicht. R2: gesammelte Stopps
fallen beim Losgehen weg, bleibt keiner: „Diese Route kennst du schon“. R3: Entwurf, Stadt nicht live, fremde Rolle: nichts zu lesen,
42501 beim Schreiben. R4: zweimal veröffentlicht mit gleicher Kennung: ein Eintrag. R5: Fakt gelöscht, der in einer Route steht: wird
wegen `on delete restrict` abgelehnt, archivieren geht. Beim Austausch des alten Bestands deshalb zuerst die Routen. R6: `anon` liest
die Views, weil die Tabellen darunter eigene Leseregeln haben (`security_invoker` braucht das).

**RG11, Function gegen Ersatzdienst.** W1: 1, 21 und 22 Punkte. W2: Abstand 10.000 und 10.001 m. W3: alte Anfrage mit `from` und `to`
geht unverändert. W4: `stops` zusammen mit `to` ergibt 400.

## 5. Nur von Hand zu prüfen
Emulator mit aufgezeichnetem Weg, wenn nichts anderes dasteht.

1. Echtes Handy, echter Spaziergang mit 5 Stopps: Akku vorher und nachher, gelaufene Meter gegen eine zweite App.
2. Echtes Handy: Bildschirm sperren, 100 m gehen, entsperren. Die Karte findet den Stand, der verpasste Stopp springt beim nächsten Halt auf.
3. Rechenzeit für 240 Minuten mit dem vollen Bestand auf einem einfachen Android-Gerät, Ziel unter 100 ms (Entwicklungsrechner,
   5.000 Geschichten, 24.12.2026: im Mittel 25 bis 28 ms, höchstens 38 ms).
4. Startfahne und Nummern bei drei Zoomstufen, hell und dunkel, nahe Stopps überdecken sich nicht.
5. TalkBack und VoiceOver einmal von „Planen“ bis „Fertig“, ohne die Karte zu berühren.
6. Zwei Handys, ein Konto: Stopp am einen sammeln, am anderen gilt er nach dem Abgleich.
7. Texte auf Englisch von jemandem lesen lassen, der die App nicht kennt.
8. Mit dem neuen Faktenbestand die Messung aus Abschnitt 8 des Plans wiederholen: Wie viele Startpunkte geben 3 Stopps?

## 6. Grillrunden
**Runde 1.** *Janek:* Warum tut „Neu planen“ nichts? Neue Regel in 4c. *Schummler:* nichts zu holen, Suche und Weg haben ihre
Grenzen. *Eltern:* Verkehrshinweis steht jetzt immer da statt nur vor dem ersten Mal. *Datenschutz:* Startpunkt an den Routendienst,
Adresssuche und Speicher stehen nicht im Text (J161), vergessene Rundgänge bekommen eine Frist. *Dairen:* Reihenfolge beim Löschen
alter Fakten (R5). *Store:* keine neue Berechtigung, kein Hintergrund, nichts zu melden.
**Runde 2.** Eine neue Frage: Was, wenn alle Stopps verschwinden? Beantwortet mit U8. **Runde 3.** Nichts Neues.
