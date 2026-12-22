# P99 Ort einer eigenen Geschichte auf der Karte wählen

> **Die Oberfläche hier ist abgelöst** (P107, `p107-ort-suche.md`): keine eigene
> Seite mehr, sondern der erste Schritt, mit Adresssuche und ohne Pfeiltasten.
> Abschnitt 2 und die Entscheidungen 1 bis 5 gelten weiter.

Stand 22.12.2026. Janek dazu: „per Default ist dein Standort, aber man kann auch
einen Standort auf der Karte wählen … Das ist sehr wichtig.“ Keine Migration, kein
neues Paket. Neu: E-278 bis E-281, D36. Die Texte sind vorläufig.

## 1. Was man sieht

| Lage | Creator, Schritt 1 |
|---|---|
| Ortung da | „Standort erkannt“, Stadt, Koordinaten, „Anderen Ort wählen“ |
| Ortung läuft | „Standort wird ermittelt“, „Anderen Ort wählen“ geht schon |
| Abgelehnt, aus, nach zehn Sekunden nichts | „Wir finden deinen Standort gerade nicht. Wähl den Ort einfach auf der Karte.“, „Ort auf der Karte wählen“, daneben „Erneut versuchen“ |
| Ort gewählt | „Gewählter Ort“, „Ort ändern“, „Mein Standort“ |

Unter jedem Ort steht „Nach der Freigabe sehen alle diesen Ort auf der Karte.“, in
Schritt 1, in der Auswahl und in der Vorschau. Außerhalb einer FACT-Stadt kommt
dazu: „Hier gibt es noch keine FACT-Stadt. Einreichen kannst du trotzdem, die
Redaktion entscheidet.“ Eine Sperre gibt es nicht. Ist die Städteliste nicht
geladen, fehlt dieser Satz, denn dann weiß die App es nicht.

Die Kartenseite (`CreatorPlacePage`, `/creator-place`) hat eine feste Nadel in der
Mitte. Man schiebt die Karte, tippt auf eine Stelle oder nimmt die Tasten. Unter
Zoom 15 heißt der Knopf „Näher heran“ statt „Diesen Ort nehmen“, damit niemand aus
Versehen einen Ort nimmt, der hunderte Meter daneben liegt.

## 2. Wo die Karte beginnt

Der Reihe nach: der schon gewählte Ort, die eigene Ortung, die letzte Ortung der
Hauptkarte, die Stadt auf der Hauptkarte, alle FACT-Städte von weitem, die Welt.
Steht die Hauptkarte noch auf ihrem Platzhalter München, zählt sie nicht (E-280).
Kommt die Ortung erst später, fährt die Karte hin, aber nur, solange sie niemand
bewegt hat.

## 3. Entscheidungen

1. **Der Ort liegt im Entwurf** (`StoryDraft.place`). Er übersteht den Neustart,
   alte Entwürfe ohne `place` laden weiter. Ohne `place` gilt der eigene Standort
   zum Zeitpunkt des Einreichens, wie bisher.
2. **An den Server geht nichts Neues.** `approve_new_fact_submission` erlaubt nur
   feste Felder, eine Angabe „auf der Karte gewählt“ würde die Freigabe scheitern
   lassen. Nur die Vorschau unterscheidet beides.
3. **Ein geänderter Ort ist ein geänderter Inhalt:** neue Operationskennungen,
   dieselbe Einreichung, wie bei geändertem Text (P66). Der Ort wird auf sechs
   Nachkommastellen gerundet, damit derselbe Ort immer denselben Inhalt ergibt.
4. **Eigene Steuerung statt `MapHostRegistry`.** Die Registry kennt genau eine
   Karte. Meldete sich die zweite dort an, verlöre die Hauptkarte darunter ihre
   Steuerung.
5. **Mit gewähltem Ort fragt der Creator nicht nach dem Standort.**
6. **Namen auf der Karte.** Die Hauptkarte zeigt absichtlich keine Orts- und
   Straßennamen. Ohne sie findet man am Emulator seinen Heimatort nicht. Hier sind
   sie an (`mapStyleWithNames`), in der Sprache der App; der gebackene Stil nähme
   zuerst den englischen Namen. Stil, Kacheln und Dienst bleiben dieselben.

## 4. Ohne Ziehen, ohne Hinsehen

Vier Richtungstasten und zwei für den Zoom, je 48 Punkte. Ein Vorleser hört „20 m
nach Norden“, die Strecke passt sich dem Zoom an, und nach jedem Halt werden Stadt,
Koordinaten und Entfernung zum eigenen Standort vorgelesen. Bei „Bewegung
reduzieren“ springt die Karte. Bei 320 Punkten mit doppelter Schrift bleibt alles
erreichbar; der Kartennachweis wächst dort nur bis zum 1,3-fachen, sonst läge er
über der Nadel.

## 5. Am Emulator gesehen

Pixel 8, Debug-Build, eigener Startpunkt mit Creator und Kartenseite, ohne Server
und ohne die übrige App. Geprüft: Ortung, die Karte ohne Ortung, Schieben,
Tippen, Tasten, Zoom, eine unterbrochene Fahrt, „Mein Standort“,
Übernehmen, hell und dunkel. Drei Dinge fielen erst dort auf und sind behoben:

- Der weiche Schatten der Nadel blieb als grauer Geist stehen, wenn die Karte ihre
  Größe änderte. Die Nadel ist jetzt gezeichnet, ohne Schatten.
- Die Karte wuchs und schrumpfte mit jedem Satz darunter. Das Textfeld hat jetzt
  eine feste Höhe.
- Es fehlten die Namen (Entscheidung 6).

Einmal schloss sich die Kartenseite drei Sekunden nach dem Öffnen von selbst, ohne
Fehler im Protokoll und ohne einen Ort zu übernehmen. In allen späteren Läufen
blieb sie offen. Wahrscheinlich war es die Zurück-Geste von Android: ein Wisch vom
Bildrand schloss die Seite, statt die Karte zu schieben (gemessen mit P107, E-285).

## 6. Tests

`story_place_test`, `story_draft`-Fälle und `creator_providers_test` (Entwurf, alter
Entwurf, Inhalt, Wiederholen, fern jeder Stadt), `map_spot_picker_test`,
`map_spot_surface_test`, `map_label_style_test`, `creator_place_page_test`,
`creator_page_test`, `test/app/creator/creator_city_test`.

Neunzehn absichtliche Fehler in Ort, Entwurf, Inhalt der Einreichung, Kartensteuerung,
Kartenseite und Startpunkt wurden eingebaut, alle neunzehn ließen Tests scheitern.

## 7. Offen

- **Freigeben geht ohne Stadt nicht** (D36). Bis Dairen entscheidet, warten solche
  Geschichten als „In Prüfung“.
- Nicht geprüft: eine echte Ablehnung der Freigabe am Gerät (nur im Test), die Seite in der ganzen App am Gerät, ein iPhone, TalkBack und
  VoiceOver am Gerät, Einreichen gegen einen echten Server.
- Die Adresssuche ist mit P107 gebaut.
