# P173: Karte zuerst, technischer Umbauplan

Stand 29.12.2026. Grundlage: E22 (Entdecken ist das Blatt über der Karte, kein Reiter). Die Skizze
(`.deck/karte-zuerst/`, lokal, nicht eingecheckt) ist **noch nicht freigegeben**. Aussehen, Maße und Wortlaute daraus
sind Annahmen. Pfade unten ohne Vorsatz liegen unter `lib/`.

## 1. Ist-Zustand
**Hülle und Schalter**
- `ShellTab.discover` ist der fünfte Zweig (`app/shell/shell_tab.dart:46`), in der Leiste ganz links, wenn der
  Schalter an ist (`app/shell/app_shell.dart:84`, `:120`). `NewFeature.discover` steht in `app/new_features/`.
- Android-Zurück: An jeder Tab-Wurzel außer der Karte geht es zur Karte, auf der Karte verlässt es die App
  (`app_shell.dart:145`, `:153`).
- Unter dem Inhalt liegen Mini-Player und Leiste, `extendBody` erhöht das untere `MediaQuery`-Padding
  (`app_shell.dart:89`, `:115`).
**Routen** (`app/routing/app_routes.dart`)
- Zweig Entdecken (`:255`): `DiscoverRoute` (`:368`), `DiscoverStoryRoute` (`:408`), `DiscoverTourRoute` (`:436`),
  dazu Thema und Viertel. Ohne Schalter führt alles zur Karte. Ohne Stapel geht Schließen nach `/discover` (`:401`).
- Zweig Karte: `MapRoute` (`:515`) setzt `MapPage` zusammen, darunter nur `fact/:factId` (`:223`).
- „Hinlaufen“ (`:913`) bestellt einen Flug und ruft `MapRoute().go`.
- Die Stadt-Einladung gilt nur bei Pfad genau `/map` (`:297`).
- `/discover` steht in `app/routing/restored_pages.dart:33`, laut Suche nicht in `share_links.dart`, Manifest und `Info.plist`.
**Entdecken**
- `DiscoverPage` ist ein eigenes `Scaffold` mit `RefreshIndicator` und `ListView`
  (`features/discover_home/presentation/pages/discover_page.dart:189`, `:193`).
- Ob sie zu sehen ist, liest sie aus `TickerMode` (`:111`). Daran hängt das Neumischen nach 30 Minuten
  (`application/discover_providers.dart:93`, `:96`).
- Ziele und Stadtwahl: `app/discover/discover_composition.dart:37`, `:51`, `:73`.
**Karte**
- `MapPage` ist ein `Stack` (`features/discovery/presentation/pages/map_page.dart:1426`): Kartenfläche, Ballons und
  untere Karte (`FactCollectOverlay`), Jagd-Pille (`:1519`), `MapTopChrome` (`:1538`), Rundgang zuoberst (`:1589`).
- Wer unten steht, entscheidet `_bottomCard` (`fact_collect_overlay.dart:1199`): Hinweis, Geschichte des Tages,
  angetippte oder nächste Karte, eingeklappte Pille. Während Jagd und Planung steht dort nichts.
- Flüge: `fact_collect_overlay.dart:421` hört mit `fireImmediately`, gibt erst ab, wenn die Kamera steht (`:2086`),
  und verwirft den Wunsch, wenn jemand die Karte schiebt (`:415`).
- Karte: `MapLibreMap` in `MapFingerWatch` (`map/presentation/map_surface.dart:357`, `:365`). `gestureRecognizers`
  und `useHybridComposition` sind in `lib/` nicht gesetzt.
- Stadtblatt: `showModalBottomSheet` am Wurzel-Navigator, höchstens 78 % hoch (`city_overview_sheet.dart:48`).
- Rundgang: `app/tours/tours_on_main_map.dart:88`, „Tour starten“ endet in `curated_tour.dart:125` mit `MapRoute().go`.
- „Losspazieren“ gibt es nur als Regelkern (`features/walk/domain/`), ohne Oberfläche.
- Eine Ortssuche und „In die Tour“ gibt es auf der Karte nicht (P174).

