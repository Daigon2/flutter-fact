# Nach v1: Fotos im Creator, Bildrätsel, Damals/Heute

Stand 23.12.2026, vor dem Bauen, am selben Tag nachgeschärft (4d bis 4f, Fälle und Tests in `nv1-fotos-faelle.md`).
Befunde E-405 bis E-414, Fragen J148 bis J152 (Janek), D46 und D47 (Dairen).
Zeilenangaben meinen `02_Frontend/app/` im Monorepo.

**Begriffe.** Das Wort „Hotspot“ heißt in der Quelle schon Startpunkt der Schnitzeljagd, in der Pipeline aber „Stelle in
einem Bild“. Deshalb diese Namen:

| Begriff | Bedeutung |
|---|---|
| Nutzerfoto | Bild, das jemand im Creator zu seiner eigenen Geschichte gibt |
| Eingang | die hochgeladene Datei im privaten Speicher, sieht nur die Redaktion |
| Veröffentlichte Fassung | vom Server neu geschriebene Datei ohne Metadaten, öffentlich |
| Bildrätsel | Rätsel, das ein Bild zeigt und eine Antwort verlangt |
| Bildstelle | Bildrätsel, bei dem man die richtige Stelle antippt (Pipeline: `hotspot`) |
| Fotoaufgabe | Aufgabe, selbst ein Foto zu machen. Es bleibt auf dem Gerät, keine Coins. Vorerst nicht gebaut (4e) |
| Damals-Bild | historische Aufnahme genau dieses Ortes, Rolle `historical` |
| Bildnachweis | Urheber, Lizenz mit Link, Quelle, Hinweis auf Änderungen |

## 1. Was es heute tut

**Foto im Creator.** Nur mit Konto (`app.jsx:864`) und ab fünf gesammelten Geschichten.

1. Schritt 1 „Foto & Ort“ zeigt eine Karte „Foto aufnehmen“, optional (`screen-creator.jsx:332-374`). Wegen
   `capture="environment"` geht am Handy direkt die Kamera auf, die Mediathek ist nicht vorgesehen.
2. Der Browser verkleinert auf höchstens 1024 px und legt das Bild als Text in den Entwurf (`:53-65`, `:134-170`). Es
   erscheint in Schritt 2 und in der Vorschau wieder, mit dem Satz „Nur für dich sichtbar, bis Fotos freigeschaltet
   sind.“ Englisch ist vorhanden.
3. „Einreichen“ legt die Geschichte lokal ab, zeigt sie als „In Prüfung“ und meldet „Danke! Deine Geschichte wird
   geprüft.“ Das Foto geht nicht mit (`api.jsx:192-215`).

**Bildrätsel und Foto-Beweis.** `foto-beweis` und `perspektiven` zeigen Aufgabe, Knopf „Foto aufnehmen“ und „Einreichen“
(`puzzle-sheet.jsx:350-357`, `:477-530`). Ein Rätsel darf außerdem ein altes Bild über der Frage zeigen (`puzzle_photo`,
`:260-268`). Eine Bildstelle gibt es nicht.

**Damals/Heute.** Vollbild mit Rückkamera, das alte Foto liegt mit 55 % Deckkraft darüber, ein Regler blendet zwischen
„Heute“ und „Damals“ (`damals-heute.jsx`). Ohne Kamera steht das Foto allein da. Der Weg hinein ist ein Knopf auf der
Fakt-Seite (`screen-fact.jsx:702-719`), zurück geht es über ✕.

**In der App** gibt es davon nichts: kein Foto im Creator (22.12.), Bildrätsel lehnt das Einspielwerkzeug ab (P122),
Damals/Heute liegt hinter v1 (J50).

## 2. Was probiert und was nur gelesen ist

**Probiert** an einer Kopie des Prototyps in einem eigenen Browser ohne Fenster, 412 × 915, jeder Zugriff auf den Server
gesperrt: Creator mit großem Foto (4000 × 3000, 4,6 MB, mit GPS) und unlesbarer Datei, Einreichen bis zur Dankmeldung,
Foto-Beweis ohne Standort mit falscher Datei, Foto-Beweis aus 5,5 km Entfernung, altes Bild über der Frage, Damals/Heute
mit Testkamera, abgelehnter Kamera, hängender Kamera und fehlender Bilddatei, teils auf Englisch.

Foto-Beweis und Damals/Heute liefen mit eigenen Testdaten direkt im Bauteil, nicht über die Karte. **Gerechnet** sind
Anzahl, Felder und Flächen der Bildstellen aus den fertigen Pipeline-Dateien. **Nur gelesen** ist alles zu Datenbank,
Paketen, Preisen, Store-Regeln und vollem Browserspeicher. Auf echten Handys ist nichts geprüft, und Aussagen zum Recht
ersetzen keine Beratung.

## 3. Fehler und Lücken

**E-405 Der Foto-Beweis prüft nichts.** Jede Datei zählt als richtig (`:492 onSolve(true)`), und ein unbekannter
Standort zählt als „in Reichweite“ (`:484`). Probiert: ohne GPS eine unlesbare Datei gewählt, Ergebnis „Gelöst! +50
Coins“. In den lokalen Daten stehen 78 solche Rätsel. Weitere 75 heißen `perspektive` statt `perspektiven` und landen
deshalb im Textfeld (`:366-367`). *Lösung:* Ein Foto ist kein Beweis. Daraus wird die Fotoaufgabe ohne Coins, wie es die
Pipeline auch schon vorsieht.

**E-406 Das Foto geht verloren, und niemand erfährt es.** Probiert: Die Geschichte lag lokal mit Foto, der Server war
nicht erreichbar, die App dankte trotzdem und löschte den Entwurf. Auch mit Server fehlt das Foto in den gesendeten
Feldern. Nach dem nächsten Laden ersetzt die Serverfassung die lokale (`app.jsx:920-954`), dann ist es weg. In D23 steht
noch, die PWA schicke es mit: das ist überholt. *Lösung:* erst Foto, dann Geschichte senden, und jeden Fehlschlag
sichtbar machen.

**E-407 Ungeeignete Bilder verschwinden still.** Probiert: Nach der Wahl einer unlesbaren Datei blieb das alte Foto
stehen, ohne ein Wort. Im Code setzen auch zu große Bilder das Foto auf leer (`:159`, `:164`). Bei vollem Speicher
sichert der Entwurf ohne Foto weiter (`:60`). *Lösung:* für jeden Fall ein Satz mit Ausweg, etwa „Dieses Bild können wir
nicht lesen. Nimm ein anderes.“

**E-408 Damals/Heute ist unerreichbar.** Der Knopf verlangt `historical === true` (`screen-fact.jsx:371`). Weder
Prototyp noch Bildskript setzen dieses Feld. Das Bildskript wählt ausdrücklich „thematische“ Bilder, die nicht den Ort
zeigen müssen. *Lösung:* eine eigene Rolle `historical`, die nur die Redaktion vergibt.

**E-409 Die Ansicht selbst hat Sackgassen.** Fehlt die Bilddatei, sieht man nur die Kamera und soll trotzdem „die
Vergangenheit drüberschieben“. Wartet die Kamera auf Erlaubnis, steht das Foto blass auf Schwarz. Nach einer Ablehnung
gibt es keinen zweiten Versuch. Ein Querbild füllt nur ein Viertel der Höhe, Zoomen ist nicht vorgesehen. Der
Abstand für die Kerbe sitzt an der falschen Kante (`:64`). *Lösung:* Abschnitt 4c.

**E-410 Bildnachweise sind unvollständig.** Damals/Heute zeigt weder Quelle noch Lizenz, obwohl es die Quelle bekommt.
Vor CC-Bildern steht „©“. Das alte Bild im Rätsel hat gar keinen Nachweis. *Lösung:* überall der Nachweis der
Stadtbilder (P95).

**E-411 Das Auswahlpaket behält den Standort.** `image_picker` kopiert beim Verkleinern auf Android die GPS-Angaben in
die neue Datei (Quelltext des Pakets, `ExifDataCopier`). Der Prototyp war hier besser: Nach dem Neuzeichnen war kein
EXIF mehr in der Datei (probiert). *Lösung:* Die App schreibt das Bild selbst neu, und der Server prüft es noch einmal.

**E-412 Das Pipelineformat für Bilder ist nicht eindeutig.** 17 Rätsel ohne Standardvariante brauchen ein Bild: 13
Bildstellen, 3 Auswahlfragen, 1 Wort. Es fehlt mehrfach der Ausschnitt, obwohl „Ausschnitt: ja“ dasteht. Damit ist
offen, ob die Fläche zum Original oder zum Ausschnitt gehört. Einmal fehlt die Toleranz. Das Jahr ist Text („um 1890“),
die Datenbank will eine Zahl. Alternativtext, Bildmaße, Standpunkt und Blickrichtung gibt es nicht. *Lösung:*
Pflichtfelder in Abschnitt 5, und das Einspielwerkzeug lehnt mit Grund ab.

**E-413 Raten lohnt sich, und der Nachweis verrät die Lösung.** Über 14 Bildstellen gerechnet: Die Fläche samt Toleranz
bedeckt im Mittel 17,7 % des Bildes (3 bis 40 %), zwei blinde Tipps treffen zu 31 %. Die Bildmitte trifft bei 4 von 14.
Außerdem nennt der Dateiname auf Commons oft den Ort. *Lösung:* höchstens 15 % Trefferfläche, neutraler Dateiname auf
unserem Server, Nachweis in zwei Stufen (4b).

