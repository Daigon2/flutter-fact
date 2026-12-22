# Prüferpaket (P85)

Stand 22.12.2026. **Entwurf für Janek.** Nichts davon ist in App Store Connect
oder der Play Console eingetragen, und das Prüferkonto gibt es noch nicht. Die
Prüfer sitzen nicht in München (`go-live.md`, Abschnitt 4). Dieses Paket sagt
ihnen, was sie von überall prüfen können, zeigt den Rest im Video und gibt den
12 Testern bei Google eine Anleitung.

Grundregel, von Dairen und Janek so festgelegt (`docs/handover/dairen-todo.md`,
„Nothing needed from you“): **kein Zugang an der Standortprüfung vorbei.** Kein
Prüfermodus, keine Rolle, kein Konto, das aus der Ferne sammeln darf, kein
Befüllen des Kontos per SQL. Was der Prüfer nicht vor Ort tun kann, zeigt das
Video.

Stellen mit `[PRÜFEN: …]` hängen an einer offenen Entscheidung oder sind am
22.12.2026 nicht nachgelesen. Platzhalter in eckigen Klammern und
Großbuchstaben (`[VIDEO-LINK]`) werden beim Eintragen ersetzt, **die
Zugangsdaten nie in diesem Repository.**

## 1. Was ein Prüfer fern von München kann

Gemessen am Code vom 22.12.2026. Ein Release-Build hat keinen Testmodus und
keine Ausnahme für vorgetäuschte Standorte; `kDebugMode` steuert nur Diagnose
und die Prüfung der Supabase-Werte (`lib/app/bootstrap.dart:177,291`).

| Was | Fern von München | Beleg |
|---|---|---|
| Karte ansehen, nach München fliegen | ja: die Stadt-Pille oben öffnet die Liste der Städte, Tippen fliegt hin | `lib/app/city/city_flows.dart:19-40` |
| Ballon antippen | ja, aber nur die Vorschau mit Titel, Entfernung und „Weg zeigen“; sie öffnet nie die Akte | `fact_teaser_card.dart:6-16`, `fact_collect_overlay.dart:586-625` |
| Sammeln | **nein.** Das Gerät verlangt unter 50 m, Genauigkeit bis 30 m und höchstens 2 m/s; der Server prüft Ort, Genauigkeit und eine Messung von höchstens 30 s Alter noch einmal | `fact_proximity_rules.dart:169-211`, `20261023124500_discovery_rewards.sql:114,122` |
| Akte eines nicht gesammelten Fakts | nur über „Gemerkt“ im Reisebuch: Titel, erster Absatz, Vorlesen davon, Quellen, Melden; der Rest erst vor Ort | `fact_page.dart:598,1498-1531`, `app_routes.dart:518-532` |
| Gesammelte Fakten lesen | ja, vollständig im Reisebuch, mit Vorlesen | `collection_page.dart:213-225` |
| Rätsel | **nein.** Sie hängen an der Akte eines gesammelten Fakts, und die öffnet sich nur direkt nach dem Sammeln (E-259) | `fact_page.dart:1526` |
| Schnitzeljagd | **nein**, Stationen ab 150 m, Sammeln ab 50 m | `hunt_puzzle_page.dart:166-193` |
| Geschichte des Tages | ja, ohne Standort, auch als Gast | `20261218090000_daily_feed.sql:132` |
| Reisebuch, Medaillen, Level, Münzen | ja, mit dem Inhalt des Prüferkontos | Abschnitt 3 |
| Kiosk ansehen und mit Münzen kaufen | ja, mit Konto und genug Münzen | `kiosk_page.dart:24` |
| Rangliste und Spielerkarte | ja, wenn andere Spieler Punkte haben | `20261218110000_ranking_city_week.sql:89-99` |
| Spieler melden und blockieren | ja, auf der Spielerkarte | `moderation_composition.dart:41-54` |
| Geschichte melden, Verfasser blockieren | ja, in der Akte eines gemerkten Fakts (Teilansicht) und seit P97 unter jeder Seite im Leser des Reisebuchs | `app_routes.dart:450`, `moderation_composition.dart` (`readerStoryModerationActions`) |
| Geschichte einreichen | ja, mit Konto, seit P107 ohne Mindestzahl an Funden; den Ort sucht man als Adresse oder auf der Karte. Fern jeder Stadt geht sie ohne Stadt ein und wartet in der Prüfung (D36) | `creator_profile_hint.dart`, `creator_where.dart` |
| Konto anlegen | ja, mit Bestätigungsmail (braucht SMTP, `dairen-todo.md`, Must before T0, Punkt 5) | `signup_notifier.dart:210-214` |
| Konto löschen | heute nur per vorbereiteter Mail (E-258) | `account_deletion.dart:25` |

