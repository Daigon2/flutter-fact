# Fotos, Bildrätsel, Damals/Heute: Fälle und Tests

Gehört zu `nv1-fotos.md`, Stand 23.12.2026. Regeln und Zahlen stehen dort in 4 und 4d bis 4f, hier steht, was in
welcher Lage passiert und welcher Test es beweist.

## 1. Tests für Nachweis und Damals/Heute (F1 bis F3)

**F1, Naht: das Nachweis-Widget und die Fakt-Seite.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| N1 | CC BY-SA 4.0 mit Urheber, Lizenzlink, Quelle, Änderung | gezeigt | alles da, beide Links öffnen, kein „©“ |
| N2 | gemeinfrei ohne Urheber | gezeigt | „Urheber unbekannt“, „gemeinfrei“ |
| N3 | unbekannter Lizenztext | gezeigt | Text ohne Link, kein Fehler |
| N4 | Link lässt sich nicht öffnen | getippt | Satz mit der Adresse, wie bei den Stadtbildern |
| N5 | Nachweis verrät die Lösung, Rätsel offen | getippt | erst der Warnsatz, dann die Quelle |
| N6 | dasselbe, Rätsel gelöst | gezeigt | alles sofort |
| N7 | Titelbild ohne Unterschrift und ohne Rolle `historical` | Fakt-Seite offen | kein „Historisches Foto“, kein „© Wikimedia“ |

**F2, Naht: Fakt-Seite und Route, Ersatz hinter `ThenAndNowRepository`, Bilder aus dem Test.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| H1 | gesammelter Fakt mit Damals-Bild | Fakt-Seite offen | Knopf „Damals & Heute“, darunter „So sah es hier früher aus“ |
| H2 | kein Bild; Frage gescheitert; Schalter aus; Fakt nicht gesammelt | Fakt-Seite offen | je kein Knopf und keine Meldung |
| H3 | Adresse direkt geöffnet, Fakt nicht gesammelt oder ohne Bild | geladen | Fakt-Seite |
| H4 | Schalter aus | Adresse direkt geöffnet | Karte |
| H5 | nur Damals-Bild | geöffnet | Bild, Jahr, Bildtext, Nachweis, kein Griff |
| H6 | Heute-Bild zugeordnet | Griff auf 20 % gezogen | Vorhang bei 20 %, Zoom unverändert |
| H7 | Heute-Bild mit anderem Seitenverhältnis | geöffnet | gleicher Rahmen, nichts verzerrt |
| H8 | zugeordnetes Heute-Bild lädt nicht | geöffnet | Damals-Bild ohne Griff |
| H9 | Damals-Bild lädt nicht | „Nochmal“ getippt, Netz ist da | Bild erscheint; vorher Text und Nachweis lesbar |
| H10 | Querbild | „Drehen“ | Bild um 90° gedreht, Knöpfe bleiben erreichbar |
| H11 | Zoom 4 | Plus getippt, Doppeltipp | bleibt 4, zurück auf 1 |
| H12 | Screenreader | Griff erhöht | Schritt von 10 %, Alternativtext am Bild, Schließen erreichbar |
| H13 | 320 dp und Schrift 3,0, langer Bildtext | geöffnet | kein Überlauf, Bild mindestens 40 % hoch |
| H14 | Englisch | geöffnet | Jahr, Bildtext und Knöpfe englisch |
| H15 | Fakt wird archiviert, während die Ansicht offen ist | neu geladen | Ansicht bleibt bis zum Schließen, danach wie die Fakt-Seite |

**F3, Naht: `viewingGuide` und `deviceHeadingOf`, reine Funktionen. Die Anzeige einmal als Widget (V13, V14).**

