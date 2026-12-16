# P32 Tab-Leiste und Modi

Spezifikation für P32 aus `docs/rebuild/queue.md`. Quelle ist die PWA am
Stand `e24d67d` (HEAD am 16.12.2026), Pfade relativ zu `02_Frontend/app/`.
Die Oktober-Commits dazu stehen in `docs/rebuild/pwa-delta-2026-10.md`,
Zeile „Tab-Leiste und Modi“: `d6ab624` (Tabs umbenannt, Beschriftung bricht
um statt abzuschneiden), `286b4ab` (Glas-Leiste), `511d0d7` (Linse gleitet
auch über eine neu entstehende Leiste), `38a5ae3` und `5e06a2f` (Überblenden
gewinnt, die Probier-Varianten sind wieder raus), `a9c11a7` (erneuter Tipp
auf Spielen holt aus einer hängenden Rallye-Ansicht).

## Tabs, Reihenfolge, Beschriftung

`chrome.jsx:63-68`, Texte `translations.jsx:13-16` (DE) und `:1440-1443`
(EN). Die Icons sind seit dem August-Stand unverändert (`icons.jsx:31`,
`:44`, `:60`, `:183`; `3744b99` hat sie nicht angefasst).

| # | Kennung PWA | Schlüssel | DE | EN | Rebuild |
|---|---|---|---|---|---|
| 1 | `modus` | `tab.map` | Karte | Map | `ShellTab.map`, `/map` |
| 2 | `wallet` | `tab.facts` | Reisebuch | Travel Book | `ShellTab.collection`, `/collection` |
| 3 | `challenge` | `tab.challenge` | Spielen | Play | `ShellTab.challenges`, `/challenges` |
| 4 | `profil` | `tab.profil` | Profil | Profile | `ShellTab.profile`, `/profile` |

Die Leiste trägt `aria-label={t('tab.navLabel')}` („Hauptnavigation“ /
„Main navigation“, `translations.jsx:1103` und `:2530`), jeder Knopf
`aria-label` mit seiner Beschriftung und `aria-current="page"`, wenn aktiv
(`chrome.jsx:99`, `:142-143`). Alle vier Ziele gibt es im Rebuild schon;
kein Tab zeigt ins Leere.

## Glas-Leiste

`chrome.jsx:70-116`.

| Maß | Wert | Zeile |
|---|---|---|
| Lage | `bottom: max(14px, safe-area)`, `left/right: 12` | `:101-102` |
| Hintergrund dunkel | Verlauf oben `rgba(40,32,26,0.52)` nach unten `rgba(18,14,10,0.62)` | `:73-74` |
| Hintergrund hell | Verlauf `rgba(255,255,255,0.58)` nach `rgba(255,255,255,0.40)` | `:75` |
| Weichzeichner | `blur(22px) saturate(185%)` | `:109` |
| Rand | 1px, dunkel `rgba(255,255,255,0.14)`, hell `rgba(255,255,255,0.75)` | `:76`, `:110` |
| Radius | 32 | `:111` |
| Innenabstand | 6 rundum | `:112` |
| Schatten dunkel | `0 10px 30px rgba(0,0,0,0.40)` plus zwei Inset-Kanten | `:113-114` |
| Schatten hell | `0 10px 30px rgba(60,40,20,0.20)` plus zwei Inset-Kanten | `:115` |
| Lichtkante | 1px hoch, `left/right: 18`, `top: 0`, Verlauf transparent, weiß (dunkel 0.35), transparent | `:117-121` |

Knopf (`:140-175`): `flex: 1`, `minHeight: 48`, Spalte mit `gap: 3`,
`padding: 2px 0`. Icon-Kasten 42x30, **ohne** eigenen Hintergrund mehr (die
rote Pille des August-Stands ist weg, die Linse ersetzt sie), aktiv
`scale(1.08)` mit `transition: transform 0.25s` (CSS-Standardkurve `ease`).
Beschriftung Nunito 11, `lineHeight 1.1`, aktiv 900, inaktiv 700,
`letterSpacing -0.1`, zentriert, **bricht um statt abzuschneiden** (G4,
`:169-171`), Textschatten dunkel `0 1px 2px rgba(0,0,0,0.5)`, hell
`0 1px 0 rgba(255,255,255,0.7)`. Farbe aktiv `--stamp`, inaktiv dunkel
`rgba(255,255,255,0.78)`, hell `rgba(0,0,0,0.70)` (`:77-78`, vorher 0.35).

