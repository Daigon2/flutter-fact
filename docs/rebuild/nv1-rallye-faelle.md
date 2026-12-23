# Rallye: jeder Fall, jede Regel, jeder Test

Stand 23.12.2026. Gehört zu `nv1-rallye.md` (der Plan). Hier steht, was in **jeder** Lage passiert und welcher Test es
belegt. Widersprechen sich beide, gilt dieses Dokument. Gebaut ist nichts.

Die Empfehlungen zu J140 bis J147 gelten als Arbeitsannahme. Was sich bei einer anderen Antwort ändert, steht in 1.10.

## Stufe 1: Schnellstart mit Freunden (R1 bis R12)

### 1.1 Zahlen an einer Stelle

Alle stehen in `RoundRules` (`lib/features/rally/domain/round_rules.dart`). App, Attrappe und Tests lesen sie dort, die
Datenbank bekommt dieselben Werte und der Vertragstest vergleicht das Verhalten.

| Regel | Wert | Genau an der Grenze | Quelle |
|---|---|---|---|
| Personen | 1 bis 8 | die 9. bekommt „voll“ | Plan 4.2 |
| Teams | 1 oder 2 | | Prototyp |
| Dauer gleich Zeitlimit | 30, 60, 90 min | andere Werte lehnt der Server ab | Prototyp |
| Stationen als Ziel | 3, 6, 8 | nie unter 3; der Server nimmt 3 bis 12 | Prototyp, `stationCountFor`, nachgerechnet |
| Gehtempo, Umweg, Aufenthalt | 4 km/h, mal 1,3, 4 min je Station | Schätzung gleich Dauer ist erlaubt | Prototyp |
| Ankunft | Abstand höchstens 60 m plus Ungenauigkeit, davon höchstens 40 m | genau darauf zählt als da | `rally-play.jsx:18` |
| Fakt sammeln | 50 m, Ungenauigkeit bis 30 m | bleibt unverändert, Server prüft | `collect_fact` |
| Nachlauf | 60 s nach Zeitende | bei genau 60 s noch angenommen | Plan 4.7 |
| Später Beitritt | bis zur halben Zeit | bei genau der Hälfte noch erlaubt | Plan 4.7 |
| Gastgeber still | 3 min ohne Lebenszeichen | ab genau 3 min | neu, vorher 10 |
| Warteraum verfällt | 3 h nach dem Anlegen | | neu, vorher 90 Tage |
| Lebenszeichen | App vorn: spätestens alle 60 s lesen, ohne Signal alle 15 s | im Hintergrund nie | neu |
| Tempo-Bonus | 50 und 30, nur bei 2 Teams | mehr als die Hälfte selbst gemeldet: 0; mehr als 8 km/h: 0 | Prototyp |
| Auslassen ohne Verlust des Bonus | 1 Station | bei der zweiten entfällt der Bonus | Plan 4.3 |
| Name | 1 bis 20 Zeichen | | Plan 5.2 |
| Falsche Codes | 10 in 10 min je Konto | der 11. bekommt „zu oft“ | Plan 5.3 |
| Neue Runden | 1 aktive, 20 in 24 h je Konto | | neu |
| Ergebnis öffnet sich von selbst | bis 12 h nach dem Ende | danach als Karte, bis die Runde gelöscht ist | Prototyp |
| Löschen | 30 Tage nach dem Ende | | J147 |

### 1.2 Die Runde als Zustandsautomat

Der Server führt ihn, die App zeigt ihn nur.

| Von | Nach | Auslöser |
|---|---|---|
| offen | läuft | `StartRound` |
| offen | abgesagt | `CancelRound`, die letzte Person geht, 3 h sind um |
| läuft | beendet | jedes Team mit Leuten ist fertig, Zeitende plus 60 s, `EndRound`, die letzte Person geht |

Beendet und abgesagt sind endgültig. Eine **Auflösung** gibt es in Stufe 1 nicht, weil der Schnellstart keine
Schätzfragen enthält. Kein Zustand ist ohne Ausgang: offen und läuft enden spätestens durch die Uhr.

**Absagen geht nur, solange die Runde offen ist.** Danach heißt es „Runde beenden“ und führt zum Ergebnis.

Fällige Übergänge holt jede Funktion zuerst nach (`rally_settle`). Damit niemand auf einen fremden Aufruf wartet, plant
die App selbst einen Lesezugriff auf Zeitende plus 61 Sekunden.

**Eine Station für ein Team:**

| Von | Nach | Auslöser |
|---|---|---|
| vor uns | offen | `ReportArrival` |
| vor uns oder offen | erledigt, ausgelassen | `SkipStation` |
| offen | erledigt, richtig oder falsch | `AnswerStation` |
| offen | zweiter Versuch | `AnswerStation` falsch, und es ist keine Auswahl und kein Kompass |
| zweiter Versuch | erledigt, richtig oder falsch | `AnswerStation` mit Versuch 2 |
| zweiter Versuch | erledigt, falsch | `SkipStation` („Weiter ohne zweiten Versuch“) oder `ReportArrival` an der nächsten Station |

**Dran** ist die erste nicht erledigte Station in der Reihenfolge des Teams. Ist die letzte erledigt, ist das Team
fertig. Eine eigene Meldung „Wir sind am Ziel“ gibt es nicht: Sie wäre eine weitere Sackgasse bei falschem GPS und
zugleich der Weg zu E-391. Als Zeit zählt die letzte Station. „Zurück zum Startpunkt“ steht danach als Vorschlag da.

### 1.3 Wer darf was

„Alle“ heißt: jede Person, die dabei ist, auch als Gast.

| Aktion | offen | läuft | beendet, abgesagt |
|---|---|---|---|
| ansehen (`preview`), beitreten (`join`) | wer den Code hat | wer den Code hat, bis zur Hälfte der Zeit; wer schon dabei war, immer | „nicht gefunden“ |
| `StartRound` | Gastgeber; alle, wenn er 3 min still ist oder es keinen gibt | gibt den Stand zurück | „vorbei“ |
| `SetTeamCount` | Gastgeber | „läuft schon“ | „vorbei“ |
| `RemoveMember`, `RenewCode` | Gastgeber, nie sich selbst | Gastgeber | „vorbei“ |
| `MoveMember` | gibt es nicht, Teams entstehen beim Start | Gastgeber, solange die Person noch nicht geantwortet hat und ihr Team nicht leer wird | „vorbei“ |
| `CancelRound` | Gastgeber | „läuft schon“ | gibt den Stand zurück |
| `EndRound` | „noch nicht gestartet“ | Gastgeber, mit Rückfrage | gibt den Stand zurück |
| `ReportArrival`, `TakeHint`, `AnswerStation`, `SkipStation` | „noch nicht gestartet“ | alle, nur für das eigene Team | „vorbei“ |
| `LeaveRound` | alle | alle | nicht nötig, siehe nächste Zeile |
| `DismissResult` | nicht möglich | nicht möglich | alle, blendet die Runde für diese Person aus |

Wer keiner der Rollen entspricht, bekommt `42501 lead required`. Wer nicht dabei ist, bekommt bei jeder Aktion
`P0002 round not found`, nie einen Hinweis, dass es die Runde gibt.

