# P107 Der neue Creator, Teil 1: Ort suchen, schreiben, abschicken

Stand 22.12.2026. Janek zur Seite aus P99: „Da soll man einfach eine Adresse
eingeben können und dann springt es da hin. Und nicht mit diesen Pfeiltasten.“
Gebaut ist Entwurf A („Der Ballon trägt“) nach seinen zwölf Entscheidungen. Er
ersetzt die Oberfläche aus P66 und P99. Keine Migration, kein neues Paket.

Teil 2 fehlt noch: langer Druck auf die Karte, der blasse eigene Ballon auf der
Hauptkarte, die Rückfrage mit „Überarbeiten“ und „Meine Geschichten“ im neuen
Aussehen. Auch dass man die eigene Geschichte dort **öffnen und lesen** kann,
gehört in Teil 2: heute steht im Reisebuch nur Titel und Stand, und die letzte
Seite des Creators verspricht nicht mehr. Der Vertrag dafür steht in
`p108-creator-server.md`, Abschnitt 1.

## 1. Der Ablauf

| Schritt | Was man sieht | Pflicht |
|---|---|---|
| Wo? | Karte mit dem eigenen Ballon in der Mitte, Suchfeld oben. Tippen auf die Karte setzt den Ballon, Schieben auch. Darunter steht, wo er schwebt („Bei Sendlinger Straße“). | ja |
| Was ist hier passiert? | Ein leeres Blatt, drei Fragen zum Antippen. Wird der Text länger oder scrollt man, schrumpft der Ballon in die Kopfzeile. | ja, ab 80 Zeichen |
| Wie heißt deine Geschichte? | Titel, dazu „Woher weißt du das?“ und zwölf Ballons für die Kategorie, alle auf einmal sichtbar | nur der Titel |
| Vorschau | Dieselben Bausteine wie die Fakt-Seite (`FactStoryPreview`), ohne Kartenkopf, weil die Fakt-Seite keinen hat | |
| Abgeschickt | Der Ballon steigt und wird blass, „Wird geprüft“. „Meine Geschichten“ springt im Reisebuch zu diesem Abschnitt | |

Die Sperre bis fünf Funde ist weg, ein Konto genügt. Münzen und der
Namensschalter kommen nirgends vor.

Der gewählte Ort liegt sofort im Entwurf. Wer die Seite danach mit der
Zurück-Geste verlässt, findet ihn wieder. Nur bei „Ort ändern“ aus der Vorschau
heraus stellt Zurück den alten Ort wieder her, dort nimmt erst der Knopf den neuen.

**„Mein Standort“** misst bei jedem Tipp neu und zeigt solange die letzte Messung.
Es zählt die erste Ortung, die auf 35 Meter genau ist; kommt in zehn Sekunden
keine, die beste davon.

**Die Sprache** der Geschichte steht mit dem ersten Zeichen fest. Wer die App
danach umstellt, hat seinen Text nicht übersetzt.

### Abschicken, wenn das Netz weg ist

Speichern und Einreichen sind zwei Befehle mit festen Kennungen am Entwurf. Nach 15
Sekunden ohne Antwort gilt der Server als nicht erreichbar. Schließen geht auch
während des Sendens, gesendet wird trotzdem weiter.

Ging nur die Antwort verloren, weiß die App nicht, ob die Geschichte schon da ist.
Der nächste Tipp fragt deshalb zuerst mit der alten Kennung nach:

| Dazwischen passiert | Ergebnis |
|---|---|
| nichts, oder nur die Städteliste hat fertig geladen | eine Geschichte, alles wie immer |
| Text, Titel oder Ort geändert | die frühere Fassung ist eingereicht, und die letzte Seite sagt das |

Lehnt der Server schon das Speichern ab, hat er nichts behalten: der nächste Tipp
beginnt neu und wiederholt den abgelehnten Text nicht.

Die spätere Änderung geht nach einer verlorenen Antwort verloren. Eine eingereichte Geschichte lässt sich
heute nicht mehr ändern, und eine zweite daneben wäre doppelt. Mit dem Überarbeiten
aus Teil 2 ließe sich das besser lösen.

## 2. Der Suchdienst: Photon, nur bis zum Start

Eingesetzt ist der öffentliche Server von komoot, photon.komoot.io, für die
Entwicklung und die kleine Testgruppe.

**Was er erlaubt.** Auf https://photon.komoot.io/ steht, man dürfe die API für
eigene Projekte nutzen, solle dabei aber fair bleiben; umfangreiche Nutzung wird
gedrosselt. Die Beschreibung auf https://github.com/komoot/photon verweist für
mehr als gelegentliche Suchen auf einen eigenen Server (etwa 95 GB Platte, 64 GB
Arbeitsspeicher). Schnittstelle:
https://github.com/komoot/photon/blob/master/docs/api-v1.md

