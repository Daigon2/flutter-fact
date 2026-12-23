# P120 Überall „Coins“ und die letzten Umbrüche

Stand 23.12.2026. Janek hat J113 am selben Tag entschieden: Auf Deutsch heißt die Währung
überall „Coins“. Dazu kommen vier Stellen, an denen bei der größten Schrift Wörter zerbrachen,
übereinanderlagen oder abgeschnitten waren.

| Fund | Ergebnis |
|---|---|
| J113, E-339 „Münzen“ und „Coins“ gemischt | behoben |
| E-341 „Reisebuch“ in der Leiste unten | behoben |
| E-346 „‹ Mein Reisebuch“ auf anderem Text | behoben |
| E-347 „STATIONEN“ in der Pause der Jagd | behoben |
| „WEG ZEI…“ auf der Ballonkarte (Bilder aus P118) | behoben |
| E-348 bis E-350 | neu, offen |
| J124 | neu, offen |

## Geänderte Wortlaute

| Wo | Alt | Neu |
|---|---|---|
| Konto löschen | … gemerkte Fakten, **Münzen**, Level, Medaillen … | … gemerkte Fakten, **Coins**, Level, Medaillen … |
| Rätsel, unter dem Tipp-Knopf | Jeder Tipp senkt deine Belohnung um 3 **Münzen**. | Jeder Tipp senkt deine Belohnung um 3 **Coins**. |
| Creator, Vorschau, ab 2 | 50 **Münzen**, wenn jemand aus der Redaktion deine Geschichte freigibt. Für selbst freigegebene gibt es keine. | 50 **Coins**, wenn … gibt es keine. |
| Creator, Vorschau, genau 1 | 1 **Münze**, wenn … Für selbst freigegebene gibt es **keine**. | 1 **Coin**, wenn … Für selbst freigegebene gibt es **keinen**. |
| Nach dem Sammeln, sechs Meldungen (Uhrzeit, Entfernung, Standort, Fakt, Konto, Netz) | Für diesen Fund gab es keine **Münzen**, weil … | Für diesen Fund gab es keine **Coins**, weil … |
| Fakt schon gesammelt | … **Münzen** gibt es dafür nur beim ersten Mal. | … **Coins** gibt es dafür nur beim ersten Mal. |

Alle elf Schlüssel stehen in `app_strings_supplement.dart`, der Datei für eigene Texte. Die
erzeugten Texte blieben unberührt. Auf Englisch stand schon überall „coins“.

**Fünf Texte bleiben, weil sie niemand sieht.** Die Texte aus dem Prototyp enthalten „Münze“
noch in fünf Sätzen der Rallye (`rally.play.end.…`). Die App hat keine Rallye. Von Hand ändern
darf man die erzeugte Datei nicht, und die Ergänzung kann einen Text des Prototyps nicht
ersetzen. Kommt die Rallye, braucht sie dafür eigene Schlüssel.

**Echte Münzen bleiben Münzen**, etwa die im Trevi-Brunnen (Intro von Rom).

**Vom Server kommt nichts.** In den Migrationen steht das Wort nur in Kommentaren, in Functions
und Mailvorlagen gar nicht.

**Der Wächter** steht in `i18n_scan_test.dart`. Er wird rot, sobald ein deutscher Text der App
„Münze“ enthält, auch in Zusammensetzungen und als „Muenze“, oder wenn Code einen der fünf
Rallye-Texte benutzt.

## Die Umbrüche

Bei normaler Schrift sieht alles aus wie vorher. Neun Bilder auf 390 Pixeln (Pause mit Leiste,
Ballonkarte und Buchdeckel, jeweils hell, dunkel und englisch) sind vorher und nachher Bildpunkt
für Bildpunkt gleich.