**E-414 Kein Bild kann heute fertig werden.** `private.guard_media()` weist jedes fertige Bild mit `0A000 trusted
storage finalization not activated` ab. Bilder hängen außerdem nur an Entwürfen, ein veröffentlichter Fakt kann keins
nachbekommen. Bis zur Lösung durch Dairen (D46, D47) bleibt alles hinter dem Schalter.

Dazu kommt ein **Widerspruch zwischen Entscheidungen**: E-20 (03.09.) sagt Damals/Heute ohne Kamera, die Grilling-Runde
der Pipeline (19.10.) beschreibt eine Kamera mit halbdurchsichtigem Foto und grünem Rahmen. Beides kann nicht zugleich
gelten. Entschieden ist: ohne Kamera (J148).

## 4. Wie wir es besser bauen

### 4a. Nutzerfoto

Das Foto wird eine freiwillige Karte im Schritt „Was ist hier passiert?“, die Schritte bleiben (Entscheidung vom
22.12.). Hat der Ort schon ein Bild der Redaktion, geht dieses vor (E-17). Neue Sätze kommen auf Deutsch und Englisch.

1. „Foto dazu?“ mit zwei Knöpfen: **Kamera** und **Aus deinen Fotos**. Erlaubnis wird erst beim Tipp gefragt, für die
   Mediathek gar nicht (Systemauswahl).
2. **Zuschneiden** in der App: 4:3 vorgegeben, ziehen und zoomen, drehen in Vierteln. Dieselben Handlungen gibt es als
   Knöpfe für alle, die nicht ziehen können.
3. **Einmal bestätigen**, nicht vorangekreuzt: „Ich habe das Foto selbst gemacht und ihr dürft es in FACT zeigen.“
   Darunter: „Sind Menschen oder Kennzeichen zu erkennen? Nimm lieber ein anderes.“
4. In der Vorschau steht das Foto so, wie es später aussieht. „Ohne Foto weiter“ ist immer da.
5. Beim Abschicken: Foto hochladen, dann die Geschichte einreichen. In „Meine Geschichten“ steht der Stand getrennt:
   „Foto wird geprüft“, „Foto veröffentlicht“, „Ohne Foto veröffentlicht“ mit Grund.

| Regel | Wert | Grund |
|---|---|---|
| Fotos je Geschichte | 1 | mehr Prüfaufwand ohne erkennbaren Gewinn |
| längste Seite | 1600 px, JPEG, Qualität 82 | scharf auf dem Handy, meist 200 bis 500 KB (geschätzt) |
| Obergrenze | 2 MB, der Server lehnt mehr ab | fängt Ausreißer |
| kleinste Seite | 600 px nach dem Zuschnitt | darunter wirkt es unscharf |
| Uploads je Konto | 10 in 24 Stunden | wie bei Meldungen (P84) |
| Eingang löschen | 30 Tage nach Entscheidung, unfertige nach 24 Stunden | Datensparsamkeit |

**Wenn etwas schiefgeht.** Kamera abgelehnt: Satz und zwei Wege, „Aus deinen Fotos“ und „Einstellungen“. Kein Netz: Das
Foto liegt im privaten App-Ordner am Entwurf, der Knopf heißt „Später abschicken“. Abbruch beim Hochladen: Wiederholen
mit derselben Kennung, es entsteht kein zweites Bild. Android beendet die App während der Kamera: Beim Start holt sie
das Bild zurück (`retrieveLostData`). Abmelden: Foto und Entwurf werden zusammen gelöscht.

**Prüfung.** Die Redaktion sieht Foto und Text zusammen und entscheidet getrennt: beides, nur Text oder nichts. Gründe
für das Foto: Person erkennbar, Kennzeichen, nicht der Ort, fremdes Bild, unscharf, unpassend. Bis dahin ist es nirgends
öffentlich. Danach hat es „Melden“ wie die Geschichte, mit zwei neuen Gründen: „Ich bin auf dem Bild“ und „Das ist mein
Foto“. Eine solche Meldung blendet das Foto sofort aus, die Geschichte bleibt stehen.

### 4b. Bildrätsel und Bildstelle

Bild oben, Frage darunter. Man zoomt mit zwei Fingern, tippt, und ein Ring zeigt die gewählte Stelle. Erst „Hier ist es“
schickt die Antwort. Ein Verrutscher kostet also nichts. Zwei Versuche, danach die gewohnte Sperre von 24 Stunden. Coins
und Hinweise wie bei jedem Rätsel. Die App erfährt nur richtig oder falsch, nie „knapp daneben“. Nach dem Lösen zeigt
sie die gesuchte Fläche.

**Ohne Sehen oder Zielen:** Unter dem Bild steht für alle „Lieber aus einer Liste wählen“. Mindestens fünf beschriebene
Stellen, ein Versuch. Blind geraten sind das höchstens 20 %, weniger als die 31 % beim Tippen. Die erste Antwort legt
den Weg fest, sonst addieren sich die Chancen. Der Alternativtext beschreibt das Bild, ohne die Lösung zu nennen.

**Bildnachweis in zwei Stufen:** Vor dem Lösen stehen Urheber und Lizenz am Bild. Ein Tipp öffnet den vollen Nachweis
mit Quelle, davor der Satz „Die Quelle kann die Lösung verraten.“ Danach steht alles da.

### 4c. Damals/Heute

Stufe 1 kommt ohne Kamera aus: Knopf „Damals & Heute“ auf der Fakt-Seite, nur wenn ein Damals-Bild da ist. Das Bild
füllt die Breite, man zoomt frei und dreht es mit einem Knopf ins Querformat. Jahr, Bildtext in der Sprache der App und voller
Nachweis stehen darunter. Gibt es ein passendes Bild von heute, liegt es dahinter und ein senkrechter **Vorhang** deckt
es auf. In den Persona-Tests der Pipeline gewann der Vorhang 4:2 gegen das Überblenden. Für Screenreader ist er ein
Regler mit Prozentwert.

Hat das Bild Standpunkt und Blickrichtung, zeigt ein Pfeil dorthin: „Noch 40 m, dann nach Nordosten schauen.“ Steht man
dort und schaut richtig, wird der Rahmen grün. Die Zahlen stehen in 4d. Eine Kamera kommt nicht (J148).

**Bleibt wie im Prototyp:** Foto freiwillig, Damals/Heute nur bei echten historischen Bildern, Name des Knopfes. **Fällt
weg:** Foto als Beweis mit Coins, Foto als Text im Entwurf, Regler für Deckkraft, Emoji in der Kopfzeile.

### 4d. Damals/Heute, genau (F1, F2, F3)

**Nachweis (F1).** Gezeigt wird, was da ist, nie etwas Erfundenes: Fehlt der Urheber, steht „Urheber unbekannt“ und nicht
„Wikimedia“ wie heute auf der Fakt-Seite. Eine Lizenz, die wir nicht kennen, erscheint als Text ohne Link. „©“ steht nur,
wenn gar keine freie Lizenz angegeben ist. Der Ersatztext „Historisches Foto“ (`fact.historicalPhoto`) steht heute unter
jedem Bild ohne Unterschrift, auch unter einem Foto von gestern. Er bleibt nur bei der Rolle `historical`.

**Woher das Bild kommt (F2).** Port `ThenAndNowRepository.of(FactId)` in `facts/domain`, Antwort `ThenAndNow?`. Ohne Server
liefert er nichts, im Test ein Ersatz. Gefragt wird beim Öffnen der Fakt-Seite. Scheitert die Frage, fehlt der Knopf ohne
Meldung, denn ob es ein Bild gäbe, weiß die App dann nicht. Je Fakt gibt es höchstens ein Damals-Bild.

| Regel | Wert |
|---|---|
| Knopf sichtbar | Schalter an, Fakt gesammelt, Damals-Bild da. Der Text darunter heißt „So sah es hier früher aus“, denn `dh.hint` („Halt dein Handy hoch“) stimmt ohne Kamera nicht |
| Adresse direkt geöffnet | nicht gesammelt oder ohne Bild: Fakt-Seite. Schalter aus: Karte |
| Querformat | Knopf „Drehen“ dreht nur das Bild um 90°. Die App ist auf Hochformat festgelegt (`AndroidManifest.xml:20`, `Info.plist:80`), das bleibt so |
| Zoom | 1- bis 4-fach, zwei Finger, Doppeltipp auf 2, dazu Knöpfe Plus und Minus |
| Vorhang | nur mit einem Heute-Bild, das die Redaktion diesem Damals-Bild zugeordnet hat. Das Titelbild zählt nicht, es ist oft nur thematisch. Beide liegen im selben Rahmen und zoomen gemeinsam; das Heute-Bild wird auf den Rahmen beschnitten |
| Griff | beginnt bei 50 %, 48 dp breit. Nur der Griff schiebt den Vorhang, daneben verschiebt man das Bild. Im Screenreader Schritte von 10 %, „Damals 60 Prozent“ |
| Laden | erst die 800er, dann die 1600er Fassung. Scheitert beides: „Das Bild lädt gerade nicht“ mit „Nochmal“, Bildtext und Nachweis bleiben lesbar. Scheitert nur das Heute-Bild, gibt es keinen Vorhang |
| Kleiner Schirm, große Schrift | das Bild behält 40 % der Höhe, der Text darunter scrollt |

**Pfeil zum Standpunkt (F3).** `viewingGuide(previous, fix, heading, standpoint, now)` ist rein und kennt diese Antworten:

| Antwort | gilt, wenn | Anzeige |
|---|---|---|
| `none` | kein Standpunkt oder keine Blickrichtung hinterlegt | nichts |
| `unknown` | keine Ortung, älter als 60 Sekunden, ungenauer als 30 m, Zugriff verweigert | „Aufgenommen mit Blick nach Nordosten“, ohne Pfeil. Hier wird nie nach einer Erlaubnis gefragt |
| `far` | über 1000 m | dasselbe, dazu die Entfernung |
| `walk` | bis 1000 m, noch nicht am Standpunkt | Pfeil und „Noch 40 m, dann nach Nordosten schauen“ |
| `hold` | am Standpunkt, schneller als 0,7 m/s | „Bleib kurz stehen“ |
| `turn` | am Standpunkt, Richtung passt nicht | „Dreh dich nach rechts“ und Pfeil. Ohne Kompass: „Schau nach Nordosten“ |
| `aligned` | am Standpunkt, Richtung passt | grüner Rahmen, Haken und „Ungefähr hier stand die Kamera“, einmal angesagt |

- **Am Standpunkt** heißt bis 15 m, verlassen erst ab 25 m. **Richtung passt** bis 15°, verlassen erst ab 20°. Ohne
  diesen Abstand flackert der Rahmen. Die 10° aus der Pipeline-Runde sind zu eng: Der Kompass misst gegen magnetisch Nord,
  in unseren Städten sind das schon 3 bis 5° (geschätzt), und das Paket korrigiert es auf Android auch mit `trueNorth` nicht.
- **1 km/h als Grenze fürs Stehen geht nicht.** So viel rauscht die Ortung im Stehen. Und wer zum Standpunkt läuft, darf
  nicht „Bleib stehen“ lesen. Darum 0,7 m/s und nur am Standpunkt. Unbekanntes Tempo gilt als Stehen.
- **Der Kompass kippt, wenn man das Handy hochhält.** `deviceHeadingOf` nahm die Richtung der Oberkante. Über die
  Senkrechte gekippt springt sie um 180°, genau in der Haltung, in der man vergleicht. Gebaut ist die **Querachse** des
  Handys: `atan2(−d, a)` aus der Drehmatrix (Zeilen a b c, d e f, g h i). Beim Kippen bleibt sie liegen, flach ergibt sie
  denselben Wert wie bisher. Zuerst stand hier `atan2(b − c, e − f)`, Oberkante plus Rückseite. Das verdreht die Karte,
  sobald eine Seite des Handys höher liegt. Nachgerechnet mit Blick nach Osten, soll 90°:

  | Haltung | Oberkante (alt) | Oberkante plus Rückseite | Querachse (gebaut) |
  |---|---|---|---|
  | flach, eine Seite 20° höher | 90,0° | 71,1° | 90,0° |
  | hochgehalten (80°), 10° wie ein Lenkrad gedreht | 44,6° | 81,5° | 88,2° |
  | hochgehalten (80°), 20° wie ein Lenkrad gedreht | 25,5° | 73,4° | 86,4° |

  Liegt weniger als 0,2 der Querachse waagerecht (Handy auf der langen Seite), gibt es keine Richtung. Die Karte behält
  dann ihre letzte.
- Der Kompass läuft nur, solange die Ansicht offen und vorn ist und ein Standpunkt da ist.
- Himmelsrichtungen gibt es acht, Grenze jeweils bei 22,5°. `view_bearing` zählt gegen geografisch Nord.
- **Kein Standpunkt auf der Fahrbahn:** Alte Aufnahmeorte liegen heute oft auf der Straße. Die Redaktion hinterlegt nur einen
  Standpunkt, der als sicher erreichbar geprüft ist (Pipeline-Felder `VERKEHR` und `STANDPUNKT_TYP`), sonst lehnt F12 ab.

### 4e. Bildrätsel, genau (F4, F5, F10)

- **Alte App-Versionen bekommen keine Bildrätsel.** Die App macht aus jeder unbekannten Art ein Textfeld (`Puzzle.form`).
  Unter „Tippe auf die Stelle“ stünde dann ein leeres Textfeld. `get_fact_puzzles` und `puzzle_fit` lassen Rätsel mit Bild
  deshalb weg, geliefert werden sie von einer eigenen Funktion `get_fact_picture_puzzles(p_fact_id, p_language)`. Damit
  sind sie auch vorerst nicht in der Schnitzeljagd, deren Planer `puzzle_fit` liest.
- **Zwei Versuche beim Tippen, einer bei der Liste, und der Server zählt.** Heute gäbe `submit_puzzle_answer` für `region`
  immer zwei. Gesperrt nur in der App, holte sich eine veränderte App zwei Tipps und dann die Liste. `app.puzzle_attempts`
  merkt sich den Weg (`point` oder `list`). Der erste Versuch in 24 Stunden legt ihn fest, der andere Weg ergibt 55000
  ohne Versuch. Dieselbe Regel braucht die Hilfsfunktion hinter `get_my_puzzle_progress`, denn sie rechnet `allowed` selbst.
- **Eine Fläche je Fassung, nicht je Sprache.** `puzzle_solutions` hat eine Zeile je Sprache. Zwei Sprachen könnten
  verschiedene Flächen haben. Deshalb eigene Tabelle `private.puzzle_regions` mit der Fassung als Schlüssel. Die Kennungen
  der Liste sind in allen Sprachen dieselben. Ein neuer Zuschnitt des Bildes ist eine neue Fassung.
- **Der Server nennt die Antwortart (E-465).** Ohne das Feld sieht eine Bildstelle für die App aus wie eine Auswahl mit
  Bild. Der genaue Vertrag steht unter „Stand von F4 und F5“.
- **Wer das Bild nicht sieht, erfährt es vorher.** Ein Alternativtext darf die Lösung nicht nennen, also ist manches
  Bildrätsel ohne Sehen nicht lösbar. Die Redaktion setzt `solvable_without_picture`. Fehlt es oder ist es falsch, sagt der
  Bildschirmleser: „Dieses Rätsel lässt sich nur lösen, wenn man das Bild sieht.“

| Regel | Wert |
|---|---|
| Koordinaten | ganze Promille, 0 bis 1000 je Seite. Außerhalb oder anderes Format: 22023, kein Versuch |
| Treffer | in der Fläche oder höchstens um den Rand daneben, genau auf dem Rand zählt. Der Rand gilt in Promille der **längeren** Seite |
| Fläche samt Rand | 1 % (sonst mit dem Finger kaum zu treffen, Setzung) bis 15 %. Blind geraten mit zwei Tipps höchstens 28 %, mit der Liste höchstens 20 % |
| Tippen | weniger als 18 dp bewegt, sonst ist es Schieben. Neben dem Bild passiert nichts. Neu tippen versetzt den Ring. Er bleibt beim Zoomen gleich groß |
| „Hier ist es“ | erst aktiv, wenn das Bild geladen und eine Stelle gewählt ist |
| Nach dem Lösen | die Antwort bringt Fläche und Erklärung mit, aber nur, wenn sie richtig ist. Beim nächsten Öffnen steht wie heute „schon gelöst“ |
| Quelle vor dem Lösen | versteckt die App nur, wenn `credit_reveals_answer` gesetzt ist. Wer die Schnittstelle liest, sieht sie. Das nehmen wir für höchstens 10 Coins hin |
| Rätselbild lesen | heute darf niemand: Die Leseregel kennt nur Bilder aus `fact_media`. F10 ergänzt Bilder veröffentlichter Rätsel |

**Die Fotoaufgabe hat kein Paket und wird vorerst nicht gebaut.** Ihre Auswertung `manual` lehnt der Server beim
Veröffentlichen ab (`0A000`), und „Ich hab's“ hätte weder Beleg noch Zweck. Das Einspielwerkzeug weist sie mit Grund ab.

### 4f. Nutzerfoto, genau (F6 bis F9, F11)

- **HEIC.** iPhones und viele Android-Geräte speichern HEIC, und `image` kann das nicht lesen (Formate im Paket
  nachgesehen). `PhotoPreparer` liest das Bild deshalb mit der Flutter-Engine und gleich verkleinert, das hält auch 48
  Megapixel im Speicher. `image` schreibt nur das JPEG.
- **Kein `CAMERA` ins Android-Manifest.** Steht es dort, verlangt das Paket eine Erlaubnis (Quelltext
  `ImagePickerUtils`), ohne den Eintrag öffnet es einfach die Kamera-App. Abgelehnte Kamera gibt es damit nur auf iOS.
- **Ablageort.** Die Datei liegt nicht im Zwischenspeicher, den räumt das System. Das braucht `path_provider` als direktes
  Paket (heute nur mittelbar dabei, gehört zu J149). Android sichert App-Ordner standardmäßig in das Google-Konto, im
  Manifest steht nichts dagegen: Der Fotoordner wird von der Sicherung ausgenommen.
- **Verwaiste Dateien.** Beim Start löscht die App jede Datei, auf die kein Entwurf und kein offener Versand zeigt.
- **Größe.** Ist das JPEG über 2 MB: Qualität 75, dann 65, dann 1280 px. Der Zuschnitt lässt sich nicht so weit zoomen,
  dass die kurze Seite unter 600 px fällt. Ist das Bild selbst zu klein, sagt es der Satz sofort.
