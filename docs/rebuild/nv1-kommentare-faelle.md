# Kommentare, Herzen und Ortsfragen: Fälle und Tests

Gehört zu `nv1-kommentare-und-guide.md`, Stand 23.12.2026. Regeln und Zahlen stehen dort, hier steht, was in welcher Lage
passiert, welcher Test es beweist und welcher Satz dasteht. Eine Kennung wie B7 verweist auf den Test.

# Teil 1: Kommentare und Herzen (P129)

## 1. Was in welcher Lage passiert

„wie sonst“ heißt: die Lage ändert nichts am Verhalten aus Abschnitt 4 des Plans. „entfällt“ nennt immer den Grund.

### Person

| Lage | Lesen | Schreiben | Löschen, Meine Kommentare | Herz | Melden, Blockieren |
|---|---|---|---|---|---|
| Gast | ja, wo der Text offen ist (A1) | tippen ja, beim Senden Weg zur Anmeldung, Text bleibt (B9) | entfällt, er hat keine | nur am Gerät, Zahl ohne ihn (C1) | Hinweis mit „Anmelden“, wie heute (D8) |
| Konto ohne Benutzernamen | wie sonst | Namenswahl, danach geht derselbe Text hinaus (B10) | entfällt, er hat keine | wie sonst | wie sonst |
| neues Konto | wie sonst | wartet auf Prüfung (B1, F1) | sieht den wartenden (D1) | wie sonst | wie sonst |
| vertraut | wie sonst | gleich sichtbar, außer bei Treffer (F2, F3) | wie sonst | wie sonst | wie sonst |
| Vertrauen gerade verloren | sichtbare bleiben | wieder wartend (F4) | sieht Grund und Datum (D2) | wie sonst | wie sonst |
| in der Schreibpause | wie sonst | Feld gesperrt mit Datum (B6, F6) | geht (F6) | geht | geht |
| hat jemanden blockiert | dessen Kommentare fehlen, die Zahl passt dazu (F10) | wie sonst | wie sonst | Zahl unverändert (F11) | aufheben im Profil, danach sind sie wieder da (D7) |
| wurde blockiert | sieht alles, erfährt nichts (F10) | wie sonst, der andere sieht es nicht | wie sonst | wie sonst | wie sonst |
| beide blockieren sich | jeder sieht den anderen nicht (F10) | wie sonst | wie sonst | Zahl unverändert | zwei Blocks, jeder hebt seinen auf |
| hat die Verfasserin der Geschichte blockiert | Geschichte weg, Server antwortet `22023` (F12) | `22023`, derselbe Satz wie „gibt es nicht“ | über „Meine Kommentare“ (D3) | Wegnehmen geht | entfällt, die Geschichte ist nicht zu sehen |
| Verfasserin der Geschichte | auch über „Meine Geschichten“ (D5) | ja, ohne „Verfasserin“, solange der Name nicht an der Geschichte steht (F13) | wie sonst | wie sonst | fremde ja, eigene nein |
| Konto geschlossen oder gelöscht | seine Kommentare fehlen allen sofort (F19) | `42501` | alles gelöscht (F19) | aus der Zahl heraus (F19) | Block und Meldungen weg |
| Moderation | wie sonst, eigene Blocks wirken nur hier | eigene freigeben geht, ohne Coins (F9) | wie sonst | wie sonst | entscheiden auf der Prüfseite |
| 16 oder 17 | wie sonst, geprüfte Texte | wie sonst | wie sonst | wie sonst | wie sonst |

### Gerät

