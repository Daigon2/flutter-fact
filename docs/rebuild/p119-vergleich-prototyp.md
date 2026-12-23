# P119 Sieht die App aus wie der Prototyp?

Stand 23.12.2026. Reiner Vergleich, am Code der App wurde nichts geändert.

**Kurz: im Grundton ja, „genau gleich“ stimmt nicht.** Farben, Schriften,
Karte, Fakt-Karte und Tab-Leiste stimmen überein. Deutlich anders sind fünf
Stellen: Buchdeckel, Kopf des Profils, Spielen-Tab, Geschichte des Tages und
im dunklen Design das Inhaltsverzeichnis im Buch.

Dafür gibt es vor allem zwei Ursachen:

1. **Der Prototyp ist weitergezogen.** Die App wurde anfangs nach dem Stand vom
   Juli 2026 gebaut, der Prototyp bis Oktober überarbeitet. Einige Seiten und
   17 oder mehr Texte sind in der App beim alten Stand geblieben.
2. **Kleine Schrift.** Im Oktober hat der Prototyp fast alle Schriften unter
   11 px angehoben. In der App stehen noch rund 40 Stellen darunter.

## So wurde verglichen

Prototyp im Browser und die echte App im Android-Emulator, beide in Telefongröße,
hell und dunkel, auf Deutsch. Der Prototyp zeigte Göttingen (lila), die App
München (blau) mit erfundenen Testdaten. Unterschiede in Stadtfarbe, Zahlen
und Zahl der Städte kommen daher und zählen nicht. Bei vier Bildpaaren (Einführung,
Fakt hell, Stadt-Intro, Rangliste) stammt die App-Seite aus dem Durchlauf P115.

Schriften, Größen und Farben wurden zusätzlich aus beiden Programmen ausgelesen.
Die 56 Bildpaare liegen außerhalb dieses Repositorys.

**Grundwerte:** Alle 79 Farbwerte aus `styles.css` gibt es in der App, die
Schriftfamilien sind dieselben (Nunito, DM Sans, JetBrains Mono). Dazu kommen
in der App dunklere Töne für kleine Texte und rote Flächen, damit man sie lesen
kann (J45).

## Urteil je Bildschirm

| Bildschirm | Urteil | Warum |
|---|---|---|
| Startseite | fast gleich | Zeile unter den Sprachen anders, Hintergrund endet an Status- und Gestenleiste |
| Einführung | gleich | Sprechblase, Punkte und Knöpfe; verglichen an verschiedenen Schritten |
| Registrieren | anders | Fortschrittsbalken und graue Knöpfe für Apple und Google, beides im Prototyp entfernt |
| Anmelden | anders | dieselben grauen Knöpfe, „Noch kein Konto?“ ganz unten statt unter dem Knopf |
| Karte mit Ballons | fast gleich | Figur steht höher, Kompass sieht anders aus |
| Fakt-Karte (Teaser) | gleich | |
| Städteliste, Level-Blase, „Dein Weg“ | gleich | |
| Stadt-Intro | fast gleich | Bildnachweis zusätzlich in der App |
| Einsammeln | nicht verglichen | Ablauf nur im Prototyp aufgenommen |
| Fakt lesen | fast gleich | „Akte #1“ statt „#GOE-004“, einzelne Texte mit 8 bis 9 px |
| Rätsel | gleich | |
| Reisebuch, Regal | fast gleich | immer zwei Regalreihen, „Weiterlesen“ und „weitere Städte entdecken“ fehlen |
| Buchdeckel | **anders** | alter Entwurf vom Juli |
| Kapitel | fast gleich | im Dunkeln ist „Inhaltsverzeichnis“ nicht lesbar, kleinere Schrift |
| Buch lesen | fast gleich | Tab-Leiste bleibt sichtbar, Titel im Dunkeln matter |
| Spielen | **anders** | heißt „Challenge“, alte Texte, kleinere Schrift |
| Startpunkt der Schnitzeljagd | fast gleich | Aufbau gleich, Texte alt |
| Schnitzeljagd auf der Karte | fast gleich | Richtungspfeil als blaues Emoji statt weiß |
| Profil und Reisepass | **anders** | eine rote Karte statt Farbverlauf und dunkelblauem Pass |
| Medaillen | gleich | |
| Rangliste | fast gleich | zusätzlicher Schalter „In der Rangliste zeigen“ (P10) |
| Einstellungen | fast gleich | andere Reihenfolge, Symbole in den Knöpfen fehlen |
| Kiosk | fast gleich | Bühne mit der Figur 150 statt rund 290 px hoch |
| Geschichte des Tages | **anders** | großes Stadtfoto fehlt |
| Eigene Geschichte schreiben | anders, gewollt | auf Janeks Wunsch neu gestaltet; vom neuen Ablauf ist nur die Gastseite im Bild |
| Tab-Leiste | gleich | nur das aktive Rot ist dunkler (J45) |
| Abmelde-Dialog | fast gleich | Knöpfe untereinander, begründet in P40 |