- **Neues Bild, neue Bestätigung.** Der Haken gilt für genau ein Bild. Gespeichert wird die Fassung des Wortlauts.
- **Nie still ohne Foto (E-406).** Geht das Foto endgültig nicht, fragt die App: „Ohne Foto abschicken“ oder „Anderes
  Foto“. Das gilt auch, wenn der Schalter inzwischen aus ist und noch ein Entwurf mit Foto daliegt.

**Reihenfolge beim Abschicken:** Entwurf speichern (`save_submission` gibt die Nummer), reservieren, hochladen, bestätigen,
einreichen. Jeder Schritt hat eine feste Kennung am Versuch, nach einem Abbruch geht es beim ersten offenen Schritt weiter.
Ist die Reservierung abgelaufen (24 Stunden), beginnt nur das Foto neu.

| Zustand | bedeutet | weiter |
|---|---|---|
| `reserved` | Platz vergeben, Datei fehlt noch | `uploaded`, nach 24 Stunden gelöscht |
| `uploaded` | Datei geprüft, wartet auf die Redaktion | `approved`, `rejected`, `removed` |
| `approved` | freigegeben, der Prüfer schreibt die veröffentlichte Fassung | `published`. Scheitert er, versucht er es stündlich wieder, nach drei Fehlern steht es in der Redaktionsliste |
| `published` | öffentlich, sobald auch die Geschichte es ist | `hidden`, `removed` |
| `hidden` | durch eine Meldung ausgeblendet | `published`, `removed` |
| `rejected`, `removed` | Ende | Dateien weg, 30 Tage nach der Ablehnung oder sofort beim Entfernen |

- **Freigabe ohne Geschichte.** Wird das Foto vor dem Text freigegeben, bleibt es unsichtbar, bis der Text erscheint.
  Wird der Text abgelehnt, geht auch das Foto nicht hinaus.
- **Überarbeitete Geschichte.** Sie hat eine neue Nummer, und das Foto hinge an der alten. `carry_submission_photo(p_from,
  p_to, p_operation)` hängt es um, wenn beide derselben Person gehören und das Foto selbst nicht abgelehnt war.
- **Fertige Bilder lassen sich heute nicht zurücknehmen.** `guard_media` verbietet jede Änderung und jedes Löschen eines
  eingefrorenen Bildes, `guard_fact_child` jede an Bildern veröffentlichter Fakten. Ausblenden, Zurückziehen und die
  Kontolöschung scheiterten also. D46 und D47 müssen beide Wege öffnen: `ready` nach `blocked`, und das Lösen der
  Zuordnung bei Nutzerfotos.
- **Pfad nach Nummer statt nach Prüfsumme.** Schicken zwei Personen dasselbe Bild, teilten sie sich sonst eine Datei:
  Die zweite scheitert an `unique(storage_bucket, storage_path)`, und löscht die erste ihr Konto, ist das Bild der zweiten
  weg. Neu: `<media_id>_<breite>.jpg`.
- **Melden braucht ein eigenes Ziel `photo`.** Eine Person kann je Fakt nur eine offene Meldung haben. Wer erst die
  Geschichte meldet, dessen „Ich bin auf dem Bild“ verschwände als Wiederholung, und das Foto bliebe stehen.
- **Ausblenden lässt sich nicht als Waffe benutzen.** Nur die zwei neuen Gründe blenden sofort aus. Stellt die Redaktion
  das Foto wieder her, blendet eine weitere Meldung es nicht noch einmal aus, sie kommt nur in die Liste. Melden kann nur ein
  Konto, höchstens zehnmal in 24 Stunden (P84). Für alle ohne Konto steht die Support-Adresse im Meldeblatt.
- **Kommt später ein Bild der Redaktion,** geht es vor (E-17). Unter „Meine Geschichten“ steht dann „Wir zeigen hier ein
  anderes Bild“, das Foto bleibt gespeichert, bis die Person es entfernt.
- **Name am Foto** nur, wenn er auch an der Geschichte steht (`showsAuthorName`), sonst „Foto aus der Community“.
- **Tagesgrenze:** jede Reservierung zählt, eine Wiederholung mit gleicher Kennung nicht. Fehler `54000` wie bei Meldungen,
  damit die App sie von „schon eingereicht“ (55000) unterscheidet.

## 5. Vorschlag für die Datenbank

**Schon da:** `app.media_assets` (Pfad, Prüfsumme, Größe, Maße, Lizenz, Nachweis, Jahr, Zustand), `app.fact_media` mit
den Rollen `hero`, `historical`, `puzzle`, `illustration`, `photo_media_id` am Rätsel, `submit_puzzle_answer`, Meldungen
(P84) und der Löschvertrag P105, dessen Schritt „Dateien“ heute noch leer ist.

**Zwei Speicher (Buckets):**

| | `submission-photos` | `published-media` |
|---|---|---|
| Lesen | nur Redaktion | alle |
| Schreiben | Konto, nur auf einen reservierten Pfad | nur der Server |
| Grenzen | JPEG, 2 MB | JPEG, 1 MB |
| Pfad | `<konto>/<media_id>.jpg` | `<media_id>_<breite>.jpg`, nie ein sprechender Name (4f) |

**Ein Prüfer auf dem Server** (Edge Function `finalize-media`) ist die vertrauenswürdige Stelle, die `guard_media`
verlangt. Er liest den Eingang, prüft Dateityp und Maße, schreibt das Bild ohne Metadaten in 800 und 1600 px nach
`published-media` und setzt `ready`. Er läuft erst nach der Freigabe. Pipelinebilder gehen denselben Weg, nur ohne
Eingang.

**Neue Spalten an `media_assets`:** `title`, `license_url`, `changes_note`, `credit_reveals_answer boolean`, `view_lat`,
`view_lng`, `view_bearing` (0 bis 359, gegen geografisch Nord; alle drei oder keine). **An `fact_media`:**
`counterpart_media_id`, das Heute-Bild zu einem Damals-Bild. Rolle `historical` höchstens einmal je Fakt.

**Neue Tabellen:**

- `app.media_texts` (media_id, language_code, alt_text Pflicht, caption, `year_label` wie „um 1890“ oder „around 1890“). Bilder ohne Alternativtext in allen Sprachen
  des Fakts werden nicht veröffentlicht.
- `app.submission_photos` (submission_id einmalig, media_id, Zustand wie in 4f, Ablehnungsgrund, Fassung und Zeitpunkt der Rechteerklärung). RLS: Konto liest eigene Zeilen, Redaktion
  alle, Schreiben nur über Funktionen.
- `private.puzzle_regions` (puzzle_version_id als Schlüssel, Vielecke, Rand), siehe 4e. `app.puzzle_attempts` bekommt den Weg
  `point` oder `list`.
- `app.content_reports` bekommt das Ziel `photo` mit eigener offener Meldung und die zwei Gründe aus 4a.

**Funktionen**, alle mit `p_operation` und Beleg wie die bestehenden Befehle:

| Funktion | Antwort | Fehler |
|---|---|---|
| `reserve_submission_photo(p_submission_id, p_byte_size, p_sha256, p_rights_version, p_operation)` | `media_id`, `path`, `expires_at` | 42501 fremde Einreichung, 22023 zu groß, 55000 schon eingereicht, 54000 Tagesgrenze |
| `confirm_submission_photo(p_media_id, p_operation)` | Zustand | 22023 Datei fehlt oder passt nicht, 40001 abgelaufen |
| `remove_submission_photo(p_media_id, p_operation)` | Zustand | 42501. Geht auch nach der Veröffentlichung |
| `carry_submission_photo(p_from, p_to, p_operation)` | Zustand | 42501 fremd, 55000 Foto war abgelehnt |
| `review_submission_photo(p_media_id, p_decision, p_reason, p_texts, p_operation)` | Zustand | 42501 keine Redaktion, 22023 Alternativtext fehlt, 40001 schon entschieden |
| `attach_fact_media(p_fact_id, p_media_id, p_role, p_position, p_operation)` | Zuordnung | 42501, 55000 Bild nicht `ready` |
| `get_fact_media(p_fact_id, p_language)` | Liste mit Rolle, URLs, Maßen, Texten, Nachweis | leere Liste statt Fehler |

`attach_fact_media` ist die Ausnahme vom Schutz veröffentlichter Fakten, nur für `hero` und `historical`. Text und
Rätsel bleiben unveränderlich. So kommen alte Bilder ohne neue App-Version dazu: Die App fragt beim Öffnen und zeigt den
Knopf, sobald ein Damals-Bild da ist. `public.facts.hint_media` bekommt das `hero`-Bild, wie in D4 vorgeschlagen.

**Bildstelle:** neue Auswertung `region`, Regeln in 4e. Für die Liste gilt `correct_choice_id`. Die Antwort geht durch das
vorhandene `submit_puzzle_answer`, als `"412;655"` oder als Kennung der Liste. Ein anderes Format ergibt 22023 und kostet
keinen Versuch. Gemessen wird mit dem Seitenverhältnis, sonst ist der Rand im Querbild verzerrt.
`get_fact_picture_puzzles` liefert die Felder von `get_fact_puzzles` und dazu `evaluation_type` und `image` (Felder im
Stand von F4 und F5), nie die Fläche. Beim Veröffentlichen prüft `validate_puzzle`: 3 bis 40 Punkte, keine Überschneidung, Fläche
samt Rand 1 bis 15 %, mindestens fünf Listeneinträge mit denselben Kennungen in jeder Sprache.

