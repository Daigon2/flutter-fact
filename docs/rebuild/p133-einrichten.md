# P133 Einrichten, Frage für Frage

Stand 24.12.2026. Freigegeben von Janek (E11) mit der Skizze „FACT Schritt für Schritt“, Variante „Karte“:
https://claude.ai/artifact/CpvcFqfUN8c24dzHitU9vR (nur für Janek sichtbar). Alles Nötige steht deshalb hier im Text.

Dieser Plan ändert **das Einrichten** von Rundgang, Schnitzeljagd und schneller Rallye und legt Reihenfolge und Aussehen
für „Selbst planen“ fest. Was danach kommt (gehen, sammeln, Ergebnis), bleibt. Es gelten weiter `nv1-rundgang.md` 4a bis 4c
und `nv1-rallye.md`. **Wo sie abweichen, gilt Abschnitt 9 hier.** Die Geschichte des Tages steht in `p134-tageskreis.md`.

## 1. Begriffe

| Begriff | Bedeutung |
|---|---|
| Einrichten | Alles zwischen dem Tipp auf „Rundgang“, „Nur ich“ oder „Mit Freunden“ und dem Losgehen |
| Frage | Ein Blatt mit genau einer Entscheidung |
| Übersicht | Das letzte Blatt: alle Antworten als Zeilen, jede antippbar, ein roter Knopf |
| Highlight | Ein Ort, den man in der Stadt gesehen haben muss. Kein Thema, sondern ein Merkmal des Orts |
| Gebiet | Die Fläche, die Jagd und Rallye statt der Stationen zeigen |

## 2. Das Blatt

Ein Baustein für alle Abläufe, reine Oberfläche ohne Fachwissen: `lib/core/widgets/step_sheet.dart`. Features sehen die
Oberfläche anderer Features nicht, deshalb liegt er in `core`.

| Teil | Regel |
|---|---|
| Kopf | links „Zurück“, Mitte ein Balken je Frage, rechts „Schließen“. Alle Tippflächen mindestens 44 × 44 |
| Zurück | Schnitzeljagd und Rallye: ab der ersten Frage, von dort zu „Wer spielt mit?“. Rundgang: ab der zweiten, die erste schließt man mit ✕, „Entdecken“ oder Ziehen. Die Zurück-Geste von Android tut dasselbe, bei der ersten Frage im Rundgang schließt sie |
| Wechsel | Das Blatt bleibt stehen und passt in 300 ms seine Höhe an. Der Inhalt rückt 44 px nach, vorwärts von rechts, zurück von links |
| Ziehen | über 90 px nach unten schließt, darunter federt es zurück |
| Listenfrage | Antippen wählt und geht weiter. Kein eigener „Weiter“-Knopf |
| Weniger Bewegung | keine Übergänge, die Karte springt |
| Sinnbilder | keine Emojis (E11). Farbpunkte für Themen, ein Stern für Highlights, sonst Striche aus der App |

**Schließen und Wiederkommen.** ✕ führt dorthin, wo man herkam, ohne Rückfrage. Die Antworten bleiben im Arbeitsspeicher, bis
die App beendet wird oder jemand sich abmeldet. Beim Wiederkommen steht man bei der ersten Frage, alles ist noch gewählt.
Gibt es im Rundgang schon einen gespeicherten Vorschlag, geht es wie heute gleich zur Übersicht (`TourPlanningNotifier.open`).

## 3. Platz für die Karte (Janek, 24.12.2026)

Auf kleinen Handys blieb nur ein schmaler Streifen Karte. Deshalb:

1. **Beim Planen eines Rundgangs verschwinden** Stadt-Pille, Coins, Level-Ring, Kompass und die Tab-Leiste. Der Umschalter
   „Entdecken / Rundgang“ rückt von 138 auf 54 dp (`MapTopChrome.cityTop`). Alles fährt in 340 ms weg und beim Schließen
   zurück. Muster für die Leiste ist `readingModeProvider` in `app_shell.dart`; der Mini-Player bleibt wie dort stehen.
2. **Freie Karte** zwischen Umschalter und Blatt: mindestens 170 dp ab 700 dp nutzbarer Höhe, darunter mindestens 110.
3. **Das Blatt ist höchstens** so hoch: Fragen und Übersicht 66 % der Höhe, Listen (Orte, Stopps) 58 %, Nadel 45 %. Mehr
   Inhalt scrollt, der rote Knopf bleibt unten stehen.