**Leiste unten (E-341).** Eine Spalte ist auf 390 Pixeln 88 Pixel breit, „Reisebuch“ ist bei
doppelter Schrift breiter. Die vier Wörter wachsen jetzt gemeinsam, aber nur so weit, bis das
längste passt. Statt 22 sind das 16,9 auf 390 Pixeln und 13,3 auf 320, normal sind 11. Auf
Englisch bleibt es auf 390 Pixeln bei der vollen Größe, „Travel Book“ bricht zwischen den Wörtern.

**Buchdeckel (E-346).** „‹ Mein Reisebuch“ blättert jetzt mit, wie im Prototyp. Vorher stand es
fest über dem Inhalt. Wer nach unten geblättert hat, blättert zum Zurückgehen hoch oder nimmt die
Zurück-Geste. Das gilt auch bei normaler Schrift auf kleinen Handys, auf denen der Deckel rollt.

**Pause der Jagd (E-347).** Passt ein Wort nicht in die halbe Breite, stehen die zwei Kacheln
untereinander. Die Schrift bleibt so groß wie eingestellt.

**Ballonkarte.** Der Knopf bricht in eine zweite Zeile um, statt zu enden: „263 m · WEG / ZEIGEN“.
Seine Ecken sind dann etwas weniger rund, sonst schnitten sie in die Buchstaben.

Geprüft bis zum 2,3-Fachen. So groß wird die Schrift, wenn das Handy auf 200 % steht und im Profil
zusätzlich „Groß“ gewählt ist.

## Neue Funde

**E-348, Schwere 3, offen:** Auf 320 Pixeln brechen bei der größten Schrift noch zwei große
Überschriften mitten im Wort: „Schnitzeljagd“ in der Pause und der Stadtname auf dem Buchdeckel
(„Münch / en“). Für Überschriften gibt es im Stadt-Intro schon ein Bauteil, das das verhindert.

**E-349, Schwere 3, offen:** Weitere Reste bei der größten Schrift. Auf dem Buchdeckel verdeckt das
rote Schild „FACT REISEFÜHRER“ einen Teil von „Tippen zum Aufschlagen“. Auf 320 Pixeln ist dieser
Hinweis beim 2,3-Fachen links abgeschnitten. Auf der Ballonkarte endet der Satz nach zwei Zeilen
(„erfährst du erst vor …“), so gibt es der Prototyp vor. Außerdem ist „‹ Mein Reisebuch“ bei
normaler Schrift nur 28 Pixel hoch zu treffen, im Prototyp sind es 44.

**E-350, Schwere 3, offen:** Im Kiosk steht bei genau einem Coin „Du hast 1 Coins.“, auf Englisch
„You have 1 coins.“. Die Texte kommen aus dem Prototyp, der hier keine Einzahl kennt. Mit eigenen
Schlüsseln ist das schnell behoben.

## Frage an Janek

**J124: Sollen auch die Rechtstexte und der Store-Eintrag „Coins“ sagen?** In der App steht jetzt
überall „Coins“. Auf Deutsch steht „Münzen“ noch in den Entwürfen für die Website (Datenschutz,
Nutzungsbedingungen, Konto löschen, Hilfe, alle unter `docs/legal/`) und im Eintrag für Google Play
(`docs/store/`). Empfehlung: ja, vor der rechtlichen Prüfung, damit nur eine Fassung geprüft wird.

## Tests

Zuerst rot gesehen: der Wächter, die geänderten Wortlaute in Creator und Rätsel, die Leiste (neun
Fälle), der Buchdeckel (320 Pixel, doppelte Schrift), die Kachel (320 Pixel, 2,3-fach) und der Knopf
der Ballonkarte. Von Anfang an grün waren die Tests, die das Aussehen bei normaler Schrift
festhalten, und die Größen, bei denen es schon vorher passte. Für die Meldungen nach dem Sammeln und
den Satz beim Löschen gibt es keinen eigenen Test, die deckt der Wächter ab.

## Nicht geprüft

- Ein echtes Handy und der Emulator, der war für P119 reserviert.
- Emojis: Die Testumgebung zeichnet sie auf den Bildern als leere Kästchen.
