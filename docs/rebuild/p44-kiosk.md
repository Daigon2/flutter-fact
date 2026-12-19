# P44a Kiosk und Level-Münzen auf dem Server

Stand 19.12.2026. Entscheidungen J3 (Kiosk in v1, Preise der PWA) und J4
(Level-Aufstieg zahlt Münzen über eine eigene Regel, schon erreichte Level
einmal nachgezahlt). Quelle in der PWA am Stand `e24d67d` (25.10.2026):
`kiosk.jsx:30-124`, `storage.jsx:335-350`, `app.jsx:297-316` und
`:1327-1334`, `screen-profil.jsx:520-546`. Die App folgt mit P44b.

## Was gebaut ist

Migration `20261219090000_kiosk_level_rewards.sql`, Tests in
`supabase/tests/database/99_kiosk.test.sql` (71).

**Levelkurve auf dem Server.** `private.levels` trägt die zehn Schwellen der
PWA (0, 50, 120, 220, 350, 520, 750, 1050, 1450, 2000 XP). Bisher kannte nur
`lib/features/progression/domain/level.dart` die Kurve. Ändert sich eine der
beiden, muss die andere mit; P44b bindet die App per Test an die Tabelle.

**Level-Münzen.** Neuer Anlass `level` im Belohnungsrahmen aus
`20261209115139_reward_extensibility` und `20261216110000_puzzle_answers`:

- Je Level ein Anlass `level_2` bis `level_10` mit eigener Regel, Beträge aus
  `FACT_LEVEL_REWARDS`: 50, 100, 150, 200, 300, 400, 500, 750, 1000. Ändern
  geht ohne App-Update mit `private.configure_level_reward_rule` (nur
  postgres, versioniert, im Audit-Log). Ein Level zahlt nur Münzen, keine XP,
  sonst löste eine Zahlung die nächste aus (Prüfung an
  `reward_cause_versions`).
- Ausgelöst von einem Trigger auf `app.progress_totals`: steigt XP in einer
  Server-Funktion (heute `collect_fact` und `submit_puzzle_answer`),
  zahlt `private.pay_level_rewards` jedes erreichte, noch nicht gezahlte Level
  in aufsteigender Reihenfolge. Wer zwei Level auf einmal überspringt, bekommt
  beide.
- Genau einmal je Konto und Level: Schlüssel `reward_source_level_once`,
  dazu `source_key = 'level_up:<n>'` im Journal. Die Prüfung
  `validate_reward_source` verlangt, dass das Konto das Level erreicht hat.
- Nachzahlung: die Migration zahlt einmal für jedes Konto, das schon über 50
  XP steht. Schreibt jemand XP von Hand (postgres), zahlt erst der nächste
  Zuwachs über eine Server-Funktion nach.
- `reward_sources.command_operation` ist für Level leer, nur für Level (D29).

**Level aus und wieder an.** Setzt `configure_level_reward_rule` ein Level
auf 0 Münzen, ist seine Regel inaktiv, und wer es in dieser Zeit erreicht,
bekommt nichts. Wird es wieder eingeschaltet, zahlt `pay_level_rewards` es
jedem, der es erreicht und noch nicht bekommen hat, beim **nächsten
XP-Zuwachs** nach, nicht schon beim Einschalten. Das ist gewollt (jedes
erreichte Level genau einmal), belegt in `99_kiosk_p70.test.sql` (P70). Wer
ein Level dauerhaft abschaffen will, lässt es aus. Seit P70 liest die
Schleife die Regel mit `for share` (Migration
`20261219100000_level_rewards_rule_lock.sql`), dieselbe Sperre wie der
Claim-Trigger: eine gleichzeitige Konfiguration lässt das Sammeln nicht mehr
mit 23514 scheitern.

**Kiosk.** 41 Teile aus `kiosk.jsx` in `app.cosmetic_items`, Preise in
`private.cosmetic_prices` (eigene Tabelle, damit ein Preis sich ändern lässt,
ohne die Freigabe der Metadaten aufzuheben). 28 sind zu kaufen. Die fünf
Stadt-Hüte (zehn Geschichten in einer Stadt) und die acht Stadt-Sticker
stehen mit Preis als Entwurf da, bis D28 entschieden ist. Nicht übernommen:
„+5 Fragen zum Ort“ (KI-Guide nach v1, E3) und die Leveltitel
(`title_lvl_*`, nie kaufbar, Titel warten auf D8).

