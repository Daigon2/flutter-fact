# P22 Geschichte des Tages in der App

Stand 18.12.2026. Entscheidung J5: Daily als Feed wie die PWA am Stand
`e24d67d` (25.10.2026), Gäste dürfen raten, keine Münzen. Quelle in der PWA:
`daily-story.jsx`, `daily-strings.jsx`, Einbau in `screen-wallet.jsx:916-922`,
`screen-map.jsx:2212-2223` und `app.jsx:830-838`, `:956-960`.

## Was gebaut ist

**Server**, Migration `20261218090000_daily_feed.sql`, keine neue Tabelle:

- Eine Geschichte ist verfügbar, wenn eine ihrer Fassungen bis heute geplant
  war oder wenn sie veröffentlicht und nie geplant ist (die „Reserve“ der PWA).
  Was für einen späteren Tag geplant ist, bleibt bis dahin zu.
- `get_daily_feed(p_language, p_exclude, p_limit)` für Gast und Konto: heute
  (wie `get_daily_story`), bis 50 offene Geschichten ohne Lösung, für ein Konto
  der Kurzverlauf (`answered`). Reihenfolge wie `dailyFeedOrder`
  (`daily-story.jsx:166-180`): Reiz absteigend, je Tag gemischt, nie zweimal
  dieselbe Stadt hintereinander, auch nicht direkt nach heute.
- `reveal_daily_guess` nur für `anon`: wertet einen Tipp aus wie
  `submit_daily_action` und liefert Auflösung in beiden Sprachen, speichert
  nichts. Die Funktion weist jede Anfrage mit Kennung selbst ab.
- `submit_daily_action` und `get_daily_story` nehmen jetzt auch
  Reserve-Geschichten an. Die Auswertung steht in `private.daily_evaluate`, die
  beide Wege benutzen.

**App**, Feature `lib/features/daily/`:

- Vollbild `/daily` (`DailyPage`): Ratefrage, „Direkt lesen“, Stempel,
  Ergebniszeile, Geschichte mit Quelle, Woche und drei Zahlen, „Nächste
  Geschichte“. Ende des Feeds mit „Zurück zur Karte“.
- Zeile „Geschichte des Tages“ oben im Reisebuch (`DailyTodayRow`), wie
  `DailyTodayRow` der PWA.
- Ablauf in `DailyWalk` (Domain): heute zuerst, dann der Feed, jede vierte
  Feed-Karte ein Rätsel, sonst Lese-Karten; nie eine Geschichte zweimal; ohne
  Plan oder wenn die geplante früher gelesen wurde, wird die erste offene zur
  Geschichte von heute (`dailyStoryLineup`, `:49-79`).
- Gast: Tipp über `reveal_daily_guess`, Eintrag am Gerät unter
  `fact_daily_answers` mit Kennung und Zeitpunkt. Beim Anmelden
  (`dailyHandoverProvider`) geht jeder Eintrag mit genau dieser Kennung über
  `submit_daily_action` hoch. Was ankommt oder nie ankommen kann, verschwindet
  aus der Gast-Liste; ohne Netz bleibt der Rest und geht beim nächsten Öffnen
  hoch.
- Konto: alles kommt vom Server, am Gerät liegt kein Daily-Eintrag eines
  Kontos. Sitzung und Feed hängen am Kontoschlüssel (E-100).
- Ohne Netz: kein Ladekreis ohne Ende (15 s Grenze, dann Meldung und Knopf),
  der gewählte Tipp bleibt stehen, die Wiederholung trägt dieselbe Kennung.

## Abweichungen von der PWA