**Bewegung:** nur im Quelltext verglichen, nicht als Film. Dauer und Kurve
stimmen überein bei Tab-Leiste, Knopfdruck, Start, Fakt-Karte, Münzflug und
Tageskarte. In der App nicht gefunden: der Stempel der Geschichte des Tages
(0,42 s), der Wechsel zur nächsten Geschichte (0,32 s), das Hochfahren von
Fakt-Seite und Rätsel (0,55 und 0,32 s) und das Aufspringen der Belohnung.
Dort laufen die üblichen Seitenübergänge.

## Ungewollte Abweichungen

Pfade: `app:` steht für `lib/`, `pwa:` für `02_Frontend/app/` im
Prototyp-Repository. Werte immer als Prototyp, dann App.

### Sofort sichtbar

**1. Buchdeckel.** Das Bild nimmt 44 % der Höhe ein, in der App 58 %. Der große
helle Knopf „📖 Buch aufschlagen“ (16 px, 52 px hoch) fehlt, dafür stehen dort
eine kleine Pille „Tippen zum Aufschlagen“ (11 px), eine blasse Zeile „Alle
Kapitel“ und ein rotes Schild „FACT Reiseführer“ mit 7,5 px. Beschriftungen
11 px, App 8,5 px.
`pwa:screen-wallet.jsx:441-612`,
`app:features/collection/presentation/widgets/library_cover_view.dart:132, 274, 566, 672`
**Empfehlung:** auf den Oktober-Stand bringen. Stadtsiegel (J54) und die
gestrichene Kachel „Seit“ (J114) bleiben.

**2. Kopf des Profils.** Der Prototyp hat einen Verlauf von Orange nach Gold
(`#E8380D` nach `#F5C518`) und darunter einen dunkelblauen Pass (`#1A2030` nach
`#252D40`) mit vier Zahlen, Levelname, Fortschrittsbalken und „Alle Level“. Die
App zeigt eine dunkelrote Karte (`#B8300A` nach `#8E1E05`) mit zwei Zahlen,
darin auch die Tage in Folge. Gästen fehlt der Kasten „Mit Konto geht noch
mehr“.
`pwa:screen-profil.jsx:1614-1755`,
`app:features/profile/presentation/widgets/profile_passport.dart:121-184`
**Empfehlung:** Janek entscheidet. Der dunklere Verlauf ist begründet, weil
weiße Schrift auf Gold nicht lesbar ist (J47). Das Weglassen von Level und Pass
wurde in P60 festgelegt, ohne ihn zu fragen. Vorschlag: den blauen Pass mit
Level zurückholen, denn auf Dunkelblau ist die Schrift gut lesbar.

