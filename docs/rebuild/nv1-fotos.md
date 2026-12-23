# Nach v1: Fotos im Creator, Bildrätsel, Damals/Heute

Stand 23.12.2026, vor dem Bauen, am selben Tag nachgeschärft (4d, Fälle und Tests in `nv1-fotos-faelle.md`).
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
| Fotoaufgabe | Aufgabe, selbst ein Foto zu machen. Es bleibt auf dem Gerät, keine Coins |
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
gelten, siehe J148.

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

**Fotoaufgabe:** „Ich hab's“ schließt sie ab, ohne Coins. Nichts wird hochgeladen (E-17), teilen kann man selbst. An
heiklen Orten erscheint sie nicht, die Pipeline kennzeichnet diese schon.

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
| Laden | erst die 480er, dann die 1600er Fassung. Scheitert beides: „Das Bild lädt gerade nicht“ mit „Nochmal“, Bildtext und Nachweis bleiben lesbar. Scheitert nur das Heute-Bild, gibt es keinen Vorhang |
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

## 5. Vorschlag für die Datenbank

**Schon da:** `app.media_assets` (Pfad, Prüfsumme, Größe, Maße, Lizenz, Nachweis, Jahr, Zustand), `app.fact_media` mit
den Rollen `hero`, `historical`, `puzzle`, `illustration`, `photo_media_id` am Rätsel, `submit_puzzle_answer`, Meldungen
(P84) und der Löschvertrag P105, dessen Schritt „Dateien“ heute noch leer ist.

**Zwei Speicher (Buckets):**

| | `submission-photos` | `published-media` |
|---|---|---|
| Lesen | nur Redaktion | alle |
| Schreiben | Konto, nur auf einen reservierten Pfad | nur der Server |
| Grenzen | JPEG, 2 MB | JPEG und WebP, 3 MB |
| Pfad | `<konto>/<media_id>.jpg` | `<sha256>_<breite>.jpg`, nie ein sprechender Name |

**Ein Prüfer auf dem Server** (Edge Function `finalize-media`) ist die vertrauenswürdige Stelle, die `guard_media`
verlangt. Er liest den Eingang, prüft Dateityp und Maße, schreibt das Bild ohne Metadaten in 480 und 1600 px nach
`published-media` und setzt `ready`. Er läuft erst nach der Freigabe. Pipelinebilder gehen denselben Weg, nur ohne
Eingang.

**Neue Spalten an `media_assets`:** `title`, `license_url`, `changes_note`, `credit_reveals_answer boolean`, `view_lat`,
`view_lng`, `view_bearing` (0 bis 359, gegen geografisch Nord; alle drei oder keine). **An `fact_media`:**
`counterpart_media_id`, das Heute-Bild zu einem Damals-Bild. Rolle `historical` höchstens einmal je Fakt.

**Neue Tabellen:**

- `app.media_texts` (media_id, language_code, alt_text Pflicht, caption, `year_label` wie „um 1890“ oder „around 1890“). Bilder ohne Alternativtext in allen Sprachen
  des Fakts werden nicht veröffentlicht.
- `app.submission_photos` (submission_id einmalig, media_id, Zustand `reserved`, `uploaded`, `approved`, `rejected`,
  `removed`, Ablehnungsgrund, Fassung und Zeitpunkt der Rechteerklärung). RLS: Konto liest eigene Zeilen, Redaktion
  alle, Schreiben nur über Funktionen.

**Funktionen**, alle mit `p_operation` und Beleg wie die bestehenden Befehle:

| Funktion | Antwort | Fehler |
|---|---|---|
| `reserve_submission_photo(p_submission_id, p_byte_size, p_sha256, p_rights_version, p_operation)` | `media_id`, `path`, `expires_at` | 42501 fremde Einreichung, 22023 zu groß, 55000 schon eingereicht oder Tagesgrenze |
| `confirm_submission_photo(p_media_id, p_operation)` | Zustand | 22023 Datei fehlt oder passt nicht, 40001 abgelaufen |
| `remove_submission_photo(p_media_id, p_operation)` | Zustand | 42501. Geht auch nach der Veröffentlichung |
| `review_submission_photo(p_media_id, p_decision, p_reason, p_texts, p_operation)` | Zustand | 42501 keine Redaktion, 22023 Alternativtext fehlt |
| `attach_fact_media(p_fact_id, p_media_id, p_role, p_position, p_operation)` | Zuordnung | 42501, 55000 Bild nicht `ready` |
| `get_fact_media(p_fact_id, p_language)` | Liste mit Rolle, URLs, Maßen, Texten, Nachweis | leere Liste statt Fehler |