Eine nahe Stadt für den Prüfer gibt es nicht. Die App kennt nur die Städte, die
in der Datenbank live sind, zum Start also München. Die Teststadt Göttingen
darf nie in die Produktion (D12, Kopf von `supabase/teststadt/laden.sql`).

## 2. Prüfnotizen

Beide Stores lesen Englisch. Die deutsche Fassung ist der Bezugstext für Janek
und gilt auch für einen deutschsprachigen Prüfer. Kürzer schreiben geht,
länger nicht: Apple begrenzt das Notizfeld auf 4000 Zeichen
[PRÜFEN: Grenze in App Store Connect beim Eintragen].

### 2.1 Deutsch

```text
FACT ist ein Stadtführer, den man zu Fuß spielt. Die Karte zeigt Orte in München, an denen etwas passiert ist. Wer höchstens 50 m entfernt ist und eine GPS-Genauigkeit von 30 m oder besser hat, sammelt den Ort ein, liest seine ganze Geschichte und löst seine Rätsel. Unser Server prüft das noch einmal. Aus der Ferne lässt sich deshalb nichts sammeln, und diese Version hat keinen Testmodus und keine Standort-Ausnahme. Das Sammeln vor Ort zeigt das Video: [VIDEO-LINK]

Warum Standort: Die App fragt nur, solange sie geöffnet ist. Sie zeigt damit deine Position auf der Karte und prüft beim Sammeln die Entfernung. Reicht jemand eine Geschichte ein, ist der eigene Standort als Ort voreingestellt, man kann auch eine Adresse suchen oder eine andere Stelle auf der Karte wählen. Nach der Freigabe durch unsere Redaktion ist dieser Ort öffentlich. Ohne Erlaubnis funktionieren Karte, Geschichte des Tages und der Rest der App weiter.

Mit dem Prüferkonto (Zugangsdaten im Feld für die Anmeldung) geht von überall:
1. Anmelden: Tab „Profil“, „Anmelden / Konto erstellen“.
2. Karte: Sie springt zu deinem Standort. Tippe oben auf die Stadt-Pille und wähle München. Ein Ballon zeigt aus der Ferne nur eine Vorschau mit Entfernung und Weg. Die ganze Geschichte gibt es erst vor Ort; diese Sperre ist der Kern der App.
3. Reisebuch: Fakten, die das Konto in München vor Ort gesammelt hat, mit ganzem Text und Vorlesen. Unter „Gemerkt“ liegen Fakten, die noch nicht gesammelt sind; sie öffnen die Akte mit dem ersten Absatz.
4. Geschichte des Tages: als Hinweis auf der Karte oder als Zeile im Reisebuch. Raten geht überall.
5. Profil: Level, Münzen, Medaillen, Rangliste. Im Kiosk kauft man mit Münzen Kleidung für die eigene Figur. Echtes Geld gibt es in FACT nicht, also auch keine In-App-Käufe.
6. Melden und Blockieren: in der Rangliste auf eine Spielerkarte tippen, dort „Melden“ und „Blockieren“. Für Geschichten: im Reisebuch unter „Gemerkt“ eine Geschichte öffnen, unten „Geschichte melden“ und bei Geschichten von Nutzern „Verfasser blockieren“. Aufheben: Profil, „Rechtliches & Konto“, „Blockierte Personen“.
7. Meine Geschichten: im Reisebuch, eine eingereichte Geschichte wartet auf die Redaktion.
8. Konto löschen: [PRÜFEN: Weg nach P79 eintragen]. Bitte dafür ein eigenes neues Konto anlegen, nicht das Prüferkonto löschen.

Nur in München: Sammeln, der ganze Text noch nicht gesammelter Fakten, Rätsel und die Schnitzeljagd. Alles davon zeigt das Video.

Kontakt während der Prüfung: support@fact-guide.com, [TELEFON].
```

