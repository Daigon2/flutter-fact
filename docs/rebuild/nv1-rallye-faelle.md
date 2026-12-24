# Rallye: jeder Fall, jede Regel, jeder Test

Stand 23.12.2026. Gehört zu `nv1-rallye.md` (der Plan). Hier steht, was in **jeder** Lage passiert und welcher Test es
belegt. Widersprechen sich beide, gilt dieses Dokument. Gebaut sind R1 bis R7 und R13, die Verträge laufen gegen die Attrappe. Was
R3 und R4 anders machen, steht im Plan 6.6, zu R13 in 2.6a und im Plan 6.9.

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
| zweiter Versuch | erledigt, falsch | `SkipStation` („Weiter ohne zweiten Versuch“), oder `ReportArrival` oder `SkipStation` an der Station direkt danach |
| offen | erledigt, ausgelassen | `ReportArrival` oder `SkipStation` an der Station direkt danach (E-461) |

**Dran** ist die erste nicht erledigte Station in der Reihenfolge des Teams. Ist die letzte erledigt, ist das Team
fertig. Eine eigene Meldung „Wir sind am Ziel“ gibt es nicht: Sie wäre eine weitere Sackgasse bei falschem GPS und
zugleich der Weg zu E-391. Als Zeit zählt die letzte Station. „Zurück zum Startpunkt“ steht danach als Vorschlag da.

### 1.3 Wer darf was

„Alle“ heißt: jede Person, die dabei ist, auch als Gast.

| Aktion | offen | läuft | beendet, abgesagt |
|---|---|---|---|
| ansehen (`preview`), beitreten (`join`) | wer den Code hat | wer den Code hat, bis zur Hälfte der Zeit; wer schon dabei war, immer | „nicht gefunden“ |
| `StartRound` | Gastgeber; alle, wenn er 3 min still ist oder es keinen gibt | gibt den Stand zurück | „vorbei“ |
| `SetTeamCount` | wer starten darf. Sonst wäre „Als ein Team spielen“ ohne Gastgeber eine Sackgasse | „läuft schon“ | „vorbei“ |
| `RemoveMember`, `RenewCode` | Gastgeber, nie sich selbst | Gastgeber | „vorbei“ |
| `MoveMember` | gibt es nicht, Teams entstehen beim Start | Gastgeber, solange die Person noch nicht geantwortet hat und ihr Team nicht leer wird | „vorbei“ |
| `CancelRound` | Gastgeber | „läuft schon“ | gibt den Stand zurück |
| `EndRound` | „noch nicht gestartet“ | Gastgeber, mit Rückfrage | gibt den Stand zurück |
| `ReportArrival`, `TakeHint`, `AnswerStation`, `SkipStation` | „noch nicht gestartet“ | alle, nur für das eigene Team | Ausgang `tooLate` mit dem Ergebnis, kein Fehler (T26) |
| `LeaveRound` | alle | alle | nicht nötig, siehe nächste Zeile |
| `DismissResult` | „noch nicht gestartet“ | „läuft schon“ | alle, blendet die Runde für diese Person aus |
| `ClaimReward` | „noch nicht gestartet“ | „läuft schon“ | alle mit Konto. Gibt es nichts, nennt der Stand den Grund |
| `ReportMember` | alle, nicht sich selbst | ebenso | ebenso |

„Gibt den Stand zurück“ heißt überall: Ausgang `superseded`, ohne Fehler. Geprüft wird immer in derselben Reihenfolge:
Quittung, dabei, fällige Übergänge, Zustand, Rolle, Inhalt. Ein Gegangener ist fremd, ein Entfernter bekommt
`RemovedFromRound`.

Wer keiner der Rollen entspricht, bekommt `42501 lead required`. Wer nicht dabei ist, bekommt bei jeder Aktion
`P0002 round not found`, nie einen Hinweis, dass es die Runde gibt.

**Der Gastgeber geht.** Die am längsten beigetretene Person mit Konto übernimmt. Gibt es nur Gäste, bleibt die Runde
ohne Gastgeber: Starten dürfen dann alle, entfernen und beenden niemand, das Ende kommt über die Regeln oben.
**Kommt er wieder**, ist er ein gewöhnlicher Mitspieler.

### 1.4 Antworten: gleichzeitig, verspätet, doppelt

1. Jede Antwort nennt Station **und Versuch** (1 oder 2). Hat das Team Versuch 1 schon verbraucht, gilt eine zweite
   „erste“ Antwort als überholt. Sie verbraucht nichts und erzeugt keinen Fehler, sondern `superseded` mit der Kennung der
   schnelleren Person. Den Namen dazu hat der Stand.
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
  `AlreadyInRound`. Die App bietet zwei Knöpfe: „Zurück zu deiner Runde“ und „Dort gehen und hier mitmachen“. Der zweite ist
  **ein** Schritt auf dem Server (`leaveOther`): Klappt der Beitritt nicht, bleibt man in der alten Runde (E-472).
  Vorher gehen wartende Antworten für das alte Team hinaus (E-473).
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

#### 1.8c Beim Bauen von R5 und R6 entschieden

| Lage | Was passiert | Warum |
|---|---|---|
| Der Server antwortet 10 s lang nicht | Die Aktion gilt als offen und geht mit derselben Kennung noch einmal hinaus, das Team darf weitergehen | dieselbe Frist wie „langsam“ in 1.8, sonst hinge die Station an einer toten Verbindung |
| Hinweis, Gehen, Beenden, Coins, solange noch etwas wartet | Erst geht die Reihe hinaus. Klappt das nicht, gilt der Druck als „kein Netz“ | Wer geht, nähme sonst die Antworten seines Teams mit |
| Die Runde ist beendet, in der Reihe liegt noch etwas | Es wird trotzdem gesendet. Zählt es nicht mehr, steht da „kam zu spät“ | Bis Zeitende plus 60 s nimmt der Server es, das weiß nur er |
| Die Reihe gehört zu einer Runde, die es für diese Person nicht mehr gibt | Sie wird geleert, ein Hinweis sagt es einmal | nichts verschwindet still |
| Eine Ankunft oder ein Auslassen wird abgelehnt | kein Hinweis, der Weg steht wieder da | man sieht es. Nur eine Antwort braucht einen Satz |
| Sprache umgestellt, Reihe wartet | Die Antwort behält die Sprache, in der sie getippt wurde | geprüft wird in der Sprache der Antwort |
| Ohne Netz weitergegangen, das Ergebnis kommt später | ein Streifen über der Seite, nachzulesen im Punktestand | mitten in der nächsten Frage wäre ein ganzes Bild im Weg |
| Die letzte Station ist erledigt, die Runde damit zu Ende | Erst bleibt das Ergebnis der Station stehen, „Weiter“ führt zum Endergebnis | sonst sieht die schnellere Person nie, ob ihre Antwort stimmte |
| Handy springt an derselben Station rein und raus | Angekommen wird einmal je Station von selbst gemeldet | sonst liefe nach einer Ablehnung dieselbe Meldung im Kreis |
| Auf der Karte „Später“ zum Standort gesagt | In der Runde darf man trotzdem noch zustimmen | „Später“ galt der Karte. Ein „Nein“ an das System bleibt ein Nein |
| Kein Zielbonus trotz fertiger Route | Ein Satz unter der eigenen Zeile im Endstand, `rally.speed.…` | Den Grund nennt der Server, die App rechnet nicht (E-476) |
| „Fertig“, solange die Coins noch warten | Erst Coins, dann schließen. Ohne Netz geht die Seite zu, und das Ergebnis kommt beim nächsten Start wieder | ein geschlossenes Ergebnis zeigt niemand mehr, die Coins wären vergessen |
| Allein gespielt und nichts beantwortet | „Danke fürs Mitspielen!“ statt „Geschafft!“ | es wäre geschwindelt |
| Abgesagt oder nie gestartet, App neu geöffnet | Karte, nie die ganze Seite | es gibt nichts anzusehen |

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
| `HintNotAvailable` | `P0002 no hint` | kommt nicht vor, der Knopf fehlt ohne Hinweis |
| `MoveNotPossible` | `55000 move not possible` | „Diese Person kann nicht mehr wechseln.“ |
| `RoundRequestRejected` | übrige `22023` | Programmfehler, die Oberfläche bietet es nicht an |
| `AnswerDoesNotFit` | `22023 answer does not fit` | „Bitte nur eine Zahl eingeben“, kostet keinen Versuch |
| `RoundOver` | `55000 round is over` | Ergebnis |
| `NotStarted`, `AlreadyRunning` | `55000 …` | Stand neu zeichnen |
| `TooManyAttempts` | `54000 too many attempts`, `detail` mit Zeitpunkt | „Versuch es um 14:35 noch mal.“ |
| `OperationConflict` | `22023 operation_id payload conflict` | Programmfehler, wird gemeldet |
| `RallyUpdateRequired` | `0A000 client too old` oder unbekannte Form | „Bitte aktualisiere FACT“ |
| `RallyOffline`, `RallyUnavailable` | kein Netz, 5xx | Hinweis, Reihe wartet |
| `RallySwitchedOff` | `55000 rally disabled` | Hinweis mit Knopf, Reihe wartet, von selbst fragt die App erst beim nächsten Öffnen (E-497) |

### 1.10 Was an einer anderen Entscheidung hängt

| Frage | Naht | Bei anderer Antwort |
|---|---|---|
| J140 Gäste | `RoundAccess` mit zwei Werten: `openNeedsAccount`, `joinNeedsAccount` | 1 (alle mit Konto): beide wahr, R9 entfällt. 3 (niemand): beide falsch, R9 bleibt nötig |
| J141 ab 16 | ein eigener Hinweis auf der Beitrittsseite, unter dem Hinweis für Gäste | Text und Haken |
| J142 Coins | `RoundReward` im Stand | nur Server und Texte |
| J143 Positionen | kein Feld, kein Weg | Stufe 2 bekäme ein Feld je Team, Stufe 1 bleibt |
| J144 QR und Link | `RoundInvite` (Code, Link oder keiner) und die Stelle `RoundCodePicture` | R4 läuft mit Code und Text. Das Paket `qr` füllt nur `RoundCodePicture`, der Link nur `RoundInvite.link` |
| J145 alter Modus | keine | eigenes Vorhaben |
| J147 Frist | `erase_after` | ein Wert auf dem Server |
| J164 Teamnamen | Texte der App, der Server kennt nur eigene Namen | acht Zeilen Text je Sprache |
| J165 Lösung zeigen | `explanation` und `solution` dürfen leer sein | nur Server und ein Textblock |

### 1.11 Ein Vertragstest für Attrappe und Datenbank

Es gibt schon einen Serververtrag mit Wegwerf-Konten und direktem SQL (`test/server_contract/`). Die Runde kommt dazu.