**Der Gastgeber geht.** Die am längsten beigetretene Person mit Konto übernimmt. Gibt es nur Gäste, bleibt die Runde
ohne Gastgeber: Starten dürfen dann alle, entfernen und beenden niemand, das Ende kommt über die Regeln oben.
**Kommt er wieder**, ist er ein gewöhnlicher Mitspieler.

### 1.4 Antworten: gleichzeitig, verspätet, doppelt

1. Jede Antwort nennt Station **und Versuch** (1 oder 2). Hat das Team Versuch 1 schon verbraucht, gilt eine zweite
   „erste“ Antwort als überholt. Sie verbraucht nichts und erzeugt keinen Fehler, sondern `superseded` mit dem Namen der
   schnelleren Person.
2. Bei jeder Aktion kommt `RoundReply` zurück: Ausgang (`applied`, `superseded`, `tooLate`) und der frische Stand.
3. Dieselbe Vorgangskennung mit demselben Inhalt liefert **denselben Ausgang und den heutigen Stand**. Die Quittung
   speichert nur den Ausgang. Ein gespeicherter alter Stand wäre falsch und enthielte Namen, die gelöscht gehören.
   Dieselbe Kennung mit anderem Inhalt ist `22023`.
4. Jeder Stand trägt `version`. Die App verwirft einen Stand, der älter ist als der gezeigte.
5. Ohne Netz merkt sich die App eine **Reihe** von Aktionen, nicht nur eine Antwort. Sie sendet der Reihe nach, jede mit
   ihrer Kennung. So kann ein Team ohne Empfang drei Stationen weitergehen. In der Reihe dürfen nur stehen:
   `ReportArrival`, `AnswerStation`, `SkipStation`. Ein Hinweis braucht Netz, weil sein Text erst vom Server kommt.
6. War die wartende Antwort falsch und hätte es einen zweiten Versuch gegeben, ist er mit der nächsten Ankunft verfallen
   (1.2). Die App sagt das im Ergebnis der Station.
7. Alles, was bis Zeitende plus 60 s ankommt, zählt. Die App nimmt ab dem Zeitende nichts Neues mehr an und zeigt „Die
   letzten Antworten kommen noch an“.

### 1.5 Punkte mit Beispielen

Die Tabelle liegt als `test/features/rally/fixtures/scoring_cases.json` vor. Attrappe und Datenbanktest lesen dieselbe
Datei. S1 bis S4 und S8 bis S10 sind mit `rally-engine.js` nachgerechnet und stimmen mit dem Prototyp überein. Die
übrigen folgen aus den Regeln im Plan 4.4.

| Nr. | Fall | Punkte |
|---|---|---|
| S1 | richtig im ersten Versuch | 100 |
| S2 | richtig, mit Hinweis | 75 |
| S3 | richtig im zweiten Versuch | 50 |
| S4 | mit Hinweis im zweiten Versuch (37,5, kaufmännisch gerundet) | 38 |
| S5 | falsch, falsch | 0 |
| S6 | Auswahl oder Kompass falsch: kein zweiter Versuch (der Prototyp gab einen) | 0 |
| S7 | ausgelassen | 0 |

Zwei Teams, sechs Stationen. „40:00“ ist die Spielzeit bei der letzten erledigten Station. Sie bringt Punkte, wenn nichts
anderes dasteht.

| Nr. | Team 1 | Team 2 | Ergebnis |
|---|---|---|---|
| S8 | 6 richtig, 40:00 | 5 richtig, 1 falsch, 35:00 | 600 + 30 = **630**, 500 + 50 = 550. Team 1 gewinnt |
| S9 | 6 richtig, 4 davon selbst gemeldet, 40:00 | 6 richtig, 45:00 | Team 1 ohne Bonus 600, Team 2 rückt auf Platz 1 im Tempo: **650** |
| S10 | wie S9, aber nur 3 selbst gemeldet | 6 richtig, 45:00 | genau die Hälfte ist erlaubt: **650** zu 630 |
| S11 | 5 richtig, 1 ausgelassen, 30:00 | 6 richtig, 40:00 | 500 + 50 = 550, 600 + 30 = **630** |
| S12 | 4 richtig, 2 ausgelassen, 25:00 | 5 richtig, 1 falsch, 40:00 | Bonus verloren: 400; 500 + 50 = **550** |
| S13 | 4 richtig bis 50:00, die 5. bei 58:00 falsch, Zeit um | 4 richtig bis 52:00, Zeit um | 400 zu 400, kein Bonus. Team 1 gewinnt, weil seine letzte **punktende** Station früher war |
| S14 | 5 richtig, 1 im zweiten Versuch, 4 selbst gemeldet, 38:00 | erste Station falsch, dann 5 richtig, 41:00 | 550 zu 500 + 50 = 550. Team 1 gewinnt über die Zeit |
| S15 | keine Station geschafft | keine Station geschafft | 0 zu 0, beide Platz 1, „Unentschieden“ |
| S16 | gleiche Punkte, letzte punktende Station in derselben Millisekunde | | beide Platz 1 |
| S17 | 6 richtig in 14 min bei 2,1 km Weg (9 km/h) | 6 richtig, 45:00 | Team 1 ohne Bonus 600, Team 2 **650** |
| S18 | ein Team, 5 richtig, 1 falsch | gibt es nicht | „500 von 600“, kein Platz, kein Bonus |
| S19 | 2 richtig, dann geben alle auf und gehen | 6 richtig, 45:00 | 200 zu **650**; Team 1 zählt mit, hat aber keinen Bonus |

**Warum „punktende“ Station (S13):** Nach der alten Regel (Zeit der letzten Antwort) verlöre ein Team den Gleichstand,
nur weil es noch eine Station versucht hat. Weiterspielen darf nie schaden.

### 1.6 Coins: eine Regel, ein Ort

Nur der Server rechnet. Der Stand trägt `reward` mit Zustand und Grund, nie eine Rechnung der App. 20 Coins bekommt, wer
beim Beenden **alles** erfüllt:

| Bedingung | sonst Grund |
|---|---|
| hat ein Konto | `guest` |
| ist noch dabei (nicht gegangen, nicht entfernt) | `left` |
| mindestens zwei Personen sind noch dabei, Gäste zählen mit | `alone` |
| das eigene Team hat mindestens 3 Stationen beantwortet, ausgelassene zählen nicht | `too_few_stations` |
| davon höchstens die Hälfte selbst gemeldet | `too_many_reported` |
| war dabei, bevor die Hälfte der Stationen des Teams erledigt war | `joined_late` |
| hat an diesem Kalendertag (Zeitzone der Stadt, Tag des Endes) noch keinen Bonus | `already_today` |

- Der Teamspieler zählt nach **derselben** Zeile, also höchstens einmal am Tag. Zwei Regeln wären zwei Schlupflöcher.
- Ein leerer Akku kostet nichts: Die Runde endet ohne das Handy, der Abruf geht bis zum Löschen der Runde.
- Bei Archivierung, Kontolöschung anderer und abgesagten Runden ändert sich an einem gezahlten Bonus nichts.
- Der billigste Betrug ist ein Konto mit eigenem Gasthandy und gefälschtem Standort. Er bringt 20 Coins am Tag, weniger
  als ein gesammelter Fakt (50). Das nehmen wir hin.

