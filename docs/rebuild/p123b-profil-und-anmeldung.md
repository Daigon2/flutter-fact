# P123, Teil B: Profil, Kiosk, Anmeldung und Start wie im Prototyp

Stand 23.12.2026. Grundlage ist der Vergleich aus P119, die Nummern unten sind
seine. Vorlage war der Oktober-Stand der PWA (`screen-profil.jsx`,
`screen-auth.jsx`).

## Was sich geändert hat

**2, Kopf im Profil.** Oben steht wieder das Farbband mit „Mein Profil“ und dem
Knopf für hell und dunkel. Darunter liegt der dunkelblaue Pass mit Figur, Name,
Titel, vier Zahlen und dem Level samt Balken. Ein Tipp auf das Level öffnet
„Alle Level“. Die Lesesträhne ist eine eigene Karte. Gäste sehen dazwischen den
Kasten „Mit Konto geht noch mehr“.

Die vier Zahlen:

| Zahl | Woher |
|---|---|
| Fakten | gesammelte Fakten, wie bisher |
| Erstellt | Zahl der Einträge in „Meine Geschichten“ |
| Medaillen | verdiente Medaillen, wie im Kiosk und auf der Medaillenseite |
| Coins | Kontostand, wie bisher |

„Erstellt“ zählt im Prototyp die Fakten, die auf dem Gerät liegen. So etwas
gibt es in der App nicht. Am nächsten kommt die Zahl der eigenen Geschichten,
ein Gast hat 0. Ist eine Zahl unbekannt, steht dort ein Strich, und der Satz
aus P117 sagt, warum.

**6, kleine Schrift.** Auf Start, Anmeldung, Registrierung, „Neues Passwort“
und im Profil ist nichts mehr kleiner als 11 Pixel. Beschriftungen haben jetzt
11, Eingaben 16, der Text an den Kästchen 14. Für die vier Seiten vor der
Anmeldung prüft das ein Test.

**7, Registrieren und Anmelden.** Der Balken „Schritt 1 von 2“ und die grauen
Knöpfe für Apple und Google sind weg. „Noch kein Konto?“ steht direkt unter dem
Knopf. Keine offene Entscheidung verlangt die beiden Knöpfe. Wer sie später
braucht, stellt `AuthOAuthSection.offered` um, dann erscheinen sie auf beiden
Seiten. Eine Funktion dahinter gibt es weiterhin nicht. Die Meldung, die ins
Bild scrollt (P115), „Mail noch einmal senden“ (P117) und das Kästchen fürs
Alter (J82) sind geblieben.

**14, Einstellungen.** Der Benutzername steht zuerst und wird nur angezeigt.
Die Auswahlknöpfe haben Zeichen, Hell ist schwarz und Dunkel gold. Neben
„Avatar“ zeigt ein Punkt die Farbe des getragenen T-Shirts.

**15, Kiosk-Zeile.** Gelber Verlauf, goldener Rand, goldenes Zeichen.

**16, Bühne im Kiosk.** Sie ist 290 statt 150 Pixel hoch, mit Schein und
Schatten unter den Füßen. Im Kaufblatt steht dieselbe Bühne in klein (180 mal
220).

**E-350.** „Du hast 1 Coin.“, „Dir fehlt noch 1 Coin.“ und die Ansage für den
Screenreader kennen jetzt die Einzahl, auf Deutsch und auf Englisch.

**18, Sprachkarten.** „App auf Deutsch“ und „App in English“ in 12 Pixeln.

**23, Hintergrund.** Er läuft auf Start, Anmeldung, Registrierung und „Neues
Passwort“ hinter Status- und Gestenleiste durch. Der Inhalt bleibt darunter
stehen, wo er war.

**Bewegung.** Die Flamme an der Lesesträhne schwebt, der Levelbalken füllt sich
in 0,5 Sekunden, das Häkchen blendet in 0,15 Sekunden ein. Mit „Bewegung
reduzieren“ steht alles still.

## Was anders bleibt als im Prototyp

- **Gold im Kopfband** beginnt erst hinter der Schrift. Weiß auf Gold misst
  1,6 : 1 und ist nicht zu lesen (J47). Auf dem Rot sind es 4,6 : 1.
- **Keine Passnummer** (J52).
- **Der Text im Gastkasten** ist ein eigener. Der Prototyp verspricht
  gemeinsames Spielen und Kommentare, beides gibt es in der ersten Version
  nicht (E-365).
- **Die Flamme** schwebt zweimal und bleibt dann stehen. Im Prototyp läuft sie
  endlos. Was länger als fünf Sekunden läuft, müsste man anhalten können.
- **Medaillen und Rangliste** zeigen rechts keine Zahl. Für den eigenen Platz
  wäre bei jedem Öffnen des Profils eine Abfrage mehr nötig (J133).
- **Die Heimatstadt** bleibt eine Liste statt eines freien Felds (J21).
- **Der Benutzername** ist nicht vorbelegt. Er lässt sich später nicht mehr
  ändern, ein zufälliger Name bliebe also für immer stehen.
- **Knöpfe und Felder** nehmen 48 statt 44 Pixel an (J46).
- **Die Kachel „Hier weiß ich was“** hat ihr Aussehen aus P107 behalten.

## Neue Funde

| Nr. | Fund | Stand |
|---|---|---|
| E-365 | Der Gastkasten der PWA verspricht gemeinsames Spielen und Kommentare. | eigener Text, bitte gegenlesen |
| E-366 | Die Kopfzeile der Registrierung lief bei doppelter Schrift auf 320 Pixeln um 20 Pixel über. | behoben |
| E-367 | Häkchen und Fehler am Benutzernamen waren auf dem hellen Feld nicht lesbar (1,9 und 3,6 : 1), in der PWA ebenso. | behoben |
| E-368 | Bei großer Schrift oder auf 320 Pixeln brachen Wörter mittendrin: „Deuts / ch“, „Kios / k“, „Datenschutzerklärung“, „Leaderboard“. | behoben |
| E-369 | Die Zeichen in den Ballons der Startseite wuchsen mit der Systemschrift und wurden abgeschnitten. | behoben |

## Fragen an Janek

- **J132:** „Erstellt“ zählt alle eigenen Geschichten, auch Entwürfe und
  solche, die noch geprüft werden. Oder nur die veröffentlichten? Empfehlung:
  alle, dann stimmt die Zahl mit „Meine Geschichten“ überein.
- **J133:** Soll neben „Rangliste“ der eigene Platz (#12) stehen und neben
  „Medaillen“ die Zahl (1 / 7), wie im Prototyp? Empfehlung: Medaillen ja, die Zahl ist schon
  da. Rangliste erst, wenn jemand sie vermisst.

## Nicht geprüft

- Kein Lauf auf Emulator oder Handy. Angesehen sind Bilder aus den Tests mit
  den echten Schriften: hell, dunkel, Englisch, doppelte Schrift, 320 Pixel.
- Die 3D-Figur auf der höheren Bühne. In den Tests steht dort ein Platzhalter.
- „Erstellt“ lädt beim Öffnen des Profils die Liste der eigenen Geschichten.
  Die Abfrage gab es schon, wie lange sie mit vielen Einträgen dauert, ist nicht
  gemessen.
- Bewegungen sind im Test gemessen, nicht als Film angesehen.
