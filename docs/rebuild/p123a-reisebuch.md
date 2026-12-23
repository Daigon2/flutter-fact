# P123, Teil A: das Reisebuch wie im Oktober-Prototyp

Stand 23.12.2026. Regal, Buchdeckel, Inhaltsverzeichnis und Lesemodus folgen jetzt dem
aktuellen Prototyp (`02_Frontend/app/screen-wallet.jsx`).

## Was sich ändert

| Nr. | Wo | Jetzt |
|---|---|---|
| 1 | Buchdeckel | Bild 44 Prozent hoch, darunter Name, Zahlen und ein großer Knopf „Buch aufschlagen“. Das rote Schild „FACT Reiseführer“ und die Pille „Tippen zum Aufschlagen“ sind weg. Der Deckel läuft bis unter die Statusleiste. |
| 5 | Inhaltsverzeichnis | Die Überschrift ist im dunklen Theme lesbar. Vorher maß sie 1,0 bis 2,4 zu 1. |
| 6 | Kleine Schrift | Im Reisebuch ist nichts mehr kleiner als 11 Pixel. |
| 10 | Regal | So viele Reihen wie nötig, mindestens eine. Vorher waren es immer zwei. |
| 11 | Regal | Im Regal stehen nur Städte, in denen schon etwas gesammelt ist. Alle anderen liegen unter „N weitere Städte entdecken“ zum Aufklappen. |
| 12 | Regal und Deckel | „Weiterlesen“ öffnet die zuletzt gelesene Seite an der Stelle, an der man aufgehört hat (E-80). Zurück führt dorthin, wo man getippt hat. |
| 13 | Lesemodus | Füllt den Bildschirm, die Reiter unten sind weg (E-82). Schriftgrößen wie im Prototyp, der Titel ist im dunklen Theme im hellen Ton der Stadt. |
| 21 | Verschlossene Kapitel | Nennen ihren Namen und wie viele Geschichten warten, mit gestricheltem Rand statt blass. |
| 22 | Rote Knöpfe | Verlauf statt einer Farbe. |
| J130 | Blättern | Geht durch das ganze Buch: Kapitel nach Kapitel, darin das zuerst Gesammelte vorn. „Weiterlesen“, „Gemerkt“ und jedes Kapitel öffnen dieselbe Folge, und „S. 3“ im Inhaltsverzeichnis ist auch im Lesemodus Seite 3. |
| J131 | Lesemodus | Hat eine Geschichte ein Bild, steht es gerahmt unter dem ersten Absatz, darunter Beschreibung, Urheber und Lizenz. Ein Tipp zeigt es groß. Ohne Bild oder ohne Netz sieht die Seite aus wie bisher. |

**Bilder zu Geschichten gibt es heute noch keine.** Die Datenbank hat Tabellen dafür, die App
bekommt aus der Ansicht `facts` aber keine Bildadressen (E-268). Bis dahin ändert sich im
Lesemodus nichts Sichtbares.

**Wer noch nichts gesammelt hat,** sieht im Regal das Buch der Stadt, die die Karte gerade zeigt.
Die Zahl der Städte im Kopf zählt jetzt ebenfalls nur besuchte Städte.

**Die gemerkte Lesestelle** liegt nur auf dem Handy, je Konto. Beim Abmelden und beim Löschen des
Kontos verschwindet sie.

**Die Zurück-Taste** geht weiter Stufe für Stufe: Seite, Inhaltsverzeichnis, Deckel, Regal, Karte.
Mit dem ersten Schritt sind auch die Reiter wieder da.

**Große Schrift.** Bis zum Dreifachen bricht auf 320 Pixeln kein Wort mehr in der Mitte, und nichts
liegt übereinander (E-348). Reicht der Platz nicht, wird die Schrift dort etwas kleiner. Im
Lesemodus rutscht die Kategorie dann in eine zweite Zeile, und die Seitenzahl steht über den
Knöpfen. Geprüft ist das Regal bis zum 2,3-Fachen. „‹ Mein Reisebuch“ ist jetzt 48 Pixel hoch zu treffen
(E-349), ebenso die anderen Zurück-Knöpfe und das Blättern.

