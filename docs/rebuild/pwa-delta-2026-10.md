# PWA-Delta seit der Paritäts-Spec (Stand 15.12.2026)

Verglichen wurde `git log --since=2026-07-23 -- 02_Frontend/app` im Lese-Repo
mit `docs/rebuild/steps.md`, `docs/rebuild/queue.md` und Dairens Migrationen
unter `supabase/migrations/`. Seit dem 23.07.2026 gibt es 160 Commits auf dem
Pfad, 127 davon ohne Merge. Alle liegen zwischen dem 17.10. und dem 25.10.2026,
dazwischen war die PWA unverändert. 24 Commits betreffen nur die Umfrage-Seite
(`umfrage/`, eigene Seite per WhatsApp-Link, schreibt in `umfrage_antworten`);
sie gehört nicht zur App und bleibt hier außen vor. 27 tragen das Präfix
`(rallye)`, 12 das Präfix `(daily)`, der Rest verteilt sich auf Karte, Avatar,
Kiosk, Reisebuch, Profil, Rundgang und Fehlerbehebungen.

Gelesen wurden die vollständigen Commit-Texte aller 127 Commits. Diffs nur
gezielt (`bd9b798` Levelkurve, `daf6dc0` Dateiliste, `screen-map.jsx` für den
ORS-Schlüssel). Was in der Tabelle als „nicht geprüft" steht, ist nur aus dem
Commit-Text abgeleitet.

**Vorweg ein Befund, der alle Zeilen unter A betrifft:** Die gebauten Schritte
folgen dem Stand vor Oktober. Beispiele: `skyFallZoom = 16.5` in
`lib/features/discovery/presentation/map_camera_intents.dart` (PWA heute 17,4),
neun Tutorial-Schritte in `lib/app/onboarding/tour_steps.dart` (PWA heute
vier). Ausnahme ist P09a: `lib/features/progression/domain/level.dart` hat die
neue, flachere Levelkurve aus `bd9b798` schon übernommen.

Klassen: **A** ändert einen gebauten oder geplanten Schritt, **B** neu und
plausibel für v1, **C** neu und nach E3 nicht in v1, **D** braucht eine
Entscheidung von Janek oder Dairen.

## A: ändert gebaute oder geplante Schritte

