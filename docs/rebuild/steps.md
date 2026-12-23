# Die 50 Schritte auf einen Blick

Stand 15.12.2026. Eine Zeile je Schritt. Diese Tabelle ist die Übersicht;
**was als Nächstes gebaut wird, steht in `docs/rebuild/queue.md`**, nicht hier.
Belege, Messungen und Abweichungen je Schritt stehen weiter in
`REBUILD_STATUS.md` im Abschnitt der jeweiligen Phase.

## Wie die Spalten zu lesen sind

- **Status** übernimmt die Kästchen aus `REBUILD_STATUS.md`
  (`[x]` fertig, `[~]` in Arbeit, `[ ]` offen, `[!]` gesperrt). Zwei Zusätze:
  - **lokal fertig, Server fehlt:** Oberfläche und Logik stehen, aber nichts
    davon erreicht die Datenbank. Betrifft 20, 22 und 31.
  - **nach v1:** geparkt nach Entscheidung E3 (15.12.2026): keine Gruppen-Jagd,
    keine Teams, Touren, KI-Guide, Kommentare, Bewertungen und Rallye in
    Version 1. Das ursprüngliche Kästchen steht in Klammern dahinter. Seit dem
    23.12.2026 werden auch diese Schritte gebaut (P124 bis P131), hinter Schaltern.
- **Server-Schnittstelle** nennt die View oder RPC aus Dairens Schema
  (`supabase/migrations/`, ADR-011), an die der Schritt gehört. „keine" heißt:
  der Schritt braucht keinen Server. „fehlt: …" heißt: das Schema hat dafür
  noch nichts, die Lücke ist ein Paket in der Warteschlange.
- **Besitzer** ist der Ort im Code, dem der Schritt gehört
  (`lib/features/<name>` oder ein anderer Baum unter `lib/`), nach
  `docs/architecture/domain-map.md` und `lib/features/README.md`.

## Der Stand in einem Satz

35 von 50 Kästchen stehen auf `[x]`. Davon sind drei nur lokal fertig, und
**kein einziger Schritt schreibt bisher auf den Server**: Sammeln, Merken und
Münzen leben im Gerät. Deshalb gilt seit dem 15.12.2026 „Server zuerst" (E1),
Pakete P06 bis P11.

## Tabelle