4. **Unter 700 dp Höhe** wird es dichter: Überschrift 25 statt 28, Themenzeilen 44 statt 50, Startzeilen 52 statt 58.
5. **Ab Schriftgröße 1,3** gilt Regel 2 nicht mehr. Das Blatt darf 78 % hoch werden, wie heute `TourSheet`.
6. Bei offener Tastatur liegt das Blatt über ihr, das Eingabefeld ist immer zu sehen.

Gemessen in der Skizze bei 375 × 640: Vorher war das Blatt bei jeder Frage 458 px hoch, jetzt 371 (Lust), 328 (Start) und 350 (Zeit).

## 4. Rundgang

**Ablauf:** Lust → Start → Zeit → Übersicht. Nebenwege: Start → Suche → Nadel; Übersicht → Stopps.

| Schritt | Karte | Blatt |
|---|---|---|
| **Worauf hast du Lust?** | ganze Stadt, jede freie Geschichte ein Punkt in ihrer Themenfarbe, eigener Standort als schwarzer Punkt | acht Felder in zwei Spalten: Highlights und die sieben `FactTopic`. Mehreres geht. „Weiter“, **nie eine Anzahl** |
| **Wo geht’s los?** | fährt zum eigenen Standort, Geschichten ringsum | höchstens vier Zeilen, siehe unten |
| **Wie viel Zeit hast du?** | die Route wächst ab der Stelle, an der sie sich ändert | große Zahl, Regler 40 bis 240 in Zehnern, Anfang 60, daneben Stopps und Kilometer |
| **Dein Rundgang** | Route und Nummern | Themen, Start, Zeit, Stopps, „Losgehen“ |

**Punkte.** Gewählt: 6 dp mit weißem Rand. Nicht gewählt: 3,8 dp, 80 % deckend, ohne Rand. Nichts gewählt heißt alles, dann sind
alle groß. Kein Punkt ist antippbar, keiner trägt Text (E-378), Vorlesehilfen übergehen sie. Gezeigt wird, was
`tourCandidatesProvider` für die Stadt enthält. Die Kamera fasst 90 % der Punkte, damit eine einzelne weit entfernte
Geschichte nicht die Stadt verkleinert. Farben kommen aus `fact_category_look.dart`, je Thema die erste Kategorie.

**Start.** Von oben nach unten:

1. Nur bei gewählten Highlights, wenn es am eigenen Standort keine gibt: der bekannte Startpunkt der Stadt mit den meisten
   Highlights im Umkreis von 600 m, „Mitten in den Highlights, 3,0 km von dir“. In München ist das voraussichtlich der
   Marienplatz. Er steht nicht fest im Code, sonst bräche die zweite Stadt.
2. „Hier, wo ich bin“. Fehlt die Erlaubnis: „Standort freigeben“. Die App fragt nie von selbst.
3. Die nächsten bekannten Startpunkte mit mindestens drei freien Geschichten (`tourSpotsNearProvider`), zwei Stück, mit
   Zeile 1 nur einer. Bis 3 km in Gehminuten, darüber in Kilometern.
4. „Woanders“: Suche und „Auf der Karte wählen“.

**Suche:** bekannte Startpunkte und Adressen über `place-search`, 3 bis 120 Zeichen, höchstens sechs Treffer. Nie Geschichten,
das verriete Titel. **Nadel:** `MapSpotPicker`, die Karte bewegt sich unter der festen Nadel. Darunter „Viele Geschichten
ringsum“ (ab 6 im Umkreis von 800 m), „Einige“ (ab 3), „Wenige“ (1 oder 2), „Keine“.

**Zeit.** Zahl und Regler ändern sich sofort. Die Route wird höchstens alle 120 ms neu gerechnet und beim Loslassen immer.
Gespeichert (`propose`) wird erst mit „Weiter“. Unter dem Regler steht genau ein Satz, der erste, der zutrifft:

| Lage | Satz |
|---|---|
| unter drei Stopps, mehr Zeit hilft | „In 60 Minuten geht hier kein Rundgang. Ab 70 Minuten schon.“ Knopf gesperrt |
| unter drei Stopps, nichts hilft | „Hier gibt es noch zu wenige Geschichten. Wähl einen anderen Start.“ Knopf gesperrt |
| es wurde aufgefüllt | „11 Highlights und 5 andere Geschichten am Weg.“ |
| unter 85 % der Zeit | „Mehr als 82 Minuten gibt deine Auswahl hier nicht her.“ |

