# P67 Kontrast-Reste (E-186, E-190)

Stand 19.12.2026. Nach P57 und P58 liefen die sechs Hauptseiten unter der
vollen Kontrastprüfung (`specifiedTextContrastGuideline`,
`test/support/text_contrast.dart`). Zwei Stellen waren als offen bekannt, die
Rangliste (E-186) und der Leser des Reisebuchs (E-190). P67 nimmt beide und
jede weitere Oberfläche, die die Prüfung noch nicht hatte, in hellem und
dunklem Theme dazu. Die Prüfung und ihre Schwellen sind unverändert.

## Werkzeug: `readableInkOn`

`lib/core/theme/readable_ink.dart`. Nimmt eine gewünschte Schriftfarbe und
die Gründe, auf denen sie stehen kann, und mischt in Schritten von 5 Prozent
Schwarz (heller Grund) oder Weiß (dunkler Grund) dazu, bis sie auf jedem
Grund besteht. Was schon reicht, bleibt unverändert. Dieselbe Bauform wie
`readableCategoryColor` der Akte (P50) und das Abdunkeln der Einbände
(E-189). Unit-Test: `test/core/theme/readable_ink_test.dart`.

Gewählt, weil Markenfarben und Flächen so bleiben, wie sie sind, und weil
jede neue Stadt und jeder neue Einband ohne Nacharbeit besteht.

## Rangliste (E-186)

Test: `leaderboard_section_test.dart`, Gruppe „P67“, jede Wahl (Woche und
Global, Gesamt und Stadt) auf `surface2` (so steht sie im Profil) und auf
`bg`, hell und dunkel. Der P44c-Test prüft jetzt die ganze Seite statt nur
den Titel.

| Knopf | vorher | gemessen auf `surface2` | neu | Kontrast neu (bg / surface / surface2) |
|---|---|---|---|---|
| Gold, hell | `#846500` | 4,19 | `#7D6000` | 4,83 / 4,95 / 4,52 |
| Rot, hell | `#C02E0A` | 4,05 | `#AD2909` | 5,09 / 5,21 / 4,75 |
| Rot, dunkel | `#F2522A` | 4,05 | `#F3633F` | 5,30 / 4,93 / 4,51 |
| Gold, dunkel | `#C49A0A` | besteht | unverändert | 5,77 / 5,31 / 4,82 |

## Leser (E-190)

Test: `library_reader_view_test.dart`, Gruppe „P67“. Durchläuft alle Paletten
aus `walletCityRecords`, die Vorgabe `walletCityDefault` und die vier Einbände
aus `kioskCovers`, je hell und dunkel (34 Fälle), auf einer mittleren Seite
mit beiden Blätter-Knöpfen und allen vier Absätzen. Vorher fielen alle 34.

| Stelle | gemessen | gebaut |
|---|---|---|
| „ZURÜCK“, „VORHERIGE“, „NÄCHSTE“ | Weiß auf `#FF6B3D` nach `#E8380D`: 3,15 / 3,16 / 3,74 | Verlauf `#DC360D` (`redFill`, J45) nach `#B82707` (`libraryReaderButtonColors`) |
| Seitenzahl | `#8A6A3F` auf der Fußleiste: hell 3,93, dunkel 3,81 | `pageNumberInk`: hell `#7C5F39`, dunkel `#967952`, je 4,64; Balken bleibt `#8A6A3F` |
| Kategorie (10,5 px) | dunkel 1,05 bis 2,18 | `cityInk` gegen die getönte Pille, 4,5 : 1 |
| Titel (27 px) | dunkel 1,03 bis 2,47 | `cityInk`, 3 : 1 |
| Initiale (64 px) | dunkel 1,25 bis 2,79 | `cityInk`, 3 : 1 |

Im hellen Theme ändern sich Kategorie, Titel und Initiale bei keiner Stadt
und keinem Einband. Im dunklen werden sie heller, bei gleichem Farbton,
etwa München: Titel `#0D3A6B` wird `#4A6B90`, Initiale `#1E5FAD` wird
`#2967B1`. Das ist die Farbentscheidung J64, nach Empfehlung gebaut.

## Weitere Oberflächen

Abgeglichen: jede Seite, jedes Blatt und jede Ansicht unter
`lib/**/presentation` gegen die Tests, die die Prüfung aufrufen. Neu darunter,
jeweils hell und dunkel: Jagd (Einrichtung, Startpunkt, Pause mit Rückfrage,
Ergebnis), Stadtübersicht, Stadt-Intro (jede Karte), neues Passwort, Splash
(de und en), Level-Pfad, Spielerkarte, Rätsel (Blatt und acht Zustände der
Ansicht), Rundgang (alle vier Schritte). Das Regal war über
`collection_page_test.dart` schon geprüft.

| Stelle | gemessen | gebaut | Fund |
|---|---|---|---|
| Intro-Knopf der Stadtübersicht | Weiß am Verlaufsende `#F07A2A` 2,79 | Ende `#D86E26`, 3,4 (J64) | E-191 |
| Startpunkt „Zurück“, gewählte Themen-Kachel, Level-Pfad „Du“ | Weiß auf `#E8380D` 4,20 | `redFill` | E-192 |
| Zähler der Kopfblase, Kopf des Rätsels | Weiß 70 % 2,94, Weiß 85 % 3,75 | deckendes Weiß | E-193 |
| „Du bist hier“, „AUFGABE“ dunkel | 4,13 / 4,20, 4,47 | `readableInkOn` gegen den echten Grund | E-194 |
| Rückfrage der Pause | Seite darunter für Semantik offen | `BlockSemantics` | E-195 |
| Bildnachweis im Intro | 3,98, Ring lag auf dem Bild | Schild-Rand 4 statt 2 | E-196 |

## Was die Prüfung nicht sieht

Sie nimmt die häufigste Farbe um den Text als Grund. Unter einem Verlauf ist
das eine Stelle von vielen, und das helle Ende fällt durch (E-191). Statt die
Prüfung umzubauen, prüft der Test des Intro-Knopfs jede Stützstelle des
Verlaufs gegen Weiß. Wer neue Schrift auf einen Verlauf setzt, braucht einen
solchen Test.

Überholt durch P68 (`p68-verlaeufe.md`): die Prüfung misst Verläufe jetzt
selbst.

## Mutationsproben

Von Hand zurückgedreht, jeweils rot, danach wiederhergestellt: Seitenzahl
(17 Fälle rot), Knopfverlauf (34), `cityInk` (Titel 1,03 bis 1,37),
Filterschrift der Rangliste (7 Fälle), Intro-Verlauf, sowie jede der zehn
Änderungen der weiteren Oberflächen einzeln.
