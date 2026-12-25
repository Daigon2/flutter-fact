# Rallye und alles, was man zusammen spielt: Analyse und Vorschlag

Stand 24.12.2026. **Gebaut sind R1 bis R7, R13 und R16** hinter dem Schalter `rally`, dazu R8, R10 und der Server von R11 als Vorschlag an Dairen
(`p126-vorschlag-rallye.md`, Einzelheiten in 6.20). Eingespielt ist davon nichts. Wie man auf R2 aufbaut, steht in
6.6, das Spiel und das Ergebnis in 6.7, die Einbindung in die App und der Probebetrieb in 6.8, die Pläne in 6.9, die geplante Runde in 6.10. Grundlage sind der Prototyp (Stand 26.10.2026), seine zwei
Migrationen vom 17. und 18.10., die Entwürfe vom 03.06., 05.06. und 17.10. und das Schema in `supabase/migrations`.
Umfasst Schritt 40 aus `steps.md` (Gruppe, Koop, Teams), die Rallye mit Spielleitung, den Schnellstart mit Freunden
und die Bibliothek der Vorlagen.

**Verfeinert am 23.12.2026.** Jede Lage, jede Zahl und jeder Test stehen in `nv1-rallye-faelle.md`. Dieser Plan ist
danach berichtigt (E-439 bis E-444). Wer baut, liest beide; bei Zweifel gilt das andere Dokument.

**Kurzfassung.** Der Prototyp hat einen durchdachten Ablauf, aber keinen Schutz: Jedes Event ist für alle lesbar, die
Lösungen liegen auf dem Handy, und Punkte wie Coins rechnet das Gerät. Ablauf und Texte übernehmen wir, die Regeln
ziehen auf den Server. Gebaut wird in drei Stufen, jede für sich brauchbar:

| Stufe | Was man danach kann | Wert |
|---|---|---|
| 1 Schnellstart | Zu zweit bis zu acht sofort losspielen, zusammen oder in zwei Teams | **am höchsten**: spontan, ohne Vorbereitung, jeder Mitspieler lernt die App kennen |
| 2 Geplante Rallye | Route vorbereiten, 2 bis 8 Teams, Spielleitung, Finale mit Auflösung | hoch für JGA, Vereine und Firmen, aber seltener |
| 3 Bibliothek | Vorlagen teilen, übernehmen, bewerten | erst sinnvoll, wenn Leute Rallyes geplant haben |

Stufe 1 trägt schon den ganzen Kern (Runde, Code, Teams, Antworten, Ergebnis). Stufe 2 legt Planung und Leitung
darauf, Stufe 3 nur noch das Teilen.

## 1. Was es heute tut, Schritt für Schritt

Dateien ohne Pfad liegen in `02_Frontend/app/` des Prototyps.

### 1.1 Wege hinein und hinaus

- **Spielen-Tab, drei Wege** (`screen-challenge.jsx:385-560`): „Solo“, „Mit Freunden oder Familie“, „Rallye planen“.
  Darunter „Mit Einladungscode beitreten“.
- **Codefeld** (`screen-challenge.jsx:872`): 5 Zeichen sind eine Rallye, 6 eine alte Gruppe oder eine geteilte
  Vorlage. Die App erkennt es selbst.
- **Links** (`app.jsx:172-200, 419-460`): `?rally=CODE`, `?rallytpl=CODE`, `?join=CODE`. Der QR-Code enthält nur den
  ersten Link (`rally-ui.jsx:128`). Gescannt wird mit der Kamera des Handys, die App hat keinen eigenen Scanner.
- **Karte „Dein nächstes Event“** (`screen-challenge.jsx:826`, `rally-organizer.jsx:221`): laufende zuerst, dann nach
  Datum.
- **Wiederkommen:** Eine Teilnahme öffnet sich bis 12 Stunden lang von selbst (`app.jsx:180-195`).
- **Alte Gruppe** (Koop und zwei Teams, 6 Zeichen): noch im Code (`screen-challenge.jsx:1329-1866`,
  `api.jsx:388-538`), aber kein Knopf führt mehr zum Anlegen. Der Schnellstart hat sie ersetzt.

### 1.2 Schnellstart mit Freunden (`rally-quick.jsx`)

1. Dauer 30, 60 oder 90 Minuten; „Zusammen als ein Team“ oder „Gegeneinander in 2 Teams“; eigener Name.
2. Start ist der eigene Standort. Nach 8 Sekunden ohne GPS nimmt die App den Marienplatz, in jeder Stadt
   (`rally-quick.jsx:18-19`).
3. Die App baut einen Rundweg. Liegen zu wenige Stationen in der Nähe, rückt der Start bis zu 5 km zum nächsten
   dichten Fleck. Unter 3 Stationen kommt eine freundliche Absage (`rally-engine.js:1674`).
4. Warteraum mit QR-Code, Code, Teilen, Kopieren und Namensliste. Start geht allein (ein Team) oder ab 2 Personen
   (zwei Teams). Bei drei Leuten in zwei Teams bietet die App mit einem Tipp „ein Team“ an.
5. Der Gastgeber spielt mit. Das Finale startet sein Handy von selbst.
6. Am Ende: Ergebnis, Coins, „Tour speichern“, Einladung zum Konto.

Wer kein Konto hat, bekommt im Hintergrund ein anonymes von Supabase.

### 1.3 Mitspielen (`rally-play.jsx`)

Code, dann Name (`:605`). Stehen Namen auf der Gästeliste, tippt man seinen an. Danach Warteraum, einmalige
Vorstellung des Teams, dann je Station:

- **Weg:** Entfernung, Karte, Knopf zur Karten-App. Die Frage öffnet sich bei höchstens 60 m (plus bis zu 40 m für
  ungenaues GPS).
- **Frage:** Auswahl, Text, Zahl, Schätzung oder nur Information. Pro Team zählt die erste Antwort, ab zwei Personen
  fragt die App nach.
- **Ergebnis:** 100 Punkte. Ein Hinweis kostet 25 %, der zweite Versuch bringt die Hälfte. Schätzfragen bleiben bis
  zum Finale offen.
- **Ziel:** „Wir sind da“, dann Warten auf die anderen, dann Finale und Rangliste.

Zusätzlich gibt es einen Tempo-Bonus (50/30/20/10 oder 150/100/60/30), aus bei Kindern und Schulklassen, und keinen
bei über 8 km/h im Schnitt oder wenn mehr als die Hälfte der Stationen nur „ehrlich“ bestätigt wurde.

### 1.4 Planen und leiten (`rally-organizer.jsx`)

- **Übersicht:** „Meine Rallyes“ und „Entdecken“. Leer zeigt sie drei fertige Touren und eine Erklärung in drei
  Schritten.
- **Assistent** (`:899`): Titel, Zielgruppe (Kindergeburtstag, Schulklasse, Erwachsene, JGA), Dauer 60 bis 180
  Minuten, Start und Ziel, Themen. FACT schlägt eine Route vor.
- **Editor** (`:1050`): Stationen ordnen, Fakt dazunehmen, eigene Station mit eigener Frage, reine Info-Station.
  Prüfung auf Lücken und eine Tabelle, wie fair die Wege für 2 bis 8 Teams sind.
- **Event anlegen** (`:1994`): Titel, Datum, freiwillige Uhrzeit, Zeitlimit bis 360 Minuten, 2 bis 8 Teams, Einteilung
  (Los, selbst wählen, vorgeben), Gästeliste, spätes Beitreten, Rolle (leiten, begleiten, mitspielen).
- **Warteraum** (`:2713`) und **Live-Ansicht** (`:2979`): Restzeit, Karte mit Teams, Alarm nach 10 Minuten ohne
  Signal, Rangliste, alle Antworten, Punkte ändern, disqualifizieren.
- **Finale** (`rally-finale.jsx`): Die Spielleitung deckt Schätzfragen einzeln auf, danach Siegerehrung, dann
  „beenden“.

### 1.5 Bibliothek (`rally-library.jsx`)

Fünf Pakete (Kindergeburtstag, Schulklasse, JGA, Bier, Geschichte), Filter nach Zielgruppe und Dauer, Sortierung
„Beliebt“ und „Neu“. Veröffentlichen geht öffentlich oder nur per Code. Übernehmen legt eine Kopie an, Bewerten geht
nach dem Spielen, ab drei Meldungen verschwindet eine Vorlage. Gäste dürfen schauen, übernehmen nur mit Konto.

### 1.6 Gast, offline, Englisch

- **Gast:** mitspielen ja, Schnellstart ja (anonymes Konto), übernehmen nein.
- **Offline:** Ohne Server wechselt die App auf einen Speicher nur für dieses Gerät. Der Code, den man dann sieht,
  funktioniert auf keinem anderen Handy.
- **Englisch:** Die Oberfläche ist übersetzt. Fehlt ein Fakt auf Englisch, steht er auf Deutsch da, mit dem Hinweis „3
  of 3 stops are in German only“.
- **Medaille Teamspieler** (`medals.jsx`): 1, 5, 20 und 75 Gruppenrunden, gezählt auf dem Gerät (`app.jsx:738`).

## 2. Was ausprobiert und was nur gelesen wurde

**Ausprobiert** an einer Kopie im eigenen, unsichtbaren Browser, mit dem Gerätespeicher statt eines Servers
(`?rallystore=local`) und bis zu drei simulierten Handys (`?rallydevice=…`). Alle Zugriffe auf die alte Datenbank
waren gesperrt.

- Schnellstart mit zwei Handys bis in den Warteraum, Start, Weg, Frage, Ergebnis.
- Eine falsche, aber „genaue“ Position über 35 Sekunden (E-388).
- Ein später Mitspieler mit Standort Hamburg in einer Münchner Runde (E-387).
- Finale, Ende und Coins, auf Englisch und dunkel.
- Geplante Rallye mit mitspielender Leitung, die im Warteraum geht (E-389).
- Leere Übersicht und Bibliothek.
- Die 170 Tests des Prototyps laufen grün. Die Fehler unten stecken also in den Regeln selbst und nicht in einer
  kaputten Umsetzung.
- Punkteregeln und Datum direkt mit den Dateien `rally-engine.js` und `rally-store.js` nachgerechnet (E-390 bis E-392,
  E-399).

**Nur gelesen:** alles, was am Server hängt (Rechte, Realtime, Rate-Limits, anonyme Konten). Die alte Datenbank ist
abgeschaltet und wurde nicht berührt. Ebenso nur gelesen: Editor, Eventformular, Live-Ansicht, Veröffentlichen und der
alte Gruppenmodus. Kein Test auf einem echten Handy, keiner im Freien.

## 3. Fehler und Logiklücken

Schwere 1 heißt: so darf es nicht in den Neubau.

### Datenschutz und Zugriff

**E-385, Schwere 1. Jede Rallye ist für alle Welt lesbar.** Die Leseregel für Events, Mitspieler, Antworten und
Zielankünfte lautet `using (true)`, auch ohne Anmeldung (`2026-10-17_rally.sql:208-229, 239`). Adresse und
öffentlicher Schlüssel stehen in jeder ausgelieferten App. Damit liest jeder Titel, Startpunkt, Termin, Gästeliste,
Namen und den Code aller Events. Bei einem Kindergeburtstag sind das Namen von Kindern samt Treffpunkt und Uhrzeit.
*Lösung:* kein direkter Tabellenzugriff. Gelesen wird nur über Funktionen, die Mitgliedschaft prüfen. Die Vorschau vor
dem Beitritt zeigt Titel, Stadt und Zahl der Leute, nie Namen.

**E-386, Schwere 1. Die Lösungen liegen auf dem Handy.** Das Event enthält die ganze Tour mit Antworten; geprüft wird
im Gerät (`rally-engine.js:604`), der Server speichert nur. Seine Migration nennt das selbst eine Grenze des Prototyps
(`2026-10-17_rally.sql:599-604`). Die Antworten des anderen Teams sind ebenfalls lesbar, und weil beide Teams
dieselben Stationen in anderer Reihenfolge laufen, hat Team 2 sie vor sich. Auch die Bibliothek liefert Lösungen mit,
obwohl sie „erst nach dem Übernehmen“ verspricht. *Lösung:* Lösungen verlassen den Server erst nach einer **richtigen**
Antwort des eigenen Teams (E-440), Schätzwerte erst in der Auflösung.

**E-393, Schwere 1. Positionen ohne Erklärung.** Jedes Handy meldet alle 20 Sekunden seinen Standort an die Leitung
(`rally-play.jsx:16, 1200`). Den Mitspielern sagt die App nur: „Lass den Standort an. Nur so öffnen sich die
Stationen“ (`rally-strings-play.jsx:77`). Dass jemand zusieht, steht nirgends. Die Positionen bleiben nach dem Ende
liegen; nach meinem Durchlauf waren Mitspieler, Antworten und Positionen noch da, eine Löschfrist gibt es nicht.
*Lösung:* keine Positionen übertragen (Abschnitt 4.5) und feste Fristen.

**E-394, Schwere 1. Kinder sind Zielgruppe, unsere App ist ab 16.** Der Prototyp wirbt mit Kindergeburtstag „ab acht
Jahren“ und Schulklassen (`rally-engine.js:1353-1359`). Entschieden ist eine Zielgruppe ab 16 (J69), und Artikel 8 der
DSGVO verlangt unter 16 die Eltern. *Lösung:* J141.

**E-395, Schwere 2. „Anonym“ veröffentlicht ist nicht anonym.** Jede Vorlage trägt `author_id`, und die Leseregel gibt
die ganze Zeile heraus (`2026-10-18_rally_library.sql:33, 138`). Wer einmal weiß, wem eine Vorlage gehört, erkennt
alle anderen derselben Person. *Lösung:* Die App bekommt den Anzeigenamen, wenn ihn jemand zeigen will, und nie eine
Kennung.

### Betrug und Belohnung

**E-387, Schwere 1. Sammeln und Coins ohne einen Schritt.** Ausprobiert: Ein drittes Handy mit Standort Hamburg tritt
am Ende einer Münchner Runde bei. Sofort liegen alle drei Fakten in seinem Reisebuch (`rally-play.jsx:1207-1216`), am
Ende steht dort „+30 coins“. Das Gerät rechnet den Betrag und merkt ihn im eigenen Speicher (`:360`), laut Code
bekommt also jedes weitere Handy ihn noch einmal. Dazu kann man allein eine Runde mit eigenen Fragen und beliebig vielen Punkten anlegen.
*Lösung:* Fakten sammelt jeder selbst über `collect_fact`, Coins bucht der Server (4.6).

**E-390, Schwere 2. „nicht Maximilian“ ist richtig.** Eine Textantwort zählt, sobald die Lösung irgendwo darin
vorkommt (`rally-engine.js:284`). Ausprobiert: „Ludwig Maximilian Otto Luitpold“ und „nicht Maximilian“ gelten beide.
*Lösung:* dieselbe Prüfung wie beim Einzelrätsel, `private.puzzle_is_correct`, mit einer Liste erlaubter Antworten.

**E-391, Schwere 2. Ins Ziel, ohne loszugehen.** Der Server und der Gerätespeicher nehmen die Zielankunft ohne eine
einzige beantwortete Station an (`2026-10-17_rally.sql:677`), und danach noch Antworten. Man sichert sich zuerst den
Tempo-Bonus und rät später. Die Bremse „über 8 km/h“ greift erst bei Tempo und nicht bei der Reihenfolge. *Lösung:*
Ziel erst nach der letzten Station, danach ist Schluss.

**E-392, Schwere 2. Mit einem Team ist jede Schätzung ein Volltreffer.** Schätzfragen bewertet der Rang unter den
Teams. Mit einem Team ist jede Antwort die beste. Ausprobiert: 999.999 statt 100 ergibt 100 von 100 Punkten. *Lösung:*
Bei einem Team zählt die Abweichung (4.4).

### Sackgassen und Ausfälle

**E-388, Schwere 1. Falsches GPS hält das Team fest.** Der Ausweg „Wir sind da“ erscheint nur, wenn es gar keine
Position gibt (`rally-play.jsx:1313, 1448`). Ausprobiert: Mit einer Position 760 m daneben bleiben genau vier Knöpfe,
„Verlassen“, „Punkte“, Karte und Karten-App. Dasselbe passiert bei einer Baustelle oder einem gesperrten Hof. Ohne
Zeitlimit endet das nie. *Lösung:* ein immer sichtbarer Ausweg (4.3).

**E-389, Schwere 1. Die Leitung geht kurz raus, und die Rallye ist gelöscht.** Der Prototyp hält jede Rallye mit
mitspielender Leitung für einen Schnellstart (`rally-play.jsx:225, 872-876`). Ausprobiert mit einer geplanten Rallye
samt Gästeliste: „Verlassen“ und „Absagen“ löschen sie endgültig, der andere Mitspieler sieht „Dieses Event gibt es
nicht mehr“. *Lösung:* Verlassen und Absagen sind zwei verschiedene Dinge. Absagen löscht nichts, es beendet.

**E-396, Schwere 1. Fällt ein Handy aus, hängen alle.** Finale, Auflösung und Ende kann nur ein Gerät auslösen, und im
Schnellstart nur bei offener App (`rally-play.jsx:250`). Ist der Akku leer, gibt es weder Ergebnis noch Coins. Eine
zweite Leitung und eine Übergabe fehlen. Ein Gastgeber ohne Konto, der seine App-Daten verliert, kommt an seine Runde
nie wieder heran. *Lösung:* 4.7.

**E-397, Schwere 2. Ein Aussetzer macht aus der Runde eine Attrappe.** Antwortet der Server beim Start dreimal nicht,
legt die App das Event nur auf dem Gerät an und zeigt trotzdem Code und QR-Code. *Lösung:* kein Ersatzspeicher. Ohne
Netz sagt die App, dass eine Runde Netz braucht.

**E-398, Schwere 2. Die Uhr gehört dem Handy der Leitung.** Start- und Endzeit kommen als Werte vom Gerät
(`2026-10-17_rally.sql:505`), jedes Handy zählt mit seiner eigenen Uhr. Zwei Minuten Abweichung sind bei „noch 1:30“
ein Streit. *Lösung:* Der Server setzt alle Zeiten und schickt seine Uhrzeit mit.

**E-399, Schwere 3. Termine rutschen um Mitternacht.** Ein Datum ohne Uhrzeit liegt als Mitternacht UTC vor, und genau
dieser Wert gilt als „keine Uhrzeit“ (`rally-organizer.jsx:152`). Eine Rallye im Juli um 2:00 Uhr verliert so ihre
Uhrzeit. Nachgerechnet: Am 24.12. um 0:30 Uhr hält die Karte „Dein nächstes Event“ noch den 23.12. für heute.
*Lösung:* Datum, Uhrzeit und Zeitzone der Stadt getrennt speichern (`app.cities.timezone` gibt es).

### Inhalt und Oberfläche

**E-400, Schwere 2. München ist fest eingebaut.** Adresssuche, schnelle Orte, fertige Touren und der Ersatzstart
kennen nur München (`rally-organizer.jsx:25-36`, `rally-quick.jsx:18`). *Lösung:* alles hängt an der Stadt der Runde,
ohne Standort wählt man den Startpunkt auf der Karte.

**E-401, Schwere 2. Deutsch für Leute, die Englisch spielen.** Im englischen Durchlauf waren drei von drei Stationen
deutsch, samt Frage und Lösung. *Lösung:* Eine Runde nimmt nur Fakten mit freigegebenem Text und Rätsel in **allen**
Sprachen der App (`private.app_languages()`). Jeder spielt in seiner Sprache, auch im selben Team. Eigene Fragen
tragen die Sprache, in der sie geschrieben sind, und die Vorschau nennt sie.

**E-402, Schwere 3. Nicht jedes Rätsel taugt für eine Runde.** In einer halben Stunde verlangte eine Station den
Besuch von drei U-Bahnhöfen, eine andere nannte die Antwort in der Frage („eckig, rund oder mehrseitig?“). Dazu verrät
die Überschrift der Station oft schon den Fakt. *Lösung:* ein Kennzeichen „rallyetauglich“ je Rätsel in der Redaktion,
vorbelegt mit ja für Zahl und Auswahl. Unterwegs steht der **Ort**, die Überschrift des Fakts erst danach.

**E-403, Schwere 2. Meldungen und Bewertungen lassen sich lenken.** Drei beliebige Konten blenden jede Vorlage aus,
ohne dass ein Mensch hinschaut (`2026-10-18_rally_library.sql:263`). Umgekehrt reicht eine Antwort in einer eigenen
Runde, um zu bewerten, auch die eigene Vorlage. *Lösung:* 4.8.

**E-404, Schwere 1, unsere eigene Datenbank. Aus einem Gast wird nie ein Profil.** `private.create_profile` legt das
Profil nur beim **Einfügen** eines Kontos an und überspringt anonyme (`20261021225153_foundation.sql:94-102`). Wandelt
sich ein anonymes Konto später in ein echtes, wird die Zeile geändert statt eingefügt. Es bliebe ohne Profil und damit
ohne Sammlung, Coins und Namen. Heute schadet das nicht, weil anonyme Konten aus sind (`supabase/config.toml:183`).
*Lösung:* vor dem Einschalten beheben (D42).

### Lücken in diesem Plan, gefunden beim Verfeinern

**E-439, Schwere 1. Die Route der Schnitzeljagd passt nicht in die Zeit.** Der Plan wollte `generateHuntRoute`
wiederverwenden und die Dauer als Zeitlimit nehmen. Der Generator plant 5, 7 und 9 Stationen mit rund 420 m Abstand
(`hunt_duration.dart`, `hunt_route_generator.dart`). Mit den Zeiten des Prototyps sind das etwa 57, 81 und 105 Minuten für
30, 60 und 90. Kein Team käme ins Ziel, niemand bekäme den Tempo-Bonus. Dazu wählt der Generator mit einem Startpunkt
ohne jeden Zufall: „Andere Route“ hätte dieselbe Route geliefert. *Lösung:* 3, 6 und 8 Stationen, kürzere Abstände,
Zeitprüfung, bereits gezeigte Stationen ausschließen (4.2).

**E-440, Schwere 1. Die Runde hätte die Einzelrätsel ausbezahlt.** Der Plan gab die Lösung nach jeder Teamantwort heraus,
auch nach einer falschen. Das Einzelrätsel zahlt 10 Coins und verschweigt sie dann bewusst (`submit_puzzle_answer`).
Allein, ohne Standort, mit „Wir sind da“, wäre jede Lösung der Stadt zu holen gewesen. *Lösung:* Lösung nur nach richtiger
Antwort, wie beim Einzelrätsel. J165 fragt, ob das so bleiben soll.