**Übersicht.** Jede Zeile führt zur Frage, „Fertig“ oder „Zurück“ wieder hierher. Die Regeln aus `nv1-rundgang.md` 4c bleiben:
„Losgehen“ nur bis 10 km vor dem Start und mit frischer Ortung, sonst steht der Grund da. **Auch die drei Hinweise (Route ist
ein Vorschlag, Meter sind geschätzt, App muss offen sein) bleiben** (der zweite wechselt seit P142, sobald der echte Weg da ist)**.** In der Skizze fehlen sie, das ist ein Versehen.

**Stopps.** Nur herausnehmen, bis drei übrig sind. „+ 1 Stopp“ entfällt, eine Wunschortsuche gibt es nicht. Zeilen zeigen Nummer,
Kategorie, Anreißer und „Highlight“, nie den Titel. Wer nach dem Streichen Lust, Start oder Zeit ändert, wird wie heute
gefragt, ob neu geplant werden soll (K12).

## 5. Highlights

**Vorausgewählt** ist beim allerersten Rundgang nur „Highlights“, und nur wenn mindestens drei noch nicht gesammelte im
Umkreis von 1,5 km um den eigenen Standort liegen. Sonst ist nichts gewählt. Ohne Ortung zählt die ganze Stadt. Danach gilt
die letzte Wahl von Highlights und Themen (Schlüssel je Konto, in `accountScopedKeys`, wird beim Abmelden gelöscht). Das Feld
fehlt nur, wenn die Stadt kein freies Highlight hat. Bei einem oder zweien füllt der Planer auf (E-833).

**Im Planer** (`TourWish.highlights`): Eine Geschichte passt, wenn sie Highlight ist oder ihr Thema gewählt wurde.

1. Der Planer rechnet zuerst nur mit dem, was passt.
2. Sind Highlights gewählt und füllt die Route unter 85 % der Zeit, füllt er mit anderen Geschichten auf. Die Highlights der
   ersten Runde bleiben dabei drin.
3. Ohne Highlights gilt 4a unverändert, samt der festen Erwartungen in der Tabelle dort.

**Wie viele eine Stadt hat (Janek, 24.12.2026): keine feste Zahl**, weder nach oben noch nach unten. Maßstab ist allein, ob
jemand, der die Stadt liebt, einem Gast sagen würde „das musst du gesehen haben“. Die volle Regel für neue Städte steht am
Kopf von `tool/highlights.js`, das Ergebnis je Stadt in `highlights-vorschlag.md`.

**Woher das Merkmal kommt.** In der Datenbank steht es nirgends, `quality_score` bewertet den Text. Die Zahl der
Wikipedia-Sprachen hilft beim Suchen, entscheidet aber nichts.

- **Jetzt, ohne Datenbank:** `tool/generate_curated_data.dart` erzeugt `highlights.g.dart` wie heute die Startpunkte. Eine Zeile hat
  Stadt, Ort, Koordinate, Wikidata-Kennung, Zahl der Sprachen und Ja oder Nein. In der App zählt nur Ja. Eine Geschichte ist
  Highlight, wenn sie höchstens 60 m neben so einem Ort liegt.
- **Später:** ein Feld an der Geschichte, D66. Dann entfällt der Abstand, der auch einmal den Nachbarn trifft.

## 6. Schnitzeljagd

**Ablauf:** Hilfe → Start → Zeit → Übersicht. Themen stehen nur in der Übersicht, Vorgabe „Alle“. Die Seite kommt aus dem Tab
„Spielen“ von unten (`sheetTransitionPage`), oben die Karte, unten das Blatt. Sie deckt die Tab-Leiste zu.

- **Hilfe:** Besucher, Entdecker, Urgestein (`PuzzleDifficulty`). Die Karte zeigt am Beispiel, was man sieht: Pfeil und Meter, nur
  Meter, nichts. Die Zuordnung folgt `hunt_navigation_aids.dart`.
- **Start:** wie Abschnitt 4 ohne Zeile 1, mit den Hotspots aus `huntStartOptions`. Dass es woanders dichter ist, steht als Satz da,
  nicht als Zeichen.
- **Zeit:** 30, 60, 90 oder **120 Minuten**. Neu ist `HuntDuration.oneTwenty(minutes: 120, stopCount: 11)`. 30 Minuten bleiben
  bei vier Stationen (E-521), die fünf der Skizze sind überholt.
