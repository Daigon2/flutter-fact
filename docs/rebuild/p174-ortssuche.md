# P174: Orte suchen und eine eigene Tour bauen

Plan vom 01.01.2027, gebaut ist S1. Grundlage sind E20, E22, E23 und E24 in `queue.md`. Die Zeilenangaben gelten
für den Stand vom selben Tag. Aussehen und Wortlaut entscheidet Janek, Tabellen entscheidet Dairen.

**Was am Ende geht:** Oben auf der Karte steht ein Suchfeld statt des Stadtnamens. Wer „Weimar“ oder „Schwabing“ tippt,
kommt dorthin. Ein Tipp auf das Plus legt einen Ort still in die eigene Tour, eine kurze Meldung bietet „Ansehen“ an.
Die Tour lässt sich zu Hause planen und Tage später gehen. Der bestehende Rundgang samt Coins bleibt, wie er ist.

## 1. Was es heute schon gibt

| Baustein | Wo | Für P174 |
|---|---|---|
| Alle veröffentlichten Geschichten, einmal geladen | `lib/features/facts/application/fact_providers.dart:101` | Suche über Geschichten ohne Server. Blockierte Personen fehlen dort schon |
| Ortsangabe je Geschichte (Stadtteil oder Ort) | `lib/features/facts/domain/value_objects/fact_text.dart:99` | Treffer „Schwabing“ |
| Städte mit Namen in mehreren Sprachen | `lib/features/city/domain/entities/city.dart:40` | „Munich“ findet München |
| Adresssuche mit Wartezeit, Merkspeicher und Fehlerfällen | `lib/features/creator/domain/place_search.dart`, `application/place_search_providers.dart:73` | Muster und Übergang, siehe Abschnitt 5 |
| Startsuche im Rundgang | `lib/features/tours/presentation/widgets/tour_start_question.dart:160` | erster Nutzer der neuen Vergleichsregel |
| Rundgang planen, Stopp herausnehmen, losgehen | `lib/features/tours/application/tour_planner.dart:202`, `active_tour_providers.dart:211` | Unterwegs-Ansicht bleibt, das Planen bekommt einen zweiten Weg |
| Station an der günstigsten Stelle einfügen | `lib/features/rally/domain/plan_editing.dart:58` | nur Vorbild, `tours` importiert es nicht |
| Nie zwei Touren oder Jagd zugleich | `lib/app/tours/hunt_or_tour.dart:45` | gilt auch für die eigene Tour |
| Flug der Karte zu Stadt oder Geschichte | `lib/app/city/city_flows.dart:40`, `lib/features/discovery/presentation/notifiers/map_flight_requests.dart:61` | Folge eines Treffers |
| Stadtname oben, öffnet das Städteblatt | `lib/features/discovery/presentation/widgets/map_top_chrome/map_city_pill.dart:5`, `lib/app/routing/app_routes.dart:626` | wird ersetzt, das Städteblatt bleibt erreichbar |
| Zurück per Wischen | `lib/app/routing/swipe_back.dart` | jede neue Seite nimmt `SwipeBackRoute` |

## 2. Fachliche Regeln

### 2.1 Was ein Treffer ist

| Art | Beispiel | Tipp auf die Zeile | Plus |
|---|---|---|---|
| Stadt mit Geschichten | München | Karte fliegt hin, Blatt zeigt die Stadt | nein |
| Ortsteil mit Geschichten | Schwabing, München | Karte fliegt zu diesen Geschichten | nein |
| Geschichte | Ortsangabe, darunter Entfernung und Titel | Karte fliegt hin, Karte der Geschichte steht unten | ja |
| Ort ohne Geschichten | Garching bei München | Karte fliegt hin, siehe 2.4 | nein |
| Kleiner Ort (später) | Brunnen, Denkmal | Karte fliegt hin, Kurztext | ja |

In die Tour passt nur, was einen genauen Punkt hat. Eine ganze Stadt ist kein Halt.

### 2.2 Wie verglichen wird

