# Highlights: Welche Orte sollen es sein?

Für Janek zum Ankreuzen, P133. Abgefragt am 24.12.2026.

**Was du tust:** Sag je Stadt „wie empfohlen“ oder nenn die Nummern, bei denen du es anders willst. Eine Stadt nach der
anderen reicht. Solange du nichts sagst, liefert die App keine Highlights aus, und das Feld „Highlights“ fehlt.

**Was ein Ja bewirkt:** Jede Geschichte, die höchstens 60 m neben dem Ort liegt, gilt als Highlight. Auch die über das Haus
nebenan. Deshalb steht bei großen Flächen ein Hinweis: Im Englischen Garten zählt nur, was nah an der Mitte liegt.

| Stadt | Vorschläge | davon empfohlen |
|---|---|---|
| München | 20 | 17 |
| Rom | 20 | 17 |
| Regensburg | 6 | 4 |
| Passau | 2 | 1 |
| Weimar | 13 | 12 |
| Piran | 3 | 2 |
| Göttingen | 3 | 3 |
| Bologna | 20 | 17 |
| Salzburg | 20 | 12 |
| Heidelberg | 11 | 6 |
| Nürnberg | 19 | 12 |
| Wien | 20 | 18 |

**In Passau und Piran bleibt das Feld wahrscheinlich weg.** Es erscheint ab drei freien Geschichten an bestätigten Orten, und
dort gibt es dafür kaum Orte mit genug Sprachen. Göttingen liegt mit drei Orten an der Grenze.

**Woher die Liste kommt:** Alles mit Koordinate in Wikidata bis 10 km um die Stadtmitte, sortiert nach der Zahl der
Wikipedia-Sprachen, mindestens acht, höchstens 20 je Stadt. Von Hand gestrichen ist, was kein Ort zum Ansehen ist: Gemeinden,
Stadtteile, Flüsse, Berge, Ereignisse, Hochschulen, Behörden, Bahnhöfe, Flughäfen und was nicht mehr steht. Was dabei
auffällt, steht unter jeder Stadt. Viele Sprachen heißt „weltweit bekannt“, nicht „schön“, darum die vielen Stadien. Die
Empfehlung ist mein Urteil und nicht gemessen.

Deine Antworten trägt Claude in `tool/highlights.js` ein und erzeugt die Liste neu
(`dart run tool/generate_curated_data.dart --only highlights.js`).