| Feature | PWA-Commits | Was es tut | Betrifft Schritt/Paket | Server nötig? Schema vorhanden? |
|---|---|---|---|---|
| Sammelradius 50 m, Teaser statt Titel | `03959e1`, `a18fecf`, `35d734b` | Ballon antippen zeigt nur Kategorie, Entfernung und einen Hook; unter 50 m heißt der Knopf „Einsammeln", weiter weg „Weg zeigen"; ein gesammelter Teaser-Fakt wird freigegeben. | 16, 19, 20; 50 m schon über E2 und P08b | `collect_fact` prüft 50 m, vorhanden. **Ein Hook-Feld fehlt**: `app.fact_texts` hat `title`, `body`, `place`, `caption` usw., aber keinen Teaser oder Hook. |
| Ehrliche Sammel- und Münzlogik | `18e043c`, `d555f66`, `d7474cf`, `57beb1c` | Münzflug nur bei echtem Sammeln, Beträge aus einer Quelle, keine Gratis-Münzen bei jedem Start für Fakten, die es in der DB nicht mehr gibt (Fehler 23503 beim Abgleich). | 17, 20, 22; P08c, P09b | Ja. `collect_fact` und `record_offline_collection` vorhanden. `57beb1c` ist ein Testfall für P09b: lokal gesammelter, serverseitig gelöschter Fakt darf nichts gutschreiben. |
| Akte öffnet sich nur beim Ankommen | `68566b7`, `d555f66` | Fakten poppen nur beim Ankommen auf, nicht beim App-Start und nicht als Kette am selben Fleck; nur wenn sichtbar, ohne laufende Jagd und im Schritttempo. | 20 (`fact_auto_collect.dart`) | Nein. |
| Fakten-Karte unten einklappbar | `7f8bb85`, `f6264f0`, `3f95994`, `55b3755`, `70314b3` | Die Karte „Nächster Fakt" klappt zu einem Knopf mit Ballonkopf und Entfernung ein, startet eingeklappt, die Kopfzeile zeigt nur die übersetzte Kategorie. | 19, 20. Eine Nächster-Fakt-Karte habe ich in `lib/` nicht gefunden (nicht abschließend geprüft). | Nein. |
| Kamera: Zoom 17,4, Folgen/Frei/Übersicht, Norden oben | `7e9be61`, `a93995f`, `168abf0`, `89921fd`, `cd5b640`, `b22338b` | Start und „zurück zu mir" auf Zoom 17,4; Kompass-Knopf wechselt zwischen zurück zu mir, Norden oben und Mitdrehen (Wahl je Gerät); GPS reißt die Karte nicht mehr nach 12 m zurück; Start mit Norden oben. | 13, 14 | Nein. |
| Avatar auf der Karte | `29882d3`, `91459e0`, `b54d859`, `5b60ae8`, `7b63092`, `1d38606`, `7e9be61`, `cd5b640`, `168abf0`, `5e06a2f`, `3c92372` | Gedämpftes Wachsen mit dem Zoom, liegt vor den Pins, kein Entfernungsschild mehr, oranger Lichtkegel für die echte Blickrichtung, jubelt beim Sammeln und beim Antippen, winkt richtig, fällt beim Tabwechsel nicht erneut vom Himmel. | 18 | Nein. |
| Neue Spielfigur „Großkopf-Entdecker" | `8631979` | Neues 3D-Modell mit großem Kopf, Hut, Weste, Rucksack mit FACT-Nadel; Stadt-Aufnäher für Städte mit 10+ Geschichten. Die Figurenentwürfe liegen in `06_Planung/avatar-studio.html`, nicht in der App. | 18 (Modell in `tourist-character.js`) | Nein. Aufnäher braucht Zählung je Stadt, aus `collected_facts` ableitbar (nicht geprüft). |
| Tutorial neu | `f1265cf`, `7ec853f`, `35d734b`, `178702c` | Vier Schritte mit Spotlight statt sechs bzw. neun, startet erst nach dem Sky-Fall, nur für Neulinge auf dem Gerät; Schritt 3 zeigt auf den Rundgang-Knopf (siehe D). | 11 | Nein. |
| Startbildschirm und App-Icon | `f1265cf`, `16170b2`, `3744b99`, `316af1c` | Splash ohne weißen Frame und ohne Blinken, Zahlen aus den Daten, App-Icon und Münze mit „!" statt altem F-Pin. Babel-, CDN- und Service-Worker-Teile sind webspezifisch. | 7, 3 (Icons) | Nein. |
| Tab-Leiste und Modi | `d6ab624`, `286b4ab`, `511d0d7`, `38a5ae3`, `5e06a2f`, `a9c11a7` | Tabs Karte, Reisebuch, Spielen, Profil; Modi Entdecken und Rundgang; Glas-Leiste mit gleitender Linse; Überblenden beim Tabwechsel; aktiven Tab erneut antippen führt zur Übersicht. | 6 | Nein. |
| Münzen und Level als Sprechblase | `148f148`, `d555f66` | Münzen antippen öffnet eine Blase mit „Zum Kiosk", Level antippen zeigt „Noch 3 Geschichten bis …" und „Alle Level ansehen". | 19 | Nein. Der Kiosk-Link hängt an D. |
| Akte | `d7474cf`, `d6ab624`, `b61af1e`, `70314b3`, `286b4ab`, `12f154f` | Ehrliche Münzanzeige, Teilen per Link `?fact=`, Vorlesen-Knopf, mehr/weniger Text, ferne Fakten zeigen den ersten Absatz, Bild der Geschichte, Akte erst nach dem Stadt-Intro, deutscher Text in EN mit `lang=de`. | 21, 23 | Teilen braucht App- oder Universal-Links (nicht geprüft). Sonst nein. |
| Audio | `58c6f05`, `68566b7`, `c94ef69`, `286b4ab` | Liest in der App-Sprache, Fakt ohne EN-Fassung mit deutscher Stimme, beste Gerätestimme, Audio-Guide zuerst als Vorlesen angeboten. **Sicherheitsfund der Quelle:** der OpenAI-Schlüssel stand im Client. | 25, 26 | Serverseitiges TTS ist in der PWA angekündigt; im Schema nichts dazu. `audio_url` nicht geprüft. |
| Rätsel | `d7474cf`, `68566b7`, `b61af1e`, `2012e26` | Zahlwörter und Ja/Nein in DE und EN gleichwertig (2 = zwei = two), Typnamen übersetzt, kein Trostpreis bei 0 Münzen, Hinweise mindern den Fakt-Lohn, zweiter Versuch bei Eingabe-Rätseln in der Jagd, Lösung wird aus dem Rätseltext entfernt. | 27 bis 30, 38; P13, P15, P21 | Ja. `submit_puzzle_answer` fehlt (P13). Die Toleranzregeln gehören in den Auswerter, nicht in den Client. |
| Solo-Jagd Feinschliff | `d555f66`, `2012e26` | Jagd-Pille ohne Titel-Spoiler, Station überspringen, Generator überspringt Gesammeltes, Startknopf sagt, was fehlt, verpasste Stationen sichtbar. | 33 bis 39 | Nein (Jagd lokal, ADR-007). |
| Reisebuch | `6bec29b`, `286b4ab`, `76fb3a0`, `148f148`, `68566b7` | Doppelzählung behoben, neue Bereiche Gemerkt und Meine Geschichten, Lücken-Zeile je Stadt, nur angefangene Städte offen, Cover mit klarem Knopf, 500-px-Vorschaubilder, Reiter erneut antippen führt zum Regal. | 45 bis 47; P09b, P09c | `collected_facts`, `saved_facts`, `list_my_submissions` vorhanden. |
| Levelkurve und XP-Quelle | `bd9b798`, `d6ab624` | Level 10 bei 2000 XP statt 15000; Level nur aus Sammeln und freigegebenen eigenen Geschichten. | P09a | Kurve schon übernommen (`level.dart`). XP kommt aus `progress_totals`; Gutschrift für freigegebene Geschichten ist über `reward_causes` angelegt, aber ausgeschaltet. |
| Spielerkarte in der Rangliste | `b54d859` | Eine Zeile antippen öffnet eine Karte mit Platz, Geschichten, Titel und Vitrine. | 48; P10 | `get_player_card` vorhanden und liefert Rang, Punkte, Ausrüstung und Vitrine. Anzahl Geschichten und Leveltitel liefert es nicht. |
| Medaillen statt Trophäenliste | `daf6dc0`, `b54d859`, `68566b7` | Sieben Medaillen in vier Stufen, Stadtkenner und Stadtsiegel, Vitrine mit drei Plätzen, Profilrahmen in Medaillenfarbe, Sticker im Reisebuch. | 49; P23 | Teilweise. `medal_definitions`, `user_medals`, `user_medal_showcase` (genau 3 Plätze) und `set_showcase_medal` vorhanden. Eine Stufen-Spalte und die Vergabe fehlen. |
| Geschichte des Tages (Daily) | `e360a52`, `3ec1e8c`, `7c1ae83`, `c1d29bb`, `53a0376`, `4720678`, `07678cb`, `d21f4b5`, `649c7c3`, `a659878`, `c6412b5`, `55b3755`, `cc9b223` | Goldener Ballon neben der Figur mit Ratefrage in vier Formen, danach die Geschichte; Feed „Nächste Geschichte" quer durch alle Städte, jede vierte Karte ein Rätsel; keine Münzen; Ballon nur nach 3 h Pause oder beim ersten Start des Tages; „Schon gelesen" im Reisebuch je Stadt; „Stadt für meine Reise merken". | P22 (kein Schritt) | Teilweise. `get_daily_today`, `get_daily_story`, `submit_daily_action`, `get_daily_history`, die vier Formate und „keine Belohnung" passen. Das Feed-Modell, die Reiseliste und das Speichern für Gäste fehlen, siehe D. Die PWA hat eine eigene Tabelle `daily_answers` im alten Backend angelegt; sie ist nicht Dairens `app.daily_answers`. |
| Creator | `f1265cf`, `68566b7` | Nur mit GPS, Kategorie wählen, mindestens 80 Zeichen, Münzen erst nach Freigabe, Entwurf bleibt erhalten, ohne Konto erscheint das Konto-Blatt. | 50 | `save_submission` und `transition_submission` vorhanden; Belohnung nach Freigabe angelegt, nicht aktiviert. |
| Anmeldung | `f1265cf`, `12f154f`, `18e043c` | Verständliche Fehler mit Timeout, Neues-Passwort-Bildschirm für den Reset-Link, Zurück führt an den Ausgangsort, Abmelden löscht kontobezogene Daten am Gerät, Startsprache aus der Gerätesprache. | 4, 9, 10 | Supabase Auth vorhanden. Der Reset-Link braucht einen Deep Link (nicht geprüft). |
| Profil | `6bec29b`, `286b4ab`, `d6ab624`, `18e043c`, `7c1ae83` | Aufklappbare Bereiche, Tutorial erneut, Rechtliches, Konto löschen, Benutzername inline ändern, Tages-Ballon abschaltbar. | Kein eigener Schritt; P14 | Konto löschen fehlt (P14). Inline-Ändern des Namens widerspricht „Benutzername einmalig" (Runde 2, Schema); dort gilt die Entscheidung. |
| Standort, GPS-Zustände, Nachtkarte, Akku | `d6ab624`, `d555f66`, `12f154f` | Erklärkarte vor der Systemabfrage, GPS-Status-Pille, gesperrter Sammelknopf verständlich, Karte im Dark Mode mit Nacht-Palette, Avatar und GPS pausieren im Hintergrund. | 12, 18, 20 | Nein. |
| Texte und i18n | `12f154f`, `7c2daec`, `70314b3`, `c94ef69`, `cc9b223` | 368 neue oder überarbeitete Schlüssel DE/EN, 82 Texte ohne Gedankenstrich-Einschübe, Münzen als Spielgeld erklärt, einfacheres Englisch. | 4 (`tool/generate_i18n.dart`); P20 | Nein. |

