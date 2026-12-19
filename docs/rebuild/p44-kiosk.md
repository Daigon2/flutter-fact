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
  das Guthaben neu und fragt `get_my_level_rewards` für den Hinweis.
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

## Rückweg

Die Migration ist additiv. Zurück ginge: Trigger
`progress_level_rewards` entfernen, die neun Level-Regeln mit
`configure_level_reward_rule(n, 0, …)` auf 0 setzen und die Teile auf
`archived`. Gezahlte Münzen und gekaufte Teile bleiben, das Journal ist
unveränderlich.