| Nr. | Gegeben | Dann |
|---|---|---|
| V1 | 1000 m, 1001 m | `walk`, `far` |
| V2 | von außen 16 m und 15 m; von innen 25 m und 26 m | `walk`, am Standpunkt; am Standpunkt, `walk` |
| V3 | Abweichung 16° und 15°; vorher passend 20° und 21° | `turn`, `aligned`; `aligned`, `turn` |
| V4 | Soll 350°, Ist 5° und umgekehrt | 15°, `aligned`, einmal je Richtung |
| V5 | Soll 90°, Ist 0° und 180° | nach rechts, nach links |
| V6 | Abweichung genau 180° | nach rechts, immer gleich |
| V7 | am Standpunkt, 0,7 m/s, 0,8 m/s, unbekannt | `turn`, `hold`, `turn` |
| V8 | 40 m weg, 1,4 m/s | `walk`, nie `hold` |
| V9 | Genauigkeit 30 m und 31 m; Ortung 60 und 61 Sekunden alt | gilt, `unknown` |
| V10 | Uhr zurückgestellt, Ortung aus der Zukunft | gilt |
| V11 | kein Kompass | am Standpunkt „Schau nach Nordosten“ |
| V12 | alle 45°, Handy um 0, 30, 60, 80, 90 und 100° gekippt, dazu gerade oder 10 und 20° schief; Handy auf der langen Seite | gerade genau, flach wie bisher, schief höchstens 15° daneben; keine Richtung |
| V13 | Zugriff während der Ansicht entzogen; App im Hintergrund | kein Pfeil; Kompass hört auf und läuft danach weiter |
| V14 | zweimal hintereinander `aligned` | eine Ansage, Haken und Text neben der Farbe |

## 2. Handlung mal Lage
„Wie sonst“ heißt: Die Lage ändert hier nichts. Nummern verweisen auf die Tests. Wo etwas nicht vorkommen kann, steht der Grund.