| Lage | Lesen | Schreiben | Rest |
|---|---|---|---|
| App beendet | lädt neu, nichts Fremdes liegt am Gerät | Entwurf und Kennung sind noch da (B4, B8) | Gastherzen liegen da (C1) |
| Hintergrund | Rückkehr nach mehr als 5 Minuten lädt die erste Seite neu (A9) | läuft zu Ende, Ergebnis steht nach der Rückkehr da | Herz läuft zu Ende |
| gedreht, 320 dp, Schrift 3.0 | ein Umbruch, keine feste Höhe, kein inneres Scrollfenster (A7) | Feld wächst bis 5 Zeilen, Pfeil daneben, nie von der Tastatur verdeckt (A7, Handy) | Knöpfe mindestens 48 dp |
| Uhr falsch | Zeiten nach `server_time`, nie „in 3 Stunden“ (A5) | Grenzen zählt der Server | wie sonst |
| Speicher voll | wie sonst | Entwurf lebt nur im Speicher, Senden geht (B11) | Gastherz hält bis zum Beenden |
| alte App | unbekannte Felder egal, unbekannter Zustand „Wird noch geprüft“ (A8) | wie sonst | unbekannter Grund: Satz ohne Grund (D2) |
| zweites Gerät | zeigt es nach dem nächsten Laden | Grenzen gemeinsam (F7) | dort gelöscht: hier `deleted` als Erfolg (B12); Herz: der letzte Wunsch gewinnt (C4) |
| Vorleser | je Kommentar ein Element: Name, Zeit, Sprache, Text, dann die Knöpfe (A6) | Ergebnis wird angesagt (B1) | Herz sagt gedrückt oder nicht und die Zahl (C2) |
| weniger Bewegung, dunkel | keine Bewegung außer dem Blatt; beide Farben, Kontrast mindestens 4,5 zu 1 (A7) | wie links | Herz wechselt ohne Hüpfen (C2) |

### Netz

| Lage | Lesen | Schreiben | Löschen, Herz, Melden |
|---|---|---|---|
| keins am Anfang | „Kommentare brauchen Netz“ mit „Noch einmal“ (A4) | Text bleibt, Satz (B3) | Satz, der alte Stand steht wieder da (C5) |
| weg, während etwas da ist | Geladenes bleibt (A4) | wie oben | wie oben |
| langsam | Platzhalter in fester Höhe, die Seite springt nicht (A4) | Pfeil dreht, Feld gesperrt, zweiter Tipp tut nichts (B2) | gesperrt, zweiter Tipp tut nichts |
| Antwort verloren | entfällt, Lesen lässt sich wiederholen | gesperrt, „Noch einmal senden“ mit derselben Kennung (B4, B5, F8) | dieselbe Kennung, zweites Mal ist Erfolg (B12, F8) |
| Server lehnt ab | Abschnitt fehlt bei `22023` (A3) | je Fehler ein Satz (B6) | je Fehler ein Satz |
| Wartung, `5xx` | wie „keins“ | wie „keins“, nicht wie „verloren“, wenn der Server geantwortet hat | wie „keins“ |
| Migration fehlt | Abschnitt fehlt, kein Fehler (A3) | entfällt, kein Feld da | entfällt |

### Ort

| Lage | Lesen | Schreiben, Herz |
|---|---|---|
| verweigert, ungenau, weit weg | nicht gesammelt: Abschnitt fehlt mit dem Rest des Textes (A2). Gesammelt: wie sonst | wie Lesen |
| vor Ort, nicht gesammelt | ja (A1) | Schreiben: „Sammle die Geschichte zuerst“ (B6). Herz geht |
| unterwegs verloren oder springend | der Abschnitt verschwindet mit dem Text, der Entwurf bleibt (A2) | wie Lesen |
| vorgetäuscht | zeigt dasselbe wie vor Ort, das weiß schon das Sammeln nicht | keine eigene Gefahr |

### Daten