**Löschen und Sperren.** Kontolöschung nimmt Eingang und veröffentlichtes Foto mit, über die Storage-API, denn SQL
allein lässt die Datei liegen. Die Geschichte bleibt ohne Namen und ohne Foto (J150). Wer ein Konto blockiert, sieht
dessen Fotos nicht mehr. Ein entferntes Bild kann im Zwischenspeicher noch kurz auftauchen, deshalb höchstens eine
Stunde Cache bei Nutzerfotos.

**Kosten.** 1.000 veröffentlichte Fotos sind rund 0,4 GB, 10.000 Ansichten rund 3,5 GB Übertragung (gerechnet mit 350
KB). Das passt in den kostenlosen Tarif von Supabase (1 GB Speicher, 5 GB Übertragung), 100.000 Ansichten nicht mehr.
Welchen Tarif das Projekt hat, weiß ich nicht.

## 6. Entwurf für die App

Drei tiefe Module, jedes mit kleiner Schnittstelle. Ein allgemeines „Bilder-Modul“ gibt es bewusst nicht: Creator,
Rätsel und Fakt teilen nur Bildnachweis und Anzeige.

**`lib/services/photos/`**, Schnittstelle `PhotoSource`: `take()`, `choose()`, `recoverLost()`. Antwort ist
`PickedPhoto` (Datei, Maße) oder ein Grund: `cancelled`, `denied`, `deniedForever`, `unreadable`. Architekturregel 31:
Nur dieser Ordner kennt `image_picker`. Zweiter Adapter: Fake für Tests. Daneben `PhotoPreparer.prepare(photo, crop)`,
der dreht, zuschneidet, verkleinert und neu schreibt. EXIF, Farbprofil und Qualitätsstufen stecken dahinter, kein
Aufrufer muss davon wissen.

**`features/creator`** bekommt `StoryPhoto` im `StoryDraft` (Pfad, Kennung, Rechteerklärung, Zustand `local`,
`uploading`, `uploaded`, `failed`) und den Port `SubmissionPhotoRepository` mit `upload`, `remove` und `status`.
Reservieren, Senden und Bestätigen sind innen, außen ist es ein Aufruf mit fester Kennung wie bei `SubmissionAttempt`.
Der Entwurf speichert den Pfad, die Datei liegt je Konto im App-Ordner und hängt am selben Aufräumen wie
`accountScopedKeys`.

**`features/puzzles`**: `PuzzleForm.region`, `PuzzleImage`, `ImagePoint` (Promille, kann nicht außerhalb liegen) und
der Weg (`SpotRoute`) als Bild oder Liste. Die Umrechnung vom Fingertipp zur Bildstelle ist eine reine Funktion (Zoom,
Verschiebung, Ränder). Der Port `PuzzleRepository` bleibt wie er ist, Bildrätsel kommen über `PicturePuzzleRepository`.

**`features/facts`**: `ThenAndNow` (Damals-Bild mit Jahrestext, Alternativtext und Standpunkt, optional Heute-Bild), der Port
aus 4d und die reine Funktion `viewingGuide`. Route `/then-and-now/:factId` neben den Reitern. Der Kompass kommt aus
`lib/services/orientation/`. `FactMedia` bleibt das Titelbild.

**Wiederverwendet:** Nachweis-Blatt und Abzeichen der Stadtbilder (`CityPictureAttribution`, `CityPictureCreditBadge`),
`features/moderation`, der Teilen-Dienst, `puzzle_session.dart`.

**Grenzfälle:** Geschichte abgelehnt: Das Foto bleibt für die neue Fassung bis zur Löschfrist. Geschichte zurückgezogen:
Foto sofort weg. Bild geladen, danach Funkloch: Bild sichtbar, Antwort erst mit Netz. Bild lädt nicht: Rätsel bleibt
offen. In beiden Fällen ist kein Versuch verbraucht.

## 7. Arbeitspakete

Jedes Paket wird mit `mattpocock-skills:tdd` gebaut: ein Test, eine Umsetzung, dann der nächste. Getestet wird nur an
der genannten Nahtstelle. „Ohne Server“ heißt: Fake hinter dem Port, Schalter aus.

| Nr. | Liefert | Nahtstelle und wichtigste Tests | Braucht |
|---|---|---|---|
| F1 | Bildnachweis für alle Bilder, zwei Stufen | Widget, Tests N1 bis N7 | ohne Server |
| F2 | Damals/Heute, Vorhang, Zoom, Drehen | Fakt-Seite und Route mit Ersatz hinter `ThenAndNowRepository`, Tests H1 bis H15 | F1, ohne Server |
| F3 | Pfeil zum Standpunkt, Kompass aufrecht | `viewingGuide` und `deviceHeadingOf`, Tests V1 bis V14 | F2, ohne Server |
| F4 | Bildrätsel mit Bild, Auswahl und Wort | `PuzzleRepository` und Rätselansicht, Tests I1 bis I9 | F1, ohne Server |
| F5 | Bildstelle: Tippen, Zoom, Bestätigen, Liste | reine Umrechnung mit festen Beispielen, Ansicht mit Fake, Tests R1 bis R8 | F4, ohne Server |
| F6 | Fotoquelle und Aufbereitung | `PhotoSource` (Fake), `PhotoPreparer` mit echten Testdateien, Tests Q1 bis Q8 | J149 |
| F7 | Foto im Creator bis zur Vorschau | `CreatorDraftStore` und Seite, Tests C1 bis C9 | F6, ohne Server |
| F8 | Hochladen, Wiederholen, Stand in „Meine Geschichten“ | `SubmissionPhotoRepository`, Abbruch an jeder Stelle, Tests U1 bis U7 | F7, live erst nach D46 |
| F9 | Datenbank: Buckets, Prüfer, Tabellen, Meldeziel, Löschschritt | pgTAP an den Funktionen, Tests D1 bis D10 | D46 |
| F10 | Datenbank: `region`, Bilder für veröffentlichte Fakten | pgTAP an `submit_puzzle_answer`, `get_fact_picture_puzzles` und `get_fact_media`, Tests G1 bis G10 | D47 |
| F11 | Prüfansicht der Redaktion mit Foto | Funktionsvertrag und Ansicht, Tests E1 bis E6 | F9 |
| F12 | Einspielwerkzeug für Bilder | Kommandozeile mit erfundenen Dateien: jede Lücke aus E-412 wird mit Grund abgelehnt, Tests W1 bis W10 | F9, F10 |
| F13 | Texte für Stores, Datenschutz, Bedingungen, Apple-Datenliste | Prüfliste und bestehende Tests der Rechtstexte, X1 bis X3 | J150 |
| F14 | Freigegebenes Foto im Kopf der Geschichte, Foto melden | Fakt-Seite mit Fake hinter `UserPhotoRepository`, Meldeblatt, Tests A1 bis A9 und E5 | F9, F11 |

Reihenfolge: F1 bis F5 sofort, F6 bis F8 nach dem Ja zu J149, F9 und F10 als Vorschlag an Dairen parallel. Keines der
Fotopakete geht an, bevor F9, F11 und F13 fertig sind.

### Stand von F1, F2 und F3 (23.12.2026)

Gebaut und getestet, F2 und F3 hinter `then-and-now` in `NEW_FEATURES`. F1 gilt ohne Schalter, weil es Fehler der
Fakt-Seite behebt.

**Anders als geplant:**

- **Route neben den Reitern** statt unter der Karte. Dort läge die Tab-Leiste auf dem Bild, wie beim Rätsel und bei der
  Geschichte des Tages. Schließen führt auf die Fakt-Seite, auch wenn die Adresse direkt geöffnet wurde.
- **Texte je Sprache am Bild** (`PlacePicture.texts`). `ThenAndNowRepository.of(FactId)` bekommt keine Sprache, also
  liefert der Server alle Sprachen, oder der Adapter fragt je Sprache. `get_fact_media(p_fact_id, p_language)` aus 5
  passt dazu noch nicht.
- **`changes_note` gehört in `media_texts`** (E-427). An `media_assets` hätte die Notiz keine Sprache, und in der
  englischen App stünde „beschnitten“. Die App liest sie schon je Sprache.
- **Kompass:** Querachse statt Oberkante plus Rückseite, siehe 4d.
- Gedreht stehen „Damals“ und „Heute“ an der unteren Kante des Bildes, oben lägen sie unter den Knöpfen.

**Offen, bis man es einschalten kann:** Bilder vom Server (D47) mit einer Umsetzung des Ports, das Einspielwerkzeug
(F12) und die Prüfung am echten Handy (Liste in `nv1-fotos-faelle.md`). Verrät der Nachweis eines Damals-Bildes die
Lösung eines offenen Rätsels (`credit_reveals_answer`), zeigt die Ansicht ihn heute trotzdem sofort. Das Nachweis-Blatt
kann beide Stufen, es fehlt das Feld vom Server.

### Stand von F6, F7 und F8 (24.12.2026)

Gebaut und getestet hinter `creator-photo` in `NEW_FEATURES`. Der Server (`vorschlag/p127-fotos`) ist noch nicht live.
Bis dahin sagt die App beim Abschicken, dass Fotos noch nicht gehen, behält Geschichte und Foto und bietet das
Abschicken ohne Foto an.

| Paket | Fassung | Herausgeber, Lizenz | Bemerkung |
|---|---|---|---|
| `image_picker` | 1.2.4 | flutter.dev, BSD-3 und Apache-2.0 | neueste Fassung |
| `image` | 4.13.1 | taosengine.com, MIT | 4.14.0 war beim Einbau zwei Tage alt, ohne etwas, das wir brauchen |
| `path_provider` | 2.1.6 | flutter.dev, BSD-3 | 2.1.7 verlangt Dart 3.13 |