| Lage | Damals/Heute, Nachweis | Bildrätsel lösen | Foto wählen, zuschneiden | Abschicken, warten | Veröffentlicht, entfernen |
|---|---|---|---|---|---|
| **Person:** Gast | wie sonst, wenn gesammelt (H2) | sehen ja, antworten nur mit Konto wie jedes Rätsel | geht nicht, der Creator verlangt ein Konto | geht nicht | sieht Fotos, melden nur mit Konto, sonst Support-Adresse (E5) |
| neues Konto | wie sonst | wie sonst | erst ab fünf Geschichten, wie der Creator | wie sonst | wie sonst |
| blockiert jemanden | Bilder der Redaktion bleiben | wie sonst | wie sonst | wie sonst | Geschichte samt Foto verschwindet (G9) |
| Konto gelöscht | wie Gast | Versuche werden gelöscht (P105) | Datei am Gerät weg (C4) | Eingang gelöscht (D9) | Foto weg, Geschichte bleibt ohne Namen (D9, J150) |
| Redaktion | wie sonst | wie sonst | wie sonst | prüft Foto und Text getrennt (E1) | stellt wieder her oder entfernt (E4) |
| minderjährig | wie sonst | wie sonst | Konten erst ab 16 (J69) | Menschen auf dem Bild werden abgelehnt (J151) | Meldung blendet sofort aus (D7) |
| **Gerät:** App beendet | beginnt neu auf der Fakt-Seite | gewählte Stelle weg, kein Versuch verbraucht (I4) | Bild kommt zurück (C3) | weiter beim offenen Schritt (U3) | wie sonst |
| Hintergrund | Kompass ruht (V13) | bleibt | Kamera ist selbst eine andere App, das Bild kommt an | Hochladen darf abbrechen, dann U3 | wie sonst |
| Drehen | nur das Bild dreht (H10) | geht nicht, Hochformat | Viertel-Drehung per Knopf (Q5) | wie sonst | wie sonst |
| Uhr falsch | Ortung aus der Zukunft gilt (V10) | Sperre rechnet der Server | wie sonst | Fristen rechnet der Server | wie sonst |
| Speicher voll | wie sonst | wie sonst | Satz, Text der Geschichte bleibt (C6) | wie sonst | wie sonst |
| alte App-Version | sieht keinen Knopf | bekommt das Rätsel nicht geliefert (G1) | kennt kein Foto | sieht nur den Stand der Geschichte | sieht das Bild als Titelbild |
| zweites Gerät | wie sonst | Versuche zählen je Konto (G4) | Entwurf liegt je Gerät | Stand kommt vom Server (U7) | wie sonst |
| 320 dp, Schrift 3,0 | H13 | Bild behält 40 % der Höhe, Knöpfe scrollen (I9) | Knöpfe statt Ziehen erreichbar (C8) | wie sonst | wie sonst |
| Screenreader | Vorhang als Regler (H12) | Liste, ein Versuch (R5) | Zuschnitt mit Knöpfen, Ansage der Größe (C8) | Stand als Text | Alternativtext Pflicht (E2) |
| weniger Bewegung | Zoom ohne Übergang | ebenso | ebenso | wie sonst | wie sonst |
| Dunkel | Bilder unverändert, Farben aus den Marken | ebenso, Ring mit hellem und dunklem Rand | ebenso | ebenso | ebenso |
| **Netz:** von Anfang an keins | kein Knopf (H2) | kein Bild, kein Versuch (I2) | geht ohne Netz (C1) | „Später abschicken“ (U1) | alte Ansicht aus dem Zwischenspeicher, wenn da |
| reißt mittendrin ab | geladenes Bild bleibt (H9) | Antwort wartet auf „Nochmal“ mit gleicher Kennung (I3) | geht weiter | weiter beim offenen Schritt (U3) | Entfernen meldet Fehlschlag |
| langsam | erst die kleine Fassung | Bild lädt sichtbar, Knopf wartet (I2) | wie sonst | Fortschritt, Abbrechen geht (U4) | wie sonst |
| Antwort nach dem Schreiben verloren | schreibt nichts | derselbe Beleg, kein zweiter Versuch (I3) | schreibt nichts | derselbe Beleg, kein zweites Bild (U2) | derselbe Beleg |
| Server lehnt ab, Wartung | kein Knopf (H2) | Satz, kein Versuch | wie sonst | Grund und zwei Wege, nie still (U5) | Satz, Stand bleibt |
| **Ort:** verweigert, entzogen, ungenau | kein Pfeil, nie eine Abfrage (V9, V13) | egal, Bildrätsel brauchen keinen Ort | egal, der Ort der Geschichte ist eigens gewählt | ebenso | ebenso |
| springt, gefälscht, weit weg | Pfeil springt mit, kein Gewinn (V1) | bringt nichts | GPS in der Datei wird entfernt (Q1) | Server prüft noch einmal (D4) | Bild ohne Metadaten (D4) |
| **Daten:** kein Bild | kein Knopf (H2) | Rätsel wird nicht geliefert (G2) | ohne Foto weiter (C2) | wie heute | Geschichte ohne Bild |
| eins | H5 | wie sonst | ersetzt das alte, dessen Datei wird gelöscht (C5) | wie sonst | wie sonst |
| sehr viele | höchstens eins von damals (G7) | ein Rätsel nach dem anderen | eins je Geschichte | zehn Uploads am Tag (D3) | Redaktionsbild geht vor (G8) |
| inzwischen archiviert | Ansicht bleibt bis zum Schließen (H15) | neue Fassung oder weg: Satz, kein Versuch (I5) | wie sonst | Geschichte zurückgezogen: Foto weg (D6) | Foto verschwindet mit dem Fakt |
| inzwischen geändert | wie sonst | alte Fassung wird abgelehnt wie bei jedem Rätsel (I5) | wie sonst | überarbeitet: Foto wandert mit (D8) | wie sonst |
| Übersetzung fehlt | Bild erscheint erst, wenn alle Texte da sind (E2) | nicht in dieser Sprache | wie sonst | wie sonst | ohne Alternativtext keine Freigabe (E2) |
| sehr langer Text | scrollt unter dem Bild (H13) | scrollt unter dem Bild (I9) | wie sonst | Grund der Redaktion scrollt | wie sonst |
| Bild kaputt oder nicht lesbar | „Nochmal“ (H9) | „Nochmal“, Rätsel offen (I2) | Satz, altes Bild bleibt (Q4) | 22023, anderes Foto (U5) | Prüfer meldet an die Redaktion (D5) |
| **Zeit:** zweimal schnell getippt | eine Ansicht | ein Versuch (I3) | eine Auswahl offen | ein Versand (U2) | ein Vorgang |
| falsche Reihenfolge | wie sonst | erst Bild, dann Antwort (I2) | wie sonst | Freigabe vor dem Text bleibt unsichtbar (E3) | wie sonst |
| Frist vorbei | gibt keine | nach 24 Stunden wieder frei, Weg neu wählbar (G4) | Entwurf hat keine Frist | Reservierung neu (U6), Eingang gelöscht (D6) | wie sonst |
| Mitternacht, Zeitzone | wie sonst | 24 Stunden ab dem Versuch | wie sonst | 24 Stunden gleitend | wie sonst |
| **Missbrauch:** Coins sammeln | bringt nichts | einmal je Rätsel, Raten höchstens 28 % (G3) | bringt nichts | bringt nichts | bringt nichts |
| veränderte App | wie sonst | Server zählt Versuche und Weg (G4) | wie sonst | Server prüft Typ, Maße, Prüfsumme (D4) | wie sonst |
| fremde Kennung | wie sonst | wie jedes Rätsel | wie sonst | 42501 (D1) | 42501 (D1) |
| Spam, Anstößiges | nur Redaktionsbilder | nur Redaktionsbilder | wie sonst | Tagesgrenze, Prüfung vor allem anderen (D3) | falsche Meldung blendet nur einmal aus (D7) |
| Abschöpfen | Bilder sind frei lizenziert | Fläche steht nie in der Antwort (G2) | wie sonst | Eingang nur für die Redaktion (D2) | Bilder öffentlich, Pfade sagen nichts |
| **Leben:** Abbruch bei jedem Schritt | Schließen geht immer | kein Versuch ohne „Hier ist es“ (I4) | altes Bild bleibt (C5) | Abbrechen lässt den Entwurf ganz (U4) | Rückfrage beim Entfernen |
| meldet sich mittendrin an | wie sonst | danach zurück zum Rätsel | geht nicht, Konto ist Pflicht | geht nicht | wie sonst |
| meldet sich mittendrin ab | wie sonst | wie Gast | Foto und Entwurf weg (C4) | Hochladen bricht ab, Reservierung verfällt (D6) | wie Gast |
| Schalter aus, Daten da | kein Knopf, Adresse führt zur Karte (H4) | nicht geliefert, Versuche bleiben | Karte fehlt, Entwurf mit Foto fragt (C7) | Stand bleibt lesbar | veröffentlichte Fotos bleiben sichtbar |

