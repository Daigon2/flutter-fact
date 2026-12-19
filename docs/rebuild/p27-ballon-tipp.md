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

## P27c Karte „Nächster Fakt“ (PWA-Stand)

Gelesen am 15.12.2026, `sm` wie oben, `index.html` im selben Ordner.

- **Wann sie steht** (`sm:5921-5944`): nur ohne laufende Jagd und im Modus
  Entdecken (`!activeHunt && mode === 'fact-finder'`). Der Fakt ist
  `pick = tf || nearbyFact`: ein angetippter oder vom Weg festgehaltener
  Ballon geht vor, sonst der nächste. Ohne Tipp und ohne Ortung steht
  nichts (`if (!tf && !userPos) return null`). Im Rundgang hat die laufende
  Tour eine eigene, blaue Karte (`:5895-5915`), sie gehört nicht zu P27c.
- **Welcher der nächste ist** (`nearbyFact`, `sm:2477-2485`): der erste aus
  `factsWithDist`, also nach Entfernung sortiert (`:2469-2474`), mit
  Koordinaten, nicht `is_approved === false`, im Pool einer Gruppe (falls
  eine aktiv ist) und nicht gesammelt. **Kein Höchstabstand.** Er wird mit
  jeder Ortung neu gerechnet, weil `factsWithDist` an `userPos` hängt.
- **Eingeklappt** (`sm:2224-2236`): `nfbCollapsed` startet seit dem
  25.10.2026 immer `true`. `setNfbCollapsedPersist` schreibt
  `fact_nfb_collapsed` in den `localStorage`, gelesen wird der Schlüssel
  nirgends (Suche über `02_Frontend/app`: ein Treffer, der Schreibzugriff).
  Faktisch gibt es also keine Speicherung.
- **Die Pille** (`sm:5953-5980`): nur wenn eingeklappt, kein Tipp und nicht
  im Sammelradius. Knopf rechts unten, `bottom: max(24, safe) + 74`,
  `right: 12`, Mindesthöhe 48, Innenabstand 6/12/6/7, Radius 999, hell
  `rgba(255,253,249,.96)`, Rand 1,5 px in Kategoriefarbe, Schrift `#1A1208`,
  Schatten `0 6 18 rgba(0,0,0,.22)`, Unschärfe 8. Inhalt: Ballonkopf 34 mit
  weißem Ring, Entfernung (Mono 13, w700, Sperrung .04em), Pfeil nach oben.
  Vorlesehilfe `map.nfb.expand` mit `{d}`. Animation `nfbPillIn` (Skalierung
  0,6 → 1, Deckkraft, 260 ms, `cubic-bezier(.2,.8,.2,1)`, Ursprung rechts
  unten, `index.html:82`). Tipp: aufklappen.
- **Aufgeklappt** (`sm:5981-6005`): `NextFactBadge` wie beim Tipp, an
  `bottom: max(24, safe) + 70`, links und rechts 10. Direkt nach dem
  Aufklappen 400 ms lang `nfbCardIn` (14 px Aufsteigen, Skalierung 0,96,
  280 ms, `index.html:83`). Beide Animationen entfallen bei reduzierter
  Bewegung (`index.html:84`).
- **Im Sammelradius** öffnet sie sich von selbst, auch eingeklappt, ohne
  `nfbCollapsed` zu ändern; dort gibt es keinen Pfeil (`onCollapse={near ?
  null : …}`) und kein Wischen. Wer weitergeht, sieht wieder die Pille.
- **Einklappen** (Pfeil oder Wischen über 40 px nach unten, `:5982-5987`,
  `:6000`): Weg löschen (`mapClearOverview`), angetippten Ballon vergessen,
  eingeklappt. Die Kamera bleibt.
- **Tipp auf einen Ballon** setzt `teaserFactId` und geht damit vor; die
  Karte steht dann auch eingeklappt. **„Weg zeigen“ hält den Fakt fest**
  (`setTeaserFactIdRef` in `mapStartOverview`, `:4763-4764`), auch wenn ein
  anderer näher rückt.
- **Nach dem Sammeln** (`sm:2205-2211`): ist der festgehaltene Fakt
  gesammelt, wird `teaserFactId` geleert und die Karte springt auf den
  nächsten offenen. Ein Weg zu ihm geht mit, aus der Übersicht zurück zu dir
  (`:4969-4974`).
- **„Ziel außerhalb des Bildes“** (`sm:4766-4776`) gilt bei jedem „Weg
  zeigen“, nicht nur bei der Karte ohne Tipp: die Kamera fährt nur, wenn das
  Ziel über 250 m weg ist **und** nicht frei im Bild steht (`x > 24`,
  `x < w − 24`, `y > 150`, `y < h − 280`).