**Die Lösung bleibt bei einer falschen Antwort geheim, auch im Ergebnis (E-440).** Das Einzelrätsel zahlt 10 Coins und
hält die Lösung nach einer falschen Antwort bewusst zurück (`submit_puzzle_answer`). Zeigte die Runde sie, könnte man
allein auf dem Sofa Runden öffnen, überall falsch antworten und danach jedes Rätsel der Stadt kassieren. Die Runde sagt
darum nur richtig oder falsch und verweist auf den Fakt. Bei der richtigen Antwort kommt die Erklärung. `explanation`
ist im Stand ein Feld, das leer sein darf, eine andere Entscheidung (J165) ändert also nur den Server.

### 1.7 Namen

1. Vorn und hinten kürzen, Leerzeichen zusammenfassen. Steuerzeichen, Zeichen ohne Breite und Umkehrungen der
   Schreibrichtung ablehnen. 1 bis 20 Zeichen, mindestens ein Buchstabe oder eine Ziffer. Emoji dazu sind erlaubt.
2. **Eigene Prüfung `private.round_name_allowed`** auf der vorhandenen Wortliste. `username_allowed` allein reicht nicht:
   Sie kennt nur `a-z0-9_` und trennt nur am Unterstrich (E-443). Für die Runde gilt: Akzente weg, jedes andere Zeichen
   wird Trenner, Teilwörter werden **je Wort** gesucht und zusätzlich in einer Kette aus Einzelbuchstaben („f u c k“).
   Über Wortgrenzen hinweg wird nicht gesucht, sonst fiele „Thomas Pastor“ durch.
3. Steht der Name schon da, hängt der Server eine Zahl an: „Lea 2“. Der Name wird dafür vorher gekürzt.
4. Der Filter fängt nicht alles. Der Gastgeber kann entfernen, alle können melden (1.8, Zeile Beleidigung).
5. Codes werden gegen dieselbe Liste gewürfelt. Fünf Buchstaben reichen für mehrere Wörter, die darauf stehen.

### 1.8 Jede Handlung in jeder Lage

Spalten: **Einrichten** (Route, anlegen), **Beitreten** (Code, Vorschau, Name), **Warteraum** (starten, Teams, entfernen,
absagen, gehen), **Unterwegs** (Ankunft, Hinweis, Antwort, auslassen, gehen, beenden), **Ergebnis** (ansehen, Coins,
schließen). „Normal“ heißt: wie im Plan 4.2 bis 4.7 beschrieben, nichts Besonderes.

**Person**

| Lage | Einrichten | Beitreten | Warteraum | Unterwegs | Ergebnis |
|---|---|---|---|---|---|
| Gast | statt „Los“ steht „Dafür brauchst du ein Konto“; Dauer, Art und Name bleiben über die Anmeldung erhalten | Bestätigung „ab 16“ und Satz zu Coins, dann Sitzung, dann Beitritt | normal, darf bei stillem Gastgeber starten | normal, statt Sammeln „Mit Konto sammelst du diesen Fakt“ | ohne Coins, Einladung zum Konto für das nächste Mal |
| Konto | normal | normal | normal | normal | normal |
| neues Konto | normal, keine Wartezeit | normal, kein Benutzername nötig | normal | normal | normal |
| Gastgeber und Person haben sich blockiert (Art `player`) | merkt nichts | „nicht gefunden“, Text wie bei falschem Code | wer schon dabei ist, bleibt; der Gastgeber kann entfernen | ebenso | normal |
| zwei Mitspieler haben sich blockiert | entfällt, es gibt noch keine | beide dürfen, die App verrät nichts | Namen stehen normal da | normal | normal |
| Geschichten blockiert (Art `stories`) | keine Wirkung, sonst verriete sich die Verfasserin (P84) | keine Wirkung | keine | keine | keine |
| Konto wird gelöscht | Runde gibt es noch nicht | nicht möglich, Konto ist geschlossen | wie Gehen, Name weg, bei Gastgeber Übergabe | wie Gehen, Antworten bleiben beim Team, Name „Mitspieler“ | eigene Zeile weg, andere sehen „Mitspieler“ |
| Redaktion | wie Konto, keine Sonderrechte | ebenso | ebenso | ebenso, kennt vielleicht Lösungen, höchstens 20 Coins | wie Konto |
| unter 16 | Konto verlangt schon 16 | Gast bestätigt 16, ohne Haken kein Beitritt | nicht erkennbar | nicht erkennbar | nicht erkennbar |

**Gerät**

| Lage | Einrichten | Beitreten | Warteraum | Unterwegs | Ergebnis |
|---|---|---|---|---|---|
| App beendet | Auswahl weg, nichts angelegt; war „anlegen“ schon unterwegs, findet `current()` die Runde | Code neu eingeben; war „beitreten“ durch, findet `current()` die Runde | öffnet wieder den Warteraum | öffnet wieder die Station; wartende Aktionen werden gesendet | öffnet sich bis 12 h, danach Karte |
| Hintergrund | normal | normal | keine Meldung vom System; beim Öffnen neu lesen. Der Text sagt „Lass die App offen“ | neu lesen, bis dahin Restzeit mit „wird aktualisiert“ | normal |
| gedreht | Eingaben bleiben | bleiben | normal | Antwort im Feld bleibt | normal |
| Uhr falsch | ohne Wirkung | ohne Wirkung | ohne Wirkung | Restzeit aus Serverzeit und Stoppuhr, nicht aus der Geräteuhr | ohne Wirkung |
| Speicher voll | ohne Wirkung | ohne Wirkung | ohne Wirkung | Aktion wird trotzdem gesendet; nur bei Neustart ohne Netz geht sie verloren, das wird gemeldet | ohne Wirkung |
| alte App-Fassung | Server lehnt ab: „Bitte aktualisiere FACT“ | ebenso, vor dem Beitritt | ebenso | Server hält alte Formen lesbar, solange eine Runde läuft (höchstens 4,5 h) | normal |
| zweites Gerät, selbes Konto | sieht die offene Runde statt des Formulars | dieselbe Person, kein zweiter Platz | beide zeigen dasselbe | beide dürfen handeln, wie zwei Leute im selben Team | beide; Coins einmal |
| 320 dp, Schrift 3.0 | alles scrollt, Knöpfe umbrechen | Code bleibt eine Zeile, notfalls kleiner skaliert | Namen kürzen mit „…“, Knöpfe untereinander | Restzeit und Punkte untereinander, Eingabe über der Tastatur | normal |
| Vorlesen | normal | Code wird buchstabiert | neue Person wird angesagt | Ankunft, Ergebnis und „noch 5 Minuten“ werden angesagt, nicht jede Sekunde | Platz und Punkte in einem Satz |
| weniger Bewegung | normal | normal | normal | Übergänge ohne Bewegung | keine Konfetti |
| dunkel | normal | normal | QR-Bild behält hellen Grund | normal | normal |

**Netz**