## Vertrag zur App

| Funktion | Wer | Antwort |
|---|---|---|
| `get_kiosk()` | jedes angemeldete Konto, auch Gast | `level`, `coin_balance` (beide `null` für Gäste), `items`: `item_id`, `item_key`, `slot`, `label`, `price`, `min_level`, `required_city`, `required_stories`, `owned` |
| `buy_cosmetic_item(p_item_id, p_shown_price, p_operation)` | nur Konto | `item_id`, `item_key`, `slot`, `already_owned`, `paid_coins`, `coin_balance` |
| `get_my_level_rewards()` | nur Konto | `xp`, `level`, `levels`: `level`, `min_xp`, `coins`, `paid_coins`, `paid_at` |

Fehler von `buy_cosmetic_item`:

| Code | Meldung | Detail |
|---|---|---|
| 42501 | `registered account required` | (Gast oder ohne Anmeldung) |
| 22023 | `item and shown price required`, `item not for sale`, `operation_id payload conflict` | |
| 40001 | `item price changed` | Serverpreis |
| 55000 | `not enough coins` | Guthaben |
| 55000 | `level required` | Mindestlevel |
| 55000 | `city stories required` | fehlende Geschichten |

Der Preis kommt vom Server. `p_shown_price` ist nur, was die App angezeigt
hat; weicht er ab, wird nichts gebucht (wie `buy_puzzle_hint`). Journal,
Guthaben und Besitz entstehen in einer Transaktion; reicht das Guthaben
nicht, rollt alles zurück. Dieselbe Operation liefert dieselbe Antwort, ein
zweiter Kauf desselben Teils kostet nichts (`already_owned`). Anziehen geht
wie bisher über `set_equipment`.

## Für P44b

- `collect_fact` liefert `coin_balance` vor der Level-Zahlung, und die Quittung
  speichert diesen Stand. Nach einem Fund, der ein Level bringt, liest die App
  das Guthaben neu und fragt `get_my_level_rewards` für den Hinweis. Seit
  P70 auf jedem Weg, auch wenn die Anfrage scheitert oder das Gerät noch
  kein Level gemerkt hat. Auch nach einem Kauf liest die App neu, statt das
  Guthaben der Antwort zu nehmen: eine wiederholte Operation bekommt die
  Quittung des ersten Versuchs mit dem Guthaben von damals.
- Namen auf Englisch: `label` ist der deutsche Name wie bei den Medaillen. Die
  App übersetzt über `item_key`; die englischen Namen stehen in `kiosk.jsx:30-82`.
- Farben, Modelle und Verläufe (`color`, `model`, `from`/`to`, `glyph`) sind
  Darstellung und gehören ins Bundle, nicht in die Datenbank.

## Abweichungen von der PWA

- E-179: die PWA zahlt Level-Münzen je Browser und lässt den Client den Betrag
  nennen; hier je Konto, einmal, vom Server.
- E-180: die PWA kauft nur im Gerät, Preis und Bedingungen prüft nur der
  Client, der Abzug am Server ist ein ungeprüfter Aufruf ohne Antwort; hier
  alles in einer Server-Transaktion.
- Stadt-Teile warten auf D28 (Sichtbarkeit in der Rangliste, ein Sticker je
  Stadt).

## P44b: der Kiosk in der App (19.12.2026)

Der Kiosk gehört `progression`. Zugänge: die Kachel im Profil, „Zum Kiosk“ in
der Münz-Blase der Karte und unten in „Dein Weg“. Route `/kiosk`
(`KioskRoute`), als Vollbild über dem Tab wie der Creator.