## Gleitende Linse

`chrome.jsx:52-56`, `:83-96`, `:122-136`.

- Kasten unter dem aktiven Knopf: `top/bottom/left: 6`, Breite
  `(100% - 12px) / 4`, also genau eine Knopfspalte. Radius 26.
- Fläche dunkel `rgba(255,255,255,0.12)`, hell `rgba(255,255,255,0.75)`;
  Rand dunkel `rgba(255,255,255,0.16)`, hell `rgba(255,255,255,0.95)`;
  Schatten dunkel `0 4px 14px rgba(0,0,0,0.25)`, hell
  `0 4px 14px rgba(120,80,40,0.16)`, je mit einer Inset-Lichtkante.
- Bewegung: `transform 0.38s cubic-bezier(.2,.9,.25,1.15)`, also 380 ms mit
  leichtem Überschwingen.
- `prefers-reduced-motion: reduce`: keine Bewegung, die Linse steht sofort
  am Ziel (`:90`).
- Der Trick mit `tabLensLastIdx` (`:55`, `:84-96`) existiert nur, weil in der
  PWA jeder Bildschirm seine eigene Leiste mitbringt. Im Rebuild lebt die
  Leiste einmal in der Shell und überlebt den Wechsel; die Linse gleitet
  ohne diesen Umweg.

## Überblenden beim Tabwechsel

`app.jsx:106-156` und `index.html:139-150`.

- View Transition, alt und neu gleichzeitig, **240 ms**,
  `cubic-bezier(0.2, 0, 0, 1)`. Die Leiste hat eine eigene Ebene und
  animiert nicht mit (`index.html:143-146`). Der Kommentar `app.jsx:106-110`
  hält fest: Überblenden hat gegen Nacheinander, Gleiten und Sofort gewonnen
  (Janek, 23.10.2026), und das frühere Einblenden ab Deckkraft 0 blitzte.
- Nur zwischen den vier Tabs (`:125-126`). Reduzierte Bewegung oder ein
  Browser ohne View Transitions wechseln sofort.
- Schnelles Nachtippen: der zuletzt getippte Tab gewinnt (`:117-123`).

**Rebuild:** `BranchCrossFade` statt des `IndexedStack` von go_router. Der
neue Zweig blendet über dem alten von 0 auf 1 ein, der alte bleibt dabei
voll deckend darunter liegen und geht erst danach offstage. Das ist für
deckende Seiten dasselbe Bild wie das `plus-lighter`-Überblenden des Browsers
und hat keinen Moment, in dem der Hintergrund durchscheint. Zwei halb
durchsichtige Ebenen übereinander hätten genau das Aufblitzen, das
`38a5ae3` beseitigt hat.

## Aktiven Tab erneut antippen

`app.jsx:868-873`: ist das Ziel schon die aktuelle Route, schickt `nav` das
Ereignis `fact-tab-reselect` mit der Tab-Kennung und wechselt nichts.
Zugehört wird an genau zwei Stellen:

| Tab | Quelle | Wirkung in der PWA | Rebuild |
|---|---|---|---|
| Karte | keine | nichts | Zweig fällt auf `/map` zurück (eine offene Akte schließt), Kamera bleibt, wo sie ist |
| Reisebuch | `screen-wallet.jsx:1744-1754` | Leser zu, Stadt-Intro zu, `view = 'library'` | dasselbe: `CollectionPage` geht in die Bibliothek |
| Spielen | `screen-challenge.jsx:2595-2601` | nur `setRally(null)`, eine laufende Rallye bleibt gespeichert | Assistent auf Schritt 1, Startpunkt-Picker zu; eine laufende Jagd bleibt |
| Profil | keine | nichts | Zweig fällt auf `/profile` zurück, sonst nichts |