### 2.2 Englisch für App Review (Feld „Notes“)

```text
FACT is a city guide you play on foot. The map shows places in Munich where something happened. When you are within 50 m of a place and your GPS accuracy is 30 m or better, you collect it, read its full story and solve its riddles. Our server repeats this check. Nothing can be collected from a distance, and this build has no test mode and no location override. The video shows collecting on site in Munich: [VIDEO-LINK]

Why location: FACT asks only while the app is in use. It shows your position on the map and checks the distance when you collect. If a user submits a story, its place is preset to their location, and they can search for an address or choose a different spot on the map. Once our editors approve the story, that place is public. Without permission the map, the daily story and the rest of the app keep working.

With the demo account (see Sign-In Information) you can test from anywhere:
1. Sign in: Profile tab, "Sign in / Create account".
2. Map: it moves to your location. Tap the city pill at the top and pick Munich. From far away a balloon shows a preview with distance and route only. The full story unlocks on site; that lock is the core of the app.
3. Travel Book: facts this account collected on site in Munich, with full text and read-aloud. "Saved" holds facts not collected yet; they open the first paragraph.
4. Daily story: the card on the map or in the Travel Book. Guessing works anywhere.
5. Profile: level, coins, medals, leaderboard. In the Shop, coins buy clothes for your character. FACT has no real money and no in-app purchases.
6. Report and block: on the leaderboard, tap a player card, then "Report" or "Block". For stories: open one under "Saved" in the Travel Book, then "Report story" at the bottom, and "Block author" on stories written by users. To undo a block: Profile, "Legal & account", "Blocked people".
7. My stories: in the Travel Book, one submitted story is waiting for review by our editors.
8. Delete account: [PRÜFEN: path after P79]. Please create a new account to try this rather than deleting the demo account.

Only in Munich: collecting, the full text of facts not yet collected, riddles and the scavenger hunt. The video shows all of them.

Contact during review: support@fact-guide.com, [TELEFON].
```

### 2.3 Englisch für Google Play (Abschnitt „App-Zugriff“)

In der Play Console unter „App-Inhalte“, „App-Zugriff“: „Alle oder einige
Funktionen sind eingeschränkt“. Eine Anleitung anlegen, Name „Demo account“,
Benutzername und Passwort direkt dort eintragen, nicht hier. Ins Feld für
weitere Hinweise:

```text
Collecting places requires being within 50 m in Munich; the server checks the location and there is no remote override. With this account you can read facts already collected (Travel Book), see coins, level, medals and the leaderboard, buy items in the Shop with in-game coins, answer the daily story, and report or block players (leaderboard, player card) and stories (Travel Book, Saved). Video of collecting on site: [VIDEO-LINK]
```

[PRÜFEN: Zeichengrenze des Feldes beim Eintragen; der Text hat 432 Zeichen, die englischen Notizen für Apple 2168, beides per
Skript gezählt.
Ob Google den Zugang schon für den geschlossenen Test prüft, ist nicht
nachgelesen. Sicherer ist, Konto und Anleitung vor dem ersten Hochladen in den
geschlossenen Test einzutragen.]

## 3. Das Prüferkonto

### Wer, wann, wo

- **Janek legt es an**, in der Produktion, **nach T0**, über die normale
  Registrierung der App. Vorher gibt es weder Inhalte noch Bestätigungsmails.
- **Janek füllt es in München durch echtes Spielen.** Die Sammlung braucht
  bestätigte Sammlungen vor Ort; anders kommt sie nicht zustande, und genau das
  soll so bleiben.
- **Dairen** sorgt nur dafür, dass die Bestätigungsmail ankommt (SMTP, `dairen-todo.md`, Must before T0, Punkt 5)
  und dass niemand das Konto bei Aufräumarbeiten löscht. Keine Rolle, kein
  SQL, keine Ausnahme.
- **Fertig vor dem ersten Hochladen in den geschlossenen Test**, spätestens
  vor dem Einreichen bei Apple.

### Zugangsdaten

- Eigene E-Mail-Adresse, die Janek liest, etwa ein zweites Postfach unter
  `fact-guide.com` [PRÜFEN: Postfach bei Hostinger anlegen]. Nicht Janeks
  private Adresse und nicht das Redaktionskonto.