- **Ausgelost wird einmal** je Öffnen. Die Jagd, deren Gebiet zu sehen war, ist die, die startet. Neu gelost wird nur, wenn sich
  Start, Zeit oder Themen ändern (sonst spränge das Gebiet bei jedem Neuzeichnen, siehe `huntRandomProvider`).
- **Weiter Weg zur ersten Station (E-526):** ein Satz unter der Zeit statt des Dialogs: „Bis zur ersten Station gehst du etwa
  25 Minuten, die kommen dazu.“

**Das Gebiet darf nichts verraten (E-780).** Die Skizze zieht eine Hülle um die Stationen. Bei drei oder vier Stationen sitzt dann
an jeder Ecke eine, und wer das merkt, braucht kein Rätsel. Deshalb: Jede Station wird vor dem Zeichnen um 60 bis 140 m in
eine geloste, je Jagd feste Richtung verschoben, der Start auch. Um diese Punkte liegt die Hülle mit 160 m Rand. So liegt jede
Station sicher im Gebiet, aber an keiner Ecke. Keine Station, keine Linie und keine Nummer erreicht die Karte.

## 7. Schnelle Rallye

**Ablauf:** Zusammen, Gegeneinander oder Selbst planen → Zeit → Name → Übersicht → Einladen.

Die Skizze zeigt weniger, als `quick_start_page.dart` heute kann. **Das bleibt alles:**

| Heute vorhanden | Wo es hinkommt |
|---|---|
| Startpunkt wählen | Zeile „Start“ in der Übersicht. Ohne brauchbare Ortung wird daraus eine eigene Frage vor der Zeit |
| „Andere Route“ | Textknopf in der Übersicht |
| Start wurde zu dichteren Geschichten gerückt (`isMoved`) | Satz in der Übersicht |
| zu wenige Stationen, abgelehnte Stationen, Funkloch | Satz im Blatt, Knopf gesperrt oder „Noch mal versuchen“ |
| Name vorschlagen, prüfen | Frage „Wie heißt du?“, Fehler unter dem Feld, höchstens 20 Zeichen |
| Gast (J140) | Der Knopf heißt „Anmelden“, danach steht alles noch da |
| schon in einer Runde | „Wer spielt mit?“ zeigt wie heute die Karte der eigenen Runde |

- **120 Minuten:** `RoundDuration.oneTwenty`, Ziel zehn Stationen (`_goalOf`), Grenze bleibt zwölf. Der Server lehnt 120 heute ab
  (`20261223130000_rally.sql`, noch Vorschlag), siehe D90. Bis dahin geht der Regler am echten Server nur bis 90.
- **Einladen:** Code, „Code kopieren“, „Link teilen“, QR-Code. J144 ist mit Ja beantwortet (Paket `qr`). Ein QR-Code braucht aber eine
  Adresse, die es gibt. **Bild und Link kommen deshalb erst mit R12**, sonst scannt jemand ins Leere. Bis dahin nur der Code.
- Karte: das Gebiet wie in Abschnitt 6.

## 8. Selbst planen

**Gebaut als R14.** Regeln, Rechte und Prüfungen stehen in `nv1-rallye.md` Stufe 2 (R13 bis R18), was man sieht in 6.13 dort.
Reihenfolge nach Janeks Antworten J240 bis J246: Anlass (Geburtstag, Firma oder Verein, Junggesellenabschied, Klasse oder Kinder,
einfach so) → Leute → Treffpunkt → Termin → Dauer → Übersicht. Die Frage nach der Lust entfällt, „Spielst du mit?“ kommt erst bei der
Verabredung (R16). Die Karte zeigt die Stationen, denn hier stellt man sie selbst zusammen. „Station dazunehmen“ zeigt Anreißer,
Kategorie und Entfernung (J260). „Eigene Station“ kommt mit R15. Gespeichertes liegt unter „Spielen“, „Rallye planen“.

**Zweite Skizze:** Im Zweig `claude/architektur-datenbank-aufbau-e7defa` liegt seit heute eine eigene Skizze zur geplanten Rallye (J240 bis
J246). Welcher Weg (J240) ist mit E11 und dieser Freigabe entschieden: A, Frage für Frage. Die übrigen Antworten (J241 bis J246) gelten
vor den Angaben hier.

## 9. Was sich an älteren Plänen ändert