## 3. Tests für F4 bis F13
**F4, Naht: Rätselansicht und `PuzzleRepository` (Ersatz).**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| I1 | Bildrätsel mit Auswahl, mit Wort, mit Zahl | geöffnet | Bild oben mit Alternativtext und kurzem Nachweis, darunter die gewohnte Antwort |
| I2 | Bild lädt noch; lädt nicht; kein Netz | geöffnet | Antwortknopf ruht; „Nochmal“; Versuche unverändert |
| I3 | Antwort gesendet, Verbindung weg; doppelt getippt | „Nochmal“ | gleiche Kennung, ein Versuch |
| I4 | Stelle gewählt, nicht bestätigt | geschlossen, neu geöffnet | kein Versuch, keine Auswahl |
| I5 | Rätsel hat inzwischen eine neue Fassung | geantwortet | Satz und neu laden, kein Versuch |
| I6 | Server liefert unbekannte Antwortart | geladen | das Rätsel erscheint nicht, nie ein leeres Textfeld |
| I7 | Quelle verrät die Lösung | gelöst; später noch einmal geöffnet | voller Nachweis, Erklärung; „schon gelöst“ |
| I8 | Schalter aus | Fakt geöffnet | nur Rätsel ohne Bild, keine Anfrage nach Bildrätseln |
| I9 | 320 dp, Schrift 3,0, lange Frage | geöffnet | Bild mindestens 40 % hoch und ganz unter der Kopfzeile zu sehen, alles erreichbar |
| I10 | Bildschirmleser, Bild lädt nicht | geantwortet | geht, die Beschreibung zählt |
| I11 | ohne Sehen nicht lösbar | geöffnet | der Bildschirmleser sagt es vor der ersten Antwort |
| I12 | nur die Bildrätsel laden nicht | Akte geöffnet | die anderen Rätsel stehen da |