| Lage | Einrichten | Beitreten | Warteraum | Unterwegs | Ergebnis |
|---|---|---|---|---|---|
| keines am Anfang | Route erscheint, wenn die Fakten da sind; „Los“ sagt „Eine Runde braucht Netz“ | „Zum Beitreten brauchst du Netz“, Code bleibt stehen | letzter Stand mit „Keine Verbindung“ | Weg, Karte aus dem Speicher und alle Fragen sind da | „Ergebnis kommt, sobald du Netz hast“ |
| weg mitten im Schreiben | gleiche Kennung noch einmal, es entsteht eine Runde | ebenso, ein Platz | Knopf wird wieder frei, zweiter Druck nimmt dieselbe Kennung | Reihe (1.4) | Abruf der Coins wird wiederholt, zahlt einmal |
| langsam | Knopf gesperrt mit Text, nach 10 s „Noch mal versuchen“ mit derselben Kennung | ebenso | ebenso | Ergebnis kommt nach, Weitergehen ist möglich | ebenso |
| Antwort verloren, Server hat gebucht | Wiederholung liefert die Runde | Wiederholung liefert den Platz | Wiederholung ist wirkungslos | Wiederholung liefert denselben Ausgang | Wiederholung zahlt nicht noch einmal |
| Server lehnt ab | Text je Grund (1.9) | ebenso | ebenso | ebenso; eine abgelehnte Aktion verlässt die Reihe, der Rest läuft weiter | ebenso |
| Wartung (503) | wie kein Netz | ebenso | ebenso | ebenso; die Uhr läuft weiter, es gibt keine Verlängerung | ebenso |

**Standort**

| Lage | Einrichten | Beitreten | Warteraum | Unterwegs | Ergebnis |
|---|---|---|---|---|---|
| verweigert | Startpunkt auf der Karte wählen | nicht nötig | nicht nötig | Weg über Karte und Karten-App, „Wir kommen nicht hin“ ist da | normal |
| mittendrin entzogen | Vorschlag bleibt | nicht nötig | nicht nötig | Pfeil weg, Hinweis, Ausweg bleibt | normal |
| ungenau | ab 100 m Ungenauigkeit Startpunkt wählen | nicht nötig | nicht nötig | höchstens 40 m werden angerechnet, sonst Ausweg; sammeln erst ab 30 m genau | normal |
| springt | Route steht, sobald sie vorgeschlagen ist | nicht nötig | nicht nötig | einmal angekommen bleibt angekommen; es zählt die Aufnahme auf dem Server | normal |
| gefälscht | erlaubt, Route dort | erlaubt | erlaubt | Ankunft gelingt; Folge siehe 1.6 | höchstens 20 Coins |
| weit weg | Route startet am nächsten dichten Fleck bis 5 km, mit Entfernung und Gehzeit; darüber Absage | erlaubt, Vorschau nennt Stadt und Startpunkt | normal | Entfernung steht da, Ausweg geht, Bonus siehe 1.5 | normal |

**Daten**

| Lage | Einrichten | Beitreten | Warteraum | Unterwegs | Ergebnis |
|---|---|---|---|---|---|
| keine oder zu wenige Stationen | „Hier gibt es zu wenige Stationen“, Vorschlag: anderer Startpunkt | kann nicht sein, der Server prüft beim Anlegen | ebenso | ebenso | keine erledigt: „0 von 6 Stationen“, keine Coins |
| genau eine Person | erlaubt | entfällt | „Du kannst allein starten“, bei zwei Teams gesperrt | keine Rückfrage vor der Teamantwort | Grund `alone` |
| sehr viele | höchstens 12 Stationen | ab der 9. Person „voll“ | Liste scrollt | normal | normal |
| Fakt archiviert | der Server nennt die Rätsel, die App baut ohne sie neu, höchstens dreimal | normal | Runde bleibt | Station bleibt spielbar, die Rätselfassung ist unveränderlich; Sammeln sagt „Diesen Fakt gibt es nicht mehr“ | „Mehr lesen“ fehlt bei dieser Station |
| Rätsel geändert | es gilt die Fassung beim Anlegen | normal | normal | alle spielen dieselbe Fassung | normal |
| Fakt für jemanden neu, für andere nicht | ohne Einfluss auf die Route | ohne Einfluss | ohne Einfluss | wer ihn hat, sieht „schon im Reisebuch“, die anderen sammeln selbst; Überschrift erst nach der Station | je Person eigene Zahl |
| Rätsel schon allein gelöst | bleibt erlaubt, sonst fänden Freunde kaum gemeinsame Stationen | ebenso | ebenso | Antwort zählt für das Team, ohne Einzellohn | ohne Einfluss |
| Übersetzung fehlt | Station wird nicht gewählt | kann danach nicht fehlen, veröffentlichte Texte sind unveränderlich | ebenso | ebenso | ebenso |
| zwei Sprachen im Team | Sprache der App | je Person | je Person | jede sieht die Frage in ihrer Sprache; geprüft wird in der Sprache der antwortenden Person. Auswahl zeigt den eigenen Text zur selben Kennung, Getipptes steht, wie es getippt wurde | je Person |
| sehr langer Text | normal | Name höchstens 20 | gekürzt | Ort und Frage brechen um, nichts wird abgeschnitten | gekürzt |
| Bild fehlt | Stationen zeigen in Stufe 1 keine Bilder | ebenso | ebenso | ebenso | ebenso |

**Zeit**

| Lage | Einrichten | Beitreten | Warteraum | Unterwegs | Ergebnis |
|---|---|---|---|---|---|
| zweimal zugleich | eine Runde, die zweite Kennung bekommt „Du bist schon in einer Runde“ | ein Platz | zwei Starts ergeben einen | 1.4 | Coins einmal |
| falsche Reihenfolge | entfällt, eine Aktion | beitreten nach dem Start geht als später Beitritt | Start nach Absage: „vorbei“ | alter Stand wird verworfen; Antwort ohne Ankunft: „nicht die aktuelle Station“ | normal |
| abgelaufen | ein Vorschlag altert nicht, geprüft wird beim Anlegen | „nicht gefunden“ | nach 3 h „abgelaufen“ | Zeitende | nach 30 Tagen weg, Coins und Medaille bleiben |
| Mitternacht | ohne Wirkung | ohne Wirkung | ohne Wirkung | ohne Wirkung | der Tag des Endes in der Stadt zählt |
| Zeitzone oder Sommerzeit wechselt | ohne Wirkung | ohne Wirkung | ohne Wirkung | Restzeit ist eine Dauer, keine Uhrzeit | Zeitzone der Stadt, nicht des Handys |
| viel später | normal | Code ist tot | verfallen | Runde ist längst beendet | Karte statt Vollbild |

**Missbrauch**

| Lage | Einrichten | Beitreten | Warteraum | Unterwegs | Ergebnis |
|---|---|---|---|---|---|
| wiederholt für Coins | 20 Runden am Tag, eine aktive | ohne Wirkung | ohne Wirkung | Lösung bleibt geheim | einmal am Tag |
| veränderte App | Stationen, Zahl, Stadt und Sprache prüft der Server | ebenso Name und Alterswert | Rolle prüft der Server | fremdes Team ist nicht adressierbar, das Team kommt aus der Mitgliedschaft | Betrag kommt vom Server |
| fremde Kennung | entfällt, es gibt keine | entfällt | „nicht gefunden“ | „nicht gefunden“ | „nicht gefunden“ |
| Spam | Grenzen aus 1.1 | 10 falsche Codes, danach Wartezeit mit Angabe; ein Treffer setzt nicht zurück | höchstens 24 verschiedene Personen je Runde | je Station höchstens 2 Versuche | ohne Wirkung |
| Beleidigung | eigener Name wird geprüft | „Diesen Namen können wir nicht nehmen“ | Gastgeber entfernt; alle melden mit Grund, auch Gäste | ebenso | Melden bleibt bis zum Löschen möglich |
| abgreifen | Fragen sind heute schon öffentlich | Vorschau zeigt nie Namen; Codes sterben mit dem Ende | entfällt | kein Feld mit Lösung | eigene Ergebnisse |

