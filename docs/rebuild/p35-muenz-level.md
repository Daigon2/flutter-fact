# P35 Münz- und Level-Blase

Spezifikation und Bauprotokoll für P35 aus `docs/rebuild/queue.md`
(Schritt 19). Quelle ist die PWA am Stand HEAD (16.12.2026), Pfade relativ
zu `02_Frontend/app/`. Die Commits aus `docs/rebuild/pwa-delta-2026-10.md`,
Zeile „Münzen und Level als Sprechblase“: `148f148` (23.10.2026, die Blasen)
und `d555f66` (17.10.2026, Umbau der Kartenleiste, an der sie hängen).

## Was die PWA zeigt

| Was | Datei:Zeile |
|---|---|
| Rahmen der Blase `MapInfoPop`: 280 breit (höchstens Breite minus 24), rechts 12, Ecken 16, Innenabstand 14/14/12, Rand 1 px, Schatten `0 10px 30px`, Pfeil 14 x 14 um 45 Grad | `screen-map.jsx:814-833` |
| Einblenden `mapPopIn`: 0,18 s, von Deckkraft 0, Maßstab 0,85, 4 px höher, Ursprung am Pfeil | `index.html:87`, `screen-map.jsx:822-823` |
| Münz-Pille und Level-Ring als Knöpfe | `screen-map.jsx:907-960` (`MapXPStrip`), `:952` |
| Antippen schaltet um: dieselbe Blase zu, die andere auf | `screen-map.jsx:5043-5044` |
| Jeder Tipp daneben schließt, der Tipp geht trotzdem durch; Tipps auf Pille und Ring zählen nicht als daneben | `screen-map.jsx:4694-4704` |
| Münz-Blase: `map.coinsExplain`, darunter „Zum Kiosk ›“ | `screen-map.jsx:5046-5056` |
| Level-Blase: Symbol, `map.levelPop.title` („Level {n} · {name}“), Balken mit Prozent, `map.levelPop.toNext` oder `level.maxed`, „Alle Level ansehen ›“ | `screen-map.jsx:5057-5081` |
| „Noch N“: `max(1, ceil((nächste Schwelle − XP) / COLLECT_XP))` | `screen-map.jsx:5059-5061` |
| Level-Tabelle mit Namen DE/EN und Symbol | `storage.jsx:335-346` |
| `COLLECT_XP: 10` | `storage.jsx:372` |
| `getLevelInfo` (`xp` im Ergebnis ist die eigene XP-Zahl, nicht die Schwelle) | `storage.jsx:394-401` |
| Namenswahl nach Sprache | `storage.jsx:362-366` |
| „Alle Level ansehen“ wechselt ins Profil und öffnet dort das Blatt „Dein Weg“ | `app.jsx:334-339`, `screen-profil.jsx:1411-1423` |
| Blatt „Dein Weg“ `ProfLevelPath`: jedes Level mit Symbol, Name, „Level n“, „Du“, „Erreicht“ oder „Noch n Geschichten“, Chips für Münzen, Titel, Kiosk-Teile, Knopf „Zum Kiosk“ | `screen-profil.jsx:1197-1268` |
| Texte DE / EN | `translations.jsx:982-987, 996, 1270, 1408-1437` / `:2409-2414, 2423, 2697, 2835-2864` |

## Woher die Zahlen kommen

- **Münzen und XP** vom Server seit P09: `shownProgressProvider` in
  `lib/features/progression/application/progress_providers.dart:31`.
- **Levelschwellen** aus dem Dart-Domain `lib/features/progression/domain/level.dart`
  (`levelThresholds`, 0 bis 2000), wortgleich mit `storage.jsx:335-346`. Der
  Server kennt keine Levelkurve; `public.progress_totals` liefert nur XP.
- **XP je Geschichte** ist die Regel `discover` auf dem Server:
  `configure_discovery_reward_rule(50, 10, 10, …)` in
  `supabase/migrations/20261023124500_discovery_rewards.sql:60`. Die Konstante
  `xpPerStory` im Domain ist per Test an diese Zeile gebunden, wie
  `MapPage.collectCoinAmount` an die 50.

## Was gebaut ist

- `storiesToNextLevel(xp)` und `storiesUntilLevel(xp, level)` als reine
  Funktionen im Domain, `null` im letzten Level.
- `levelTiers`: Name DE/EN und Symbol je Level aus `storage.jsx:335-346`,
  als Domänendaten wie die Trophäen (`Trophy.labelDe/labelEn`). Die PWA führt
  die Namen nicht als i18n-Schlüssel.
- Münz-Pille und Level-Ring sind Knöpfe mit Ansage (`map.coinsAria`,
  `map.levelAria`). Die Blase hängt per `LayerLink` unter dem angetippten
  Element, 6 px Abstand wie `top: 98` und `146` der Quelle, und wandert mit,
  wenn die Pille mit der Systemschrift wächst.
- Schließen: Tipp daneben (`TapRegion`, der Tipp geht weiter an die Karte),
  erneuter Tipp auf dasselbe Element, Wechsel auf das andere.
- „Alle Level ansehen“ öffnet das Blatt „Dein Weg“ als Anzeige.
- „Bewegung reduzieren“: die Blase steht ohne Einblenden.

## Abweichungen, jede mit Grund

1. **Kein Knopf „Zum Kiosk“** in der Münz-Blase (J3): den Kiosk gibt es erst
   mit P44. Ein Knopf ins Leere wäre schlechter als keiner.
2. **„Dein Weg“ ohne Münz-Chips, ohne Kiosk-Teile, ohne Kiosk-Knopf, ohne den
   Untertitel `level.pathSub`** (J4): ein Aufstieg zahlt im Neubau noch keine
   Münzen. „+50“ an einem Level, das nichts gutschreibt, wäre derselbe Fehler
   wie E-44 (versprochen, nicht gebucht). `level.pathSub` sagt „Jedes Level
   bringt Coins“ und fällt aus demselben Grund weg. Frage J12.
3. **„Dein Weg“ öffnet über der Karte**, nicht im Profil. Die Quelle wechselt
   den Tab und öffnet das Blatt dort; wer es schließt, steht dann im Profil
   statt auf der Karte, von der er kam. Das Profil hat das Blatt im Neubau
   noch nicht (P40); es bekommt dasselbe Widget.
4. **Der Münz-Text bleibt wie in der Quelle**, auch der Satz über den Kiosk.
   Er ist der ganze Inhalt der Blase, und nach der Empfehlung zu J3 kommt der
   Kiosk in v1. Teil von J12.

## Tests

- `test/features/progression/domain/level_test.dart`: „Noch N“ an allen
  Grenzen (0, 39, 40, 41, 49, 50, 1999, 2000, weit darüber), `levelTiers`
  gleich `levelThresholds`, `xpPerStory` gleich der Migration.
- `test/features/discovery/presentation/widgets/map_info_bubble_test.dart`:
  Öffnen, Umschalten, Schließen per Tipp daneben und per zweitem Tipp, kein
  Kiosk-Knopf, „Noch N Geschichten bis …“ in DE und EN, Einzahl, höchstes
  Level, „Alle Level ansehen“ öffnet „Dein Weg“, „Bewegung reduzieren“,
  Systemschrift 2.0 auf 320 px.
- `test/features/progression/presentation/widgets/level_path_sheet_test.dart`:
  alle zehn Level, „Du“, „Erreicht“, „Noch n“, keine Münz-Chips, kein
  Kiosk-Knopf, DE und EN.