## München

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Allianz-Arena](https://www.wikidata.org/wiki/Q127429) | 78 | 9,8 | nein: Stadion am Stadtrand | |
| 2 | [Olympiastadion](https://www.wikidata.org/wiki/Q131610) | 55 | 4,5 | ja | |
| 3 | [Deutsches Museum](https://www.wikidata.org/wiki/Q131617) | 53 | 1,0 | ja | |
| 4 | [Schloss Nymphenburg](https://www.wikidata.org/wiki/Q131631) | 51 | 5,8 | ja | |
| 5 | [Alte Pinakothek](https://www.wikidata.org/wiki/Q154568) | 46 | 1,3 | ja | |
| 6 | [Frauenkirche](https://www.wikidata.org/wiki/Q167193) | 44 | 0,2 | ja | |
| 7 | [Englischer Garten](https://www.wikidata.org/wiki/Q260223) | 42 | 2,1 | ja (große Fläche, der Kreis trifft nur die Mitte) | |
| 8 | [Glyptothek](https://www.wikidata.org/wiki/Q162077) | 39 | 1,2 | ja | |
| 9 | [Marienplatz](https://www.wikidata.org/wiki/Q252648) | 39 | 0,0 | ja | |
| 10 | [Neue Pinakothek](https://www.wikidata.org/wiki/Q170152) | 36 | 1,4 | ja | |
| 11 | [Neues Rathaus](https://www.wikidata.org/wiki/Q152979) | 31 | 0,1 | ja | |
| 12 | [Residenz](https://www.wikidata.org/wiki/Q686548) | 29 | 0,5 | ja | |
| 13 | [BMW-Museum](https://www.wikidata.org/wiki/Q703212) | 27 | 4,5 | ja | |
| 14 | [BMW Welt](https://www.wikidata.org/wiki/Q699614) | 26 | 4,6 | ja | |
| 15 | [Theatinerkirche](https://www.wikidata.org/wiki/Q259799) | 25 | 0,5 | ja | |
| 16 | [BMW-Vierzylinder](https://www.wikidata.org/wiki/Q526963) | 25 | 4,5 | nein: Bürohaus, BMW Welt steht daneben | |
| 17 | [Theresienwiese](https://www.wikidata.org/wiki/Q700887) | 25 | 1,9 | nein: leere Fläche, die Bavaria steht daneben | |
| 18 | [Bavaria](https://www.wikidata.org/wiki/Q707669) | 23 | 2,3 | ja | |
| 19 | [Asamkirche](https://www.wikidata.org/wiki/Q152973) | 22 | 0,5 | ja | |
| 20 | [Pinakothek der Moderne](https://www.wikidata.org/wiki/Q250195) | 22 | 1,1 | ja | |

Knapp dahinter, zum Tauschen: Grünwalder Stadion (22), St. Michael (22), Feldherrnhalle (21), Bayerisches Nationalmuseum (21), Haus der Kunst (21), St. Peter (21), Siegestor (20), Odeonsplatz (20), Hofbräuhaus (19), Viktualienmarkt (19).

Nicht in der Liste: Bayerische Staatsbibliothek (Lesesäle), Braunes Haus (steht nicht mehr), Universitäten und Akademien.

## Rom

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Kolosseum](https://www.wikidata.org/wiki/Q10285) | 142 | 0,8 | ja | |
| 2 | [Petersdom](https://www.wikidata.org/wiki/Q12512) | 131 | 2,6 | ja | |
| 3 | [Sixtinische Kapelle](https://www.wikidata.org/wiki/Q2943) | 86 | 2,6 | ja | |
| 4 | [Pantheon](https://www.wikidata.org/wiki/Q99309) | 79 | 0,8 | ja | |
| 5 | [Olympiastadion](https://www.wikidata.org/wiki/Q159884) | 73 | 5,1 | nein: Stadion weit draußen | |
| 6 | [Forum Romanum](https://www.wikidata.org/wiki/Q180212) | 68 | 0,2 | ja | |
| 7 | [Kapitol](https://www.wikidata.org/wiki/Q34925) | 67 | 0,0 | ja | |
| 8 | [Trevi-Brunnen](https://www.wikidata.org/wiki/Q185382) | 66 | 0,9 | ja | |
| 9 | [Vatikanische Museen](https://www.wikidata.org/wiki/Q182955) | 64 | 2,8 | ja | |
| 10 | [Petersplatz](https://www.wikidata.org/wiki/Q83425) | 63 | 2,3 | ja | |
| 11 | [Lateranbasilika](https://www.wikidata.org/wiki/Q84090) | 61 | 2,1 | ja | |
| 12 | [Palatin](https://www.wikidata.org/wiki/Q200642) | 61 | 0,6 | ja (große Fläche, der Kreis trifft nur die Mitte) | |
| 13 | [Apostolischer Palast](https://www.wikidata.org/wiki/Q145093) | 59 | 2,5 | nein: nicht zu besichtigen, der Petersplatz liegt davor | |
| 14 | [Via Appia](https://www.wikidata.org/wiki/Q189417) | 59 | 7,1 | nein: lange Straße, der Kreis trifft nur einen Punkt | |
| 15 | [Engelsburg](https://www.wikidata.org/wiki/Q486382) | 56 | 1,8 | ja | |
| 16 | [Sankt Paul vor den Mauern](https://www.wikidata.org/wiki/Q231699) | 55 | 3,9 | ja | |
| 17 | [Santa Maria Maggiore](https://www.wikidata.org/wiki/Q186282) | 54 | 1,4 | ja | |
| 18 | [Trajanssäule](https://www.wikidata.org/wiki/Q192784) | 54 | 0,3 | ja | |
| 19 | [Circus Maximus](https://www.wikidata.org/wiki/Q207808) | 51 | 0,8 | ja (große Fläche, der Kreis trifft nur die Mitte) | |
| 20 | [Quirinalspalast](https://www.wikidata.org/wiki/Q223079) | 51 | 0,9 | ja | |

Knapp dahinter, zum Tauschen: Konstantinsbogen (48), Aurelianische Mauer (46), Kapitolinische Museen (45), Piazza Navona (45), Galleria Borghese (45), Trajansforum (44), Monumento a Vittorio Emanuele II (42), Titusbogen (42), Spanische Treppe (39).

Nicht in der Liste: Vatikanstadt (als Ganzes), Vatikanische Bibliothek (nicht zu besichtigen), die Hügel Aventin, Esquilin und Quirinal, Kunstwerke in Innenräumen.

## Regensburg

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Dom St. Peter](https://www.wikidata.org/wiki/Q280268) | 29 | 1,1 | ja | |
| 2 | [Steinerne Brücke](https://www.wikidata.org/wiki/Q695095) | 17 | 1,2 | ja | |
| 3 | [St. Emmeram](https://www.wikidata.org/wiki/Q260633) | 14 | 0,7 | ja | |
| 4 | [Jahnstadion](https://www.wikidata.org/wiki/Q641459) | 11 | 3,3 | nein: Fußballstadion am Stadtrand | |
| 5 | [Niedermünster](https://www.wikidata.org/wiki/Q457320) | 8 | 1,3 | ja | |
| 6 | [Obermünster](https://www.wikidata.org/wiki/Q458092) | 8 | 0,9 | nein: im Krieg zerstört, nur Reste | |

Nicht in der Liste: das alte Jahnstadion (durch das neue ersetzt), Stadtamhof (Stadtteil), Universität.

## Passau

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Dom St. Stephan](https://www.wikidata.org/wiki/Q267182) | 22 | 0,3 | ja | |
| 2 | [Dreiflüssestadion](https://www.wikidata.org/wiki/Q259573) | 9 | 3,0 | nein: Sportplatz außerhalb der Altstadt | |

Nicht in der Liste: Inn und Ilz, Universität, Bahnhof.

## Weimar

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [KZ Buchenwald](https://www.wikidata.org/wiki/Q152802) | 58 | 7,2 | nein: Gedenkort, passt nicht unter einen Stern | |
| 2 | [Herzogin Anna Amalia Bibliothek](https://www.wikidata.org/wiki/Q50711) | 19 | 0,3 | ja | |
| 3 | [Deutsches Nationaltheater](https://www.wikidata.org/wiki/Q600939) | 14 | 0,4 | ja | |
| 4 | [Haus Am Horn](https://www.wikidata.org/wiki/Q525226) | 12 | 1,1 | ja | |
| 5 | [Stadtschloss](https://www.wikidata.org/wiki/Q878253) | 12 | 0,2 | ja | |
| 6 | [Schloss Belvedere](https://www.wikidata.org/wiki/Q314123) | 11 | 3,9 | ja | |
| 7 | [Goethes Wohnhaus](https://www.wikidata.org/wiki/Q882721) | 10 | 0,4 | ja | |
| 8 | [Herderkirche](https://www.wikidata.org/wiki/Q1609658) | 10 | 0,0 | ja | |
| 9 | [Russisch-Orthodoxe Kapelle](https://www.wikidata.org/wiki/Q453884) | 8 | 1,0 | ja | |
| 10 | [Bauhaus-Museum](https://www.wikidata.org/wiki/Q811381) | 8 | 0,6 | ja | |
| 11 | [Nietzsche-Archiv](https://www.wikidata.org/wiki/Q870256) | 8 | 1,3 | ja | |
| 12 | [Goethe-Schiller-Denkmal](https://www.wikidata.org/wiki/Q1526907) | 8 | 0,3 | ja | |
| 13 | [Neues Museum](https://www.wikidata.org/wiki/Q1980351) | 8 | 0,6 | ja | |

Nicht in der Liste: Klassisches Weimar und Bauhaus-Stätten (viele Orte zugleich), Hochschulen, Bahnhof.

## Piran

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Salinen von Sečovlje](https://www.wikidata.org/wiki/Q1366155) | 15 | 5,7 | nein: weit vor der Stadt | |
| 2 | [Tartini-Platz](https://www.wikidata.org/wiki/Q3234894) | 15 | 0,2 | ja | |
| 3 | [Kirche St. Georg](https://www.wikidata.org/wiki/Q2913498) | 8 | 0,3 | ja | |

Nicht in der Liste: die Orte ringsum, Bucht von Piran, Flughafen, das Schiff „Rex“.

## Göttingen

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Sternwarte](https://www.wikidata.org/wiki/Q177848) | 9 | 0,8 | ja | |
| 2 | [Alter Botanischer Garten](https://www.wikidata.org/wiki/Q570148) | 8 | 0,5 | ja | |
| 3 | [Gänseliesel](https://www.wikidata.org/wiki/Q18624915) | 8 | 0,1 | ja | |

Nicht in der Liste: Universität, Bibliothek, Institute.

## Bologna

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Stadio Renato Dall’Ara](https://www.wikidata.org/wiki/Q757182) | 37 | 2,6 | nein: Fußballstadion | |
| 2 | [San Petronio](https://www.wikidata.org/wiki/Q810103) | 22 | 0,1 | ja | |
| 3 | [Neptunbrunnen](https://www.wikidata.org/wiki/Q994471) | 19 | 0,0 | ja | |
| 4 | [Piazza Maggiore](https://www.wikidata.org/wiki/Q634917) | 18 | 0,0 | ja | |
| 5 | [Observatorium San Vittore](https://www.wikidata.org/wiki/Q1265856) | 18 | 2,8 | nein: Sternwarte weit draußen | |
| 6 | [Madonna di San Luca](https://www.wikidata.org/wiki/Q2004104) | 18 | 3,9 | ja | |
| 7 | [Palazzo Re Enzo](https://www.wikidata.org/wiki/Q604770) | 17 | 0,1 | ja | |
| 8 | [Türme Garisenda und Asinelli](https://www.wikidata.org/wiki/Q1784259) | 17 | 0,3 | ja | |
| 9 | [Teatro Comunale](https://www.wikidata.org/wiki/Q2306368) | 17 | 0,7 | ja | |
| 10 | [Kathedrale San Pietro](https://www.wikidata.org/wiki/Q178699) | 16 | 0,2 | ja | |
| 11 | [San Domenico](https://www.wikidata.org/wiki/Q862602) | 16 | 0,5 | ja | |
| 12 | [Pinacoteca Nazionale](https://www.wikidata.org/wiki/Q1103550) | 16 | 1,0 | ja | |
| 13 | [Palazzo d’Accursio](https://www.wikidata.org/wiki/Q2267154) | 14 | 0,0 | ja | |
| 14 | [Palazzo del Podestà](https://www.wikidata.org/wiki/Q2006730) | 13 | 0,0 | ja | |
| 15 | [Santo Stefano](https://www.wikidata.org/wiki/Q810107) | 12 | 0,5 | ja | |
| 16 | [Palazzo dei Banchi](https://www.wikidata.org/wiki/Q1478440) | 12 | 0,1 | ja | |
| 17 | [Museo Civico Archeologico](https://www.wikidata.org/wiki/Q2358398) | 12 | 0,1 | ja | |
| 18 | [Piazza Santo Stefano](https://www.wikidata.org/wiki/Q2091949) | 11 | 0,5 | ja | |
| 19 | [San Giacomo Maggiore](https://www.wikidata.org/wiki/Q2446870) | 11 | 0,5 | ja | |
| 20 | [Unipol Arena](https://www.wikidata.org/wiki/Q2895248) | 11 | 7,6 | nein: Halle weit draußen | |

Knapp dahinter, zum Tauschen: Palazzo dei Notai (10), Palazzo dell’Archiginnasio (9).

Nicht in der Liste: die Arkaden (ziehen sich durch die ganze Stadt), der einzelne Asinelli-Turm (steckt in „Türme“), Universität, Bahnhof, Flughafen.

## Salzburg

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Red Bull Arena](https://www.wikidata.org/wiki/Q206135) | 40 | 3,9 | nein: Fußballstadion außerhalb | |
| 2 | [Festung Hohensalzburg](https://www.wikidata.org/wiki/Q679292) | 39 | 0,6 | ja | |
| 3 | [Dom](https://www.wikidata.org/wiki/Q258908) | 35 | 0,3 | ja | |
| 4 | [Schloss Mirabell](https://www.wikidata.org/wiki/Q688546) | 30 | 0,7 | ja | |
| 5 | [Schloss Hellbrunn](https://www.wikidata.org/wiki/Q115593) | 19 | 4,4 | ja | |
| 6 | [Salzburg Museum](https://www.wikidata.org/wiki/Q2215920) | 18 | 0,3 | ja | |
| 7 | [Stift Sankt Peter](https://www.wikidata.org/wiki/Q675735) | 17 | 0,3 | ja | |
| 8 | [Salzburgring](https://www.wikidata.org/wiki/Q700121) | 16 | 9,4 | nein: Rennstrecke | |
| 9 | [Mozarts Geburtshaus](https://www.wikidata.org/wiki/Q3327039) | 14 | 0,1 | ja | |
| 10 | [Getreidegasse](https://www.wikidata.org/wiki/Q688477) | 13 | 0,2 | ja | |
| 11 | [Schloss Kleßheim](https://www.wikidata.org/wiki/Q872639) | 13 | 4,5 | nein: weit draußen | |
| 12 | [Dreifaltigkeitskirche](https://www.wikidata.org/wiki/Q875584) | 12 | 0,3 | ja | |
| 13 | [Franziskanerkirche](https://www.wikidata.org/wiki/Q1450274) | 12 | 0,2 | ja | |
| 14 | [Schloss Anif](https://www.wikidata.org/wiki/Q874856) | 11 | 6,4 | nein: weit draußen | |
| 15 | [St. Peter Stiftskeller](https://www.wikidata.org/wiki/Q877651) | 11 | 0,3 | nein: Restaurant, das Stift ist schon dabei | |
| 16 | [Reißzug](https://www.wikidata.org/wiki/Q1303616) | 11 | 0,6 | nein: Lastenaufzug der Festung | |
| 17 | [Stift Nonnberg](https://www.wikidata.org/wiki/Q693876) | 10 | 0,7 | ja | |
| 18 | [Kollegienkirche](https://www.wikidata.org/wiki/Q1779328) | 10 | 0,2 | ja | |
| 19 | [Festungsbahn](https://www.wikidata.org/wiki/Q145986) | 9 | 0,5 | nein: die Festung ist schon dabei | |
| 20 | [Zoo Salzburg](https://www.wikidata.org/wiki/Q220080) | 9 | 5,0 | nein: weit draußen | |

Knapp dahinter, zum Tauschen: Haus für Mozart (9), Großes Festspielhaus (9), Residenzplatz (9), Schloss Leopoldskron (9), Salzburger Residenz (8), Museum der Moderne Salzburg (8).

Nicht in der Liste: die Altstadt (als Ganzes), Mönchsberg, Kapuzinerberg und Gaisberg, Lehener Stadion (abgerissen), Universitäten, Bahnhof.

## Heidelberg

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Heidelberger Schloss](https://www.wikidata.org/wiki/Q327265) | 39 | 1,5 | ja | |
| 2 | [Landessternwarte](https://www.wikidata.org/wiki/Q27115) | 32 | 2,2 | nein: auf dem Königstuhl, weit weg von der Altstadt | |
| 3 | [Schloss Schwetzingen](https://www.wikidata.org/wiki/Q702551) | 20 | 9,4 | nein: andere Stadt | |
| 4 | [Heiliggeistkirche](https://www.wikidata.org/wiki/Q574702) | 15 | 1,1 | ja | |
| 5 | [Alte Brücke](https://www.wikidata.org/wiki/Q435416) | 10 | 1,2 | ja | |
| 6 | [Hardtwaldstadion](https://www.wikidata.org/wiki/Q832650) | 10 | 9,2 | nein: Fußballstadion in Sandhausen | |
| 7 | [Philosophenweg](https://www.wikidata.org/wiki/Q897016) | 9 | 0,7 | ja (große Fläche, der Kreis trifft nur die Mitte) | |
| 8 | [Dokumentationszentrum Deutscher Sinti und Roma](https://www.wikidata.org/wiki/Q1235173) | 9 | 1,2 | nein: Gedenkort, passt nicht unter einen Stern | |
| 9 | [Abtei Neuburg](https://www.wikidata.org/wiki/Q334066) | 8 | 3,5 | ja | |
| 10 | [Kurpfälzisches Museum](https://www.wikidata.org/wiki/Q874724) | 8 | 0,6 | ja | |
| 11 | [Moschee im Schwetzinger Schlossgarten](https://www.wikidata.org/wiki/Q1948947) | 8 | 9,9 | nein: andere Stadt | |

Nicht in der Liste: Großes Fass (steht im Schloss), Königstuhl und Heiligenberg, Universität und Institute, Bahnhof.

## Nürnberg

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Max-Morlock-Stadion](https://www.wikidata.org/wiki/Q152599) | 42 | 4,6 | nein: Fußballstadion | |
| 2 | [Nürnberger Burg](https://www.wikidata.org/wiki/Q707396) | 32 | 0,5 | ja | |
| 3 | [Germanisches Nationalmuseum](https://www.wikidata.org/wiki/Q478695) | 25 | 0,6 | ja | |
| 4 | [Reichsparteitagsgelände](https://www.wikidata.org/wiki/Q819439) | 23 | 4,2 | nein: NS-Geschichte, passt nicht unter einen Stern | |
| 5 | [Sportpark Ronhof](https://www.wikidata.org/wiki/Q684301) | 22 | 6,7 | nein: Fußballstadion in Fürth | |
| 6 | [St. Sebald](https://www.wikidata.org/wiki/Q368576) | 19 | 0,2 | ja | |
| 7 | [Frauenkirche](https://www.wikidata.org/wiki/Q695069) | 18 | 0,1 | ja | |
| 8 | [Norisring](https://www.wikidata.org/wiki/Q702903) | 18 | 4,2 | nein: Rennstrecke | |
| 9 | [St. Lorenz](https://www.wikidata.org/wiki/Q707357) | 18 | 0,3 | ja | |
| 10 | [Albrecht-Dürer-Haus](https://www.wikidata.org/wiki/Q523148) | 16 | 0,5 | ja | |
| 11 | [Tiergarten](https://www.wikidata.org/wiki/Q686220) | 13 | 4,9 | nein: weit draußen | |
| 12 | [Justizpalast](https://www.wikidata.org/wiki/Q128652) | 11 | 2,2 | nein: NS-Geschichte, passt nicht unter einen Stern | |
| 13 | [Verkehrsmuseum](https://www.wikidata.org/wiki/Q458915) | 11 | 1,0 | ja | |
| 14 | [Staatstheater](https://www.wikidata.org/wiki/Q883512) | 11 | 0,9 | ja | |
| 15 | [Altes Rathaus](https://www.wikidata.org/wiki/Q461314) | 9 | 0,1 | ja | |
| 16 | [Schöner Brunnen](https://www.wikidata.org/wiki/Q519595) | 9 | 0,1 | ja | |
| 17 | [PSD Bank Nürnberg Arena](https://www.wikidata.org/wiki/Q460855) | 8 | 4,4 | nein: Veranstaltungshalle | |
| 18 | [Fleischbrücke](https://www.wikidata.org/wiki/Q833679) | 8 | 0,1 | ja | |
| 19 | [Heilig-Geist-Spital](https://www.wikidata.org/wiki/Q1225005) | 8 | 0,2 | ja | |

Nicht in der Liste: Stadtmauer und Ludwig-Donau-Main-Kanal (zu lang für einen Punkt), Deutsches Stadion (nie gebaut), Christkindlesmarkt, Bahnhöfe, Flughafen.

## Wien

| Nr. | Ort | Sprachen | km zur Mitte | Empfehlung | Dein Ja oder Nein |
|---|---|---|---|---|---|
| 1 | [Schloss Schönbrunn](https://www.wikidata.org/wiki/Q131330) | 65 | 5,2 | ja | |
| 2 | [Schloss Belvedere](https://www.wikidata.org/wiki/Q211818) | 61 | 1,8 | ja | |
| 3 | [Stephansdom](https://www.wikidata.org/wiki/Q5943) | 59 | 0,1 | ja | |
| 4 | [Hofburg](https://www.wikidata.org/wiki/Q46242) | 54 | 0,6 | ja | |
| 5 | [Staatsoper](https://www.wikidata.org/wiki/Q209937) | 53 | 0,6 | ja | |
| 6 | [Kunsthistorisches Museum](https://www.wikidata.org/wiki/Q95569) | 51 | 0,9 | ja | |
| 7 | [Ernst-Happel-Stadion](https://www.wikidata.org/wiki/Q185741) | 51 | 3,6 | nein: Fußballstadion | |
| 8 | [Albertina](https://www.wikidata.org/wiki/Q371908) | 46 | 0,5 | ja | |
| 9 | [Österreichische Nationalbibliothek](https://www.wikidata.org/wiki/Q304037) | 44 | 0,6 | ja | |
| 10 | [Burgtheater](https://www.wikidata.org/wiki/Q308720) | 42 | 0,9 | ja | |
| 11 | [Naturhistorisches Museum](https://www.wikidata.org/wiki/Q688704) | 41 | 1,0 | ja | |
| 12 | [Karlskirche](https://www.wikidata.org/wiki/Q408847) | 38 | 1,1 | ja | |
| 13 | [Stadthalle](https://www.wikidata.org/wiki/Q698140) | 37 | 3,0 | nein: Veranstaltungshalle | |
| 14 | [Rathaus](https://www.wikidata.org/wiki/Q686468) | 36 | 1,2 | ja | |
| 15 | [Tiergarten Schönbrunn](https://www.wikidata.org/wiki/Q752283) | 36 | 5,9 | ja | |
| 16 | [Hundertwasserhaus](https://www.wikidata.org/wiki/Q493126) | 35 | 1,6 | ja | |
| 17 | [Zentralfriedhof](https://www.wikidata.org/wiki/Q240744) | 34 | 8,0 | ja (große Fläche, der Kreis trifft nur die Mitte) | |
| 18 | [Prater](https://www.wikidata.org/wiki/Q264752) | 34 | 1,9 | ja (große Fläche, der Kreis trifft nur die Mitte) | |
| 19 | [Musikverein](https://www.wikidata.org/wiki/Q686720) | 33 | 0,9 | ja | |
| 20 | [Votivkirche](https://www.wikidata.org/wiki/Q254476) | 32 | 1,3 | ja | |

Knapp dahinter, zum Tauschen: Theater an der Wien (32), Kapuzinergruft (32), Galerie Belvedere (30), Heeresgeschichtliches Museum (28), Secession (27), Donauturm (27), Riesenrad (21).

Nicht in der Liste: Ringstraße und Donauinsel (zu lang für einen Punkt), Vindobona (das römische Lager), Hochschulen und Akademien, Bezirke, Bahnhöfe.