**E-441, Schwere 1. Ohne Netz und zu zweit widersprach sich der Plan.** Das Team sollte weitergehen, gemerkt wurde aber nur
eine Antwort, und der Server nahm nur „die aktuelle Station“. Ein falscher erster Versuch hätte alle folgenden Aktionen
blockiert. Außerdem nannte eine Antwort ihren Versuch nicht: Antworten zwei Leute zugleich, hätte die zweite still den
zweiten Versuch verbraucht. *Lösung:* Reihe von Aktionen, Versuch in der Antwort, Ankunft an der nächsten Station schließt
die alte.

**E-442, Schwere 1. Kein Weg zurück in die eigene Runde.** Das Gerät sollte sich die Kennung merken. Nach neu
installierter App, auf dem zweiten Handy oder wenn die Antwort auf „Anlegen“ verloren geht, war die Runde unauffindbar.
Zwei Runden gleichzeitig waren nicht geregelt, ein vergessener Warteraum hätte 90 Tage gelebt. *Lösung:* `current()` vom
Server, eine aktive Runde je Person, Verfall nach 3 Stunden.

**E-443, Schwere 2. Der Namensfilter passt nicht auf Namen.** `private.username_allowed` ist für Benutzernamen aus
`a-z0-9_` gebaut und trennt nur am Unterstrich. „Dick Müller“ und „f-u-c-k“ sind ihm fremd. *Lösung:* eigene Prüfung auf
derselben Wortliste, auch für die gewürfelten Codes.

**E-444, Schwere 2. Ein Gast, der sich anmeldet, verliert seinen Platz.** Wer schon ein Konto hat, bekommt beim Anmelden
eine andere Kennung als das Gastkonto. *Lösung:* vorher sagen, verlassen, mit dem Code zurück. Wer als Gast ein neues Konto
anlegt, behält Kennung und Platz.

**Gefunden beim Bauen von R1 und R2:**

**E-460, Schwere 1, für R8. Zehn falsche Codes würden nie gezählt.** Wirft `rally_preview` oder `rally_join` bei einem falschen
Code eine Ausnahme, rollt Postgres die Transaktion zurück, und mit ihr die gezählte Zeile. Die Sperre griffe nie, Codes
ließen sich durchprobieren. *Lösung:* „Nicht gefunden“ ist bei diesen beiden Funktionen ein **Ergebnis** (etwa
`{"found": false}`), keine Ausnahme. Der Adapter macht daraus `RoundNotFound`. Der Vertrag prüft es mit T40 und T46.

**E-461, Schwere 1, behoben. Die Reihe ohne Netz hatte noch zwei Sackgassen.** Geschlossen wurde eine Station nur durch die
**Ankunft** an der nächsten, und nur aus dem zweiten Versuch. Wer ohne Empfang falsch antwortet und die nächste Station
auslässt, oder wessen wartende Antwort der Server als unlesbar ablehnt, hätte danach nur noch „nicht die aktuelle Station“
bekommen, für den Rest der Runde. *Lösung:* Ankunft **oder Auslassen** an der Station direkt danach schließt die davor:
nach einem falschen Versuch als falsch, ohne Versuch als ausgelassen. Übersprungen wird weiterhin höchstens eine, und nur
eine, an der das Team angekommen war.

**E-462, Schwere 2, für R8 und R10. „Unverändert“ hätte den Gastgeber für still erklärt.** Bekommt ein Handy im Warteraum nur
„unverändert“, altert dort das letzte Lebenszeichen des Gastgebers. Nach drei Minuten böte es allen „Los geht’s“ an, und
der Server lehnte ab. Dazu kommt: „Höchstens einmal je Minute schreiben“ bei einem Lebenszeichen alle 60 s lässt jedes
zweite aus. *Lösung:* Die Antwort „unverändert“ trägt `server_now` **und** das Lebenszeichen des Gastgebers, geschrieben
wird ab 45 s Abstand.

**E-463, Schwere 2, offen, für R8 und R11. Die Runde umgeht die Sperre des Einzelrätsels.** Allein hat man je Rätsel einen
oder zwei Versuche in 24 Stunden (`submit_puzzle_answer`). Eine Runde allein, ohne Standort, mit „Wir sind da“, sagt
„richtig“ oder „falsch“ ohne diese Grenze, am Tag bis zu 20 Runden mal 12 Stationen. Eine Auswahl ist so in wenigen Runden
durchprobiert und bringt danach beim Einzelrätsel 10 Coins. E-440 schließt nur den Weg über die falsche Antwort.
*Empfehlung:* Hat das eigene Team ein Rätsel in einer Runde richtig gelöst, zahlt es allein keine Coins mehr. Ehrlichen
Leuten nimmt das nichts, sie kennen die Lösung ja schon. Das ändert `submit_puzzle_answer`, nicht die Runde, und gehört zur
Entscheidung über J165.

**Lücken in Stufe 2 und 3, gefunden beim Verfeinern** (ohne Nummer, der Bereich war aufgebraucht; Einzelheiten in
`nv1-rallye-faelle.md`):

| Schwere | Lücke | Lösung |
|---|---|---|
| 1 | FACT-Schätzfragen verraten im Finale ihre Lösung. 30 davon in einem Plan wären 300 Coins beim Einzelrätsel | nur eigene Schätzfragen (2.6, J165) |
| 1 | Eine Verabredung für Samstag hätte jede andere Runde bis dahin gesperrt | Verabredung ist keine aktive Runde (2.4) |
| 1 | Der Start hätte auch Leute verteilt, die vor Tagen beigetreten und nicht da sind | nur Anwesende bekommen ein Team (2.4) |
| 1 | Beim Veröffentlichen gingen Treffpunkt und Ziel mit, oft die eigene Haustür | nur mit Zustimmung, Vorgabe ist die erste Station (3.3) |
| 2 | Eine mitspielende Leitung sah alle Antworten und konnte danach selbst antworten | Rechte hängen am Schalter „Ich spiele mit“ (2.3) |
| 2 | Alles nach 30 Minuten von selbst aufdecken nimmt der Gruppe das Finale | dann darf jede Person weiterdrücken (2.2) |
| 2 | Ohne Schätzfragen wäre das Ergebnis sofort endgültig, ohne Zeit für Korrekturen | Auflösung gibt es immer (2.2) |
| 2 | „Fakt mit eigener Frage“ passte in keine Art von Station | Ort und Frage sind getrennt (2.6) |
| 2 | Der Plan zeigte auf eine Rätselfassung und wäre nach jeder Korrektur der Redaktion kaputt | er zeigt auf das Rätsel (2.6) |
| 2 | Alarm nach 10 Minuten ohne Signal hätte auf jedem längeren Weg geläutet | ab 20 Minuten, anderer Satz (2.6) |
| 2 | Eine Berichtigung hätte eine beliebte Vorlage bis zur Prüfung verschwinden lassen | alte Fassung bleibt sichtbar (3.2) |
| 2 | Blockieren hätte verraten, wer eine anonyme Vorlage geschrieben hat | eigene Art `templates` (3.5) |
| 2 | Prototyp: Ein ausgeschlossenes Team behält seinen Platz bei Schätzfragen, die anderen bekommen weniger | es zählt nicht mit (2.5) |
| 2 | Prototyp: Die Suche nach privaten Daten liest zwei Felder, die es nicht gibt, und prüft Antworten nie | alle Texte (3.3) |
| 3 | Prototyp: 0,2 und 0,4 sind bei 0,3 kein Gleichstand | in Tausendsteln rechnen (2.5) |

**Klein, ohne eigene Nummer:**

- Wer entfernt wurde, tritt mit demselben Code sofort wieder bei.
- Schrift von 8 und 10 px bei Abzeichen und „Neu“ (unsere Untergrenze ist 11).
- Der QR-Code kommt aus einer Bibliothek von einem fremden Server und fehlt ohne Netz.
- Die Bibliothek lädt bis zu 500 vollständige Touren auf einmal.
- Aus den alten Gruppen: `start_group_session` doppelt (E-21), beliebig oft 50 Coins (E-54), Ausgleich der Teamwege
  ohne Wirkung (E-57). Die drei Funde erledigen sich, wenn der alte Modus nicht gebaut wird.

## 4. Wie wir es besser bauen

### 4.1 Begriffe

Ein Wort für eine Sache. „Tour“ meint bei uns schon das Feature `tours`, „Event“ klingt nach Konzert, „Session“ nach
Technik.

| Begriff | Im Code | Bedeutung |
|---|---|---|
| Rallyeplan | `RallyPlan` | die vorbereitete Route mit Stationen; wiederverwendbar, privat |
| Runde | `RallyRound` | ein Spiel, einmal gespielt, mit Code und festem Stand der Stationen |
| Leitung | `RoundLead` | wer steuern darf; bis zu drei Personen |
| Gastgeber | keine eigene Art | eine Leitung, die mitspielt |
| Mitspieler | `RoundMember` | eine Person in einer Runde, mit Namen nur für diese Runde; auf zwei Handys dieselbe |
| Team | `RoundTeam` | ab 1 Person; bei „zusammen“ gibt es genau eines |
| Station | `RoundStation` | ein Ort (Fakt oder eigener Punkt), dazu eine Frage von FACT, eine eigene oder keine |
| Verabredung | `RoundAppointment` | eine offene geplante Runde, in der man einen Platz hat; noch keine aktive Runde |
| Ankunft | `Arrival` | vom Standort bestätigt oder selbst gemeldet |
| Teamantwort | `TeamAnswer` | die eine Antwort, die zählt |
| Vorlage | `RallyTemplate` | veröffentlichte Kopie eines Plans |

Eine Runde ist **offen**, **läuft**, ist **in der Auflösung** (nur geplante Rallye), **beendet** oder **abgesagt**.
Zurück geht es nie. Absagen geht nur, solange sie offen ist, danach heißt es beenden. Wer was in welchem Zustand darf,
steht in `nv1-rallye-faelle.md` 1.2 und 1.3. Runde und Plan sind getrennt: Wer den Plan ändert, ändert keine laufende
Runde.

### 4.2 Stufe 1: Schnellstart

1. Spielen-Tab, „Mit Freunden oder Familie“: Dauer, zusammen oder zwei Teams, Name.
2. Die App zeigt die Route **vor** dem Anlegen: Startpunkt, Länge, Zahl der Stationen. „Andere Route“ würfelt neu.
3. Warteraum: großer Code, QR-Code, Teilen, wer da ist. „Los geht’s“.
4. Station für Station wie im Prototyp.
5. Ergebnis, sobald alle fertig sind oder die Zeit um ist, ohne dass jemand drücken muss.

Zahlen: 1 bis 8 Personen (allein starten geht, bringt aber keine Coins), Dauer 30/60/90 Minuten gleich Zeitlimit. Im
Schnellstart gibt es keine eigenen Fragen und keine Schätzfragen, also auch keine Auflösung. Zu moderieren bleiben die
Namen. „Tour speichern“ aus dem Prototyp kommt mit Stufe 2, vorher gibt es keinen Ort dafür.

**Die Route (E-439).** Ziel sind 3, 6 und 8 Stationen wie im Prototyp. Der Generator bekommt für die Runde eigene
Abstände: mindestens 100 m, am liebsten 200 m, höchstens 600 m, sonst 1000 m. Danach wird gerechnet: Luftlinie vom Start
über alle Stationen mal 1,3 bei 4 km/h plus 4 Minuten je Station, für zwei Teams die längere der beiden Reihenfolgen. Ist
das mehr als die Dauer, fällt eine Station weg und die Route wird neu gebaut, bis 3 übrig sind. Passen auch 3 nicht, gilt
der Ort als zu dünn. Bei 200 m kommen etwa 23, 46 und 62 Minuten heraus. Liegen am Standort zu wenige, rückt der Start auf
den dichtesten Fleck in 1,5 km, sonst zur nächsten Station bis 5 km, und die Gehzeit geht von der Dauer ab. „Andere
Route“ lässt alle Stationen aus, die schon gezeigt wurden, bis nichts Neues mehr geht, und fängt dann von vorn an.

**Welche Rätsel taugen.** In allen Sprachen der App vorhanden, nicht als unauffindbar markiert, keine Schätzfrage und kein
Foto. Kompass geht, unsere App kann ihn. Das prüft die App vorab an den geladenen Fakten und der Server beim Anlegen.
Sobald es das Kennzeichen „rallyetauglich“ gibt (E-402), kommt es als weitere Bedingung dazu; bis dahin kann eine
unpassende Frage vorkommen, „überspringen“ hilft.

### 4.3 Unterwegs: keine Sackgasse

Unter dem Weg steht **immer** „Wir kommen nicht hin“. Dahinter:

- **„Wir sind da“**: Die Frage öffnet sich, die Ankunft gilt als selbst gemeldet. Volle Punkte, aber kein Tempo-Bonus,
  wenn **mehr als die Hälfte** der besuchten Stationen so geöffnet wurde (Regel des Prototyps).
- **„Station überspringen“**: 0 Punkte, weiter. Eine Station je Runde darf man ohne Verlust des Bonus auslassen.

Ist die letzte Station erledigt, ist das Team fertig. „Wir sind am Ziel“ muss niemand melden.

In der geplanten Rallye kann die Leitung eine Station für alle schließen. Sie zählt dann für niemanden, auch schon
erreichte Punkte fallen weg.

### 4.4 Punkte (Stand Prototyp, außer den fett gedruckten Stellen)

| Fall | Punkte |
|---|---|
| richtig beim ersten Mal | 100 |
| mit Hinweis | mal 0,75 |
| beim zweiten Mal | mal 0,5 |
| Schätzung | nach Rang 100, 70, 50, ab Platz 4 je 30. **Ausgeschlossene Teams zählen nicht mit.** Wer seinen Tipp abgibt, erfährt die Punkte erst im Finale |
| Tempo | niedrig 50/30/20/10, hoch 150/100/60/30, aus |

Tempo gibt es **nur, wenn alle Stationen beantwortet oder erlaubt übersprungen sind**. Eigene Stationen bringen wie
alle 100 Punkte, frei wählbare Punkte fallen weg. Rätsel mit Auswahl und Kompass haben keinen zweiten Versuch, wie beim
Rätsel allein (der Prototyp gab ihn auch bei Auswahl). Gleichstand entscheidet die Serverzeit der letzten Station, **die
Punkte brachte**; sonst verlöre ein Team den Gleichstand nur, weil es weiterspielt. Danach teilen sich beide den Platz.
Beispiele stehen in `nv1-rallye-faelle.md` 1.5 und 2.5.

### 4.5 Wer sieht was

| | Vor dem Beitritt | Mitspieler | Leitung |
|---|---|---|---|
| Titel, Stadt, Zahl der Leute | ja | ja | ja |
| Namen | nein | ja | ja |
| Gästeliste | nein, auch nicht nach Eingabe des eigenen Namens | nein | ja |
| Wie weit die anderen Teams sind | nein | Schnellstart: ja. Geplante Rallye: im Finale | ja |
| Punkte anderer Teams | nein | Schnellstart: ja, nur als Zahl. Geplante Rallye: im Finale | erst im Finale (J245) |
| Antworten anderer Teams | nein | geplante Rallye: in der Auflösung. Schnellstart: nur richtig oder falsch | wie Mitspieler, auch wer nicht mitspielt (J245) |
| Lösung | nein | nach richtiger Antwort des eigenen Teams (E-440), Schätzwerte in der Auflösung | FACT-Rätsel wie Mitspieler; eigene Fragen, wer nicht mitspielt |
| Position | nein | nein | nein |

Statt der Position sieht die Leitung, was sie wissen will: „Team Löwen, Station 4 von 8, zuletzt aktiv vor 6 Minuten“,
nach 20 Minuten hervorgehoben. Eine Karte mit Punkten von Personen brauchen wir dafür nicht (J143).

### 4.6 Coins und Sammlung

- Fakten sammelt jede Person selbst, wie heute auf der Jagd: Ist sie nah genug, bucht ihr Handy nach der Teamantwort von
  selbst, sonst steht der Knopf da. Das sind schon 50 Coins je neuem Fakt, vom Server geprüft und nur einmal. Gesammelt
  wird ab 50 m und 30 m Genauigkeit, die Frage öffnet sich schon ab 60 bis 100 m. „Geh näher heran“ kommt also vor.
- Dazu ein fester Bonus für die gespielte Runde: **20 Coins, höchstens einmal am Tag** (Kalendertag der Stadt).
  Bedingungen: Konto und noch dabei, mindestens zwei Personen, mindestens drei Stationen mit FACT-Rätseln vom Team
  beantwortet, davon höchstens die Hälfte selbst gemeldet, und die Person war vor der Hälfte der Stationen dabei. Punkte
  ändern den Betrag nicht, also lohnt es nicht zu schummeln.
- Einzelrätsel zahlt eine Runde nicht aus. Wer das Rätsel später allein löst, bekommt den üblichen Lohn einmal. Darum
  bleibt die Lösung nach einer falschen Antwort geheim (E-440).
- Dieselbe Zeile zählt für die Medaille Teamspieler, also ebenfalls einmal am Tag. Der Server hat sie als Entwurf mit
  den Stufen 1, 5, 20, 75 (`20261218100000_medal_tiers.sql:36`).
- Gäste sehen vor dem Start: „Coins und Medaillen gibt es mit einem Konto.“ Nachträglich gibt es nichts.

### 4.7 Wenn etwas ausfällt

| Fall | Was passiert |
|---|---|
| App beendet, Handy neu gestartet, anderes Handy | Die App fragt den Server nach der eigenen Runde. Auf dem Gerät liegen nur Aktionen, die noch nicht gesendet sind |
| Handy des Gastgebers aus, Schnellstart | Nichts hängt daran. Zeitende und Ergebnis rechnet der Server, starten darf nach 3 Minuten Stille jede Person, auch ein Gast |
| Warteraum vergessen | verfällt 3 Stunden nach dem Anlegen |
| Leitung der geplanten Rallye fällt aus | Bis zu zwei weitere Leitungen, aus den Mitspielern ernannt, ohne eigenen Link (6.11). Sind alle 30 Minuten still, darf in der Auflösung jede Person weiterdrücken (6.12) |
| Runde ohne Zeitlimit | endet spätestens 12 Stunden nach dem Start |
| Netz weg vor der Station | Weg, Karte und Fragetext sind schon geladen |
| Netz weg beim Antworten | Ankünfte und Antworten warten als Reihe, jede mit ihrer Vorgangskennung. Das Team geht weiter, das Ergebnis kommt nach. Bis 60 Sekunden nach dem Ende nimmt der Server sie noch |
| Zwei im Team antworten gleichzeitig | Die erste zählt. Die zweite Person sieht „Lea war schneller“ und das Ergebnis, keinen Fehler |
| Später Beitritt | erlaubt bis zur Hälfte der Zeit, ohne Limit bis das erste Team die Hälfte geschafft hat; ins kleinste Team |
| Falsches Team | Leitung verschiebt, solange die Person noch nicht geantwortet hat und ihr altes Team nicht leer wird |
| Entfernt | Dieses Konto kommt nicht zurück. Ein neuer Code sperrt auch neue Geräte aus |
| Verlassen | Person geht, Runde bleibt, mit dem Code kommt sie zurück. Geht die letzte Leitung, übernimmt die am längsten beigetretene Person mit Konto. Gibt es keine, läuft die Runde ohne Leitung weiter |
| Ein Team geht ganz | Die Runde wartet nicht auf es |
| Alle gehen | offen: abgesagt. Läuft: beendet, die letzte Person sieht das Ergebnis |
| Absagen | eigener Punkt im Menü, mit Rückfrage, nur vor dem Start. Alle sehen „abgesagt“, der Plan bleibt |
| Schon in einer anderen Runde | Die App bietet an, zurückzugehen oder zu wechseln |
| Jagd oder Rundgang läuft | ruht, bis die Runde vorbei ist, und ist danach unverändert da |

### 4.8 Bibliothek (Stufe 3)

Zustände, Rechte und jede Lage stehen in `nv1-rallye-faelle.md`, Stufe 3.

- „Per Code teilen“ geht sofort. „Öffentlich“ geht erst nach einem Blick der Redaktion (J146). Wer eine freigegebene
  Vorlage ändert, lässt die alte Fassung bis zur Freigabe stehen.
- Nachrichten an die Spieler gehen nie mit. Eigene Orte, Treffpunkt und Ziel nur, wenn man sie einzeln freigibt.
- Die Vorschau zeigt Orte, Dauer und Beispielfragen, nie Lösungen.
- Bewerten darf, wer mit Konto eine Runde aus der Vorlage **beendet** hat, die nicht von ihm selbst stammt. Der
  Durchschnitt erscheint ab drei Bewertungen.
- „Übernommen“ zählt Personen, nicht Klicks.
- Melden läuft über das vorhandene Melden (P84). Bis die Redaktion schaut, bleibt die Vorlage sichtbar; bei fünf
  Meldungen registrierter Konten, die älter als sieben Tage sind, geht sie vorläufig zurück in die Prüfung.
- FACTs eigene Vorlagen pflegt die Redaktion je Stadt in der Datenbank, statt sie auf dem Handy zu würfeln.

### 4.9 Was bleibt, was wegfällt

**Genau wie im Prototyp:** drei Wege im Spielen-Tab, die Texte (soweit richtig), 60 m Umkreis, Teamnamen mit Tier,
Reihenfolge der Stationen je Team versetzt, Vorstellung des Teams, Rückfrage vor der Teamantwort, Auflösung Schritt
für Schritt, „Dein nächstes Event“, die Prüfungen im Editor, helle und dunkle Ansicht.

**Weggelassen:** der alte Gruppen- und Koop-Modus mit 6 Zeichen (der Schnellstart kann beides), Live-Positionen, Rolle
„begleiten“ (eine Leitung kann mitlaufen, ohne dass die App es weiß), frei wählbare Punkte, Ersatzspeicher auf dem
Gerät, Grenze „kostenlos/pro“ (Janek, 25.10.: vorerst kostenlos), Rivalitäts-Meldungen in Stufe 1.

## 5. Datenbankvorschlag für Dairen