| Schritt | Titel | Status | Server-Schnittstelle | Besitzer |
|---|---|---|---|---|
| 1 | Projekt-Gerüst | fertig | keine | `lib/app` |
| 2 | Pakete festgenagelt | fertig | keine | `pubspec.yaml` |
| 3 | Design-Tokens | fertig | keine | `lib/core/theme` (seit P18) |
| 4 | i18n-Fundament | fertig | keine | `lib/core/localization` (seit P18), `tool/generate_i18n.dart` |
| 5 | Datenmodell und Supabase-Client | fertig | `public.facts` (Spaltenvertrag gegen den Mapper: P05) | `facts` |
| 6 | App-Shell | fertig | keine | `lib/app` |
| 7 | Startbildschirm | fertig | keine | `identity` |
| 8 | Audio-Aktivierungsdialog | fertig | keine | `settings` |
| 9 | Anmeldung | fertig | Supabase Auth, `public.profiles` | `identity` |
| 10 | Registrierung | fertig | `check_username`, `set_username`, `set_account_preferences` (Regeln angleichen: P06) | `identity` |
| 11 | Tutorial-Overlay | fertig | keine | `lib/app/onboarding` |
| 12 | MapLibre mit gebackenem Stil | fertig | keine | `lib/map` |
| 13 | Kamera-Verhalten | fertig | keine | `lib/map` |
| 14 | Kompass-Rotation | fertig (am Gerät ungeprüft) | keine | `lib/map`, `lib/services/orientation` |
| 15 | Cluster-Layer und Antippen | fertig | `public.facts` | `discovery` |
| 16 | Einzel-Marker | fertig | `public.facts` | `discovery` |
| 17 | Münz-Proximity-Animation | fertig | keine | `discovery` |
| 18 | 3D-Avatar | fertig | keine | `lib/map/presentation/avatar` |
| 19 | Top-Chrome | fertig | keine | `discovery` |
| 20 | Sammel-Erlebnis | **lokal fertig, Server fehlt** | `collect_fact`, offline `record_offline_collection` (P07, P08) | heute `facts` (`collected_facts_store.dart`), Ziel `collection` |
| 21 | Fakt-Akte | fertig | `public.facts` | `facts` |
| 22 | Sammel-Enthüllung | **lokal fertig, Server fehlt** | `collect_fact`, `record_offline_collection`; Belohnung aus der Server-Antwort (P08) | heute `facts`, Ziel `collection` |
| 23 | Akte-Interaktion | gesperrt `[!]`; Zitat-Tipp und Merken fertig (P09c), Kommentare **nach v1** | `set_saved`, `public.saved_facts` (P09); Kommentare: keine (nach v1) | `facts` |
| 24 | Damals/Heute | offen; Empfehlung nach v1 (J50), Bilder hängen an D4 | keine im Schema; Daten kuratiert aus `damals-heute.jsx` | `facts` |
| 25 | Audio-Dienst | fertig | keine | `lib/services/speech` |
| 26 | Karten-Audio-Kopplung | fertig | keine | `discovery`, `lib/services/audio` |
| 27 | Rätsel-Sheet mit vollem Mapping | fertig | `get_fact_puzzles` (P13), seit P21 angebunden | `puzzles` |
| 28 | Alle Rätseltypen | fertig (P21); Foto-Rätsel nicht in v1 | `submit_puzzle_answer` (P13), seit P21 angebunden | `puzzles` |
| 29 | Hinweis im Rätsel | fertig (P21) | `get_puzzle_hints`, `buy_puzzle_hint` (P15) | `puzzles` |
| 30 | Auflösungs-Bildschirm | fertig (P21) | `submit_puzzle_answer` liefert Erklärung und Coins | `puzzles` |
| 31 | Hinweis-Ökonomie | fertig für Rätsel-Tipps (P21) und den ersten Weg-Hinweis (P52); aufgedeckte Weg-Hinweise überstehen seit P21b einen Neustart, gekaufte warten auf D17 | `get_puzzle_hints`, `buy_puzzle_hint`; `facts.next_hints`; für weitere Weg-Hinweise fehlt der Server (D17) | `challenges`, `progression` |
| 32 | Punkte gegen Münzen | gesperrt `[!]` (E-19) | `buy_puzzle_hint` (P15); Betrag bestimmt nie der Client | `progression` |
| 33 | Assistent | fertig | keine | `challenges` |
| 34 | Solo-Setup | fertig | keine | `challenges` |
| 35 | Hotspot-Auswahl | fertig | keine | `challenges` |
| 36 | Phasen-Maschine | fertig; übersteht seit P21b einen Neustart (Nutzlast Fassung 3, je Konto) | keine (Jagd lokal, ADR-007) | `challenges` |
| 37 | Active-UI, Jagd-Pille | fertig | keine | `challenges` |
| 38 | Rätsel und Ökonomie in der Jagd | fertig (P21) | `submit_puzzle_answer`, `collect_fact` | `challenges`, `puzzles` |
| 39 | Pause und Ergebnis | fertig; Fortsetzen nach Neustart seit P21b (E-65 behoben) | keine; die Jagd selbst bringt keine Coins | `challenges` |
| 40 | Gruppen-Flow | **nach v1** (`[ ]`) | keine im Schema (ADR-009 beschreibt Realtime) | `challenges` |
| 41 | Tour-Setup | **nach v1** (`[!]`) | keine im Schema | `tours` |
| 42 | Route (OpenRouteService) | **nach v1** (`[!]`) | keine im Schema | `tours` |
| 43 | Tour-HUD | **nach v1** (`[ ]`) | keine im Schema | `tours` |
| 44 | Hinweis und Rätsel in der Tour | **nach v1** (`[!]`) | keine im Schema | `tours`, `puzzles` |
| 45 | Bibliothek | fertig | `public.collected_facts`, `public.facts` (noch nicht angeschlossen) | `collection` |
| 46 | Cover und Illustrationen | fertig | keine | `collection` |
| 47 | Kapitel und Lesemodus | fertig; „Frag Claude" (E-83) **nach v1** | `public.collected_facts`, `public.facts` (noch nicht angeschlossen) | `collection` |
| 48 | Rangliste | fertig (P10, P24); Migration noch nicht live (D2), am Gerät nicht angesehen | `get_ranking`, `get_my_ranking` je Stadt und Woche (`20261218110000_ranking_city_week`), `get_player_card` | `progression` |
| 49 | Medaillen (statt Trophäen) | fertig (P23); Migration noch nicht live (D2), Vitrine fehlt | `get_my_medals`, Vergabe per Trigger (`20261218100000_medal_tiers`), Vitrine über `set_showcase_medal`, `get_player_card` | `progression` |
| 50 | Creator und Paritäts-Sweep | Creator ohne Foto gebaut (P66, `p66-creator.md`), nur lokal; Paritäts-Sweep erledigt (P55); Foto D23, Freigabe D27 | `save_submission`, `transition_submission`, `list_my_submissions`, `get_my_submission`; fehlt: Storage für Fotos | `creator` |