**Ablauf**

| Lage | Einrichten | Beitreten | Warteraum | Unterwegs | Ergebnis |
|---|---|---|---|---|---|
| erstes Mal | Knopf im Spielen-Tab | Link vor dem ersten Start: Der Code übersteht den Willkommensbildschirm (R12) | Erklärung in einem Satz | Standort wird erst hier gefragt | normal |
| fortsetzen | aktive Runde geht vor | aktive Runde geht vor, siehe 1.8a | normal | normal | normal |
| abbrechen | nichts angelegt | nichts angelegt; die Gastsitzung bleibt | gehen oder absagen | gehen mit Rückfrage, zurück mit dem Code jederzeit bis zum Ende | schließen |
| anmelden mittendrin | siehe Gast | siehe Gast | siehe 1.8b | siehe 1.8b | siehe 1.8b |
| abmelden mittendrin | Formular weg | Formular weg | Rückfrage, dann Gehen, dann Abmelden | ebenso; ohne Netz bleibt der Platz stehen und die Reihe wird gelöscht | Karte weg, nach Anmeldung wieder da |
| Schalter aus, Daten da | kein Knopf | kein Weg | Runde verfällt auf dem Server | Runde endet auf dem Server | nichts sichtbar; Abmelden löscht den Gerätespeicher trotzdem |

#### 1.8a Eine Person, zwei Runden, daneben Jagd oder Rundgang

- Je Konto oder Gast gibt es **eine aktive Runde** (offen oder laufend). `open` und `join` in eine zweite liefern
  `AlreadyInRound`. Die App bietet zwei Knöpfe: „Zurück zu deiner Runde“ und „Dort gehen und hier mitmachen“.
- `current()` nennt die Runde: zuerst eine laufende, dann eine offene, dann das jüngste Ergebnis, das noch niemand
  geschlossen hat. Auf dem Gerät liegt **keine** Kennung der Runde. Damit klappt es auch auf dem zweiten Handy.
- Eine Schnitzeljagd oder ein Rundgang **bleibt gespeichert und ruht**, solange die Runde läuft. Es wird nichts
  abgebrochen. Karte und Spielen-Tab zeigen nur die Runde. Beim Beitritt steht der Satz da: „Deine Schnitzeljagd wartet
  so lange.“ Nach dem Ergebnis ist sie wieder da. Neu starten lassen sich Jagd und Rundgang währenddessen nicht, der
  Knopf führt zur Runde.
- Ein Rätsel, das jemand gleichzeitig allein löst, und dieselbe Station in der Runde wissen nichts voneinander.
- Das Sammeln auf der Karte läuft weiter wie immer.

#### 1.8b Gast wird Konto

| Weg | Was passiert |
|---|---|
| Gast legt ein Konto an | Das Gastkonto wird **umgewandelt**, die Kennung bleibt, der Platz auch. Ist die Runde noch nicht beendet, zählt sie danach wie mit Konto. Das Profil entsteht dabei (E-404) |
| Gast meldet sich bei einem vorhandenen Konto an | Das ist eine andere Kennung, der Platz ginge verloren (E-444). Läuft eine Runde, sagt die App es vorher: „Du verlässt dafür die Runde und kannst mit dem Code wieder rein.“ Sie ruft `LeaveRound`, meldet an und füllt den Code aus. Nach der halben Zeit steht da, dass ein Wiedereinstieg nicht mehr geht |
| nach dem Ergebnis | Anmelden ohne Rückfrage. Für diese Runde gibt es nachträglich nichts |

### 1.9 Fehler, wie die App sie kennt

`RallyFailure` ist versiegelt. Der Adapter übersetzt, kein Widget sieht einen Code.

| Fehler | Server | Was die App sagt und anbietet |
|---|---|---|
| `RoundNotFound` | `P0002 round not found` | „Zu diesem Code gibt es keine Runde.“ Auch für blockiert, beendet, abgesagt |
| `RoundFull` | `54000 round full` | „Diese Runde ist voll (8 Personen).“ |
| `RoundHalfOver` | `55000 round half over` | „Die Runde ist schon über der Hälfte.“ |
| `AlreadyInRound` | `55000 already in a round`, `detail` nennt sie | zwei Knöpfe (1.8a) |
| `RemovedFromRound` | `42501 removed from round` | „Du bist nicht mehr dabei.“ Kein Knopf zum Wiederkommen |
| `AccountRequired` | `42501 registered account required` | Weg zur Anmeldung |
| `LeadRequired` | `42501 lead required` | Stand neu zeichnen, der Knopf verschwindet |
| `NameNotAllowed` | `22023 name not allowed` | am Feld |
| `TeamEmpty` | `55000 team empty`, `detail` nennt, wie viele fehlen | „Es fehlt noch eine Person“, dazu „Als ein Team spielen“ |
| `StationsNotEligible` | `22023 station not eligible`, `detail` nennt die Fassungen | App baut ohne sie neu |
| `NotTheCurrentStation` | `55000 not the current station` | Stand neu zeichnen, ohne Meldung |
| `AnswerDoesNotFit` | `22023 answer does not fit` | „Bitte nur eine Zahl eingeben“, kostet keinen Versuch |
| `RoundOver` | `55000 round is over` | Ergebnis |
| `NotStarted`, `AlreadyRunning` | `55000 …` | Stand neu zeichnen |
| `TooManyAttempts` | `54000 too many attempts`, `detail` mit Zeitpunkt | „Versuch es um 14:35 noch mal.“ |
| `OperationConflict` | `22023 operation_id payload conflict` | Programmfehler, wird gemeldet |
| `RallyUpdateRequired` | `0A000 client too old` oder unbekannte Form | „Bitte aktualisiere FACT“ |
| `RallyOffline`, `RallyUnavailable` | kein Netz, 5xx | Hinweis, Reihe wartet |

### 1.10 Was an einer anderen Entscheidung hängt

| Frage | Naht | Bei anderer Antwort |
|---|---|---|
| J140 Gäste | `RoundAccess` mit zwei Werten: `openNeedsAccount`, `joinNeedsAccount` | 1 (alle mit Konto): beide wahr, R9 entfällt. 3 (niemand): beide falsch, R9 bleibt nötig |
| J141 ab 16 | ein Baustein `RoundAgeNotice` auf der Beitrittsseite | Text und Haken |
| J142 Coins | `RoundReward` im Stand | nur Server und Texte |
| J143 Positionen | kein Feld, kein Weg | Stufe 2 bekäme ein Feld je Team, Stufe 1 bleibt |
| J144 QR und Link | `RoundInvite` (Code, Link oder keiner) und die Stelle `RoundCodePicture` | R4 läuft mit Code und Text. Das Paket `qr` füllt nur `RoundCodePicture`, der Link nur `RoundInvite.link` |
| J145 alter Modus | keine | eigenes Vorhaben |
| J147 Frist | `erase_after` | ein Wert auf dem Server |
| J165 Lösung zeigen | `explanation` und `solution` dürfen leer sein | nur Server und ein Textblock |