| Stelle | Bisher | Jetzt |
|---|---|---|
| `nv1-rundgang.md` 4, 4c, RG5 | ein Blatt mit Zeit, Start, Themen | drei Fragen und Übersicht |
| Zeiten | 30 bis 240, Schnellwahl, Anfang 90 | 40 bis 240, kein Schnellwahlknopf, Anfang 60 |
| `TooFewStories.enoughFromMinutes` | probiert 60, 90, 120, 180, 240 | probiert in Zehnern bis 240, nur beim Loslassen. P7 und B4 anpassen |
| Stopps entfernen | bis einer übrig ist | bis drei übrig sind. P16 und K11 anpassen |
| „+ 1 Stopp“ | da | entfällt samt `AddTourStop`, P14, P15, K11 |
| Schnitzeljagd | Themen, Dauer, Hilfe auf einer Seite, dann Startpunkt | Fragen, Themen in der Übersicht |
| `tour.genre.people.label` | „Persönlichkeit“ | „Menschen“, überall. Englisch bleibt „People“ |

Ein gespeicherter Vorschlag mit 30 Minuten bleibt gültig. Der Regler steht dann auf 40, neu geplant wird erst, wenn man ihn anfasst.

## 10. Schalter

Der Rundgang steckt hinter `walking-tour`, die Rallye hinter `rally`: dort ersetzt das Neue das Alte direkt. **Die Schnitzeljagd
gehört zu Version 1 und wird gerade von den Testern geprüft (P121).** Ihr neues Einrichten bekommt den eigenen Schalter
`step-setup` und bleibt aus, bis Janek es am Handy gesehen hat. Danach verschwinden Schalter und alte Seite.

## 11. Handlung mal Lage

„Wie sonst“: Die Lage ändert nichts. Gehen, Sammeln und Beenden stehen in `nv1-rundgang-faelle.md` und `nv1-rallye-faelle.md`.

