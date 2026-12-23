# P118: Funde aus dem Durchlauf im Creator, im Reisebuch und auf den Karten

Stand: 23.12.2026. Die Funde stammen aus `p115-durchlauf-emulator.md` und `p116-kleine-funde.md`.

## Kurz gesagt

Wer im Creator einen Ort sucht und dann doch die Karte antippt, bekommt den Knopf „Diesen Ort
nehmen“ zurück. „Meine Geschichten“ lädt nach, sobald das Reisebuch aufgeht, und zeigt von jeder
Geschichte nur die neueste Fassung. Auf dem Buchdeckel fehlt die leere Kachel „seit“. Neben „Ohne
Namen“ steht jetzt, warum der Name fehlt, und ein verworfener Entwurf bleibt nicht mehr beim Server
liegen, nur weil eine Antwort verloren ging.

Dazu kommen die kleinen Dinge aus P115 und der Knopf ⓘ, der auf jeder Karte halb abgeschnitten war.

Am Server, an den Regeln und an den Belohnungen hat sich nichts geändert. Auf einem Gerät ist noch
nichts davon gelaufen, was dort anzusehen ist, steht am Ende.

| Fund | Ergebnis |
|---|---|
| E-332 | behoben |
| E-333 | behoben |
| E-334 | behoben |
| E-335 / J114 | gebaut: die Kachel fehlt |
| J118 | gebaut: ein Satz neben „Ohne Namen“ |
| E-345 | behoben, mit einer Nebenwirkung (J123) |
| E-337 | sechs Punkte und die Zahl im Kopf behoben, die Medaillen des Gastes sind kein Fehler |
| E-248 | behoben, am Gerät zu prüfen |
| E-346, E-347 | neu, offen |

## E-332 Tipp auf die Karte schließt die Suche

Solange das Suchfeld aktiv war, fehlte „Diesen Ort nehmen“, auch wenn man die Karte schon verschob.
Jetzt schließt jede Berührung der Karte die Suche samt Tastatur und leert das Feld. Die Karte
bekommt die Berührung trotzdem, ein Tipp wählt also gleich die Stelle. Auch die Schritte, mit denen
ein Vorleser die Karte bewegt, schließen die Suche.

Fährt die Karte von selbst, etwa weil die Ortung spät antwortet, bleibt die Suche offen. Dann tippt
gerade jemand.

Getestet: Tipp, Schieben, leeres Feld mit offener Tastatur, Vorleser, die späte Ortung und ein Tipp
in die Vorschlagsliste.

## E-333 „Meine Geschichten“ lädt nach

Die Liste lud nur beim Start und nach dem Abschicken. Eine Freigabe stand deshalb lange als „Wird
geprüft“ da. Neu geladen wird jetzt an drei Stellen:

- Das Reisebuch geht auf, man kommt von einer anderen Seite zurück, oder die App kommt wieder nach
  vorn. Eine Liste gilt 15 Sekunden als frisch, damit Hin- und Hertippen nicht jedes Mal fragt.
- Jemand öffnet eine Geschichte, und dort steht ein anderer Stand als in der Liste. Verglichen wird
  einmal je geöffneter Seite, eine Schleife kann so nicht entstehen.
- Die Liste weiß mehr als die Hauptkarte: Dann lädt auch die Karte einmal nach, der blasse Ballon
  verschwindet, und der Kontostand holt die Coins.

Bis die neue Liste da ist, bleibt die alte stehen, auch ohne Netz. Es flackert also nichts.

Getestet: das Aufgehen im Widget mit angehaltener Antwort, zwanzig schnelle Wechsel, ein
gescheitertes Laden, der Gast, und dass eine unveränderte Liste nichts weiter auslöst.

## E-334 Nur die neueste Fassung

Der Server nennt zu einer zurückgegebenen Geschichte die jüngste Überarbeitung, die nicht
zurückgezogen ist (`revised_by`, Migration `20261223100000_story_revisions.sql`). Die Liste zeigte
beide als eigene Zeilen.