### 1.11 Ein Vertragstest für Attrappe und Datenbank

Es gibt schon einen Serververtrag mit Wegwerf-Konten und direktem SQL (`test/server_contract/`). Die Runde kommt dazu.

```dart
/// test/features/rally/support/rally_contract.dart
void rallyContract(RallyWorld Function() world);

abstract interface class RallyWorld {
  Future<RallyRounds> phone(Person person);        // zweimal dieselbe Person = zweites Gerät
  Future<List<TestStation>> stations(int count);   // Fassung, Lösung, Hinweis, falsche Antwort
  Future<void> elapse(RoundId round, Duration by); // Zeit vergeht
  Future<void> block(Person by, Person whom);
  Future<void> archiveFactOf(TestStation station);
  Future<void> closeAccount(Person person);
  Future<void> upgrade(Person guest);              // Gast wird Konto
}
```

- **Attrappe:** `test/features/rally/in_memory_rally_test.dart`, läuft in jedem `flutter test`. `elapse` stellt ihre Uhr.
- **Datenbank:** ein Abschnitt in `server_contract.dart`. `elapse` schiebt alle Zeitstempel der Runde zurück, als
  `postgres` über `stack.sql`. In der Datenbank gibt es dafür **keine** Funktion, sonst gäbe es sie auch live.
- Gleichzeitigkeit prüft der Vertrag über das, was unabhängig von der Reihenfolge gilt: `Future.wait` mit zwei Antworten,
  danach ist genau eine `applied`, eine `superseded`, und die Punkte zählen einmal. Die Attrappe legt dafür vor jeder
  Aktion eine Pause ein, damit beide Aufrufe wirklich nebeneinander laufen.
- Fehlt der Datenbank ein Baustein (etwa Gäste vor R9), wird der Test dort mit Grund übersprungen, nie gelöscht.

**Die Attrappe braucht eigene Lösungen.** Die App kennt keine, also kann `InMemoryRallyServer` echte Rätsel nicht
auswerten. Er bekommt einen Katalog `Map<Rätselfassung, TestStation>`. Mit `RALLY=fake` baut `lib/app/rally/` ihn aus den
geladenen Fakten: Bei einer Auswahl ist die erste Antwort richtig, sonst das Wort „richtig“ oder die Zahl 7. Ein Streifen
„Probebetrieb“ sagt das. Dazu gibt es einen Knopf „Mitspielerin hinzufügen“, die beitritt und nach Drehbuch antwortet,
denn ohne sie lassen sich zwei Teams auf einem Handy nicht zeigen.

### 1.12 Tests

Naht **V** ist der Vertrag aus 1.11 und läuft gegen beide Server. **D** sind reine Funktionen in `domain`, **P** Provider
mit zwei Containern an einer Attrappe, **S** Seiten, **DB** pgTAP, **A** die ganze App mit `RALLY=fake`.