| Teil | Datei |
|---|---|
| Fachbegriffe, Sperre nach Level, Fehlerarten | `lib/features/progression/domain/kiosk.dart` |
| Hinweis je Level, einmal je Konto | `lib/features/progression/domain/level_rewards.dart` |
| Adapter für die fünf Funktionen, Fehlercodes | `lib/features/progression/data/supabase_kiosk_repository.dart` |
| Katalog für Gäste im Bundle (D30) | `lib/features/progression/data/bundled_kiosk_catalog.dart` |
| Kauf, Anziehen, Level-Hinweis | `lib/features/progression/application/kiosk_providers.dart` |
| Namen, Farben, Kategorien | `lib/features/progression/presentation/kiosk_look.dart` |
| Bildschirm, Kaufblatt, Anprobe | `lib/features/progression/presentation/pages/kiosk_page.dart` |
| Level-Hinweis | `lib/features/progression/presentation/widgets/level_up_toast.dart` |

**Kaufen.** Die App schickt den angezeigten Preis und eine Operation. Die
Operation bleibt, bis eine Antwort da ist: kommt keine (kein Netz, Zeitlimit),
bleibt sie stehen, und „Noch einmal versuchen“ schickt dieselbe. Der Server
liefert dann die gespeicherte Antwort, abgebucht wird einmal. Ein anderes Teil
oder ein anderer Preis bekommt eine neue Operation. `40001` lädt den Katalog
neu, das Blatt zeigt den neuen Preis und sagt, dass nichts abgebucht wurde.
`55000` mit zu wenig Münzen übernimmt das Guthaben aus `detail`. Nach dem Kauf
gilt das Guthaben der Antwort, und das Teil wird angezogen.

**Anziehen.** Über `set_equipment` mit der Fassung aus `get_my_customization`.
Ein Konflikt (`40001`) liest die Auswahl neu, statt zu raten. Gekaufte Teile
wirken noch nirgends sichtbar (E-182); der Kiosk sagt das (`kiosk.effectsLater`,
J60).

**Anprobieren.** In 2D über der Figur: Hemdfarbe als Fläche, Kopf, Brille,
Rucksack, Schal und Mantel als Zeichen an der Figur, Einband und Rahmen als
Verlauf, Titel als Schrift. Die 3D-Figur kann keine Kleidung tragen (E-183);
das holt P44c nach.

**Gäste.** Ohne Konto gibt es keine Sitzung, `get_kiosk` ist für die App also
nicht erreichbar. Gäste sehen den Katalog aus dem Bundle, ein Test hält ihn
gleich mit der Migration (Schlüssel, Fach, Preis, Mindestlevel, Reihenfolge).
Kaufen führt zur Anmeldung (D30).

**Level-Hinweis.** Merkt sich je Konto das höchste gemeldete Level
(`fact_seen_level.<konto>`, beim Abmelden gelöscht). Beim ersten Start nach
dem Update wird der Stand still übernommen, ohne Hinweis für alte Level.
Steigt das Level, fragt die App `get_my_level_rewards` und zeigt je Level
einen Hinweis mit den Münzen, die der Server wirklich gezahlt hat, und liest
danach das Guthaben neu (die Quittung von `collect_fact` kennt die Zahlung
nicht). Steht gerade ein Medaillen-Hinweis, wartet er. Scheitert die Abfrage,
bleibt das Level ungemeldet und kommt beim nächsten Fund (E-181).

**Stadt-Teile.** `get_kiosk` nennt die Bedingung, aber nicht, wie viele
Geschichten das Konto in der Stadt hat. Die App zeigt die Bedingung
(`kiosk.cityFrom`) und lässt den Server entscheiden. Heute sind alle
Stadt-Teile Entwurf (D28).

**Belegt.** Domäne 7, Adapter und Vertrag 16, Application 11, Bildschirm 9,
Hinweis 4, „Dein Weg“ 8, Münz-Blase und Profil je ein neuer Test, Konto-Wechsel
und Abmelden erweitert. Der Vertragstest liest die Migration: Signaturen,
Antwortschlüssel, Fehlercodes, Bundle gegen Katalog und Levelkurve gegen
`private.levels`. Mutationsproben von Hand, danach zurückgesetzt: immer eine
neue Operation statt der stehenden macht zwei Tests rot (Application und
Bildschirm), `40001` als Ablehnung statt als Preisänderung einen, ein Preis
im Gast-Katalog von 100 auf 90 einen (Vertragstest).