`attach_fact_media` ist die Ausnahme vom Schutz veröffentlichter Fakten, nur für `hero` und `historical`. Text und
Rätsel bleiben unveränderlich. So kommen alte Bilder ohne neue App-Version dazu: Die App fragt beim Öffnen und zeigt den
Knopf, sobald ein Damals-Bild da ist. `public.facts.hint_media` bekommt das `hero`-Bild, wie in D4 vorgeschlagen.

**Bildstelle:** neue Auswertung `region`. In `private.puzzle_solutions` kommen `region` (Vielecke in Promille des
veröffentlichten Bildes) und `region_tolerance` (Promille der längeren Seite) dazu, für die Liste gilt
`correct_choice_id`. Die Antwort geht durch das vorhandene `submit_puzzle_answer`, als `"412;655"` oder als Kennung der
Liste. Ein anderes Format ergibt 22023 und kostet keinen Versuch. Gemessen wird mit dem Seitenverhältnis, sonst ist der
Rand im Querbild verzerrt. `get_fact_puzzles` liefert zusätzlich `image` (URLs, Maße, Alternativtext, kurzer Nachweis)
und nie die Fläche. Beim Veröffentlichen prüft `validate_puzzle`: 3 bis 40 Punkte, keine Überschneidung, Fläche samt
Rand höchstens 15 %, mindestens fünf Listeneinträge.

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
`PuzzleAnswer` als Punkt oder Listenwahl. Die Umrechnung vom Fingertipp zur Bildstelle ist eine reine Funktion (Zoom,
Verschiebung, Ränder). Der Port `PuzzleRepository` bleibt wie er ist.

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
| F4 | Bildrätsel mit Bild, Auswahl und Wort | `PuzzleRepository` und Rätselansicht: Bild fehlt, Funkloch, kein Versuch verbraucht | F1, ohne Server |
| F5 | Bildstelle: Tippen, Zoom, Bestätigen, Liste | reine Umrechnung mit festen Beispielen, Ansicht mit Fake: erste Antwort legt den Weg fest | F4, ohne Server |
| F6 | Fotoquelle und Aufbereitung | `PhotoSource` (Fake), `PhotoPreparer` mit echten Testdateien: kein GPS, Drehung, 600 px, Größe | J149 |
| F7 | Foto im Creator bis zur Vorschau | `CreatorDraftStore` und Seite: Neustart, Abmelden, abgelehnte Kamera, ohne Foto weiter | F6, ohne Server |
| F8 | Hochladen, Wiederholen, Stand in „Meine Geschichten“ | `SubmissionPhotoRepository`: Abbruch an jeder Stelle, gleiche Kennung | F7, live erst nach D46 |
| F9 | Datenbank: Buckets, Prüfer, Tabellen, Löschschritt | pgTAP an den Funktionen: fremdes Konto, zu groß, doppelt, Löschen räumt Dateien | D46 |
| F10 | Datenbank: `region`, Bilder für veröffentlichte Fakten | pgTAP an `submit_puzzle_answer` und `get_fact_media`: Rand, Seitenverhältnis, keine Lösung in der Antwort | D47 |
| F11 | Prüfansicht der Redaktion mit Foto | Funktionsvertrag und Ansicht: Text ohne Foto freigeben, Pflicht Alternativtext | F9 |
| F12 | Einspielwerkzeug für Bilder | Kommandozeile mit erfundenen Dateien: jede Lücke aus E-412 wird mit Grund abgelehnt | F9, F10 |
| F13 | Texte für Stores, Datenschutz, Bedingungen, Apple-Datenliste | Prüfliste und bestehende Tests der Rechtstexte | J150, J151 |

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