**Abweichung beim Spielen-Tab, mit Grund.** Die Rallye ist nach E3 nicht in
v1, die wörtliche Übernahme täte im Rebuild also nichts. Die Regel, die
`app.jsx:868-869` selbst nennt, heißt „zurück an dessen Anfang“, und die
Quelle setzt sie beim Reisebuch vollständig um, beim Spielen-Tab aber nur
für die Rallye: wer im Startpunkt-Picker (`view === 'hotspot'`,
`screen-challenge.jsx:2799`, `:2893`) steht und Spielen antippt, bleibt dort.
Gebaut ist die Regel, nicht die Lücke. Eine laufende Jagd bleibt unberührt,
aus demselben Grund, aus dem die Quelle eine laufende Rallye stehen lässt.

**Karte ohne Kameraflug.** Die Quelle bewegt die Kamera beim erneuten Tipp
nicht, und eine „Übersicht“ der Karte ist nirgends definiert. Ein
Zurückholen auf den eigenen Standort gibt es schon über Stadt-Pille und
Kompass. Wer das am Tab haben will, entscheidet das als Produktfrage.

**Bau:** `AppShell` zählt erneute Tipps je Tab (`tabOverviewRequestsProvider`
in `lib/app/shell/`), die Routen in `app_routes.dart` reichen die Zahl als
`overviewRequests` an `CollectionPage` und `ChallengesPage`. Die Features
kennen die Shell damit nicht, sie bekommen nur einen Zähler.

## Modus-Umschalter (J6)

PWA: `screen-map.jsx:5153-5191`, Knöpfe `fact-finder` und `tour` mit
`map.mode.explore` / `map.mode.tour` („Entdecken“ / „Rundgang“,
`translations.jsx:1194-1195`, EN „Explore“ / „Tour“ `:2621-2622`), während
einer Jagd ausgeblendet.

J6 ist offen, gebaut ist die Empfehlung: **in v1 ausgeblendet**, weil der
Rundgang nach E3 nicht in v1 ist. Der Code bleibt vollständig:
`MapMode.switcherVisible` (heute `false`) schaltet ihn wieder ein.
`DiscoveryAnchors.knownMissing` nimmt `mode-fact-finder` und `mode-tour`
auf, solange er aus ist; Tutorial-Schritt 6 zeigt dann seine Blase ohne
Ring und Pfeil, statt in Debug anzuschlagen. Den neuen Inhalt des Schritts
baut P33.

Vor dem Einschalten nachzuziehen: der Rebuild zeigt noch die
August-Beschriftung `map.factFinder` / `map.tour` („🔍 Fact Finder“,
„🗺 Tour“) und das alte Maß. Die Quelle hat inzwischen `map.mode.*`,
`minHeight: 44`, Nunito 900 in 14 und eine dunkle Pille für den aktiven Knopf
(`screen-map.jsx:5162-5176`).

## Bewusst nicht übernommen

- **Inset-Schatten** von Leiste und Linse: `BoxShadow` kennt keine. Die
  obere Lichtkante der Leiste ist als eigene 1px-Linie gebaut, die übrigen
  Inset-Kanten fehlen, wie schon beim August-Stand.
- **Doppelte Safe Area:** die PWA zählt sie zweimal (siehe
  `FloatingTabBar.minBottomInset`), der Rebuild einmal.
- **Challenge-Punkt** am Spielen-Tab (`chrome.jsx:157-164`): hängt an
  `window.__huntActive`, dafür gibt es weiter keinen Sitzungszustand in der
  Shell.

## Nur am Gerät prüfbar

- Ob `saturate(185%)` plus Weichzeichner auf Impeller (iOS) und Android
  gleich aussieht und die Bildrate hält.
- Überblenden über der MapLibre-Fläche und der Avatar-WebView: Platform
  Views unter einer `FadeTransition` und ein Neuordnen im `Stack` können auf
  Android flackern.
- Das Überschwingen der Linse am rechten Rand (Profil) bleibt innerhalb der
  abgerundeten Leiste.