**F5, Naht: Umrechnung als reine Funktion (R1 bis R3), sonst Ansicht mit Ersatz.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| R1 | Bild 1600 × 1200, 320 dp breit, kein Zoom | Tipp bei 160, 60 | 500; 250 |
| R2 | dasselbe, Zoom 2 um die Mitte; Bild mit Rand oben | Tipp in die Mitte, in die Ecke, in den Rand | 500; 500, die Ecke 250; 250, nichts |
| R3 | jede Ecke des Bildes | Tipp | 0 und 1000, nie −1 oder 1001 |
| R4 | Finger 17 dp und 18 dp bewegt | losgelassen | Ring gesetzt; Bild verschoben |
| R5 | Liste gewählt und bestätigt | falsch | gesperrt, Tippen nicht mehr angeboten |
| R6 | zwei Versuche frei | einmal falsch getippt | zweiter Versuch, Liste nicht mehr angeboten |
| R7 | Stelle gewählt | richtig beantwortet | Fläche und Erklärung sichtbar, Farbe nicht das einzige Zeichen |
| R8 | Server sagt 55000, weil der andere Weg schon gewählt ist | geantwortet | Satz, die Ansicht wechselt auf den gewählten Weg |
| R9 | Bildschirmleser | geöffnet | gleich die Liste, mit dem Satz über den einen Versuch |
| R10 | Stelle bestätigt, Antwort verloren, geschlossen | geöffnet, „Hier ist es“ | dieselbe Stelle, gleiche Kennung, ein Versuch |
| R11 | Stelle oder Listenwahl gesetzt | Weg gewechselt | nichts gewählt, nichts gesendet |
| R12 | zwei Finger, Finger neben dem Bild, Bild nicht geladen, Gast | angetippt | keine Stelle |
| R13 | einmal falsch getippt | 24 Stunden später geöffnet | die Liste ist wieder da |

I1 bis I12 und R1 bis R13 sind gebaut (23.12.2026): `test/features/puzzles/presentation/picture_puzzle_test.dart`,
`spot_puzzle_test.dart`, `picture_point_test.dart` und `test/features/puzzles/data/supabase_puzzle_repository_test.dart`.

**F6, Naht: `PhotoPreparer` mit echten Testdateien (selbst gemacht, ohne echten Ort), `PhotoSource` als Ersatz.**
Q1: JPEG mit GPS, Kameraname und Vorschaubild: im Ergebnis nichts davon. Q2: jede der acht EXIF-Drehungen steht richtig. Q3: 8000 × 6000
ergibt 1600 × 1200 und höchstens 2 MB, auch bei Bildrauschen. Q4: leere Datei, Text mit Endung `jpg`, halbes JPEG: `unreadable`, das
alte Bild bleibt. Q5: viermal gedreht ist wie am Anfang. Q6: Zuschnitt endet bei 600 px, Bild mit 599 px kurzer Seite wird abgelehnt,
600 geht. Q7: `cancelled` ist kein Fehler, `deniedForever` bietet die Einstellungen an. Q8: Nur `lib/services/photos/` kennt `image_picker`,
im Manifest steht kein `CAMERA`.

**F7, Naht: Creator-Seite, `CreatorDraftStore` und Dateiordner als Ersatz.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| C1 | kein Netz | Foto gewählt, zugeschnitten, bestätigt | Vorschau zeigt es, Entwurf hält es über einen Neustart |
| C2 | kein Foto; Foto ohne Haken | weiter | geht; geht nicht, Satz am Haken |
| C3 | Android hat die App während der Kamera beendet | Start | derselbe Entwurf mit dem Bild; kein Entwurf mehr: Bild verworfen |
| C4 | Entwurf mit Foto | abgemeldet; Konto gelöscht | Datei und Entwurf weg |
| C5 | Foto A gewählt | B gewählt und zugeschnitten; B abgebrochen | A gelöscht, Haken leer; A bleibt samt Haken |
| C6 | Schreiben scheitert (Speicher voll) | Foto bestätigt | Satz, Text bleibt, ohne Foto weiter geht |
| C7 | Entwurf mit Foto, Schalter jetzt aus | abgeschickt | Frage „Ohne Foto abschicken“, nie still |
| C8 | Screenreader, 320 dp, Schrift 3,0 | Zuschnitt | jede Handlung per Knopf, Ansage danach |
| C9 | Datei ohne Entwurf im Ordner; Datei eines offenen Versands | Start | gelöscht; bleibt |