## B: neu, plausibel für v1

| Feature | PWA-Commits | Was es tut | Betrifft Schritt/Paket | Server nötig? Schema vorhanden? |
|---|---|---|---|---|
| „Weg zeigen" zu einem Fakt | `b22338b`, `eaa7160`, `a7c0dec`, `7f10a86`, `81184ed`, `89921fd` | Setzt ein festes Ziel, zeichnet den echten Fußweg als orange Punkte (Luftlinie als Rückfall), bis 250 m ohne Kameraflug, Weg bleibt bis zur Ankunft, „Weg ausblenden" beendet ihn. | Neu im Modus Entdecken; berührt 13 und 19. Das Routing selbst gehört bisher zu Schritt 42 (nach v1). | Keine Datenbank, aber OpenRouteService. **Der ORS-Schlüssel steht im Klartext im Client** (`screen-map.jsx:156`), derselbe Fehlertyp wie der OpenAI-Schlüssel aus `58c6f05`. Schlüsselhaltung und Kosten brauchen eine Freigabe. |
| Stadt-Intro als Einladung | `25f387b`, `9af27dd`, `b02ff9a`, `5df190e`, `1c96515`, `178702c`, `68566b7`, `c94ef69` | Bei GPS-Ankunft in einer Stadt erscheint eine kleine Einladung, dann eine Willkommenskarte und vier Story-Karten mit Bild (12 Städte, DE/EN); der letzte Knopf fliegt zum nächsten Fakt; höchstens zweimal ignorierbar. | Kein Schritt. `onboarding_host.dart` verweist auf „einen späteren Schritt". | Teilweise. `app.city_texts.intro` ist ein einzelnes Textfeld; Karten, Bilder und Bildnachweise fehlen. Entweder Inhalte im App-Bundle oder Schemaerweiterung durch Dairen. |
| Städte-Blatt am Stadtnamen | `148f148` | Stadtname antippen öffnet „FACT gibt es in N Städten" mit Faktenzahl je Stadt; Antippen fliegt hin. | 19; braucht P11, P12 | Ja. Öffentliche Städteliste fehlt (P12). |
| Schriftgröße Normal/Groß | `d6ab624` | Lese-Bildschirme skalieren nach Wahl im Profil. | Settings, kein Schritt | Nein, lokale Einstellung. |
| Rechtliches im Profil | `6bec29b`, `d6ab624` | Eigener Bereich Rechtliches, Impressum-Vorlage (Link in der PWA noch versteckt). | Kein Schritt; Store-Pflicht | Nein. Ob der Neubau schon eine Rechtliches-Seite hat: nicht geprüft (Treffer nur in der Registrierung). |