## Was nicht in dieser Tabelle steht

- **Pakete ohne eigenen Schritt:** Konto löschen (P14, fertig, live erst mit D2),
  öffentliche Städteliste (P12), Englisch als Grundsprache (P16, fertig), Daily
  (P22, fertig, nur lokal: `get_daily_feed`, `reveal_daily_guess`,
  `submit_daily_action`, `get_daily_story`; Zeile im Reisebuch und `/daily`;
  P54: Ballon und Karte auf der Karte, Schalter im Profil; P56: seine
  Sprechblasen, vorlesbar), Nähe-Regeln als Domäne (P17, fertig, ohne
  Server: `discovery/domain/fact_proximity_rules.dart`, E-154), Import-Zyklus
  (P18, fertig: Theme und Strings in `lib/core/`, Navigation als Rückruf,
  Regel 27 im Architektur-Check), Overrides als Liste (P19, fertig:
  `productionOverrides` trägt auch einen `ProviderContainer` ohne Widget),
  Prüfer (P20, fertig: i18n-Scan, Barrierefreiheit auf sechs Seiten, Fakes in
  `test/support/`; E-155), Kontrast und Tippflächen (P57, fertig: eigene
  Textfarben nach J45, 48er Tippflächen nach J46, alle Prüfungen auf allen
  Hauptseiten und der Registrierung; E-156), Schrift auf Markenflächen (P58,
  fertig: J47, Kopfkarte `#B8300A` nach `#8E1E05`, Buchrücken wählen die
  Schrift nach der Stadtfarbe, Ortszeile auf dunkler Unterlage; keine
  Ausnahme mehr in der Kontrastprüfung), Kommentar-Abbau (P25, fertig:
  Kommentare sagen das Warum, Geschichte steht in der Doku,
  `p25-kommentare.md`), Kontowechsel ohne Datenreste (P59, fertig: 22
  kontobezogene Zustände inventarisiert und mit A auf Gast und A auf B
  geprüft, drei Lecks behoben, E-159, `p59-kontowechsel.md`), Abgleich mit
  der Web-App (P55, fertig: 139 PWA-Funktionen geprüft, 35 fehlen, daraus
  P60 bis P66 sowie J49 bis J51 und D23, `p55-abgleich.md`), Profil mit
  Pass, Design und Figur (P60, fertig: Name, Fakten, Münzen und Lese-Serie im
  Pass, hell und dunkel am Gerät, Figur bis auf die Karte; E-160, J52,
  `p60-profil.md`), Audio-Einstellungen im Profil (P61, fertig: Modus,
  Tempo, Stimme, Kopfhörer und Hilfe wirken auf jeden Vortrag, am Gerät
  gespeichert, Tempo nie verdoppelt; E-161, J53, `p61-audio.md`),
  Medaillen-Reste (P62, fertig: Vitrine auf dem Server, kleine Vitrine in
  Pass und Rangliste, Rahmen in Medaillenfarbe, Hinweis je Stufe genau
  einmal, Stempel am Buchdeckel; E-162, E-163, J54, D24, `p62-medaillen.md`),
  Reisebuch-Reste (P63, fertig: Lücken-Zeile mit Flug zur Stadt, „N in der
  Stadt“, „Schon gelesen“ je Stadt aus dem Server-Verlauf, Intro erneut;
  E-164 bis E-166, J55, D25, `p63-reisebuch.md`),
  Daily-Reste (P64, fertig: Reiseliste je Konto, „Mehr aus einer Stadt“,
  „Mehr über …“, Hinweis zum gesammelten Fakt, Fortsetzen nach zehn Minuten,
  Zone des Kontos über `set_daily_timezone`; E-167 bis E-169, D26, J56,
  `p64-daily.md`),
  Kartenbild (P65, fertig: Himmel und Vignette hell und dunkel, Stadtkugeln
  unter Zoom 11 mit Flug, Ring am Ballon der Karte unten; Kachelfehler nicht
  baubar; E-170 bis E-173, J57, `p65-kartenbild.md`),
  Kiosk und Level-Münzen auf dem Server (P44a, nur lokal fertig: 28 Teile zu
  Preisen der PWA, Kauf über `buy_cosmetic_item`, Level 2 bis 10 zahlen je
  einmal 50 bis 1000 Münzen, Nachzahlung; E-179, E-180, D28, D29,
  `p44-kiosk.md`),
  Kiosk in der App (P44b, fertig: Kauf mit Serverpreis und wiederholbarer
  Operation, Anziehen, Anprobe in 2D, Gäste sehen den Katalog aus dem Bundle,
  Level-Hinweis je Level; E-181 bis E-185, J60, D30; sichtbare Wirkung der
  Teile folgt mit P44c),
  Gekauftes sichtbar (P44c, fertig: 3D-Figur trägt Hemd, Kopf, Brille,
  Rucksack, Schal und Mantel auf der Karte und in der Anprobe, Rahmen und
  Titel im Profil, Titel in der eigenen Ranglistenzeile; E-183 behoben,
  E-186, E-187, J61, D31),
  Spur, Funkeln, Einband und Sticker (P44d, fertig: Spur als Linie hinter
  der Figur hell und dunkel, Funkeln beim Sammeln ohne „Bewegung
  reduzieren“, Einband färbt Regal, Deckel, Kapitel und Leser, Sticker nach
  Besitz auf Deckel und Rücken, Unterzeilen der PWA unter jeder Abteilung;
  E-188 bis E-190, J62, J63),
  Kontrast-Reste (P67, fertig: Rangliste, Leser und vierzehn weitere
  Oberflächen hell und dunkel unter der vollen Kontrastprüfung; E-186 und
  E-190 behoben, E-191 bis E-196, J64).
  Sie stehen nur in
  `docs/rebuild/queue.md`.
- **Die Titel** sind die aus `REBUILD_STATUS.md`, wo nötig ins Deutsche
  übertragen. Der Wortlaut des Plans steht in `08_Flutter/REBUILD_PLAN.md` im
  Lese-Repo.

## Pflege

Wer einen Schritt oder ein Paket abschließt, ändert hier die Zeile und in
`REBUILD_STATUS.md` das Kästchen, im selben Commit. Weichen beide voneinander
ab, ist das ein Fehler in der Doku und kein zweiter Stand.