| Lage | Fragen beantworten | Karte beim Einrichten | Losgehen oder einladen |
|---|---|---|---|
| **Person:** Gast, neues Konto, Redaktion | wie sonst | wie sonst | Rallye: „Anmelden“, Antworten bleiben (G6) |
| blockiert jemanden | wie sonst | dessen Geschichten fehlen | Stopp fällt beim Losgehen heraus (L25) |
| Konto gelöscht, abgemeldet | Antworten und letzte Wahl weg (F9) | leer bis neu geladen | geht nicht |
| minderjährig | wie sonst | wie sonst | Rallye nach J140 und J141 |
| **Gerät:** App beendet | Antworten weg, gespeicherter Vorschlag da | wie sonst | wie sonst |
| Hintergrund | bleibt | bleibt stehen | Ortung älter als 60 s: Grund statt Knopf (K5) |
| Drehen | geht nicht, nur Hochformat | ebenso | ebenso |
| geteilter Bildschirm, 320 dp, unter 700 dp | dichter (Abschnitt 3) | mindestens 110 dp (F2) | Knopf bleibt sichtbar |
| Schrift 3,0 | eine Spalte, Blatt scrollt (F3) | darf kleiner werden | Knopf bleibt sichtbar |
| Vorlesehilfe | „Frage 2 von 3“, Regler sagt Minuten, Stopps und Kilometer (F4) | eine Beschreibung, keine Punkte | wie sonst |
| weniger Bewegung | ohne Übergang (F5) | springt, Route steht sofort | wie sonst |
| Dunkel | Farben aus den Marken | Punkte mit dunklem Rand, 3 zu 1 gegen die Karte | wie sonst |
| Uhr falsch, Speicher voll | letzte Wahl gilt nur bis zum Beenden | wie sonst | wie L18, L22 |
| alte Fassung liest 120 Minuten | verwirft die gespeicherte Jagd wie jede unbekannte Dauer | wie sonst | wie sonst |
| zweites Gerät | jedes für sich | wie sonst | wie sonst |
| **Netz:** keins, Fakten geladen | geht, Suche sagt es (B7) | Kacheln fehlen vielleicht, Punkte und Route sind da | Rundgang und Jagd gehen, Rallye sagt es |
| keins, Fakten fehlen | Satz mit „Nochmal“, nie „zu wenige Geschichten“ (F6) | ohne Punkte | gesperrt |
| langsam, Antwort verloren, Wartung | Fakten laden: Warteanzeige auf dem Knopf | Punkte erscheinen nach | Rallye: `RoundSending` wiederholt mit gleicher Kennung |
| **Ort:** verweigert | „Standort freigeben“, die anderen Zeilen gehen | Stadt ohne schwarzen Punkt | Grund statt Knopf |
| mittendrin entzogen, kommt später | gewählter Start bleibt. Kommt die Ortung erst jetzt, wird aus der Zeile „Hier, wo ich bin“, die Reihenfolge bleibt (E-525) | bleibt | Grund statt Knopf |
| ungenau über 100 m | „Hier“ ist gesperrt und sagt warum | Punkt fehlt | wie sonst |
| weit weg, andere Stadt | geplant wird rund um den Start | fährt zum Start | ab 10 km gesperrt (K4) |
| keine FACT-Stadt | die Stadt der Karte, sonst Städte-Blatt | Weltausschnitt der Städte | gesperrt |
| **Daten:** keine, eine, zwei in der Stadt | erste Frage: „Hier gibt es noch keine Rundgänge.“ | wenige Punkte | gesperrt |
| Thema ohne Geschichte in der Stadt | Feld fehlt (`playableTopics`) | wie sonst | wie sonst |
| alles gesammelt | „Hier kennst du schon alles.“ mit „Woanders“ | keine Punkte | gesperrt |
| sehr viele | wie sonst | eine Ebene mit Bildern, keine Widgets. 5.000 Punkte in der Handliste | Rechenzeit ebenso |
| archiviert, geändert | neu gerechnet, wenn die Fakten neu laden | Punkt weg | K6 |
| Übersetzung oder Anreißer fehlt | Kategorie statt Anreißer | wie sonst | wie sonst |
| **Zeit:** zweimal schnell getippt | eine Frage weiter, nicht zwei (F7) | wie sonst | ein Rundgang (K10), eine Runde |
| späte Antwort der Suche | verworfen (B6) | wie sonst | wie sonst |
| Mitternacht, Zeitzone | nur beim Termin: Ortszeit des Geräts, Vergangenes geht nicht | wie sonst | wie sonst |
| **Missbrauch** | keine Eingabe außer dem Namen geht hinaus, der wird geprüft | Gebiet verrät keine Station (H4) | keine Coins durch das Einrichten |
| **Leben:** Abbruch bei jeder Frage | Antworten bleiben (F8) | zurück in den Zustand davor | wie sonst |
| Tab oder Umschalter mitten im Planen | die Leiste ist weg, der Umschalter schließt (F10) | Kamera zurück zur Figur | wie sonst |
| Jagd oder Runde läuft | Umschalter fehlt wie heute, „Spielen“ zeigt den laufenden Stand | wie sonst | Fragen aus N5 |
| Mitteilung oder Link öffnet eine andere Seite | Antworten bleiben, Leiste und Kopf kommen zurück | wie sonst | wie sonst |
| Schalter aus, Reste liegen da | alte Seite (A1) | wie sonst | wie sonst |

## 12. Tests

**F: Blatt und Fragen.** Naht: `StepSheet` und die Abläufe als Widget, Ersatz für Ortung, Fakten und Karte.

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| F1 | jeder Ablauf | ganz durchgetippt, bei jeder Frage einmal zurück | Reihenfolge und Antworten stimmen |
| F2 | 375 × 640, 320 × 568, 390 × 700, 390 × 844 | jede Frage offen | freie Karte 110 oder 170 dp, Knopf im Bild, nichts läuft über |
| F3 | 320 dp, Schrift 3,0 | jede Frage | kein Überlauf, Knopf erreichbar, kein Wort gebrochen |
| F4 | Vorlesehilfe | Regler bewegt | eine Ansage mit Minuten, Stopps, Kilometern |
| F5 | weniger Bewegung | Frage gewechselt | keine laufende Animation |
| F6 | Fakten laden, scheitern, leer | erste Frage | Warten; „Nochmal“; Satz über keine Rundgänge |
| F7 | Listenfrage | zweimal in 100 ms getippt | eine Frage weiter |
| F8 | zwei Fragen beantwortet | ✕, wieder geöffnet | erste Frage, Antworten noch da |
| F9 | Antworten und letzte Wahl da | abgemeldet | beides weg |
| F10 | Planen offen | „Entdecken“, ✕, Ziehen 91 px und 89 px, Zurück-Geste | zu; zu; zu; offen; zu. Leiste, Stadt, Coins, Level und Kompass wieder da |
| **F11** | **erst einen Rundgang bis zur Zeit, geschlossen, dann eine Jagd bis zur Zeit** | **Regler bewegt** | **die Zahl folgt dem Regler.** So ging es in der Skizze schief (E-781) |