## C: neu, nach E3 nicht in v1

| Feature | PWA-Commits | Was es tut | Betrifft Schritt/Paket | Server nötig? Schema vorhanden? |
|---|---|---|---|---|
| Rallye: Organisator, Teilnehmer, Finale | `6b26c8a`, `6784603`, `04d47ae`, `1452348`, `8f84648`, `4da4c6a`, `4958bd6`, `d10ff74`, `ba65bd6`, `4403547`, `2ccf8da`, `ed2b9a3`, `02ebec4`, `044ea84`, `b21e351`, `be1c421`, `af5aeb4`, `df3fad0`, `2ce3724`, `0eb1e04`, `a544ec3`, `b3b5a24`, `c94ef69` | Organisator plant Stationen, Event, Lobby und Live-Ansicht; Teams treten per QR-Code bei, spielen Stationen und ein Finale mit Schätzfragen; Punktkorrektur, Vorlagen für Geburtstag, Klasse, JGA. | Kein Schritt | Ja. Die PWA hat eine eigene Migration (`03_Backend/migrations/2026-10-17_rally.sql`, 515 Zeilen, u. a. `rally_start`). In Dairens Schema nichts. |
| Rallye-Bibliothek | `293d400`, `4064969`, `b5e7fb6`, `df3fad0`, `b61af1e`, `cc9b223` | Vorlagen veröffentlichen, übernehmen, bewerten und melden; Gäste sehen fertige Touren, Übernehmen verlangt ein Konto. | Kein Schritt; Bewertungen ebenfalls E3 | Ja. Nichts im Schema. |
| Schnellstart mit Freunden, Gast-Sitzungen | `8e9d497`, `03959e1`, `76fb3a0`, `648dcdb` | Gastgeber spielt mit, Auto-Finale; eine anonyme Supabase-Sitzung nur fürs Gastgeben gilt nicht als Konto. | Kein Schritt | Ja. Anonyme Anmeldung wäre eine Auth-Entscheidung (Eskalation). |
| Challenge-Start mit drei Wegen | `b5e7fb6`, `af5aeb4` | Solo, mit Freunden sofort, Rallye planen; Karte „Dein nächstes Event". | 33. Für v1 bleibt nur Solo, der Einstieg ändert sich also nicht. | Nein für Solo. |
| Rundgang und Tour-Planer | `49c2b56`, `68b5771`, `5b60ae8`, `97cbe3e`, `df7e4ce`, `511d0d7`, `c94ef69`, `d555f66` | Rundweg nach Zeitbudget, eigener oder kuratierter Startpunkt (9 Städte), Planung hält 24 h, keine Rätsel unterwegs, Schild „Abstecher am Weg". | 41 bis 44 | Nichts im Schema; ORS und Nominatim extern. |
| Gruppe, Koop, Teams | `2012e26`, `18e043c`, `d6ab624` | Team-Absturz behoben, Koop endet automatisch, Einladungscode überlebt den Login, Mitspieler lokal gemerkt; toter Multiplayer-Prototyp (~2200 Zeilen) entfernt. | 40 | Nichts im Schema (ADR-009 beschreibt Realtime). |
| KI-Guide | `286b4ab`, `daf6dc0`, `648dcdb` | „Erfahre mehr über diesen Ort" ersetzt „Frag Claude"; +5 Fragen für 300 Münzen, höchstens zweimal pro Woche; Gäste nicht über den bezahlten Proxy. | 47 (E-83) | Ja, Proxy. Nichts im Schema. |
| Kommentare und Likes | `d7474cf` | Kommentare nur mit Konto, Münzen nur für den ersten Kommentar, Likes ohne erfundenen Zähler. | 23 | Ja. Nichts im Schema. |