- **Groß und klein, Akzente, Bindestrich, Punkt und Leerzeichen zählen nicht.** „baden baden“ findet Baden-Baden,
  „St Pauli“ und „Sankt Pauli“ sind dasselbe.
- **Umlaute in allen drei Schreibweisen.** „München“, „Muenchen“ und „Munchen“ finden München, „Giessen“ findet Gießen.
  Dazu hat jeder Name zwei Vergleichsformen: eine mit ae, oe, ue und eine mit a, o, u. Gezeigt wird immer der echte Name.
- **Mehrere Wörter in beliebiger Reihenfolge.** Jedes getippte Wort muss ein Wort in Name oder Zusatz beginnen.
  „Frankfurt Oder“ findet nur Frankfurt (Oder), „Neustadt Weinstraße“ nur Neustadt an der Weinstraße.
- **Tippfehler** erst ab fünf Zeichen: ein Fehler, ab neun Zeichen zwei. Vertauschte Nachbarn zählen als einer.
  „Regensbrug“ findet Regensburg, „Nürmberg“ Nürnberg. Bei „Ulm“ wird nicht geraten.
- **Verzeihen nur, wenn nötig.** Gibt es einen genauen Treffer oder Wortanfang, bleiben die ungenauen weg.
- **Mindestens ein Wort muss den Namen treffen,** nicht nur den Zusatz. Sonst bringt „München“ über hundert Orte, weil auch
  „Landkreis München“ passt.

### 2.3 Reihenfolge

1. Name genau getroffen, dann Anfang des Namens, dann Anfang eines anderen Wortes, dann mit Tippfehler.
2. Bei gleicher Güte: Stadt mit Geschichten, Ortsteil mit Geschichten, Ort ohne Geschichten, Geschichte, kleiner Ort. Unter
   den Orten ohne Geschichten kommen Gemeinden vor Ortsteilen: „Frankfurt“ trifft 49-mal, davon 47 Ortsteile.
3. Danach die Entfernung zur **Mitte der Karte**, nie zum eigenen Standort.

Trifft die Eingabe nur den Titel einer Geschichte, steht sie hinter allen Namen. Höchstens drei Geschichten stehen sofort
da, der Rest hinter „Alle zeigen“. Sonst verdrängen vierzig Geschichten aus Schwabing den Ortsteil.

### 2.4 Die Fälle

| Eingabe | Was passiert |
|---|---|
| leeres Feld | Städte mit Geschichten, die nächste zuerst, dazu der Weg zur Stadtvorstellung. Keine Orte ohne Geschichten (E23) |
| ein oder zwei Zeichen, „ko“ | Wortanfänge aus Städten, Ortsteilen und Geschichten. Nichts verlässt das Handy |
| „Frankfurt“, „Neustadt“ | alle Treffer, jeder mit Landkreis oder Bundesland. Die App wählt nie selbst aus |
| „Schwabing“ | der Ortsteil mit dem Zusatz „München“, darunter Geschichten von dort |
| Ort ohne Geschichten | Bild des Ortes, ehrlicher Satz, nächste Stadt mit Geschichten samt Entfernung, ab P176 „Stadt wünschen“. Bis es Bilder gibt, steht dort die Karte |
| kein Treffer | ein Satz mit dem getippten Wort, darunter Städte mit Geschichten und „Auf der Karte suchen“ |
| ohne Netz | Treffer vom Handy bleiben, dazu ein Satz und „Nochmal versuchen“. Wurden die Geschichten nie geladen, sagt die App das |
| Geschichten laden noch | Städte stehen schon da, ein Platzhalter steht für den Rest. Nie „nichts gefunden“, solange etwas lädt |
| Halt einer laufenden fertigen Tour | nur die Ortsangabe, kein Titel. `sealedFactsProvider` sagt, welche das sind (E20) |
| Ausland, „Wien“ oder „Rom“ | findet die Stadt, wenn sie Geschichten hat. Deutschland ist Datenlage und steht nicht als Regel im Code |

### 2.5 Die eigene Tour