**J148 Damals/Heute mit oder ohne Kamera?** Du hast es im September ohne Kamera gewollt („die Realität sieht man ja
eh“), im Oktober steht im Protokoll der Pipeline eine Kamera mit durchscheinendem Foto. (a) Ohne Kamera, mit Vorhang und
Pfeil zum Standpunkt. (b) Gleich mit Kamera: weiteres Paket (`camera`), Kameraerlaubnis, Tests auf vielen Geräten. (c)
Erst a, b später hinter einem Schalter. **Empfehlung: a.** Es braucht keine Erlaubnis, und b lohnt erst, wenn genug
Bilder Standpunkt und Richtung haben. Heute hat das keines.

**J149 Dürfen zwei Pakete hinein?** `image_picker` (vom Flutter-Team, letzte Fassung etwa zwei Monate alt) für Kamera
und Systemauswahl, `image` (reines Dart, MIT) zum Neuschreiben als JPEG. iOS verlangt zwei erklärende Sätze für Kamera
und Fotos, Android keine Berechtigung für die Mediathek. Ein fertiges Paket zum Zuschneiden (`image_cropper`) bringt
fremde Bildschirme mit, das bauen wir selbst. **Empfehlung: ja zu beiden, nein zu `image_cropper` und vorerst nein zu
`camera`.**

**J150 Was passiert mit einem veröffentlichten Foto, wenn jemand sein Konto löscht?** Neue persönliche Daten, deshalb
deine Entscheidung. (a) Foto weg, Geschichte bleibt ohne Namen. (b) Foto bleibt, weil die Person es erlaubt hat. (c)
Beides weg. **Empfehlung: a**, und dass man das Foto auch ohne Kontolöschung jederzeit zurückziehen kann. Dazu brauchst
du ein Ja zum Wortlaut der Erklärung in 4a, Punkt 3, am besten nach einem Blick vom Anwalt.

**J151 Wie streng bei Menschen auf Fotos?** (a) Erkennbare Personen und Kennzeichen immer ablehnen. (b) Die Redaktion
macht sie unkenntlich. (c) Erwachsene im Hintergrund erlauben. **Empfehlung: a.** Ein Satz sagt der Person, warum, und
sie kann ein anderes Foto schicken. Unkenntlich machen braucht ein Werkzeug, das wir noch nicht haben.

**J152 Soll die Pipeline Alternativtext und Auswahlliste liefern?** Ohne beides ist eine Bildstelle für blinde Menschen
unlösbar. Je Rätsel wären das ein neutraler Bildtext und fünf beschriebene Stellen, auf Deutsch und Englisch. (a) Ja,
als Pflicht, die 13 vorhandenen werden nachgeholt. (b) Rätsel ohne Liste zeigen und für Screenreader ausblenden.
**Empfehlung: a.** Bis dahin bleiben die 13 draußen.

**D46 Nutzerfotos und fertige Bilder.** Bist du einverstanden mit den zwei Buckets und dem Prüfer als Edge Function, die
als Einzige `ready` setzen darf? Alternative: Die Redaktion lädt fertige Dateien von Hand hoch, ohne Nutzerfotos.
**Empfehlung: Prüfer.** Er löst zugleich die Sperre in `guard_media` für Pipelinebilder. Dazu brauchen wir den Tarif des
Projekts und den Schritt „Dateien“ aus P105.

**D47 Bilder an veröffentlichten Fakten und die Auswertung `region`.** Darf `attach_fact_media` die Rollen `hero` und
`historical` nach der Veröffentlichung ergänzen, und passt `region` in `puzzle_solutions`? Alternative wäre eine neue
Faktversion je Bild. **Empfehlung: Ausnahme nur für diese zwei Rollen**, mit Beleg, wer wann was ergänzt hat. D4
(`hint_media`) wird damit gleich mit beantwortet.

**Quellen** (Dezember 2026): pub.dev und Quelltext `flutter/packages`, Supabase zu Preisen und Storage, Apple App Review
Guidelines 1.2, 5.1.1, 5.2, Google Play zu Foto- und Videoberechtigungen.