- Langes, einmaliges Passwort aus dem Passwort-Manager. Es steht nur dort, in
  App Store Connect („Anmeldeinformationen“) und in der Play Console
  („App-Zugriff“). Nie in diesem Repository, nie in einem PR, Commit oder
  Chat.
- Benutzername ohne Bezug zum Team, etwa `isar_wanderer`. Der Namensfilter
  lehnt Namen ab, die nach Team klingen (`20261222120000_report_block.sql`).
  „In der Rangliste zeigen“ bleibt an, damit der Prüfer sich selbst findet.
- Die Bestätigung „mindestens 16“ ehrlich setzen; das Konto gehört einem
  Erwachsenen.

### Was im Konto sein muss

Abgeleitet aus dem, was jeder Bildschirm zum Füllen braucht:

| Damit … | im Konto | Herleitung |
|---|---|---|
| Reisebuch, Stadtband und Stempel Inhalt haben | mindestens **12 Fakten vor Ort gesammelt**, aus mehreren Kategorien und Vierteln | Sammlung aus `collected_facts`; Medaille „Sammler“ in Bronze ab 10 bestätigten Sammlungen (`20261218100000_medal_tiers.sql:31-38`) |
| Rätsel-Medaille und Münzen da sind | **mindestens 5 Rätsel ohne Tipp gelöst**, eins mit Tipp | 10 Münzen ohne Tipp, 3 weniger je Tipp (`20261222090000_puzzle_reward_hints.sql`); Medaille zählt saubere Lösungen |
| das Level über 1 liegt | ergibt sich: 50 Münzen, 10 Erfahrung und 10 Punkte je Sammlung | `20261023124500_discovery_rewards.sql:60`; Stufen in `20261219090000_kiosk_level_rewards.sql:24` |
| die Figur etwas trägt | **ein oder zwei Teile im Kiosk gekauft und angelegt** | Preise ab 100 Münzen (`20261219090000_kiosk_level_rewards.sql:249-256`) |
| der Prüfer selbst kaufen kann | **mindestens 300 Münzen übrig** lassen | billigstes Teil 100, drei Käufe möglich |
| Melden und Blockieren an Geschichten erreichbar sind | **drei Fakten gemerkt, nicht gesammelt:** ein redaktioneller Fakt und eine veröffentlichte Geschichte **eines anderen Kontos** | Die Akte ist fern nur über „Gemerkt“ erreichbar; „Verfasser blockieren“ gibt es nur bei Nutzer-Geschichten, das eigene Konto kann man nicht blockieren |
| „Meine Geschichten“ etwas zeigt | **eine Geschichte in München eingereicht**, Stand „Wird geprüft“, nicht freigeben | `my_stories_section.dart`, `story_state.dart` |
| die Geschichte des Tages eine Geschichte hat | an mehreren Tagen geantwortet; die Redaktion plant den ganzen Prüfzeitraum ein | `daily_answers`; ohne geplante Geschichte bleibt die Karte leer |
| die Rangliste nicht nur aus dem Prüfer besteht | andere Konten mit Punkten, etwa die Tester aus dem geschlossenen Test | Rangliste zeigt nur Namen mit Punkten über 0 |

Was **nicht** vorher passieren soll: niemanden melden oder blockieren, sonst
fehlen dem Prüfer die Ziele. Keine Redaktionsrolle für dieses Konto.

Meldungen der Prüfer landen in der echten Moderationsliste. Die Moderation
schließt sie mit der Notiz „Store-Prüfung“ als `dismissed`.

### Vor jedem Einreichen

Einmal anmelden und durchsehen: Inhalt vollständig, Münzen noch über 300,
Geschichte des Tages für die nächsten zwei Wochen geplant, Passwort im
Passwort-Manager gleich dem in beiden Konsolen. Hat ein Prüfer etwas
verändert (Kauf, Block), ist das kein Fehler. Einen Block hebst du im Profil
unter „Rechtliches & Konto“ bei „Blockierte Personen“ wieder auf (P98), damit der
nächste Prüfer die Ziele wieder sieht.

## 4. Drehbuch für das Video vom Sammeln

