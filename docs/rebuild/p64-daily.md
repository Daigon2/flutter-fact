# P64 Daily-Reste: Reiseliste, Stadt-Auswahl, „Mehr über …“, Fortsetzen, Zone

Stand 19.12.2026. Quelle in der PWA (Stand `e24d67d`, 25.10.2026):
`daily-story.jsx:95-105` (`factTripWish`), `:494-524` (Fortsetzen),
`:592-613` (Stadt-Auswahl, „Mehr über …“), `:668-678`, `:895-924`,
`:968-1001`, `screen-city-intro.jsx:435-456`. Zeilen im Abgleich:
`p55-abgleich.md`, Geschichte des Tages.

## Was gebaut ist

Keine Migration, kein SQL. Neu am Gerät: die Reiseliste je Gast oder Konto
und je Konto die Fassung der Zone. Alle Texte gab es schon in der PWA.

- **Reiseliste.** Unter der aufgelösten Geschichte „♡ Stadt für meine Reise
  merken“, danach „♥ Stadt gemerkt“, mit Meldung „Rom ist auf deiner
  Reiseliste“. Darunter „Deine Reiseliste“ mit allen gemerkten Städten, auch
  am Ende des Feeds; Antippen öffnet das Intro der Stadt, ohne Intro fliegt
  die Karte hin. Im Intro, das aus der Geschichte geöffnet wird, steht ohne
  nahen Fakt am Ende „Stadt für meine Reise merken“ statt „Los geht's“.
  Gast unter `fact_trip_wishlist` (Schlüssel der PWA), Konto unter
  `fact_trip_wishlist.<Konto>`; das Abmelden löscht die des Kontos, beim
  Anmelden wandert die des Gastes ins Konto (J56).
- **„Mehr aus einer Stadt“.** Nach der Auflösung die Städte mit offenen
  Geschichten, die meisten zuerst, mit Zahl. Eine Wahl holt die nächste
  Karte aus der Stadt, danach geht es dort weiter, bis sie leer ist; der
  Rätsel-Takt läuft mit. Die Kopfzeile sagt „Mehr aus dieser Stadt“, „Alle
  Städte“ hebt die Wahl auf. „Welche Stadt?“-Fragen fallen heraus, wie in der
  Quelle. Eine neue Karte beginnt oben.
- **„Mehr über {Stadt} →“** nur für Städte mit Intro. Das Intro liegt über
  der Geschichte; führt es zu einem Fakt, geht es auf die Karte.
- **„Hast du schon vor Ort gesammelt ✓“**, wenn der Fakt hinter der
  Geschichte (`fact_id` der Auflösung) gesammelt ist.
- **Fortsetzen.** Wer das Vollbild schließt und binnen zehn Minuten
  wiederkommt, sieht dieselbe Karte mit Auflösung, ohne neue Abgabe. Später
  am selben Tag geht es mit einer neuen Karte weiter, Stadt und Takt bleiben.
  Ist die Geschichte von heute noch offen, beginnt es dort. Gemerkt nur im
  Speicher, je Konto und Sprache; ein Kontowechsel beginnt leer.
- **Zone des Kontos.** Beim Laden des Feeds fragt die App die IANA-Zone des
  Geräts über den Kanal `fact/time_zone` (`MainActivity.kt`,
  `AppDelegate.swift`, `lib/services/time_zone/`). Weicht sie von `timezone`
  im Feed ab, setzt ein Konto sie mit `set_daily_timezone` und lädt den Feed
  neu. Je Lauf ein Versuch je Zone; ein Fehler hält das Vollbild nicht auf.