- **Geschichte des Tages** (`sm:5929-5942`) ersetzt die Karte, wenn nichts in
  Reichweite ist; eine eingeklappte Karte bleibt eingeklappt. Gibt es im
  Neubau noch nicht.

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

## Abweichungen in P27d (gebaut 15.12.2026)

Gebaut: Weg ab „Weg zeigen“ für jede Entfernung (`factWayProvider`),
Luftlinie über `MapHost.setRouteLine` mit jeder Ortung neu, Zielpin,
Ankunft, Löschen bei „Weg ausblenden“, Einklappen und Wechsel des Fakts.
Die drei offenen Punkte aus P27b sind zu: die Entfernung läuft mit der
Ortung mit, ein anderer Ballon holt aus der Übersicht zurück, und wer über
den Kompass zurückkehrt, sieht nicht mehr „Zurück zu mir“.

- **Die Linie liegt unter den Ballons, nicht obenauf.** Die Quelle legt sie
  zuoberst in die Karte, ihre Ballons sind aber DOM-Marker darüber. Hier
  sind die fernen Ballons Symbole in der Karte, also kommt die Linie unter
  die unterste Überlagerung (`belowLayerId`). Sichtbar ist das Ergebnis
  dasselbe.
- **Ob die Punkte am Gerät rund erscheinen, ist ungeprüft.**
  `line-dasharray: [0, 1.8]` mit runden Enden ist eins zu eins übernommen;
  dass MapLibre Native einen Strich der Länge null so zeichnet wie GL JS im
  Browser, sagt erst ein Gerät.
- **Zielpin als Flutter-Widget** über der Karte, per Projektion, wie die
  nahen Ballons. Die Ringe sind `BoxShadow`s statt CSS-`box-shadow`, sonst
  Maße und Farben der Quelle.
- **Ankunft mit `<` 50 m statt `<=`**, dieselbe Grenze wie beim Sammeln
  (E-67). Sonst sagte die Karte bei genau 50,0 m „Einsammeln“, und der Tipp
  darauf entschiede anders.
- **Ankommen zeigt jetzt `map.teaser.here`.** Die Karte rechnet Entfernung,
  „nah“ und „GPS zu ungenau“ mit jeder Ortung neu, nicht mehr mit dem Stand
  beim Tipp.
- **„Zurück zu mir“ endet, sobald der Host wieder folgt** (`followsUser` bei
  einer Kamerameldung), egal über welchen Knopf.
- **Nicht gebaut: weitere Löschgründe der Quelle.** Die Quelle löscht den Weg
  auch beim Verschieben der Karte (`sm:2948-2952`), beim Anfliegen eines
  Fakts von außen (`:4201-4203`), beim Flug in eine Stadt (`:4711`) und beim
  Wechsel Entdecken/Rundgang (`:4476-4483`). Für das Verschieben liefert der
  Host kein Ereignis „Nutzer hat geschoben“; in der Übersicht ist
  `followsUser` ohnehin falsch, ein Schieben dort ist also nicht von der
  Übersicht selbst zu unterscheiden. Ob die Linie beim Schieben wirklich
  verschwinden soll, ist eine Produktfrage an Janek. Die anderen drei
  Auslöser gibt es im Neubau an dieser Stelle noch nicht.
- **Fund in P27b, behoben:** `_startOverview` las `followsUser` **nach** der
  Übersicht-Absicht. Der echte Host stellt die Kamera dabei sofort frei,
  „Zurück zu mir“ landete also immer auf dem Heimatzoom statt auf dem Zoom
  von vorher. Der Testdoppelgänger änderte `followsUser` nicht und sah es
  deshalb nicht. Jetzt wird vor der Absicht gelesen.

## Abweichungen in P27e (gebaut 15.12.2026)

Gebaut: Verschieben löscht den Weg (`sm:2948-2952`), der Wechsel
Entdecken/Rundgang aus der Übersicht auch (`sm:4476-4483`). Der Host meldet
dafür `MapHost.cameraFreedByUser`; er allein weiß, ob eine Bewegung seine
eigene war.

- **Die Sperre der Quelle ist mitgebaut.** `dragstart` kehrt bei `camMode
  === 'free'` sofort zurück. Der Host führt deshalb, ob die Kamera vom
  Schieben oder von einer Absicht frei steht, und meldet nur aus dem
  Folgen und aus der Übersicht. Folge, wie in der Quelle: ein Weg bis
  250 m, angelegt auf schon verschobener Karte, übersteht das nächste
  Schieben; derselbe Weg aus dem Folgen nicht. Das ist uneinheitlich und
  eine Frage an Janek, ob Schieben den Weg immer löschen soll.