Ziel: 60 bis 90 Sekunden, die zeigen, was der Prüfer nicht selbst tun kann.
Gedreht von Janek in München, auf einem iPhone (Bildschirmaufnahme des
Systems) und, wenn ein Android-Gerät da ist, ein zweites Mal darauf. Ohne Ton
oder mit Umgebungston, ohne Musik. Englische Oberfläche, weil beide Prüfungen
auf Englisch laufen; eine deutsche Fassung schadet nicht. Hochladen als nicht
gelistetes Video [PRÜFEN: Ort, etwa YouTube „nicht gelistet“ oder die eigene
Website], Link in beide Notizen.

Ehrlich bleiben: echtes Gehen, keine Schnitte innerhalb einer Annäherung,
keine Bearbeitung der Entfernungsanzeige. Wer im Bild ist, nur mit
Einverständnis; Passanten möglichst nicht erkennbar.

| Zeit | Bild | Was man sehen muss |
|---|---|---|
| 0 bis 5 s | Kurze Aufnahme mit einer zweiten Kamera: Hand mit Telefon, dahinter ein bekannter Ort (etwa Marienplatz) | Das ist wirklich München |
| 5 bis 12 s | Bildschirm: App öffnen, Standort-Erklärkarte, Systemabfrage „Beim Verwenden der App“ | Warum die App fragt, nur im Vordergrund |
| 12 bis 22 s | Karte mit eigenem Punkt, Ballons rundum; einen Ballon in 200 m Entfernung antippen | Vorschau mit Entfernung, „Weg zeigen“ |
| 22 bis 35 s | Gehen, Entfernung sinkt; ab 150 m hebt sich der Ballon hervor | Die Zahl zählt live herunter |
| 35 bis 45 s | Unter 50 m: Ballon antippen, Sammel-Animation, Münzen fliegen | Sammeln geht erst hier |
| 45 bis 60 s | Die Akte öffnet sich: ganzer Text, kurz Vorlesen antippen | Was aus der Ferne gesperrt ist |
| 60 bis 72 s | Rätsel zu diesem Fakt lösen, Münzen kommen dazu | Rätsel und Belohnung |
| 72 bis 82 s | Reisebuch: der neue Fakt steht im Band München | Die Sammlung wächst |
| 82 bis 90 s | Spielen-Tab: Schnitzeljagd starten, erste Station auf der Karte | Schnitzeljagd gibt es, vor Ort |

Wenn das Video länger wird, lieber die Schnitzeljagd kürzen als das Sammeln.
Nicht im Video: Anmeldedaten, die E-Mail-Adresse des Kontos, private
Benachrichtigungen. Vorher „Nicht stören“ einschalten.

## 5. Leitfaden für die Tester bei Google

Google verlangt für Janeks Privatkonto einen geschlossenen Test mit mindestens
12 Testern, die 14 Tage ohne Unterbrechung dabei sind (`go-live.md`). Der Test
beginnt erst nach T0, weil die App vorher gegen ein Backend ohne Inhalte
läuft. Janek verschickt den Text unten mit dem Link zur Teilnahme.
[PRÜFEN: Testerliste als E-Mail-Liste oder Google-Gruppe in der Play Console;
Link `[TEILNAHME-LINK]` und `[PLAY-LINK]` nach dem Anlegen des Tests]

### 5.1 Deutsch

