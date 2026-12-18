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

Ballon und Karte auf der Karte, „Schon gelesen“ je Stadt, Schalter im Profil
(J41); Stadt-Auswahl „Mehr aus einer Stadt“, Teilen als Bild, Reiseliste,
„Mehr über …“, Hinweis „kennst du schon“ beim Sammeln, Fortsetzen nach zehn
Minuten. Zeitzone des Kontos setzen (`set_daily_timezone`) ruft die App nicht
auf; es gilt Europe/Berlin.

## Offen

- D20: Feed-Regel, Raten als Gast und der Tag der Übergabe.
- J41: Einstiege auf der Karte und vier neue Texte (`daily.loadFailed`,
  `daily.sendFailed`, `daily.gone`, `daily.none` in der Ergänzungsdatei).
- Inhalte: die Datenbank hat noch keine Daily-Geschichte, der Seed auch nicht.
- Migration live erst mit D2.