**F8, Naht: `SubmissionPhotoRepository` gegen einen Ersatz-Server, der an jeder Stelle abbricht.**

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| U1 | kein Netz | abgeschickt | „Später abschicken“, nichts verloren |
| U2 | Antwort verloren nach Speichern, Reservieren, Bestätigen, Einreichen | wiederholt | je genau eine Geschichte und ein Foto |
| U3 | App beendet nach jedem der fünf Schritte | gestartet | weiter beim nächsten offenen Schritt |
| U4 | Hochladen bei 50 % | abgebrochen | Entwurf ganz, nichts eingereicht |
| U5 | Foto unterwegs | Server antwortet 22023, 42501, 54000 | Satz mit Grund, „Anderes Foto“ und „Ohne Foto abschicken“; bei 54000 auch „Morgen“ |
| U6 | Reservierung 24 Stunden alt | fortgesetzt | neue Reservierung, Geschichte dieselbe |
| U7 | jeder Zustand aus 4f, dazu ein unbekannter | „Meine Geschichten“ | eigener Satz; unbekannt: „Foto wird geprüft“ |

**F9, pgTAP, dazu der Prüfer gegen echte Dateien.** D1: fremde Einreichung, fremdes Foto, Gast, geschlossenes Konto: 42501 bei jeder
Funktion. D2: Eingang liest nur die Redaktion, auch nicht `anon` mit erratenem Pfad. D3: zehnte und elfte Reservierung in 24 Stunden,
Wiederholung mit gleicher Kennung zählt nicht. D4: PNG mit Endung `jpg`, falsche Prüfsumme, 2 MB und ein Byte mehr, Bild mit GPS: abgelehnt
oder ohne Metadaten veröffentlicht. D5: Prüfer scheitert dreimal: Eintrag für die Redaktion, nichts öffentlich. D6: Einreichung
zurückgezogen, Reservierung und Ablehnung abgelaufen: Dateien weg, Geschichte unberührt. D7: Meldung mit „Ich bin auf dem Bild“ blendet
aus, mit „Spam“ nicht; nach Wiederherstellung blendet keine zweite mehr aus; wer schon die Geschichte gemeldet hat, kann das Foto trotzdem
melden. D8: Foto wandert zur neuen Fassung, nicht zu fremden, nicht nach Ablehnung des Fotos. D9: Kontolöschung nach jedem Schritt
abgebrochen und wiederholt: Eingang und beide Fassungen weg, `deleteUser` geht. D10: zwei Konten, dieselbe Datei: zwei Bilder, eins gelöscht,
das andere bleibt.

**F10, pgTAP.** G1: `get_fact_puzzles` und `puzzle_fit` enthalten kein Bildrätsel. G2: `get_fact_picture_puzzles` nennt keine Fläche, keine
richtige Kennung und nichts ohne fertiges Bild. G3: Punkt innen, genau auf dem Rand, ein Promille daneben, im Quer- und Hochbild; Fläche mit
0,9 %, 1 %, 15 % und 15,1 %; 2, 3, 40 und 41 Ecken; Kreuzung; vier und fünf Listeneinträge. G4: Tipp, Tipp, Liste: 55000. Liste, Tipp: 55000.
Nach 24 Stunden wieder frei. Gleiches in `get_my_puzzle_progress`. G5: `"412;655"` gilt, `"412,655"`, `"-1;5"`, `"1001;5"`, leer: 22023 ohne
Versuch. G6: `attach_fact_media` nur `hero` und `historical`, nur Redaktion, nur fertige Bilder, Beleg im Protokoll. G7: zweites Damals-Bild
abgelehnt, Heute-Bild ohne Damals-Bild abgelehnt. G8: Redaktionsbild vor Nutzerfoto. G9: Fakt einer blockierten Person liefert keine Bilder.
G10: Nur einer der drei Standpunkt-Werte gesetzt: abgelehnt.

**F11, Vertrag und Ansicht.** E1: Text ja, Foto nein, Text nein, beides, je mit Grund. E2: Alternativtext fehlt in einer Sprache: keine
Freigabe. E3: Foto zuerst frei: unsichtbar bis zum Text. E4: ausgeblendetes Foto wiederhergestellt oder entfernt. E5: Gast tippt „Melden“:
Anmelden oder Support-Adresse. E6: zwei Leute entscheiden gleichzeitig: der zweite bekommt 40001 und den neuen Stand.