Kein SQL, nur Umrisse. Stil wie P93 und P105: Kommandos mit `p_operation`, Quittung bei Wiederholung, Sperren in
fester Reihenfolge, Laufzeitrolle, kein direkter Zugriff auf Tabellen für `anon` und `authenticated`.

### 5.1 Was es schon gibt

| Vorhanden | Nutzen für die Rallye |
|---|---|
| `private.puzzle_is_correct` | prüft FACT-Rätsel. Eine Quelle der Wahrheit für allein und Team |
| `private.reward_causes`, `reward_sources`, `reward_cause_claims` | neuer Anlass `rally_round_finished` mit echtem Fremdschlüssel auf die Runde |
| `private.command_receipts` | Quittungen, aber **nur für Profile**. Gäste brauchen eigene (5.4) |
| `app.content_reports`, `app.user_blocks` | neue Zielarten `rally_template`, `rally_round` |
| `private.username_blocked_terms` | dieselbe Wortliste, aber mit eigener Prüfung `round_name_allowed` (E-443) |
| veröffentlichte Rätselfassungen sind unveränderlich (`guard_puzzle_version`, `guard_puzzle_child`) | Die Runde braucht keine Kopie von Frage und Lösung, nur die Kennung der Fassung |
| `app.cities.timezone` | Zeitzone der Runde |
| `private.is_registered()` | kennt anonyme Konten schon und sagt nein |
| Medaille `teamplayer`, Maß `group_rounds` | liegt als Entwurf bereit |

### 5.2 Tabellen

| Tabelle | Spalten (Auswahl) | Regeln |
|---|---|---|
| `app.rally_plans` | `id`, `owner_id` → profiles, `city_id`, `title` 1 bis 60, `language`, `audience`, `duration_min`, `start`, `finish`, `speed`, `location_gate`, letzte Einstellungen der Runde, `version`, `origin_template_id` | höchstens 50 je Konto |
| `app.rally_plan_stations` | `plan_id`, `position`, **Ort:** `fact_id` oder `place` und `point`; **Frage:** `puzzle_id`, eigene Frage oder keine; `text`, `player_note` | 1 bis 30; höchstens eine Frage; zeigt auf das Rätsel, nicht auf eine Fassung |
| `private.rally_custom_solutions` | `plan_station_id`, `accepted_texts` 1 bis 10, `number`, `tolerance`, `correct_choice` | nie lesbar für Clients |
| `app.rally_rounds` | `id`, `plan_id`, `city_id`, `mode` `quick/planned`, `state`, `code`, `team_count` 1 bis 8, `assign`, `naming` `people/teams`, `late_join`, `list_only`, `location_gate`, `starts_on`, `starts_at` (Uhr der Stadt), `limit_min` bis 360, `started_at`, `ends_at`, `revealing_since`, `reveal_step`, `closed_at`, `erase_after`, `template_id`, `version` | `code` eindeutig, bis die Runde gelöscht ist. Sonst führte ein alter Zettel in eine fremde Runde |
| `private.rally_guest_list` | `round_id`, `name`, `team_no`, `member_id` | höchstens 60; ein Eintrag je Person; geht mit der Runde |
| `app.rally_round_stations` | Kennung der Rätselfassung, Ort und Punkt beim **Anlegen** kopiert; eigene Fragen als Kopie; `closed_for_all` | unveränderlich bis auf das Schließen |
| `private.rally_round_solutions` | Kopie der Lösungen, **nur für eigene Fragen** (Stufe 2) | wie oben |
| `app.rally_teams` | `round_id`, `no`, `name` (leer heißt Vorgabe der App), `route_offset`, `finished_at`, `disqualified` | |
| `app.rally_members` | `id`, `round_id`, `user_id` (leer nach Kontolöschung), `name` 1 bis 20, `language`, `team_no` (leer: Leitung ohne Team oder noch nicht da), `is_lead`, `joined_at`, `joined_at_station`, `present_at`, `last_seen_at`, `left_at`, `removed_at`, `dismissed_at` | eindeutig (`round_id`, `user_id`); höchstens 8 aktive im Schnellstart, 60 geplant |
| `app.rally_team_stations` | `round_id`, `team_no`, `station_no`, `state`, `arrival` `located/reported`, `hint_at`, `outcome` `right/wrong/skipped/estimated/visited/closed`, `points`, `settled_at` | eine Zeile je Team und Station, sie **ist** der Zustand aus `nv1-rallye-faelle.md` 1.2; **keine Koordinaten** |
| `app.rally_answers` | `round_id`, `team_no`, `station_no`, `attempt` 1 bis 2, `member_id`, `language`, `answer`, `correct`, `at` | eindeutig je Station und Versuch |
| `app.rally_adjustments` | Team, `points` oder `excluded`, `reason`, Leitung, `at` | nur anfügen, höchstens 100 je Runde |
| `app.rally_round_results` | je Konto: `round_id`, `user_id`, Titel, Stadt, Tag, Punkte, Rang, `template_id`, `counts_for_medal` mit Grund | entsteht, wenn das Spiel endet (in der geplanten Rallye mit der Auflösung); bleibt nach dem Löschen der Runde, ohne andere Namen |
| `app.rally_templates` | `author_id`, `author_name` oder leer, `visibility` `link/public`, `share_code`, `visible_revision_id`, `waiting_revision_id`, `held_at` | höchstens 20 je Konto |
| `app.rally_template_revisions` und Stationen | Kopie eines Plans, `review` `open/approved/rejected`, Grund, wer geprüft hat | unveränderlich, Lösungen eigener Fragen getrennt |
| `app.rally_adoptions` | `template_id`, `user_id` | eindeutig, nicht die eigene. Zählt Personen |
| `app.rally_ratings` | `template_id`, `user_id`, `stars` 1 bis 5 | eindeutig, nicht die eigene |

`user_id` in `rally_members` zeigt auf `auth.users` und nicht auf `profiles`, weil anonyme Konten kein Profil haben.
Das ist die einzige Abweichung vom üblichen Muster und hängt an D42.

### 5.3 Funktionen

Jede Antwort auf eine Aktion ist der neue Stand für **diese** Person, dazu `server_now` und `version`. Ein eigener
Lesebefehl danach ist nie nötig.

| Funktion | Zweck | Fehler |
|---|---|---|
| `rally_preview(p_code)` | Titel, Stadt, Zahl der Leute, Teams, Sprachen | nicht gefunden als **Ergebnis**, nicht als Ausnahme (E-460); `54000 too many attempts` |
| `rally_open_quick(p_city, p_puzzle_versions[], p_start, p_duration, p_teams, p_name, p_language, p_operation)` | legt an, tritt bei. Der Server prüft Stationen, Sprache und Tauglichkeit | `22023 station not eligible` mit den Fassungen im `detail`, `55000 already in a round`, `54000 open round limit` |
| `rally_open_planned(p_plan, p_expected_version, p_settings, p_operation)` | Runde aus Plan, friert die gültigen Rätselfassungen ein | `40001 plan version conflict`, `22023 plan not playable` mit Stationen im `detail` |
| `rally_join(p_code, p_name, p_team, p_language, p_leave_other, p_operation)` | beitreten oder wiederkommen; wer schon drin ist, bekommt seinen Stand. Mit `p_leave_other` verlässt er in derselben Transaktion seine andere aktive Runde (E-472) | nicht gefunden wie bei `rally_preview`; `55000 round half over`, `55000 already in a round`, `54000 round full`, `22023 name not allowed`, `42501 removed from round` |
| `rally_current(p_language)` | die eigene aktive Runde, sonst das jüngste nicht geschlossene Ergebnis, sonst nichts (E-442) | |
| `rally_get_round(p_round, p_language, p_known_version)` | Stand oder „unverändert“, immer mit `server_now`; setzt `last_seen_at`, wenn es älter als 45 s ist. Auch „unverändert“ trägt das Lebenszeichen des Gastgebers (E-462) | `P0002` |
| `rally_start(p_round, p_operation)` | lost Teams aus, setzt Zeiten | `55000 team empty` |
| `rally_arrive(p_round, p_station, p_kind, p_operation)` | öffnet die Frage | `55000 not the current station` |
| `rally_answer(p_round, p_station, p_attempt, p_language, p_answer, p_operation)` | prüft, rechnet, gibt Ausgang `applied`, `superseded` oder `too_late` | `22023 answer does not fit`, `55000 round is over` |
| `rally_hint(p_round, p_station, p_language, p_operation)` | zeigt den ersten Hinweis des Rätsels und merkt den Abzug | `P0002 no hint` |
| `rally_skip(p_round, p_station, p_operation)` | auslassen oder auf den zweiten Versuch verzichten | `55000 not the current station` |
| `rally_lead(p_round, p_action, p_args, p_operation)` | Stufe 1: beenden, absagen, Zahl der Teams, verschieben, entfernen, neuer Code. Stufe 2: Einstellungen, Einteilung, Leitung ernennen, Station schließen, Punkte, ausschließen, auflösen (mit dem Schritt, den man sieht), löschen | `42501 lead required`, `55000 result is final`, `54000 lead limit` |
| `rally_leave(p_round, p_operation)` | gehen, Leitung wandert | |
| `rally_dismiss(p_round, p_operation)` | Ergebnis für diese Person schließen | |
| `rally_report_member(p_round, p_member, p_reason, p_operation)` | Namen melden, auch als Gast; landet in der Liste der Moderation mit dem Namen von damals | `54000 report limit` (5 je Tag) |
| `rally_claim_reward(p_round, p_operation)` | Bonus und Medaille, nur mit Konto | `42501 registered account required`; `rewarded: false` mit Grund ist kein Fehler |
| `rally_appointments()` | die eigenen Verabredungen, daraus „Dein nächstes Event“; Tag in der Zeitzone der Stadt | |
| `rally_enter(p_round, p_operation)` | „ich bin da“: öffnet eine Verabredung, vergibt nach dem Start ein Team | `55000 already in a round` |
| `rally_choose_team(p_round, p_team, p_operation)` | nur bei Einteilung „selbst“ und beim Teamhandy | `55000 team taken` |
| `rally_save_plan`, `rally_list_plans`, `rally_delete_plan` | Stufe 2. Gelistet wird samt Inhalt, eigenen Lösungen und den Fakten von heute, mit einer Kennung nur dieser Plan (D81) | `40001`, `P0002`, `54000 plan limit` |
| `rally_publish`, `rally_withdraw`, `rally_my_templates`, `rally_search_templates`, `rally_get_template`, `rally_adopt`, `rally_rate`, `rally_review` | Stufe 3, Suche mit Seiten zu 20, die nächste hinter dem letzten Eintrag. Suchen und Lesen geht ohne Konto | `42501`, `40001 template revision conflict`, `55000 finished round required` |

**Zeit ohne Taktgeber.** Jede Funktion ruft zuerst `private.rally_settle(round)`. Sie schließt, was fällig ist: Zeit
um (plus 60 Sekunden), Warteraum älter als 3 Stunden, verfallener Termin, 12 Stunden nach dem Start. Das Ende trägt die fällige
Zeit und nicht die des Lesens. So stimmt der Stand auch, wenn kein Handy und kein Zeitplan läuft. Ein stündlicher Lauf mit
Supabase Cron schließt vergessene Runden und löscht.

**Codes.** 5 Zeichen aus 32 (etwa 33,5 Millionen), ohne Wörter der Sperrliste. Höchstens 10 falsche Codes in 10 Minuten
je Konto, sonst `54000`. Eine Grenze je Adresse führen wir nicht, dafür müssten wir IP-Adressen speichern; neue Gastkonten
je Adresse begrenzt Supabase. Ein beendeter Code ist sofort tot.

### 5.4 Gäste, Quittungen, Rechte

- Gäste sind anonyme Konten (Empfehlung zu J140 und D42). Sie sind für Postgres `authenticated`. **Vor dem
  Einschalten** muss jede bestehende Funktion belegen, dass sie anonyme abweist; für Sammeln und Rätsel gibt es solche
  Tests schon.
- Quittungen der Rallye liegen in `private.rally_receipts` mit Schlüssel (`user_id`, `operation_id`), damit Gäste
  ohne Profil sie nutzen können. Sie speichern nur den **Ausgang**; die Wiederholung liefert dazu den heutigen Stand.
  Ein gespeicherter Stand wäre veraltet und enthielte fremde Namen über die Löschfrist hinaus (D51).
- Anonyme Konten ohne Runde löscht der Zeitplan nach 30 Tagen. Supabase tut das nicht von selbst.

### 5.5 Sperren, Melden, Löschen

- Wer von der Leitung gesperrt ist (Art `player`), bekommt bei `rally_preview` und `rally_join` „round not found“.
  Umgekehrt genauso. Sperren zwischen Mitspielern wirken nicht und werden nicht verraten, die Art `stories` nie: Sie
  verriete sonst, wer eine Geschichte geschrieben hat (P84).
- Vorlagen gesperrter Personen fehlen in der Suche, aber nur die mit angezeigtem Namen. Sonst verriete die Sperre, wer eine
  anonyme Vorlage geschrieben hat. Für „keine Vorlagen mehr von dieser Person“ gibt es die eigene Art `templates` (D51).
- **Frist:** 30 Tage nach dem Ende löscht der Zeitplan Namen, Gästeliste, Antworten, Ankünfte und eigene Fragen der
  Runde. Ein Schnellstart verfällt 3 Stunden nach dem Anlegen. Offene geplante Runden verfallen 30 Tage nach dem Termin,
  ohne Termin nach 90 Tagen. Übrig bleibt je Konto die eigene Zeile in `rally_round_results`.
- **Konto löschen (P105, noch Entwurf):** `close_my_account` verlässt jede aktive Runde wie `rally_leave`, dabei geht die
  Leitung weiter. `erase_closed_account` leert Name und `user_id` in fremden Runden; die App zeigt „Mitspieler“, die
  Antworten bleiben beim Team. Pläne, Vorlagen, Bewertungen und Ergebnisse gehen weg; Kopien, die andere übernommen haben,
  bleiben ohne Verweis auf die Person. Ohne diese Reihenfolge scheitert `deleteUser` am Verweis auf `auth.users`.

### 5.6 Realtime oder Nachfragen

Zahlen aus der Supabase-Dokumentation, gelesen am 23.12.2026:

| | Free | Pro |
|---|---|---|
| gleichzeitige Verbindungen | 200 | 500 enthalten, bis 10.000 |
| Nachrichten im Monat | 2 Mio. | 5 Mio., danach 2,50 $ je Million |
| Nachrichten je Sekunde | 100 | 2.500 |

Gezählt wird jede Nachricht einmal beim Senden und einmal je Empfänger. Supabase empfiehlt Broadcast. Bei
`postgres_changes`, wie im Prototyp, wird jede Änderung für jeden Zuhörer einzeln geprüft und nacheinander
abgearbeitet. Für Löschungen gilt dort keine Leseregel.

| Weg | Ein Schnellstart, 8 Handys, 60 Minuten, 10 Stationen |
|---|---|
| Prototyp, `postgres_changes` | je Änderung bis zu 8 Nachrichten; geplante Rallye mit 30 Handys und 2 Stunden dazu 10.800 Positionsmeldungen |
| **Vorschlag: privater Broadcast „es gibt Version 17“, danach lesen** | rund 25 Signale mal 9 sind 225 Nachrichten und 200 Lesezugriffe, dazu höchstens 480 als Lebenszeichen. 2 Mio. Nachrichten reichen für etwa 8.800 Runden im Monat |
| nur nachfragen, alle 10 Sekunden | 2.880 Lesezugriffe, das Funkmodul schläft nie, neue Leute im Warteraum erscheinen verzögert |

**Empfehlung:** Broadcast als Weckruf, ohne Inhalt. Fehlt das Signal, fragt die App im Vordergrund alle 15 Sekunden
nach, sonst als Lebenszeichen spätestens alle 60 Sekunden, im Hintergrund nie. Ohne das Lebenszeichen gälte jeder ruhige
Warteraum als verlassen. Der Wechsel auf reines Nachfragen bleibt ein Austausch im Adapter, wie ADR-009 es verlangt.
Die Grenze des kostenlosen Plans sind 200 Verbindungen, also etwa 25 volle Runden gleichzeitig. Die App verbindet sich
nur, solange eine Runde offen ist.

Eine volle geplante Rallye (60 Handys, 8 Teams, 10 Stationen) erzeugt etwa 160 Signale, das sind knapp 9.800 Nachrichten.
Das eigene Team liest sofort, alle anderen höchstens alle 5 Sekunden mit etwas Zufall. Drei solche Runden gleichzeitig
passen in die 200 Verbindungen, rund 200 im Monat in die 2 Mio. Nachrichten.

### 5.7 Planned rounds, proposal for the server (R16, for R19)

Written in English because it goes to Dairen with R19. The fake server in `lib/features/rally/data/in_memory/in_memory_planned.dart`
does exactly this, and `test/features/rally/support/planned_round_contract.dart` is the contract the database has to pass as well.
Nothing here is live.

**Settings.** `rally_open_planned(p_plan, p_expected_version, p_settings, p_guests, p_name, p_operation)`. `p_settings` holds `title`,
`team_count`, `starts_on`, `starts_at` (wall clock of the city, both nullable), `limit_min`, `naming` (`teams` is the default, `people`),
`assign` (`draw`, `choose`, `fixed`) and `list_only`. The title goes through the same word check as names. `naming = teams` excludes
`choose` and `list_only`: `22023 invalid settings`. A new date before today in the city is `22023 appointment in the past`, and so is a
new time today that the city's clock has already reached (E-869). A date without a time counts until midnight, and one that has passed
since may stay. `rally_list_plans` also returns `city_offset`, how far the city's clock is ahead of UTC right now, so the phone only
offers times that are still to come.

**Two extra columns on `app.rally_rounds`:** `audience`, copied from the plan, because it decides who may see names, and `lead_plays`.

**Two kinds of seats.**

| | `naming = people` | `naming = teams` |
|---|---|---|
| `rally_members.name` | required | null, except for the lead |
| guest list | matched on join, one entry per person | names only, never linked to a member |
| present | opened the round within the last 12 hours, or set by the lead | every guest until the lead crosses the name out |
| team before the start | planned seat (`team_no` stays empty until the start) | the phone picks it, one phone per team |
| at the start | everybody present gets a team, the rest gets one when they open the round | only teams with a phone play |