```dart
/// test/features/rally/support/rally_contract.dart
void rallyContract(FutureOr<RallyWorld> Function() world);

abstract interface class RallyWorld {              // rally_world.dart
  CityId get city; RoundPoint get start;
  Duration get blur;                               // so ungenau geht die Uhr; die Attrappe: null
  String? whyNot(RallyAbility ability);            // Grund zum Überspringen, sonst null
  Future<RallyRounds> phone(Person person, {String languageCode}); // zweimal dieselbe Person = zweites Gerät
  Future<List<TestStation>> stations(int count, {StationKind kind, double legMeters, bool hasHint});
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
- Fehlt der Datenbank ein Baustein (etwa Gäste vor R9), nennt `whyNot` den Grund, und der Test wird damit übersprungen,
  nie gelöscht.
- `blur` macht Grenzen in echter Zeit prüfbar: Die Attrappe prüft sie auf die Millisekunde, die Datenbank mit etwa 10 s
  Abstand auf beiden Seiten. Nur S16 braucht eine gestellte Uhr.
- `RallyGame` und `RallyPlayer` (`rally_game.dart`) sind kurze Wege über den Port. Vertrag und Seiten nutzen dieselben.

**Die Attrappe braucht eigene Lösungen.** Die App kennt keine, also kann `InMemoryRallyServer` echte Rätsel nicht
auswerten. Er bekommt einen Katalog aus `RallyPuzzle` (`data/in_memory/rally_puzzle.dart`). Mit `RALLY=fake` baut `lib/app/rally/` ihn aus den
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
| T38a | B ist in Runde 1, auch als Gastgeber | Beitritt zu Runde 2 mit `leaveOther`: klappt, voll, falscher Code, über der Hälfte, entfernt, verbotener Name, Antwort verloren, dieselbe Kennung | klappt: Runde 1 wie nach „gehen“, Leitung wandert; sonst Runde 1 unverändert; Wiederholung ändert nichts | V | R2 |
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
| T58a | guter Standort, Start „hier“ | anlegen; oder Karte öffnen und gleich bestätigen | keine Anfrage enthält den genauen Standort, immer dasselbe Gitterfeld; ein geschobener Punkt bleibt genau (E-471) | rein, P, S | R3 |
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
| T83 | Schalter `rally` aus | Spielen-Tab, `/rally/new` | kein Knopf, Umleitung, keine Verbindung | A | R7 |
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

**Entschieden beim Bauen von R2**, jeweils nach der Regel des Projekts (kein Verlust, keine Sackgasse, kleinster Eingriff):

- Wer als Letzte ging, sieht das Ergebnis wie alle, bekommt aber keine Coins (Grund `left`). Für früher Gegangene ist die
  Runde fort.
- Beim Beitritt gilt: zu viele Versuche, gibt es die Runde (auch blockiert), entfernt, schon dabei, andere Runde, halbe Zeit,
  voll, Name. Der Name kommt zuletzt, damit niemand ihn für eine volle Runde ausdenkt.
- Wer wiederkommt, darf sich anders nennen. Gegangene behalten ihren Namen, eine neue „Lea“ heißt also „Lea 2“. Ein
  Entfernter verliert ihn im Stand der anderen sofort, denn oft war er der Grund.
- Ein später Beitritt geht ins kleinste Team, **das noch spielt**. In ein fertiges zu kommen, hieße zuzusehen.
- Ob es Coins gibt, steht mit dem Ende fest, auch ob jemand Gast war. Nur „heute schon“ wird beim Abruf geprüft.
- Selbst gemeldet zählt nur über **beantwortete** Stationen. Sonst drückte Auslassen den Anteil.
- 8 km/h: Luftlinie vom Start über alle beantworteten Stationen mal 1,3, ohne Rückweg.
- Ein Team ohne eine punktende Station steht bei Gleichstand hinter einem mit.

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
| `rally.play.end.coins…`, `coinsNote`, `signupCoins…` | „Münzen“ heißen in der App Coins, und die Zahl war aus Punkten gerechnet (E-475) | eigene Texte `rally.reward.…`, je Grund ein Satz |
| `rally.play.end.noBonusFast`, `noBonusHonest` | zwei Gründe von vieren, und beide klingen nach Vorwurf (E-476) | eigene Texte `rally.speed.…`, je Grund ein Satz |
| `rally.play.way.noGpsBody`: „Bitte nur, wenn es stimmt“ | klingt nach Verdacht, dabei ist der Ausweg für gesperrte Orte da | eigener Text beim „Wir kommen nicht hin“ |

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

## Stufe 2: geplante Rallye (R13 bis R19)

Alles aus Stufe 1 gilt weiter, wenn hier nichts anderes steht. Neu sind drei Dinge: ein Plan, den man vorher baut, eine
Leitung, die steuert, und die Auflösung am Ende.

### 2.1 Zahlen

Sie stehen in `PlanRules` und ergänzen `RoundRules`.

| Regel | Wert | Genau an der Grenze | Quelle |
|---|---|---|---|
| Teams | 2 bis 8 | | Prototyp |
| Plätze | 60, Leitungen zählen mit | der 61. bekommt „voll“ | Plan 5.2 |
| Leitungen | höchstens 3 | die vierte wird abgelehnt | Plan 4.7 |
| Stationen | 1 bis 30, unter 3 ein Hinweis | | Prototyp |
| Vorschlag für 60/90/120/150/180 min | Erwachsene 6/8/10/12/14, JGA und Schule 5/7/9/11/13, Kinder 4/6/8/9/11 | | nachgerechnet mit `stationCountFor` |
| Tempo und Aufenthalt | Erwachsene 4 km/h und 4 min, JGA und Schule 3,5 und 4, Kinder 3 und 5; ohne Frage 2 min | | Prototyp |
| Zeitlimit | ohne oder 15 bis 360 min in Schritten von 15; reicht es dem langsamsten Team nicht, ein Hinweis | genau gleich reicht | Prototyp, die Rechnung ist neu (E-741) |
| Lange Tour | Hinweis ab 150 min ohne Limit | bei genau 150 kein Hinweis | Prototyp |
| Zu nah | unter 30 m ein Hinweis | genau 30 m ist gut | Prototyp |
| Faire Wege | längster durch kürzester Weg höchstens 1,25 | genau 1,25 ist fair | Prototyp |
| Titel, Teamname, Name der Station | 60, 30, 60 Zeichen | | Prototyp, Plan |
| Eigene Frage | Frage 300, Hinweis 200, Auflösung 500, Text 500, Nachricht 300 | | neu, der Prototyp hatte keine Grenze |
| Auswahl | 2 bis 6 Antworten zu je 80 Zeichen, eine richtig, keine doppelt | | Prototyp; „doppelt“ ist neu |
| Getippte Antwort | 1 bis 10 Schreibweisen zu je 80 Zeichen | | neu, beim Bauen von R13 |
| Zahl und Schätzwert | höchstens 3 Nachkommastellen, Betrag bis 1 Milliarde | | neu, siehe 2.5 |
| Gästeliste | 60 Namen zu je 20 Zeichen, keiner doppelt | | wie Plätze |
| Pläne je Konto | 50 | der 51. sagt es vor dem Bauen | Plan 5.2 |
| Offene geplante Runden je Leitung | 10 | | neu |
| Korrektur | 1 bis 500 Punkte je Eintrag, Grund 1 bis 80 Zeichen, Pflicht, 100 je Runde | | neu |
| Nachricht der Leitung | vier fertige Sätze oder 160 Zeichen, 50 je Runde | | J243 |
| Verlängern | zweimal je 15 min, nur mit Zeitlimit | ein drittes Mal geht nicht | J243 |
| „Da“ | hat die Runde in den letzten 12 h geöffnet | | neu, 2.4 |
| Leitung still in der Auflösung | 30 min, danach darf jede Person weiterdrücken | ab genau 30 min | neu, 2.2 |
| Späteste Ende | 12 h nach dem Start | | Plan 4.7 |
| Team still | „zuletzt aktiv vor …“, hervorgehoben ab 20 min | | neu, vorher 10, siehe 2.6 |
| Verfall ohne Start | 30 Tage nach dem Termin, ohne Termin 90 Tage nach dem Anlegen | | Plan 5.5 |

### 2.2 Zustände

| Von | Nach | Auslöser |
|---|---|---|
| offen | läuft | `StartRound` durch eine Leitung |
| offen | abgesagt | `CancelRound`, Verfall, die letzte Person geht |
| läuft | Auflösung | jedes Team mit Leuten ist fertig, Zeitende plus 60 s, `StartReveal` durch eine Leitung |
| Auflösung | beendet | `EndRound`, 12 h nach dem Start |

**Die Auflösung gibt es immer, auch ohne Schätzfragen.** Der Plan ließ sie dann aus. Damit hätte die Leitung nach dem
letzten Team keine Gelegenheit mehr gehabt, Punkte zu korrigieren: Das Ergebnis wäre sofort endgültig gewesen.

Die Schritte (J316): „Gleich wird aufgelöst“, dann je Schätzfrage in der Reihenfolge des Plans zwei, erst die Tipps, dann der
echte Wert, dann die Plätze von hinten nach vorn, je Platz einer. Hat niemand getippt, kommt gleich der Wert. Eine geschlossene
Station bekommt keinen Schritt. Teams auf demselben Platz kommen zusammen, Teams außer Wertung stehen ab dem ersten
Platzschritt ohne Platz darunter. Zuerst waren n + 2 Schritte geplant, die ganze Siegerehrung auf einmal (E-890).

- `RevealNext(from)` nennt den Schritt, den man gerade sieht. Passt er nicht zum Stand, passiert nichts und der frische
  Stand kommt zurück. So springen zwei Leitungen nie zwei Schritte weiter. Zurück geht es nicht.
- `StartReveal` beendet das Spiel für alle. Die Rückfrage nennt die Teams, die noch unterwegs sind. Antworten, die danach
  eintreffen, sind `tooLate`, auch aus der Reihe eines Handys ohne Netz. Darum steht in der Rückfrage auch: „Team Löwen
  war zuletzt vor 9 Minuten verbunden.“
- **Fällt die Leitung aus**, darf nach 30 Minuten ohne Lebenszeichen einer Leitung jede Person weiterdrücken. Der Plan
  wollte nach 30 Minuten alles von selbst aufdecken. Eine Gruppe, die erst essen geht, hätte damit ihr Finale verloren.
- **Liegt alles offen**, darf jede Person abschließen, auch ohne die 30 Minuten (J318).
- `EndRound` geht in jedem Schritt, die App fragt vorher nach. Warum das Spiel vorbei war, bleibt dabei stehen.
- Der Platz auf dem Handy sperrt niemanden: Wer während der Auflösung geht, behält Coins und Ergebnis (2.7).

**Station ohne Frage:** Mit der Ankunft ist sie erledigt, `visited`, 0 Punkte. Der Text bleibt stehen, bis die Person
„Weiter“ tippt. **Geschlossene Station:** erledigt, `closed`, für alle Teams, auch für die, die schon Punkte hatten.

### 2.3 Wer darf was

Zusätzlich zu 1.3. „Leitung“ heißt jede der bis zu drei.

| Aktion | offen | läuft | Auflösung | beendet |
|---|---|---|---|---|
| Titel, Termin, Limit, Tempo, Teams, Einteilung, Gästeliste, später Beitritt | Leitung | „läuft schon“ | „läuft schon“ | „vorbei“ |
| Person einem Team zuordnen, mischen, ausgleichen | Leitung | nur `MoveMember` wie in 1.3 | nein | nein |
| eigenes Team wählen (`ChooseTeam`) | jede Person, wenn die Einteilung „selbst“ ist; jedes Teamhandy | nur ein Ersatz fürs Teamhandy | nein | nein |
| Team umbenennen | Leitung | Leitung | nein | nein |
| Leitung ernennen, abgeben | Leitung | Leitung | Leitung | nein |
| Station schließen | nein, dann den Plan ändern | Leitung | nein | nein |
| Punkte korrigieren, Team ausschließen und zurücknehmen | nein | Leitung | Leitung, bis der erste Platz aufgedeckt ist (J317) | nein, Ergebnis steht fest |
| `StartReveal`, `RevealNext`, `EndRound` | nein | `StartReveal` | Leitung, siehe 2.2 | gibt den Stand zurück |
| Ankunft, Antwort, Hinweis, auslassen | nein | das eigene Team | kommt an, zählt aber nicht mehr (`tooLate`) | ebenso |
| Runde sofort löschen (`EraseRound`) | absagen reicht | nein | nein | Leitung |

**Weitere Leitung ohne eigenen Link.** Der Plan wollte einen zweiten Einladungslink. Einfacher und sicherer: Die Person
tritt mit dem normalen Code bei, eine Leitung tippt auf ihren Namen und wählt „Zur Leitung machen“. Es gibt damit kein
zweites Geheimnis, das im Gruppenchat landen kann. Eine Leitung braucht ein Konto. Wer die Runde angelegt hat, kann nicht
von anderen abgesetzt werden.

**Leitung mit oder ohne Team.** Seit J245 sehen beide unterwegs dasselbe: den Fortschritt, keine Punkte, keine Antworten.

| | Leitung ohne Team | Leitung mit Team |
|---|---|---|
| Fortschritt aller Teams, zuletzt aktiv | ja | ja |
| Punkte und Antworten anderer Teams | erst in der Auflösung | erst in der Auflösung |
| Lösung eigener Fragen | ja | nur, wer den Plan geschrieben hat, kennt sie ohnehin |
| Lösung von FACT-Rätseln | nie (E-440) | nie |

Der Schalter „Ich spiele mit“ steht nach dem Start fest. Fehlt einem Team unterwegs ein Handy, darf eine Leitung ohne Team trotzdem
einspringen (J305): Sie hat nichts gelesen, was ihr helfen würde. Eine weitere Leitung darf alles, was die erste darf (J308).

### 2.4 Termin, Gästeliste, Teams

**Eine Verabredung ist keine aktive Runde.** In Stufe 1 gibt es je Person eine aktive Runde. Eine offene geplante Runde
zählt nicht dazu, sonst könnte niemand zwischen Einladung und Samstag etwas anderes spielen. Aktiv wird sie für eine
Person, sobald sie läuft und die Person einen Platz in einem Team hat. `appointments()` liefert alle Verabredungen,
`current()` weiterhin nur die aktive Runde.

**Wer beim Start fehlt.** Man kann Tage vorher beitreten. Verteilte der Server beim Start alle Namen, gäbe es Teams, die
nur auf dem Papier Leute haben. Deshalb gilt als **da**, wer die Runde in den letzten 12 Stunden geöffnet hat und in keiner
anderen aktiven Runde ist. Die Leitung sieht „da“ und „noch nicht da“ und kann beides von Hand umstellen. Beim Start
bekommen nur die Anwesenden ein Team. Wer später öffnet (`EnterRound`), kommt in sein vorgesehenes Team, sonst ins
kleinste. Das gilt auch nach der Hälfte, denn der Platz war schon vergeben; Coins gibt es dann nach 1.6 nicht mehr.

**Einteilung.**

| Art | Beim Beitritt | Beim Start |
|---|---|---|
| Los | ohne Team | wer noch keines hat, wird gleichmäßig verteilt |
| selbst wählen | Team wählen, bis zum Start änderbar | wer keines hat, kommt ins kleinste |
| feste Einteilung | Team aus der Gästeliste | wer nicht draufsteht, kommt ins kleinste |

- Was die Leitung von Hand gesetzt hat, bleibt beim Start stehen. Neu gemischt wird nur mit dem Knopf und Rückfrage.
- Kleinstes Team heißt: wenigste Anwesende, bei Gleichstand die kleinere Nummer, ausgeschlossene Teams zuletzt.
- Weniger Teams: Leute aus den weggefallenen Teams sind wieder ohne Team, auch in der Gästeliste.
- Bliebe ein Team leer, kommt `TeamEmpty` mit den Nummern und dem Knopf „Mit 3 Teams starten“. Ein Team mit einer Person
  geht, die Leitung bekommt einen Hinweis.
- Mehr Teams als Stationen ist erlaubt. Dann laufen einige dieselbe Reihenfolge, der Editor sagt es.

**Gästeliste.** Sie ist freiwillig. Wer beitritt, tippt den eigenen Namen, die Liste sieht vor dem Beitritt niemand.
Der Server vergleicht so (wie `rosterMatch`, mit zwei Änderungen):

1. gleich nach Vereinheitlichung (Groß und klein, Akzente, Leerzeichen);
2. ab 4 Zeichen ein Tippfehler, wenn nur **ein** Eintrag passt;
3. nur der Vorname, wenn nur ein Eintrag passt.

- **Neu:** Ein Eintrag gehört höchstens einer Person. Ein genauer Treffer verdrängt einen ungefähren. Beispiel, im
  Prototyp nachgestellt: Auf der Liste steht nur „Jane“, es tritt „Jana“ bei und bekommt ihren Platz. Kommt Jane danach
  selbst, bekommt sie ihn, und Jana steht ohne Eintrag da.
- **Neu:** Die Antwort nennt den Eintrag nie. Wer „Lisa“ tippt, erfährt nicht, dass „Lisa Müller“ auf der Liste steht.
- „Nur Namen von der Liste“: kein Treffer oder schon vergeben ist `NotOnGuestList`. Das zählt wie ein falscher Code,
  sonst ließe sich die Liste durchprobieren. Entfernt die Leitung eine Person, wird ihr Eintrag wieder frei.
- Die Liste gilt für diese Runde und wird nie in die nächste übernommen. Die übrigen Einstellungen merkt sich der Plan.

**Termin.** Gespeichert werden Datum und Uhrzeit so, wie sie auf der Uhr in der Stadt stehen, dazu die Zeitzone der Stadt.
Es wird nie in UTC umgerechnet, also rutscht nichts über Mitternacht und auch nicht bei der Zeitumstellung (E-399).

- Das Datum darf heute oder später sein, für heute zählt auch die Uhrzeit in der Stadt (E-869). Wer die Seite lange offen
  lässt, kommt mit einer vergangenen Uhrzeit nicht weiter. Gestartet werden kann trotzdem jederzeit, auch früher.
- „Dein nächstes Event“ nimmt den nächsten Tag, darin die früheste Uhrzeit, Verabredungen ohne Uhrzeit danach. Der Tag
  ist der Kalendertag der Stadt. Steht das Handy in einer anderen Zone, ergänzt die Karte „Ortszeit München“.
- Wir schicken keine Erinnerung und keine Nachricht, wenn sich der Termin ändert. Der geteilte Text enthält deshalb
  Datum, Uhrzeit und Treffpunkt, und nach einer Änderung bietet die App das Teilen noch einmal an.

**Teamhandy (J141, J241).** Die Vorgabe für alle: Je Team ein Handy, gehalten von einer Person ab 16. Man tritt ohne Namen bei
und wählt danach ein freies Team, je Team genau ein Handy. Gästeliste und Los gibt es auch hier, aber nur als Namen auf der Liste der
Spielleitung (E-827). Sie verteilt erst die Namen, dann wählen die Handys. Einzelheiten und alle Randfälle stehen in `nv1-rallye.md`
6.10. Die Naht ist `RoundNaming` mit `teams` und `people`.

### 2.5 Punkte

Dieselbe Datei wie in 1.5. S20 bis S24 und S26 sind mit `rally-engine.js` nachgerechnet. In S25, S27, S28 und S29 weichen
wir ab oder der Prototyp kennt den Fall nicht.

**Schätzfragen.** Gewertet wird nach Abstand zum echten Wert.

| Nr. | Echter Wert, Schätzungen | Punkte |
|---|---|---|
| S20 | 99; Teams 1 bis 4 schätzen 95, 101, 120, 99 | 50, 70, 30, 100 |
| S21 | 99; 97, 101, 110 | 100, 100, 50. Zwei teilen Platz 1, danach kommt Platz 3 |
| S22 | 100; 101, 102, 103, 104, 105 | 100, 70, 50, 30, 30. Ab Platz 4 gibt es immer 30 |
| S23 | 100; nur ein Team schätzt, 999999 | 100. Wer schätzt, bekommt mehr als wer auslässt |
| S25 | 0,3; 0,2 und 0,4 | 100, 100. Der Prototyp gab 100 und 70, weil er mit Fließkommazahlen rechnet |
| S27 | 100; 101, 105, 120, Team 1 ist ausgeschlossen | Team 2 hat 100, Team 3 hat 70. Im Prototyp behielt das ausgeschlossene Team Platz 1, die anderen bekamen 70 und 50 |

Gerechnet wird in ganzen Tausendsteln, darum höchstens 3 Nachkommastellen. Nur so kommen Attrappe und Datenbank zum
selben Gleichstand. Schätzfragen haben keinen zweiten Versuch und keinen Hinweis. **Die Regel „ein Team, nach Prozent
daneben“ aus dem Plan entfällt:** Ein Team allein gibt es nur im Schnellstart, und dort gibt es keine Schätzfragen.

**Ganze Runde.** Drei Teams, sechs Fragen, Tempo niedrig, Ankunft nach 40, 45 und 50 Minuten.

| Nr. | Lage | Team 1 | Team 2 | Team 3 |
|---|---|---|---|---|
| S24 | 6, 5 und 4 richtig | 650, Platz 1 | 530, Platz 2 | 420, Platz 3 |
| S24a | Team 1 bekommt 150 Abzug | 500, Platz 2 | 530, **Platz 1** | 420, Platz 3 |
| S24b | Team 1 ausgeschlossen | 600, ohne Platz | **550**, Platz 1 | 430, Platz 2 |
| S24c | Ausschluss zurückgenommen | wie S24 | | |
| S28 | Station 6 wird geschlossen, Team 1 und 2 hatten sie, Team 2 dort falsch | 550 | 530 | 420 |
| S29 | Team 3 bekommt 500 Abzug | 650 | 530 | 0 statt minus 80. 100 Punkte Gutschrift ergeben danach 20 |

- S26: Bei acht Teams bekommen Platz 5 bis 8 im Tempo ebenfalls 10 (hoch: 30).
- Korrekturen werden zuerst zusammengezählt, erst danach endet die Summe bei 0. Eine Rücknahme stimmt dadurch immer.
- Eine Korrektur ist ein Eintrag, der bleibt. Zurücknehmen heißt gegenbuchen, mit Grund.
- Geschlossene Stationen zählen für niemanden, auch nicht in „500 von 500“. Für den Bonus gelten sie als erlaubt
  ausgelassen, sie verbrauchen den einen freien nicht.
- „Fragen erst vor Ort öffnen“ ist aus: Es gibt keine Ankunft, die Halbe-Regel entfällt, der Tempo-Bonus bleibt. Coins
  gibt es in so einer Runde nicht, weil niemand vor Ort war.

**Faire Wege.** Formel und Schwelle wie `fairness()`: Schleife plus Zuweg und Rückweg, dieser höchstens eine mittlere
Etappe länger als beim Team mit dem kürzesten. Zwei Beispiele für `route_cases.json`, nachgerechnet:

| Route ab demselben Start | 2 Teams | 3 | 4 | 8 |
|---|---|---|---|---|
| sechs Stationen in einer Linie | 1,35 unfair | 1,37 | 1,37 | 1,44 |
| acht Stationen im Kreis | 1,00 fair | 1,00 | 1,00 | 1,00 |

### 2.6 Eigene Fragen und der Plan

**Was eine Station ist.** Der Plan kannte nur „Fakt, eigen oder Info“. Zwei Dinge sind aber unabhängig: der **Ort** (ein
Fakt oder ein eigener Punkt) und die **Frage** (von FACT, eigen oder keine). „Fakt mit eigener Frage“ ist der häufigste
Fall in der Übersicht des Prototyps und hätte keinen Platz gehabt.

- **FACT-Rätsel sind unveränderlich.** Wer etwas ändern will, schreibt an demselben Ort eine eigene Frage. Der Editor zeigt
  die Lösung eines FACT-Rätsels nie, sonst wäre er der bequemste Weg zu E-440.
- **Schätzfragen schreibt die Leitung selbst.** In der Auflösung muss der echte Wert stehen. Bei einem FACT-Rätsel verriete
  er die Lösung, die allein 10 Coins bringt. Ein Plan mit 30 Schätzstationen, zwei Handys und lauter ausgelassenen
  Stationen brächte 300 Coins. Darum nimmt der Server keine FACT-Schätzfrage an. Die Entscheidung hängt an J165.
- Eigene Fragen bringen Punkte, aber zählen nicht für die Coins (Plan 4.6). Sonst schriebe man sich leichte Fragen.
- Eigene Texte haben **eine** Sprache, die des Plans. Wer anders spielt, sieht „Auf Deutsch geschrieben“. FACT-Rätsel stehen
  weiter in der eigenen Sprache da.
- Texte erscheinen als reiner Text, Links sind nicht antippbar. Titel, Teamnamen und Namen laufen durch den Filter aus
  1.7. Fragen nicht, sie lassen sich melden (`ReportStation`), auch als Gast. Die Meldung speichert den Wortlaut.

**Prüfung im Editor.** `RallyPlanCheck` liefert die Meldungen des Prototyps (`validateTour`, `questionHints`) mit Stufe
Fehler, Hinweis oder Info. Neu: doppelte Antworten, Fakt nicht mehr da, Rätsel nicht in allen Sprachen, mehr Teams als
Stationen. Ein Fehler verhindert das Anlegen, nie das Speichern.

**Der Plan altert.** Er zeigt auf das **Rätsel**, nicht auf eine Fassung. Beim Anlegen der Runde nimmt der Server die
gültige Fassung und friert sie ein. Zeigte schon der Plan auf eine Fassung, wäre er nach jeder Korrektur der Redaktion
kaputt. Ist ein Fakt archiviert, zeigt der Editor die Station rot, und `rally_open_planned` nennt sie.

**Speichern.** Automatisch, 1,2 Sekunden nach der letzten Änderung. Ungesendetes liegt je Konto auf dem Gerät und übersteht
einen Neustart. Hat ein anderes Gerät inzwischen gespeichert (`40001`), fragt die App: „Auf einem anderen Gerät geändert.“
Zur Wahl stehen die andere Fassung und die eigene als Kopie. Es wird nie still überschrieben und nie zusammengemischt.

**„Tour speichern“** nach einem Schnellstart legt aus den Rätseln der Runde einen eigenen Plan an. Das darf jede Person mit
Konto, die dabei war, solange die Runde nicht gelöscht ist. Bei einer geplanten Runde gibt es den Knopf nicht: Die Fragen
gehören der Leitung.

**Zuletzt aktiv.** Der Prototyp schlug nach 10 Minuten Alarm, gemessen an Positionen. Wir haben nur Lebenszeichen der offenen
App. Ein Weg von 800 m dauert zu Fuß 12 Minuten, das Handy steckt dabei in der Tasche. Der Alarm hätte also dauernd
geläutet. Jetzt: hervorgehoben ab 20 Minuten, mit dem Satz „Vielleicht steckt das Handy nur in der Tasche.“

#### 2.6a Beim Bauen von R13 entschieden

| Lage | Was passiert | Warum |
|---|---|---|
| Gespeichert, die Antwort ging verloren, dann speichert das zweite Gerät, dann kommt die Wiederholung | `PlanConflict` (E-740) | Mit dem Stand des anderen Geräts als Antwort hielte dieses seinen Text für gespeichert und überschriebe beim nächsten Mal still |
| Titel leer, keine Station, halbe Frage | wird gespeichert | Es speichert von selbst, auch mitten im Tippen. Erst die Runde verlangt mehr (D80) |
| Etwas geht über eine Grenze: 61 Zeichen, 31 Stationen, 9 Teams, 20 Minuten Limit | `RoundRequestRejected`, nichts gespeichert | Der Editor lässt es nicht entstehen, also ein Programmfehler |
| Verbotenes Wort im Titel | Speichern geht, das Anlegen der Runde nicht (R16) | Den Plan liest nur, wer ihn schrieb |
| Fakt oder Rätsel im Plan ist inzwischen archiviert oder weg | Speichern geht weiter | Abgelehnt wird nur eine Stelle, die der Server noch nie kannte. Für R19: nur neue Verweise prüfen |
| Dasselbe FACT-Rätsel an zwei Stationen | Fehler an der zweiten | Der Schnellstart nimmt es auch nicht, und die Antwort steht schon da |
| Der Fakt ist weg, das Rätsel damit auch | eine Meldung, die zum Fakt | Ein anderes Rätsel hilft dort nicht |
| Rätsel weg, Fakt noch da | eigene Meldung `puzzleGone`, Ersatz sind die übrigen Rätsel des Orts | Der Ort kann bleiben |
| Station nah an mehreren anderen | eine Meldung, mit der Nummer der ersten | Der Prototyp wiederholte sie je Paar |
| Station ohne Frage, aber mit Text | keine Meldung | Sie ist gewollt („Fakt, eigen oder Info“). Ohne beides ein Hinweis |
| Kleine Schätzwerte von FACT | keine eigene Meldung mehr | FACT-Schätzfragen gehen gar nicht (J165) |
| Reicht das Zeitlimit? | Gerechnet wird mit dem langsamsten Team bis zu seiner letzten Station (E-741) | Danach läuft die Uhr der Runde nicht mehr |
| Auf dem anderen Gerät gelöscht, hier ungesendete Änderung | `PlanNotFound`, die App bietet „Als neuen Plan speichern“ an | nichts verschwindet still |
| Die eigene Fassung als Kopie, aber schon 50 Pläne | `PlanLimit`, die Änderung bleibt auf dem Gerät | erst löschen, dann noch einmal |

Ersatz für eine rote Station (T101) schlägt `replacementsFor` vor: die drei nächsten Fakten mit tauglichem Rätsel, die noch nicht im
Plan stehen und keiner anderen Station näher als 30 m kommen.

#### 2.6b Beim Bauen von R15 entschieden

| Lage | Was passiert | Warum |
|---|---|---|
| Antwort auf eine eigene Textfrage | Artikel, Akzente, „ue“ für „ü“ und ab 5 Zeichen ein Vertipper zählen nicht, bei Ziffern schon | Die Redaktion sammelt Schreibweisen, wer eine Rallye plant, tippt eine (J330) |
| Nachricht an die Spieler | nach jeder Erledigung, auch falsch, ausgelassen oder nur besucht. Nicht bei einer geschlossenen Station | Sie führt oft weiter. Wer danebenlag, braucht sie genauso (J331) |
| Station ohne Frage | mit der Ankunft erledigt, Zustand `visited`, 0 Punkte. Zählt nicht als ausgelassen | Sonst kostete Lesen den Tempo-Bonus |
| Lösung eigener Fragen | nach dem Ende für alle in „Die Antworten“ | Darüber redet man danach. Bei FACT bleibt sie verborgen (J332) |
| Reihenfolge der Auswahl | einmal je Runde gemischt, die Kennungen danach vergeben | Im Planer steht die richtige zuerst |
| „Fragen erst vor Ort öffnen“ ist aus | Antwort und Hinweis ohne Ankunft, der Reihe nach | Teams, die nicht laufen können, sollen auch spielen |
| `ReportStation` | der ganze eigene Wortlaut der Station, vom Server genommen. Erst nach dem Start, auch nach dem Ende, zusammen mit den Namen fünf am Tag | Das Handy könnte einen erfundenen Text melden |
| Tour speichern | Reihenfolge der Runde, auch für jemanden, der früher ging | Den Weg ist er trotzdem gegangen (J334) |

### 2.7 Coins und Ergebnis in der geplanten Rallye

- Stichtag aller Bedingungen aus 1.6 ist der **Beginn der Auflösung**. Wer danach geht, verliert nichts. Auch der Tag
  zählt ab dort.
- In dem Moment schreibt der Server je Konto die Zeile in `rally_round_results` mit dem fertigen Urteil. Der Abruf hängt
  dadurch nicht am Druck der Leitung und nicht daran, ob die Runde noch existiert. Rang und Endpunkte kommen beim Beenden
  dazu.
- Neue Gründe: `not_playing` (Leitung ohne Team), `places_open` (Fragen überall geöffnet).
- Mindestens drei Stationen mit **FACT-Rätseln**, eigene und Info zählen nicht. War eine FACT-Station beantwortet, als sie
  geschlossen wurde, zählt sie weiter.
- Ein Ausschluss ändert nichts an Coins. Eine Leitung entscheidet über Plätze, nicht über Geld.

### 2.8 Jede Handlung in jeder Lage

Spalten: **Plan** (Assistent, Editor, speichern), **Verabredung** (Runde anlegen, Gästeliste, Termin, beitreten),
**Warteraum** (Teams, starten), **Leiten** (Fortschritt, korrigieren, schließen, weitere Leitung), **Auflösung**.
Mitspielen selbst steht in 1.8.

**Person**

| Lage | Plan | Verabredung | Warteraum | Leiten | Auflösung |
|---|---|---|---|---|---|
| Gast | „Dafür brauchst du ein Konto“ | darf beitreten, nicht anlegen | normal | kann keine Leitung werden | sieht alles; weiterdrücken nur nach 30 min Stille |
| Konto, auch neues | normal | normal | normal | normal | normal |
| blockiert mit irgendeiner Leitung | ohne Wirkung | „nicht gefunden“ | wer schon da ist, bleibt | ebenso | normal |
| Konto gelöscht | Pläne weg | Verabredungen gehen an die nächste Leitung, sonst an die am längsten beigetretene Person mit Konto; gibt es keine, abgesagt | ebenso | Runde läuft weiter, eigene Texte sind Kopien der Runde | ebenso, sonst nach 30 min jede Person |
| Redaktion | wie Konto | ebenso | ebenso | ebenso | ebenso |
| unter 16 | nicht möglich, Konto ab 16 | Gast bestätigt 16; Kinder nur über Teamhandy | nicht erkennbar | nicht möglich | nicht erkennbar |

**Gerät**

| Lage | Plan | Verabredung | Warteraum | Leiten | Auflösung |
|---|---|---|---|---|---|
| App beendet | ungesendete Änderungen sind noch da | Formular weg, Gästeliste bis dahin auch | öffnet über die Karte „Dein nächstes Event“ | Runde öffnet wieder in der Leitungsansicht | öffnet am aktuellen Schritt |
| Hintergrund | speichert vorher | normal | zählt 12 h als da | beim Öffnen neu lesen | beim Öffnen neu lesen |
| gedreht | offene Station und Eingaben bleiben | bleiben | normal | normal | Schritt bleibt |
| Uhr falsch | ohne Wirkung | „heute“ kommt vom Server | ohne Wirkung | Zeiten vom Server | ohne Wirkung |
| Speicher voll | „Nur solange die App offen ist“; der Server speichert weiter | ohne Wirkung | ohne Wirkung | ohne Wirkung | ohne Wirkung |
| alte Fassung | „Bitte aktualisiere FACT“ | ebenso | ebenso | ebenso | Stand bleibt lesbar |
| zweites Gerät | `40001`, Frage wie in 2.6 | beide zeigen dasselbe | ebenso | beide dürfen, wie zwei Leitungen | ein Schritt |
| 320 dp, Schrift 3.0 | Karte und Liste untereinander, Ordnen auch mit „Nach oben“ und „Nach unten“ | scrollt | Teams untereinander | Teams als Liste, Knöpfe umbrechen | eine Zeile je Team |
| Vorlesen | Station: Nummer, Name, Meldung; Ordnen über Knöpfe | normal | neue Leute werden gesammelt angesagt | „Löwen, Station 4 von 8, vor 2 Minuten“ | jeder Schritt in einem Satz |
| weniger Bewegung | Karte springt | normal | normal | normal | Werte stehen sofort da |
| dunkel | normal | normal | QR-Bild behält hellen Grund | normal | normal |

**Netz**

| Lage | Plan | Verabredung | Warteraum | Leiten | Auflösung |
|---|---|---|---|---|---|
| keines am Anfang | offene Entwürfe vom Gerät, neue Vorschläge aus geladenen Fakten, Ortssuche fehlt mit Satz | „braucht Netz“ | letzter Stand | letzter Stand mit Zeit | letzter Schritt |
| weg mitten im Schreiben | bleibt auf dem Gerät, wird nachgeholt | gleiche Kennung, eine Runde | gleiche Kennung | nichts wartet in einer Reihe: Die Aktion schlägt fehl und wird gesagt | ebenso |
| langsam | „Speichert …“ | Knopf zeigt Fortschritt, kein zweites Anlegen | ebenso | ebenso | ebenso |
| Antwort verloren | Quittung, keine zweite Kopie | Quittung | Quittung | eine Korrektur wird nie doppelt gebucht | `from` schützt |
| Server lehnt ab | Meldung an der Station | Meldung am Feld | Stand neu | Stand neu, Satz mit Grund | Stand neu |
| Wartung | Gerät hält den Entwurf | später noch mal | später noch mal | Teams spielen mit ihrer Reihe weiter | später noch mal |

Handlungen der Leitung warten mit Absicht nicht: „Station schließen“ zehn Minuten später wäre eine andere Entscheidung.

**Ort**

| Lage | Plan | Verabredung | Warteraum | Leiten | Auflösung |
|---|---|---|---|---|---|
| verweigert, entzogen, ungenau | Treffpunkt suchen oder auf der Karte setzen | nicht nötig | nicht nötig | nicht nötig, es gibt keine Positionen | nicht nötig |
| springt | gesetzter Punkt bleibt | nicht nötig | nicht nötig | nicht nötig | nicht nötig |
| gefälscht | ohne Vorteil | ohne Vorteil | ohne Vorteil | Leitung sieht „selbst gemeldet“, nicht gefälschte Ortung | ohne Vorteil |
| weit weg | Plan für eine andere Stadt ist erlaubt, die Stadt wählt man zuerst | Treffpunkt steht in der Vorschau | normal | normal | normal |

**Daten**

| Lage | Plan | Verabredung | Warteraum | Leiten | Auflösung |
|---|---|---|---|---|---|
| nichts da | Erklärung in drei Schritten, Knopf zum Planen | Karte fehlt | „Sobald jemand beitritt, erscheint der Name hier“ | „Noch keine Antworten“ | kein Schätzschritt, sofort Siegerehrung |
| genau eins | eine Station geht, mit Hinweis | eine Person sieht „Es fehlt noch jemand“ | bei 2 Teams nicht startbar | ein Team übrig: Runde läuft weiter | ein Team: „500 von 600“, kein Vergleich |
| sehr viele | 30 Stationen, 50 Pläne, Liste scrollt | 60 Plätze | Liste nach Team, Suche ab 20 | 8 Teams, Antworten zugeklappt | normal |
| Fakt archiviert | Station rot, Ersatz wird angeboten | Anlegen nennt die Station | Runde bleibt | bleibt | bleibt, „Mehr lesen“ fehlt |
| Rätsel oder Fakt geändert | Plan zeigt die neue Fassung | Runde hat ihre eigene | bleibt | bleibt | bleibt |
| Plan geändert oder gelöscht | normal | angelegte Runde bleibt, wie sie war; die App sagt es beim Ändern | ebenso | ebenso | ebenso |
| Übersetzung fehlt | FACT-Rätsel nicht wählbar, mit Grund | kann danach nicht fehlen | ebenso | ebenso | ebenso |
| sehr langer Text | Grenzen aus 2.1 mit Zähler | Name gekürzt | gekürzt | umbricht | umbricht |
| Bild fehlt | Platzhalter wie in der Liste der Fakten | normal | normal | normal | normal |

**Zeit**

| Lage | Plan | Verabredung | Warteraum | Leiten | Auflösung |
|---|---|---|---|---|---|
| zweimal zugleich | `40001` | eine Runde je Kennung | ein Start | zwei Abzüge sind zwei Einträge, beide sichtbar; Ausschluss und Schließen wirken einmal | ein Schritt |
| falsche Reihenfolge | alte Fassung überschreibt nie | Beitritt vor Terminänderung ist gültig | Einstellung nach dem Start: „läuft schon“ | Korrektur nach dem Ende: „Ergebnis steht fest“ | alter Schritt wird übergangen |
| abgelaufen | Pläne verfallen nicht | nach 30 oder 90 Tagen abgesagt | ebenso | Zeitende führt in die Auflösung | 12 h nach dem Start beendet |
| Mitternacht, Zeitumstellung | ohne Wirkung | Uhrzeit der Stadt, nie umgerechnet | ohne Wirkung | Limit ist eine Dauer | Tag für Coins aus 2.7 |
| viel später | Plan bleibt, Prüfung läuft beim Öffnen | Code frühestens nach dem Löschen der alten Runde neu vergeben | verfallen | beendet | Ergebniszeile bleibt |

**Missbrauch**

| Lage | Plan | Verabredung | Warteraum | Leiten | Auflösung |
|---|---|---|---|---|---|
| Coins ernten | eigene Fragen zählen nicht, keine FACT-Schätzfrage | 20 neue Runden am Tag, zusammen mit Schnellstart | ohne Wirkung | Leitung ohne Team bekommt nichts | einmal am Tag |
| veränderte App | Server prüft Art, Grenzen und Rätsel | Rolle prüft der Server | ebenso | FACT-Lösungen stehen in keinem Feld | Schätzwerte kommen erst mit ihrem Schritt |
| fremde Kennung | „nicht gefunden“ | „nicht gefunden“ | „nicht gefunden“ | „nicht gefunden“ | „nicht gefunden“ |
| Spam | 50 Pläne | 60 Plätze, 120 verschiedene Personen je Runde | Leitung entfernt | 100 Korrekturen je Runde | normal |
| Beleidigung | Titel geprüft, Fragen nur meldbar | Namen geprüft | umbenennen, entfernen, melden | Gründe geprüft, alle sehen sie | normal |
| abgreifen | nur eigene Pläne lesbar | Gästeliste nie sichtbar, Raten zählt als falscher Code | Namen nur für Mitspieler | normal | normal |

**Ablauf**

| Lage | Plan | Verabredung | Warteraum | Leiten | Auflösung |
|---|---|---|---|---|---|
| erstes Mal | Erklärung, Assistent | Erklärung „Code teilen“ | normal | ein Satz zu jeder Aktion | normal |
| fortsetzen | Entwurf öffnet an derselben Station | Karte im Spielen-Tab | Karte | Karte | Karte |
| abbrechen | Entwurf bleibt | nichts angelegt | absagen mit Rückfrage | Auflösung statt Abbruch | beenden |
| anmelden mittendrin | Auswahl im Assistenten bleibt | wie 1.8b | wie 1.8b | gibt es nicht | wie 1.8b |
| abmelden mittendrin | ungesendete Änderungen: „speichern oder verwerfen“ | Platz bleibt, es ist nur eine Verabredung | wie 1.8 | Leitung wandert, Rückfrage nennt es | Ergebnis bleibt im Konto |
| Schalter aus, Daten da | kein Knopf, Pläne bleiben auf dem Server | verfällt | verfällt | endet nach 12 h | endet nach 12 h |

### 2.9 Neue Fehler

| Fehler | Server | Was die App sagt |
|---|---|---|
| `PlanNotFound` | `P0002 plan not found` | „Diesen Plan gibt es nicht mehr.“ Auch für fremde Pläne |
| `PlanConflict` | `40001 plan version conflict` | Frage aus 2.6 |
| `PlanHasErrors` | `22023 plan not playable`, `detail` je Station | springt zur ersten Meldung |
| `PlanLimit`, `RoundLimit` | `54000 plan limit`, `54000 open round limit` | was man löschen oder absagen kann |
| `NotOnGuestList` | `22023 not on guest list` | „Dieser Name steht nicht auf der Liste oder ist schon vergeben. Frag die Spielleitung.“ |
| `TeamTaken` | `55000 team taken` | nur Teamhandy: „Dieses Team hat schon ein Handy“. Schweigt es seit drei Minuten, fragt die App, ob dieses übernehmen soll |
| `AppointmentPast` | `22023 appointment in the past` | „Dieser Termin ist am Treffpunkt schon vorbei. Wähl einen späteren.“ |
| `LeadLimit`, `LeadNeedsAccount` | `54000`, `42501` | Satz, Knopf verschwindet |
| `EntryLimit` | `54000 entry limit` | „Mehr davon geht in dieser Rallye nicht.“ |
| `TextNotAllowed` | `22023 text not allowed` | bittet um andere Worte, das Getippte bleibt stehen |
| `ResultIsFinal` | `55000 result is final` | „Das Ergebnis steht fest.“ Gilt ab dem ersten aufgedeckten Platz |

`RoundReply` bekommt den Ausgang `stationClosed` für Antworten, die nach dem Schließen eintreffen.

### 2.10 Was der Schnitt für Stufe 1 bedeutet

R1 und R2 müssen dafür nichts bauen. Drei Stellen dürfen sie nicht zubauen: Ein Team kann leer sein (Leitung ohne Team),
eine Station kann ohne Frage sein, und die Punkte einer Zeile bestehen aus Teilen (`answers`, `estimates`, `speed`,
`adjustment`), nicht nur aus einer Summe.

### 2.11 Tests

| Nr. | Gegeben | Wenn | Dann | Naht | Paket |
|---|---|---|---|---|---|
| T99 | jede Meldung des Editors einmal, dazu 2, 6 und 7 Antworten, doppelte Antworten | prüfen | genau diese Meldung mit Stufe und Station | D | R13 |
| T100 | `route_cases.json` | Fairness für 2 bis 8 Teams | Werte aus 2.5, genau 1,25 ist fair | D | R13 |
| T101 | Plan mit archiviertem Fakt, geändertem Rätsel | öffnen | rot mit Ersatz, neue Fassung ohne Meldung | V | R13 |
| T102 | zwei Geräte, derselbe Plan | beide speichern | `PlanConflict`, keine Änderung verloren | V | R13 |
| T103 | 50 Pläne | anlegen, duplizieren, Tour speichern | `PlanLimit` | V | R13, „Tour speichern“ in R15 |
| T104 | fremder Plan | lesen, speichern, löschen, Runde anlegen | `PlanNotFound` | V | R13, „Runde anlegen“ in R16 |
| T105 | Start und Ziel gleich, 1 km, 3 km auseinander; vier Zielgruppen, fünf Dauern | vorschlagen | Anzahl nach 2.1, Zeit höchstens Dauer plus 10 %, bei 3 km ohne Zickzack | reine Funktion in `domain/plan_suggester.dart` | R14 |
| T106 | Änderung, App sofort beendet | neu öffnen | Änderung da und wird gesendet | P | R14 |
| T107 | Karte, Knöpfe und Vorlesen | Station verschieben | Reihenfolge gleich, Nummern stimmen | S | R14 |
| T108 | Stadt ohne Fakten, Themen ohne Treffer | vorschlagen | Satz mit Ausweg, nie eine leere Karte | S | R14 |
| T109 | Fakt mit FACT-Rätsel | Station öffnen | Frage ja, Lösung nirgends, „Eigene Frage schreiben“ | S | R15 |
| T110 | eigene Frage je Art | anlegen und spielen | richtig, falsch, Tippfehler, „1,5“ und „1.5“ wie beim FACT-Rätsel | V | R15 |
| T111 | eigene Fragen auf Deutsch, Person spielt Englisch | Station | Frage auf Deutsch mit Hinweis, FACT-Frage auf Englisch | V, S | R15 |
| T112 | Station ohne Frage | Ankunft | erledigt, 0 Punkte, Text bleibt bis „Weiter“ | V, S | R15 |
| T113 | FACT-Schätzfrage im Plan | Runde anlegen | `PlanHasErrors` | V | R15 |
| T114 | Nachricht an die Spieler | vor und nach der Antwort lesen | erst danach im Stand | V | R15 |
| T115 | Person ist in offener geplanter Runde | Schnellstart anlegen, zweite Verabredung | beides geht, `appointments()` nennt beide | V | R16 |
| T116 | Person spielt Schnellstart | geplante Runde startet | gilt als nicht da; öffnet sie, kommt `AlreadyInRound` | V | R16 |
| T117 | 6 Namen, 4 da, 2 Teams | starten | 2 und 2; die fünfte öffnet danach und kommt ins kleinste | V | R16 |
| T118 | je Einteilung: von Hand gesetzt, ohne Team, Zahl der Teams verkleinert | starten | wie 2.4 | V | R16 |
| T119 | Liste „Jane“ | Jana tritt bei, dann Jane | Jane hat den Eintrag, beide sind dabei | V | R16 |
| T120 | Liste „Lisa Müller“, „Lisa Maier“ | „Lisa“, „Lisa Müler“, „Tim“ zu „Tom“ | kein Treffer, Treffer, kein Treffer; Antwort nennt nie den Eintrag | V | R16 |
| T121 | nur von der Liste | falscher Name, vergebener Name, 10 Versuche | `NotOnGuestList`, dann `TooManyAttempts` | V | R16 |
| T122 | Termin 1.7. 2:00, 28.3. 2:30, Handy in New York | Karte | gleiche Uhrzeit, „Ortszeit“, Tag der Stadt | D, S | R16 |
| T123 | Termin gestern | anlegen | abgelehnt, heute geht | V | R16 |
| T124 | 30 Tage nach dem Termin, 90 ohne | lesen | abgesagt | V | R16 |
| T125 | Runde angelegt | Plan ändern, Plan löschen | Runde unverändert | V | R16 |
| T126 | Leitung mit und ohne Team | Stand lesen | Fortschritt ja, Punkte und Antworten anderer erst in der Auflösung (J245); FACT-Lösung nie | V | R17 |
| T127 | Leitung ohne Team | nach dem Start ein Team übernehmen | geht wie bei jedem Ersatzhandy (J305) | V | R17 |
| T128 | A leitet | ernennt B, C, D, einen Gast | B und C, `LeadLimit`, `LeadNeedsAccount`; B kann A nicht absetzen | V | R17 |
| T129 | Station 6 bei Team 1 erledigt, Team 2 davor, Team 3 mit wartender Antwort | schließen | Punkte weg, Team 2 ist weiter, Team 3 bekommt `stationClosed` | V | R17 |
| T130 | alle übrigen Stationen geschlossen | | Runde geht in die Auflösung | V | R17 |
| T131 | S24 bis S24c, S28, S29 | korrigieren, ausschließen, zurücknehmen | Punkte und Plätze aus der Datei | V, DB | R17 |
| T132 | gleiche Korrektur zweimal, eine Kennung und zwei | | einmal, zweimal gebucht | V | R17 |
| T133 | Team ausgeschlossen | Mitglied ruft Coins ab | zahlt | V | R17, R19 |
| T134 | Team seit 19 und 20 min still | Leitungsansicht | normal, hervorgehoben mit Satz | S | R17 |
| T135 | 0, 1 und 3 Schätzfragen, eine davon geschlossen, 2 Teams | auflösen | nach dem Anfang 0, 2 und 4 Schritte fürs Schätzen, dann einer je Platz | V | R18 |
| T136 | zwei Leitungen auf Schritt 1 | beide drücken | Schritt 2 | V | R18 |
| T137 | jeder Schritt bei 2 Schätzfragen | Stand als Mitspieler lesen | der Wert erst in seinem Schritt, vorher nur der eigene Tipp, nichts von der zweiten Frage | V | R18 |
| T138 | S20 bis S23, S25, S27 | werten | aus der Datei, S25 auch in Postgres | V, DB | R18 |
| T139 | Leitung still 29:59 und 30:00 | Gast drückt weiter | `LeadRequired`, geht | V | R18 |
| T140 | Team unterwegs mit Reihe ohne Netz | Leitung löst auf, Reihe kommt an | `tooLate`, Satz auf dem Handy | V, P | R18 |
| T141 | Person geht in der Auflösung | Coins | zahlt; auch nachdem die Runde gelöscht ist | V | R18, R19 |
| T142 | Coins: nur eigene Fragen, Leitung ohne Team, Fragen überall offen | | `too_few_stations`, `not_playing`, `places_open` | V | R18, R19 |
| T143 | Schnellstart beendet | „Tour speichern“ als Gast, Konto, Fremde | Anmeldung, Plan, `RoundNotFound`; bei geplanter Runde kein Knopf | V, S | R15 |
| T144 | Teamhandy | zwei Handys wählen dasselbe Team | `TeamTaken`; nirgends ein Personenname | V, S | R16, J141 |
| T145 | 60 Mitspieler, 8 Teams | Team 3 antwortet | eigene Handys lesen sofort, andere höchstens alle 5 s | P | R19 |
| T146 | Leitung löscht ihr Konto, mit und ohne Nachfolge | | Verabredung geht weiter, wird abgesagt | V | R19 |
| T147 | 320 dp, Schrift 3.0, dunkel, Englisch, Vorlesen | jede Seite der Stufe 2 | wie T84 und T85 | S | R14 bis R18 |
| T148 | `EraseRound` | Mitspieler liest | „nicht gefunden“, eigene Ergebniszeile bleibt | V | R17, R19 |
| T172 | Anlegen, Speichern, Löschen mit derselben Kennung; beim Speichern war dazwischen das andere Gerät dran | wiederholen | keine zweite Kopie, zählt einmal; `PlanConflict` statt der fremden Fassung (E-740) | V | R13 |
| T173 | dasselbe FACT-Rätsel an zwei Stationen | prüfen | `puzzleRepeated` an der zweiten, mit der Nummer der ersten | D | R13 |
| T174 | Plan ohne Titel und Station, halbe Frage; danach einer über jeder Grenze, fremde Stadt, Rätsel eines anderen Fakts | speichern | geht; wird abgelehnt, nichts gespeichert | V | R13 |
| T175 | auf dem Tablet gelöscht, auf dem Handy geändert | speichern | `PlanNotFound`, der Inhalt geht als neuer Plan hinaus | V, S | R13, R14 |
| T176 | 50 Pläne und ein Konflikt | „Meine als Kopie“ | `PlanLimit`, die Änderung bleibt auf dem Gerät | P | R14 |
| T177 | Kreis mit 350 m Radius und 8 Stationen; Linie mit 6 Stationen, 2 Teams, Limit 90 | prüfen | 75 min reichen; das zweite Team braucht 98 min, ein Hinweis (E-741) | D | R13 |
| T178 | Gast | auflisten, lesen, anlegen, speichern, löschen | immer `AccountRequired`, auch bei einem fremden Plan | V | R13 |

**Nur am Gerät:** Karte im Editor mit 30 Stationen, Verschieben mit dem Finger; ein Finale mit vier echten Handys an einem
Tisch; 15 Gäste nacheinander über ein WLAN (Grenze für Gastkonten, D42).

### 2.12 Was die Texte versprechen

| Text im Prototyp | Warum er nicht stimmt | Neu |
|---|---|---|
| „Du siehst live, wo die Teams stehen“, „Die Teams erscheinen auf der Karte“ | J143 | „Du siehst, an welcher Station jedes Team ist.“ |
| „Wer nach dem Start kommt …“ ohne Grenze | nur bis zur Hälfte | „Bis zur Hälfte der Zeit …“; ohne Limit: „bis das erste Team die Hälfte geschafft hat“ |
| „Ruf kurz an oder schau auf der Karte nach“ | keine Karte | „Ruf kurz an. Vielleicht steckt das Handy nur in der Tasche.“ |
| „Die Person kann mit dem Code wieder beitreten“ | entfernt heißt entfernt | „Die Person kommt mit diesem Konto nicht mehr rein.“ |
| „Tritt nach dem Anlegen selbst mit dem Code bei“ | die Leitung ist schon dabei | Schalter „Ich spiele mit“ |
| „Kostenlos bis 3 Teams“, „Im Testbetrieb …“ | Plan 4.9 | entfällt |
| „Die Tour selbst lässt sich nicht wiederherstellen“ | stimmt | bleibt |
| Event löschen: „alle Antworten und Ergebnisse sind weg“ | eigene Ergebniszeilen bleiben | „Namen und Antworten sind weg. Jede Person behält nur ihr eigenes Ergebnis.“ |

**Später Beitritt ohne Zeitlimit** war nicht geregelt. Es gilt: bis das erste Team die Hälfte seiner Stationen erledigt
hat. Eine Zeit, von der man die Hälfte nehmen könnte, gibt es dann nicht.

### 2.13 Teamnamen (J164)

Der Prototyp nennt die Teams Löwen, Brezn, Dackel, Kindl, Gams, Engel, Radi und Föhn. In Hamburg passt das nicht, und auf
Englisch versteht kaum jemand „Kindl“ oder „Föhn“ (E-400 meint dasselbe für Orte). Gebaut wird mit acht Tieren, die überall
gehen: Löwen, Füchse, Eulen, Bären, Igel, Otter, Falken, Dachse. Sie liegen als Schlüssel in den Texten der App, der Server
speichert nur eigene Namen. Eine andere Antwort ändert acht Zeilen Text je Sprache. Stufe 1 nimmt die ersten beiden.

### 2.14 Selbst gegrillt

- **Produkt: „Ich bin Trauzeugin und will am Samstag nichts falsch machen.“** Der Editor sagt vor dem Anlegen, was fehlt.
  Einen Probelauf gibt es über „Fragen erst vor Ort öffnen: aus“ und eine zweite Runde aus demselben Plan.
- **Produkt: „Es regnet, wir müssen abkürzen.“** Stationen schließen, dann „Auflösen“.
- **Schummler: „Ich leite, lese alles mit und spiele danach mit.“** Geht nicht, 2.3. **„Mein Kumpel leitet ohne Team und
  sagt mir die Antworten.“** Bleibt möglich, wie bei jeder Schnitzeljagd. Coins ändern sich dadurch nicht.
- **Eltern: „Stehen die Namen der Kinder irgendwo?“** Nur auf der Liste der Leitung, bis die Rallye vorbei ist (J293). Fragen wie „Wie heißt Charlies Hund?“
  kann die Leitung schreiben, sie verschwinden 30 Tage nach dem Ende aus der Runde und bleiben in ihrem Plan.
- **Datenschutz: „Die Leitung tippt fremde Namen ein.“** Nur Vornamen empfehlen, nie anzeigen, nie in die nächste Runde
  übernehmen, mit der Runde löschen, auf Wunsch sofort (`EraseRound`).
- **Dairen: „60 Handys, jede Antwort weckt alle?“** 8 Teams mal 10 Stationen mal 2 Aktionen sind 160 Signale. Mal 61 sind
  das knapp 9.800 Nachrichten je Runde. Darum liest nur das eigene Team sofort, alle anderen höchstens alle 5 Sekunden mit
  etwas Zufall. Der kostenlose Plan trägt drei volle Runden gleichzeitig (200 Verbindungen).
- **Store: „Nutzer schreiben eigene Fragen.“** Sie sind nur für die eigene Runde sichtbar, lassen sich melden, und die
  Meldung enthält den Wortlaut.

Eine weitere Runde brachte keine neue Lücke in Stufe 2.

## Stufe 3: Bibliothek (R20 bis R22)

Eine Vorlage ist eine Kopie. Sie zeigt nie auf den Plan, aus dem sie stammt, und ein übernommener Plan hängt nie an der
Vorlage. Wer etwas ändert oder löscht, ändert nur das Eigene.

### 3.1 Zahlen

Sie stehen in `LibraryRules`.

| Regel | Wert | Genau an der Grenze | Quelle |
|---|---|---|---|
| Vorlagen-Code | 6 Zeichen, dasselbe Alphabet, ohne Wörter der Sperrliste | 5 Zeichen sind eine Runde | Prototyp |
| Falsche Codes | 10 in 10 min, gemeinsam mit den Runden | der 11. wartet | Stufe 1 |
| Stationen zum Veröffentlichen | mindestens 3, nach dem Herausnehmen privater | genau 3 geht | Prototyp (`shouldNudgePublish`) |
| Beschreibung, angezeigter Name | 400, 40 Zeichen | | Prototyp |
| Vorlagen je Konto | 20 | | neu |
| Einreichungen zur Prüfung | 5 am Tag | | neu |
| Seite der Suche | 20 | | Plan 5.3 |
| Suchwort | 2 bis 60 Zeichen | ein Zeichen sucht nicht | neu |
| Filter Dauer | bis Wert plus 10 % | 99 min passt zu „bis 90“, 100 nicht | Prototyp |
| Durchschnitt sichtbar | ab 3 Bewertungen | | Plan 4.8 |
| Zurück in die Prüfung | 5 offene Meldungen von Konten, die älter als 7 Tage sind | ab der fünften | Plan 4.8 |

### 3.2 Zustände einer Vorlage

| Zustand | In der Suche | Über den Code | Übernehmen |
|---|---|---|---|
| nur per Code | nein | ja | ja |
| in Prüfung, zum ersten Mal | nein | ja | ja |
| freigegeben | ja | ja | ja |
| abgelehnt | nein | nur die Verfasserin | nein |
| zurückgestellt nach Meldungen | nein | nur die Verfasserin | nein |
| ruht (weniger als 3 spielbare Stationen) | nein | ja, mit Satz | nein |
| zurückgezogen, Konto gelöscht | gelöscht | „nicht gefunden“ | nein |

| Von | Nach | Auslöser |
|---|---|---|
| neu | nur per Code, in Prüfung | veröffentlichen |
| nur per Code | in Prüfung | Sichtbarkeit auf „alle“ |
| in Prüfung | freigegeben, abgelehnt | Redaktion, ablehnen nur mit Grund |
| freigegeben | in Prüfung **mit alter Fassung sichtbar** | aktualisieren |
| freigegeben, nur per Code | zurückgestellt | fünfte Meldung, Redaktion |
| zurückgestellt, abgelehnt | freigegeben, in Prüfung | Redaktion, neue Fassung |
| jeder | zurückgezogen | Verfasserin |

**Eine Fassung in Prüfung nimmt die freigegebene nicht weg.** Der Plan ließ das offen. Ohne diese Regel verschwände eine
beliebte Vorlage für Tage, sobald jemand einen Tippfehler berichtigt. Es gibt darum höchstens eine sichtbare und eine
wartende Fassung. Wird die wartende abgelehnt, bleibt die sichtbare.

### 3.3 Was in die Vorlage kommt

| Teil des Plans | Vorlage |
|---|---|
| Stationen mit Fakt | Verweis auf Fakt und Rätsel, keine Fassung |
| eigene Fragen samt Lösung | Kopie, Lösung getrennt, in keiner Vorschau |
| eigene Orte | **nur, wenn man sie einzeln freigibt** (Prototyp) |
| Treffpunkt und Ziel | nur, wenn sie höchstens 100 m neben einem veröffentlichten Fakt liegen; sonst fragt die App. Vorgabe ist die erste und die letzte Station |
| Nachrichten an die Spieler | nie |
| Gästeliste, Termine, Runden, Ergebnisse | nie |
| Name | leer, bis die Person ihn einträgt; nie aus dem Konto geholt |

**Lücke, die der Prototyp hatte:** Eigene Stationen waren von sich aus privat, Treffpunkt und Ziel gingen immer mit, nur mit einem Satz dazu. Bei
einem Kindergeburtstag ist der Treffpunkt aber oft die eigene Haustür.

**Suche nach privaten Daten.** Der Prototyp sucht Telefonnummern, E-Mail-Adressen und Hausnummern. Er liest dafür die Felder
`options` und `accept`, die es in einem Rätsel nicht gibt; sie heißen `choices` und `accepted` (`rally-library.jsx:166`).
Antwortmöglichkeiten, weitere Schreibweisen, Hinweis, Auflösung und Beschreibung wurden also nie geprüft. Unsere Prüfung
geht über **alle** Texte der Vorlage. Die drei Muster kommen als Testfälle in `private_data_cases.json`. Ein Treffer ist ein
Hinweis und hält nicht auf, die Bestätigung „Keine privaten Daten“ ist Pflicht.

### 3.4 Übernehmen, zählen, bewerten

- **Übernehmen** legt einen eigenen Plan an, mit Verweis auf die Vorlage. Eigene Fragen kommen samt Lösung mit, denn ab
  jetzt leitet man sie selbst. FACT-Lösungen bleiben geheim wie überall. Archivierte Stationen fallen weg, die App nennt
  ihre Zahl.
- „Übernommen“ zählt Personen. Dieselbe Person zählt einmal, die Verfasserin nie. Ein zweites Übernehmen ist erlaubt und
  legt eine zweite Kopie an.
- **Bewerten** darf, wer mit Konto eine Runde zu Ende gespielt hat, deren Plan aus der Vorlage stammt, mindestens drei
  Stationen beantwortet hat und nicht selbst die Verfasserin ist. Grundlage ist die eigene Ergebniszeile. Dafür trägt sie
  die Kennung der Vorlage. Eine Bewertung je Person, änderbar.
- Unter drei Bewertungen steht „Noch keine Bewertung“, auch bei der Verfasserin. Sonst wüsste sie bei der ersten, von wem
  sie ist.
- **Sortierung „Beliebt“:** FACT zuerst, dann übernommen, dann Durchschnitt, dann neu. „Neu“ nach Tag der Freigabe. Die
  nächste Seite beginnt hinter dem letzten Eintrag, nicht nach Anzahl. Was doppelt ankommt, wirft die App weg.
- Die Suche zeigt die gewählte Stadt. Vorlagen in anderen Sprachen stehen darunter, unter eigener Überschrift.
- FACT-Vorlagen kommen aus der Redaktion, je Stadt und in allen Sprachen. Gibt es keine, fehlt der Abschnitt.

### 3.5 Melden und blockieren

- Melden nutzt P84 mit der neuen Zielart `rally_template` und einem neuen Grund `unsafe_place`: „Gefährlicher oder falscher
  Ort“ steht im Prototyp, unsere Liste kennt ihn nicht. Die Grenze von 10 Meldungen am Tag gilt mit.
- Fünf Meldungen stellen zurück, sie löschen nie. Hat die Redaktion geschaut und freigegeben, zählen nur neue Meldungen.
  FACT-Vorlagen sind davon ausgenommen.
- **Blockieren darf nichts verraten.** Eine Vorlage kann anonym sein. Verschwände sie, sobald man „Lea“ blockiert, wäre klar,
  dass sie von Lea ist. Also: Die Art `player` blendet nur Vorlagen mit angezeigtem Namen aus. „Keine Vorlagen mehr von
  dieser Person“ an der Vorlage selbst braucht eine eigene Art `templates`, so wie P84 es für Geschichten gelöst hat.
- Die blockierte Person merkt nichts und darf die Vorlagen der anderen weiter sehen.

### 3.6 Jede Handlung in jeder Lage

Spalten: **Stöbern** (Liste, Filter, Code, Vorschau), **Übernehmen**, **Veröffentlichen** (auch ändern, zurückziehen),
**Bewerten**, **Melden**.

**Person**

| Lage | Stöbern | Übernehmen | Veröffentlichen | Bewerten | Melden |
|---|---|---|---|---|---|
| ohne Konto, Gast | ja | „Dafür brauchst du ein Konto“, danach zurück zur Vorlage | wie Übernehmen | wie Übernehmen | wie Übernehmen, dazu die Mailadresse |
| Konto, auch neues | normal | normal | normal | nach dem Spielen | normal, neues Konto zählt nicht für die fünf |
| Verfasserin | sieht Zustand, Grund und Meldungen als Zahl | legt eine Kopie an, zählt nicht | normal | Knopf fehlt | Knopf fehlt |
| blockiert | siehe 3.5 | über den Code möglich, wenn anonym | ohne Wirkung | ohne Wirkung | normal |
| Konto gelöscht | Vorlagen weg | Kopien anderer bleiben, ohne Verweis | entfällt | Bewertung weg, Durchschnitt stimmt neu | Meldung weg wie in P84, eine Zurückstellung bleibt |
| Redaktion | sieht zusätzlich die Prüfliste | normal | darf auch die eigene freigeben, es wird vermerkt | wie Konto | wie Konto |
| unter 16 | wie ohne Konto | nicht möglich | nicht möglich | nicht möglich | nicht möglich |

**Gerät und Netz**

| Lage | Stöbern | Übernehmen | Veröffentlichen | Bewerten | Melden |
|---|---|---|---|---|---|
| App beendet | Liste beginnt oben | Kopie ist da oder nicht, nie halb | Beschreibung und Auswahl sind weg, der Plan nicht | normal | normal |
| Hintergrund, gedreht | Platz in der Liste bleibt | normal | Eingaben bleiben | normal | normal |
| Uhr falsch | ohne Wirkung | ohne Wirkung | ohne Wirkung | ohne Wirkung | ohne Wirkung |
| Speicher voll | ohne Wirkung | Kopie liegt auf dem Server | ohne Wirkung | ohne Wirkung | ohne Wirkung |
| alte Fassung | „Bitte aktualisiere FACT“ | ebenso | ebenso | ebenso | ebenso |
| zweites Gerät | normal | zwei Kopien nur bei zwei Vorgängen | letzte Fassung gilt, `40001` wie beim Plan | letzte Bewertung gilt | „schon gemeldet“ |
| 320 dp, Schrift 3.0 | Filter umbrechen, Sterne stehen auch als Zahl | normal | scrollt | Sterne umbrechen | normal |
| Vorlesen | „4,3 von 5 Sternen, 12 Bewertungen“ | Ergebnis angesagt | Zähler nur an der Grenze | jeder Stern ist ein Knopf mit Namen | normal |
| weniger Bewegung, dunkel | normal | normal | normal | normal | normal |
| kein Netz | „Keine Verbindung“, zuletzt geladene Seite bleibt | „braucht Netz“ | „braucht Netz“, Eingaben bleiben | ebenso | ebenso |
| langsam | erste Seite mit Platzhaltern | Knopf zeigt Fortschritt | ebenso | ebenso | ebenso |
| Antwort verloren | noch einmal lesen | gleiche Kennung, eine Kopie | gleiche Kennung, ein Code | gleich | „schon gemeldet“ |
| abgelehnt, Wartung | Satz mit „Noch einmal“ | Satz mit Grund | Meldung am Feld | Stern springt zurück | Satz |

**Ort:** Die Bibliothek braucht keinen Standort. Ohne ihn, verweigert, ungenau, springend oder gefälscht zeigt sie die
gewählte Stadt. Eine Entfernung zum Start steht nur da, wenn ein guter Standort vorliegt. Für die übrigen Handlungen ist
der Ort ohne Bedeutung.

**Daten und Zeit**

| Lage | Stöbern | Übernehmen | Veröffentlichen | Bewerten | Melden |
|---|---|---|---|---|---|
| keine | „Für Hamburg gibt es noch keine Vorlage“ mit Knopf zum Planen | entfällt | „Du hast noch keinen Plan“ | „Noch keine Bewertung“ | entfällt |
| eine | „1 Vorlage“ | normal | normal | noch kein Durchschnitt | normal |
| sehr viele | Seiten zu 20 | normal | 20 je Konto | normal | 10 am Tag |
| Fakt archiviert | Vorschau zählt nur spielbare Stationen; unter 3 ruht sie | fehlt in der Kopie, mit Satz | Station rot, erst ersetzen | normal | normal |
| Vorlage geändert | nächste Seite zeigt die neue | es gilt, was die Vorschau zeigte; sonst `40001` und neu laden | siehe 3.2 | Bewertungen bleiben | Meldung nennt die Fassung |
| Vorlage weg, während sie offen ist | „Diese Vorlage gibt es nicht mehr“ | ebenso | entfällt | ebenso | ebenso |
| andere Sprache | eigene Überschrift | Hinweis: eigene Fragen bleiben auf Deutsch | Sprache des Plans, sichtbar | normal | normal |
| sehr langer Text, Bild fehlt | gekürzt, Platzhalter | normal | Zähler | normal | normal |
| zweimal zugleich | normal | siehe oben | ein Code | eine Bewertung | eine Meldung |
| falsche Reihenfolge | alte Seite wird verworfen | zurückgezogen gewinnt | freigeben nach dem Zurückziehen geht ins Leere | normal | normal |
| Mitternacht, Zeitzone | ohne Wirkung | ohne Wirkung | 5 Einreichungen in 24 h, gleitend | ohne Wirkung | gleitend |
| viel später | FACT und Beliebtes bleiben oben | Verweis bleibt | keine Frist | Ergebniszeile bleibt, also jederzeit | normal |

**Missbrauch und Ablauf**

| Lage | Stöbern | Übernehmen | Veröffentlichen | Bewerten | Melden |
|---|---|---|---|---|---|
| Coins | gibt es nicht | gibt es nicht | gibt es nicht | gibt es nicht | gibt es nicht |
| veränderte App | wartende Fassungen kommen nie an | Lösungen erst danach | Server entfernt Nachrichten und prüft Grenzen | Server prüft Ergebnis und Verfasserin | Server zählt |
| fremde Kennung | nur was sichtbar ist | ebenso | „nicht gefunden“ | „nicht gefunden“ | „nicht gefunden“ |
| Bewertungen lenken | FACT steht zuerst | zählt Personen | entfällt | braucht je Konto eine gespielte Runde; das hält Mühe, nicht jeden ab | fünf ältere Konten stellen zurück, die Redaktion entscheidet |
| Beleidigung, Privates | geprüft, sonst melden | normal | Titel und Name durch den Filter, Rest sieht die Redaktion | kein Freitext | Freitext sieht nur die Redaktion |
| abgreifen | Seiten zu 20, Lösungen nie | 50 Pläne | normal | normal | normal |
| erstes Mal | ein Satz, was eine Vorlage ist | landet im Editor | Vorschau zeigt, was geteilt wird | Frage erst nach dem Ergebnis, einmal | normal |
| abbrechen | normal | nichts angelegt | nichts veröffentlicht | normal | normal |
| anmelden oder abmelden mittendrin | bleibt | kehrt zur Vorlage zurück | Eingaben weg | kehrt zurück | kehrt zurück |
| Schalter aus | kein Knopf, Codes sagen „nicht verfügbar“ | Pläne bleiben | Vorlagen bleiben auf dem Server | kein Knopf | kein Knopf |

### 3.7 Schnittstelle und Fehler

`RallyLibrary` hat acht Methoden: `search(filter, after)`, `open(id oder code)`, `adopt(id, revision)`,
`publish(plan, settings)`, `withdraw(id)`, `mine()`, `rate(id, stars)`, `report(id, reason, details)`. Die Prüfliste der
Redaktion gehört in einen eigenen Port, damit die App der Spielenden nichts davon weiß.

| Fehler | Server | Was die App sagt |
|---|---|---|
| `TemplateGone` | `P0002 template not found` | „Diese Vorlage gibt es nicht mehr.“ |
| `TemplateChanged` | `40001 template revision conflict` | lädt neu und sagt es |
| `TemplateNotPlayable` | `55000 too few stations` | „Zu viele Stationen gibt es nicht mehr.“ |
| `RatingNotAllowed` | `55000 finished round required` | „Bewerten geht, sobald ihr sie gespielt habt.“ |
| `TemplateLimit`, `ReviewLimit` | `54000` | Zahl und was hilft |
| `PublishBlocked` | `22023`, `detail` je Feld | am Feld |

**Ein Feld für beide Codes.** 5 Zeichen öffnen eine Runde, 6 eine Vorlage. Wer den falschen Code ins falsche Feld tippt, landet
trotzdem richtig.

### 3.8 Tests

Es gibt auch hier einen Vertrag, `libraryContract`, mit derselben Welt wie in 1.11 und einer Attrappe im Speicher.

| Nr. | Gegeben | Wenn | Dann | Naht | Paket |
|---|---|---|---|---|---|
| T149 | 45 Vorlagen, eine kommt zwischen zwei Seiten dazu | blättern | jede genau einmal, keine fehlt außer der neuen | V | R20 |
| T150 | Filter Stadt, Anlass, Dauer 90 mit 99 und 100 min, Wort mit „%“ | suchen | nach 3.1, „%“ ist ein Zeichen | V | R20 |
| T151 | jede Lage aus 3.2 | suchen, Code, übernehmen, als Fremde und Verfasserin | Tabelle 3.2 | V | R20 |
| T152 | Vorlage mit eigenen Fragen | Vorschau, dann übernehmen | keine Lösung, danach im eigenen Plan | V | R20 |
| T153 | 4 Stationen, eine und zwei archiviert | übernehmen | 3 mit Satz, `TemplateNotPlayable` | V | R20 |
| T154 | dieselbe Person übernimmt zweimal, die Verfasserin einmal | | Zähler 1, drei Kopien | V | R20 |
| T155 | Vorlage geändert, während die Vorschau offen ist | übernehmen | `TemplateChanged` | V | R20 |
| T156 | übernommener Plan | Vorlage zurückziehen, Konto löschen | Plan unverändert, Verweis leer | V | R20 |
| T157 | Codes mit 5 und 6 Zeichen im jeweils anderen Feld | eingeben | richtige Seite | D, S | R20 |
| T158 | Plan mit Nachricht, eigener Station, Treffpunkt an der Haustür | veröffentlichen ohne weitere Auswahl | keine davon in der Vorlage | V | R21 |
| T159 | `private_data_cases.json` in jedem Textfeld | prüfen | Treffer mit Station und Art, auch in Antworten, Hinweis, Auflösung, Beschreibung | D | R21 |
| T160 | 3 Stationen, eine davon privat | veröffentlichen | `PublishBlocked` | V | R21 |
| T161 | freigegebene Vorlage | aktualisieren, ablehnen | alte Fassung bleibt die ganze Zeit sichtbar | V | R21 |
| T162 | Runde gespielt, abgebrochen, Gast, Verfasserin, nur 2 Stationen | bewerten | nur die erste darf | V | R21 |
| T163 | 2 und 3 Bewertungen, eine geändert, ein Konto gelöscht | lesen | kein Durchschnitt, Durchschnitt, stimmt | V | R21 |
| T164 | 4 alte und 3 neue Konten melden, dann ein fünftes altes | | bleibt, wird zurückgestellt; FACT-Vorlage bleibt | V | R21, R22 |
| T165 | Lea blockiert, Vorlagen mit Name und anonym | suchen | die mit Name fehlt, die anonyme bleibt | V | R21 |
| T166 | Name im Formular | öffnen | leer, nicht der Name des Kontos | S | R21 |
| T167 | Ende einer Runde aus eigenem Plan, aus Vorlage, „Später“ gewählt | Ergebnis | Teilen, Bewerten, nie wieder gefragt | S, P | R21 |
| T168 | Gast und Konto | jede Tabelle und wartende Fassung direkt lesen | nichts | DB | R22 |
| T169 | keine Rolle, Redaktion | Prüfliste, freigeben, ablehnen ohne Grund | `42501`, geht, abgelehnt | DB | R22 |
| T170 | FACT-Vorlage in zwei Sprachen | lesen als Deutsch und Englisch | je Sprache vollständig | V | R22 |
| T171 | 320 dp, Schrift 3.0, dunkel, Englisch, Vorlesen | jede Seite der Stufe 3 | wie T84 und T85 | S | R20, R21 |

**Nur am Gerät:** Teilen eines Vorlagen-Codes in einen Chat und zurück.

### 3.9 Was die Texte versprechen

| Text im Prototyp | Warum er nicht stimmt | Neu |
|---|---|---|
| „Nach mehreren Meldungen verschwindet die Tour“ | sie geht in die Prüfung | „Wir schauen uns jede Meldung an.“ |
| „Sie steht ab sofort in der Bibliothek“ | erst nach dem Blick der Redaktion (J146) | „Wir sehen sie uns kurz an, dann steht sie in der Bibliothek. Der Code geht sofort.“ |
| „Mit Code oder Link“ | Link hängt an J144 | nur der Code, bis es den Link gibt |
| „Die Lösungen siehst du erst nach dem Übernehmen“ | FACT-Lösungen auch dann nicht | „Die Lösungen eigener Fragen siehst du nach dem Übernehmen.“ |
| „Startet in der Münchner Innenstadt“ | jede Stadt hat eigene | Name der Stadt |
| „jede Organisatorin kann sie übernehmen“ | | „alle mit Konto können sie übernehmen“ |

### 3.10 Selbst gegrillt

- **Produkt: „Wer schaut sich das alles an?“** Eine Liste in der Redaktion, ältere zuerst. Ohne Prüfung bleibt der Code
  nutzbar, niemand wartet also auf uns. Kommt niemand dazu, wächst nur die Liste.
- **Schummler: „Ich übernehme eine Vorlage und lese die Antworten der FACT-Rätsel.“** Sie stehen in keinem Plan.
- **Eltern: „Ich habe aus Versehen unsere Adresse geteilt.“** Zurückziehen wirkt sofort. In schon übernommenen Kopien bleibt
  sie, und das sagt die App vor dem Veröffentlichen.
- **Datenschutz: „Anonym heißt anonym?“** Für andere ja: kein Name, keine Kennung im Stand, kein Rückschluss über das
  Blockieren. Die Redaktion sieht das Konto, der Text sagt es.
- **Dairen: „Zähler und Durchschnitt?“** Aus `rally_adoptions` und `rally_ratings` gerechnet. Bei der erwarteten Menge
  reicht das; ein gespeicherter Zähler käme erst, wenn eine Messung ihn verlangt.
- **Store: „Inhalte von Nutzern?“** Prüfung vor der Liste, Melden, Blockieren, Entfernen durch die Redaktion, dazu eine
  Adresse für Leute ohne Konto.

Eine weitere Runde brachte keine neue Lücke in Stufe 3.