**G: Rundgang und Rallye**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| G1 | erste Frage | Thema an und ab | Punkte groß und klein, nirgends eine Anzahl, kein Titel |
| G2 | 100 Punkte, einer 40 km entfernt | erste Frage | Kamera zeigt die Stadt |
| G3 | Highlights gewählt, keins in 1,5 km | Startfrage | erste Zeile ist der Startpunkt mit den meisten. Auch in Göttingen richtig |
| G4 | Regler in einer Sekunde von 40 auf 240 gezogen | losgelassen | höchstens neun Rechnungen, letzte Route für 240, ein Schreiben erst bei „Weiter“ |
| G5 | jede Zeile der Satztabelle in Abschnitt 4 | Zeitfrage | genau dieser eine Satz |
| G6 | Rallye als Gast | „Anmelden“, zurück | alle Antworten da |
| G7 | Rallye, jede Zeile der Tabelle in Abschnitt 7 | Übersicht | die alte Funktion ist erreichbar |
| G8 | Übersicht | jede Zeile geöffnet, „Fertig“ und „Zurück“ | wieder Übersicht |
| G9 | Übersicht Rundgang | offen | die drei Hinweise stehen da |
| G10 | vier Stopps | zwei gestrichen | beim dritten Stopp ist das ✕ gesperrt |

**P: Planer mit Highlights.** Naht: `planTour`, Fakten aus 4a, jede zehnte Nummer ist Highlight.

| Nr. | Gegeben | Dann |
|---|---|---|
| P18 | ohne Highlights | dieselbe Tabelle wie 4a, unverändert |
| P19 | nur Highlights, sie füllen 85 % und mehr | kein anderer Stopp |
| P20 | nur Highlights, sie füllen weniger | aufgefüllt, alle Highlights der ersten Runde noch dabei, Zeit nicht überschritten |
| P21 | Highlights und Natur | beides passt, der Satz zählt beide als passend |
| P22 | kein Highlight in der Stadt; 1, 2, 3 oder 60 | Feld fehlt; Feld da |
| P23 | erster Rundgang mit 2 und 3 Highlights in 1,5 km; zweiter Rundgang | nicht vorgewählt; vorgewählt; letzte Wahl |
| P24 | Geschichte 60 m und 61 m neben einem Highlight | Highlight; keins |

**H: Schnitzeljagd**

| Nr. | Gegeben | Dann |
|---|---|---|
| H1 | 120 Minuten | höchstens 11 Stationen, nie über der Zeit |
| H2 | 120-Minuten-Jagd gespeichert | nach dem Neustart wieder da |
| H3 | Gebiet gesehen, Bildschirm zehnmal neu gezeichnet, gestartet | genau die Jagd zu diesem Gebiet |
| H4 | 500 geloste Jagden mit 3 bis 11 Stationen | jede Station im Gebiet, keine näher als 50 m an einer Ecke, keine Station in den Kartenaufträgen |
| H5 | erste Station über einem Drittel der Zeit entfernt | der Satz statt des Dialogs |
| H6 | Schalter `step-setup` aus | alte Seite, unverändert |

**Von Hand, echtes Handy:** Regler und Kartenschieben mit dem Finger; fährt die Karte flüssig von der Stadt zum Standort; 5.000 Punkte
und Planer bei 240 Minuten auf einem einfachen Android-Gerät (Ziel unter 100 ms je Rechnung, sonst nur beim Loslassen
rechnen); kleines Handy mit großer Schrift; TalkBack und VoiceOver einmal durch jeden Ablauf.

## 13. Pakete

Jedes mit `mattpocock-skills:tdd`, ein Pull Request je Paket.