| Lage | Lesen | Schreiben, Prüfen |
|---|---|---|
| keiner | eine Zeile „Warst du dort?“, keine Null (A1) | wie sonst |
| einer, drei, vier | bis drei ohne „Alle“, ab vier mit (A1) | wie sonst |
| sehr viele (10.000) | 20 je Seite nach `visible_at` und Kennung, nichts doppelt, nichts übersprungen, wenn oben neue dazukommen (F14) | drei Listen auf der Prüfseite, je 50 (E1) |
| archiviert | nur wer gesammelt oder geschrieben hat (F15) | nein. Wartende werden noch entschieden, mit Coins (F15) |
| korrigiert | bleibt am Fakt (F15) | Grund „überholt“ ohne Folgen (F5) |
| entfernt, während jemand liest | bleibt bis zum nächsten Laden, melden gibt „gibt es nicht mehr“ (D8) | 40001 für die zweite Entscheidung (F16) |
| andere Sprache | Zeichen „DE“ oder „EN“ (A6) | gespeichert wird die App-Sprache (B1) |
| sehr lang, ein Wort mit 500 Zeichen, 100 Zeilen | bricht um, ab 8 Zeilen „Mehr anzeigen“ (A7) | Zähler und Grenze (B7) |
| nur Emojis, nur Leerzeichen, unsichtbare Zeichen, Schreibrichtung umgedreht | wird wie Text gezeigt | aufräumen, leer geht nicht hinaus (B7, F17) |
| Name fehlt oder gesperrt | „Name ausgeblendet“, Melden und Blockieren gehen (F18) | Prüfseite zeigt ihn der Moderation (E1) |

### Zeit

| Lage | Verhalten |
|---|---|
| zwei Tipps, zwei Geräte zugleich | ein Kommentar je Kennung; zusammen nie mehr als 10 und 3 (B2, F7) |
| falsche Reihenfolge | Freigabe des älteren nach dem neueren: jeder erscheint oben, wenn er sichtbar wird (F14) |
| Löschen und Freigeben zugleich | eins gewinnt. Erst gelöscht: Freigabe `40001`. Erst frei: danach gelöscht, Coins bleiben (F16) |
| Mitternacht, Zeitumstellung, Zeitzone | keine Rolle, alle Grenzen zählen 24 Stunden rückwärts (F6, F7) |
| Freigabe nach Tagen | Coins wie beim Schreiben festgelegt, Hinweis bei der Verfasserin trotzdem (F9, F20) |
| sechs Monate nach der Ablehnung | Text weg, `restore` gibt `40001` (F21) |

### Missbrauch und Lebenslauf

| Lage | Verhalten |
|---|---|
| löschen und neu schreiben für Coins | einmal je Konto und Fakt (F9) |
| veränderte App trägt alles als gesammelt ein | darf schreiben, bekommt keine Coins (F9, E-445) |
| fremde Kennung beim Löschen, Entscheiden, Melden | `42501` oder `22023`, die Antwort sagt nicht, ob es sie gibt (F8, F16) |
| Werbung, gleicher Text überall | Links und Wiederholung abgelehnt, zehn am Tag, dann Schreibpause (F6, F17) |
| Beleidigung | Treffer geht in die Prüfung, die Person erfährt nicht, welches Wort (F3) |
| alles abgreifen | Lesen ist öffentlich wie die Rangliste. Höchstens 50 je Aufruf, keine Kontonummer, keine E-Mail (F14) |
| erster Besuch | nur die Zeile und das Feld, keine Erklärung |
| Anmeldung mittendrin | Entwurf geht mit, Sammlung wird erst abgeglichen, dann geht das Feld auf (B9) |
| neues Konto mit Mail-Bestätigung | der Entwurf wartet am Gerät, bis sich jemand von dieser Seite aus anmeldet (B9) |
| Abmelden mittendrin | was hinaus ist, gilt. Nichts Neues geht unter dem nächsten Konto hinaus, Entwürfe weg (B8, C5) |
| Schalter auf dem Server aus | Abschnitt fehlt, „Meine Kommentare“ mit Löschen bleibt (A3, D3) |
| nur Kommentare aus (J153 c) | Herz und Zahl bleiben (A3) |

## 2. Tests