## 2. Soll
### Drei Höhen
| Stufe | Bild | Höhe (Annahme aus der Skizze) |
|---|---|---|
| klein | nur eine Pillenreihe („Entdecken“), keine Blattfläche | etwa 60 über der Leiste |
| mittel | Kopf und große erste Karte | rund 44 % der Höhe, mindestens 331 |
| voll | ganze Seite, rollt, Knopf „Karte“ | bis zum oberen Rand, Leiste bleibt |

Start ist „mittel“. Wer auf „klein“ stellt, findet es in derselben Sitzung wieder so vor. Kein Gerätespeicher.
Umsetzung mit `DraggableScrollableSheet` aus dem Flutter-SDK (`snap`, feste `snapSizes`). **Kein neues Paket.**
Der Griff ist Teil des rollenden Inhalts (angehefteter Sliver), dann zieht er ohne eigene Gestenlogik. Zu jeder
Stufe führt auch ein Knopf, für Vorleser und Tastatur.

E20 hatte „Karte zuerst“ verworfen, weil ein klarer Rückweg fehlte und das Blatt sprang. Deshalb als Regel: Die Höhe
ändert sich nur durch Ziehen, Tippen auf einen Knopf oder eines der Ereignisse unten, nie durch Nachladen.

### Wer den Zustand hält
- **Regel** in `features/discover_home/domain/sheet_rules.dart`, reines Dart: aus gewünschter Stufe und Lage der
  Karte folgt, ob und wie das Blatt zu sehen ist.
- **Zustand** in `app/discover/`: ein Notifier mit der gewünschten Stufe. Nur `lib/app` sieht Karte, Rundgang und
  Entdecken zugleich. Die Features bekommen Werte und Rückrufe (Regel 27).
- **Inhalt:** `DiscoverPage` wird zu einem Inhalt ohne `Scaffold`, der den `ScrollController` des Blatts bekommt.
- **Einbau:** `MapPage` erhält `Widget? discoverSheet`, wie schon `tourOverlay`. Platz im `Stack` nach
  `MapTopChrome` (voll deckt die Knöpfe oben) und vor `LocationPrimeLayer` und `tourOverlay`.

### Gesten und Plattformansicht
- Das Blatt ist eine deckende Fläche (`Material`). Treffer darauf erreichen die Kartenansicht nicht. `MapFingerWatch`
  liegt nur um die Karte und sieht sie deshalb auch nicht.
- Außerhalb der Blattfläche darf nichts Unsichtbares liegen, das Finger schluckt. In „klein“ sind nur die Pillen
  antippbar, die Lücken dazwischen gehören der Karte.
- Keine eigenen `gestureRecognizers` an der Karte und keine Umstellung der Android-Einbettung, solange das Gerät
  keinen Fehler zeigt.
- Bei „voll“: Karte für Vorleser ausblenden. Ballonbewegung anhalten, falls das Gerät Ruckeln zeigt.
- Ziehen von oben schließt das Blatt eine Stufe. Damit entfällt „von oben ziehen mischt neu“ (J402, Punkt 2). Die
  Vorlese-Aktion zum Mischen bleibt. Das ist eine Frage an Janek.
- „Zu sehen“ für das Neumischen heißt künftig: Kartenreiter vorn und Stufe mittel oder voll.

### Zusammenleben mit den anderen Flächen
| Lage | Entdecken-Blatt |
|---|---|
| Ballon angetippt oder Fakt in Sammelweite (Karte unten) | weg, danach wieder wie vorher |
| „Nächste Geschichte“ und Kreis oder Karte der Geschichte des Tages | entfallen mit Schalter, Blatt ersetzt sie |
| Einmaliger Hinweis (Kiosk) | geht vor, Blatt wartet |
| Rundgang planen oder gehen, Jagd läuft, Runde mit Freunden | weg |
| Weg zum Ziel liegt auf der Karte („Hinlaufen“) | weg |
| Tutorial | klein, sonst verdeckt es die Anker (Figur, Ballon, untere Karte) |
| Einladung zur Stadt | erscheint nur bei klein oder mittel |
| Stadtblatt, Stadt-Intro, Level-Weg, andere Dialoge | liegen darüber; nach einer Stadtwahl klein |
| GPS-Pille, Erklärkarte zum Standort | bleiben, Erklärkarte über dem Blatt |