Sie stehen nur unter `lib/services/photos/` (Regel 31).

**Anders als geplant:**

- **Zuschnitt 4:3, ausweichend 3:4 oder 1:1.** Aus einem schmalen Hochformat kommt bei 4:3 keine kurze Seite von
  600 Pixeln heraus.
- **Beim Schreiben eine Zeile mit zwei Knöpfen**, die ganze Karte steht in der Vorschau. Ist es zu eng (kleines Handy,
  große Schrift, offene Tastatur), steht das Foto nur dort.
- **Tageslimit (54000):** kein Knopf „Anderes Foto“, denn ein anderes hülfe an diesem Tag nicht.
- **Nach einem Abbruch durch Android** springt die App nicht von selbst in den Creator. Das Bild wartet und liegt beim
  nächsten Öffnen im Zuschnitt.
- **28 statt 30 Tage** gilt ein hochgeladenes Foto als vorhanden. Der Server räumt Fotos an nie abgeschickten Entwürfen
  nach 30 Tagen weg, die App lädt dann vorher neu hoch.
- **Ablage und Entfernen gehen auch bei ausgeschaltetem Schalter**, sonst blieben Fotos liegen, wenn er wieder aus geht.
- **SHA-256 selbst geschrieben**, weil `crypto` nicht freigegeben ist. Geprüft an den Beispielen aus FIPS 180-4.

**Offen, bis man es einschalten kann:** F9 (Server) und F13 (Texte), dazu die Prüfung am echten Handy
(Liste in `nv1-fotos-faelle.md`).

### Stand von F11 (24.12.2026)

Gebaut und getestet in der Redaktionsseite (P141), hinter demselben Schalter `creator-photo`. Der Adapter folgt dem Entwurf
auf `vorschlag/p127-fotos` und ist gegen Nachbauten getestet, noch nie gegen einen echten Server.

**Der Weg.** Beim Lesen steht das Foto als Zeile unter der Geschichte. Nach „Nehmen“ kommt „Passt das Foto?“ mit dem Bild
groß und vierfachem Zoom, danach „Was ist darauf zu sehen?“ auf Deutsch und Englisch, dann die übrigen Fragen und der letzte
Blick. „Foto später“ lässt die Geschichte allein auf die Karte. Fotos, deren Geschichte schon entschieden ist, und
gemeldete Fotos stehen hinter „2 Fotos warten“ auf der Übersicht.

**Die Reihenfolge.** Beides teilt sich ein „Rückgängig“. Danach geht zuerst die Geschichte hinaus und erst nach ihrem Ja das
Foto, als eigene Entscheidung mit eigener Kennung. So kann eine Geschichte kurz ohne Foto dastehen, aber nie umgekehrt.

| Fall | Was geschieht |
|---|---|
| Geschichte nicht mehr offen (`40001`) oder Netz weg | Vom Foto geht nichts hinaus, das Urteil bleibt am Gerät |
| Netz reißt zwischen Geschichte und Foto ab | „Zuletzt entschieden“ zeigt das Foto als nicht angekommen: noch einmal schicken oder wieder öffnen |
| Jemand war beim Foto schneller (`40001`) | Der Satz nennt den neuen Stand aus der Antwort. Kein zweiter Versuch |
| Person hat das Foto entfernt | Die Seite fragt die Liste neu und sagt es. Die Geschichte geht ohne Foto weiter |
| Bild lädt nicht oder ist kaputt | „Nehmen“ und „Wieder zeigen“ bleiben gesperrt. Ablehnen, Entfernen und „Foto später“ gehen |
| Geschichte geht zurück | Ein Nein zum Foto geht mit, sonst wartet es auf die neue Fassung (J284) |
| Die Fotoliste lädt nicht | Hinweis an der Geschichte, sie hält nichts auf. Das Foto wartet später auf der Übersicht |
| Der Server kennt keine Fotos (`PGRST202`, `42883`, 404) | Ein Satz auf der Übersicht, sonst alles wie ohne Schalter |
| Schalter aus | Keine Anfrage, kein Adapter |
| Kontowechsel, auch zwischen Geschichte und Foto | Was noch nicht hinaus ist, verfällt |

**Privates bleibt privat.** Das Bild liegt nur im Arbeitsspeicher und nur, solange es jemand ansieht. Es kommt mit dem Token
im Kopf der Anfrage, eine Adresse mit Zugangsteil gibt es nicht. Fehler nennen weder Pfad noch Token. Am Gerät
liegen nur Urteil und Beschreibungen, sie gehen beim Abmelden weg.

**Offen:** E5 (Gast tippt „Melden“) kam mit F14, siehe unten. Die Liste nennt
keine Geschichte (E-811, D99). Kennt das Gerät sie nicht, steht dort nur „Foto zu einer Geschichte“, und ob der Ort stimmt,
lässt sich nicht prüfen. Ein schon freigegebenes Foto an einer neuen Fassung steht nicht in der Liste (E-812, D100).

### Stand von F14 (24.12.2026)

Gebaut und getestet hinter `creator-photo`, gegen Nachbauten des Vertrags auf `vorschlag/p127-fotos`, noch nie gegen einen
echten Server. Damit ist E-810 behoben.

**Was man sieht.** Eine Geschichte aus der Community mit freigegebenem Foto zeigt es im Kopf, mit „Foto von anna_9“ oder ohne
Zustimmung „Foto aus der Community“. Die Reihenfolge: Bild der Redaktion, Nutzerfoto, Stadtbild, Farbband. Das Foto legt
sich über den Kopf, der schon dasteht, in dessen Höhe. Zeile und Fähnchen haben ihren Platz von Anfang an, auch bei Schrift
3,0. Bildschirmleser hören dazu die Beschreibung in der Sprache der App.

**Foto melden.** Das Fähnchen auf dem Foto öffnet dasselbe Blatt wie „Geschichte melden“, mit „Ich bin darauf zu sehen“ und
„Das ist mein Foto“ an erster Stelle. „Das stimmt nicht“ heißt hier „Zeigt nicht diesen Ort“. Gäste bekommen „Anmelden“ und
die Support-Adresse, samt Mail mit der Kennung des Fotos im Betreff (E5). An der eigenen Geschichte steht
statt des Fähnchens „Foto entfernen“ (E-816, siehe unten).

| Fall | Was geschieht |
|---|---|
| Dringende Meldung (`hidden: true`) | Das Foto ist sofort weg, auch wenn jemand das Blatt vorher wegwischt. Die Geschichte bleibt, nichts rutscht |
| Antwort auf eine dringende Meldung geht verloren | Der zweite Versuch bekommt 22023 „published photo required“. Die App nimmt das Foto weg und sagt, dass es nicht mehr zu sehen ist |
| Jemand anderes meldet oder die Redaktion entfernt es, während ich lese | Das Foto bleibt stehen, bis ich die Seite neu öffne oder nach mehr als fünf Minuten in die App zurückkomme |
| Zwischenspeicher zeigt ein entferntes Foto weiter | Es gibt keinen: weder Datei noch Bildspeicher von Flutter. Jedes Öffnen fragt den Server |
| Teilen | Unverändert Titel und Link, nie ein Bild |
| Geschichte des Tages, Reisebuch | Kennen das Nutzerfoto nicht. Ein Test hält fest, wer es benutzen darf |
| Offline gelesen, Datei weg oder kaputt | Das bisherige Bild, keine Meldung. Kommt das Netz zurück, kommt auch das Foto |
| Langsames Netz | Erst das Stadtbild. Name und Fähnchen kommen zusammen mit dem Foto, nicht vorher |
| Kontowechsel | Die Antwort gilt je Konto. Das neue Konto sieht erst wieder ein Foto, wenn der Server es ihm gibt (Blockieren) |
| Person blockiert | Die App fragt neu, der Server liefert nichts mehr |
| Hochkant-Foto | Mittiger Ausschnitt wie in der Vorschau beim Schreiben. Ganz ansehen geht nicht (J288) |
| Sehr große Schrift | Der Kopf wächst von Anfang an, Fähnchen, Münze und Schrift liegen nie aufeinander |
| Bild der Redaktion lädt nicht | Das Nutzerfoto springt ein, sonst das Stadtbild |
| Server ohne die Funktion (`PGRST202`, `42883`, 404) | Kein Foto, keine Meldung. Gefragt wird bis zum nächsten Start nicht mehr |
| Adressen | Der Zugang steht im Kopf der Anfrage. Fehler nennen weder Pfad noch Kennung, protokolliert wird nichts |
| Schalter aus | Keine Anfrage, kein Adapter, derselbe Kopf wie vorher |

**Offen:** 22023 hat beim Melden mehrere Bedeutungen, die App unterscheidet sie am Wortlaut (E-817, D102). Dazu die Prüfung am echten Handy.

### Stand von E-816, das eigene Foto entfernen (24.12.2026)

Gebaut und getestet hinter `creator-photo`, gegen Nachbauten des Vertrags auf `vorschlag/p127-fotos`, noch nie gegen einen
echten Server.

**Was man sieht.** „Foto entfernen“ steht in „Meine Geschichten“ unter der Zeile, auf der Seite der eigenen Geschichte in
der Karte mit dem Stand und in der erschienenen Geschichte als Papierkorb auf dem Foto, dort, wo an fremden das Fähnchen
steht. Die Rückfrage sagt, dass die Geschichte bleibt und das Foto nicht zurückkommt. Ist es öffentlich, sagt sie auch,
dass es bei Leuten mit offener Geschichte noch steht, bis sie sie schließen. Für alle anderen fragt die App bei jedem
Öffnen neu und bekommt es nicht mehr.