**Actions** (all with `p_operation`, all return the caller's own snapshot):

| Call | Who | Rule |
|---|---|---|
| `rally_enter` | everybody | marks as present. After the start with `naming = people` it assigns the planned team, otherwise the smallest |
| `rally_choose_team(p_round, p_team, p_take_over)` | the phone itself, the lead too | `p_team` null gives the team back. With `teams` only after the names are drawn, if there are any. Taken: `55000 team taken`, with `silent` in `detail` when the holder has been quiet for three minutes. Only then does `p_take_over = true` replace it |
| `rally_lead` `settings`, `guests`, `mark_guest`, `place_guest`, `mark_member`, `draw`, `lead_plays` | lead | until the start. `naming` can change only while the lead is alone. Fewer teams: people of the removed teams have no team again |
| `rally_lead` `move` with team null | lead | disconnects a team phone, also while running |
| `rally_start(p_round, p_without_empty)` | lead only, no takeover after three minutes (J294) | a team without phone or people: `55000 team empty` with the numbers in `detail`. With `p_without_empty` these teams are dropped and their guests spread over the others; below two teams it stays an error |

**Who reads what.** The guest list is visible to the lead. A team phone gets the names of its own team, unless `audience` is `kids` or
`school` (J293). Nobody else gets a name from it, and no error reveals one. The list is deleted in the same transaction that finishes or
cancels the round or hands the lead to somebody else.

**`rally_current` and `rally_appointments`.** A planned round is in `rally_appointments` while it is open, and while it runs without the
caller having a team. It moves to `rally_current` once the caller has a team, and for the lead when it is over.
`rally_appointments` does not count as a sign of life; otherwise opening the app would make somebody present.

**Finishing.** While a team that still has open stations has no phone, the round stays open, even if all others are done. It ends through
the lead, the time limit or twelve hours after the start.

### 5.8 Leading on the way, proposal for the server (R17, for R19)

The fake server is `lib/features/rally/data/in_memory/in_memory_leading.dart`, the contract is
`test/features/rally/support/planned_lead_contract.dart`. Scoring examples are in `test/features/rally/fixtures/scoring_cases.json`,
section `planned`. Nothing here is live, no migration exists.

**What has to be stored.**

| Where | What | Why |
|---|---|---|
| new `app.rally_news` | `round_id`, `no` (1, 2, 3 per round, primary key with `round_id`), `at`, `by_member`, `kind` `message/extended/closed/points/scoring`, `phrase`, `body` up to 160 characters, `station`, `team`, `points`, `reason` up to 80 characters, `is_excluded`, `ends_at` | one append-only log. Corrections are its `points` rows, so the sum per team comes from here. Undo is a new row with the opposite sign |
| `rally_members.news_read` | highest `no` this person has read, default 0 | survives a closed app |
| `rally_teams.news_read`, `rally_teams.is_excluded` | highest `no` anybody on the team has read | the lead sees "read by 2 of 3 teams"; the value must not go back when a replacement phone joins |
| `rally_rounds.extensions` | 0 to 2 | each one adds 15 minutes to `limit_min` and `ends_at` |
| `rally_stations.closed_at` | null while open | a closed station counts for nobody |
| `rally_members.is_lead` | up to three per round, the one who created the round stays | deputies (J244) |

`number` in `extend` and `no` in `news` are what makes a repeated call harmless even with a new `p_operation`.

**Calls.** `rally_lead(p_round, p_action, p_args, p_operation)` gets these actions, `rally_read_news(p_round, p_no, p_operation)` is new.
Order of checks: lead, state, content, limits. All of them return the caller's own snapshot.

| Action | State | Rule |
|---|---|---|
| `message` with `phrase` or `text` | running | 50 per round, text goes through the word check. `54000 entry limit`, `22023 text not allowed`. If the sender also plays, their own team counts as having read it at once: `rally_teams.news_read` goes up to this `no` in the same transaction. Otherwise the lead sees "read by 2 of 3" forever (D122, E-951) |
| `extend` with `number` | running | only `extensions + 1`, at most 2, only with a time limit. A `number` already done returns the current state |
| `close_station` | running | takes the points of that station from every team, moves on everybody who was heading there. Twice is harmless. If no team has an open station left, the round finishes in the same transaction |
| `adjust` with `team`, `points`, `reason` | running | 1 to 500 either way, reason required, 100 per round. Sum the entries first, then stop the total at 0. After the finish `55000 result is final` |
| `exclude` with `team`, `is_excluded` | running | the team keeps playing and keeps its coins, gets no rank, and drops out of the speed bonus |
| `appoint`, `dismiss` | open, running | needs an account (`42501 lead needs account`), three leads at most (`54000 lead limit`), the first lead cannot be dismissed, moved out or removed |
| `erase` | finished, cancelled | pays uncollected coins first, then deletes the round with all names (J306). Repeating it with the same `p_operation` still answers, every other call gets `P0002 round not found` |

An answer that arrives after its station was closed returns the outcome `station_closed`, not an error. That also holds for the queue of a
phone that was offline.

**Who reads what while the round is running.** Everybody gets the unread rows of `rally_news` with a higher `no` than their own
`news_read`, without their own entries. `points` and `scoring` only go to the team concerned and to the leads (J307). A lead also gets,
for every team: open station numbers in their order, last sign of life of its phones, exclusion and the entries. **No points, no answers,
no position,** not even in a field the app would not show (J245). After the finish everybody reads the entries with their reasons.

**Signs of life.** `rally_get_round` stays the heartbeat. The lead's screen compares `last_seen` with the server's `now` from the same
snapshot, so a lead without a network does not see every team as silent.

### 5.9 The finale, proposal for the server (R18, for R19)

The fake server is `lib/features/rally/data/in_memory/in_memory_reveal.dart`, the contract is
`test/features/rally/support/planned_reveal_contract.dart`. The database has to pass the same contract. Scoring examples S20 to S27 are in
`test/features/rally/fixtures/scoring_cases.json`, section `estimates`. Nothing here is live, no migration exists.

**A state between playing and the result.** `running → revealing → finished`. A planned round never goes from `running` to `finished`
directly. Quick rounds have no estimates and no lead, they keep doing exactly that.

| To | When | Stored |
|---|---|---|
| `revealing` | every team is done, `ends_at` plus 60 seconds, or a lead calls `start_reveal` | `reveal_started_at`, `reveal_step = 0`, `closed_because`. The code dies here, `closed_at` stays null |
| `finished` | `end_round`, everybody has left, or twelve hours after the start | `closed_at`, final ranks. `closed_because` keeps the reason why playing stopped |

`rally_settle` handles both time limits. If nobody has opened the app since, it may have to do both steps in one call.

**What has to be stored.**

| Where | What | Why |
|---|---|---|
| `rally_rounds.reveal_started_at`, `reveal_step` | null and 0 while playing | the step is a plain counter, what it shows is calculated |
| `rally_team_stations.guess_thousandths` | `bigint`, up to 10^12 either way | whole thousandths, so ties are exact (S25). The `guessed` state of a station carries no points |
| copy of the plan in the round | question and real value of own estimates | the plan may change before Saturday |
| `rally_round_results` | one row per account, written when the reveal starts | the verdict on coins and its date must not depend on when the lead presses the last button |

**Calls.** All take `p_operation` and return the caller's own snapshot.

| Call | Who | Rule |
|---|---|---|
| `rally_lead(..., 'start_reveal')` | lead | only while running. While revealing or later it returns the current state |
| `rally_reveal_next(p_round, p_from, p_operation)` | lead, see below | moves on only if `p_from` equals `reveal_step` under the row lock and there is another step. Otherwise nothing happens and the fresh state comes back. That is what stops two leads from skipping a step |
| `rally_end(p_round, p_operation)` | lead, see below | allowed at any step. On a finished round it returns the current state |
| `adjust`, `exclude` from 5.8 | lead | also while revealing, until the first place is shown. After that `55000 result is final` |

*See below:* any member may call `rally_reveal_next` and `rally_end` once no lead has given a sign of life for 30 minutes. As soon as
everything is on screen, any member may call `rally_end`. In all other cases `42501 lead required`. Before the reveal both answer
`55000 round not started`.

**The steps,** calculated from the round, always in this order:

1. The opening step.
2. For every open estimate station in plan order: the guesses, then the value with the points. If nobody guessed, only the value. A closed
   station has no step.
3. The places from last to first. Teams that share a place are shown together. Excluded teams appear without a place in the first of these
   steps. If every team is excluded, there is exactly one step.

A correction may change the number of place steps, but at that point none of them has been shown yet, so the counter stays valid.

**Who reads what while revealing.** Everybody gets the same step, in their own language, and nothing beyond it. That means:

- `value` is null until its step. Other teams' guesses are null until theirs. A team always sees its own guess.
- `hidden` is only a number. The snapshot must not contain the teams behind it, and no total of another team either.
- `summary` (how many teams solved each station, estimates with guesses) and the ranking exist only when the round is finished. FACT
  solutions stay out of both, a team that did not solve the puzzle can still try it alone (E-440).

**Late phones.** Station actions that arrive while revealing return the outcome `too_late`, not an error, so the queue empties itself. All
other playing actions fail with `55000 round is over`. Whoever leaves while revealing keeps coins and may read the result until it is deleted.

**Heartbeat.** While revealing, a lead's new `last_seen` counts as a change for everybody watching, although `version` stays the same.
Without it the other phones would offer the button after 30 minutes although the lead is there.

**Coins.** As in 4.6, judged when the reveal starts. Two new refusals for `rally_claim_reward`: `not_playing` for a lead without a team,
`places_open` when questions could be opened anywhere (`opens_on_site = false`). Estimates and own questions do not count towards the three
stations.

**Bonus for speed.** The fake server used to ignore `speed` from the plan (E-889). The calculation has to read it: `off`, `low` or `high`.

### 5.10 The planner, proposal for the server (R14, for R19)

The app side is built. It uses the port `RallyPlans` and nothing else, so the calls stay the five from 5.3. The fake server is
`lib/features/rally/data/in_memory/in_memory_plans.dart`. Nothing here is live, no migration exists.

**Four more values on `app.rally_plans`,** all nullable, because a plan made before the planner or outside it does not have them:

| Column | Values | Why |
|---|---|---|
| `occasion` | `birthday`, `company`, `bachelor_party`, `kids`, `just_so` | the first question. `audience` alone cannot tell a birthday from a company party, both are `adults` |
| `people` | 2 to 60 | the size the teams were suggested for. It is a guess by the planner, never a limit on who may join |
| `naming` | `teams`, `people` | who needs a phone. Null means `teams` |
| `starts_on`, `starts_at` | date and wall clock of the city, both nullable | the appointment is asked in the planner, not a second time in `rally_open_planned` |

`team_count` is already among the last settings of the round. `rally_open_planned` still takes its own `p_settings`; the app fills them from
the plan. The plan itself does not change when a round is opened from it (6.9).

**Rules the app relies on**

- A plan can be incomplete: without a title, without stations, with a date that has passed. Only limits are refused (6.9).
  `starts_on` in the past is therefore no error in `rally_save_plan`, but still is in `rally_open_planned`.
- `rally_save_plan` is called about a second after the last change, for as long as somebody is editing. One call carries the whole plan.
  A rate limit has to allow roughly 30 calls a minute for one account.
- A guest keeps drafts on the phone. After signing in they are created with `rally_save_plan` and a fresh `p_operation`, possibly several in
  a row.
- `40001` means another device was faster. The app reads the plan again and asks which version counts. "Keep mine as a copy" is a normal
  create, so at 50 plans it can end in `54000 plan limit`, and the draft then stays on the phone (T176).
- `rally_list_plans` returns the facts of today with every plan. The planner needs their position even for an archived fact, otherwise the
  route on the map has a hole (T175).

**What the planner does not send:** the search text, the position of the phone, the number of stories nearby. The meeting place goes along
as `start` with the name the person chose.

### 5.11 Own questions, stations without a question, messages and "save the route", proposal for the server (R15, for R19)

The app side is built. The contracts are `test/features/rally/support/own_station_contract.dart` and, for `createFromRound`,
`rally_plans_contract.dart`. The fake server that passes them is `lib/features/rally/data/in_memory/` (`round_stop.dart`,
`in_memory_at_station.dart`, `answer_check.dart`). Nothing here is live, no migration exists.

**A station has two independent parts.** The place is a fact or an own point with a name. The question comes from FACT, is an own one, or
is missing. Everything a person writes is plain text. Limits, counted in characters and not in bytes:

| Text | Limit | Text | Limit |
|---|---|---|---|
| name of an own place | 60 | text of a station | 500 |
| own question | 300 | message for afterwards (`player_note`) | 300 |
| one answer or choice | 80 | hint | 200 |
| choices | 2 to 6, exactly one is right | explanation | 500 |
| accepted spellings | 1 to 10 | numbers | up to 1,000,000,000, three decimals |

`rally_save_plan` accepts a half-finished question and refuses only what is over a limit (6.9). `rally_open_planned` refuses it with
`22023 plan not playable`, and does the same for an estimate that comes from FACT (T113).

**Freezing.** `rally_open_planned` copies everything into the round: place, point, question, choices, texts, message and solution. A later
change of the plan never reaches a round that exists. The choices are shuffled once per round, the same for all teams, and get their ids
*after* shuffling. With ids in the order of the plan, "a" would always be right, because the planner asks for the right answer first.

**What a snapshot contains, and when**

| Field | When | Why |
|---|---|---|
| `text`, name of the place, own question | from the start of the round | the walk has to work without a network. The app shows the text on arrival |
| `note` | once this team has settled the station: right, wrong, guessed, visited or skipped. Never when the lead closed it | T114. It may give the answer away or name the next place |
| `written_in` | whenever the lead wrote anything here | FACT does not translate it, the app says which language it is (T111). It also decides whether "report" is offered |
| `is_own` on the question | always | points, but no coins |
| solution of an own question | only when the round is finished, in the station summary | the answers page. For FACT questions no field exists at any time (E-440) |
| `opens_on_site` | always | see below |
| `plan` | only for the owner of the plan | the planner warns that an open appointment keeps its questions |

**A new state `visited`.** Arriving at a station without a question settles it. It earns 0 points and counts neither as skipped nor as
answered. It is left out of the highest possible score, of "answered" and of "right". Skipping it is still a skip.

**Checking an answer to an own question.** The two sides must agree, because an answer can wait on the phone without a network. The server
decides.

- *Choice:* the id. One attempt.
- *Text:* lower case, punctuation dropped, one leading article dropped (German and English), accents removed with the table of the name
  filter, `ue`, `oe`, `ae` like `ü`, `ö`, `ä`, number words up to twenty as digits. If both sides have at least 5 characters and contain no
  digit, one typo is allowed: a wrong, missing, extra or swapped neighbouring character. Two attempts.
- *Number:* digits or a number word up to twenty. "1,5" and "1.5" are the same in both languages, "1.200" is 1200 in German and 1.2 in
  English. Right means a distance of at most `tolerance`. Compare in thousandths, not as floating point: 1.4 next to 1.5 with a tolerance
  of 0.1 would fail. Two attempts.
- *Estimate:* as in 5.9, digits only.
- Something unreadable is `22023 answer does not fit` and costs no attempt.

FACT questions keep `private.puzzle_answer_is_right` unchanged. The generous check is only for own questions (D116).

**"Open questions only on site" is off.** `rally_answer` and `rally_hint` then accept the station that is next without an arrival, and set
`opened_by`. The order stays, the station after that is still refused. No arrival is needed, therefore no speed is measured and the speed
bonus is paid. Such a rally never pays coins, as in 5.9.

**Reporting.** `rally_report_station(p_round, p_station, p_reason, p_operation)`, for every member including guests, from the start of the
round until it is deleted. Reasons, table and daily limit are those of `rally_report_member`, both share the five a day. The server takes
the wording from its own copy, the phone never sends it: own place, text, question, choices, hint, explanation, message. The report
survives the deletion of the round, otherwise a lead could delete the evidence (D117). A station that consists of FACT texts only is refused.

**Word filter.** Title, team names and names of people go through the filter, as before. Questions, texts and messages do not: they are read
by invited people only, and a filter would refuse harmless ones ("Which Dick wrote Moby?"). As soon as a plan becomes a template (stage 3),
every one of these texts goes through the filter and through review.

**Deletion.** Own texts and solutions of a round go with the round, 30 days after its end. The plan stays with its owner until they delete
it or their account.

**"Save the route" (T143):** `rally_create_plan_from_round(p_round, p_title, p_language, p_operation)` returns the same as `rally_save_plan`.

- For every registered member of a finished quick round, also for somebody who left early. Guests get `42501`, strangers `P0002`.
- A planned round is refused with `22023`: its questions belong to the lead. The app does not show the button there.
- Stations in the order of the round, meeting place is its start, the FACT puzzles by puzzle and not by version. `team_count` is at least 2,
  `duration_min` that of the round. A fact archived since then is copied as well and shows up in the planner as gone (T101).
- `54000 plan limit` at 50 plans. The same `p_operation` returns the same plan.

## 6. App-Design

### 6.1 Wohin

Neues Feature `lib/features/rally/`, nicht in `challenges`. Eine Jagd allein gehört dem Gerät (ADR-007), eine Runde
dem Server. Verschiedene Wahrheit, verschiedene Regeln, kaum gemeinsamer Zustand. **Widerspruch, den ich melde:**
ADR-009 nennt für den Vertrag `challenges/domain`, `lib/features/README.md` zählt Gruppe und Lobby zu `challenges`.
Der Inhalt von ADR-009 bleibt vollständig gültig, nur der Ort ändert sich (D43).

### 6.2 Schnittstellen

Drei Ports, weil drei Dinge unabhängig voneinander gebraucht werden. Der erste ist mit Absicht schmal: Alles, was in
einer Runde passiert, ist **eine** Aktion.

```dart
abstract interface class RallyRounds {
  Future<RoundPreview> preview(RoundCode code);
  Future<RoundSnapshot> open(RoundRequest request, String operationId);
  Future<RoundSnapshot> join(RoundCode code, String name, String operationId);
  Future<RoundSnapshot?> current(); // die eigene Runde, sonst das letzte Ergebnis
  Future<RoundReply> act(RoundId id, RoundAction action, String operationId);
  Stream<RoundUpdate> watch(RoundId id); // Stand und Verbindung
}
```

- `RoundAction` ist versiegelt. Alle: `StartRound`, `ReportArrival(station, kind)`, `TakeHint(station)`,
  `AnswerStation(station, attempt, language, answer)`, `SkipStation(station)`, `LeaveRound`, `DismissResult`,
  `ClaimReward`, `ReportMember(member, reason)`. Leitung: `SetTeamCount`, `RemoveMember`, `MoveMember`, `RenewCode`, `CancelRound`,
  `EndRound`. Ein Ziel wird nicht gemeldet (4.3).
- `RoundReply` ist Ausgang (`applied`, `superseded` mit Kennung der Person, `tooLate`) und frischer Stand. Fehler sind `RallyFailure`
  (`nv1-rallye-faelle.md` 1.9).
- `watch` liest zuerst, hört dann zu, liest nach jeder Lücke und zum fälligen Zeitende neu. Wer die Runde anzeigt, weiß
  nichts von Kanal, Nachfragen oder Version.
- `RoundSnapshot` enthält nur, was diese Person sehen darf: `id`, `version`, `serverNow`, `state`, `mode`, `code`,
  `cityId`, `startPoint`, `startedAt`, `endsAt`, `limit`, Mitspieler (`id`, `name` oder leer, `team`, `isLead`, `isMe`,
  `isPresent`, `lastSeen`), Teams (`no`, `done`, `total`, `points`, `finished`), die Stationen des eigenen Teams in Reihenfolge (`no`,
  `factId`, `place`, `point`, `question`, `type`, `choices`, `hasHint`, `hint` oder leer, `state`, `attemptsUsed`,
  `answer` und wer sie gab, `points`, `explanation` oder leer), nach dem Ende `ranking` und `reward`. Stationen kommen
  erst mit dem Start. `explanation` ist nur nach einer richtigen Antwort gefüllt. Damit kann kein Widget die Lösung
  verraten.
- Stufe 2 ergänzt `appointments()` und die Aktionen `EnterRound`, `ChooseTeam`, für Leitungen `ChangeSettings`,
  `AssignTeams`, `RenameTeam`, `SetLead`, `CloseStation`, `AdjustPoints`, `ExcludeTeam`, `StartReveal`, `RevealNext(from)`,
  `EraseRound`, für alle `ReportStation`. `RoundReply` bekommt `stationClosed`.
- `RallyPlans` (Stufe 2) und `RallyLibrary` (Stufe 3) sind eigene Ports. Beide bekommen wie `RallyRounds` eine Attrappe und
  einen Vertragstest für beide Seiten.

Reine Logik in `domain`: `RoundClock` (Restzeit aus `server_now`), `RoundView` (welcher Bildschirm zu welchem Stand
gehört), `RallyPlanCheck` (die Prüfungen des Editors), `RouteFairness`. **Punkte rechnet die App nicht**, auch nicht
zur Probe.

Zwei Adapter machen die Naht echt: `SupabaseRallyRounds` und `InMemoryRallyServer`. Der zweite spielt den Server im
Speicher, mit Uhr und mehreren Geräten. Er braucht die Punkteregeln, und zwei Fassungen laufen auseinander. Darum
liegt eine Tabelle mit Beispielen (Eingaben, erwartete Punkte) als Datei da, gegen die der Fake **und** die
Datenbanktests laufen. Dazu kommt **ein** Vertragstest für beide (`nv1-rallye-faelle.md` 1.11), auf dem Gerüst von
`test/server_contract/`.

Der Fake kann echte Rätsel nicht auswerten, weil die App ihre Lösungen nicht kennt. Er bekommt einen eigenen Katalog
(ebenda).

### 6.3 Provider, Routen, Schalter

- `currentRoundProvider` fragt `current()` und hält den Stand, `roundActionsProvider` führt Aktionen aus und merkt die
  noch nicht gesendeten in Reihenfolge, jede mit ihrer Vorgangskennung, gebunden an Konto und Runde. Auf dem Gerät liegt
  nur diese Reihe, kein zweiter Stand. Das passt zu ADR-009. `account_data_wipe.dart` löscht sie mit.
- Seiten aus `rally` kennen weder Fakten noch Rätsel. Eingabefeld, Sammeln und „Mehr lesen“ setzt `lib/app/rally/` ein,
  wie es `lib/app/puzzles/hunt_puzzle_page.dart` heute tut.
- Routen: `/rally/new`, `/rally/join`, `/join/:code` (für den Link), `/rally/round` (Warteraum, Spiel, Auflösung und
  Ergebnis je nach Stand), `/rally/lead`, `/rally/plans`, `/rally/plans/:planId`, `/rally/library`,
  `/rally/library/:templateId`. Ein Bildschirm je Stand, kein eigener Weg, damit Zurück nie in einen vergangenen Stand
  führt.
- Schalter: Seit P124 gibt es `NEW_FEATURES` (`lib/app/new_features/`, hier `--dart-define=NEW_FEATURES=rally`). R7 nimmt
  diesen; wo unten und im anderen Dokument `RALLY=off|fake|on` steht, ist er gemeint, voreingestellt aus. Aus heißt: kein Knopf, keine Route, keine Verbindung.

### 6.4 Wiederverwenden

| Vorhanden | Wofür |
|---|---|
| `challenges/application/hunt_route_generator.dart`, `hunt_plan.dart` | Route vorschlagen, aber **nicht unverändert** (E-439): eigene Abstände, eigene Zahl der Stationen, Zeitprüfung, ausgeschlossene Fakten, verschobener Start. Die Jagd behält ihre Werte. Angebunden in `lib/app/rally/`, damit `rally` `challenges` nicht kennt |
| `challenges/domain/hunt_arrow.dart`, `hunt_navigation_aids.dart` | Pfeil und Entfernung |
| `puzzles/presentation/widgets/puzzle_answer_input.dart` | Eingabe, so wie sie ist: Sie nimmt Rätsel, Entwurf und zwei Rückrufe und kennt keine Sitzung (anders als hier zuerst stand). Eingesetzt nur aus `lib/app/` |
| `app/puzzles/hunt_puzzle_page.dart` | Muster für Station mit Rätsel, Sammeln und Weiter |
| `services/share/share_links.dart` | dritte Adresse `/join/<Code>` |
| `services/reachability/`, `core/types/operation_id.dart` | Netz und Wiederholung |
| `moderation/…` | Melden und Sperren, zwei neue Ziele |
| `creator/domain/place_search.dart` | Ortssuche im Editor. Zweiter Nutzer, sollte deshalb nach `services/` |
| `discovery` | Sammeln an der Station über den vorhandenen Weg |
| `progression/presentation/widgets/medal_section.dart` | Medaille erscheint, sobald der Server sie einschaltet |

### 6.5 QR-Code

Zeigen und Scannen sind zwei Fragen. Die Kameras von iOS und Android lesen QR-Codes ohne uns. Es reicht also, einen zu
**zeigen**, der `https://www.fact-guide.com/join/CODE` enthält. Dafür braucht es ein Paket, das nur rechnet, und einen
eigenen Zeichner. Öffnet der Link noch nicht die App, zeigt die Webseite groß den Code (J144).

### 6.6 So baut man eine Seite darauf (R3 bis R6)

**Die Seite** liest `rallyRoundsProvider` (`lib/features/rally/application/rally_providers.dart`) und sonst nichts. Ab Werk
sagt er bei jedem Aufruf `RallyUnavailable`, `lib/app/` setzt den echten ein. Sie zeigt, was `RoundView.of(stand, jetzt)` nennt;
`jetzt` und die Restzeit kommen aus `RoundClock`, Zahlen aus `RoundRules`. Einen neuen Stand übernimmt sie nur, wenn
`neu.replaces(alt)`. Wer da ist, steht in `present`, nicht in `members`: Dort stehen auch Gegangene, deren Antworten bleiben.

**Der Test** braucht keine eigenen Attrappen:

```dart
final RallyGame game = RallyGame(InMemoryRallyWorld());
final List<RallyPlayer> players = await game.running(2, teams: 1); // oder openWith(2) für den Warteraum
await tester.pumpWidget(ProviderScope(
  overrides: [rallyRoundsProvider.overrideWithValue(players.first.phone)],
  child: const MeineSeite(),
));
await players.last.arrive(1);   // das andere Handy
await tester.pumpAndSettle();   // und die Seite zeigt es
```

Ganz ausgeschrieben, mit zwei Handys nebeneinander: `test/features/rally/two_phones_test.dart`.

| Ich will | So |
|---|---|
| eine offene, laufende Runde | `game.openWith(3, teams: 2)`, `game.running(2, stationCount: 6)` |
| richtig, falsch, zweiter Versuch | `player.answer(1)`, `player.answer(1, right: false)`, `player.answer(1, attempt: 2)` |
| das Ergebnis | `player.playAll()` je Team, oder `player.act(const EndRound())` |
| Zeit vergehen lassen | `game.pass(const Duration(minutes: 40))` |
| kein Netz, wieder Netz | `player.fake.isOnline = false` |
| Server bucht, Antwort geht verloren | `player.fake.loseNextReply()` |
| ein bestimmter Fehler | `player.fake.failNext(const RoundFull())` |
| zweites Handy derselben Person | `await game.secondPhone(player)` |
| Gast, Englisch | `game.guest('Ben')`, `game.account('Ben', languageCode: 'en')` |
| Auswahl, Zahl, Kompass | `game.running(1, kind: StationKind.choice)` |

- **Die Uhr der Attrappe steht**, nur `game.pass` stellt sie. So bleibt am Testende kein Timer übrig. Für den Probebetrieb (R7)
  bekommt `InMemoryRallyServer` eine Uhr, etwa `DateTime.now`; dann meldet sich das Zeitende von selbst.
- Nach einer Aktion auf dem anderen Handy `pumpAndSettle` statt `pump`: Der Stand kommt über Stream und Provider, das sind
  zwei Bilder. Ein Abo auf `watch` im Widget-Test nie mit `await` kündigen (`unawaited(abo.cancel())`), sonst hängt der Test
  ohne Meldung. Beides ist beim Bauen passiert.
- **Die Sprache gehört zum Handy** (`server.phone(person, languageCode: …)`), nicht zum Beitritt. Nur die Antwort nennt ihre eigene,
  weil sie in der Reihe eine Umstellung überleben kann. Der echte Adapter liest die Sprache genauso beim Aufruf.
- **`watch` ist das Lebenszeichen.** Im Hintergrund abbestellen, beim Öffnen neu bestellen. Der Stream endet von selbst, wenn
  die Runde für diese Person vorbei ist, bei einer Entfernung mit `RemovedFromRound`.
- Vor jedem Aufruf eine Kennung bilden (`newOperationId()`) und bei einer **Wiederholung dieselbe** nehmen.
- Fehlt der Attrappe etwas, was der echte Server könnte, zuerst den Vertrag ergänzen (`rally_contract.dart`), nicht nur sie.
- **R7 schließt den Dienst an** (`rallyRoundsProvider` in `lib/app/`) und streicht ihn aus `_notInTheAppYet` in
  `test/app/production_connections_test.dart`. Vergisst es eins von beiden, schlägt dieser Test an.
- **Wem gehört was?** R4, R5 und R6 brauchen alle `currentRoundProvider`. Empfehlung: R4 legt ihn an, R5 die Reihe
  `roundActionsProvider`. Bis dahin bekommt jede Seite Stand und Rückrufe von außen. In R2 fehlen beide mit Absicht.

**Was R1 und R2 anders machen als hier zuerst geplant**

| Geplant | Gebaut | Warum |
|---|---|---|
| Punkte in `domain` | bei der Attrappe, `data/in_memory/round_scoring.dart` | Seiten dürfen `data` nicht lesen. So **kann** keine Punkte rechnen |
| `superseded` mit Name | mit Kennung, `stand.memberOf(id)?.name` | Quittungen speichern den Ausgang und sollen keine Namen tragen (D51) |
| `JoinRequest` mit Sprache | nur der Name | Sprache siehe oben. Die Bestätigung „ab 16“ (R4, R9) kommt dazu, wenn J141 entschieden ist |
| `mode`, Titel, Sprachen in Vorschau und Stand | fehlen | in Stufe 1 hätten sie nur einen Wert |
| kein Abruf der Coins im Port | Aktion `ClaimReward` | derselbe Weg mit Quittung wie alles andere |
| Fehlerliste 1.9 | dazu `HintNotAvailable`, `MoveNotPossible`, `RoundRequestRejected` | die Fälle standen im Plan, aber ohne Namen |

**Was R3 und R4 anders machen als geplant**

| Geplant | Gebaut | Warum |
|---|---|---|
| Generator der Jagd mit eigenen Werten (6.4) | eigener Generator in `lib/app/rally/round_route_planner.dart` | der der Jagd kennt weder Zeit noch zweites Team noch Verschieben des Starts; gemeinsam bliebe nur die Schleife |
| Start rückt, wenn weniger als 3 Stationen da sind | schon unter 5 (bei 30 min unter 3), aber nur, wenn der andere Fleck mehr hergibt | so macht es der Prototyp. Sonst bekäme eine Gruppe mit 60 min drei Stationen, obwohl acht um die Ecke liegen |
| Ausweichen bis 5 km (T56) | steht so da, wirkt aber nur bis etwa 3,5 km | die Gehzeit geht von der Dauer ab. Bei 90 min bleiben nach 3,5 km Luftlinie (68 min zu Fuß) noch 22 min, das sind drei Stationen |
| Abstände 100 bis 600 m zwischen aufeinanderfolgenden Stationen | mindestens 100 m zwischen **allen** | Team 2 läuft sie in anderer Reihenfolge |
| App siebt Schätzfragen vorab aus | nur über `type`, das Feld `evaluation_type` nennt der Server in den Fakten nicht | den Rest lehnt der Server ab, die App baut ohne sie neu (höchstens dreimal) |
| Vorschau lehnt ab, wer schon in einer anderen Runde ist | die Vorschau zeigt sie, erst der Beitritt lehnt ab (so ist auch R2) | die App weiß es aus `currentRoundProvider` und zeigt die zwei Knöpfe schon vorher. Gewechselt wird in einem Schritt (E-472) |
| Warteraum rechnet mit `clock.now`, wer starten darf | mit der Zeit des Stands; nach 3 min Stille wird vorher neu gelesen (E-470) | siehe E-470 |
| „Codes haben keine 0“ | „Das Zeichen 0 kommt in keinem Code vor.“ | passt für jedes Zeichen, auch für „O“ und „!“ |
| Gastgeber allein kann gehen und absagen | nur absagen | es wäre dasselbe |

**E-470, Schwere 2. Ein Wartender hielt den Gastgeber für still.** `mayStart` vergleicht `lastSeen` mit der jetzigen Zeit. Ändert
sich drei Minuten lang nichts, bekommt niemand einen neuen Stand, und der Knopf erschiene, obwohl der Gastgeber zusieht. Der
Server hätte den Start abgelehnt. *Lösung:* Die Seite liest nach Ablauf erst neu und rechnet dann mit `serverNow`. Ohne Netz
erscheint der Knopf nie. **Für R10:** `lastSeen` muss in jedem Abruf frisch sein, auch wenn sich `version` nicht ändert.

**E-471, Schwere 1. Der Code verriet, wo der Gastgeber wohnt.** Wer zu Hause startet, schickte seinen genauen Standort als
Startpunkt, und Vorschau und Warteraum zeigten ihn jedem mit dem Code. *Lösung:* Der eigene Standort verlässt das Handy nur auf ein
festes Gitter von rund 100 m gerundet (`RoundPoint.coarse`, höchstens etwa 71 m daneben). Fest und nicht zufällig, sonst käme die
Adresse im Mittel vieler Runden wieder heraus. Gerechnet wird die Route weiter mit dem genauen Ort. Ein auf der Karte gewählter
Punkt bleibt, wie er ist; dort steht, dass ihn alle genau so sehen, und die Karte beginnt selbst nur in der Nähe, damit niemand
seinen Standort ungewollt bestätigt. Zu einer Station gerückte Starts sind ohnehin öffentliche Orte. **Für R8:** `p_start` kommt
gerundet an, der Server darf daraus keine genaue Entfernung zur ersten Station ableiten.

**E-472, Schwere 2. Wer wechseln wollte, konnte am Ende in keiner Runde sein.** Erst gehen, dann beitreten waren zwei Aufrufe. War
die neue Runde inzwischen voll, war der alte Platz schon weg, beim Gastgeber samt Leitung. *Lösung:* `join` nimmt `leaveOther`.
**Für R8:** `rally_join` prüft zuerst alles, was den Beitritt verhindern kann (Code, Sperre, halbe Zeit, Platz, Name), und verlässt
erst danach die alte Runde, beides in einer Transaktion. Fürs Verlassen gelten die Regeln von `rally_leave`: Die Leitung wandert,
die letzte Person beendet die Runde. `p_leave_other` gehört zum Inhalt der Quittung, dieselbe Kennung mit anderem Wert ist
`22023 operation_id payload conflict`. Zeigt der Code auf die eigene Runde, wird nichts verlassen. Beide Runden in fester Reihenfolge
sperren (kleinere Kennung zuerst), sonst blockieren sich zwei Leute, die gegenläufig wechseln.

**So sind R3 und R4 angeschlossen** (R7)

- `roundSetupConnections` (`lib/app/rally/round_setup_connections.dart`) in `bootstrap.dart` einhängen: Konto, Fakten, Standort.
  Ohne sie werfen die drei Provider sofort. `askForRoundLocation(ref)` ist `onAllowLocation`.
- `QuickStartPage`, `JoinRoundPage`, `WaitingRoomPage` bekommen Wege nur als Rückrufe. `onShowRound` führt immer zu `/rally/round`,
  das nach `currentRoundProvider` den Warteraum oder das Spiel zeigt. Der Warteraum zeigt auch „abgesagt“, „abgelaufen“ und „nicht mehr
  dabei“ (`wasRemoved`).
- `map` und `attribution` wie beim Creator, `placeNear` und `cityName` aus Fakten und Städten, `nameSuggestion` aus dem Profil,
  `hasHuntWaiting` aus der Jagd, `onReport` über das Meldeblatt und danach `ReportMember`.
- Noch leer: `linkOf` und `pictureOf` (J144). Für die Frage nach dem Alter (J141) steht nur ein Kommentar in `join_round_page.dart`.
- `currentRoundProvider` behält nach einer Absage den Stand, bis `DismissResult` durch ist, und nach einer Entfernung
  `wasRemoved`, bis `acknowledgeRemoval()` kommt.

**Offen gehalten für Stufe 2** (2.10): `team` darf auch in einer laufenden Runde leer sein (`NoTeamView`), eine Station darf keine
Frage haben, und die Punkte einer Zeile der Rangliste haben die Teile `answers`, `estimates`, `speed`, `adjustment`.

### 6.7 Was R5 und R6 bereitlegen

**Die Seite.** `RallyRoundPage` (`lib/app/rally/rally_round_page.dart`) zeigt die ganze Runde ab dem Start bis zum Ergebnis. Sie
bekommt vier Dinge: `onClose`, `onOpenFact`, `onCreateAccount` und den Warteraum aus R4 als `waitingRoom`. Darunter liegt
`RoundPage` im Feature, die Karte, Eingabe und Fakt als Bausteine von außen bekommt. Den Warteraum gibt sie als ganze Seite weiter,
auch dann noch, wenn die Runde aus ihm heraus abgesagt wird: Er erklärt, was geschah.

**Die Reihe** (`application/round_actions.dart`) gibt zwei Zusagen: Eine Aktion geht mit derselben Kennung hinaus, bis der Server
geantwortet hat, und jede Antwort, die nicht zählt, hinterlässt einen `ActionNotice`. Geprüft mit 60 gewürfelten Runden
(`round_actions_chaos_test.dart`), in denen Netz, App und Antworten zufällig ausfallen. Nimmt man je Versuch eine neue Kennung oder
lässt die Hinweise weg, schlägt er an.

**Anders als geplant**

| Geplant | Gebaut | Warum |
|---|---|---|
| Karte auf dem Weg zum Umsehen | stehende Karte mit Nadel, dazu „Weg in Karten-App zeigen“ | die Karte ist die aus dem Editor für Geschichten, eine zweite bewegliche neben der Hauptkarte wäre teuer |
| Grund für fehlenden Zielbonus | ein Satz unter der eigenen Zeile im Endstand | E-476 |
| Abruf der Coins als Knopf | geschieht von selbst | niemand soll 20 Coins liegen lassen, weil er einen Knopf übersah |

**Funde**

- **E-475** Das Ende im Prototyp verspricht Gästen, was es nicht gibt: „Sichere dir deine 35 Münzen“ und „findest du die Orte von
  heute wieder“ (`rally-play.jsx:1916`). Nachträglich bekommt ein Gast nichts. Dazu heißen Coins dort Münzen.
- **E-476** Warum ein Team keinen Zielbonus bekam, weiß nur der Server, und der Stand sagt es nicht. Der Prototyp rechnete es auf dem
  Handy aus. Vorschlag an Dairen mit R8: ein Feld `speed_refused` je Zeile der Rangliste (`too_fast`, `too_many_reported`,
  `skipped`). Die App zeigt den Grund, sobald er im Stand steht (`RoundRank.speedRefused`), im Probebetrieb schon jetzt.
- **E-477** Die Wache zu J35 verbot Wörter wie „Freunde“ in jedem Text der App. Mit der Rallye stimmte sie nicht mehr, R7 hat sie
  gelöscht.

### 6.8 In der App (R7)

**Ausprobieren.** `flutter run --dart-define=NEW_FEATURES=rally --dart-define=RALLY_TRIAL=true`, dann „Spielen“ und „Mit Freunden oder
Familie“. Unter jeder Seite der Rallye liegt ein blauer Streifen „Probebetrieb ohne Server“. Er sagt, welche Antwort als richtig gilt,
fügt Mitspieler hinzu (Mia, Ben, Lea) und verschickt auf Wunsch eine Einladung, der man mit dem Code beitritt. Beendet man die App, ist
die Runde weg, denn der gespielte Server lebt nur im Speicher. Ohne `RALLY_TRIAL` sagt jede Seite, dass es gerade nicht geht. In einem
Release-Build ist der Probebetrieb eine Konstante `false` (`rallyTrialIsBuiltIn`), auch wenn jemand den Schalter mitgibt.

**Wo was liegt**, alles in `lib/app/rally/`:

| Datei | Aufgabe |
|---|---|
| `rally_composition.dart` | `rallyOverrides()` für `bootstrap.dart`, `ownRoundProvider`, `roundIsActiveProvider` und `rallyBackgroundProvider`. Hier schließt R10 den Server an, in `_roundsOf` |
| `rally_play_tab.dart` | „Alleine oder mit Freunden?“ vor der Schnitzeljagd, die eigene Runde, der Hinweis nach einer Entfernung |
| `rally_screens.dart` | die drei Seiten mit Karte, Orten, Namen und Meldeblatt |
| `round_pill_or.dart` | auf der Karte die Runde an der Stelle der Jagd |
| `rally_trial.dart`, `rally_trial_strip.dart` | der Probebetrieb |

**Ruhe.** `groupRoundRunningProvider` (in `challenges`) sagt, dass eine Runde läuft, und `huntRunningProvider` schließt sie ein. Daran
hängen Rundgang, Fragen des Creators, Ballon des Tages und Standort-Hinweise, sie ruhen also von selbst. Das Sammeln auf der Karte
geht weiter. Die Jagd selbst wird nicht angefasst und steht danach da wie vorher.

**Nach dem Start** öffnet die erste Antwort des Servers die Runde, wenn man auf der Karte steht. Wer schon woanders ist oder erst später
Netz bekommt, sieht die Pille und die Karte unter „Spielen“ und wird nicht unterbrochen.

**Anders als geplant**

| Geplant | Gebaut | Warum |
|---|---|---|
| `/join/:code` mit R7 | kommt mit R12 | ohne die Seite auf der Website führt kein Link dorthin |
| „Rallye planen“ in der Auswahl | fehlt | kommt mit Stufe 2, eine Karte ohne Ziel wäre ein leeres Versprechen |
| Knopf „Mit Einladungscode beitreten“ | „Mit Code beitreten“ | so nennt ihn die Einladung, und Eingeladene suchen genau diese Worte |
| Schalter `RALLY=fake` | `NEW_FEATURES=rally` und `RALLY_TRIAL=true` | ein Schalter für alle Funktionen (P124), der Probebetrieb extra |

**„Mehr lesen“** öffnet die Akte über der Karte. Zurück führt auf die Karte, die Pille wieder in die Runde.

**Funde**

- **E-473** Wer in eine andere Runde wechselte, verlor Antworten, die nach einem Aussetzer noch auf den nächsten Versuch warteten. Der
  Beitritt schickt sie jetzt vorher ab.
- **E-474** Die Einladung schickte Freunde zu einem Knopf „Mit Code beitreten“, der im Prototyp „Mit Einladungscode beitreten“ heißt.
  Ein Test hält beide Texte zusammen.
- **E-478** Der große Knopf der App brach bei größter Schrift im Wort. Behoben an der Quelle (`WholeWordText`), dazu in Jagd-Pille,
  laufender Jagd, Meldeblatt und der Rückfrage zum Abmelden.
- **E-479** Behoben, beides außerhalb der Rallye: „Mein Profil“ bleibt seit P121 bei größter Schrift ganz, und der Kartennachweis
  liegt seit E-752 bis E-754 frei über der Pille. `main_screens_large_text_test.dart` und `map_attribution_free_test.dart` prüfen es.

### 6.9 Pläne (R13)

Nur Logik, keine Seite. In der App ist nichts davon zu sehen. Alles liegt in `lib/features/rally/domain/`.

| Datei | Aufgabe |
|---|---|
| `rally_plans.dart` | der Port: `list`, `read`, `create`, `save`, `delete`. `SavedPlan` bringt die Fassung und die Fakten von heute mit |
| `entities/rally_plan.dart` | der Inhalt. Ort und Frage einer Station sind getrennt (Fälle 2.6), Zahlen stehen in Tausendsteln. Gleicher Inhalt ist gleich, das braucht das automatische Speichern |
| `entities/station_fact.dart` | ein Fakt für den Editor. Er kennt Frage und Hinweis eines FACT-Rätsels, nie die Lösung |
| `plan_rules.dart` | die Zahlen aus 2.1 und der Vorschlag je Zielgruppe |
| `rally_plan_check.dart` | alle Meldungen, ohne Texte. `isPlayable` für das Anlegen, `isSavable` für das Speichern |
| `plan_route.dart` | Länge, Dauer, `playingTime` für das Zeitlimit, `fairness` |
| `plan_replacements.dart` | Ersatz für eine rote Station |
| `station_order.dart` | in welcher Reihenfolge ein Team läuft. Die Attrappe nutzt dieselbe Funktion, auch in Stufe 1 |

**Für R14.** Der Port hat noch keinen Provider: Ohne Seite fragt ihn niemand, und `production_connections_test.dart` verlangt für jeden
einen Anschluss. `rallyPlansProvider` steht seit R16 in `rally_composition.dart` neben `rallyRoundsProvider`.
`InMemoryRallyPhone` ist beides, der Probebetrieb kann also dasselbe Handy nehmen. Kopieren ist `create` mit demselben Inhalt. Eine
Kennung gehört zu einem Speichern: Ändert sich der Inhalt, solange eines unterwegs ist, wartet der neue bis zur Antwort und bekommt
eine neue Kennung. Lädt die Person ihre Pläne und sind es `PlanRules.maxPlans`, sagt die App es vor dem Bauen. So gebaut, siehe 6.13.

„1,5“ und „1.5“ liest `readDigits` seit R15.

**Für R16.** `rally_open_planned` prüft mit `RallyPlanCheck(...).isPlayable`, dazu den Wortfilter für den Titel. `PlanHasErrors`
bekommt die Meldungen gleich mit, sie nennen ihre Station. Der Plan bleibt beim Anlegen unverändert.

**Funde**

- **E-740, Schwere 1. Zwei Geräte und ein Funkloch hätten eine Änderung verschluckt.** Der Plan kannte den Konflikt nur beim ersten
  Senden. Kam das Speichern an, die Antwort aber nicht, und speicherte dann das andere Gerät, bekam die Wiederholung dessen Fassung
  als Erfolg. Das nächste automatische Speichern hätte sie überschrieben. *Lösung:* Die Quittung merkt sich ihre Fassung; steht dort
  eine neuere, kommt `PlanConflict` (T172). Das gilt auch für `rally_save_plan`.
- **E-741, Schwere 2. Das Zeitlimit im Prototyp prüft den falschen Weg.** `validateTour` nimmt die Reihenfolge des Plans samt Rückweg.
  Die Uhr endet aber mit der letzten Station, und die anderen Teams laufen anders. Acht Stationen im Kreis brauchen 75 Minuten,
  gewarnt wird bis 82. Bei sechs Stationen in einer Linie und zwei Teams schweigt er bei 90 Minuten, obwohl Team 2 dafür 98 braucht.
  *Lösung:* das langsamste Team bis zu seiner letzten Station (T177, J235).

### 6.10 Die geplante Runde (R16)

Aus einem gespeicherten Plan wird eine Verabredung: Termin, Handys, Gästeliste, Teams, Anwesenheit und der Start. Nach dem Start
läuft das Spiel aus Stufe 1 mit bis zu acht Teams. Leiten unterwegs ist R17, das Finale R18.

**Was gegenüber `nv1-rallye-faelle.md` 2.3 und 2.4 neu ist.** J241 macht ein Handy je Team zur Vorgabe, auch bei Erwachsenen. Der
alte Text schloss dabei Gästeliste und Los aus. Die Spielleitung braucht aber beides:

- `RoundNaming.teams`: Die Gäste stehen nur als Namen auf der Liste der Spielleitung. Sie streicht, wer fehlt, und lost die Namen auf
  die Teams. Die Handys treten ohne Namen bei und wählen danach ihr Team. Einen Namen hat nur die Spielleitung, damit alle wissen, auf
  wen sie warten.
- `RoundNaming.people`: Jede Person tritt mit eigenem Handy und Namen bei. Die Liste hilft nur beim Zuordnen.
- Umstellen geht, solange außer der Spielleitung niemand beigetreten ist. Danach passten Plätze und Namen nicht mehr zusammen.

**Randfälle**, festgelegt vor dem Bauen:

| Lage | Was passiert |
|---|---|
| Gast kommt nicht | Bei einem Handy je Team streicht ihn die Spielleitung unter „Wer fehlt?“, er kommt nicht in den Lostopf. Mit eigenem Handy gilt er von selbst als nicht da, wenn er die Runde 12 h nicht geöffnet hat |
| Gast kommt zu spät, Runde läuft | Mit eigenem Handy öffnet er die Runde und ist im vorgesehenen Team, sonst im kleinsten. Bei einem Handy je Team läuft er einfach mit, die App muss davon nichts wissen |
| Gast kommt zu spät, noch nicht gestartet | Die Spielleitung holt den Namen mit einem Tipp zurück. Nach dem Losen landet er im kleinsten Team, ohne dass neu gelost wird |
| Gast sagt ab | Name von der Liste nehmen. Wer schon beigetreten ist, kann selbst gehen. Sein Eintrag wird frei |
| Gast hat kein Handy | Genau dafür ist ein Handy je Team die Vorgabe. Bei eigenen Handys zeigt „Wer fehlt?“ den Namen ohne Haken; die Spielleitung stellt vor dem Beitritt anderer um |
| Gast steht doppelt auf der Liste | „Jana“ und „jana“ sind derselbe Eintrag, das Feld sagt es beim Hinzufügen. Zwei echte Janas brauchen einen Zusatz, „Jana M.“ |
| Handy vor dem Start gewechselt | Das alte gibt sein Team frei („Anderes Team wählen“), oder die Spielleitung trennt es |
| Handy mitten im Spiel leer | Ein anderes Handy tritt mit dem Code bei und wählt das Team. War das alte in den letzten 3 Minuten noch da, kommt `TeamTaken`, sonst fragt die App nach und übergibt. Stationen und Punkte bleiben. Die Spielleitung kann jederzeit trennen (J292) |
| Altes Handy kommt zurück | Es sieht „Ein anderes Handy spielt jetzt für euer Team“ und darf nichts mehr abgeben. Was noch in seiner Reihe wartet, lehnt der Server ab |
| Spielleitung verliert das Netz | Liste und Teams bleiben lesbar, Ändern und Starten braucht Netz, das steht auf der Seite. Eine laufende Runde braucht die Spielleitung nicht |
| Handy der Spielleitung leer vor dem Start | Mit demselben Konto auf einem anderen Handy geht es weiter, alles liegt auf dem Server. Sonst startet niemand: Drei Minuten Stille wie im Schnellstart reichen hier nicht, sonst startete ein Gast am Abend vorher (J294). Eine Vertretung bringt R17 |
| Termin verstreicht | Die Karte sagt „Der Termin ist vorbei“ und bietet einen neuen an. Starten geht weiter. 30 Tage danach gilt die Runde als abgesagt, ohne Termin 90 Tage nach dem Anlegen |
| Ein Team hat kein Handy oder keine Leute | `TeamEmpty` nennt die Nummern. „Ohne Füchse starten“ lässt sie weg, ihre Namen kommen in die kleinsten übrigen Teams. Unter zwei Teams geht es nicht |
| Zu wenige für zwei Teams | „Für zwei Teams braucht ihr mindestens zwei Leute“, der Knopf bleibt aus. Reicht es nur für weniger Teams, führt ein Knopf dorthin |
| Jemand ohne Konto | Spielt mit wie in Stufe 1, Coins gibt es keine. Anlegen und leiten geht nur mit Konto |
| Kinder ohne eigenes Handy | Ein Handy je Team. Bei Kindern und Schulklassen sieht nur die Spielleitung die Namen, auch das eigene Teamhandy nicht (J293) |
| Spielleitung geht oder löscht ihr Konto | Die am längsten beigetretene Person mit Konto übernimmt, wie in 2.8. Die Gästeliste erbt sie nicht, die ist weg |
| Runde vorbei oder abgesagt | Die Gästeliste ist im selben Schritt gelöscht |
| Jemand spielt gerade eine andere Runde | Eine Verabredung stört nicht. Startet sie, gilt die Person als nicht da, und „Mitspielen“ sagt ihr, dass sie erst die andere verlassen muss |
| Zwei Teams tippen auf dasselbe Team | Das erste bekommt es, das zweite `TeamTaken` und die übrigen Teams |
| Alle Teams mit Handy sind fertig, eins hat gerade keins | Die Runde bleibt offen, bis die Spielleitung sie beendet oder die Zeit um ist. Sonst wäre sie vorbei, während jemand das Ersatzhandy holt |

**Daten sparsam.** Von Gästen gibt es einen Vornamen oder Spitznamen bis 20 Zeichen, sonst nichts: keine Nummer, kein Kontakt aus dem
Telefonbuch. Die Liste sieht die Spielleitung, dazu jedes Teamhandy die Namen seines eigenen Teams.

**Was man sieht.** Unter „Spielen“ steht „Rallye verabreden“, sobald es einen fertigen Plan gibt, und jede Verabredung als Karte. Das
Anlegen fragt nacheinander nach Plan (nur bei mehreren), Handys, Termin, Gästen, Teams und Namen. Danach kommt „Deine Rallye“ mit Termin,
Code und einer Einladung, in der Tag, Uhrzeit und Treffpunkt stehen. Am Treffpunkt sind es drei Schritte: „Wer fehlt?“, „Eure Teams“,
„Ein Handy für jedes Team“. Eingeladene sehen den Termin, warten aufs Los, wählen ihr Team und landen mit dem Start im Spiel.

| Datei | Aufgabe |
|---|---|
| `domain/entities/planned_round.dart`, `guest_match.dart` | Termin, Einstellungen, Gästeliste, Vergleich der Namen |
| `data/in_memory/in_memory_planned.dart` | der gespielte Server dazu; was die Datenbank braucht, steht in 5.7 |
| `application/open_appointment.dart` | die Verabredungen und die geöffnete. Sie stehen **neben** `currentRoundProvider`, erst mit einem Team im Spiel geht die Runde dorthin über |
| `application/round_planning.dart` | die Antworten beim Anlegen |
| `presentation/pages/plan_round_page.dart`, `meet_page.dart` | `/rally/plan` und `/rally/meet/:id` |
| `presentation/widgets/meet_*.dart` | Leitung, Eingeladene, Frageblätter und gemeinsame Teile |

**Pläne in der App.** `rallyPlansProvider` ist angelegt und in `rally_composition.dart` angeschlossen. Ohne Server gibt es keine Pläne und
damit keine Karte. Im Probebetrieb liegt ein Beispielplan bereit (`trialPlanOf`: fünf nahe Rätsel in der Stadt mit den meisten), Mitspieler
nehmen sich freie Teams, und „Zu einer Verabredung einladen lassen“ zeigt die Seite der Gäste. Der Beispielplan steht
seit R14 neben den eigenen (6.13).

**Noch nicht drin.**

- Leiten unterwegs steht in 6.11, das Finale bringt R18 (J245).
- `onlyGuests` („Nur Namen von der Liste“) kann der Server, einen Schalter gibt es nicht. Bei einem Handy je Team ergibt er keinen Sinn.
- Das Zeitlimit kommt aus dem Plan und lässt sich in der Runde nicht ändern. `speed` zählt seit R18, `opensOnSite` seit R15 auch beim Antworten.
- Eigene Orte und Fragen gehen seit R15 (6.14), Schätzfragen seit R18.

**Zeichen.** Seit P140 Teil 4 stehen hier eigene Zeichen (`outing_symbols.dart`, `book_symbols.dart`), Material-Icons nur noch dort, wo man
etwas bedient: Kalender, Gästeliste, Handy, zwei Fahnen für die Teams, Würfel, Hand und Stift für die Einteilung, ein Kalender mit
Kreuz für den vergangenen Termin, der Schuh für „läuft schon“. Beim Satz über die Coins steht die Münze, ohne Konto der Rucksack. Nur die
Teams haben noch ihr farbiges Kürzel (`TeamFlag`), dort gehört das gezeichnete Tier hin.

**Funde**

- **E-826, Schwere 2, behoben. Der Tempo-Bonus kannte nur zwei Plätze.** Stufe 1 hat höchstens zwei Teams, die Liste der Boni war so lang.
  Mit dem dritten Team im Ziel wäre das Ergebnis abgestürzt. *Lösung:* 50, 30, 20 und ab dem vierten 10.
- **E-827, Schwere 1, behoben. Ein Handy je Team schloss Gästeliste und Los aus.** So stand es in den Fällen 2.4, gedacht für den
  Kindergeburtstag. Seit J241 ist es die Vorgabe für alle, und zwölf Erwachsene hätten ihre Teams auf Papier auslosen müssen. *Lösung:*
  Die Namen stehen auf der Liste der Leitung und werden dort verteilt, die Handys bleiben namenlos.

### 6.11 Unterwegs leiten (R17)

**Was die Spielleitung sieht.** Oben die Restzeit, darunter drei Knöpfe: Nachricht, Station schließen, Zeit. Meldet sich ein Team 20
Minuten nicht oder wird die Zeit knapp, steht das als Karte darüber, mit einem Knopf zur passenden Antwort. Dann kommen die Teams mit
Fortschritt, nächster Station und letztem Zeichen. Alles Seltene liegt hinter „Mehr“: Ersatzhandy, noch jemanden dazuholen, wer mitleitet,
beenden. Punkte ändern, außer Wertung und Handy trennen hängen am Team, das man antippt.

Wer mitspielt, bleibt im Spiel und kommt über „Rallye leiten“ dorthin und mit „Zum Spiel“ zurück. Wer nur leitet, sieht die Ansicht direkt
auf der Seite der Verabredung.

**Was die Teams sehen.** Eine Karte oben im Spiel, bis jemand „Gelesen“ tippt. Mehrere Neuigkeiten stehen in einer Karte, von mehreren
Verlängerungen nur die letzte. Ist die Karte gerade nicht im Bild, sagt es eine kurze Zeile unten. War die App zu, steht alles beim nächsten
Öffnen da, und die Karte der Rallye im Spielen-Tab heißt so lange „Neues von der Spielleitung“.

**Randfälle**, durchgespielt:

| Lage | Was passiert |
|---|---|
| Nachricht kommt, während das Handy kein Netz hat | Der Server hält sie bereit, bis sie gelesen ist. „Gelesen“ gilt auf dem Handy sofort und geht mit dem nächsten Netz hinaus |
| Die Leitung spielt selbst mit und schickt eine Nachricht | Ihr Team gilt als gelesen, sie hat den Text ja geschrieben. Sonst bliebe „Gelesen: 2 von 3“ stehen (P146). Der Server muss es genauso zählen |
| Senden ohne Netz oder mit verlorener Antwort | Die Leitung sieht den Fehler und tippt noch einmal. Dieselbe Aktion trägt dieselbe Kennung und zählt nur einmal, auch bei Punkten (T132) |
| Zwei Leitungen verlängern gleichzeitig | Beide schicken „die erste Verlängerung“. Es gibt 15 Minuten dazu, nicht 30 |
| Station geht zu, ein Team ist auf dem Weg dorthin | Es sieht sofort die nächste und den Grund. Wer dort schon Punkte hatte, verliert sie, das steht in der Rückfrage |
| Eine Antwort für die geschlossene Station wartet noch in der Reihe | Sie zählt nicht, das Team liest „Eure Antwort zählt dort nicht mehr“, die Reihe geht weiter |
| Die geschlossene Station war die letzte offene | Die Rückfrage sagt vorher, dass die Rallye damit zu Ende ist |
| Team ist 20 Minuten still | Hervorgehoben, ab genau 20:00. Ist es fertig, nicht: Dann darf das Handy in die Tasche |
| Die Leitung selbst hat kein Netz | Gemessen wird mit der Serverzeit des letzten Stands. Sonst wären nach 20 Minuten alle Teams „still“ (E-861) |
| Mehr Abzug als Punkte | Das Team steht bei 0, eine spätere Gutschrift rechnet von der wahren Summe weiter (S29) |
| Team außer Wertung | Es spielt weiter, bekommt seine Coins und steht im Ergebnis ohne Platz. Zurücknehmen stellt alles wieder her |
| Spielleitung fällt aus | Wer mitleitet, kann alles. Geht die erste Leitung, übernimmt jemand, der schon mitleitet, sonst wie in 2.8 |
| Jemand wird abgesetzt, während die Ansicht offen ist | Er landet im Spiel oder bei der Verabredung. Tippt er im selben Moment noch etwas, lehnt der Server es ab und die App sagt, warum |
| Handy eines Teams ohne Namen soll mitleiten | Bei einem Handy je Team steht dort „Handy von Team Füchse“, gefragt wird „Mit diesem Handy mitleiten?“ |
| Leitung ohne Team, einem Team fehlt ein Handy | Sie darf mit ihrem einspringen (J305) |
| Löschen nach dem Ende | Für alle weg, Namen eingeschlossen. Nicht abgeholte Coins sind vorher gebucht (J306) |

**Reicht die Zeit?** `forecastFor` rechnet den Weg über die offenen Stationen mit dem Tempo der Zielgruppe und die Zeit an jeder Station. Wo
ein Team gerade ist, weiß die App nicht, der Weg zur nächsten Station fehlt also. Die Schätzung ist eher zu kurz, deshalb heißt es „nach Plan“.

| Datei | Aufgabe |
|---|---|
| `domain/entities/round_lead.dart` | Neuigkeiten, Korrektur, die Sicht der Leitung |
| `domain/lead_forecast.dart` | Schätzung der Restzeit |
| `data/in_memory/in_memory_leading.dart` | der gespielte Server dazu, siehe 5.8 |
| `application/news_reading.dart` | was hier gelesen ist, auch ohne Netz |
| `presentation/widgets/lead_run_view.dart`, `lead_run_sheet.dart`, `lead_questions.dart` | die Ansicht, das Blatt mit den Fragen, die längeren Fragen |
| `presentation/widgets/round_news_card.dart` | die Karte der Teams |

`meet_host.dart` ist aufgeteilt: Start am Treffpunkt in `meet_host_start.dart`, die Verabredung in `meet_host_home.dart`, das Blatt in
`meet_host_sheet.dart`.

**Probebetrieb.** Läuft eine geplante Rallye, die man leitet, hat der Streifen zwei Knöpfe mehr: 20 Minuten vorspulen und einem gespielten
Team das Netz nehmen. Die Gespielten lesen Nachrichten. Lässt man sich einladen, leitet Mia und macht Nachricht, Verlängerung, Korrektur und
Schließen einmal vor. Der Beispielplan hat dafür 60 Minuten Zeitlimit.

**Noch nicht drin.** Ein vorgeschlagener Grund für eine Korrektur wird als Text gespeichert und erscheint überall in der Sprache der Leitung.
Die vier fertigen Nachrichten zeigt dagegen jedes Handy in seiner eigenen.

**Funde**

- **E-857, Schwere 2, behoben in den Regeln.** `nv1-rallye-faelle.md` 2.3 und T126 gaben der Leitung ohne Team sofort alle Antworten, 4.5
  auch die Punkte. J245 sagt das Gegenteil. *Lösung:* Ihr Stand enthält beides nicht.
- **E-858, Schwere 2, behoben in R18.** Ohne Auflösung stand das Ergebnis in dem Moment fest, in dem das letzte Team fertig war. Eine
  Korrektur für dieses Team kam dann zu spät. *Lösung:* das Finale (6.12).
- **E-859, Schwere 1, behoben. Verlorene Antwort hätte Punkte doppelt gebucht.** `RoundSending` vergaß die Kennung einer Aktion, sobald eine
  andere dazwischenkam. *Lösung:* Was sich summiert (`RoundAction.addsUp`), behält seine Kennung, bis eine Antwort da ist.
- **E-860, Schwere 2, behoben. Mit mehreren Leitungen stimmte „die Leitung“ nicht mehr.** Gehen, Absetzen, Mitspielerliste und Namen fragten
  nach der einzigen Leitung und hätten Vertretungen ihr Team genommen. *Lösung:* `isHost` für die erste, `isLead` für alle.
- **E-861, Schwere 2, behoben.** Ohne Netz hätte die Leitung nach 20 Minuten jedes Team für still gehalten.
- **E-862, Schwere 2, behoben.** Eine geschlossene Station zählte in der Karte der Runde, im „3 von 8“ und im Ergebnis noch mit.
- **E-863, Schwere 3, behoben (R16).** Wer nur geleitet hatte, sah im Ergebnis „0 Punkte“ und eine leere Karte mit Stationen.
- **E-864, Schwere 3, behoben (R12, R16).** Rückfragen brachen bei 320 × 568 und Schrift 3,0 mitten im Wort um („Abbrech/en“).

### 6.12 Das Finale (R18)

**Was man sieht.** Sind alle fertig, steht auf jedem Handy „Gleich wird aufgelöst“. Die Leitung hat unten einen großen Knopf, der sagt, was
als Nächstes kommt, und blättert für alle.

1. **Schätzfrage.** Die Tipps stehen als Fähnchen auf einem Zahlenstrahl. Beim nächsten Tippen fährt ein goldener Strich an die richtige
   Stelle, darunter ordnen sich die Teams nach Abstand, mit ihren Punkten.
2. **Siegerehrung.** Vom letzten Platz nach vorn, mit jedem Tippen einer. Was noch fehlt, ist ein gestrichelter Rahmen mit „Noch geheim“.
3. **Das Siegerteam**, groß mit seinem Tier und den Namen, wenn das Handy sie sehen darf.

Danach kommt das Ergebnis: Coins und warum es welche gibt oder nicht, der Endstand mit allen Korrekturen und ihrem Grund, dann „Die
Antworten“ mit jeder Station. Bei Schätzfragen steht der echte Wert und wer am nächsten dran war. Bei FACT-Rätseln steht, wie viele Teams
sie wussten. Die Lösung eines FACT-Rätsels bekommt nur, wer sie gefunden hat (E-440).

**Bewegung.** Nur der Strich fährt, und ein neuer Platz kommt sanft herein. Mit reduzierter Bewegung steht beides sofort da. Die Vorlesehilfe
sagt jeden neuen Platz an, auf den Handys der Teams auch, ohne dass jemand tippt.

**Randfälle**, durchgespielt:

| Lage | Was passiert |
|---|---|
| Leitung ist 30 Minuten still | Jedes Handy bekommt den Knopf zum Blättern und den Satz, warum. Meldet sie sich wieder, blättert sie |
| Alles liegt offen, die Leitung geht einfach weg | Jede Person darf abschließen (J318). Sonst bliebe das Finale bis zu zwölf Stunden offen |
| Niemand blättert | Zwölf Stunden nach dem Start ist die Rallye von selbst beendet, das Ergebnis steht da |
| Zwei Leitungen tippen gleichzeitig | Es geht einen Schritt weiter, die zweite sieht den neuen Stand |
| Eine Person tippt doppelt | Der Knopf nimmt nach jedem Schritt 0,7 Sekunden lang nichts an. Zurück geht es nicht, also darf nichts durchrutschen |
| Blättern mit einer Tastatur | Enter blättert, je Druck eine Seite. Der Rahmen steht nach der Pause wieder auf dem Hauptknopf (P146) |
| Handy ohne Netz oder App zu | Beim nächsten Öffnen steht es beim Schritt, den alle sehen. Die Karte unter „Spielen“ heißt so lange „Eure Rallye wird aufgelöst“ |
| Antworten hängen noch in einem Handy ohne Netz | Sie kommen zu spät und zählen nicht. Die Rückfrage nennt vorher die Teams, die unterwegs oder länger nicht verbunden sind |
| Jemand geht mitten im Finale | Behält Coins und findet das Ergebnis später. Geht die letzte Leitung, übernimmt jemand mit Konto. Gehen alle, ist die Rallye beendet |
| Schätzstation geschlossen | Kein Schritt, keine Punkte, auch nicht für schon abgegebene Tipps |
| Niemand hat getippt | Gleich der echte Wert, mit „Hier hat kein Team getippt“ |
| Nur ein Team hat getippt | 100 Punkte, wie S23 |
| Gleichstand | Teams auf demselben Platz kommen zusammen dran. Teilen sich zwei den ersten, stehen beide groß als Siegerteams da |
| Alle auf Platz 1 | Ein einziger Schritt, alles offen |
| Nur ein Team in der Wertung | Ein Schritt mit dem Siegerteam, die anderen ohne Platz darunter |
| Alle außer Wertung | Ein Schritt ohne Siegerteam, dann das Ergebnis |
| Leitung will nach dem ersten Platz noch Punkte ändern | Geht nicht mehr (J317), der Knopf ist weg |
| Die Leitung hat es eilig | „Direkt zum Ergebnis“, mit Rückfrage |

**Schätzen unterwegs.** Ein Feld für eine Zahl, „Eure Zahl“. Die App versteht 1.500 und 1,5 je nach Sprache und lehnt ab, was keine Zahl ist.
Es gibt genau einen Tipp und keinen Hinweis. Danach steht da: „Euer Tipp steht. Wie nah ihr dran seid, zeigt das Finale.“

**Coins.** Vor dem Start sagt die App, dass sie bekommt, wer mit seinem Konto spielt. Danach steht im Ergebnis, was gebucht wurde, oder der
Grund: nur geleitet, zu wenige FACT-Rätsel, Fragen überall offen, heute schon bekommen, Gast.

| Datei | Aufgabe |
|---|---|
| `domain/entities/round_reveal.dart` | die Schritte, Schätzergebnis, Zusammenfassung je Station |
| `domain/typed_number.dart` | liest eine getippte Zahl nach der Sprache |
| `data/in_memory/in_memory_reveal.dart` | der gespielte Server dazu, siehe 5.9 |
| `presentation/widgets/reveal_page.dart` | die Seite, für Leitung und Teams dieselbe |
| `presentation/widgets/reveal_start.dart`, `reveal_estimate.dart`, `reveal_places.dart` | die drei Arten von Schritten |
| `presentation/widgets/reveal_parts.dart` | Zeilen mit Platz und Punkten, das Siegerteam. Das Ergebnis benutzt sie auch |
| `presentation/widgets/guess_card.dart` | Feld und Karte an der Station |
| `presentation/widgets/round_answers.dart` | „Die Antworten“ im Ergebnis |
| `presentation/widgets/lead_sheets.dart` | Fragen und Senden, gemeinsam für unterwegs und Finale |

**Probebetrieb.** Der Beispielplan hat an der zweiten Station eine Schätzfrage, die Gespielten tippen 6500, 9100 und 12000. Als Leitung blättert
man selbst. Lässt man sich einladen, blättert Mia alle 12 Sekunden. Nimmt man ihr mit dem Streifen das Netz und spult zweimal vor, darf man
selbst blättern.

**Noch nicht drin.** Ein Tipp nimmt nur Ziffern, „eine Million“ in Worten nicht. Schätzfragen anlegen und antworten ohne Ankunft geht seit
R15 (6.14).

**Funde**

- **E-889, Schwere 2, behoben (R16).** Der gespielte Server rechnete den Bonus fürs Ankommen immer mit „niedrig“, auch wenn im Plan „hoch“ oder
  „aus“ stand.
- **E-890, Schwere 2, behoben (Regeln).** T135 zählte nur einen Schritt für die ganze Siegerehrung. Dann ist mit einem Tippen alles
  verraten. *Lösung:* ein Schritt je Platz, je Schätzfrage zwei (J316).
- **E-891, Schwere 2, behoben (Regeln).** Korrekturen waren in der ganzen Auflösung erlaubt. Ein Team, das gerade gefeiert hat, hätte seinen
  Platz verlieren können. *Lösung:* bis zum ersten aufgedeckten Platz (J317).
- **E-892, Schwere 2, behoben.** Ein Doppeltipp auf „Nächster Platz“ hätte zwei Plätze auf einmal gezeigt, denn der zweite nennt schon den neuen
  Schritt. *Lösung:* 0,7 Sekunden Pause nach jedem Schritt.
- **E-893, Schwere 3, behoben (R5).** Der große rote Knopf im Spiel war 44 statt 48 Punkte hoch.
- **E-894, Schwere 3, behoben (R5, R6).** Bei 320 × 568 und Schrift 3,0 brachen Teamname im Ergebnis und Textknöpfe mitten im Wort um.
- **E-895, Schwere 3, behoben (R17).** Im Probebetrieb spielten die Teams nicht, wenn jedes Team ein Handy hat: Die gespielte Person hielt ihr
  eigenes namenloses Handy für einen Menschen und wartete auf ihn.

### 6.13 Eine Rallye planen (R14)

**Was man sieht.** Oben die Karte, unten eine Frage, genau wie beim Rundgang: Anlass, Leute, Treffpunkt, Termin, Dauer. Vor dem Treffpunkt
liegen alle Geschichten der Stadt als Punkte da. Bei der Dauer steht der Weg schon auf der Karte und wächst beim Ziehen am Regler. Danach
kommt die Übersicht: eine Zeile je Antwort, jede führt zu ihrer Frage und wieder zurück. Stationen lassen sich tauschen, entfernen,
dazunehmen und umsortieren, per Knopf, über die Nummer auf der Karte oder mit eigenen Befehlen der Vorlesehilfe. „Rückgängig“ nimmt Schritt
für Schritt zurück.

„Gäste einladen“ führt zur Verabredung (6.10). Sie fragt nur noch nach Gästen und Namen, nach dem Termin nur, wenn er vorbei ist.

**Wie der Vorschlag entsteht** (`plan_suggester.dart`). Der Anlass bestimmt die Zielgruppe und damit Tempo und Abstand, die Dauer die Anzahl.
Gesucht wird ein Rundweg um den Treffpunkt mit gleichmäßigen Wegen und ohne zwei Stationen am selben Fleck, höchstens zehn Prozent über der
Dauer. Etwa vier Leute je Team, zwei bis acht Teams. Dieselbe Eingabe ergibt immer denselben Weg.

**Randfälle**, durchgespielt:

| Lage | Was passiert |
|---|---|
| Rund um den Treffpunkt gibt es weniger als drei Stationen | Der Ort wird nicht genommen. Ein Satz sagt, wie viele es sind, die Frage bleibt offen |
| Eine Stadt ganz ohne Geschichten | Satz mit „Woanders“ darunter, nie eine leere Karte mit „Weiter“ (T108) |
| Der Treffpunkt liegt in einer anderen Stadt | Der Plan gehört ab dann zu ihr, die Stationen auch |
| Kein Netz | Fragen gehen, solange die Geschichten geladen sind. Der Entwurf liegt am Gerät und geht später von selbst hinaus |
| Kein Netz beim Öffnen eines Plans | Es gilt, was die Liste noch weiß |
| Kein Standort | Der Planer braucht keinen. Die Karte beginnt in der Stadt |
| Karte braucht länger als das Blatt | Sie fährt los, sobald sie da ist. „Auf der Karte wählen“ zeigt die zweite Karte erst, wenn sie gezeichnet ist (P146) |
| Heute, aber die Uhrzeit ist schon vorbei | Der Satz dazu steht bei der Uhrzeit, und die Uhrzeit wird nicht genommen |
| App mitten in den Fragen beendet | Unter „Spielen“, „Rallye planen“ steht der Entwurf ganz oben und geht bei der offenen Frage weiter (T106) |
| Als Gast | Alles geht, auch das Behalten. Erst „Speichern“ verlangt ein Konto, danach steht alles noch da |
| Eine Geschichte ist weg | Hinweis mit „Ändern“, „Gäste einladen“ ist so lange gesperrt (T175) |
| Auf zwei Geräten geändert | „Diese als Kopie behalten“ oder „Die andere nehmen“. Bei 50 Plänen bleibt die Kopie auf dem Handy (T176) |
| Auf einem anderen Gerät gelöscht | „Als neue Rallye speichern“ oder „Auch hier löschen“ |
| Zwei oder drei Leute | „Gleich losspielen“ führt zur schnellen Runde |
| Anlass, Treffpunkt oder Dauer in der Übersicht geändert | Der Weg entsteht neu. Stationen mit etwas Eigenem bleiben (6.14), alles andere holt „Rückgängig“ zurück |

| Datei | Aufgabe |
|---|---|
| `domain/plan_occasion.dart`, `plan_suggester.dart`, `plan_editing.dart` | Anlass, Vorschlag, Umbauen |
| `domain/entities/plan_draft.dart`, `data/key_value_plan_draft_store.dart` | der Entwurf und wo er liegt, je Konto getrennt |
| `application/plan_drafts.dart` | Entwürfe, automatisches Speichern, Konflikt, Anmelden |
| `application/rally_planner.dart` | Schritt, Antworten, Rückgängig |
| `application/plan_facts.dart` | was der Planer über Geschichten weiß. Der Titel ist nicht dabei (J260) |
| `presentation/pages/rally_planner_page.dart`, `rally_plans_page.dart` | `/rally/plans/:id` und `/rally/plans` |
| `presentation/widgets/planner_*.dart`, `presentation/plan_texts.dart` | Fragen, Übersicht, Stationen, Sätze zu den Prüfungen |
| `lib/app/rally/rally_planner_map.dart`, `rally_planner_screens.dart`, `rally_planning_connections.dart` | Karte, Ortssuche und Fahne des Rundgangs, bekannte Orte der Stadt |

Aus dem Rundgang kommen Suche, Fahne und wachsende Linie (`TourStartSearch`, `TourPinAction`, `TourGrowingLine`). Zeile und Zahlenfrage des
Blatts liegen jetzt in `core/widgets/step_answer.dart` und `step_number.dart`.

Eigene Fragen, Texte und Nachrichten stehen in 6.14.

**Probebetrieb.** Der fertige Beispielplan steht in der Liste neben den eigenen. Pläne leben dort nur im Speicher: Nach einem Neustart sind
gespeicherte weg, Entwürfe nicht.

**Noch nicht drin.**

- Ein Ziel an einem anderen Ort kann der Plan, der Planer fragt nicht danach (J323).
- Pausen und Einkehr gibt es nicht, der Hinweis bei langen Wegen sagt nur, dass man eine einplanen soll.

**Funde**

- **E-897, Schwere 2, behoben. Eine Rallye aus dem Planer hätte zwei Entwürfe bekommen.** Neu angelegt hat ein Plan nur seine Kennung vom
  Handy, der Server gibt eine zweite. Nach „Die andere nehmen“ standen beide da. *Lösung:* Beide Kennungen meinen denselben Entwurf.
- **E-898, Schwere 2, behoben. Ohne Netz hätte der Planer gemeint, die Stadt habe keine Geschichten.** Er fragte nach der gewählten Stadt,
  und die ist ohne Netz unbekannt. *Lösung:* Dann gilt die Stadt der Geschichten im Umkreis von 20 Kilometern.
- **E-899, Schwere 3, behoben.** Im Englischen hätte unter „How many are coming?“ gestanden: „3 teams in all of 4“. Der Text war für eine
  andere Stelle geschrieben.

### 6.14 Eigene Fragen, Texte und Nachrichten (R15)

**Was man im Planer sieht.** An jeder Station steht, was dort passiert, und darunter, was man daraus machen kann: „Eigene Frage stellen“,
„Keine Frage, nur ein Text“, „Nachricht für danach“, „So sehen es die Teams“. Die eigene Frage entsteht in drei kurzen Schritten: Was willst
du wissen, wie antworten die Teams, was ist richtig. Unter dem leeren Feld stehen Anfänge, die zum Anlass passen, beim Geburtstag
andere als bei der Firma. Wer einen antippt, hat Frage und Art schon beisammen. Hinweis und Auflösung kommen danach dazu, wenn man mag.

Eine Station muss kein Ort von FACT sein: „Eigener Ort auf der Karte“ nimmt die Fahne des Rundgangs und fragt nach dem Namen.
In der Übersicht steht „8, davon 3 von dir“. Ohne Schätzfrage schlägt sie eine vor.

**Was die Teams sehen.** Der Text einer Station erscheint mit der Ankunft, die Nachricht, sobald das Team dort fertig ist, auch nach einer
falschen Antwort. Ohne Frage steht „Hier gibt es nichts zu lösen“ und ein Knopf zum Weitergehen. In der Tabelle heißt so eine Station
„dort gewesen“. „Die Antworten“ im Ergebnis nennen bei eigenen Fragen, was richtig war, bei Fragen von FACT nie (E-440).

**Lösungen.** Der Planer zeigt die Lösung einer eigenen Frage neben der Frage, sonst könnte man sie nicht prüfen. In der Vorschau steht sie
nicht, auch keine Markierung. Bei einer Frage von FACT sagt die Vorschau nur, dass hier geantwortet wird.

**Randfälle**, durchgespielt:

| Lage | Was passiert |
|---|---|
| Leere Felder, zwei gleiche Antworten, gar keine Lösung | „Übernehmen“ bleibt grau. Ein halber Text ist trotzdem im Entwurf. Der Grund steht am Feld, nicht hinter der Tastatur (P146) |
| Sehr langer eingefügter Text | wird an der Grenze gekürzt, der Zähler zeigt es. Vorher verschwand der ganze Text (E-924) |
| Art gewechselt, nachdem schon Antworten dastehen | Aus Auswahl wird ein Wort und umgekehrt, die richtige Antwort bleibt. Eine Zahl fängt neu an |
| „Den Löwen“ statt „Löwe“, „Cafe“ statt „Café“, „Mueller“ statt „Müller“ | gilt, wenn höchstens ein Zeichen danebenliegt. „Tim“ ist nicht „Tom“, „1972“ nicht „1973“ |
| „1,5“ und „1.5“, „zwölf“ statt 12 | gilt |
| Die Rallye ist schon verabredet, dann ändert sich eine Frage | Die Verabredung behält ihre Fragen. Die Übersicht sagt es, bevor man einlädt |
| Anderer Ort an einer Station mit eigener Frage | Die Frage zieht mit um. Der Text und die Nachricht auch |
| Neuer Vorschlag, weil sich Dauer, Treffpunkt oder Anlass ändern | Stationen mit etwas Eigenem bleiben, der Rest entsteht neu (E-923) |
| „Wieder die Frage von FACT“ | bringt die alte zurück, „Rückgängig“ holt die eigene wieder |
| App mitten im Schreiben beendet | Der Entwurf hat, was im Feld stand |
| Auf zwei Geräten geändert | wie bei jedem Plan: eine Fassung wählen, die andere als Kopie (6.13) |
| Station mit eigener Frage geschlossen | keine Punkte, keine Nachricht |
| Fragen überall offen | Das Team antwortet ohne Ankunft, weiter der Reihe nach |
| Kein Netz beim Spielen | Frage und Text liegen schon am Handy. Die Nachricht kommt nach, wenn die Antwort durch ist |
| Jemand schreibt etwas Gemeines | „Text melden“ an jeder Station mit eigenen Texten, auch für Gäste und nach dem Ende. Den Wortlaut nimmt der Server |

**Tour speichern (T143).** Nach einer schnellen Runde steht im Ergebnis „Diesen Weg behalten?“. Ein Tippen legt einen Plan mit dem Titel
„Runde vom 24. Dezember“ an, „Ansehen“ öffnet ihn im Planer. Gäste melden sich vorher an, bei einer geplanten Runde fehlt die Karte.

| Datei | Aufgabe |
|---|---|
| `domain/plan_editing.dart`, `application/rally_planner_stations.dart` | Stationen umbauen, je Handgriff ein Schritt für „Rückgängig“ |
| `presentation/question_ideas.dart` | die Anfänge je Anlass |
| `presentation/widgets/planner_station_view.dart`, `planner_station_step.dart`, `planner_writing.dart`, `planner_field.dart` | Station, Schritte, Felder |
| `presentation/widgets/planner_preview.dart` | „So sehen es die Teams“, aus denselben Karten wie das Spiel |
| `presentation/widgets/station_words.dart`, `presentation/own_question_text.dart` | Text, Nachricht, Sprache und Melden beim Spielen |
| `application/save_tour.dart`, `presentation/widgets/save_tour_card.dart` | Tour speichern |
| `data/in_memory/round_stop.dart`, `in_memory_at_station.dart` | eingefrorene Station, was an ihr geschieht |

**Probebetrieb.** Der Beispielplan (`lib/app/rally/rally_trial_plan.dart`) hat eine Nachricht, eine Schätzfrage, eine eigene Frage und eine
Station ohne Frage. Die Gespielten antworten auch auf Fragen, die man selbst geschrieben hat.

**Noch nicht drin.**

- Bilder an eigenen Fragen gibt es nicht.
- Eine weitere Leitung sieht die Lösungen eigener Fragen vor dem Ende nicht, sie kennt den Plan nicht (J335).
- Ein Tipp in Worten („eine Million“) geht nicht, nur Ziffern.

**Funde**

- **E-919, Schwere 2, behoben. „Fragen überall offen“ hätte den Tempo-Bonus gekostet.** Ohne Ankünfte sah der Weg unmöglich schnell aus.
  *Lösung:* Ohne Ankunft wird kein Tempo gemessen.
- **E-920, Schwere 2, behoben. 1,4 galt nicht neben 1,5, obwohl 0,1 daneben erlaubt war.** Fließkomma. *Lösung:* in Tausendsteln rechnen.
- **E-921, Schwere 2, behoben. Eine Station ohne Frage bekam beim Tauschen des Orts wieder eine Frage von FACT.**
- **E-922, Schwere 2, behoben. Stationen ohne Frage zählten in Ergebnis und Höchstpunktzahl mit** und standen in der Tabelle als „offen“.
- **E-923, Schwere 1, behoben. Ein neuer Vorschlag hätte alle eigenen Fragen gelöscht.** Es reichte, die Dauer zu ändern. *Lösung:*
  `withSuggested` behält jede Station mit etwas Eigenem.
- **E-924, Schwere 3, behoben. Zu langer eingefügter Text verschwand ohne ein Wort.** *Lösung:* Er wird gekürzt, der Zähler zeigt die Grenze.
- **E-925, Schwere 3, behoben. Zwei vertauschte Buchstaben galten als zwei Fehler.** „Burno“ für „Bruno“ ist der häufigste Vertipper am Handy.
  Das gilt jetzt auch für die Gästeliste.
- **E-926, Schwere 3, behoben. Wechselte die Art, während die Lösung offen war, stürzte das Tippen ab** und „Übernehmen“ blieb grau. Der
  gewöhnliche Weg führt über die Frage nach der Art und war nicht betroffen, gefunden hat es der Bildlauf.
- **E-927, Schwere 3, behoben. Die Vorschau verriet die Art einer FACT-Frage falsch.** Sie zeigte immer ein Textfeld, auch bei einer Auswahl.

### 6.20 Was die Datenbank anders macht als Abschnitt 5 (R8, R10, R11)

Der Vorschlag steht in `supabase/migrations/20261223130000_rally.sql`, der Begleittext in `p126-vorschlag-rallye.md`. Der Vertrag aus R2
läuft gegen beide Server, die Datenbank hängt in `test/server_contract/rally_server_contract.dart`. Übersprungen wird dort nur S16, weil
niemand die Uhr der Datenbank auf die Millisekunde stellt (dafür pgTAP), und ohne anonyme Anmeldung fallen fünf Fälle mit Gästen weg.

| Abschnitt 5 | Gebaut | Warum |
|---|---|---|
| zehn Funktionen für Aktionen | eine, `rally_act` | die Reihenfolge der Prüfungen ist Teil des Vertrags und steht so nur an einer Stelle |
| Anlass in `reward_causes` (D45) | eigener Beleg im Münzjournal | ein Anlass verlangt eine Quittung mit Profil, und jeder neue schreibt dieselben Prüflisten um (D55) |
| `p_known_version`, „unverändert“ | jeder Abruf liefert den ganzen Stand | das letzte Lebenszeichen muss ohnehin frisch sein (E-462, E-470). Kostet Datenverkehr, siehe E-496 |
| `rallyetauglich` am Rätsel | dieselben Bedingungen wie `round_route_planner.dart`, beim Anlegen geprüft | kein neues Feld für die Redaktion |
| Cron in der Migration | `rally_sweep()` liegt bereit, geplant ist nichts | Dairen entscheidet, wer es ruft (D56) |

**Funde**

- **E-495**, Schwere 2, behoben. Ist niemand angemeldet, wäre `current()` am Konto gescheitert, und die App hätte deshalb alle 15 Sekunden
  wieder gefragt, auf jedem Handy ohne Konto. Der Adapter fragt ohne Sitzung gar nicht erst.
- **E-496**, Schwere 3, offen. Eine Runde mit 8 Handys, 2 Teams und 8 Stationen schickt 40 Signale, nicht 25, das sind höchstens 360
  Nachrichten. Mehr wiegt das Lesen: rund 5 KB je Stand, zusammen etwa 4 MB je Runde. Eine Antwort „nichts Neues“, die nur die
  Lebenszeichen trägt, halbierte das ungefähr.
- **E-497**, Schwere 3, behoben. Schaltete der Server die Rallye aus, fragten Handys mit eingeschalteter App weiter alle 15 Sekunden.
  Der Adapter macht aus `55000 rally disabled` jetzt `RallySwitchedOff`, und der Strom einer laufenden Runde endet damit. Gefragt wird
  erst wieder über den Knopf oder beim nächsten Öffnen.
- **Zu E-476:** Der Stand trägt jetzt `speed_refused` je Zeile der Rangliste (`not_finished`, `skipped`, `too_many_reported`, `too_fast`). Die App
  liest es. Einen Grund, den sie nicht kennt, lässt sie weg, statt eine neue Version zu verlangen.
- **Zu E-463:** offen, die Datenbank hält die Runde nicht davon ab. Gehört zu J165.

**Fehlt bis zum Einschalten:** Dairens Ja, der Putzlauf (D56), die Antwort auf E-463, für Gäste R9 in der App.

## 7. Arbeitspakete

Jedes Paket beginnt mit dem Test an der genannten Naht. **[ohne]** geht jetzt mit `InMemoryRallyServer`, **[Dairen]**
wartet auf die Datenbank.

### Stufe 1, Schnellstart

| Nr. | Liefert | Naht für den Test | Hängt an |
|---|---|---|---|
| R1 [ohne], **gebaut** | Begriffe, `RoundRules`, `RoundSnapshot`, Aktionen, `RallyFailure`, Uhr, Ankunftsregel, Code und Name, `RoundView`; Dateien mit Punkte- und Namensbeispielen; Begriffe im Glossar | reine Funktionen in `domain`, T1 bis T6 | |
| R2 [ohne], **gebaut** | Port `RallyRounds`, `RallyWorld`, Vertragstest und `InMemoryRallyServer` mit allen Regeln der Stufe 1 | der Port, T7 bis T53 ohne die Zeilen von R9 und R11 | R1 |
| R3 [ohne], **gebaut** | Route für die Runde und Schnellstart-Seite: Dauer, Teams, Name, Route vorab, zu wenige Stationen, Startpunkt wählen | reine Funktion für die Route, Seite mit Fake, T54 bis T60 | R2 |
| R4 [ohne], **gebaut** | Beitreten per Code, Warteraum, Teilen mit Code und Text; leere Stelle `RoundCodePicture` für den QR-Code | zwei Provider-Container auf einem Fake, T61 bis T66 | R2 |
| R5 [ohne], **gebaut** | Spielen: Weg, Ankunft, „Wir kommen nicht hin“, Frage, Teamantwort, Reihe wartender Aktionen, Sammeln | Seite mit Fake, T67 bis T77 | R2 |
| R6 [ohne], **gebaut** | Ergebnis, Coins, Einladung zum Konto, Wiederkommen nach Neustart | `RoundView` und Seite, T78 bis T80 | R2 |
| R7 [ohne], gebaut | Schalter, Routen, Spielen-Tab, Karte der eigenen Runde, Ruhe für Jagd und Rundgang, Abmelden, Streifen „Probebetrieb“ mit gespielter Mitspielerin, Ablauf am Stück auf dem Emulator | `rally_full_round_test.dart` (zwei Handys, Funkloch, Neustart, Gastgeber geht, Gast), T81 bis T86. Der Ablauf auf dem Emulator steht aus (P121) | R3 bis R6 |
| R8 [Dairen], **Vorschlag gebaut** | Tabellen, Funktionen, Rechte, Frist für Stufe 1; Kennzeichen „rallyetauglich“ | Datenbanktests T87 bis T89, dazu T6 und T7 | D42 bis D45, D51 |
| R9 [Dairen] | Gastkonten samt E-404, Umwandeln, E-444 und der Frage „angemeldet?“ in der App. `lib` kennt heute keine anonymen Konten, ein Gast sähe wie angemeldet aus | Zustand der Anmeldung in `identity`; jede bestehende Funktion weist Gäste ab, T90 bis T93, T50 | J140, D42 |
| R10 [Dairen], **gebaut** | `SupabaseRallyRounds` mit Broadcast und Nachfragen | Vertragstest aus R2 gegen die lokale Datenbank, T94 bis T96 | R8, R9 |
| R11 [Dairen], **Vorschlag gebaut**, Medaille bleibt Entwurf | Bonus und Medaille | T48, T49 | J142, R8 |
| R12 | Link `/join/CODE` öffnet die App, Code übersteht den ersten Start, Seite auf der Website; QR-Bild in `RoundCodePicture` | Zerlegen der Adresse, T63, T97, T98; Rest nur am Gerät | Website, J144 |

R1 bis R7 ergeben eine Fassung, die man auf einem Handy vollständig durchspielen und Janek zeigen kann, bevor eine
Tabelle steht. **Nach R2 können R3, R4, R5 und R6 nebeneinander gebaut werden:** Jede Seite bekommt einen Stand und
Rückrufe, keine kennt die andere. Routen und Texte der Navigation trägt nur R7 ein. „Rallye planen“ erscheint im
Spielen-Tab erst mit Stufe 2.

### Stufe 2, geplante Rallye

| Nr. | Liefert | Naht | Hängt an |
|---|---|---|---|
| R13 [ohne], **gebaut** | `RallyPlans` mit Attrappe, `PlanRules`, Prüfungen, Fairness der Wege, Ersatz für rote Stationen (6.9) | reine Funktionen, Port, T99 bis T104, T172 bis T175, T177, T178 | R2 |
| R14 [ohne], **gebaut** | Übersicht, Assistent mit Vorschlag, Editor, Ortssuche (6.13), „Tour speichern“ | Seiten mit Fake, T105 bis T108, T175, T176; „Tour speichern“ (T143) mit R15 | R13, R3 |
| R15 [ohne], **gebaut** | Eigene Fragen, Stationen ohne Frage, Nachrichten (6.14) | Vertrag, Editor und Spiel, T109 bis T114, T143 | R14, R5 |
| R16 [ohne], **gebaut** | Runde anlegen, Termin, Gästeliste, Teams, Anwesenheit, Teamhandy (6.10) | Vertrag, Seite, T115 bis T125, T144 | R13, R4 |
| R17 [ohne], **gebaut** | Leitungsansicht ohne Karte der Personen, weitere Leitung, Korrekturen, Station schließen (6.11) | Vertrag: Leitung handelt, Team sieht es; T126 bis T134, T148 | R16 |
| R18 [ohne], **gebaut** | Finale mit Auflösung, Schätzfragen, Coins der geplanten Runde (6.12) | Vertrag, `RoundView`, Seite, T135 bis T142 | R17 |
| R19 [Dairen] | Datenbank und Adapter für R13 bis R18 | die Verträge gegen die lokale Datenbank, T145, T146 | R8, R10 |

Nach R13 können R14 und R16 nebeneinander gebaut werden. Die Ortssuche nimmt R14 aus
dem Rundgang, zusammengesetzt in `lib/app`. Sie muss dafür nicht nach `services/` umziehen.

### Stufe 3, Bibliothek

| Nr. | Liefert | Naht | Hängt an |
|---|---|---|---|
| R20 [ohne] | `RallyLibrary` mit Attrappe, Liste mit Seiten, Vorschau, Code, Übernehmen | Vertrag, Seite, T149 bis T157 | R14 |
| R21 [ohne] | Veröffentlichen mit Prüfung auf private Daten, Bewerten, Melden | Vertrag; die drei Muster des Prototyps als Testfälle, T158 bis T167 | R20, R18 |
| R22 [Dairen] | Datenbank, Prüfliste der Redaktion, eigene Vorlagen je Stadt | Vertrag und Datenbanktests, T168 bis T170 | R19, J146 |

## 8. Selbst gegrillt

**Janek: „Warum nicht gleich die ganze Rallye?“** Weil Stufe 1 denselben Kern hat und zwei Freunde sie an einem
Nachmittag prüfen. Eine Rallye mit 30 Leuten hat genau einen Versuch.

**Schummler: „Ich lese die Lösungen mit.“** Es kommen keine an, bevor das Team geantwortet hat. **„Ich fälsche mein
GPS.“** Das geht, und wir verhindern es nicht. Es bringt Ruhm in der eigenen Gruppe und höchstens 20 Coins am Tag.
**„Ich spiele mit zwei Handys in beiden Teams.“** Als Gast möglich. Die Leitung sieht beide Namen, Coins gibt es für
Gäste nicht. **„Ich warte mit der Antwort, bis das andere Team fertig ist.“** Antworten anderer Teams erscheinen erst
in der Auflösung. **„Mein Freund im anderen Team schickt mir die Antwort.“** Bleibt möglich, wie bei jeder
Schnitzeljagd auf Papier.

**Mutter: „Wer sieht, wo mein Kind ist?“** Niemand. Es werden keine Positionen übertragen, nur „Station 4 erreicht“
für das Team.

**Lehrerin: „Darf ich das mit der 6b machen?“** Mit unserer Altersgrenze nicht auf den Handys der Kinder. Mit J141
geht es, wenn je Team eine erwachsene Person das Handy hält.

**Datenschutz: „Woran erkenne ich, dass gelöscht wird?“** An `erase_after` in jeder Runde und einem Datenbanktest, der
die Uhr vorstellt. **„Gästeliste mit fremden Namen?“** Die Leitung tippt Namen Dritter ein. Darum: nur Vornamen
empfehlen, nie vor dem Beitritt zeigen, nach 30 Tagen löschen. Die Datenschutzerklärung braucht einen eigenen Absatz.

**Dairen: „Broadcast-Rechte?“** Ein privater Kanal je Runde, die Leseregel fragt die Mitgliedschaft. Weil das Signal
nichts enthält, verrät auch ein Fehler darin nur, dass sich etwas geändert hat. **„30 Leute auf einmal anonym
anmelden?“** Supabase erlaubt 30 je Stunde und Adresse. Ein Vereinsheim mit einem WLAN stößt genau dort an,
Mobilfunknetze teilen sich ebenfalls Adressen. Der Wert muss hoch, und die App muss den Fall mit einem Satz erklären.
**„Volle Tabellen durch Gäste?“** Gäste können beitreten, aber keine Runde anlegen, wenn J140 wie empfohlen ausgeht.
Dazu die Löschung nach 30 Tagen.

**Zwei Leitungen drücken zugleich „auflösen“.** Die Aktion nennt den Schritt, den sie meint. Die zweite bekommt den
Stand, keinen Sprung um zwei.

**Ein Fakt wird während der Runde archiviert.** Die Runde zeigt auf eine unveränderliche Rätselfassung und läuft zu Ende.
Sammeln geht für diesen Fakt nicht mehr, die App sagt es.

**Wird die Akkulaufzeit zum Problem?** Der Standort läuft im Vordergrund, wie bei der Jagd allein. Gemessen ist es
nicht, das gehört in R12 auf ein echtes Gerät.

## 9. Offene Fragen

### An Janek

**J140 Dürfen Leute ohne Konto mitspielen?** 1. Konto für alle, wie im Entwurf vom Juni. 2. Mitspielen ohne Konto,
eine Runde anlegen nur mit Konto. 3. Alles ohne Konto, wie im Prototyp. **Empfehlung: 2.** Acht Freunde legen nicht am
Marienplatz acht Konten an. Wer anlegt, ist greifbar, und die Runde geht nicht verloren. Der technische Weg ist D42.

**J141 Kindergeburtstag und Schulklasse trotz „ab 16“?** 1. Beide Zielgruppen weglassen. 2. Behalten als „Teamhandy“:
Je Team hält eine Person ab 16 das Handy, es gibt nur Teamnamen. 3. Kinder mit eigenem Handy, dann mit Einwilligung
der Eltern, Families-Regeln und Rechtsberatung. **Empfehlung: 1 für den Anfang, 2 mit Stufe 2.** Die App bestätigt „ab
16“ auch vor dem Beitritt als Gast.

**J142 Was bringt eine Runde an Coins?** 1. Wie im Prototyp Punkte durch zehn. 2. Fest 20 Coins, einmal am Tag, nur
mit Konto. 3. Nichts außer dem, was man unterwegs selbst sammelt. **Empfehlung: 2.** Ein gesammelter Fakt bringt 50,
der Bonus bleibt also ein Dankeschön und wird keine Geldquelle.

**J143 Soll die Leitung Personen auf der Karte sehen?** 1. Nein, nur Station und letzte Aktivität. 2. Ein Punkt je
Team, freiwillig und mit klarem Satz. 3. Wie im Prototyp jede Person. **Empfehlung: 1.** Spart eine Einwilligung und
eine Sorge.

**J144 QR-Code und neues Paket?** 1. Nur Code und Link, kein QR-Code. 2. QR-Code zeigen mit `qr` (reines Dart, BSD-3,
Fassung 4.0.1, frisch gepflegt), scannen mit der Kamera-App. 3. Dazu ein Scanner in der App mit `mobile_scanner`
(7.5.1, BSD-3): etwa 3 bis 10 MB mehr auf Android und die Kamera-Berechtigung. **Empfehlung: 2.** `qr_flutter` ist
seit drei Jahren ohne neue Fassung und scheidet aus. Damit der Link die App öffnet, braucht es App-Links und die Seite
`/join` auf der Website.
**Antwort (Janek, 23.12.2026): 2.**

**J145 Der alte Gruppenmodus?** 1. Weglassen, der Schnellstart ersetzt ihn. 2. Zusätzlich bauen. **Empfehlung: 1.**
Gemeinsam und gegeneinander sind abgedeckt, drei bekannte Fehler entfallen, und Schritt 40 ist damit erledigt.

**J146 Dürfen Vorlagen ungeprüft öffentlich werden?** 1. Ja, Meldungen reichen. 2. Per Code sofort, öffentlich nach
einem Blick der Redaktion. 3. Nur FACT veröffentlicht. **Empfehlung: 2.** Eigene Fragen sind fremder Text und oft
Privates. Das kostet am Anfang Minuten pro Woche, und die Stores erwarten es.

**J147 Wie lange bleibt eine beendete Runde?** 1. 7 Tage. 2. 30 Tage. 3. Bis jemand löscht. **Empfehlung: 2.** Lang
genug für „schick mir noch mal das Ergebnis“, kurz genug für fremde Namen. Eigene Ergebnisse bleiben im Konto.

**J165 Lösung zeigen, wenn das Team falsch lag?** Der Prototyp tat es („Richtig wäre …“). 1. Nein, nur „leider falsch“ und
der Verweis auf den Fakt. 2. Ja, im Ergebnis am Ende. 3. Ja, und dafür zahlt das Einzelrätsel dieser Person danach nichts
mehr. **Empfehlung: 1.** Das Einzelrätsel verschweigt die Lösung heute auch, und sie wäre dort 10 Coins wert (E-440). So
wird gebaut; eine andere Antwort ändert den Server und einen Textblock. Dieselbe Frage entscheidet über Schätzfragen von
FACT in der geplanten Rallye: Dort muss der echte Wert im Finale stehen. Bei 1 und 2 gibt es deshalb nur eigene
Schätzfragen, bei 3 auch die von FACT.

**J164 Wie heißen die Teams von sich aus?** Der Prototyp hat Löwen, Brezn, Dackel, Kindl, Gams, Engel, Radi und Föhn. 1.
Tiere, die in jeder Stadt und Sprache gehen: Löwen, Füchse, Eulen, Bären, Igel, Otter, Falken, Dachse. 2. Eigene Namen je
Stadt, von der Redaktion gepflegt. 3. Münchner Namen überall. **Empfehlung: 1.** Umbenennen kann die Leitung ohnehin. Weg 2
wäre schöner, braucht aber für jede neue Stadt acht Namen in jeder Sprache. So wird gebaut; eine andere Antwort ändert acht
Zeilen Text.

**J235 Wann warnt der Editor, dass das Zeitlimit nicht reicht?** 1. Wenn das langsamste Team seine letzte Station nicht mehr
schafft. 2. Wie im Prototyp: Weg in der Reihenfolge des Plans, samt Rückweg. **Empfehlung: 1.** So wird gebaut (E-741). Weg 2 warnt
manchmal umsonst und schweigt, wenn ein anderes Team weiter läuft.

**J292 Wer bekommt die Coins, wenn ein Ersatzhandy einspringt?** 1. Das Konto auf dem Handy, das am Ende spielt, eins je Team. 2. Das
erste Handy. 3. Beide. **Empfehlung: 1.** So wird gebaut. Bei 2 ginge der leer aus, der den Rest gespielt hat, und 3 lädt dazu ein,
kurz vor Schluss das Handy zu tauschen.

**J293 Wer sieht bei Kindern und Schulklassen die Namen?** 1. Nur die Spielleitung. 2. Auch das Handy des Teams, wie bei Erwachsenen.
**Empfehlung: 1.** So wird gebaut. Die Leitung liest die Teams am Treffpunkt vor, und kein Kindername liegt auf einem fremden Handy.

**J294 Wer darf eine geplante Rallye starten, wenn die Spielleitung ausfällt?** 1. Nur sie selbst, mit ihrem Konto auch von einem
anderen Handy. Eine Vertretung kommt mit R17. 2. Nach drei Minuten Stille jede Person, wie im Schnellstart. **Empfehlung: 1.** So wird
gebaut. Bei 2 könnte jemand die Rallye am Abend vorher starten, weil die Leitung schläft.

**J305 Darf die Leitung ohne Team unterwegs mit ihrem Handy für ein Team einspringen?** 1. Ja. 2. Nein, wie es T127 wollte.
**Empfehlung: 1.** So wird gebaut. Das Verbot stammt aus der Zeit, als sie alle Antworten sah. Das tut sie seit J245 nicht mehr, und ihr
Handy ist oft das einzige, das noch Akku hat.

**J306 Was wird aus nicht abgeholten Coins, wenn die Leitung die Rallye löscht?** 1. Der Server schreibt sie vorher gut. 2. Sie verfallen.
3. Löschen geht erst, wenn alle abgeholt haben. **Empfehlung: 1.** So wird gebaut. Niemand verliert etwas, weil jemand anders aufräumt.

**J307 Wer erfährt unterwegs von einer Korrektur?** 1. Nur das betroffene Team, sofort und mit Grund, alle anderen in der Auswertung.
2. Alle sofort. 3. Alle erst am Ende. **Empfehlung: 1.** So wird gebaut. Bei 2 rechnen die anderen mit, obwohl Punkte bis zum Finale geheim
sind, bei 3 fühlt sich das Team am Ende überrumpelt.

**J308 Was darf, wer mitleitet?** 1. Alles, auch die Gästeliste sehen. Nur absetzen oder entfernen lässt sich die erste Leitung nicht.
2. Nur Nachrichten und Ersatzhandy. **Empfehlung: 1.** So wird gebaut. Fällt die erste Leitung aus, muss die Vertretung den ganzen Rest
können. Die Rückfrage beim Ernennen sagt, was die Person dann sieht und darf.

**J316 Wie viele Schritte hat das Finale?** 1. Je Schätzfrage zwei (erst die Tipps, dann der echte Wert), dann jeder Platz einzeln von
hinten nach vorn. 2. Je Schätzfrage einer, alle Plätze auf einmal. **Empfehlung: 1.** So wird gebaut, nach deiner Skizze. Bei acht Teams sind
das mehr Tipper, dafür ist es ein Moment. Wer es eilig hat, tippt „Direkt zum Ergebnis“.

**J317 Bis wann darf die Leitung im Finale Punkte ändern?** 1. Bis der erste Platz aufgedeckt ist. 2. Bis zum Schluss. **Empfehlung: 1.** So
wird gebaut. Bei 2 könnte ein Team seinen Platz wieder verlieren, nachdem alle ihn gesehen haben.

**J318 Wer darf abschließen, wenn das Siegerteam schon zu sehen ist?** 1. Jede Person. 2. Nur die Leitung. **Empfehlung: 1.** So wird gebaut.
Zu verraten gibt es nichts mehr, und niemand muss auf ein Handy warten, das schon in der Tasche steckt.

### An Dairen

**D104 Extra columns and calls for planned rounds (5.7)?** `audience` and `lead_plays` on `rally_rounds`, `p_guests` and `p_name` on
`rally_open_planned`, `p_take_over` on `rally_choose_team`, and the new error `22023 appointment in the past`. **Recommendation: yes.**
`audience` has to be on the round because the plan can change or be deleted before Saturday.

**D105 Who gets the bonus when a team switches phones?** One bonus per team, paid to the account whose phone holds the team when the round
ends; joining after half-time does not disqualify a replacement phone. **Recommendation: yes** (J292). `rally_claim_reward` then checks
the seat at the end instead of `joined_at`.

**D106 Delete the guest list in the closing transaction instead of after 30 days?** 5.5 keeps it for 30 days with the round. Nobody needs
it after the finish, and it holds first names of people who never used the app. **Recommendation: delete it when the round is finished,
cancelled, or the lead changes.** Team phones then show a team without names in the result.

**D107 One append-only table `app.rally_news` for messages, extensions, closed stations and corrections (5.8)?** With `news_read` on
members and on teams. **Recommendation: yes.** One log gives every phone the same order, the unread part is a single comparison, and points
are summed from the same rows.

**D108 Do corrections and closed stations change the score only through the server's own calculation?** The app sends the entry, the server
sums and ranks. `extend` carries its number so that two leads cannot add 30 minutes. **Recommendation: yes.** The examples in
`scoring_cases.json` run against the database as well.

**D109 Up to three leads, and immediate deletion that pays open coins first?** `is_lead` on the member, account required, the creator is
protected. `erase` pays, then deletes in one transaction; the receipt has to outlive the round so that a repeated call is answered.
**Recommendation: yes** (J306). The result row per account stays, as in 5.5.

**D110 Does the server calculate the steps of the finale and send only the current one (5.9)?** The round stores a counter, `reveal_step`.
Values, guesses and places of later steps never leave the server. **Recommendation: yes.** Otherwise anybody reading the traffic knows the
winner while the others are still guessing.

**D111 Fix the coin verdict when the reveal starts, not when the round finishes?** `rally_round_results` gets one row per account in the
same transaction that sets `revealing`, with the city's date at that moment. Rank and final points follow at the finish. **Recommendation:
yes.** Whoever leaves early, or plays past midnight, gets the same result as everybody else.

**D112 May members turn the pages when the leads are gone?** After 30 minutes without a sign of life from any lead every member may call
`rally_reveal_next` and `rally_end`, and `rally_end` as soon as everything is shown. **Recommendation: yes** (J318). The check needs
`last_seen` of all leads inside the row lock. The twelve-hour limit stays as the last way out.


**D80 Dürfen unfertige Pläne in der Datenbank stehen?** Die Tabelle in 5.2 verlangt einen Titel von 1 bis 60 Zeichen und 1 bis 30
Stationen. Der Editor speichert aber von selbst, auch einen leeren Plan. 1. Nur die Obergrenzen prüfen, die Untergrenzen erst in
`rally_open_planned`. 2. Untergrenzen in der Tabelle, Unfertiges bleibt auf dem Gerät. **Empfehlung: 1.** Sonst fehlt ein halber
Plan auf dem zweiten Gerät.

**D81 Wie liest die App einen Plan?** 1. `rally_list_plans` mit einer Kennung, die man weglassen kann. Sie liefert den ganzen Inhalt,
für die eigene Person samt eigenen Lösungen, dazu die Fakten der Stationen von heute (Ort, Punkt, archiviert, gültige Rätsel mit
Tauglichkeit, nie deren Lösung). 2. Eine zweite Funktion `rally_get_plan`, die Liste nur mit Titeln. **Empfehlung: 1.** 50 Pläne
sind klein, und nach einem Konflikt braucht die App genau einen. „Nie lesbar für Clients“ bei eigenen Lösungen heißt dann: nicht
über die Tabelle.

**D51 Drei Abweichungen vom üblichen Muster, einverstanden?** (a) Quittungen der Runde speichern nur den Ausgang, die
Wiederholung liest den Stand frisch. (b) `rally_get_round` und `rally_current` schreiben: Lebenszeichen und fällige
Übergänge. (c) Gäste dürfen einen Namen melden, die Meldung hat dann kein Profil als Absender. **Empfehlung: ja zu
allen.** Ohne (a) lägen fremde Namen länger als 30 Tage in Quittungen, ohne (b) bräuchte es einen Takt je Minute, ohne
(c) könnte ein Gast eine Beleidigung nur ertragen. Für Stufe 2 und 3 kommen zwei kleine Erweiterungen von P84 dazu: die Art
`templates` beim Blockieren und der Meldegrund `unsafe_place`. Beide hängen nicht an Stufe 1.

**D42 Wie sind Gäste angemeldet?** 1. Anonyme Konten von Supabase. 2. Ein geheimer Schlüssel je Teilnahme, den jede
Funktion prüft, wie im Prototyp. 3. Keine Gäste. **Empfehlung: 1.** Private Realtime-Kanäle brauchen eine Anmeldung,
und `private.is_registered()` kennt den Fall schon. Vorher nötig: E-404 beheben, alle Funktionen gegen Gäste testen,
30 Anmeldungen je Stunde und Adresse anheben, Löschen nach 30 Tagen, Spalte `user_id` auf `auth.users`.

**D43 Eigenes Feature `rally` und das Datenmodell aus Abschnitt 5?** 1. Ja, mit Nachtrag zu ADR-009 für den Ort. 2.
Alles in `challenges`. **Empfehlung: 1.** Dazu bitte ein Ja oder Nein zu zwei Punkten: Runden zeigen auf
unveränderliche Rätselfassungen und kopieren nur eigene Fragen samt Lösung, und Punkte entstehen nur auf dem Server.

**D44 Realtime als leeres Signal und Supabase Cron?** 1. Privater Broadcast plus Nachfragen alle 15 Sekunden als
Ersatz. 2. Nur nachfragen. 3. `postgres_changes`. **Empfehlung: 1.** Cron einmal je Stunde für vergessene Runden und
Fristen. Beides kostet im heutigen Rahmen nichts zusätzlich; ab 200 gleichzeitigen Verbindungen wird Pro nötig.

**D45 Anlass `rally_round_finished` in der Belohnungstabelle?** 1. Neue Quellenart mit Fremdschlüssel auf
`rally_round_results`, Abruf durch die Person selbst, eine Zahlung je Tag. 2. Buchung für alle beim Schließen der
Runde. **Empfehlung: 1.** Die Quittung hat dann eine handelnde Person, wie es die Tabelle heute verlangt. Fragt auch:
Darf diese Zeile die gelöschte Runde überleben?