- **Dazulegen ist still.** Neue Halte kommen dorthin, wo sie den kleinsten Umweg machen. Wer die Reihenfolge einmal von Hand
  geändert hat, bekommt neue Halte ans Ende. Die Meldung bietet „Ansehen“ an, sie verschwindet von selbst.
- **Zweiter Tipp** auf das Plus nimmt den Halt wieder heraus. Auch das Herausnehmen hat „Rückgängig“.
- **Ein Halt reicht**, mehr als 20 gehen nicht (`tourMaxStops`, `tour_run.dart:12`). Beim 21. sagt die Meldung warum und
  führt mit „Ansehen“ zur Tour.
- **Schon Gesammeltes darf hinein.** Wer Besuch herumführt, will seine Lieblingsorte zeigen. Coins gibt es dafür nicht noch
  einmal, denn sie hängen am Einsammeln, und daran ändert P174 nichts.
- **Verschwindet eine Geschichte**, fällt ihr Halt heraus, und die Tour sagt es einmal.
- **Alles bleibt lesbar** (J404). Versiegelt sind nur fertige Touren.
- **Losgehen** geht wie heute ab höchstens 10 km Entfernung (`tour_position.dart:14`). Weiter weg steht dort die
  Entfernung, und die Tour bleibt gespeichert. Läuft schon etwas, fragt `mayStartTour`.

## 3. Wohin der Code gehört

Die Regel im Repo ist etwas weicher als „Features kennen einander nicht“: Öffentliche `domain`- und `application`-Verträge
anderer Features sind erlaubt, `data` und `presentation` nie (`dependency-rules.md`, Regeln 8 bis 10). Neue Verbindungen
brauchen trotzdem eine Freigabe (`escalation.md`, Stufe 3). Dieser Zuschnitt kommt ohne aus:

| Teil | Ort | Grund |
|---|---|---|
| Vergleich zweier Texte (2.2) | `lib/core/localization/search_text.dart` | kein Fachbegriff, zwei Nutzer, Nachbar von `apostrophe.dart` |
| Trefferarten und Reihenfolge (2.1, 2.3) | `lib/features/discovery/domain/`, `application/` | laut `domain-map.md` gehört die Suche zu Discovery. Den Textvergleich bekommt die Domain hereingereicht, denn sie darf `core` nicht importieren |
| Halte, Reihenfolge, Grenzen (2.5) | `lib/features/tours/domain/`, `application/` | Tours besitzt geordnete Halte |
| Verbindung von Suche, Karte, Tour und Meldung | `lib/app/search/` | nur `lib/app` setzt zusammen |

`tours` importiert `discovery` nicht, das gäbe einen Kreis: `discovery` liest `tours` bereits. Auch das Plus läuft über
`lib/app`. Der Vertrag `PlaceSearch` bleibt vorerst im `creator`.

**Ein ADR ist für S1 bis S7 nicht nötig**, ein neues Paket auch nicht. Dairens Freigabe brauchen S8 (mehr Suchtext an
einen Dienst) und S9 bis S11 (Tabellen und Funktionen). Links von außen auf Suche oder Tour baut P174 nicht.
Alles Sichtbare liegt hinter einem neuen Schalter `map-search` in `lib/app/new_features/new_features.dart`, ab Werk aus.

## 4. Schritte

Jeder Schritt ist ein PR, zuerst der rote Test. Für alle gelten die Prüfungen aus `quality-gates.md`, Deutsch und Englisch,
200 % Schrift, Vorlesehilfe und hell wie dunkel. **Nur S1 nützt sofort und für sich.** S2 bis S5 sind baubar, aber toter
Code, bis S6 und S7 kommen. Empfehlung: S1 jetzt, S2 bis S5 erst, wenn Janeks Urteil zum Aussehen absehbar ist.

**S1 Suchen verzeiht Umlaute und Tippfehler. Gebaut am 01.01.2027** (im Rundgang, also hinter `walking-tour`).
- Dateien: neu `core/localization/search_text.dart`, geändert `tours/application/tour_start_spots.dart:31` und der
  Aufruf in `tour_start_question.dart`. Geschichten findet die Startsuche weiterhin nicht.