| Fall | Was geschieht |
|---|---|
| Vor der Prüfung, währenddessen, freigegeben, erschienen, wegen einer Meldung ausgeblendet | Geht überall gleich, die Geschichte bleibt, wie sie ist |
| Abgelehnt, von der Redaktion entfernt, nie angekommen | Kein Knopf, es ist nirgends zu sehen (J337) |
| Kein Netz | Das Foto bleibt stehen, die App sagt es. Nichts wird vorgemerkt (J336) |
| Antwort geht verloren | „Wohl noch da“, danach fragt die App die Liste. Kam es an, verschwindet die Zeile |
| Doppelt getippt, an zwei Stellen | Ein Aufruf, eine Meldung. Der Knopf ist solange gesperrt |
| Redaktion war schneller | Der Server nimmt es ein zweites Mal hin. Kennt er das Foto gar nicht mehr (42501) und nennt die Liste es nicht, gilt es als weg |
| Geschichte heruntergenommen oder archiviert | Geht über „Meine Geschichten“ |
| Abgemeldet oder Kontowechsel bei offener Rückfrage | Es geht nichts hinaus. Der Satz sagt nicht, ob das Foto noch da ist: Bei einem Wechsel während der Anfrage weiß die App es nicht |
| Fremde Geschichte, Gast, Entwurf, Schalter aus | Kein Knopf |
| App mittendrin beendet | Danach gilt, was der Server hat |
| Dasselbe Foto liegt noch am Entwurf, weil die Antwort auf das Abschicken fehlte | Es geht auch dort weg, samt Datei. Sonst brächte es der nächste Versuch zurück |
| Genau dieser Versuch läuft gerade | „Dein Foto geht gerade hinaus. Versuch es gleich noch einmal.“ |

**Am Gerät** bleibt nichts: Die Fakt-Seite hält Fotos nur, solange sie offen ist, und lässt es sofort los. Das Bild aus der
Vorschau beim Schreiben blieb bisher im Bildspeicher von Flutter, auch nach dem Schließen. Auch das ist jetzt weg.

**Proposal for the contract draft (D120).** The app works against the draft as it is. Three points should be settled before
the switch goes on:

1. `remove_submission_photo` should clear `reject_reason` when the owner removes the photo. The owner may call it on a
   rejected photo; the reason then stays, `get_my_submission_photos` still lists the row as `removed`, and the app says
   that the editors removed it. The app offers no button there, so this only affects other callers.
2. Please guarantee when the file is deleted. `due_photo_files` runs only when another photo is checked, so without the
   hourly sweep from D61 the file of a removed photo can stay in the bucket indefinitely. Nobody can read it through
   `may_read_photo`, but the person asked for it to be gone. Suggested: hourly sweep, at most one hour.
3. Please keep these as promises, because the app relies on them: `remove_submission_photo` accepts every state,
   including `published` and `hidden`, and a withdrawn or archived story; it is idempotent, even with a new `p_operation`;
   it answers `data.state = 'removed'`; and from then on `may_read_photo` refuses the file and `get_story_photo` no longer
   returns it. This also answers D103.

**Offen:** Wer ein Foto vom Entwurf nimmt, das schon hochgeladen, aber noch nicht eingereicht ist, löscht es beim Server
erst mit dem nächsten Abschicken, sonst nach 30 Tagen (E-931). Sehen kann es bis dahin niemand sonst. Dazu die Prüfung
am echten Handy.

### Stand von F4 und F5 (23.12.2026)

Gebaut und getestet hinter `picture-puzzles` in `NEW_FEATURES`, gegen einen Server im Speicher
(`test/support/picture_puzzle_server.dart`). Ist der Schalter aus, geht keine Anfrage hinaus.

**Vertrag, den die App erwartet (für D47):**

| Stelle | Inhalt |
|---|---|
| `get_fact_picture_puzzles`, je Zeile | Felder von `get_fact_puzzles`, dazu `evaluation_type` (`text`, `number`, `count`, `estimate`, `choice`, `region`). Unbekannt oder leer: das Rätsel erscheint nicht |
| `image` | `small`, `large` (https), `width`, `height`, `alt_text` als Pflicht. Dazu `title`, `author`, `license`, `license_url`, `source_url`, `changes_note`, `credit_reveals_answer` (fehlt es, gilt ja), `solvable_without_picture` (fehlt es, gilt nein) |
| Liste einer Bildstelle | `choices` und `choice_ids`, mindestens fünf. Mit weniger erscheint das Rätsel nicht |
| `submit_puzzle_answer`, richtig | zusätzlich `region`: `[[[x, y], …], …]` in Promille. Nach einer falschen Antwort liest die App das Feld nicht |
| anderer Weg schon gewählt | 55000 `puzzle answer route already chosen`, in `details` der Zeitpunkt, ab dem die Wahl frei ist |

**Beim Bauen entschieden:**

- **Eigener Port** `PicturePuzzleRepository` statt einer Erweiterung von `PuzzleRepository`. So hängt die Anfrage am
  Schalter, und scheitert nur sie, bleiben die anderen Rätsel spielbar. In der Akte fehlen Bildrätsel dann ohne Meldung,
  weil die App nicht weiß, ob es welche gibt.
- **Erst die Sperre, dann der Weg.** Der Server muss „keine Versuche mehr“ vor „anderer Weg“ prüfen, denn nur die Sperre
  nennt eine Zeit. Damit kommt R8 nur noch in einer Richtung vor: auf dem Bild getippt, dann Liste. Wer die Liste
  verbraucht hat, ist gesperrt. Die App beherrscht trotzdem beide.
- **Mit Bildschirmleser beginnt die Liste.** Die Beschreibung zählt dann als Bild, eine Antwort aus der Liste geht auch,
  wenn das Bild nicht lädt. Ein Doppeltipp des Bildschirmlesers setzt keine Stelle.
- **Die Liste sagt vorher, dass sie nur einen Versuch hat.** Wer wechselt, nimmt keine Wahl mit.
- **Eine abgeschickte Antwort ohne Rückmeldung steht nach dem Schließen wieder da.** I4 verlangt eine leere Auswahl, aber
  nur für nicht bestätigte. Sonst wäre die nächste Stelle ein zweiter Versuch.
- **Nachweis und Zoomknöpfe unter dem Bild**, nicht darauf: Sie lägen sonst über einer Stelle, die man antippen soll.
- **Ein Finger scrollt die Seite, erst vergrößert schiebt er das Bild.** Sonst käme man auf kleinen Handys nicht am Bild
  vorbei.
- **Die feste Kopfzeile wächst über einem Bild höchstens 1,6-fach.** Mit dreifacher Schrift blieben auf 320 × 568 Punkten
  204 für ein Bild von 227. Die Aufgabe selbst wächst voll mit.
- Die Zeile „Was hat sich verändert?“ aus dem Prototyp (`:268`) fehlt, die Frage sagt es schon.

**Befunde:** E-465 Der geplante Vertrag nannte die Antwortart nicht (oben gelöst). E-466 Der Schließknopf jedes Rätsels
hatte 44 statt 48 Punkte, und auf 320 Punkten Breite lag „Rätsel zu diesem Ort“ bei 4,19 : 1 (behoben). E-467 Der Satz nach
einem Funkloch nannte immer „Antworten“, auch wo der Knopf „Fertig, ich habe alle“ heißt (behoben). E-468 Mit
Schrift 3,0 auf 320 Punkten brach „Antworten“ im ruhenden Knopf mitten im Wort (behoben).

**Offen, bis man es einschalten kann:** D47 mit F10, das Einspielwerkzeug (F12), Bilder mit `solvable_without_picture`
aus der Redaktion und die Proben 6 und 7 am echten Handy (`nv1-fotos-faelle.md`, Abschnitt 4).

### Stand von F10 und F12 (25.12.2026)

Gebaut und lokal geprüft, noch nicht live: `p128-bilder-der-redaktion.md`. Die Anleitung zum Einspielen von Bildern ist
`docs/operations/bilder-importieren.md`. Die Adapter für Damals/Heute, Titelbild und Bildrätsel laufen gegen den lokalen Stapel,
`test/server_contract/picture_contract.dart`.

**Anders als geplant:**

- **Pfade statt Adressen.** Die Datenbank kennt die Adresse des Projekts nicht. `storedPictureAddress` setzt sie davor und
  nimmt nur Pfade in `published-media` an.
- **`get_fact_media(p_fact_id)` ohne Sprache**, die Texte kommen in allen Sprachen, wie der Port es braucht.
- **Zwei fertige Dateien je Bild** (1600 und 800), kein WebP. Verkleinern könnten Server und Werkzeug nur mit einem neuen Paket.
- **Ein fertiges Bild lässt sich nur sperren.** Wer etwas ändert, spielt ein neues Bild ein. Ein zurückgezogenes kommt
  nur mit höherer `FASSUNG` wieder. In Zwischenspeichern kann es noch bis zu einer Stunde liegen.
- **Den Nachweis vor dem Lösen zu verbergen ist Sache der App** (`credit_reveals_answer`), lesen lässt er sich über die
  Schnittstelle trotzdem. Es geht um höchstens 10 Coins.

**Befunde:**

- **E-535** Funktionen nur für den Server scheiterten mit „permission denied for schema private“, obwohl alle
  Datenbanktests grün waren: Die liefen als `postgres`. Jetzt laufen sie als `service_role` (behoben).