### A. Lesen (P129a), Naht: Vertragssatz am Port, Widget-Test der `FactPage` mit Fake

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| A1 | 0, 1, 3, 4 und 12 Kommentare, Gast, Text offen | Akte geöffnet | die Zeile; einer; drei ohne „Alle“; drei und „Alle 4 …“; drei und „Alle 12 …“ |
| A2 | nicht gesammelt und nicht vor Ort, dann vor Ort, dann wieder nicht | Akte gebaut | kein Abschnitt und keine Anfrage; Abschnitt; kein Abschnitt |
| A3 | Schalter aus; `comments_enabled` falsch; beide falsch; `PGRST202`; `22023` | geöffnet | nichts; nur das Herz; nichts; nichts; nichts. Nie ein Fehlerkasten |
| A4 | Laden dauert, scheitert, gelingt beim zweiten Mal, scheitert beim dritten | geöffnet, „Noch einmal“, neu geladen | Platzhalter, Satz, Liste, die alte Liste bleibt |
| A5 | Uhr des Handys zwei Tage zurück | Kommentar von vor zwei Stunden | „vor 2 Stunden“ |
| A6 | englische App, ein deutscher und ein englischer | gelesen | nur der deutsche trägt „DE“, sein Text hat die Sprache Deutsch für den Vorleser, je Kommentar ein Element |
| A7 | 320 dp, Schrift 3.0, hell und dunkel, 500 Zeichen ohne Leerzeichen, 100 Zeilen | gebaut | kein Überlauf, „Mehr anzeigen“, Knöpfe mindestens 48 dp, Kontrast |
| A8 | Zustand `archived_by_robot`, fehlendes Feld `coins_possible` | gelesen | „Wird noch geprüft“; keine Coins versprochen |
| A9 | Blatt mit zwei geladenen Seiten | Rückkehr nach 6 Minuten, nach 4 | erste Seite neu; nichts |
| A10 | Konto wechselt, während die Seite lädt | Antwort kommt | die Liste des alten Kontos erscheint nicht (E-100) |

### B. Schreiben (P129b), Naht: `CommentText`, Notifier am Port, Router-Test

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| B1 | `can_comment.ok`, App deutsch | „ Die Glocke läutet. “ gesendet | Port bekommt den aufgeräumten Text, `de`, eine Kennung; die Karte steht oben mit „Wird noch geprüft“; Feld leer; Ansage |
| B2 | Anfrage läuft | zweiter Tipp, Eingabetaste | ein Aufruf |
| B3 | Port wirft `offline` | gesendet | Text steht da, Satz, Feld offen |
| B4 | Port wirft `unclear`, App neu gestartet | „Noch einmal senden“ | derselbe Text, dieselbe Kennung, Feld bis dahin gesperrt |
| B5 | wie B4, der Server hatte gebucht | wiederholt | ein Kommentar, Feld offen und leer |
| B6 | jeder Grund aus `can_comment` und jeder Fehler aus Abschnitt 5 | geöffnet, gesendet | genau der Satz aus der Liste unten, der Text bleibt |
| B7 | 399, 400, 500, 501 Codepunkte; „👨‍👩‍👧“ 100-mal; nur U+200B; drei Leerzeilen | getippt | kein Zähler; Zähler; geht; gesperrt; 500 geht; gesperrt; eine Leerzeile |
| B8 | Entwürfe zu 21 Fakten | geschrieben, danach abgemeldet | der älteste ist weg; danach keiner mehr, der Schlüssel steht in `accountScopedKeys` |
| B9 | Gast mit Text, hat den Fakt gesammelt | senden, anmelden, Abgleich läuft, fertig | zurück auf der Akte mit Text, „wird abgeglichen“, dann offen. Der Entwurf zu einem anderen Fakt bleibt beim Gast |
| B10 | Konto ohne Namen | senden, Namen wählen; vergeben; abbrechen | Text geht hinaus; Fehler am Feld; Text bleibt |
| B11 | Gerätespeicher wirft | getippt und gesendet | es geht hinaus, eine Meldung ohne den Text |
| B12 | eigener Kommentar, auf dem anderen Gerät schon gelöscht | löschen, bestätigen | weg, kein Fehler; „Abbrechen“ ändert nichts |
| B13 | Antwort `visible` mit 2 Coins, mit 0 | gesendet | Guthaben neu geladen und „+2 Coins“; nichts davon |