Ob unten eine Karte steht, weiß nur `FactCollectOverlay`. Es meldet das über einen Provider in
`features/discovery/presentation/notifiers/`, nach dem Bild gesetzt (Muster `PlanningModeScope`). Das Blatt bleibt
dabei im Baum (`Visibility` mit `maintainState`), damit die Rollposition bleibt.

Kartennachweis, Kompass-Ecke und Karten unten rechnen mit dem unteren Padding (`mapCardBottom`, `MapCredit`). In
„klein“ bekommt die Karten-Ebene die Höhe der Pillen dazu. Bei „mittel“ liegt die Kartenmitte zu tief: Figur und
Flugziel können unter dem Blatt verschwinden. Die Kamera kennt bisher nur einen oberen Einzug (siehe Frage D1).

## 3. Betroffene Wege aus P167 bis P172
| Weg | Heute | Künftig |
|---|---|---|
| Reiter „Entdecken“ | Zweig 5 | entfällt, `/discover` leitet auf `/map` |
| Tour, Thema, Viertel, Geschichte (P168, P171) | Kinder von `/discover` | Kinder von `/map`, Leiste bleibt, Zurück führt ins Blatt in alter Stufe |
| Geschichte aus Entdecken | eigene Route mit `isFromDiscover` | `/map/story/:factId`, Kennzeichen bleibt (Absatzgrenze, „Weiter“, „Hinlaufen“) |
| „Hinlaufen“ | Seite zu, Flug zur Karte | zusätzlich Blatt klein, Flug öffnet die Karte zum Fakt |
| Stadtkachel und Stadtname (J402) | wechselt zur Karte | schon dort, Blatt klein, Flug |
| Tür „Weiterstöbern“, Geschichte des Tages | `/daily` darüber | unverändert; „auf die Karte“ stellt klein ein |
| „Tour starten“ (P170) | `MapRoute().go` | unverändert, Blatt weg, solange die Tour läuft |
| Spiele, Reisebuch | anderer Reiter | unverändert; Zurück zur Karte zeigt die alte Stufe |

- **Zurück, Android:** `PopScope` an der Kartenseite. Voll geht auf die Stufe davor, sonst verlässt es die App wie
  heute. Der innerste Navigator wird zuerst gefragt (Kommentar in `app_shell.dart`), im Test belegen. Esc geht
  denselben Weg.
- **Zurück per Wischen, iOS:** `SwipeBack` greift an der ersten Seite eines Navigators nicht (`swipe_back.dart:170`).
  Das volle Blatt braucht einen eigenen Randstreifen, sonst bricht E-1024.
- **Wartende Flüge:** Der Mechanismus aus P172 bleibt. `app/discover` hört auf `mapFlightRequestProvider` und stellt
  klein ein, auch wenn der Wunsch älter ist als die Karte. Wer das Blatt bedient, verwirft keinen Flug.
- **Tiefenlinks:** `/discover` und die alten Unteradressen bekommen Umleitungen. `restored_pages.dart` verliert den
  Eintrag, neue Detailseiten werden wie heute nicht wiederhergestellt.
- **Reiterwechsel:** Die Zweige behalten ihren Stapel, Stufe und Rollposition bleiben. Erneuter Tipp auf „Karte“
  räumt den Stapel; Annahme: Blatt zusätzlich auf klein (Ersatz für „nach oben rollen“).

## 4. Schritte, je ein PR, alle hinter `discover`
Ohne Schalter ändert kein Schritt etwas; das prüft `discover_switch_test.dart` mit. „Frei“ heißt: unabhängig von
Janeks Urteil, weil E22 reicht.

**S1, Inhalt vom Gerüst lösen. Gebaut am 29.12.2026.** `DiscoverContentView` mit fremdem `ScrollController`, die Seite benutzt ihn.
Rot zuerst: „rollt im übergebenen Controller“, „zählt als verlassen, wenn verdeckt gemeldet“. Bestand bleibt grün.