- Rot: alle Beispiele aus 2.2, auch die Gegenproben („Ulm“ findet nicht „Elm“). E-738 (beide Apostrophe) bleibt grün, das
  leere Feld zeigt weiter alle Startpunkte. Ein Tippfehler-Treffer verschwindet, sobald es einen genauen gibt.
- Fertig, wenn „Isarthor“ in der Startsuche das Isartor zeigt, auch ohne Netz.
- So gebaut, über den Plan hinaus: Ab drei Zeichen zählt auch die Wortmitte, damit „tor“ weiter das Isartor findet. Beim
  Raten muss der erste Buchstabe stimmen, sonst fände „Hamberg“ Bamberg. Verglichen wird nur der Name in der Sprache der App.

**S2 Suche auf dem Gerät. Sofort baubar, allein toter Code bis S6.**
- Dateien: neu `discovery/domain/map_search.dart` (Trefferarten, Reihenfolge), `discovery/application/map_search_providers.dart`.
- Rot: jede Zeile aus 2.3 und 2.4, die ohne Server auskommt. Dazu: gleiche Ortsangaben werden ein Ortsteil, versiegelte
  Halte ohne Titel, englische Namen, 1.500 Geschichten in einem vorher gemessenen Zeitbudget.
- Fertig, wenn der Zustand „lädt“, „Treffer“, „nichts“ und „ohne Netz“ unterscheidet.

**S3 Regeln der eigenen Tour. Sofort baubar, allein toter Code bis S7.**
- Dateien: neu `tours/domain/entities/own_tour.dart`, `tours/domain/own_tour_editing.dart`.
- Rot: kleinster Umweg, Reihenfolge von Hand bleibt, doppelter Halt ändert nichts, 20 gehen und 21 nicht, Herausnehmen und
  Rückgängig ergibt die alte Liste, Halte in zwei weit entfernten Städten, verschwundene Geschichte.
- Ein Halt trägt von Anfang an Art und Nummer, damit kleine Orte später ohne Umbau dazukommen.

**S4 Die eigene Tour behalten. Sofort baubar, allein toter Code bis S7.**
- Dateien: neuer Vertrag in `tours/domain/`, Speicher in `tours/data/`, `lib/app/account/account_data_wipe.dart:72`.
- Eigener Platz neben dem Rundgang, und zwar als Liste (Frage 2). Der Rundgang bleibt bei einem Platz und 24 Stunden
  (`saved_tour.dart:97`), eigene Touren haben keine Frist. Gespeichert werden Nummern und Reihenfolge, kein Standort.
- Rot: nach Neustart und nach fünf Tagen noch da, getrennt je Konto, der Stand des Gastes zieht beim Anmelden mit, Abmelden
  und Löschen räumen auf, kaputte Daten werden verworfen und gemeldet, ein Rundgang-Vorschlag überschreibt sie nicht.

**S5 Losgehen mit der eigenen Tour. Sofort baubar, allein toter Code bis S7.**
- Dateien: `tours/domain/entities/tour_run.dart:206`, `tour_seal.dart`, `tour_on_map.dart`, `active_tour_providers.dart:243`,
  `tour_texts.dart`.
- Der Kern: `isCurated` entscheidet heute mehreres auf einmal, nämlich Versiegeln, Texte, offene Linie mit Ziel und ob Gesammeltes
  sofort als erledigt gilt. Die eigene Tour braucht eine dritte Art: nichts versiegelt, offene Linie, und ein schon
  gesammelter Halt ist erst erledigt, wenn jemand dort war.
- Rot: Rundgang und fertige Tour verhalten sich unverändert, gespeicherte Stände von gestern bleiben lesbar, ein gesammelter
  Halt bleibt offen, ein Halt allein reicht, nach dem Ende liegt die eigene Tour noch da, läuft schon etwas, startet nichts.