### C. Herz (P129c), Naht: Notifier am Port

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| C1 | Gast, Zahl 12, dann 0 | Herz | gefüllt, weiter 12; gefüllt, keine Zahl. Nach Neustart gefüllt |
| C2 | Konto, Zahl 0 | Herz, wieder weg | 1; keine Zahl. Vorleser sagt Zustand und Zahl |
| C3 | Gastherzen 1, 2, 3; Konto hat 2; 3 ist archiviert | angemeldet | 1 geht hoch, 2 nicht, 3 fällt weg, Gastliste leer |
| C4 | an, aus, an in schneller Folge | Antworten kommen langsam | Anfragen nacheinander, am Ende an |
| C5 | Netz weg nach dem ersten von zwei Gastherzen; Abmelden mitten im Aufruf | Abgleich | das zweite bleibt beim Gast; kein weiterer Aufruf |

### D. Meine Kommentare, Hinweise, Melden (P129d), Naht: Notifier am Port, Widget-Test

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| D1 | je einer wartend, sichtbar, abgelehnt, entfernt | Seite geöffnet | vier Zeilen mit Zustand, Titel, Datum; keine: leere Seite mit Satz |
| D2 | abgelehnt mit jedem Grund, mit Notiz, mit unbekanntem Grund | geöffnet | Satz je Grund, Notiz, Mailadresse für den Widerspruch; Satz ohne Grund |
| D3 | Schalter auf dem Server aus, zwei Kommentare | Profil | Eintrag da, Löschen geht; ohne Kommentare fehlt der Eintrag |
| D4 | Titel fehlt, weil die Verfasserin blockiert ist | geöffnet | „Geschichte nicht mehr verfügbar“, Löschen geht |
| D5 | Verfasserin, nie gesammelt, 2 neue an A und 1 an B | Reiter, A geöffnet | Punkt; „2 neue“; danach nur noch B |
| D6 | eigener Kommentar, fremder Kommentar | Knöpfe | Löschen; Melden und Blockieren |
| D7 | Kommentar blockiert, danach im Profil aufgehoben | beides | Liste, Zahl, Rangliste und Autorname neu geladen, beide Male |
| D8 | Gast; Kommentar inzwischen entfernt | melden | Anmeldung; „gibt es nicht mehr“ |

### E. Prüfseite (P129e), Naht: Widget-Test mit Fake

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| E1 | drei Listen, 51 wartende | geöffnet | 50 und mehr beim Scrollen; Treffer markiert; Name auch, wenn gesperrt; frische Ablehnungen oben |
| E2 | keine Rolle | Adresse geöffnet, Server `42501` | Satz und zurück, kein Eintrag im Profil |
| E3 | ablehnen ohne Grund, `other` ohne Notiz | bestätigt | gesperrt |
| E4 | `40001` | entschieden | „Schon entschieden“, Liste neu |
| E5 | Antwort verloren | noch einmal | dieselbe Kennung |
| E6 | Meldeblatt, 100 Familien-Emojis | gesendet | gesperrt ab 500 Codepunkten (E-447) |

### F. Server (P129f), Naht: pgTAP über die öffentlichen Funktionen