| Nr. | Gegeben | Wenn | Dann | Naht | Paket |
|---|---|---|---|---|---|
| T1 | Serverzeit und Ende | Geräteuhr springt um 2 h | Restzeit bleibt gleich | D | R1 |
| T2 | Restzeit 0 | weitere 30 s | 0, nie negativ, `inOvertime` | D | R1 |
| T3 | jeder Zustand aus 1.2 mal Teamstand | `RoundView` | genau ein Bildschirm, `switch` ohne `default` | D | R1 |
| T4 | Abstand 60 m, 100 m, 100,1 m bei 0, 40 und 90 m Ungenauigkeit | Ankunft prüfen | nach 1.1 | D | R1 |
| T5 | Code „k7m q2“, „K7MQ0“, vier Zeichen | einlesen | „K7MQ2“, „Codes haben keine 0“, zu kurz | D | R1 |
| T6 | Namen aus 1.7, auch „Thomas Pastor“, „f u c k“, „Lea 👍“, 21 Zeichen, Umkehrzeichen | prüfen | wie 1.7, gemeinsame Datei `name_cases.json` | D und DB | R1, R8 |
| T7 | S1 bis S19, S16 nur in der Attrappe und als pgTAP | auswerten | Punkte und Plätze aus der Datei | V, DB | R2, R8 |
| T8 | A legt an, B tritt bei | beide lesen | gleiche Version, beide Namen, keine Lösung im Stand | V | R2 |
| T9 | offene Runde mit einer Person, zwei Teams | starten | `TeamEmpty`, Runde bleibt offen | V | R2 |
| T10 | 3 Personen, zwei Teams | `SetTeamCount(1)`, starten | ein Team mit dreien | V | R2 |
| T11 | 8 Personen | neunte tritt bei | `RoundFull`; geht eine, passt sie hinein | V | R2 |
| T12 | A und B im Team, Frage offen | beide antworten zugleich richtig | einmal `applied`, einmal `superseded`, 100 Punkte | V | R2 |
| T13 | wie T12, A falsch, B richtig, beide Versuch 1 | zugleich | eine zählt; war es die falsche, ist Versuch 2 noch frei | V | R2 |
| T14 | erste Antwort falsch, Auswahl | noch einmal | Station ist erledigt, `superseded` | V | R2 |
| T15 | erste Antwort falsch, Text | Ankunft an der nächsten Station | alte Station ist falsch erledigt, neue offen | V | R2 |
| T16 | Zahl erwartet | „viele“ | `AnswerDoesNotFit`, Versuch bleibt | V | R2 |
| T17 | dieselbe Kennung, derselbe Inhalt | zweimal | gleicher Ausgang, Version nicht erhöht | V | R2 |
| T18 | dieselbe Kennung, anderer Inhalt | zweites Mal | `OperationConflict` | V | R2 |
| T19 | Kennung wiederholt, inzwischen ist B dazugekommen | | gleicher Ausgang, Stand enthält B | V | R2 |
| T20 | Team hat keinen Hinweis genommen | A nimmt ihn, B löst | 75 Punkte, B sieht den Hinweis | V | R2 |
| T21 | Hinweis zweimal genommen | | ein Abzug | V | R2 |
| T22 | Rätsel ohne Hinweis | Stand lesen | `hasHint` ist falsch, `TakeHint` ist `P0002` | V | R2 |
| T23 | falsche Antwort, Runde beendet | Stand lesen | kein Feld verrät die Lösung, auch nicht beim anderen Team | V | R2 |
| T24 | richtige Antwort | Stand lesen | Erklärung in der Sprache der Person | V | R2 |
| T25 | A spielt deutsch, B englisch | B antwortet „1.5“, A „1,5“ | beides wird in der eigenen Sprache geprüft | V | R2 |
| T26 | Zeit läuft ab | Antwort bei 59 s und bei 61 s danach | zählt, `tooLate` | V | R2 |
| T27 | Zeitende vorbei, niemand hat gelesen | erster Lesezugriff | beendet, Ende trägt die fällige Zeit, nicht die Lesezeit | V | R2 |
| T28 | beide Teams fertig vor der Zeit | letzte Antwort | sofort beendet, beide Handys sehen das Ergebnis | V | R2 |
| T29 | ein Team geht komplett | anderes Team wird fertig | Runde endet, wartet nicht | V | R2 |
| T30 | alle gehen | letzter geht | offen wird abgesagt, laufend beendet; die letzte Person bekommt das Ergebnis | V | R2 |
| T31 | Gastgeber geht, B (Gast) seit 1 min, C (Konto) seit 30 s | | C ist Gastgeber | V | R2 |
| T32 | nur Gäste übrig | B startet | geht | V | R2 |
| T33 | Gastgeber still | nach 2:59 und nach 3:00 startet B | `LeadRequired`, läuft | V | R2 |
| T34 | Gastgeber entfernt B | B handelt, B tritt neu bei | beides `RemovedFromRound` | V | R2 |
| T35 | neuer Code | alter Code | `RoundNotFound`; wer dabei ist, bleibt | V | R2 |
| T36 | genau halbe Zeit, danach | neue Person tritt bei | dabei im kleineren Team, `RoundHalfOver` | V | R2 |
| T37 | B ist nach 70 % gegangen | tritt wieder bei | gleicher Platz, gleiches Team | V | R2 |
| T38 | B ist in Runde 1 | legt an oder tritt Runde 2 bei | `AlreadyInRound` mit Runde 1 | V | R2 |
| T39 | selbe Person, zwei Geräte | Gerät 2 fragt `current()` | dieselbe Runde, ein Platz | V | R2 |
| T40 | Gastgeber hat B blockiert, und umgekehrt | B sieht nach, tritt bei | `RoundNotFound`, zählt als falscher Code | V | R2 |
| T41 | B und C blockieren einander, Gastgeber ist A | beide treten bei | geht, Stand ohne Hinweis darauf | V | R2 |
| T42 | laufende Runde | Fakt der nächsten Station wird archiviert | Ankunft und Antwort gehen weiter | V | R2 |
| T43 | Station archiviert vor dem Anlegen | anlegen | `StationsNotEligible` mit genau dieser Fassung | V | R2 |
| T44 | Person löscht ihr Konto mitten in der Runde | andere lesen | Name leer, Antworten bleiben, Gastgeber ist gewechselt | V | R2, R8 |
| T45 | Runde offen seit 3 h | lesen | abgesagt, Code tot, neue Runde möglich | V | R2 |
| T46 | 10 falsche Codes | der 11., auch ein richtiger | `TooManyAttempts` mit Zeitpunkt | V | R2 |
| T47 | jede Bedingung aus 1.6 einzeln verletzt | Runde endet | Grund wie in der Tabelle, 0 Coins | V | R2, R11 |
| T48 | alle Bedingungen erfüllt | zweimal abrufen, zwei Geräte zugleich | 20 Coins einmal | V | R11 |
| T49 | zweite Runde am selben Tag, eine um 0:10 Uhr des nächsten | abrufen | `already_today`, zahlt | V | R11 |
| T50 | Gast wird vor dem Ende Konto, danach Konto | Runde endet | zahlt, zahlt nicht (`guest`) | V | R9, R11 |
| T51 | Name „Lea“ gibt es | zweite Lea | „Lea 2“ | V | R2 |
| T52 | fremde Person | jede Aktion mit der Kennung der Runde | immer `RoundNotFound` | V | R2 |
| T53 | `MoveMember` nach erster Antwort der Person, oder Team würde leer | | abgelehnt | V | R2 |
| T54 | dichte und dünne Stadt, 30, 60, 90 min | Route bauen | 3, 6, 8 Ziele, geschätzte Zeit nie über der Dauer, auch für das zweite Team | reine Funktion in `lib/app/rally/` | R3 |
| T55 | derselbe Startpunkt | „Andere Route“ | andere Stationen, solange es welche gibt | ebenso | R3 |
| T56 | unter 3 Stationen am Standort, Fleck in 2 km, Fleck in 6 km | | Start verlegt mit Gehzeit in der Dauer, Absage | ebenso | R3 |
| T57 | Rätsel nur auf Deutsch, Schätzfrage, ein passendes | Route bauen | nur das passende | ebenso | R3 |
| T58 | kein Standort, verweigert, ungenau | Seite öffnen | Startpunkt wählbar, nie der Marienplatz | S | R3 |
| T59 | `StationsNotEligible` einmal, viermal | „Los“ | baut neu, danach freundliche Absage | S | R3 |
| T60 | Gast | „Los“ | Anmeldung, danach ist die Auswahl noch da | S | R3 |
| T61 | B tritt bei | A sieht den Warteraum | B erscheint ohne Zutun | P | R4 |
| T62 | kein QR-Paket, kein Link | Warteraum | Code, „Teilen“, „Kopieren“; kein Text verspricht einen QR-Code oder Link | S | R4 |
| T63 | mit `RoundCodePicture` und Link | Warteraum | Bild da, Link im geteilten Text | S | R4, J144 |
| T64 | Kopieren schlägt fehl | | „Lies den Code einfach vor“ | S | R4 |
| T65 | Runde läuft schon | Beitreten | Satz zum späten Einstieg vor dem Namen | S | R4 |
| T66 | schon in einer Runde | Code eingeben | zwei Knöpfe, Wechsel verlässt die alte | P | R4 |
| T67 | Station vor uns, gute, falsche, keine Ortung | Weg | „Wir kommen nicht hin“ steht immer da | S | R5 |
| T68 | ohne Netz | zwei Stationen spielen, Netz kommt | drei Aktionen in Reihenfolge, Stand stimmt | P | R5 |
| T69 | wie T68 | App wird vorher beendet | Reihe überlebt, gleiche Kennungen | P | R5 |
| T70 | wartende Reihe | andere Person meldet sich an | Reihe wird nicht unter dem neuen Konto gesendet | P | R5 |
| T71 | Mitte der Reihe wird abgelehnt | | Rest läuft weiter, ein Hinweis | P | R5 |
| T72 | älterer Stand kommt nach dem neueren | | wird verworfen | P | R5 |
| T73 | zwei im Team, eine im Team | Antwort senden | Rückfrage, keine Rückfrage | S | R5 |
| T74 | B war schneller | A sendet | Ergebnis mit „B war schneller“, kein Fehler | S | R5 |
| T75 | Station in 70 m Abstand offen | Ergebnis | Knopf „Sammeln“ sagt „geh näher heran“ | S | R5 |
| T76 | Fakt schon gesammelt, neu, archiviert, Gast | Ergebnis | vier Fassungen nach 1.8 | S | R5 |
| T77 | Überschrift des Fakts | vor und nach der Station | erst der Ort, dann die Überschrift | S | R5 |
| T78 | jeder Grund aus 1.6 | Ergebnis | eigener Satz auf Deutsch und Englisch, kein Schlüssel sichtbar | S | R6 |
| T79 | App neu gestartet | Runde läuft, offen, Ende vor 11 h, vor 13 h | öffnet, öffnet, öffnet, Karte | P | R6 |
| T80 | Ergebnis geschlossen | Neustart, zweites Gerät | bleibt weg | V | R2, R6 |
| T81 | laufende Jagd | Runde beitreten und beenden | Jagd ruht, danach unverändert da | A | R7 |
| T82 | Runde läuft | Jagd starten | führt zur Runde | A | R7 |
| T83 | `RALLY=off` | Spielen-Tab, `/rally/new` | kein Knopf, Umleitung, keine Verbindung | A | R7 |
| T84 | 320 dp, Schrift 3.0, dunkel, Englisch | jede Seite der Stufe 1 | kein Überlauf, Kontrast, nichts Deutsches | S | R3 bis R7 |
| T85 | Vorlesen an | Stand ändert sich | Ansagen nach 1.8 | S | R5 |
| T86 | Abmelden in der Runde | bestätigen | erst Gehen, dann Abmelden, Gerätespeicher leer | A | R7 |
| T87 | keine Rolle, Gast, Konto, Fremder | jede Tabelle direkt lesen | nichts | DB | R8 |
| T88 | zwei Verbindungen antworten zugleich | | wie T12, ohne Verklemmung | DB | R8 |
| T89 | Runde 30 Tage beendet | Putzlauf | Namen, Antworten, Meldungen ohne Namen; Ergebniszeile bleibt | DB | R8 |
| T90 | jede bestehende schreibende Funktion | Gast ruft auf | `42501` | DB | R9 |
| T91 | anonymes Konto wird umgewandelt | | Profil da, Platz in der Runde bleibt | DB | R9 |
| T92 | Gastsitzung | App | gilt als nicht angemeldet: kein Coins-Stand, kein Sammeln, Anmelden sichtbar | P | R9 |
| T93 | Gast mit laufender Runde meldet sich an | | Rückfrage, Gehen, Anmelden, Code ausgefüllt | A | R9 |
| T94 | Verbindung getrennt, Signal verpasst | nach 15 s | Stand stimmt, `watch` zeigt den Zustand der Verbindung | V | R10 |
| T95 | Signal da, sonst nichts | 60 s | ein Lesezugriff als Lebenszeichen, im Hintergrund keiner | P | R10 |
| T96 | unbekannte Form im Stand | lesen | `RallyUpdateRequired` | Mapper | R10 |
| T97 | `/join/K7MQ2`, kleine Buchstaben, Müll | öffnen | Beitrittsseite mit Code, nie automatischer Beitritt | reine Funktion, A | R12 |
| T98 | erster Start der App über den Link | Willkommen durchlaufen | Code ist noch da | A | R12 |