Die Namen der Teile stehen als `kiosk.item.<key>` in
`app_strings_supplement.dart`; die PWA führt sie nur im Code
(`kiosk.jsx:30-82`), der i18n-Scan hätte sie als Literal gemeldet. Katalog,
Level-Münzen und Auswahl wiederholen nicht still im Hintergrund
(`retry: null`): der Kiosk hat einen Knopf dafür.

## P44c: Gekauftes sichtbar (19.12.2026)

Quelle: `tourist-character.js:41-55`, `:777`, `:995-1305`, `:1435-1561`,
`kiosk.jsx:20-83` und `:130-140`, `screen-profil.jsx:17-38`, `:300-360`,
`:1329-1340`, `:1640-1690` am Stand `e24d67d`.

| Teil | Datei |
|---|---|
| Kleidung der Figur: `setShirt`, `setOutfit`, Kopfmodelle, Brille, Mantel | `assets/avatar/tourist-character.js` (Marke „FACT P44c“) |
| Prüfung von Platz, Modell und Farben, Kleidung überlebt den Fassungswechsel | `assets/avatar/index.html` (`setOutfit`, `pruefeKleidung`) |
| Modelle als `enum`, Skript ohne freien Text | `lib/map/presentation/avatar/avatar_outfit.dart`, `avatar_bridge.dart` |
| Naht in den Karten-Host | `avatarOutfitProvider` in `avatar_providers.dart` |
| Teil-Schlüssel zu Modell und Farben | `lib/app/kiosk/avatar_outfit_composition.dart`, Modelle in `kiosk_look.dart` |
| Was das Konto trägt | `equippedItemKeysProvider` in `kiosk_providers.dart` |
| 3D-Figur im Kiosk und in der Anprobe | `KioskPage.figureBuilder`, gesetzt in `KioskRoute` |
| Rahmen und Titel im Pass | `ProfilePassportFacts.kioskFrame`, `.title` |
| Titel in der eigenen Ranglistenzeile | `leaderboard_section.dart` |

**Figur.** Der Karten-Host kennt keine Kiosk-Teile (Regel 18): `lib/app/`
übersetzt die angezogenen Schlüssel über `kioskLooks` in Modell und Farben,
`bootstrap.dart` setzt `avatarOutfitProvider` wie die Fassung der Figur.
`avatarScriptsToSend` schickt die Kleidung nur bei einer Änderung nach Wert;
die leere beim ersten Abgleich nicht, weil die Seite ohne Kleidung startet.
Übernommen ist nur, was die PWA am Großkopf-Entdecker wirklich aufruft:
Rucksack und Schal färben die eigenen Teile der Figur um, der Mantel ist der
eigens gebaute; die Bauten für die alte Figur und `roundedBox` fehlen.

**Anprobe.** Über der Abteilung „Avatar“ und im Kaufblatt steht die 3D-Figur
mit dem, was das Konto trägt, und dem angetippten Teil darauf, frontal
(180 Grad) wie in der PWA, ohne Drehen per Wischen (J61). Einband, Rahmen,
Titel, Spur und Funkeln zeigt die Anprobe weiter in 2D. Ohne
`figureBuilder` (Tests) bleibt alles 2D.

**Profil und Rangliste.** Der gekaufte Rahmen liegt als Verlauf innen im
Medaillenrahmen, der Titel steht unter dem Namen in Weiß (Gold erreicht auf
dem roten Pass nur 3,9 : 1, J61). In der Rangliste steht der Titel nur in der
eigenen Zeile, in `ink2`: die Titel anderer liefert kein Server (D31).

**Unterzeilen (J60).** `kiosk.effectsLater` ist weg. Unter jeder Abteilung
steht die Unterzeile der PWA, wenn ihre Wirkung zu sehen ist (Avatar,
Profil), sonst `kiosk.notVisibleYet` (Karte, Reisebuch, bis P44d).
Neuer Text auf Englisch: „What you buy here is yours and stays selected.
You’ll see it in one of the next updates.“