| Nr. | Gegeben | Wenn | Dann |
|---|---|---|---|
| F0 | Treffer der Liste, `review_mode` `all`, `trusted`, `none` | vertrautes Konto schreibt | jedes Mal wartend; ohne Treffer: wartend, sichtbar, sichtbar |
| F1 | neues Konto, `review_mode` `trusted` | schreibt | `pending`; anderes Konto und Gast sehen weder Text noch Zahl; eigenes sieht ihn in `mine` |
| F2 | 2 Freigaben; 3; 3, davon einer gelöscht; 3 automatische | schreibt | wartend; sichtbar; sichtbar; wartend |
| F3 | vertraut; 25 harmlose Sätze (1488, Nazizeit, Hitlerputsch, Ignazius, Ansporn, Analyse, dicke Mauer, …); 10 Beschimpfungen; Mail; Telefon | schreibt | alle 25 sichtbar; die übrigen wartend, die Antwort nennt kein Wort |
| F4 | vertraut, einer wird entfernt | schreibt gleich, nach 90 Tagen minus und plus einer Sekunde | wartend, wartend, sichtbar; frühere bleiben sichtbar |
| F5 | entfernt als `outdated`, als `spoiler`; entfernt und dann `restore` | schreibt | sichtbar in allen drei Fällen |
| F6 | 3 ernste Ablehnungen in 30 Tagen | schreibt, löscht, Herz; nach Ablauf | `55000 comments paused` mit Zeitpunkt, geht, geht; geht |
| F7 | 9 in 24 Stunden, zwei Sitzungen zugleich; 3 am Fakt, einer gelöscht | beide schreiben | einer geht, einer `54000`; danach geht es wieder |
| F8 | dieselbe Kennung zweimal; mit anderem Text; fremder Kommentar | schreiben, löschen | dieselbe Antwort, eine Zeile; `22023`; `42501`. In `command_receipts` steht der Text nicht (E-446) |
| F9 | geprüfter Besuch; nur `offline_note`; gelöscht und neu; sechster in 24 Stunden, in jeder Reihenfolge freigegeben; Regel 0; selbst freigegeben; `restore` | sichtbar | 2; 0; einmal; genau fünf zahlen; 0; 0; einmal. Buchung gleich Guthaben (95_bilanz) |
| F10 | A blockiert B, B blockiert A, beide, keiner | A und B lesen | Liste und Zahl passen je Leser zusammen |
| F11 | B hat ein Herz, A blockiert B | A liest | `like_count` unverändert |
| F12 | A blockiert `stories` an der Geschichte von V, V hat anderswo kommentiert | A liest beides | `22023`; der Kommentar von V steht weiter da |
| F13 | V schreibt unter die eigene Geschichte, Name aus, dann an | anderer liest | kein Hinweis auf V; `is_author` wahr |
| F14 | 45 Kommentare, gleiche `visible_at`, zwischen zwei Seiten kommen neue dazu | Seiten gelesen, Limit 0, 51, kaputter Cursor | jeder der 45 genau einmal; `22023`; keine Kontonummer in der Antwort |
| F15 | archiviert, nachdem einer wartet | Sammlerin, Verfasserin, Fremde lesen; schreiben; freigeben | ja, ja, `22023`; `55000 fact archived`; sichtbar mit Coins |
| F16 | jede Entscheidung aus jedem der fünf Zustände | entschieden | genau die Übergänge der Tabelle, sonst `40001`; ohne Rolle `42501`; zwei Sitzungen: eine gewinnt |
| F17 | Beispiele zum Aufräumen und zu Links („St.Peter“, „fertig.Da“, `www.x.de`, `HTTP://`, `laden.shop`) | schreibt | dieselben Ergebnisse wie der Dart-Test aus derselben Liste |
| F18 | Name kommt auf die Verbotsliste, Karte abgeschaltet | liest | `username` leer; `player_handle` leer; blockieren über den Kommentar geht |
| F19 | Konto geschlossen, dann gelöscht | andere lesen, `60_konto_loeschen` | sofort weg aus Liste und Zahlen; keine Zeile mehr, auch keine Abschrift |
| F20 | geschrieben Montag, Geschichte Dienstag gesehen, freigegeben Mittwoch; eigener; von Blockierten | Hinweise | 1; 0; 0 |
| F21 | Ablehnung 6 Monate minus und plus einen Tag alt | nächste Entscheidung der Moderation | Text da; Text weg, `restore` `40001` |
| F22 | zwei Kommentare an einem Fakt gemeldet, einer davon von der Person gelöscht | Prüfseite, `remove` | je Kommentar die eigene Zahl; Abschrift lesbar; Meldung zu, Vertrauen weg |
| F23 | jede neue Tabelle | `anon`, `authenticated`, `service_role` | kein Recht |

### Von Hand (Emulator oder Handy)

- Tastatur verdeckt weder Feld noch Pfeil, auch mit Schrift 3.0 und im Querformat.
- Vorleser spricht einen deutschen Kommentar in der englischen App deutsch.
- Anmeldung mit echter Bestätigungsmail und zurück zum Entwurf.
- Blatt mit 200 Kommentaren scrollt ruckelfrei.