| Paket | Liefert | Tests | Braucht |
|---|---|---|---|
| S1 | Planer mit Highlights, Zehnerschritte, drei Stopps als Untergrenze; Liste der Highlights mit Werkzeug, „Menschen“ | P18 bis P24 | nichts. Janeks Ja zur Liste nur für den Inhalt |
| S2 | `StepSheet`, Platzregeln, Ausblenden von Kopf und Leiste | F2 bis F5, F7, F10 | nichts |
| S3 | Rundgang: Fragen, Stadtpunkte, Route beim Ziehen, Übersicht | F1, F6, F8, F9, G1 bis G5, G8 bis G10 | S1, S2 |
| S4 | Schnitzeljagd: Fragen, 120 Minuten, Gebiet, Schalter `step-setup` | F1, F11, H1 bis H6 | S2 |
| S5 | Schnelle Rallye: Fragen, Übersicht, 120 Minuten | F1, F11, G6, G7 | S4 (Gebiet), D90 für 120 am Server |
| S6, **gebaut** als R14 | Selbst planen im selben Aussehen | T105 bis T108 | S5, J240 bis J246, J260 |
| S7 | QR-Code und Link | T63, T97, T98 | R12, Website |
| S8 | Highlight-Feld aus der Datenbank | Vertragstest der View | **Dairen, D66** |

S1 und S2 gehen nebeneinander. Nach S3 sieht Janek den Rundgang am Handy an, bevor S4 beginnt. Für S4 zuerst prüfen, ob eine zweite
Kartenfläche neben der Kartenseite auf einem einfachen Gerät ruckelt. Der Startpunkt-Picker macht das schon, aber nur kurz.

## 14. Funde beim Schreiben

| Nr. | Fund | Lösung |
|---|---|---|
| E-780 | Das Gebiet der Skizze verrät bei wenigen Stationen ihre Lage | Abschnitt 6, H4 |
| E-781 | In der Skizze blieb die Minutenzahl stehen, wenn vorher ein anderer Ablauf offen war: Beide Blätter teilten sich ein Feld | in der Skizze behoben. In der App hat jeder Ablauf seinen eigenen Zustand, F11 hält es fest |
| E-782 | Die Skizze lässt die drei Sicherheitshinweise des Rundgangs weg | bleiben, G9 |
| E-783 | Die Skizze lässt Startwahl, „Andere Route“ und Anmelden in der Rallye weg | bleiben, Abschnitt 7, G7 |
| E-784 | Ein QR-Code ohne Seite `/join/CODE` führt ins Leere | wartet auf R12 |

## 15. Gegrillt

**Janek: Warum darf ich nicht weiter?** Der gesperrte Knopf hat immer einen Satz über sich, der sagt, was hilft. `PrimaryButton` sieht
gesperrt noch aus wie bereit (E-480). Das muss S2 beheben, sonst wirkt der Knopf kaputt.
**Schummler:** Das Gebiet war das Einzige, was etwas verriet (E-780). **Eltern:** Der Verkehrshinweis bleibt. „Kindergeburtstag“ ändert
nur Vorschläge, nie Regeln oder Rechte. **Datenschutz:** Neu gespeichert wird nur die letzte Wahl der Themen, kein Ort. Suchtext geht wie
bisher nur an `place-search`. **Dairen:** ein Feld und eine Zahl (D66, D90), sonst nichts. **Store:** keine neue Berechtigung.
**Zweite Runde:** Was sieht jemand in Göttingen? G3 und Regel 1 beim Start. **Dritte Runde:** nichts Neues.

## 16. Offene Fragen

**J260 Was zeigt die Liste „Station dazunehmen“?** Geschichten haben in der App keinen Ortsnamen, nur Titel und Anreißer. Der Titel
verrät manchmal die Lösung. a) Anreißer, Kategorie und Entfernung, den Titel nur bei „Ich leite nur“; b) immer den Titel.
**Empfehlung: a.** So gebaut. Den Titel zeigt der Planer nie: Ob jemand nur leitet, fragt erst die Verabredung (J320).

**D66 (Dairen, steht schon in `dairen-todo.md`) Ein Feld für Highlights?** a) `app.facts.is_highlight boolean not null default false`, lesbar in `public.facts`,
gesetzt über die Redaktionsverträge (P93); b) eigene Tabelle für bekannte Orte mit Verweis; c) Liste dauerhaft in der App. **Empfehlung:
a.** Bis dahin gilt die mitgelieferte Liste.

**D90 (Dairen) 120 Minuten in der Rallye erlauben?** In `20261223130000_rally.sql` steht es zweimal: `limit_minutes in (30,60,90)` an der Tabelle und `p_minutes not in (30,60,90)` in `private.rally_open_quick`. Die Datei ist noch
ein Vorschlag, also `120` dort ergänzen, bevor sie abgenommen wird. **Empfehlung: ja.**