- **Die Karte bleibt beim Schieben stehen** (`mapClearOverview` fasst
  `teaserFactId` nicht an) und bietet wieder „{Entfernung} · Weg zeigen“
  an. Aus der Übersicht geht es ohne Kamerafahrt heraus.
- **Moduswechsel holt die Kamera mit `recenter` zurück**, mit dem Zoom von
  vor der Übersicht. Die Quelle setzt nur `camMode` auf `follow`, die
  Kamera kommt mit dem nächsten GPS-Takt auf dem Zoom der Übersicht. Ohne
  Übersicht bleibt der Weg beim Moduswechsel stehen, wie dort.
- **Mit P42 und P43 nachgezogen** (`p42-p43-staedte.md`); bis dahin fehlte
  der Auslöser: der Flug zu
  einem Fakt (`fact-focus`, `sm:4193-4211`, ausgelöst aus
  `screen-fact.jsx:269` und `screen-city-intro.jsx:465`) und der Flug in
  eine Stadt aus dem Städte-Blatt (`mapFlyToCity`, `sm:4707-4714`). Beide
  löschen den Weg.
- **Fund in der Quelle:** der Kommentar in `recenter` (`sm:4719-4720`) zählt
  als Löschgründe nur „Weg ausblenden, Ankunft, anderen Ballon, Modus- oder
  Stadtwechsel“. Der Code löscht zusätzlich beim Schieben und beim Flug zu
  einem Fakt, und beim Moduswechsel nur aus der Übersicht. Gebaut ist der
  Code, nicht der Kommentar.

## Abweichungen in P27c (gebaut 15.12.2026)

Gebaut: Pille `FactNextPill`, Karte zum nächsten offenen Fakt
(`pickNextFact` in `discovery/application/next_fact.dart`), Aufklappen,
Einklappen per Pfeil und Wischen, Selbstöffnen im Sammelradius, Vorrang des
Tipps, Festhalten durch „Weg zeigen“, Sprung auf den nächsten nach dem
Sammeln, ausgeblendet bei Jagd und im Rundgang. Die beiden offenen Punkte
aus P27b sind zu: „Ziel außerhalb des Bildes“ gilt jetzt für jedes „Weg
zeigen“, und nah dran gibt es keinen Pfeil mehr, wie in der Quelle.

- **Keine Speicherung.** Der Schreibzugriff auf `fact_nfb_collapsed` ist
  tot, weil ihn niemand liest; er ist nicht nachgebaut. Fund in der Quelle,
  harmlos. Ob die Wahl über Neustarts halten soll, ist eine Produktfrage an
  Janek; gebaut ist „startet immer eingeklappt“.
- **Freigabe und Gruppen-Pool fehlen** in der Regel, weil es beides im
  Neubau nicht gibt. Dafür gilt eine Kennung, die keine Zahl ist, nie als
  nächster Fakt, aus demselben Grund wie beim automatischen Sammeln.
- **Im Rundgang zeigt auch ein Ballon-Tipp keine Karte mehr.** Das ist die
  Quelle (`:5924`); bis P27c stand sie im Neubau in beiden Modi. Die blaue
  Tour-Karte gibt es noch nicht.
- **Nicht gebaut:** der Ring um den Marker des Fakts, der unten steht
  (`fact-target-style`, `sm:4955-4966`), und die Geschichte des Tages
  (`:5929-5942`). Beides fehlt im Neubau auch sonst. Nachgetragen: die
  Geschichte des Tages mit P54, der Ring mit P65 (`p65-kartenbild.md`).
- **Die Fahrt in die Übersicht kommt einen Umlauf später.** Ob das Ziel im
  Bild steht, sagt hier die asynchrone Projektion des Hosts, in der Quelle
  ein synchrones `project`. Ändert sich in der Lücke der Fakt oder der Weg,
  fährt nichts.
- **Reduzierte Bewegung** schaltet auch die alte Einblendung der Karte beim
  Tipp ab, nicht nur `nfbPillIn` und `nfbCardIn`. Sonst wechselte der Baum
  der Karte, wenn `nfbCardIn` nach 400 ms endet, und sie blendete neu ein.
- **Wischen über einen `Listener`** statt eines Wisch-Erkenners, wie
  `touchstart`/`touchend` der Quelle; er konkurriert nicht mit dem Tipp.
- **Nur die helle Pille**, `mapDark` wird in der Quelle nie wahr.
- **Die Karte baut sich mit jeder Ortung neu**, nicht mehr nur, wenn eine
  Karte steht: Pille und nächster Fakt hängen an der Ortung.