**Wie die Tagesgrenze stimmt:** Die App rechnet den Daily-Tag nie selbst.
Der Server nimmt die Zone des Kontos und zieht von der Ortszeit vier Stunden
ab (`daily_context`, `20261209120552_daily_content.sql:105-107`); die App
nimmt `server_day` aus jeder Antwort und sagt dem Server nur die Zone. Die
Regeln der Zeitumstellung kennt damit allein die Zonen-Datenbank des Servers.
Die zehn Minuten misst die App in UTC. Geprüft in `daily_walk_city_test.dart`:
29.03.2026 01:58 MEZ zu, 03:05 MESZ auf sind sieben Minuten; 25.10.2026
02:55 MESZ zu, 02:04 MEZ auf sind neun; 03:58 zu und 04:03 auf ist ein neuer
Server-Tag und beginnt neu.

**Verdrahtung:** `daily` kennt weder `city` noch `facts` noch `discovery`.
`lib/app/daily/daily_city_links.dart` setzt `dailyCitiesProvider` (Name je
Sprache, Intro ja oder nein) und `dailyCollectedFactIdsProvider` ein und
öffnet eine Stadt (`openDailyCity`). Das Intro nimmt dafür einen Knopf von
außen (`CityIntroActionBuilder`). Widgets lesen nur Provider.

## Abweichungen von der PWA

| PWA | Hier | Grund |
|---|---|---|
| Reiseliste zeigt nur Städte mit Intro (`:979`) | jede gemerkte Stadt | E-167 |
| Reiseliste je Gerät, überlebt das Abmelden | je Gast oder Konto, Abmelden löscht | E-168, J56 |
| Grün `#16A34A` als Schrift | hell `#166534` | E-169 |
| Stadt-Chips auch vor der Auflösung | erst danach | „Nächste Geschichte“ geht auch erst danach (`:603`); sonst ließ sich die Frage von heute ohne Eintrag überspringen |
| „Mehr über …“ schließt das Blatt, das Intro kommt über der Karte | Intro über der Geschichte | wie P63, kein Umweg |
| Fortsetzen im `sessionStorage` des Tabs | im Speicher der App, je Konto | ein Konto sieht nie den Stand des Gastes |
| Tag nach der Uhr des Geräts (`dailyDayNo`) | `server_day`, die Zone setzt die App | Dairens Schema |
| Zeile „{n} Geschichten warten in {Stadt}“ über dem Knopf im Intro | fehlt | die Zahl je Stadt kennt `city` nicht; eigener kleiner Schritt |

## Neue Texte

Keine. Alle Schlüssel kommen aus der PWA (`daily.save`, `daily.saved`,
`daily.wish.*`, `daily.more`, `daily.cities.*`, `daily.collected`,
`daily.intro.save`, `daily.intro.saved`).

## Offen

- D26 (Fassung der Zone, Gäste immer Berlin), J56 (Reiseliste beim
  Anmelden).
- Am Gerät nicht gesehen: der Kanal zur Zone. Kotlin und Swift sind hier
  nicht gebaut worden (kein Geräte-Build in diesem Paket); ohne Antwort der
  Plattform setzt die App einfach keine Zone.
- Teilen als Bild wartet auf J49.

## Prüfungen

Domäne `daily_walk_city_test.dart` (Stadt-Auswahl, Fortsetzen, Zeitumstellung),
`daily_time_zone_test.dart` (welche Zone hochgeht, Reiseliste), Adapter
`supabase_daily_repository_test.dart` (`set_daily_timezone`, `40001`,
`timezone`, `fact_id`), Anwendung `daily_session_p64_test.dart`, Oberfläche
`daily_page_p64_test.dart` (mit Kontrast und Leitlinien hell und dunkel),
`city_intro_test.dart` (Knopf von außen), Komposition
`daily_city_links_test.dart`, Abmelden `account_data_wipe_test.dart`, Kanal
`platform_time_zone_test.dart`. Mutationsproben von Hand: sechzehn, alle
machen einen Test rot. Zwei überlebten zunächst (die Regel „heute offen“
gegen den Sitzungstest, das Springen nach oben bei großem Schirm) und haben
jetzt eigene Fälle.
