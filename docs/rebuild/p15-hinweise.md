# P15 Hinweise zu Rätseln: lesen und kaufen

> **Seit P91 (22.12.2026):** Hinweise kosten keine Münzen und senken den Lohn
> des Rätsels (J30, 10/7/4, nie unter 1). Der Löschteil dieser Migration ist
> entfernt. Stand in `docs/rebuild/p91-einspielbarer-stand.md`.

Stand 16.12.2026. Verhaltensquelle ist die PWA, HEAD `e24d67d`. Kürzel:
`ps` = `puzzle-sheet.jsx`, `sm` = `screen-map.jsx`, `st` = `storage.jsx`,
`tr` = `translations.jsx`. Die App-Seite ist P21.

Migration `supabase/migrations/20261216130000_puzzle_hints.sql`, Tests
`supabase/tests/database/70_hinweise.test.sql`, Löschen in
`60_konto_loeschen.test.sql`. Nur lokal ausgespielt.

## 1. Was schon da war

| Stück | Stand |
|---|---|
| `private.puzzle_hints` (`20261021225158`) | Text je Fassung, Sprache und Nummer. Nach der Veröffentlichung unveränderlich. |
| `puzzle_hints.cost_rule_id` | Vorgesehen für Preise, per Prüfregel fest auf leer. |
| `private.wallet_entries`, `kind = 'purchase'` | Erlaubt, aber keine Funktion hat je einen Kauf gebucht. |
| `app.wallet_balances` | `coin_balance >= 0` als Prüfregel. |
| Seed | 58 deutsche Hinweise zu 35 Rätseln, 1 bis 3 je Rätsel, 6 Rätsel ohne. |

**Sind Hinweistexte heute schon lesbar? Nein.** Weder `public.facts` noch
`get_fact_puzzles` nennen sie, die Tabelle selbst ist für Clients gesperrt.
Dasselbe gilt für die Weghinweise in `app.fact_navigation_hints`.

## 2. Regeln der PWA

Die PWA kennt zwei Arten von Hinweisen, und nur eine gehört zum Rätsel.

| Regel | Stelle |
|---|---|
| **Tipp zum Rätsel:** einer je Rätsel, ausdrücklich kostenlos („Tipp anzeigen (kostenlos)“) | `ps:18-19`, `ps:302-320`, `tr:946`, `tr:2373` |
| Er ändert am Lohn nichts, gemerkt wird nur, dass er benutzt wurde | `ps:174`, `ps:200` |
| **Weghinweis zur Station:** drei Stufen für 0, 20 und 30 | `st:376` |
| Er kürzt den Lohn dieses einen Fakts, nie das Guthaben, und nie unter 0 | `sm:1749-1755`, `sm:5538-5556`, `ps:186`, `app.jsx:1221` |
| Weghinweise nur der Reihe nach | `ps:679` |
| Rallye (nach v1): ein Hinweis kostet 25 % der Punkte | `rally-strings-play.jsx:127` |

Für Rätselhinweise gibt es in der PWA also keinen Preis. Deshalb kostet hier jeder
Hinweis 0 Münzen, bis Janek anders entscheidet (J30).

## 3. Der Vertrag

```
public.get_puzzle_hints(p_puzzle_version_id uuid, p_language text) returns jsonb

public.buy_puzzle_hint(p_puzzle_version_id uuid, p_language text,
  p_number integer, p_shown_price bigint, p_operation uuid) returns jsonb
```

`authenticated` darf aufrufen, Gastkonten und `anon` nicht.

**`get_puzzle_hints`** liefert eine Liste, sortiert nach Nummer. Ohne Hinweise
ist sie leer.

| Feld | Bedeutung |
|---|---|
| `number` | Nummer, beginnt bei 1 |
| `price` | was er dieses Konto jetzt kostet; 0, wenn schon aufgedeckt |
| `bought` | schon aufgedeckt, auch wenn es nichts gekostet hat |
| `text` | der Text, sonst `null` |

**`buy_puzzle_hint`** deckt einen Hinweis auf, auch einen kostenlosen. Antwort
unter `data`: `puzzle_id`, `puzzle_version_id`, `language`, `number`, `text`,
`already_bought`, `paid_coins` (was dieser Aufruf gebucht hat) und
`coin_balance` danach.

`p_shown_price` ist der Preis, den die App angezeigt hat. Er bestimmt nichts. Passt
er nicht zur Regel, lehnt der Server ab und bucht nicht, auch wenn der neue Preis
niedriger ist. Ist der Hinweis schon aufgedeckt, spielt er keine Rolle mehr.

