# Rundgang: Fälle und Tests

Gehört zu `nv1-rundgang.md`, Stand 23.12.2026. Regeln und Zahlen stehen dort in 4, 4a und 4b, hier steht,
was in welcher Lage passiert und welcher Test es beweist.

## 1. Tests für den Planer (RG2)
Naht: `planTour` und `editTour`, reine Funktionen. Keine Uhr, kein Netz.

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| P1 | die 300 erfundenen Fakten aus 4a | geplant für 30, 60, 90, 120, 180, 240 | genau die Stopps der Tabelle, Minuten auf 0,1 gleich |
| P2 | dieselben Fakten in gemischter Reihenfolge | geplant | dieselbe Route |
| P3 | zwei Fakten mit gleichem Wert am selben Ort | geplant | die kleinere Nummer ist dabei, die andere nicht |
| P4 | jeder Startpunkt und jede Zeit aus P1 | geplant | nie über der Zeit, kein Teilstück über der Grenze seiner Stufe, auch nach dem Glätten |
| P5 | Fakt genau 900 m vom Start, genau 650 m zum nächsten | geplant | erlaubt; einen Meter weiter erst in der gelockerten Stufe |
| P6 | letzter Stopp 22 m vor dem Start | geplant | er ist Nummer 1, der Weg ist gleich lang |
| P7 | 30 Minuten, wo erst 60 reichen | geplant | `TooFewStories(2, enoughFromMinutes: 60)` |
| P8 | zwei Fakten in ganz Reichweite | geplant | `TooFewStories(2, enoughFromMinutes: null)` |
| P9 | keine Fakten, Fakten ohne Ort | geplant | `TooFewStories(0, null)`, kein Fehler |
| P10 | vier passende Fakten, fünf passende | geplant mit Thema | bei vier gemischte Route mit `matchingStops`, bei fünf nur passende |
| P11 | zwei Themen | geplant | ein Fakt aus einem von beiden passt |
| P12 | Vorschlag genau bei 85 % und knapp darunter | geplant | kein Hinweis, Hinweis |
| P13 | Route mit 7 Stopps | Stopp entfernt | sechs Stopps, übrige gleich, die Nummer ist gesperrt |
| P14 | danach „+ 1“ | bearbeitet | ein anderer Stopp kommt, nicht der entfernte |
| P15 | 20 Stopps, oder nichts mehr in Reichweite | „+ 1“ | derselbe Plan |
| P16 | ein Stopp | entfernt | derselbe Plan |
| P17 | gesammelt, vorgemerkt, archiviert, ohne Ort, eigene in Prüfung, eigene veröffentlichte | Topf gebildet | nur die letzte ist drin |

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
| L13 | zehn Minuten im Stehen, 4,5 m Streuung, fester Zufall | Ortungen | 0 m |
| L14 | 720 m gerade, gleiche Streuung | Ortungen | zwischen 680 und 780 m |
| L15 | Sprung 201 m; Fahrt mit 10 m/s | Ortungen | nichts gezählt, danach normal weiter |
| L16 | Ortung mit 20 m Genauigkeit, 39 m und 40 m weiter | Ortung | nichts, dann 40 m |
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