## D: braucht eine Entscheidung

| Feature | PWA-Commits | Was es tut | Betrifft Schritt/Paket | Server nötig? Schema vorhanden? |
|---|---|---|---|---|
| Kiosk mit Avatar-Kleidung | `daf6dc0`, `d6ab624`, `bd9b798`, `4a18da9`, `a93995f`, `3c92372`, `b54d859`, `286b4ab`, `8631979` | Münzen gegen Kappen, Hüte, Brillen, Rucksack, Schal, Mantel, Fußspur, Funkeln, Einbände, Rahmen und Sticker (100 bis 2500); Stadt-Teile erst ab 10 Geschichten in der Stadt; Anprobieren mit drehbarer Figur. | Kein Schritt | Teilweise. `cosmetic_slots`, `cosmetic_items`, `user_cosmetic_items`, `user_equipment`, `set_equipment`, `get_my_customization` vorhanden. Die Migration sagt ausdrücklich: keine Kauf-, Preis- oder Vergabelogik. **Warum D:** Münz-Ökonomie ist nach `docs/ai/escalation.md` freigabepflichtig, ein Kauf-RPC fehlt, und die 3D-Teile sind viel Arbeit. Ohne Kiosk haben Münzen in v1 außer Hinweisen (P15) keinen Zweck. |
| Level-Pfad mit Belohnungen | `bd9b798` | Ansicht „Dein Weg" mit allen Leveln, Titeln und Freischaltungen; jeder Aufstieg zahlt 50 bis 1000 Münzen, schon erreichte Level werden einmal nachgezahlt. | P09a (Anzeige), P23 | Ja für die Münzen. `reward_rules` kennt nur `discover`. Die reine Anzeige ohne Münzen wäre B. |
| Daily als Feed statt einer Geschichte pro Tag | `4720678`, `07678cb`, `d21f4b5`, `a659878`, `649c7c3`, `cc9b223` | Die PWA zeigt nach der Tagesgeschichte beliebig viele weitere aus allen Städten, merkt Städte für die Reise und speichert Antworten von Gästen lokal, um sie beim Login hochzuladen. | P22 | Dairens Schema plant **eine** Geschichte je Tag (`daily_schedule` nach `issue_date`), liefert nur schon ausgegebene Geschichten aus, und `submit_daily_action` verlangt ein registriertes Konto. Feed, Reiseliste und Gast-Upload brauchen Schemaarbeit oder eine bewusste Beschränkung für v1. |
| Gast-Fortschritt beim Login | `18e043c`, `c1d29bb`, `649c7c3` | Die PWA übernimmt beim Login die Gast-Sammlung und hat Gast-Tagesmünzen nachgebucht. | P09b | Runde 2 sagt: Münzen erst mit Konto. Offen ist, ob `record_offline_collection` beim Nachtragen Münzen vergibt und ob das gewollt ist (nicht geprüft). |
| Tutorial und Modus-Umschalter ohne Rundgang | `35d734b`, `d6ab624` | Tutorial-Schritt 3 zeigt auf den Rundgang-Knopf, die Karte hat die Modi Entdecken und Rundgang. | 11, 6 | Nein. Mit E3 gibt es in v1 keinen Rundgang. Der Inhalt des Schritts und ob der Umschalter in v1 sichtbar bleibt, ist eine Design-Frage an Janek. |