**S2, Regel und Zustand. Gebaut am 29.12.2026.** `sheet_rules.dart` und Notifier.
Rot: `sheet_rules_test.dart`: startet mittel; Ballonkarte, Planung, Tour, Jagd, Weg ergeben „weg“; danach alte
Stufe; Flug und Stadtwahl ergeben klein; Laden ändert nie die Stufe. Für S3: Beim Ziehen erst die Stufe melden, auf
der das Blatt zur Ruhe kommt, sonst führt Zurück auf eine Zwischenstufe. Für S6: Ist das Blatt ausgeblendet, darf
`back()` nicht greifen.

**S3, Blatt auf der Karte. Gebaut am 29.12.2026.** Maße als Konstanten vorläufig. Einbau in `MapPage`, der Reiter bleibt
noch. Rot: `discover_sheet_test.dart`: drei Raststufen; Knöpfe führen in jede; Ziehen auf dem Blatt erreicht die
Ersatz-Kartenfläche nicht, ein Tipp daneben schon; 320 Pixel und Schrift 2,0 ohne Überlauf; Rollposition bleibt
nach Reiterwechsel.
Am Emulator geprüft (Debug-Bau, lokale Datenbank, nur hochkant, die App dreht sich nicht): drei Stufen durch Ziehen und
über Knöpfe, schräges Wischen auf der Bühne, Tipp neben die Pille, Karte steht beim Ziehen still und lässt sich in
„klein“ schieben, Zurück aus einer Tour führt ins Blatt. Gefunden, für die nächsten Schritte:
- In „klein“ liegt die Pille über der Karte „Heute“ und berührt „Nächste Geschichte“ (S4).
- In „mittel“ schaut von der Figur nur der Hut heraus (S9, D1).
- Von „voll“ auf „mittel“ bleibt das Blatt mitten im Inhalt stehen. Ein Tipp auf „Karte“ soll laut E24 die oberste
  Karte zeigen (S6).
Offen bleibt ein echtes Handy: Ruckeln lässt sich an einem Debug-Bau im Emulator nicht beurteilen.

**S4, Vorrang auf der Karte. Gebaut am 29.12.2026.** Meldung der unteren Karte, Tutorial, Stadt-Einladung, Rundgang, Jagd.
Rot: „Ballon antippen blendet das Blatt aus, Schließen holt es zurück“, „ohne Fakt in der Nähe keine zweite Karte
unten“, „Sammelkarte geht vor“, „beim Planen kein Blatt“, „Tutorial-Anker nicht verdeckt“, „Nachweis über den
Pillen“.
Das Blatt bleibt im Baum und wird nur ausgeblendet, darum kommen Höhe und Rollposition zurück. Die Karte in
Sammelweite hat mit dem Schalter ein Kreuz. Geschlossen bleibt sie, bis man mehr als 60 Meter von der Geschichte
weg ist (Sammelradius plus der vorhandene Rand gegen Zittern der Ortung). Offen:
- Die Erklärung zum Standort liegt noch über dem Blatt, also zwei Sachen zugleich. Janek soll es am Gerät beurteilen.
- Bei sehr großer Schrift kann der Hinweis „Geschichten fehlen“ unter dem Blatt verschwinden, nur gerechnet.
Am Emulator geprüft (Debug-Bau, lokale Datenbank): In Sammelweite macht das Blatt der Karte Platz. Kreuz und Wegwischen
bringen es in alter Höhe zurück, kleine Sprünge der Ortung öffnen die Karte nicht wieder, Weggehen und Wiederkommen
schon. In „klein“ liegt nur noch die Pille unten, das „i“ sitzt darüber.

**S5, Flüge und Ziele. Gebaut am 30.12.2026.** Rot: „Hinlaufen nach Kaltstart: klein und Karte zum Fakt“, „Stadtkachel: klein und
Flug“, „Stadtwahl an der Stadt-Pille stellt klein ein“, „Tour starten: kein Blatt“.
Die Blatthöhe hört auf den Flugwunsch der Karte, deshalb zählt auch ein Wunsch, der älter ist als die Karte. Nach
dem Flug bleibt das Blatt klein, wer es selbst verstellt, behält seine Höhe. Nach einem Kaltstart mit „Hinlaufen“
sind Faktenkarte und Blatt für ein einzelnes Bild zugleich da.