## 3. Texte

Vorhandene Schlüssel bleiben: `fact.addComment`, `fact.sendComment`, `fact.commentCount`, `fact.likeAria`, `fact.unlikeAria`,
`fact.now`. Neu, vorläufig bis Janek darübergelesen hat:

| Stelle | Deutsch | Englisch |
|---|---|---|
| noch keiner | Warst du dort? Erzähl, was dir aufgefallen ist. | Have you been there? Tell us what you noticed. |
| alle | Alle {n} Kommentare | All {n} comments |
| Coins am Feld | 2 Coins, sobald dein Kommentar erscheint. | 2 coins once your comment is live. |
| wartet | Wird noch geprüft. Bis dahin siehst nur du ihn. | Being checked. Until then only you can see it. |
| abgelehnt | Nicht veröffentlicht: {Grund} | Not published: {reason} |
| entfernt | Entfernt: {Grund} | Removed: {reason} |
| Widerspruch | Siehst du das anders? Schreib an support@fact-guide.com. | Think we got it wrong? Write to support@fact-guide.com. |
| nicht gesammelt | Sammle die Geschichte zuerst, dann kannst du schreiben. | Collect the story first, then you can comment. |
| Abgleich läuft | Deine Sammlung wird noch abgeglichen. Gleich kannst du schreiben. | Your collection is still syncing. You can comment in a moment. |
| kein Name | Kommentare stehen unter deinem Benutzernamen. Such dir zuerst einen aus. | Comments appear under your username. Pick one first. |
| archiviert | Diese Geschichte ist archiviert. Neue Kommentare gehen nicht mehr. | This story is archived. It takes no new comments. |
| Link | Links gehen hier nicht. Schreib es bitte in eigenen Worten. | Links aren't allowed here. Please use your own words. |
| Wiederholung | Das hast du gerade schon geschrieben. | You've just written that already. |
| je Fakt | Drei Kommentare je Geschichte sind die Grenze. Lösch einen, dann ist wieder Platz. | Three comments per story is the limit. Delete one to make room. |
| je Tag | Zehn Kommentare am Tag sind die Grenze. Weiter geht es {Zeit}. | Ten comments a day is the limit. You can go on {time}. |
| Schreibpause | Drei deiner Kommentare mussten wir ablehnen. Ab {Datum} kannst du wieder schreiben. | We had to turn down three of your comments. You can write again from {date}. |
| kein Netz | Kein Netz. Dein Text bleibt hier stehen. | You're offline. Your text stays here. |
| Lesen geht nicht | Kommentare brauchen Netz. | Comments need a connection. |
| unklar | Wir wissen noch nicht, ob dein Kommentar angekommen ist. | We don't know yet whether your comment arrived. |
| unklar, Knopf | Noch einmal senden | Send again |
| löschen | Kommentar löschen? Das lässt sich nicht rückgängig machen. | Delete this comment? You can't undo this. |
| Name fehlt | Name ausgeblendet | Name hidden |
| Seite | Meine Kommentare | My comments |
| Seite leer | Du hast noch nichts geschrieben. | You haven't written anything yet. |
| Geschichte weg | Geschichte nicht mehr verfügbar | Story no longer available |
| neu | {n} neue Kommentare | {n} new comments |
| blockieren | Du siehst keine Kommentare von {name} mehr, und {name} verschwindet aus deiner Rangliste. {name} erfährt davon nichts. | You won't see comments by {name} any more, and {name} disappears from your leaderboard. {name} won't be told. |

Gründe in der Reihenfolge des Servers: Beleidigend / Sexueller Inhalt / Gewalt / Werbung / Private Angaben über andere /
Gibt sich als jemand anderes aus / Hat nichts mit dem Ort zu tun / Ist inzwischen überholt, danke für den Hinweis / Verrät ein
Rätsel / Anderer Grund. Englisch: Offensive / Sexual content / Violence / Advertising / Private details about others /
Impersonation / Not about this place / Out of date by now, thanks for the pointer / Gives away a puzzle / Another reason.
