# P142 Echter Fußweg im Rundgang

Stand 24.12.2026. Entscheidung von Janek vom selben Tag: Der ganze Rundgang samt Startpunkt und Rückweg darf über unseren
Server an openrouteservice gehen (J161 b, D41 b). Der Planer rechnet weiter mit der Luftlinie. Erst zum fertigen Vorschlag
holt die App einmal den wirklichen Weg.

**Der echte Dienst wurde nie gefragt.** Alles unten ist mit Ersatz geprüft. Ob openrouteservice 21 Zwischenpunkte annimmt,
zeigt sich erst mit dem Schlüssel. Bis die Function eingespielt ist, bleibt es überall bei der Schätzung.

## Verhalten

| Lage | Was passiert |
|---|---|
| Zeitregler, auch beim Zurückkehren aus der Übersicht | Schätzung aus der Luftlinie mal 1,35, keine Anfrage |
| Übersicht oder Stopps, Vorschlag steht 500 ms | eine Anfrage: Start, alle Stopps, Start. Die Schätzung liegt schon da, nichts lädt sichtbar |
| Antwort da | Linie folgt den Straßen und liegt sofort ganz da. „Zeit“ und „Stopps“ zeigen Minuten und Kilometer des Wegs (70 m je Minute, 6 Minuten je Stopp). Statt „Die Meter sind aus der Luftlinie geschätzt.“ steht „Strecke und Zeit gelten für den echten Fußweg.“, eine Vorlesehilfe sagt den Satz an |
| über 15 % und über 10 Minuten länger als gewünscht | derselbe Platz sagt es mit der Zahl (J268). Kein Stopp fällt von selbst weg |
| unter 85 % der gewünschten Zeit | „40 von 60 Minuten“, wie bei der Schätzung |
| der Weg ragt aus dem Bild | die Karte fährt so weit zurück, dass Weg und Stopps über dem Blatt frei liegen. Passt alles, bleibt sie stehen |
| Stopp gestrichen, Zeit oder Start geändert | die alte Anfrage wird abgebrochen, nach 500 ms geht eine neue hinaus |
| derselbe Ring noch einmal | keine Anfrage, die letzten zehn Wege liegen im Arbeitsspeicher. Abmelden leert ihn |
| elfte Anfrage in einem Einrichten | geht nicht hinaus, Schätzung |
| kein Dienst, kein Netz, `busy`, `refused`, kein Weg, ein Teilstück über 10 km | Schätzung, kein Wort dazu. Denselben Ring fragt die App erst beim nächsten Öffnen wieder |
| Blatt zu, bevor die 500 ms um sind | nichts geht hinaus |
| „Losgehen“ | der Weg bleibt auf der Karte, bis der letzte Stopp erledigt ist. Bei „Weg zeigen“ macht er Platz |
| App neu gestartet | der Weg fehlt unterwegs, er wird nicht gespeichert |
| Rückweg | „Weg zeigen“ wie bei einem Stopp, sonst Entfernung und Richtung. „Hier beenden“ ist der zweite Knopf |
| Weg erscheint | der Kartennachweis klappt auf und nennt „© openrouteservice by HeiGIT“, nach fünf Sekunden wird er wieder zum „i“ |
| Schalter `walking-tour` aus | nichts davon |

**Was hinausgeht:** der Startpunkt auf vier Nachkommastellen (rund zehn Meter), am Anfang und am Ende gleich, und die Orte
der Stopps. Auch das Ziel des Rückwegs ist so gerundet. Kein Konto, keine Sitzung, nichts im Log.

## Aufbau

| Teil | Ort |
|---|---|
| Frage für einen Rundgang | `WalkingQuestion.tour` in `discovery/domain/walking_routes.dart` |
| Wann gefragt wird, Zwischenspeicher | `tours/application/tour_walk.dart` |
| Ob der Weg gerade gilt | `tourWalkOnMapProvider` in `tours/application/tour_on_map.dart` |
| Verbindung der beiden | `askTourWalkProvider` in `lib/app/tours/tours_composition.dart` |
| Rückweg | `TourHomeWay` in `discovery/presentation/notifiers/tour_stop_requests.dart`, danach `way_route.dart` wie bei jedem Ziel |
| Server | `stops` in `supabase/functions/walking-route/`, übernommen aus `vorschlag/p125-themenrouten` |

## Tests

| Datei | Fälle |
|---|---|
| `test/features/tours/application/tour_walk_test.dart` | eine Anfrage, Pause und Abbruch, kein zweites Mal, Grenze von zehn, kein Dienst, Kontowechsel, „deutlich länger“, keine Koordinaten im Text |
| `test/features/discovery/data/server_walking_routes_test.dart` | „ein ganzer Rundgang ist eine Frage, beide Enden gerundet“ |
| `test/features/tours/presentation/tour_overview_test.dart`, `tour_setup_map_test.dart` | Gruppen „der echte Weg (P142)“: Zahlen, Sätze, Ansage, Schrift 3,0, Linie, Kamera |
| `test/app/tours/tours_on_main_map_test.dart` | Gruppe „der echte Weg (P142)“: was wirklich hinausgeht, Nennung, Losgehen, jede Ablehnung, Blatt zu, über 10 km |
| `test/app/tours/tour_and_the_map_test.dart` | N8: der Rückweg |
| `supabase/functions/tests/walking-route-test.ts` | W1 bis W4 |

## Offen

**E-755 Die Stoppliste zeigt weiter Luftlinie.** „310 m“ je Stopp kommt beim Einrichten aus der Luftlinie, die Summe in der
Übersicht seit P142 aus dem Weg. Der Server gibt nur die Linie zurück, nicht, wo auf ihr die Stopps liegen. openrouteservice
liefert die Längen je Teilstück mit, die Function müsste sie weiterreichen. Siehe J269.

**J268 Wie sagt die App, dass der echte Weg deutlich länger dauert?** Gebaut: „Zu Fuß dauert das etwa 20 Minuten länger, als
du wolltest. Nimm Stopps heraus, wenn es kürzer sein soll.“ Englisch: „On foot this takes about 20 minutes longer than you
wanted. Remove stops if you want it shorter.“ a) so lassen; b) nur die Zeit zeigen, ohne Satz; c) die App streicht selbst.
**Empfehlung: a.** Bei b fällt es kaum auf, bei c verschwindet eine Geschichte, die jemand gerade gesehen hat.

**J269 Sollen auch die Entfernungen in der Stoppliste vom echten Weg kommen?** a) erst lassen; b) die Function um die Längen
je Teilstück erweitern. **Empfehlung: b, aber erst nach dem ersten Test mit dem echten Dienst**, dann steht fest, was er
wirklich liefert.
