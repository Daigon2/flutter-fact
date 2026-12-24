# P134 Geschichte des Tages als Kreis

Stand 24.12.2026. Entscheidung E12 (Janek), zu sehen in derselben freigegebenen Skizze wie P133:
https://claude.ai/artifact/CpvcFqfUN8c24dzHitU9vR (nur für Janek sichtbar).

**Warum:** Der goldene Ballon an der Figur war mal da und mal nicht. Das hat die ersten Tester irritiert.
**Jetzt:** ein goldener Kreis an einem festen Platz auf der Karte, immer antippbar.

## Aussehen

| | Ungelesen | Gelesen |
|---|---|---|
| Größe | 60 dp, weißer Ring 4 dp | 46 dp, weißer Ring 3 dp, Tippfläche 48 |
| Farbe | Gold aus der App | blasses Gold `#F4E9CB`, Schrift `#6E5B30` |
| Inhalt | Tag und Monat, „24“ über „Dez“ | nur der Tag |

Tag und Monat kommen vom Daily-Tag des Servers (`MapDailyInvite.day`), sonst von `mapDailyBubbleDay`. Der Rand rechts ist 18 dp, der
gelesene Kreis bleibt auf derselben Mitte. Die Zahl wächst bis Schriftgröße 1,3 mit, danach passt sie nicht mehr hinein. Vorgelesen
wird „Geschichte des Tages, 24. Dezember“ und „gelesen“.

## Platz

Rechts unten, über der Pille mit der Entfernung (`FactNextPill`), Abstand 12 dp. Er steht dort auch, wenn die Pille fehlt. Liegt
unten eine Karte (Geschichte, Tagesgeschichte, Hinweis), rückt er in 200 ms über ihre Oberkante. Ihre Höhe wird gemessen,
nicht geschätzt. Reicht der Platz bis zur rechten Knopfspalte oben nicht, weicht er so lange, bis die Karte zu ist.

## Wann er da ist

| Lage | Kreis |
|---|---|
| ungelesen, gelesen, alles gelesen | da. Alles gelesen: Tippen öffnet, was `openDaily` heute auch öffnet |
| erster Start, Tutorial vorbei | **da**. Die Regel „erst ab dem zweiten Start“ entfällt (`dailyBalloonEligible` prüft nur noch den Schalter) |
| Tutorial läuft | weg |
| Schnitzeljagd, Rallye, Rundgang unterwegs oder beim Planen | weg |
| Schalter im Profil aus | weg |
| Feed lädt, scheitert oder ist leer | weg, kommt ohne Ruck dazu |
| kein Standort, App nach drei Stunden wieder offen, 500 m gelaufen | da, nichts ändert sich |
| Mitternacht in der offenen App | neuer Tag, wieder groß, sobald der Feed neu geladen ist |
| Gast, abgemeldet, anderes Konto | da, gelesen gilt je Konto wie heute |

## Was wegfällt und was bleibt

- **Weg:** `MapDailyBalloon`, der Moment (`mapDailyBreak`, `mapDailyIsReturn`, der Anker und seine Meterregeln) und
  `mapDailyHuntHides`. Vorher prüfen, dass `mapDailyWalkAwayMeters` für die Karte unten erhalten bleibt.
- **Bleibt:** die Karte unten (`showsDailyCard`, `keepsDailyCard`), „Für heute ausblenden“ (betrifft nur diese Karte) und der
  Schalter. Sein Untertitel heißt jetzt „Goldener Kreis auf der Karte“, englisch „Gold circle on the map“.
- **Die beiden Blasen** (`intro`, `today`) hängen links am Kreis statt am Ballon, mit denselben Zeiten und jede höchstens so oft wie
  heute. Passt eine Blase nicht neben Karte oder Standort-Anzeige, kommt sie nicht (J198). Steht links der
  Kartennachweis (E-754), beginnt sie rechts von seinem „i“ und wartet, wenn sein langer Text ihr den Platz nimmt.

## Tests

Naht: Widget-Test der Karte mit Ersatz für Feed, Uhr und Ortung, wie `map_daily_balloon_test.dart`.

| Nr. | Gegeben | Dann |
|---|---|---|
| T1 | ungelesen; gelesen; alles gelesen | 60 dp; 46 dp mit gleicher Mitte; Tippen geht in allen drei Fällen |
| T2 | jede Zeile der Tabelle „Wann er da ist“ | da oder weg wie dort |
| T3 | Pille, Karte, Tageskarte, Hinweis, nichts | nie überdeckt, nie verdeckt der Kreis einen Knopf |
| T4 | 320 × 568 mit Schrift 3,0 und offener Karte | weicht, kein Überlauf |
| T5 | Schnitzeljagd gestartet und beendet | weg, danach sofort wieder da |
| T6 | Vorlesehilfe | ein Knopf mit Namen und Zustand |
| T7 | Blase fällig, Standort-Anzeige offen | keine Blase, sie kommt beim nächsten Mal |
| T8 | hell und dunkel | Schrift 4,5 zu 1, Kreis 3 zu 1 gegen die Karte |

**Von Hand:** Daumen erreicht ihn bequem, er stört beim Kartenschieben nicht.

**Paket:** eines, ohne Datenbank und ohne Schalter, weil der Ballon schon in Version 1 steckt. Bilder vorher und nachher zeigen.
Offene Fragen: keine.