| Code | Wann |
|---|---|
| `42501` | ohne Konto, Gastkonto, gelöschtes Konto |
| `22023` `published puzzle required` | unbekannt, Entwurf, archiviert, Fakt oder Stadt nicht veröffentlicht; absichtlich nicht unterscheidbar |
| `22023` `puzzle not available in this language` | keine Fassung in dieser Sprache, kein Ersatz durch Deutsch (E-08) |
| `22023` `hint not available` | diese Nummer gibt es nicht |
| `22023` sonst | fehlendes Argument, Operationskennung mit anderem Inhalt |
| `40001` `puzzle version is no longer current` | neue Fassung: Rätsel neu laden |
| `40001` `hint price changed` | Preis hat sich geändert, `detail` nennt den neuen: Liste neu laden und noch einmal fragen |
| `55000` `previous hint required` | ein früherer Hinweis ist noch zu |
| `55000` `not enough coins` | zu wenig Münzen, `detail` nennt das Guthaben |

Bei keinem dieser Fehler wird etwas gebucht.

**Einmal bezahlt gilt** für das Rätsel, nicht für die Fassung: nach einer
Textkorrektur und in der anderen Sprache ist derselbe Hinweis offen. Ist das
Rätsel nicht mehr veröffentlicht, ist auch Gekauftes nicht mehr lesbar.

## 4. Preise einstellen

Eine Regel für alle Rätsel, als Preis je Nummer. Für höhere Nummern gilt der
letzte. `{0}` heißt: alle kostenlos. Ohne neue Migration, nur als `postgres`:

```sql
select private.configure_puzzle_hint_prices(
  array[0, 5]::bigint[],   -- erster kostenlos, jeder weitere 5 Münzen
  1,                       -- zuletzt gültige Version der Regel
  'J30 entschieden');
```

Der Aufruf steht danach im `audit_log`. Schon Aufgedecktes bleibt, wie es ist:
wer einen Hinweis kostenlos bekam, zahlt ihn nicht nach.

`cost_rule_id` an der einzelnen Zeile bleibt gesperrt. Veröffentlichte Hinweise
sind unveränderlich, ein Preis dort ließe sich nur mit einer neuen Fassung jedes
Rätsels ändern (D11).

## 5. Warum niemand doppelt zahlt

Drei Dinge sichern das unabhängig voneinander: die Sperre je Konto (dieselbe wie
beim Sammeln und Auswerten), der Schlüssel aus Konto, Rätsel und Nummer, und die
Buchung `puzzle_hint:<Rätsel>:<Nummer>`, die es je Konto nur einmal gibt.

Gemessen mit echten Parallelverbindungen am 16.12.2026:

| Versuch | Ergebnis |
|---|---|
| Derselbe Hinweis in zwei offenen Transaktionen | eine Buchung; der zweite bekommt den Text für 0 |
| 30 Münzen, zehn Rätsel zugleich für je 20 | einer geht durch, neun `not enough coins`, Guthaben 10 |
| Kauf gegen Konto löschen | kein Deadlock, danach keine Zeile übrig |
| Wie der erste, aber ohne die Sperre | der zweite scheitert an der Buchung, gezahlt wird einmal |

## 6. Konto löschen

`app.puzzle_hint_purchases` gehört dem Konto und wird mit ihm gelöscht.
`private.delete_my_account` ist dafür in der neuen Migration ersetzt, mit genau
einer Zeile mehr, und gehört weiter `fact_eraser`. Münzen verfallen wie bisher.

## 7. Abweichungen von der PWA

| Was | Warum |
|---|---|
| Alle Hinweise eines Rätsels statt nur einem | Die Daten haben bis zu drei, und die Tabelle ist dafür gebaut. |
| Ein Preis ginge vom Guthaben ab | So ist die Aufgabe gestellt: Kosten als Wallet-Buchung. Die PWA kürzt bei Weghinweisen den Lohn. J30. |
| Nur mit Konto | In der PWA liegt alles am Gerät. Hier gehört Gekauftes einem Konto, und Gäste können Rätsel ohnehin nicht auswerten. |
| Reihenfolge auch beim Rätsel | Aus den Weghinweisen übernommen. Der dritte Hinweis verrät oft fast die Lösung. |

## 8. Für P21

- Die Liste erst laden, wenn jemand nach einem Hinweis fragt, und in der Sprache
  der App.
- Ist das Rätsel gelöst, den Knopf ausblenden. Der Server verkauft auch dann noch.
- Bei Netzfehler dieselbe Operationskennung wiederverwenden. Eine neue kostet
  trotzdem nichts doppelt.
- Gästen keinen Knopf zeigen, der nur einen Fehler bringt.
- Kostet ein Hinweis etwas, muss der Preis vor dem Tippen dastehen.

## 9. Offen

- J30 Preis, D11 an Dairen.
- Ein gelöstes Rätsel zahlt 10 Münzen (J24, seit P47). Kosten alle Hinweise
  zusammen mehr, verliert man mit Hinweisen Münzen. Der Server erzwingt diese
  Grenze nicht.
- Weghinweise zur nächsten Station (0, 20, 30) sind nicht Teil dieses Pakets.
  Ihre Texte liefert heute keine Schnittstelle.
- Zurücknehmen: die beiden Funktionen entziehen genügt, die App zeigt dann keine
  Hinweise. Die Tabelle erst löschen, wenn keine bezahlten Käufe darin stehen.