**3. Spielen-Tab.** Die Überschrift heißt „Spielen“, in der App „Challenge“,
obwohl der Tab darunter „Spielen“ heißt. Die Beschreibungen der drei Stufen sind
alte Fassungen und kleiner (14 px, App 12 px), es steht „30 min“ statt
„30 Min.“, Themen haben 9 statt 11 px. Dass es keinen Schritt „Allein oder mit
Freunden“ gibt, ist gewollt (E3, J35).
`pwa:screen-challenge.jsx:385-700`,
`app:core/localization/app_strings_supplement.dart:280-311`
**Empfehlung:** Texte und Größen übernehmen. Die neuen Texte liegen schon in der
App (`challenge.solo.*`), sie werden nur nicht benutzt.

**4. Geschichte des Tages.** Oben steht im Prototyp ein 230 px hohes Stadtfoto
mit dem Stadtnamen. Die App beginnt mit einer schmalen Textzeile. Beim Bau gab
es noch keine Stadtbilder in der App. Seit P95 sind sie da, nachgezogen wurde es
nie.
`pwa:daily-story.jsx:831-850`,
`app:features/daily/presentation/daily_page.dart:118`
**Empfehlung:** Foto einbauen, wo es für die Stadt eins gibt.

**5. „Inhaltsverzeichnis“ im dunklen Design.** Dunkelblaue Schrift (`#0D3A6B`)
auf fast schwarzem Grund, Kontrast 1,69 : 1. Nötig sind 4,5 : 1. Der Prototyp
nimmt dort die helle Textfarbe.
`pwa:screen-wallet.jsx:705-722`,
`app:features/collection/presentation/widgets/library_chapters_view.dart:359`
**Empfehlung:** beheben, ein echter Fehler.

### Fällt beim Benutzen auf

| Nr. | Was | Prototyp | App | Empfehlung |
|---|---|---|---|---|
| 6 | Kleine Schrift, vor allem Reisebuch, Anmeldung, Spielen | 11 bis 13 px | 8,5 bis 10 px, rund 40 Stellen | überall mindestens 11 px |
| 7 | Registrieren und Anmelden (`signup_page.dart:527-534`, `login_page.dart:450-453`) | kein Balken, keine Knöpfe für Apple und Google | Balken und zwei graue Knöpfe ohne Funktion | entfernen, bis die Anmeldung dort geht |
| 8 | Kompass (`map_compass_button.dart:68`) | gezeichnete Nadel, Rot `#E8380D` und Grau `#A79F95` | Emoji 🧭 | Nadel übernehmen |
| 9 | Figur auf der Karte (`map_camera_intents.dart:37`) | bei etwa 64 % der Höhe, mehr Sicht nach vorn | bei etwa 46 % | nachbauen; laut `REBUILD_STATUS.md` geht das mit `updateContentInsets` |
| 10 | Regal (`library_geometry.dart:21`) | so viele Reihen wie nötig | immer zwei, auch bei einem Buch | Mindestzahl auf eins |
| 11 | „5 weitere Städte entdecken“ im Regal (`pwa:screen-wallet.jsx:1068`) | aufklappbare Zeile | fehlt, nirgends begründet | nachbauen, Texte sind schon da |
| 12 | „Weiterlesen“ in Regal und Deckel (`pwa:screen-wallet.jsx:936`) | vorhanden | fehlt, bekannt als E-80 | bauen, sobald die Lesestelle gespeichert wird |
| 13 | Buch lesen (`library_reader_view.dart:359`, `library_reader_footer.dart`) | ohne Tab-Leiste, Knöpfe 13 px, Titel im Dunkeln leuchtend | mit Leiste, Knöpfe 10 px in Großbuchstaben, Titel gedämpft | Größen angleichen; Vollbild ist als E-82 offen, Janek entscheidet |
| 14 | Einstellungen (`profile_page.dart:341-425`) | Benutzername zuerst, Design-Knopf schwarz oder gold, mit Symbolen | keine Zeile für den Namen, Knopf rot, ohne Symbole | Reihenfolge und Symbole übernehmen, Namen nur anzeigen |
| 15 | Kiosk-Zeile im Profil (`profile_kiosk_tile.dart:35`) | gelber Verlauf, goldener Rand | schlichtes Beige | übernehmen |
| 16 | Kiosk-Bühne (`kiosk_page.dart:917`, `pwa:screen-profil.jsx:362`) | 290 px | 150 px | größer, die Figur ist der Kaufanreiz |
| 17 | Texte beim Startpunkt (`app_strings_supplement.dart:398-450`) | „Hier, wo ich bin“, „Schnitzeljagd starten“ | „Hier wo ich bin“, „Hunt starten →“ | neue Texte `hunt.spot.*` benutzen |