## Was anders bleibt als im Prototyp

- Der rote Verlauf und die Kopfkarte sind dunkler, und die Zahlen darin weiß statt gelb. Weiß auf
  dem hellen Orange des Prototyps misst nur 2,8 zu 1 (J45, J47).
- Das Stadtsiegel bleibt auf dem Deckel (J54), die Kachel „Seit“ bleibt weg (J114).
- „Vorherige“ auf der ersten Seite ist im Prototyp weiß auf hellem Papier und dort nicht zu sehen.
  Hier ist die Schrift dunkel und blass.
- Die Bandnummer auf dem Buchrücken hat 11 statt 9 Pixel.
- Die Initiale steht in der ersten Zeile, der Text läuft nicht um sie herum. Der Text ist
  linksbündig, nicht im Blocksatz.
- Unter dem Bild steht auch die Lizenz, im Prototyp nur der Urheber.
- Lädt das große Bild nicht, bleibt die kleine Fassung stehen. Der Schließen-Knopf ist dunkel
  hinterlegt, damit er auf hellen Bildern zu sehen ist.
- Die Frage an Claude fehlt, sie kommt nach Version 1.
- „Hier mehr erfahren“ fehlt. Die Akte nennt ihre Quellen auch nur als Text und öffnet keine.
  Einen Browser öffnen kann die App seit P72. Es fehlt die Adresse: Sie steht in
  `app.fact_sources.url`, die Ansicht `facts` liefert nur den Anzeigetext der Quelle.

## Funde

| Nr. | Fund | Stand |
|---|---|---|
| E-360 | Lesemodus bei großer Schrift: Die Fußleiste lief auf 320 Pixeln 73 Pixel über den Rand, von der Kategorie blieb „§ …“. | behoben |
| E-361 | Bei großer Schrift zerbrachen „Geschicht/en“ und „Städte/n“ in der Kopfkarte und „Münche/n“ im Inhaltsverzeichnis, die Kopfkarte schon ab doppelter Schrift auf 390 Pixeln. | behoben |
| E-362 | Die Prüfung des Inhaltsverzeichnisses im dunklen Theme maß die hellen Farben. Das Theme wechselt über 200 ms, der Test ging nur ein Bild weiter. Deshalb blieb Nr. 5 unbemerkt. Andere Tests können dasselbe Muster haben. | hier behoben, anderswo nicht gesucht |
| E-363 | Die nächste Seite im Lesemodus begann dort, wo die vorige verschoben war, also mitten im Text. | behoben |
| E-364 | Der Prototyp blättert durch die ganze Stadt, Kapitel nach Kapitel, darin nach Sammelzeit. Die App blieb im geöffneten Kapitel und ging nach Nummer. „S. 3“ im Inhaltsverzeichnis hieß im Lesemodus „S. 1“. | behoben |

## Entschieden

- **J130:** Das Blättern geht am Ende eines Kapitels ins nächste weiter, wie im Prototyp.
- **J131:** Der Lesemodus zeigt das Bild zur Geschichte mit Nachweis.

## Nicht geprüft

- Emulator und echtes Gerät. Die Bilder stammen aus Tests mit den echten Schriften.
- Das Zeichen „№“ auf dem Buchrücken fehlt in den Testbildern, weil die Schrift es nicht enthält.
  Auf dem Gerät springt normalerweise die Systemschrift ein. Das gehört auf dem Handy angesehen.
- Ein echtes Bild aus dem Netz. Die Tests legen Bilder in den Zwischenspeicher, und vom Prototyp
  gibt es keine Aufnahme mit Bild. Maße und Farben stammen aus seinem Code.
- Vor den ersten Bildern offen (E-268): ein Link zu Fundstelle und Lizenz, und die Herkunft der
  Bilder in der Datenschutzerklärung.
- Mehr als zwölf Städte im Regal und sehr lange Texte im Lesemodus auf langsamen Geräten.