**Was dort nicht steht:** eine Aussage zur gewerblichen Nutzung, eine Grenze in
Zahlen, eine Zusage zur Verfügbarkeit und was protokolliert wird. Deshalb darf der
Dienst nicht in die öffentliche Fassung. Die Daten stammen von OpenStreetMap
(ODbL), der Nachweis steht unter dem Suchfeld.

| Verglichen | Ergebnis |
|---|---|
| Nominatim, öffentlicher Server | verbietet Vorschläge beim Tippen: https://operations.osmfoundation.org/policies/nominatim/ |
| Geoapify | 3000 Abfragen am Tag frei, gewerblich erlaubt, braucht einen Schlüssel: https://www.geoapify.com/pricing/ |
| openrouteservice | braucht einen Schlüssel und damit eine eigene Edge Function wie bei P41; geplant als P109 |

### Was hinausgeht

Der getippte Text ab drei Zeichen und bis 120, die Sprache der App und die Mitte
des sichtbaren Kartenausschnitts, auf eine Nachkommastelle gerundet (gut elf
Kilometer). Dazu wie bei jedem Abruf die IP-Adresse, als Kennung `FACT-App`. Der
eigene Standort geht nicht hinaus. Startet die Karte beim eigenen Standort,
verrät die gerundete Mitte aber die Gegend; so steht es auch in der
Datenschutzerklärung. Festgelegt ist das in `PlaceQuery`, nicht beim Anbieter,
damit ein neuer Anbieter nicht mehr erfährt.

Unter dem Suchfeld steht, wohin der Text geht. Nichts davon wird notiert oder in
Absturzberichte geschrieben.

### Damit es bei gelegentlichen Suchen bleibt

- 400 ms Pause nach dem letzten Zeichen, eine neue Eingabe bricht die alte Anfrage
  ab.
- 40 Antworten bleiben im Speicher, bis die App endet. Am Gerät liegt nichts.
- Kein Wiederholen von selbst.
- Nach 403 oder 429, oder nach zwei Serverfehlern hintereinander, fragt die App bis
  zum Neustart gar nicht mehr. Dann steht dort „Die Suche ist gerade nicht
  erreichbar“, und die Karte geht weiter.

### Die zweite Anfrage bei Hausnummern

Gemessen am 22.12.2026: „Sendlinger Straße 9“ liefert andere Straßen mit der
Nummer 9, weil OpenStreetMap dieses Haus nicht kennt. Fehlt die getippte Straße
unter den Treffern, fragt die App deshalb **höchstens einmal** ohne die Nummer
nach. Findet auch das nichts Besseres oder scheitert es, gelten die ersten Treffer.

Kommt so die Straße ohne das Haus, steht in der Liste und unter der Karte: „Die
Nummer 9 kennt die Karte nicht. Schieb den Ballon ans richtige Haus.“ Der Satz
verschwindet, sobald jemand schiebt. Woran die App Straße und Nummer erkennt, steht
einmal in `TypedAddress`.

Schwach bleibt es bei zusammengeschriebenen Abkürzungen: „Sendlingerstr 9“ findet
nur einen Ort in Aidenbach. „Klenzestr. 12“ geht.

Antwortzeiten: 0,13 bis 0,24 Sekunden. Eine Sprache außer Deutsch, Englisch und
Französisch lehnt der Server mit 400 ab, die App fragt dann auf Englisch.

## 3. Wenn der Anbieter wechselt (P109)

1. Eine neue Klasse neben `lib/features/creator/data/photon_place_search.dart`, die
   `PlaceSearch` erfüllt.
2. Die Wahl in `lib/app/creator/place_search_choice.dart`. Das ist die einzige
   Stelle. `--dart-define=PLACE_SEARCH=off` baut ohne Suche, dann fehlt das Feld.
3. `creator.where.credit` in `app_strings_supplement.dart`, Deutsch und Englisch.
4. Datenschutz 9.8 (`docs/legal/datenschutz.de.md`, `privacy.en.md`) und die Zeile
   zur Adresssuche in `docs/legal/README.md`.
5. Die Zeile „Suchverlauf“ in `docs/store/eintrag-app-store.md` und
   `eintrag-google-play.md`, dazu das iOS-Manifest, falls der neue Dienst speichert.

## 4. Der Name unter der Nadel