- **E-539** `get_editor_puzzle_draft` gab Bild und Fläche nicht zurück, die Redaktion hätte ihren Entwurf nicht
  prüfen können (behoben).
- **E-540** Fakten haben für die Redaktion keinen Weg, die Kennung der Pipeline zu lesen. Das Werkzeug sucht sie über einen
  Schreibversuch, der scheitern muss. Lokale Beispielfakten haben gar keine Kennung.
- **E-541** Das Titelbild in `public.facts` kostete 4 ms je Bild, bei 300 Bildern 1,2 Sekunden auf die ganze Liste. Der
  Rumpf ist jetzt flach, der Unterschied geht im Messrauschen unter (behoben).
- **E-542** `hint_media` nannte nur eine deutsche Unterschrift und gar keinen Alternativtext. Jetzt kommen alle Texte je
  Sprache, `FactMedia.textFor` wählt sie mit dem Rückfall von `Fact.contentFor`, und der Lesemodus zeigt und liest sie vor
  (behoben). Der Kopf der Akte nimmt sie seit dem 25.12.2026 ebenfalls.

### Stand von F9 (23.12.2026)

Als Vorschlag an Dairen gebaut, `p127-vorschlag-fotos.md`, Zweig `vorschlag/p127-fotos`. Nichts
davon ist angenommen oder live. Seit dem 25.12.2026 passt er zu Kontolöschung und Redaktionsbildern, wie sie live sind. F6 bis F8 fehlen, der Vertrag dafür steht im Begleittext.

**Anders als geplant:**

- **Eigene Tabelle `submission_photos`** statt `media_assets`, und eigene Meldungen statt eines Ziels `photo` in
  `content_reports`. An bestehenden Tabellen ändert sich nichts.
- **Geprüft wird gleich nach dem Hochladen**, nicht erst nach der Freigabe. Die Person erfährt den Grund sofort. Damit
  entfällt der Weg mit drei Fehlversuchen, D5 prüft jetzt nur noch, dass ohne Antwort nichts bestätigt wird.
- **`approved` ist kein eigener Zustand** der Tabelle. Die App liest ihn, solange das Foto frei ist und die Geschichte nicht.
- **Auch der Speicher der geprüften Fotos ist privat**, jede Anfrage fragt nach. Signierte Adressen gibt es nicht, sie
  gälten nach einer Sperre weiter. Eine Größe statt zwei.
- **Auch wer das Foto hochgeladen hat, liest den Eingang nicht.** Die Redaktion sieht das Foto erst, wenn es geprüft und
  die Geschichte eingereicht ist.
- **30 Tage an einem liegen gebliebenen Entwurf**, dann geht das Foto. Diese Frist stand nicht im Plan.
- D9: Die Kontolöschung (P79) nimmt die Fotos mit, erst die Dateien, dann jeden Verweis auf die Person (E-980).

**Befunde:**

- **E-536** Lehnt der Speicher einen Upload von etwa 250 KB ab, hält er die Verbindung offen und antwortet auf ihr nicht mehr.
  Die nächste Anfrage darüber wartet bis zur Zeitgrenze, lokal 60 Sekunden, auch die einer anderen Person. Ohne unseren
  Code nachgemessen (storage 1.70.3). Die App lädt deshalb nie ohne gültige Reservierung hoch. Ob es im gehosteten
  Projekt auch so ist, weiß niemand.
- **E-537** `deleteUser` scheiterte für jedes Konto an `app.profiles` und weiteren Tabellen. Behoben mit P79.
- **E-538** Im kostenlosen Tarif sperrt Supabase bei überschrittener Menge alle Dienste aller Projekte, also die ganze App
  und nicht nur die Bilder. Vor den Nutzerfotos braucht es den bezahlten Tarif.

## 8. Selbst gegrillt

- **Schummler: Ich lese die Lösung mit oder taste das Bild ab.** Die Fläche verlässt den Server erst nach dem Lösen.
  Zwei Versuche, dann ein Tag Pause. Ein Zweitkonto hilft wie bei jedem anderen Rätsel, für höchstens 10 Coins.
- **Mutter: Mein Kind ist auf dem Foto.** Die Redaktion lehnt erkennbare Menschen ab (J151). Rutscht eins durch, blendet
  eine Meldung es sofort aus. Das lässt sich missbrauchen, aber die Geschichte bleibt lesbar, und die Redaktion stellt
  das Foto wieder her. Konten gibt es erst ab 16 Jahren (J69).
- **Datenschutz: Wo steht der Aufnahmeort?** Nur als Ort der Geschichte, den die Person selbst gewählt hat. Eine
  automatische Gesichtserkennung gibt es nicht, das wären ein neuer Dienst und neue Daten.
- **Fotograf: Das ist mein Bild.** Meldegrund vorhanden, Foto sofort weg, danach Klärung. Die Erklärung beim Hochladen
  verhindert Diebstahl nicht, sie hält fest, wer was versichert hat.
- **Reicht „gemeinfrei“ auf Commons?** Nein, oft gilt es nur für die USA. Fehlt das Feld für Deutschland, lehnt F12 ab.
  Lizenzen ohne kommerzielle Nutzung oder ohne Bearbeitung sind ausgeschlossen, weil wir zuschneiden.
- **Dairen: Warum nicht dem Handy glauben?** Eine veränderte App könnte GPS-Daten oder eine Schaddatei schicken. Eine
  eigene Funktion für die Bildstelle braucht es dagegen nicht: Sperre, Versuche, Beleg und Coins stecken schon in
  `submit_puzzle_answer`.
- **Store: Nutzerbilder?** Freigabe, Melden, Blockieren und Kontakt sind da, das verlangt Apples Richtlinie 1.2. Google
  will für die Systemauswahl keine Berechtigung. „Kein Foto im Creator“ muss vorher aus unseren Store-Texten raus.
- **Lohnt sich das für 17 Rätsel?** Für v1 nicht (J128). F4 und F5 nützen aber jeder weiteren Stadt, weil die Pipeline
  das Format regelmäßig liefert.

## 9. Offene Fragen

**Entschieden am 23.12.2026** (je Empfehlung a): **J148** ohne Kamera, mit Vorhang und Pfeil zum Standpunkt. **J151** erkennbare
Personen und Kennzeichen werden abgelehnt, ein Satz sagt warum. **J152** die Pipeline liefert Alternativtext und Auswahlliste auf
Deutsch und Englisch, bis dahin bleiben die 13 Bildstellen draußen.

**J149 (offen) Dürfen drei Pakete hinein?** `image_picker` (vom Flutter-Team, letzte Fassung etwa zwei Monate alt) für Kamera
und Systemauswahl, `image` (reines Dart, MIT) zum Neuschreiben als JPEG. iOS verlangt zwei erklärende Sätze für Kamera
und Fotos, Android keine Berechtigung für die Mediathek. Ein fertiges Paket zum Zuschneiden (`image_cropper`) bringt
fremde Bildschirme mit, das bauen wir selbst. Neu dazu: `path_provider` vom Flutter-Team für den Ablageort der Fotos. Es
steckt schon in der App, bisher nur als Abhängigkeit anderer Pakete. **Empfehlung: ja zu allen dreien, nein zu `image_cropper` und vorerst nein zu
`camera`.**

**J150 (offen) Was passiert mit einem veröffentlichten Foto, wenn jemand sein Konto löscht?** Neue persönliche Daten, deshalb
deine Entscheidung. (a) Foto weg, Geschichte bleibt ohne Namen. (b) Foto bleibt, weil die Person es erlaubt hat. (c)
Beides weg. **Empfehlung: a**, und dass man das Foto auch ohne Kontolöschung jederzeit zurückziehen kann. Dazu brauchst
du ein Ja zum Wortlaut der Erklärung in 4a, Punkt 3, am besten nach einem Blick vom Anwalt.

**D46 Nutzerfotos und fertige Bilder.** Bist du einverstanden mit den zwei Buckets und dem Prüfer als Edge Function, die
als Einzige `ready` setzen darf? Alternative: Die Redaktion lädt fertige Dateien von Hand hoch, ohne Nutzerfotos.
**Empfehlung: Prüfer.** Er löst zugleich die Sperre in `guard_media` für Pipelinebilder. Dazu brauchen wir den Tarif des
Projekts, den Schritt „Dateien“ aus P105 und einen Zeitplan für Löschfristen. Außerdem muss `guard_media` den Weg von
`ready` nach `blocked` samt Löschen der Datei erlauben, sonst lässt sich kein Foto je zurückziehen (4f).

**D47 Bilder an veröffentlichten Fakten und die Auswertung `region`.** Darf `attach_fact_media` die Rollen `hero` und
`historical` nach der Veröffentlichung ergänzen, und passt die Auswertung `region` mit eigener Tabelle (4e)? Alternative wäre eine neue
Faktversion je Bild. **Empfehlung: Ausnahme nur für diese zwei Rollen**, mit Beleg, wer wann was ergänzt hat. Dazu gehört das Lösen der Zuordnung bei Nutzerfotos und eine Leseregel für Bilder
veröffentlichter Rätsel. D4
(`hint_media`) wird damit gleich mit beantwortet.

**Quellen** (Dezember 2026): pub.dev und Quelltext `flutter/packages`, Supabase zu Preisen und Storage, Apple App Review
Guidelines 1.2, 5.1.1, 5.2, Google Play zu Foto- und Videoberechtigungen.