```text
Danke, dass du FACT testest!

FACT ist ein Stadtführer, den man zu Fuß spielt: Du gehst in München zu Orten, an denen etwas passiert ist, und sammelst ihre Geschichten. Ohne die Testphase lässt Google die App nicht in den Store.

So kommst du rein
1. Du brauchst ein Android-Telefon und das Google-Konto, mit dem du dort im Play Store angemeldet bist. Schick mir die Gmail-Adresse dieses Kontos, falls ich sie noch nicht habe.
2. Öffne diesen Link mit demselben Konto: [TEILNAHME-LINK]. Tippe auf „Tester werden“.
3. Installiere FACT über den Play Store: [PLAY-LINK]. Es kann ein paar Minuten dauern, bis die Seite für dich erscheint.
4. Bleib 14 Tage lang im Test. Bitte in dieser Zeit nicht austreten und die App nicht deinstallieren, sonst zählt Google dich nicht mit.

Du musst die App nicht jeden Tag öffnen. Google schaut aber, ob wirklich getestet wurde. Nutz sie deshalb über die zwei Wochen verteilt mehrmals, gern an verschiedenen Tagen.

Was du ausprobieren kannst
- Ein Konto anlegen und die Bestätigungsmail öffnen. Kommt sie nicht an, sag Bescheid.
- Die Geschichte des Tages raten. Das geht überall.
- Die Karte erkunden, oben die Stadt antippen und nach München fliegen.
- Wenn du in München bist: zu einem Ballon gehen und ihn einsammeln. Danach die Geschichte lesen, das Rätsel lösen, die Münzen im Kiosk ausgeben.
- Im Spielen-Tab eine Schnitzeljagd starten (vor Ort).
- Im Profil Sprache, Schriftgröße und dunkle Darstellung umstellen.
- In der Rangliste eine Spielerkarte öffnen.
- Im Profil unter „Hier weiß ich was“ eine eigene Geschichte einreichen. Sie wird wirklich geprüft und kann veröffentlicht werden, schreib also nur, was stimmt.

Fehler melden
Im Profil unter „Rechtliches & Konto“ öffnet „Hilfe und Kontakt“ eine Mail an uns, in der die App-Version schon steht. Schreib dazu:
- was du gemacht hast,
- was du erwartet hast und was stattdessen passiert ist,
- dein Telefonmodell und, wenn möglich, einen Screenshot.
Alternativ: support@fact-guide.com. Lob und Ideen sind genauso willkommen.

Gut zu wissen
Die Testversion läuft mit echten Daten. Dein Konto, deine Sammlung und eine eingereichte Geschichte bleiben nach dem Test bestehen. Willst du das nicht, schreib uns, dann löschen wir dein Konto.
```

### 5.2 Englisch

```text
Thank you for testing FACT!

FACT is a city guide you play on foot: in Munich you walk to places where something happened and collect their stories. Google will not let the app into the store without this test phase.

How to join
1. You need an Android phone and the Google account you use for the Play Store on it. Send me that account's Gmail address if I don't have it yet.
2. Open this link with the same account: [TEILNAHME-LINK]. Tap "Become a tester".
3. Install FACT from the Play Store: [PLAY-LINK]. The page can take a few minutes to show up for you.
4. Stay in the test for 14 days. Please don't leave the programme or uninstall the app during that time, or Google won't count you.

You don't have to open the app every day. Google does check whether people really tested, though, so please use it several times over the two weeks, ideally on different days.

What to try
- Create an account and open the confirmation email. Tell me if it doesn't arrive.
- Guess the daily story. That works anywhere.
- Explore the map, tap the city at the top and fly to Munich.
- If you are in Munich: walk to a balloon and collect it. Then read the story, solve the riddle and spend your coins in the Shop.
- Start a scavenger hunt in the Play tab (on site).
- In your profile, change language, text size and dark mode.
- Open a player card on the leaderboard.
- In your profile, under "I know something here", submit a story of your own. It is really reviewed and may be published, so only write what is true.

Reporting a bug
In your profile, under "Legal & account", "Help and contact" opens an email to us with the app version already filled in. Please add:
- what you did,
- what you expected and what happened instead,
- your phone model and, if you can, a screenshot.
You can also write to support@fact-guide.com. Praise and ideas are just as welcome.

Good to know
The test version runs on real data. Your account, your collection and any story you submit stay after the test. If you don't want that, write to us and we will delete your account.
```

## 6. Was vor dem Einreichen stehen muss

Ohne diese Punkte helfen auch die besten Notizen nicht:

| Punkt | Stand | Wo |
|---|---|---|
| Konto löschen in der App | fehlt, P79 wartet auf D10 | E-258 |
| Melden und Blockieren auf dem Server | gebaut, nicht eingespielt | D35, `dairen-todo.md`, Must before store submission, Punkt 4 |
| Bestätigungs- und Passwort-Mails | SMTP fehlt | `dairen-todo.md`, Must before T0, Punkt 5, J76 |
| Geschichte des Tages für den Prüfzeitraum geplant | Redaktion | Janek |
| Anschrift im Impressum | Platzhalter | E-250 |
| Prüferkonto gefüllt, Video hochgeladen | dieses Paket | Abschnitte 3 und 4 |