Er kommt aus den Kartenkacheln, die ohnehin geladen sind, nicht aus einer
Rückwärtssuche im Netz. Zehn Orte von Andechs bis Rom stimmten bei Zoom 15 und 17.
Bei Zoom 13 stimmten sie nicht zuverlässig, dort steht deshalb kein Name.

Das Lesen hält die App kurz an, gemessen im Profil-Build am Emulator: in Dörfern 10
bis 75 ms, in München 90 bis 270 ms, in Rom 125 bis 390 ms. Es passiert erst, wenn
die Karte steht. Auf einem echten Telefon und einem iPhone ist es nicht gemessen.

## 5. Der Kartenstil

Die Karte zum Wählen ist leiser als die Hauptkarte und zeigt Straßennamen.
Verglichen wurden drei Fassungen, hell und dunkel, von weit weg bis nah: der Stil
von heute mit Namen, Fassung A (Flächen entsättigt, Straßen schwach, Namen
deutlich) und Fassung B (fast nur Straßen und Namen). Gewählt ist A. Bei B fehlten
Parks und Wasser, an denen man sich orientiert. Der Stil entsteht aus dem
gebackenen Hauptstil (`calmMapStyle`), es gibt keine zweite Datei.

## 6. Was unterwegs auffiel

- **Die Seite, die sich von selbst schloss (P99).** Ein Wisch, der ganz am Bildrand
  beginnt, ist unter Android die Zurück-Geste und schließt die Seite. Gemessen bei
  1080 Pixeln Breite: Start bei 8, 40 und 1072 schließt, bei 80, 120 und 540
  verschiebt er die Karte. Ohne Berührung blieb die Seite sechsmal von sechsmal
  offen. Das ist die wahrscheinliche Ursache, beweisen lässt sie sich nachträglich
  nicht (E-285).
- **Die Ortung lief weiter**, nachdem man den Creator verlassen hatte, und Riverpod
  startete sie nach einem Fehler von selbst neu (E-286).
- Nach dem Abschicken blitzte kurz der erste Schritt auf und hätte nach dem
  Standort fragen können, weil der Entwurf vor dem Umschalten geleert wurde. Aus
  demselben Grund verlor die Vorschau beim Ausblenden Titel und Ballonfarbe. Beides
  ist behoben.
- Der Ballon gehört niemandem allein: Maße und Pinsel liegen jetzt in
  `lib/core/widgets/balloon_painter.dart`, Hauptkarte und Creator nutzen dieselben.
- **Uhr und Akku waren auf der Fakt-Seite im hellen Modus kaum zu lesen**, dunkel
  auf dunklem Kopf. Behoben im gemeinsamen Baustein, also auch dort (E-288).

Zwei unabhängige Prüfungen fanden danach noch: die doppelte Einreichung (E-289),
eine Ortung, die beim ersten Messwert blieb (E-290), „Ort ändern“ ohne Rückweg
(E-291), ein Senden ohne Zeitlimit, das die Seite verriegelte (E-292), und eine
Sprache, die sich nach der App statt nach dem Text richtete (E-293). Der Ersatz-Server
der Tests war nachsichtiger als der echte und hatte E-289 verdeckt. Er lehnt jetzt
ab, was `private.save_submission` ablehnt.

## 7. Wie geprüft

Am Emulator (Pixel 8, Profil-Build, eigener Startpunkt mit echter Karte, echter
Ortung und echter Suche, erfundenem Server): alle Schritte hell und dunkel, 320
Punkte mit einfacher und doppelter Schrift, offene Tastatur, reduzierte Bewegung.
Die Ortung holt einen Messwert und schaltet das GPS dann ab.

Zur Probe wurde der Code an 45 Stellen absichtlich verfälscht, 19 vor und 26 nach
den beiden Prüfungen. Vier Fehler der zweiten Runde blieben zuerst unbemerkt. Dafür
kamen Tests dazu, seitdem fällt jeder auf.

Auf 320 mal 568 Punkten mit doppelter Schrift und offener Tastatur bleiben gut
zwei Zeilen zum Schreiben. Bedienbar, aber eng. Die Anstöße und der Satz „Noch ein,
zwei Sätze“ sind dort ausgeblendet, solange die Tastatur offen ist. Lange
Straßennamen werden so weit verkleinert, dass sie nicht mitten im Wort brechen.

## 8. Offen

- Nutzungsbedingungen 8.1 verlangen eine Quelle, „wo es eine gibt“. In der App ist
  sie freiwillig (Janeks Entscheidung 3). Der Satz sollte dazu passen (E-287).
- Nicht geprüft: ein echtes Telefon, ein iPhone, TalkBack und VoiceOver am Gerät,
  Einreichen gegen einen echten Server.