**Nur am Gerät zu prüfen**

- Restzeit nach 10 Minuten Bildschirm aus. Die Stoppuhr steht auf Android im Tiefschlaf still, darum liest die App beim
  Öffnen neu. (Aus Kenntnis der Plattform, hier nicht gemessen.)
- Zwei echte Handys: eines im Flugmodus über zwei Stationen.
- 60 und 40 m in enger Bebauung. Akku über 60 Minuten.
- Teilen-Blatt, Zwischenablage, QR-Code mit der Kamera von iOS und Android.
- Vorlesen des Codes mit TalkBack und VoiceOver.

### 1.13 Was die Texte versprechen

Wir übernehmen die Texte des Prototyps. Diese stimmen in unserer Fassung nicht und brauchen eine neue Form, jeweils auf
Deutsch und Englisch:

| Schlüssel im Prototyp | Warum | Neu |
|---|---|---|
| `rally.quick.body`: „Die Route beginnt genau hier“ | Start kann bis 5 km weiter liegen | „Die Route beginnt in eurer Nähe.“ |
| `rally.quick.start.fallback`: Marienplatz | E-400 | „Kein Standort gefunden. Wählt den Startpunkt auf der Karte.“ |
| `rally.quick.lobby.scan`, `copyFailed` | nennen den QR-Code | erst, wenn es ihn gibt |
| `rally.quick.lobby.needOne`, `ready`, `rally.play.err.started` | „niemand mehr dazukommen“ | „Bis zur Hälfte der Zeit kann noch jemand dazukommen.“ |
| `rally.quick.lobby.waitHostBody`: „Sobald es losgeht, zeigt dir dein Handy …“ | nur bei offener App | „Lass die App offen, dann siehst du, wenn es losgeht.“ |
| `rally.quick.lobby.tip`: „erst, wenn ihr an der Station seid“ | es gibt den Ausweg | „Lass den Standort an, dann öffnen sich die Fragen von selbst.“ |
| `rally.quick.lobby.cancelBody`: „Wenn du gehst, endet die Rallye“ | Gehen und Absagen sind getrennt | zwei Texte |
| `rally.play.removed.rejoin` | Entfernt heißt entfernt | entfällt |
| `rally.play.r.right`, `showSolution` | E-440 | „Mehr dazu steht im Fakt.“ |
| `rally.play.end.signup…`: „Sichere dir deine Coins und Fakten“ | nachträglich gibt es nichts | „Mit einem Konto sammelst du beim nächsten Mal Fakten und Coins.“ |

### 1.14 Selbst gegrillt, zweite und dritte Runde

- **Produkt: „Wir sind müde und wollen aufhören.“** Gastgeber: „Runde beenden“. Sonst einzeln gehen, das Letzte beendet.
- **Produkt: „30 Minuten, und wir schaffen drei Stationen?“** Ja. Fünf Stationen der Schnitzeljagd dauern bei ihrem
  üblichen Abstand rund 57 Minuten (E-439). Im Prototyp waren es ebenfalls drei.
- **Schummler: „Ich warte im Warteraum, lese die Fragen und google.“** Fragen kommen erst mit dem Start. Öffentlich sind
  sie über die Karte ohnehin.
- **Schummler: „Ich melde mich in Team 2 mit dem Gasthandy an und schaue zu.“** Team 2 läuft andersherum, also sieht man
  Antworten vorher. Angezeigt wird im Spiel nur richtig oder falsch, nicht die Antwort. Der Rest bleibt möglich.
- **Eltern: „Kann ein Fremder beitreten?“** Mit erratenem Code: 33,5 Millionen Möglichkeiten, 10 Versuche in 10 Minuten.
  Der Gastgeber sieht jeden Namen, entfernt mit zwei Tipps und kann den Code tauschen.
- **Datenschutz: „Warum speichert ihr IP-Adressen für die Sperre?“** Tun wir nicht. Die Grenze „60 je Adresse“ aus dem
  Plan entfällt, Supabase begrenzt neue Gastkonten je Adresse schon selbst.
- **Datenschutz: „Was liegt auf dem Handy?“** Höchstens die Reihe wartender Aktionen, gebunden an das Konto, gelöscht beim
  Senden, beim Abmelden und beim Ende.
- **Dairen: „Ein Lesezugriff, der schreibt?“** Ja: `last_seen_at` höchstens einmal je Minute und das Nachholen fälliger
  Übergänge. Beides sperrt nur diese eine Runde.
- **Dairen: „Verklemmungen?“** Jede Funktion sperrt zuerst die Zeile der Runde, dann Mitglied, dann Konto.
- **Prüfer im Store: „Nutzer sehen fremde Namen. Melden? Blockieren?“** Melden geht für alle, auch ohne Konto. Blockieren
  zwischen Konten wirkt beim Beitritt.

Die dritte Runde brachte keine neue Lücke in Stufe 1.
