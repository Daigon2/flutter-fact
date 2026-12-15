# P27 Ballon-Tipp und „Weg zeigen“: PWA-Stand

Gelesen am 15.12.2026 im Lese-Repo, `02_Frontend/app/screen-map.jsx` (kurz
`sm`), sofern nicht anders angegeben. Grundlage für P27b und P27c.

## Die Karte `NextFactBadge` (`sm:2000-2054`)

- Props: `label`, `points`, `title`, `cta`, `icon`, `tone`, `onOpen`,
  `onCollapse`, `collapseLabel`. Der Ballon-Tipp benutzt `tone='orange'`
  (`sm:1927-1932`): Verlauf 135° `#C82A06` → `#E8430D` 40 % → `#FF7A2E`,
  Glühen `rgba(255,196,120,.35)`, Akzent `#FFE066`.
- Karte: Innenabstand 11/13, Radius 16, höchstens 150 hoch, weiße Schrift.
  **Die ganze Karte ist die Tippfläche** (`onClick={onOpen}`, Enter und
  Leertaste auch).
- Kopfzeile: links `label` (Emoji plus Kategoriename über
  `t('cat.'+KAT_MAP[kategorie])`), Mono 11, w600, Sperrung .2em,
  Großbuchstaben, Weiß 88 %. Rechts `{points} 🪙` in der Akzentfarbe, Mono
  9.5, w700. Dann, nur mit `onCollapse`, ein Pfeil nach unten in einer
  44×44-Fläche (`map.nfb.collapse`). Kein „×“.
- Körper: 40×40 Ballonkopf (Kreis in Kategoriefarbe, Emoji 0,52 der Größe,
  2 px Rand, `sm:1981-1991`), daneben im Abstand 10 `title`: Nunito w900,
  14, Zeilenhöhe 1,25, höchstens zwei Zeilen.
- Handlungspille: oben 9, links 50, Hintergrund `rgba(0,0,0,.22)`, Rand
  `rgba(255,255,255,.22)`, Radius 999, Mono 11, w700, Großbuchstaben, mit
  Pfeil. Eigener Handler fehlt, der Tipp geht an `onOpen` der Karte.
- Punkte sind Münzen: `max(0, COLLECT_COINS − Hinweis-Ausgaben)`,
  `COLLECT_COINS = 50` (`storage.jsx:371`). Kein i18n-Schlüssel.

## Was der Tipp sagt und tut (`sm:5921-6006`, `:4870-4989`)

- `near = d <= MAP_COLLECT_M()`, 50 m (`sm:1019`, `storage.jsx:382`).
- **Nah:** Zeile `map.teaser.here`, Handlung `map.nfb.collect`. Kein
  Einklappen. Der Tipp ruft `triggerCollect` (`sm:4870-4922`): bereits
  gesammelt öffnet den Fakt; über 2 m/s Toast `map.tooFast`; sonst sammeln,
  Münzflug und Jubel, nach 1400 ms den Fakt öffnen.
- **Fern:** Zeile Hook oder `map.teaser.fallback`. Handlung
  `"{Entfernung} · Weg zeigen"` (`tour.cta.showWay`), bei aktivem Weg
  `"{Entfernung} · Weg ausblenden"` (`map.cta.hideWay`), in der Übersicht
  `map.cta.backToMe` ohne Entfernung (`sm:4979-4983`).
- Der Tipp (`mapToggleOverview`, `sm:4984-4988`): in der Übersicht
  „zurück zu mir“ (Linie bleibt); Weg aktiv: Weg löschen und Karte zu;
  sonst `mapStartOverview`.
- `mapStartOverview` (`sm:4752-4785`): Ziel ist die sichtbare
  Markerposition; Karte bleibt auf diesem Fakt; eigener Zielpin (34 px Kopf
  mit weißem und `#E8380D`-Ring, 2 px Stiel, `sm:2657-2675`), der Marker
  selbst verschwindet; **nur wenn das Ziel außerhalb des Bildschirms und
  über 250 m entfernt ist**, Kamera in die Übersicht (`fitBounds` Nutzer
  plus Ziel, Rand oben 290, unten 250, links und rechts 70, höchstens Zoom
  17,5, Neigung höchstens 25, 700 ms); dann Linie zeichnen.
- Linie (`sm:2626-2642`): GeoJSON-Quelle `fact-way-line`, zwei Ebenen,
  Rand `#FFFFFF` Breite 16 Strich `[0,1.8]` Deckkraft .95 und Punkte
  `#E8380D` Breite 10 Strich `[0,2.88]`, runde Enden. Koordinaten: Luftlinie
  Nutzer → Ziel, mit ORS (J7) der Fußweg.
- GPS-Takt (`sm:4008-4017`): im Sammelradius des Ziels Weg löschen (und
  zurück zu mir, falls Übersicht); die Karte bleibt und sagt jetzt
  „Einsammeln“. Sonst Linie neu ab der neuen Position.
- Weg gelöscht bei: Ankunft, „Weg ausblenden“, Einklappen oder Wischen,
  Wechsel des Fakts der Karte (`sm:4969-4974`, `:2676-2689`).

## Neubau vorher (15.12.2026)

`FactTeaserCard` ist die ältere helle Vorschau (`sm:3844-3901` alt): Emoji,
Entfernung, Zeile, Hinweis, „×“. Keine Münzen, keine Handlung. Keine Linie
und kein Zielpin in `lib/` (`maplibre_gl ^0.26.1`).

## Schnitt

- **P27b** Karte wie `NextFactBadge`, nah „Einsammeln“ (sammelt wie der
  Auto-Sammler, mit derselben Server-Buchung), fern „Weg zeigen“ mit
  Übersicht-Kamera ohne Linie.
- **P27d** Linie und Zielpin auf der Karte (Luftlinie), Ankunft löscht den
  Weg. Fußweg erst mit J7 (P41).
- **P27c** einklappbare Karte „Nächster Fakt“.

## Abweichungen in P27b (gebaut 15.12.2026)

- **„Ziel außerhalb des Bildes“ fehlt** (`sm:4767-4772`). Die Karte öffnet
  in P27b nur ein Tipp auf den Ballon, das Ziel steht also fast immer im
  Bild; mit der Bedingung täte „Weg zeigen“ sichtbar nichts. Es gilt nur
  „über 250 m“. Kommt die Karte „Nächster Fakt“ (P27c), wird die Bedingung
  dort nachgezogen.
- Die Entfernung im Knopf ist der Stand beim Tipp, sie läuft nicht mit der
  Ortung mit (P27c).
- Kein Rücksprung aus der Übersicht beim Wechsel auf einen anderen Ballon
  (`sm:4969-4974`); wer über Kompass oder Stadt-Pille zurückkehrt, sieht
  „Zurück zu mir“ bis zum nächsten Tipp. Beides P27d.
- „Einsammeln“ bei ungenauem GPS fragt die Regel mit der aktuellen Ortung
  neu: inzwischen genau genug, dann wird gesammelt, sonst bleibt die Karte.
- Der Pfeil zum Einklappen bleibt auch nah dran, weil die Karte sonst nicht
  zu schließen wäre.
- Münzen ohne Abzug für Hinweise, weil es noch keine Hinweise gibt.