| Die neue Fassung ist | In der Liste steht |
|---|---|
| ein Entwurf | der Entwurf, mit „Weiterschreiben“ und „Löschen“ |
| bei der Redaktion oder freigegeben | die neue |
| wieder zurückgegeben | die neue, mit „Überarbeiten“ |
| zurückgezogen oder gelöscht | die alte, wieder mit „Überarbeiten“ |
| dem Server bekannt, aber noch nicht in der geladenen Liste | die alte, mit „Neuere Fassung ansehen“ |

Der letzte Fall dauert nur bis zum nächsten Laden. Ohne ihn wäre die Geschichte so lange ganz weg.
Über mehrere Runden bleibt ebenfalls nur die letzte Fassung übrig. Die alten sind nicht gelöscht, nur
nicht mehr aufgeführt.

Getestet: jeder Fall der Tabelle, dazu drei Fassungen hintereinander. Zwei ältere Tests verlangten
das alte Verhalten und sind angepasst.

## E-335 und J114: die Kachel „seit“

Auf dem Buchdeckel stand unter „seit“ nur ein Strich, denn ein Datum gibt es noch nicht. Die Kachel
fehlt jetzt. Die beiden übrigen Zahlen sind größer und stehen weiter auseinander, damit die Reihe
nicht nach einer Lücke aussieht. Die Texte `wallet.statSince` und `wallet.statSincePlaceholder`
bleiben für später im Bestand.

## J118: warum der Name fehlt

Ist der Benutzername gesperrt, steht unter „Ohne Namen“: „Dein Benutzername ist nicht mehr erlaubt,
deshalb steht er hier nicht.“ Englisch: „Your username is no longer allowed, so it isn’t shown here.“
Wer den Schalter ausmacht, sieht den Satz nicht mehr, denn dann fehlt der Name aus eigenem Willen.

## E-345 Verworfener Entwurf ohne Antwort

Ging die Antwort auf das erste Speichern verloren, kannte die App die Nummer des Entwurfs nicht und
konnte ihn beim Verwerfen nicht zurückziehen. Jetzt merkt sie sich am Gerät die Kennung des Aufrufs
und den Inhalt. Mit derselben Kennung schickt sie das Speichern noch einmal, der Server legt dabei
nichts Zweites an und nennt die Nummer. Danach zieht sie den Entwurf zurück, auf demselben Weg wie
seit P110.

- **Ohne Netz** bleibt der Eintrag liegen, auch über einen Neustart. Das nächste geglückte Laden der
  eigenen Geschichten holt es nach.
- **Kontowechsel:** Der Eintrag gehört zum Konto. Abmelden löscht ihn, weil der Text darin steht. Was
  dann noch offen ist, steht wie bisher als „Nicht abgeschickt“ in der Liste.
- **Weiterschreiben:** Wer genau diesen Entwurf aus der Liste fortsetzt, hier oder auf einem anderen
  Gerät, behält ihn.
- **Abgelehnt:** Will der Server das alte Speichern nicht, liegt dort nichts, und der Eintrag geht weg.

**Nebenwirkung.** Kam das erste Speichern nie an, legt die Wiederholung den Entwurf an und zieht ihn
gleich wieder zurück. Anders lässt sich nicht herausfinden, ob dort einer liegt. Der Text geht also
noch einmal an den Server, obwohl er verworfen ist. Die Person hatte dafür schon einmal auf
„Abschicken“ getippt, und die Redaktion bekommt ihn nicht zu sehen. Siehe J123.

Getestet: jeder Punkt oben, dazu ein gescheitertes Zurückziehen und dass eine verworfene Überarbeitung
die nächste nicht aufhält.

## E-337 Kleine Dinge

**Schwierigkeit der Jagd.** Die Pause zeigte „Difficulty: easy“, gewählt hatte man „Visitor“. Jetzt
stehen dort die Namen aus der Auswahl, auf Deutsch „Besucher“, „Entdecker“ und „Urgestein“.

**„▶Stop 1“.** Das Dreieck war ein Schriftzeichen, das Android als breites Emoji zeichnet. Alle fünf
Zeichen der Stationsliste sind jetzt Bilder mit festem Abstand.

**„№ 7“ am Regalbrett.** Das Brett lag neun Pixel hoch vor den Büchern statt darunter. In der
Quelle ist es unter ihnen, mit einer kleinen Lücke. Hier stehen die Bücher jetzt auf dem Brett.