**S6 Suchfeld und Treffer. Wartet auf Janek (Aussehen, J407), braucht S2. Für sich nützlich.**
- Dateien: `map_top_chrome.dart:120`, `app_routes.dart`, neu `lib/app/search/`, Texte, Schalter.
- Rot: Feld ersetzt den Stadtnamen nur mit Schalter, Städteblatt und Stadtvorstellung bleiben erreichbar, Tipp auf einen
  Treffer schließt die Suche und fliegt hin, Zurück per Wischen und Taste führt auf die Karte an die alte Stelle, die
  Tastatur verdeckt keinen Treffer, auf einer laufenden Tour bleibt das Blatt klein (J408).
- Fertig, wenn jeder Fall aus 2.4 einen Ausweg zeigt. Orte ohne Geschichten kommen erst mit S8 oder S9. Bis dahin lautet der
  Satz bei „Garching“ nicht „gibt es nicht“, sondern „dazu haben wir noch nichts“ (Wortlaut Janek).

**S7 Plus, Meldung und „Deine Tour“. Wartet auf Janek (Aussehen), braucht S3 bis S6.**
- Dateien: `lib/app/search/`, `lib/app/tours/`, neue Seite in `tours/presentation/`, Platz in Entdecken (E24).
- Rot: Plus springt nirgendwohin, „Ansehen“ öffnet die Tour, Ziehen und Herausnehmen auch ohne Geste bedienbar, Losgehen
  gesperrt ab 10 km mit Erklärung, leere Tour führt zurück zur Suche. Der Fußweg wird erst auf der Seite „Deine Tour“
  gefragt, höchstens zehnmal wie beim Rundgang. Teilstücke über 10 km rechnet die Function nicht, dort steht die Luftlinie.
- Wird der PR zu groß: zuerst Plus und Seite, danach Ziehen und Platz in Entdecken.

**S8 Übergang: Orte ohne Geschichten über den Adressdienst. Wartet auf Janek und Dairen, nur für die Testgruppe.**
- Die Vorschläge haben heute einen gemeinsamen Zustand für alle Felder (`place_search_providers.dart:73`). Die Kartensuche
  bekommt einen eigenen. Rot: zwei Felder stören sich nicht, unter drei Zeichen geht nichts hinaus, der Datenschutztext
  nennt die Kartensuche. Entfällt, wenn S9 rechtzeitig kommt.

**S9 Alle Orte in Deutschland mit Bild. Wartet auf Dairen (D-34, D-08) und P177.**
- Rot: Antwort auf falsche Formen prüfen, Bildnachweis sichtbar, „Bild aus der Nähe“ beschriftet, Ausfall lässt die
  Gerätetreffer stehen. Fertig, wenn eine Stichprobe von hundert Orten nie eine leere Seite zeigt.

**S10 Kleine Orte als Treffer und Halt. Wartet auf Dairen (D132) und auf P160.** Nur Orte mit bestätigtem Punkt.

**S11 Eigene Touren auf mehreren Geräten. Wartet auf Dairen (D-13).** Darf nach dem Start kommen, Gäste ausgenommen.

## 5. Datenschutz und Grenzen

- **S1 bis S6 schicken beim Tippen nichts ab.** Verglichen wird auf dem Gerät. Der Suchtext steht in keinem Protokoll
  und wird nicht gespeichert, auch nicht als „zuletzt gesucht“.
- **S7** fragt den Fußweg über den eigenen Server. Übertragen werden gerundeter Start und die Orte der Halte, wie heute beim
  Rundgang (`docs/legal/datenschutz.de.md:121`). Der Text muss die eigene Tour nennen.
- **Adressdienst heute:** Vorgabe ist Photon, direkt vom Handy, mit Suchtext, Sprache und auf etwa 11 km gerundeter
  Kartenmitte. Laut `p107-ort-suche.md` nur für die Entwicklung und eine kleine Testgruppe. Vor dem Store-Start kommt der Wechsel auf
  openrouteservice über die eigene Function (J103). Dort gelten laut `p41-fussweg.md` 3.000 Suchen am Tag für alle
  zusammen und 100 je Minute. Beides steht dort als nicht an der Quelle geprüft.