**F14, Kopf der Geschichte und Meldeblatt.** A1: Bild der Redaktion vor Nutzerfoto vor Stadtbild vor Farbband. A2: Name nur vom Server,
sonst „Foto aus der Community“. A3: Vorlesetext in der Sprache der App. A4: Blatt steht vor, während und nach dem Laden an derselben
Stelle, auch bei Schrift 3,0. A5: offline, Datei weg oder kaputt: bisheriges Bild, keine Meldung. A6: Server ohne die Funktion: eine
Anfrage bis zum nächsten Start. A7: dringend gemeldet, auch mit weggewischtem Blatt oder verlorener Antwort: Foto weg, Geschichte bleibt.
A8: Kontowechsel und Block: erst die neue Antwort zählt. A9: Schalter aus: keine Anfrage, derselbe Kopf.

**F12, Kommandozeile mit erfundenen Dateien.** W1 bis W8, jeweils abgelehnt mit Grund und Dateinamen: Ausschnitt fehlt, Toleranz fehlt, Fläche
zu groß, Alternativtext fehlt, Liste unter fünf, Lizenz ohne Bearbeitung oder nur für die USA gemeinfrei, Standpunkt auf der Fahrbahn,
Fotoaufgabe. W9: zweimal eingespielt ergibt ein Bild. W10: abgebrochen und wiederholt ergibt denselben Stand.

**F13.** X1: Datenschutztext, Bedingungen und Apple-Datenliste nennen Fotos, Zweck, Fristen, Meldeweg, auf Deutsch und Englisch. X2: „Kein Foto im
Creator“ steht nirgends mehr. X3: Der Schalter `creator-photo` geht erst an, wenn X1 und X2 erfüllt sind.

## 4. Nur von Hand zu prüfen
Echtes Handy, wenn nichts anderes dasteht.

1. HEIC und 48-Megapixel-Bild auf einem iPhone und einem Android-Gerät: richtig gedreht, kein Absturz, kein GPS in der hochgeladenen Datei.
2. Android mit „Aktivitäten nicht behalten“: Kamera auf, Bild machen, die App kommt mit dem Bild zurück.
3. iOS: Kamera ablehnen, Satz lesen, in den Einstellungen erlauben, zurück.
4. Kompass im Freien: Handy flach und aufrecht, gegen einen Kompass verglichen. Beide zeigen dieselbe Richtung auf 15° genau. Dazu flach und hochgehalten nach
   Norden, Osten, Süden und Westen, einmal Android und einmal iPhone: Nur so zeigt sich, ob die Achsen des Sensors so liegen
   wie angenommen. Dreht sich die Karte mit? Bis zum 23.12. war der Kompass in der App gar nicht angeschlossen (E-425).
5. Damals/Heute an einem echten Standpunkt: Der Rahmen wird grün und flackert nicht.
6. Bildstelle auf einem kleinen Handy: zehn Versuche von drei Personen, wie oft trifft der gewollte Punkt?
7. TalkBack und VoiceOver: Vorhang, Liste, Zuschnitt.
8. Nach dem Entfernen: Wie lange liefert der Zwischenspeicher von Supabase das Bild noch aus? Vorgabe höchstens eine Stunde.
9. Emulator: Schrift 3,0 und 320 dp für jede neue Ansicht.

## 5. Grillrunden
**Runde 1.** *Janek:* Mein Foto wurde abgelehnt, ist die Geschichte jetzt auch weg? Nein, getrennte Entscheidung, das Foto wandert nur bei
Textfehlern mit. *Schummler:* zwei Tipps, dann die Liste. Bisher möglich, jetzt zählt der Server den Weg. *Eltern:* Eine Meldung nach
der Geschichtsmeldung verpuffte, jetzt eigenes Ziel. *Datenschutz:* Sicherung ins Google-Konto, Dateien ohne Entwurf, geteilte Dateien.
*Dairen:* Fertige Bilder ließen sich nie löschen (4f). *Store:* Melden und Blockieren gelten auch fürs Bild, kein Zugriff auf die Mediathek.
**Runde 2.** Zwei neue Fragen: alte App-Versionen (4e) und Fotoaufgabe ohne Paket (gestrichen). **Runde 3.** Nichts Neues.