**Belegt.** Brücke und Vertrag zu beiden Assets 11 neue Tests, Marker 2,
Zusammensetzung 5, `bootstrap_test.dart` 1, Kiosk 4, Pass 4, Rangliste 2.
Mutationsproben von Hand, danach zurückgesetzt: Kleidung nie senden (Brücke),
Platzprüfung weg (Zusammensetzung), jede Abteilung „sichtbar“ (Kiosk), Titel
im Pass nie zeigen (Pass), Titel in jeder Zeile (Rangliste) machen je
mindestens einen Test rot. Das JavaScript prüft ein Rauchtest in Node mit
dem echten `three.min.js` und einem Ersatz für WebGL: jedes Kopfmodell
hängt am Kopf und blendet den Standardhut aus, Brille, Mantel mit Ärmeln,
Umfärben von Rucksack, Schal und Hemd und zurück, Kleidung beim Aufbau, beide
Fassungen (58 Prüfungen; ohne „Hut ausblenden“ 14 rot). Der Test liegt nicht
im Repository, weil es keinen JS-Testlauf gibt. **Am Gerät nicht gesehen:**
Sitz und Größe der Teile im WebView, die Figur im Kiosk.

## P44d: Spur, Funkeln, Einband und Sticker (19.12.2026)

Quelle: `screen-map.jsx:969-1009` (`mapSparkleBurst`), `:2752-2885`
(Spur), `:4906-4910` (Funkeln beim Sammeln), `screen-wallet.jsx:188-222`
(`wltCity`, `wltStickersFor`), `:466-478` und `:1018-1026` (Sticker),
`kiosk.jsx:57-74` am Stand `e24d67d`. Kein SQL, keine neue Abhängigkeit,
nichts unter `android/`, `ios/` oder `assets/`.

| Teil | Datei |
|---|---|
| Linie mit eigenem Aussehen, Teilstücke | `MapRouteLine.styled`, `MapLineStroke` in `lib/map/domain/map_route_line.dart` |
| Ebenen je Strich, Breite nach Zoom, Neubau bei anderem Aussehen | `lib/map/presentation/map_overlay_host.dart` |
| Farben der Spur hell und dunkel, Funken | `FactTrailColors`, `FactMapColors.sparkle` in `lib/core/theme/map_colors.dart` |
| Gelaufener Weg (30 m, 5 m, Sprung über 200 m, 500 Punkte) | `lib/features/discovery/application/walk_trail.dart`, `presentation/notifiers/walk_trail_providers.dart` |
| Nähte Spur und Funkeln | `lib/features/discovery/application/map_kiosk_effects.dart` |
| Spur auf der Karte | `lib/features/discovery/presentation/map_walk_trail.dart`, im `MapPage`-Stapel |
| Funkeln | `lib/features/discovery/presentation/map_sparkle_burst.dart`, in `FactCollectOverlay` |
| Nähte Einband und Sticker, Regal mit Einband | `lib/features/collection/application/library_kiosk_look.dart` |
| Sticker auf Deckel und Rücken | `widgets/library_sticker_badge.dart`, `library_cover_view.dart`, `library_book_spine.dart` |
| Besitz für Sticker | `ownedItemKeysProvider` in `kiosk_providers.dart`, seit P70 aus `owned_items` von `get_my_customization` |
| Teil-Schlüssel zu Spur, Funkeln, Einband, Stickern | `lib/app/kiosk/kiosk_effects_composition.dart`, gesetzt in `bootstrap.dart` |

**Architektur.** Wie P44c: `discovery` und `collection` sehen den Kiosk
nicht (Regel 8), sie bieten Nähte an (`mapWalkTrailStyleProvider`,
`mapCollectSparkleProvider`, `libraryCoverProvider`,
`libraryStickersProvider`), und `lib/app/` setzt sie aus den angezogenen und
gekauften Teilen. Die Stadt eines Stickers steht im Bundle (`KioskLook.city`,
als Bandschlüssel), der Server kennt sie nicht.