### Kleinigkeiten

| Nr. | Was | Prototyp | App |
|---|---|---|---|
| 18 | Zeile unter der Sprache (`splash_language_row.dart:124`) | „App auf Deutsch“, 12 px | „Weiter auf Deutsch“, 11 px |
| 19 | Pfeil in der Jagd (`hunt_pill.dart:38-64`) | weißer Pfeil, „0 m“ | blaues Emoji, „57m“ ohne Leerzeichen |
| 20 | Nummer am Fakt (`app_strings_supplement.dart:196`) | „#GOE-004“ | „Akte #1“ |
| 21 | Verschlossenes Kapitel (`library_chapters_view.dart:437`) | gestrichelter Rand, wie viele fehlen | blasse Karte, „noch nicht entdeckt“ |
| 22 | Rote Pillen im Buch | Verlauf `#FF6B3D` nach `#E8380D` | einfarbig rot |
| 23 | Hintergrund auf Start, Anmelden, Registrieren (`splash_page.dart:296`) | läuft im Browser bis zum Rand | bricht an Status- und Gestenleiste hart ab |

**Empfehlung:** 18 bis 22 in einem Zug mit den Texten erledigen. Bei 23 den
Hintergrund durchlaufen lassen; die Regel stammt aus dem Prototyp, stört aber
erst auf dem Telefon.

## Gewollt anders

Das bleibt so, die Entscheidung steht jeweils dabei.

- Dunklere Textfarben, dunkleres Rot für Knöpfe (J45), dunkler Kopf im
  Reisebuch mit weißen Zahlen (J47).
- Kein Umschalter „Entdecken / Rundgang“ (J6), keine Gruppenspiele (E3).
- Registrierung: Heimatstadt aus einer Liste (J21), Haken zum Alter (J82).
- Text linksbündig statt Blocksatz, weil Blocksatz Lücken reißt (E-132).
- Größere Tippflächen, 48 statt 44 px (J46).
- Kartennachweis als lesbare Pille (E-248), keine Passnummer (J52).
- Der Tagesballon dreht sich nicht und glänzt nicht (J44).
- „Eigene Geschichte“ und die Store-Bilder, beides auf Janeks Wunsch neu.

## Nicht verglichen

- Einsammeln und die Belohnung danach.
- Ein Fakt mit echtem Foto oben. Beide Seiten zeigten die Fläche ohne Bild.
- Pause, Ergebnis und aufgeklappte Hinweise der Schnitzeljagd.
- Die Antwort in der Geschichte des Tages, Kauf im Kiosk, Spielerkarte und
  Meldungen für Level und Medaillen.
- Der Audio-Dialog auf der Startseite.
- Registrieren und Anmelden im dunklen Design.
- Englisch, große Schrift, iPhone und ein echtes Telefon.
- Bewegungen im laufenden Bild.

## Vorschlag zur Reihenfolge

Zuerst ein Paket ohne Rückfrage: Nummern 1, 3, 4, 5, 6 und 17, dazu die
Kleinigkeiten. Danach 7 bis 11 und 14 bis 16. Offen für Janek sind der Kopf des
Profils (2) und die Frage, ob Lesen den ganzen Bildschirm bekommt (13).