**„GÖTTING…“.** Ein langer Name wird auf dem Buchrücken kleiner statt gekürzt. Buch, Leerplatz und
Schrift wachsen gemeinsam bis zum Anderthalbfachen, mehr passt bei vier Bänden nebeneinander nicht.
Bei der größten Schrift lief auf 320 Pixeln außerdem die Zeile über dem Regal aus dem Bild. Sie
bricht jetzt um.

**„263 M“.** Die Handlung auf der Ballonkarte steht in Großbuchstaben, die Einheit bleibt klein:
„263 m · WEG ZEIGEN“. Die anderen großgeschriebenen Texte der App enthalten keine Entfernung.

**Funde des Gastes und Medaillen.** Kein Fehler der App. Medaillen vergibt der Server, und der kennt
einen Gast nicht. Das Profil zählt dagegen, was am Gerät liegt. Unter „Medaillen“ steht für Gäste
schon der Satz dazu. Nach dem Anmelden gehen die Funde hoch, dann zählen sie auch dort.

**Melden als Gast.** Der Hinweis hatte nur „Schließen“. Jetzt steht dort „Anmelden“ und führt nach
der Anmeldung zurück. Das gilt für die Akte, das Reisebuch und die Spielerkarte.

**Zahl im Kopf des Reisebuchs.** Nach dem Blockieren eines Autors fehlte dessen Geschichte im Band,
der Kopf zählte sie aber weiter. Er zählt jetzt nur Funde, die das Reisebuch noch kennt. Die
Kennung bleibt gesammelt: Hebt man den Block auf, ist die Geschichte wieder da. Geändert ist nur der
Provider.

„→ look“ ist Inhalt und bleibt.

## E-248 Der Knopf ⓘ auf den Karten

Die Kartenbibliothek zeichnet ihn selbst, und abschalten lässt er sich nicht. Bisher lag er halb unter
der Tab-Leiste. Es gibt in der App zwei Karten:

- **Hauptkarte:** unten rechts über der Tab-Leiste, neben dem Text des Nachweises. Der lässt ihm Platz
  und passt auf 390 Pixeln weiter in eine Zeile. Wächst die Leiste mit der Schrift, gehen beide mit.
- **Creator:** oben rechts unter der Suchleiste. Unten verdeckte ihn die Karte mit „Diesen Ort
  nehmen“. Nur während jemand sucht, liegen die Vorschläge darüber.

Getestet ist, welche Abstände die App übergibt und dass an diesen Stellen nichts von ihr liegt. Den
Knopf selbst zeichnet nur ein echtes Gerät.

## Neue Funde

**E-346, Schwere 1, offen:** Auf dem Buchdeckel steht „‹ Mein Reisebuch“ fest über dem Inhalt. Blättert
man bei der größten Schrift, liegt es auf anderen Texten.

**E-347, Schwere 1, offen:** In der Pause der Jagd bricht „STATIONEN“ in der Kachel bei der größten
Schrift mitten im Wort um.

## Frage an Janek

**J123: Darf ein verworfener Text noch einmal an den Server gehen, damit der Entwurf dort sicher
verschwindet?** Gebaut ist: ja. Es betrifft nur Entwürfe, die schon einmal abgeschickt werden
sollten und deren Antwort fehlt. Ohne das bliebe der Entwurf in der Liste stehen, und man müsste ihn
von Hand löschen. Empfehlung: so lassen.

## Am Gerät ansehen

- Der Knopf ⓘ auf beiden Karten: ganz zu sehen, und ein Tipp öffnet den Nachweis. Auf dem iPhone
  rechnet die Bibliothek vermutlich den sicheren Rand noch dazu, dann sitzt er etwas höher oder im
  Creator etwas tiefer.
- Im Creator suchen, dann die Karte antippen und schieben. Der Test kennt nur eine nachgestellte
  Karte.
- Das Buchregal bei der größten Schrift.
- Als Gast eine Geschichte melden, anmelden und zurückkommen.

## Bilder

Der Kontaktbogen ist aus Tests gerendert, nicht vom Gerät. Dort fehlen Emojis und das Zeichen „№“,
sie erscheinen als leere Kästchen. Der Knopf ⓘ ist auf den Bildern vom Kartenrand nachgezeichnet.