- Die Kartensuche benutzt jeder, das Einreichen kaum jemand. Dafür ist dieses Kontingent knapp, also ist S9 das Ziel.
- **Texte vor dem Einschalten von S8 oder S9:** Abschnitte 9.8 und 9.9 der Datenschutzerklärung nennen nur das Einreichen.
  Anzupassen sind auch die englische Fassung und die Angaben zum Suchverlauf in `docs/store/`. Mit S4 gehört die eigene
  Tour in den Abschnitt über den Gerätespeicher (`datenschutz.de.md:351`), dort fehlt schon der Rundgang.

## 6. Widersprüche und offene Fragen

**An Janek**
1. **Dürfen Geschichten mit Titel in der Suche stehen?** `nv1-rundgang.md:288` und `p133-einrichten.md` sagen nein (E-378),
   E22 und J404 wollen jede Geschichte wählbar. Empfehlung: ja, mit der Ortsangabe als Zeilentitel und dem Titel klein
   darunter. Die Startsuche bleibt ohne Geschichten, versiegelte Halte bleiben verdeckt.
2. **Was tun bei Halten in zwei Städten?** Empfehlung: Die App führt still eine Tour je Gegend und sagt es in der Meldung
   („In deiner Tour für Göttingen“). Gegend heißt: höchstens 30 km, wie bei der Stadtzuordnung (`city_at.dart:6`).
3. **Rundweg oder offene Strecke?** Der Rundgang endet am Start. Empfehlung: Die eigene Tour endet am letzten Halt und beginnt beim
   ersten. Ein Rundweg wird später ein Schalter.
4. **Darf Gesammeltes hinein, und reicht ein Halt?** Der Rundgang wirft Gesammeltes heraus und verlangt zum Planen drei.
   Empfehlung: ja und ja, nur für die eigene Tour.
5. **Suchfeld statt Stadtname** ist noch eine Empfehlung (J407), kein Beschluss. Es steht so in der Probe, über die Janek
   gerade urteilt. Sagt er nein, ändert sich nur S6.

Die Fragen 1 bis 4 stehen gesammelt als J410 in `fragen.md`.

**An Dairen**
6. **Die vorgeschlagene Suche kennt die Ortsliste nicht.** `search_places` liefert Stadt, Geschichte und kleiner Ort, aber weder
   die 14.651 Orte aus P177 noch Landkreis oder Bild. Ohne Landkreis lässt sich „Neustadt“ nicht unterscheiden. Empfehlung:
   D-08 und D-34 zusammen entscheiden, eine Suche über alles, mit Zusatz, Bild und Nachweis in der Antwort.
7. **Drei Modelle für „Ort“ liegen nebeneinander:** P106 (`app.cities` mit `kind`), `small_places` und die Ortstabelle aus D-34.
   Empfehlung: eine Entscheidung für alle drei, bevor das erste live geht. Der Vorschlag dazu, auch für Frage 6, liegt in
   `docs/handover/places-proposal-2027-01-01.md`.
8. **Mindestlänge:** der Datenbankvorschlag nennt zwei Zeichen, Adresssuche und Function drei. Empfehlung: der Server ab drei,
   ein und zwei Zeichen beantwortet das Handy. Die Beispiele aus 2.2 gelten als Prüfliste für beide Seiten.

**Ohne Rückfrage lösbar**
9. **Planen für eine fremde Stadt:** Der Rundgang nimmt die Stadt, in der man steht, und erst danach die der Karte
    (`tour_city.dart:24`, mit Test). Für die eigene Tour zählt allein, was hineingelegt wurde. Der Rundgang bleibt, wie er ist.
10. **J260 sagt, Geschichten hätten in der App keinen Ortsnamen.** Das Feld gibt es. Ob die neuen Texte es füllen, muss vor S6
    geprüft sein. Ist es leer, stehen dort Kategorie und Entfernung.
11. **`queue.md` lässt ganz P174 auf P173 warten.** S1 bis S5 hängen nicht daran.
12. **Ungefähre Kartenpunkte (J409)** dürfen Halt sein, mit demselben Hinweis wie auf der Karte.