**Spur.** Eine Linie in der Karte, unter den Ballons und damit unter allem,
was Flutter auf die Karte setzt, also hinter der Figur. Der Weg der P27d
hatte sein Aussehen fest im Host; die Spur bringt ihre Striche mit
(Fußspur: Saum und Punkte, Gold: Schein, Linie, Kern), Farben je Theme aus
`FactTrailColors`. Ändert sich das Aussehen (andere Spur, Theme), baut der
Host die Ebenen neu, weil `maplibre_gl` Malwerte nicht zur Laufzeit ändert.
Mehrere Teilstücke gehen als `MultiLineString`. Die Spur bewegt sich nicht,
„Bewegung reduzieren“ lässt sie deshalb stehen.

**Funkeln.** 18 Teilchen wie die Quelle, gezeichnet mit einem Maler statt
mit dem Zeichen `✦`, ohne Tipp und ohne Vorlesetext. Bei „Bewegung
reduzieren“ kommt es nicht.

**Einband.** Färbt Regal, Deckel, Kapitel und Leser über
`libraryShownShelfProvider`. Die Aufnäher der Figur zählen weiter in
Stadtfarbe wie in der Quelle (`kiosk.jsx:147`), deshalb ein eigener Provider
neben `libraryShelfProvider`.

**Sticker.** Nach Besitz aus dem Katalog des Kontos, groß oben rechts auf dem
Deckel mit Namen für Hilfstechnik, höchstens zwei klein auf dem Rücken. Heute
sind alle Sticker Entwurf (D28), es klebt also noch keiner. Wer das Reisebuch
öffnet, fragt dafür `get_kiosk` einmal ab.

**Unterzeilen.** `kiosk.notVisibleYet` ist weg, unter jeder Abteilung steht
die Unterzeile der PWA (`kiosk.catMapSub`, `kiosk.catBookSub`). Keine neuen
Texte.

### Abweichungen von der PWA

- **Spur nur mit Teil.** Die Quelle zeichnet den Weg immer mit, weil sie
  daraus Kilometer zählt. Hier entsteht der Verlauf erst, wenn eine Spur
  angezogen ist, und verschwindet mit ihr; einen Kilometerzähler gibt es
  nicht (J63).
- **Leinen dunkler** (E-189, J62): `#615B4F` statt `#8C8472`.
- **Zurück-Link auf dem Deckel** in `smallTextColor` statt Weiß zu 60
  Prozent (E-188).

### Belegt

Host 6 neue Tests, Weg 7, Spur 7, Funkeln 4 und 3 in der Sammel-Überlagerung,
Einband 5, Deckel 6, Kapitel 4, Rücken 7, Leser 8, Regal im Bildschirm 1,
Zusammensetzung 6, `bootstrap_test.dart` 1, Kiosk 2 umgeschrieben. Kontrast:
jeder Einband auf Deckel, Kapitel (hell und dunkel) und Rücken mit den vier
Prüfungen; im Leser, dass ein Einband nichts schlechter macht als die
Stadtfarbe (E-190). Mutationsproben von Hand, danach zurückgesetzt, alle
gefangen: Funkeln trotz „Bewegung reduzieren“, kein Sprung über 200 m,
Datentausch trotz anderem Aussehen, Leinen nur 35 Prozent dunkler, Gold als
Fußspur, drei Sticker auf dem Rücken, Spur ohne Weg, Regal ohne Einband (die
letzte überlebte zuerst und hat jetzt einen eigenen Test im Bildschirm).

**Am Gerät nicht gesehen:** ob MapLibre Native die Punkte aus Strichen der
Länge null zeichnet wie MapLibre GL JS (gilt schon für den Weg, P27d), die
Breite nach Zoom und die Unschärfe der goldenen Spur, die Lage unter den
Ballons, der Neubau beim Theme-Wechsel, das Funkeln über der echten Karte.

## Rückweg

Die Migration ist additiv. Zurück ginge: Trigger
`progress_level_rewards` entfernen, die neun Level-Regeln mit
`configure_level_reward_rule(n, 0, …)` auf 0 setzen und die Teile auf
`archived`. Gezahlte Münzen und gekaufte Teile bleiben, das Journal ist
unveränderlich.