## Vorschlag für die Reihenfolge

1. **Städte-Blatt nach P12.** P11 und P12 stehen ohnehin in der Warteschlange.
   Das Blatt ist danach eine kleine Oberfläche auf fertigen Daten und zeigt
   die Mehrstädtigkeit, die das Projekt verspricht.
2. **Stadt-Intro.** Es ist der erste Eindruck in jeder Stadt, die Inhalte für
   zwölf Städte existieren schon in DE und EN. Vorher klären, ob sie ins
   Bundle kommen oder Dairen `city_texts` erweitert; das ist die einzige
   Abhängigkeit.
3. **„Weg zeigen".** Für Nutzer der größte Gewinn unter den B-Punkten, weil
   ein Fakt in 300 m sonst nur eine Zahl ist. Erst nach der Freigabe für
   OpenRouteService (Schlüssel serverseitig, Kosten), deshalb an dritter
   Stelle. Bis dahin ginge eine Luftlinie ohne externen Dienst.
4. **Schriftgröße und Rechtliches** nebenbei; Rechtliches muss vor dem
   Store-Einreichen stehen, zusammen mit P14.

Unabhängig von B: Die A-Zeilen zu Rätseln (Toleranzregeln) und Medaillen
(Stufen) sollten in P13 und P23 einfließen, bevor diese Pakete beginnen, weil
beide Server-Verträge festlegen. Der fehlende Hook im Fakt-Schema betrifft
das Antippen jedes Ballons und gehört als Frage zu Dairen.