| PWA | Hier | Grund |
|---|---|---|
| Lösungen im Bündel, Auswertung am Gerät (`daily-stories.jsx`, `daily-story.jsx:617-626`) | nur der Server wertet aus | E-144 |
| Feed enthält auch für später geplante Geschichten (`:166-170`) | bleiben bis zu ihrem Tag zu | E-145 |
| Tag nach der Uhr des Geräts (`dailyDayNo`, `:33-36`) | Daily-Tag des Servers, Wechsel um 4 Uhr, Zone des Kontos | Dairens Schema |
| Sheet über der Karte, auch vom Reisebuch aus | eigene Route über dem Ausgangsort | weniger Umweg; „Zurück zur Karte“ am Ende bleibt |
| Übergabe der Gastzeit: Server-Tag = Tag des Ratens | Server-Tag der Übergabe, Ratezeit in `client_recorded_at` | Schema setzt `server_day` selbst, D20 |

## Nicht gebaut

(„Schon gelesen“ je Stadt ist seit P63 gebaut, `p63-reisebuch.md`.) Teilen
als Bild (J49). Stadt-Auswahl, Reiseliste, „Mehr über …“, der Hinweis zum
gesammelten Fakt, Fortsetzen und die Zone des Kontos sind seit P64 gebaut
(`p64-daily.md`).

## P54 Eingänge auf der Karte

Stand 18.12.2026, J41 Möglichkeit 1. Quelle: `daily-story.jsx:86-93`,
`:257-413`, `screen-map.jsx:4994-4997`, `:5926-5942`, `index.html:105-136`,
`screen-profil.jsx:2007-2029`.

- **Goldener Ballon** neben der Figur (`MapDailyBalloon`), etwa 25 m
  nordöstlich verankert, springt erst nach 250 m mit; ohne Ortung in der
  Kartenmitte. Schild „Heute“, nach dem Beantworten „Mehr“; ist auch der
  Feed leer, klein mit Haken und still. Schwebt, pulst und ploppt auf; bei
  reduzierter Bewegung steht er still. Tippfläche 56 × 74.
- **Wann er steht** (`showsDailyBalloon`): Geschichte für heute geladen,
  Schalter an, ab dem zweiten App-Start oder mit einem gesammelten Fakt (ohne
  gesehenes Tutorial erst ab dem dritten), kein Tutorial offen, keine Jagd.
  Dazu der Moment der PWA: nur nach einer Pause (über drei Stunden oder ein
  neuer Tag ab 4 Uhr), und weg, sobald man 150 m losläuft. **Abweichung
  (E-546):** ungelesen steht er auch nach einem Neustart ohne Pause da. Sonst
  gäbe es mit einem nächsten Fakt keinen Weg zur Geschichte auf der Karte.
- **Karte unten** (`MapDailyCard`) statt der Fakten-Karte, nach
  `showsDailyCard`: nur ohne nächsten Fakt (E-511), kein Ballon angetippt,
  nicht für heute ausgeblendet, dieselbe Freigabe wie der Ballon. Fehlen
  Standort oder Fakten, wartet sie 4 s (`mapDailySearchPatience`) und kommt
  dann. Eine spätere Ortung zieht sie nicht weg (`keepsDailyCard`, E-546): sie
  weicht erst, wenn jemand sie öffnet, einen Ballon antippt, an einem Fakt
  ankommt oder 150 m geht. Das Kreuz blendet sie bis zum nächsten Server-Tag
  aus.
- **Schalter im Profil** (`DailyMapSwitch`), für Gast und Konto. Je Gerät wie
  in der PWA (`fact_daily_balloon`); `set_account_preferences` kennt nur
  Sprache und Heimatstadt, ein Serverfeld wäre eine Schemaänderung ohne
  Anlass. Die Zeile im Reisebuch bleibt auch bei Schalter aus.
- **Verdrahtung:** `discovery` kennt `daily` nicht. Es fragt mit
  `mapDailyInviteProvider`, `lib/app/daily/map_daily_composition.dart`
  antwortet aus demselben `dailyFeedProvider` wie das Reisebuch (kein zweiter
  Netzweg). Feed lädt, scheitert oder hat kein Heute: kein Ballon, keine Karte.
  Ballon und Karte beobachten selbst; `MapPage` baut dafür nie neu.