**S6, Zurück. Gebaut am 30.12.2026.** Rot: „Android-Zurück aus voll bleibt in der App“, „Esc ebenso“, „iOS-Randwisch schließt das
volle Blatt“, „bei klein verlässt Zurück die App wie bisher“, „erneuter Tipp auf Karte“.
Der Tipp auf den Reiter „Karte“ stellt halb offen ein und rollt nach oben, aus jeder Höhe und jedem Reiter. Ein
Flugwunsch und Zurück aus einem anderen Reiter kommen dort nicht vorbei, sie ändern nichts. Bekannt:
- Wer das Blatt nach oben schleudert und in derselben Sekunde Zurück drückt, verlässt die App. „Voll“ gilt erst, wenn
  das Blatt ruht (aus dem Code gelesen, kein Test).
- Die Ausnahme „bleibt klein“ greift nur bei Touren. Für einen Spaziergang gibt es noch keinen Zustand (P147).
- Liegt unten eine andere Sache, schließt der Tipp auf „Karte“ sie nicht.

**S7, Routen umziehen, Reiter weg. Gebaut am 30.12.2026.** Rot: in `discover_targets_test.dart` und
`discover_story_test.dart` „Zurück führt ins Blatt“; neu in `discover_routes_test.dart` „/discover landet auf /map“,
Links beim Kaltstart, der Reiter „Karte“ über einer offenen Seite; in `discover_switch_test.dart` „keiner heißt
Entdecken“. Ab hier gilt das „Fertig, wenn“ aus P173.
Tour, Thema, Viertel und Geschichte liegen unter `/map/tour`, `/map/topic`, `/map/district` und `/map/story`. Die alten
Adressen unter `/discover` leiten um, was es nicht gibt, führt auf die Karte. Den Schalter prüft das Ziel. Zurück führt
ins Blatt, in alter Höhe und Rollstelle, nach einem Kaltstart über einen Link auf die Karte mit halbem Blatt.
Überraschend:
- Die Seiten aus dem Blatt lagen schon seit S3 im Stapel der Karte: go_router legt eine Seite immer in den Reiter, der
  gerade vorn ist. Umgezogen ist also vor allem, was über einen Link kommt.
- Wer mit offener Seite in einen anderen Reiter ging und auf „Karte“ tippte, sah die Seite wieder, darunter hatte der
  Tipp aber das Blatt verstellt (S6). Jetzt bleibt es, wie es war, solange eine Seite darüberliegt. Ein zweiter Tipp
  schließt die Seite und zeigt das Blatt halb offen.

Bekannt:
- Von Hand neu mischen geht nur noch über die Vorlese-Aktion am Stadtnamen. Das Ziehen von oben hing am Reiter (J407).
- „Hinlaufen“ schließt die Geschichte. Der Reiter hatte sie offen gehalten, auf der Karte liegt nichts mehr darunter.
- Kommt jemand über einen Link auf eine Seite, lädt die Karte darunter schon mit, wie bei der Akte.
- Am Emulator durchgespielt am 30.12.2026, ohne Flackern beim Öffnen und Schließen. Auf einem echten Handy noch nicht.
  Einmal stand nach Zurück der Startbildschirm da, kurz bevor der ganze Emulator hing. Elf weitere Versuche blieben in
  der App, die Ursache ist nicht belegt. Beim ersten Lauf auf einem Handy darauf achten.

Nachgebessert am 31.12.2026, gefunden am Emulator:
- Nach „Hinlaufen“ verließ Zurück die App, obwohl unten noch die Karte des Ortes stand. Jetzt schließt Zurück erst sie,
  samt gezeigtem Weg. Ohne den Schalter bleibt es, wie es war.
- Räumt Android die App weg, geht eine offene Geschichte wieder auf, wie `/map/fact/…`. Tour, Thema und Viertel nicht.
- Beides am 31.12.2026 am Emulator nachgeprüft, je einmal. Nach dem Neustart führt Zurück aus der Geschichte nach
  „Entdecken“. Auf einem echten Handy noch nicht.

