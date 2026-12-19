# P62 Medaillen-Reste: Vitrine, Rahmen, Aufstieg, Siegel

Stand 19.12.2026. Quelle in der PWA (Stand `e24d67d`, 25.10.2026):
`ProfShowcase` in `screen-profil.jsx:1073-1160`, Rahmen `:1640-1670`,
kleine Vitrine in der Ranglistenzeile `:184-194`, Spielerkarte `:19-56`,
Aufstiegs-Hinweis `app.jsx:272-294` und `:1919-1934`, Stempel
`screen-wallet.jsx:479-487`. Vorgänger: `p23-medaillen.md` („Nicht gebaut“).

## Was gebaut ist

Keine Migration, kein SQL. Alles läuft über Funktionen, die es schon gab.

- **Vitrine im Profil.** Drei Plätze, „Auswählen“ öffnet ein Blatt mit den
  verdienten Medaillen; voll sperrt die übrigen, herausnehmen gibt den Platz
  frei (`ShowcaseCard`). Gespeichert wird auf dem Server: gelesen über
  `get_my_customization` (`selected_medals`, `earned_medals`, `version`),
  geändert über `set_showcase_medal` mit dem gelesenen Stand und einer neuen
  Kennung je Vorgang. Die Kennung der Medaille bleibt im Adapter
  (`SupabaseShowcaseRepository`), die App kennt nur den Schlüssel.
  Scheitert das Speichern, gilt der neu gelesene Stand und ein Satz sagt es.
- **Kleine Vitrine** neben dem eigenen Namen im Pass (mit Stufenfarben) und in
  jeder Ranglistenzeile; die Zeile liest sie auch vor („Vitrine: Nachteule“).
  Die Spielerkarte zeigt Symbol und Namen in der App-Sprache.
- **Profilrahmen** in der Farbe der besten Stufe über Medaillen und
  Stadtkenner (`MedalBoard.bestTier`), mit Siegel-Ecke, sobald eine Stadt das
  Stadtsiegel hat. Der Screenreader hört `profil.frameAria` und „Stadtsiegel“.
- **Hinweis beim Aufstieg** über jedem Reiter (`MedalRankUpToast`), 4,2
  Sekunden, Rand und Kopfzeile in der Stufenfarbe. Medaillen und Stadtkenner.
  Ein Merkzettel je Konto am Gerät (`fact_seen_medals.<konto>`) sorgt dafür,
  dass jede Stufe genau einmal kommt; der erste Stand eines Kontos wird still
  übernommen. Der Schlüssel steht in `accountScopedKeys`.
- **Stempel am Buchdeckel**, sobald die Stadt das Stadtsiegel hat
  (`sealed` aus `get_my_medals`, über die Route an `LibraryCoverView`).

## Abweichungen von der PWA

| PWA | Hier | Grund |
|---|---|---|
| Vitrine im Gerät (`Storage.setShowcase`) | auf dem Server, `app.user_medal_showcase` | Nur so sehen andere sie; die Tabelle mit genau drei Plätzen gab es schon. E-162 |
| Ranglistenzeile liest `id`, der Server schickt `key`: fremde Vitrinen bleiben leer | liest `key` | E-162 |
| Mehrere Aufstiege auf einmal: nur der letzte erscheint | alle nacheinander | E-162 |
| Prüft nur, wenn sich die Sammlung ändert | nach jedem neuen Stand vom Server, auch nach Rätseln | E-162 |
| Stempel „Stadt komplett“ ab 80 Prozent | „Stadtsiegel“ (`medal.seal`) | Komplett ist die Stadt dann nicht. J54 |
| Fremde Medaillen mit Stufenfarbe | neutraler goldener Kreis | Der Server liefert keine Stufe. D24 |
| Stufenname auf der Medaillenkarte in Stufenfarbe | in `ink2` | Silber 2,5 : 1, Bronze 3,3 : 1 auf Creme. E-163 |
| Ranglistenname der Medaille aus der Datenbank (Deutsch) | App-Sprache, Datenbank nur für Unbekannte | Englisch sieht Englisch (CLAUDE.md) |

## Neue Texte

`showcase.saveFailed`: „Die Vitrine ließ sich nicht speichern. Hast du gerade
Netz?“ / „Your showcase couldn’t be saved. Are you online?“. Alles andere sind
Schlüssel der PWA.

## Offen

- J54: Wortlaut des Stempels. D24: Stufe in `medals[]` von `get_leaderboard`
  und `get_player_card`.
- Am Gerät nicht gesehen: der Hinweis über der Karte und der Stempel über
  einer echten Stadtillustration. Eine Medaille braucht zehn Sammlungen.

## Prüfungen

Domäne `medal_flair_test.dart` (beste Stufe, Siegel, Vitrine, Aufstieg),
Notifier `medal_flair_providers_test.dart`, Adapter
`supabase_showcase_repository_test.dart` und
`key_value_medal_seen_store_test.dart`, Oberfläche `showcase_card_test.dart`
(mit Kontrast hell und dunkel), `leaderboard_section_test.dart`,
`library_cover_view_test.dart`, `profile_passport_test.dart` (ganze App).
Mutationsproben von Hand: neun, alle machen einen Test rot; eine überlebte
zunächst (Kreis in der Zeile durch Leerraum ersetzt) und hat jetzt eine
eigene Erwartung.