- **Gerät:** `fact_daily_sessions` (zählt `bootstrap()` je Start),
  `fact_daily_hidden` (Server-Tag), `fact_daily_last_active`.

| PWA | Hier | Grund |
|---|---|---|
| „Für heute ausblenden“ nach der Uhr des Geräts | bis zum nächsten Daily-Tag des Servers | derselbe Tag, an dem die Geschichte wechselt |
| Stadtbild in der Kachel der Karte (`dailyCityVisual`) | Verlauf wie die Zeile im Reisebuch | es gibt noch keine Stadtbilder in der App |
| Ballon dreht sich und glänzt (`dailySpin`, `dailyShine`) | schwebt, pulst, ploppt | Aufwand; J44 |
| Ballon alle 3 s nachgefasst, Zeitstempel bei jedem Nachfassen | ereignisgesteuert, Zeitstempel beim Weggehen | kein Takt im Hintergrund |

**Nicht gebaut:** Testschalter `?daily=1`, Gruppen- und Teammodus (gibt es in
v1 nicht), Drehen und Glänzen des Ballons (J44, Möglichkeit 1).

### P56 Sprechblasen am Ballon

Stand 18.12.2026, J44 Möglichkeit 1. Quelle: `daily-story.jsx:19-20`,
`:289-301`, `:350-360`, `index.html:124-128`, Texte `daily.balloon.intro`,
`daily.balloon.today` und `daily.mystery` (alle schon in der PWA, kein neuer
Text).

- **Was er sagt** (`mapDailyBubbleFor`): 1,2 s nachdem der Ballon steht, beim
  allerersten Mal „Jeden Morgen schwebt hier eine neue Geschichte. Tipp
  drauf!“ für 6,5 s, danach einmal am Tag „Heute: {Stadt}“ für 3,5 s. Nach
  dem Beantworten schweigt er. Fragt die Geschichte nach der Stadt, steht
  dort „Rätselstadt“, nie der Name.
- **Gemerkt** je Gerät wie in der PWA: `fact_daily_intro_seen` und
  `fact_daily_bubble_day` (`KeyValueMapDailySpeechStore` in `discovery`). Die
  Erklärung zählt zugleich als Blase des Tages.
- **Die Blase gehört zum Ballon:** steht er nicht, gibt es keine; geht er,
  geht sie mit. Bei reduzierter Bewegung erscheint sie ohne Einblenden.
- **Verdrahtung:** `MapDailyInvite.day` trägt den Server-Tag des Feeds, sonst
  nichts Neues über die Grenze zu `daily`.

| PWA | Hier | Grund |
|---|---|---|
| Blase mit `aria-hidden` | eigener Knoten, beim Erscheinen vorgelesen | E-153 |
| verschwindet nach 3,5 oder 6,5 s | mit Screenreader bleibt sie, solange der Ballon steht | WCAG 2.2.1 |
| „gesehen“ gemerkt, sobald die Blase geplant ist | erst, wenn sie erscheint | wer in den 1,2 s losging, sah die Erklärung nie |
| Tag nach der Uhr des Geräts ab 4 Uhr | Server-Tag der Geschichte, ohne ihn der Tag am Gerät | zwischen Mitternacht und 4 Uhr kam sonst die neue Geschichte ohne Blase |
| Stadt ohne Namen: „Heute: “ mit der Kennung der Stadt (`dailyCityName`, `:111-115`) | keine Blase | eine Kennung ist kein Name |

## Offen

- D20: Feed-Regel, Raten als Gast und der Tag der Übergabe.
- J41: vier neue Texte (`daily.loadFailed`, `daily.sendFailed`,
  `daily.gone`, `daily.none` in der Ergänzungsdatei).
- Inhalte: die Datenbank hat noch keine Daily-Geschichte, der Seed auch nicht.
- Migration live erst mit D2.