**S8, Aussehen nach der Skizze. Hängt an Janek.** Pillenreihe, Kopf, große erste Karte, Knopf „Karte“, Maße,
Zoomknöpfe, Kopfzeile der Karte, Ersatz fürs Neumischen. Rot: je Entscheidung ein Widget-Test, dazu Screenshots.

**S9, Kameraeinzug unten. Wartet auf D1**, nicht auf Janek. Rot: in `map/domain` „Ziel liegt über dem Blatt“.

**Nicht in P173:** Suche „Stadt oder Ort“ und „In die Tour“ (P174), Reiter „Spiele“ (J406, P175), Oberfläche und
Meldungen für „Losspazieren“ (P147, P150). Die Pille „Losspazieren“ erscheint erst, wenn sie etwas tut.

**Offen an Janek zur Skizze (J407, mit Empfehlung):** Wo bleiben Coins, Level, Kompass und Stadt-Pille (die Skizze zeigt oben nur die
Suche)? Entfällt „Nächste Geschichte“ unten wirklich? Was ersetzt das Ziehen zum Neumischen?

## 5. Nur am echten Gerät prüfbar
Je ein älteres Android und ein iPhone. Der Emulator reicht für Gesten und Ruckeln nicht.
- Ziehen am Blattrand: Bewegt sich die Karte mit? Bleibt ein Finger „hängen“?
- Ziehen, Rollen und waagerechtes Wischen der Bühne im Blatt, mit Schwung und schräg.
- Zwei Finger, einer auf dem Blatt, einer auf der Karte.
- Ruckeln beim Ziehen über der laufenden Karte, mit Figur, Ballons und Atmosphäre; Akku beim vollen Blatt.
- Zurück: Android-Geste vom Rand (auch vorausschauend), iOS-Randwisch gegen Kartenschieben und Bühne.
- Gestenstreifen unten gegen Pillen und Griff. Mini-Player an und aus.
- TalkBack und VoiceOver: Reihenfolge, verdeckte Karte, Stufenknöpfe.
- Rückkehr aus dem Hintergrund: Kartenfläche, Stufe, wartender Flug.
- Figur und Flugziel sichtbar bei „mittel“.

## 6. Risiken und Fragen an Dairen
**Größtes Risiko:** Blatt und Karte als Plattformansicht. Widget-Tests sehen nur eine Ersatzfläche, und P172 zeigte,
dass grüne Tests solche Fehler nicht finden. Gegenmittel: direkt nach S3 ein Bau auf beide Geräte, bevor S4 beginnt.

**Weitere:** Der Vorrang unten hat viele Lagen (Regel als reine Funktion mit Tabellentest). Die Geschichte des Tages
verliert auf der Karte Kreis und Karte (steht dann nur in der Bühne). Beispielinhalt liegt jetzt auf dem ersten
Bildschirm; J405 Punkt 4 wird dringender.

**D1, Kameraeinzug unten.** `MapViewport` kennt oben einen Einzug, unten keinen. Empfehlung: einen unteren Einzug in
`map/domain` ergänzen, vom Blatt nur bei „mittel“ gesetzt. Kein ADR nötig, aber ein neuer Vertrag des Karten-Hosts.

**D2, wo der Zustand liegt.** Empfehlung: Regel in `discover_home/domain`, Zustand in `app/discover`, Meldung der
unteren Karte aus `discovery`. Kein Feature sieht ein anderes, keine neue Architekturregel.

**D3, Routen.** Empfehlung: Detailseiten unter `/map` und Zweig löschen. Die Alternative (Zweig ohne Knopf behalten)
spart den Umbau, lässt aber eine Leiste ohne markierten Reiter und zwei Zurück-Ziele.

**D4, Android-Einbettung der Karte.** Empfehlung: beim Standard bleiben und nur bei gemessenem Fehler oder Ruckeln
`useHybridComposition` vergleichen.

**Paket:** Das SDK-Blatt genügt. Ein Fremdpaket erst vorschlagen, wenn am Gerät Raststufen oder Ziehen nachweislich
nicht zu retten sind.
