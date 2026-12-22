# P92 Fakten archivieren

Stand 22.12.2026. Grundlage: J74 (Janek, 21.12.2026), J79 (Empfehlung, so
gebaut), `docs/rebuild/fragen.md`. Migration
`supabase/migrations/20261222100000_archive_fact.sql`, Test
`supabase/tests/database/91_archivieren.test.sql` (55 Prüfungen).

## 1. Der Befehl

`public.archive_fact(p_id bigint, p_expected_version bigint, p_reason text, p_operation uuid)`
ist gebaut wie `publish_fact`: ein Wrapper mit den Rechten des Aufrufers in
`public`, die Arbeit in `private.archive_fact` (`security definer`,
`search_path=''`, Besitzer `fact_runtime`), ausführbar nur für `authenticated`.

| Fall | Antwort |
|---|---|
| ohne Anmeldung (`anon`) | `42501`, kein Ausführungsrecht |
| Konto ohne Rolle, Moderation, anonyme Sitzung | `42501 editor role required` |
| Grund leer, `null` oder über 4000 Zeichen | `22023 archive reason required` |
| falsche oder fehlende Version, Entwurf, unbekannter oder schon archivierter Fakt | `40001 fact state/version conflict` |
| ohne `operation_id` | `22023 operation_id required` |
| dieselbe Operation noch einmal | dieselbe Quittung, keine zweite Protokollzeile |
| dieselbe Operation mit anderem Inhalt | `22023 operation_id payload conflict` |
| Erfolg | `data`: `fact_id`, `state: archived`; `entity_version` ist die alte Version plus 1 |

Jede Archivierung schreibt eine Zeile in `private.audit_log`: Aktion `archive`,
Typ `fact`, Grund, Operation, `changes` mit Zustand und Version. Rechte brauchte
`fact_runtime` keine neuen: `update(status, version, updated_at)` auf
`app.facts` und das Einfügen ins Protokoll gab es schon. Den Übergang selbst
prüft weiter `guard_fact`; zurück nach `published` geht es nicht, auch nicht mit
vollen Rechten.

Rätsel des Fakts bleiben unberührt (`archived_at` bleibt leer). Jeder Leseweg
zu Rätseln und Hinweisen fragt schon nach dem Zustand des Fakts.

## 2. Wo ein archivierter Fakt verschwindet

Geprüft in `91_archivieren`, für Gast und Konto:

| Leseweg | Filter | Stand |
|---|---|---|
| `public.facts` (Karte, Liste, Jagd) | `status='published'` in der Sicht und in der Zeilenregel `public_fact` | war schon so |
| `app.facts`, `app.fact_texts` direkt | Zeilenregeln `public_fact`, `public_fact_text` | war schon so |
| `get_fact_text` | über die Zeilenregeln | war schon so |
| `get_fact_puzzles` (Jagd) | `f.status='published'` | war schon so |
| `get_puzzle_hints`, `buy_puzzle_hint`, `submit_puzzle_answer` | `22023 published puzzle required` | war schon so |
| `collect_fact`, `record_offline_collection`, `set_saved(true)` | `22023` | war schon so |
| Daily: Feed, heute, Raten, neue Antwort | `daily_available` | **neu** (E-214) |

Beim Daily hängt alles an `private.daily_available`: eine Fassung, deren
Geschichte auf einen archivierten Fakt zeigt, ist nicht verfügbar. Damit fällt
sie aus `next` im Feed, und `reveal_daily_guess`, `get_daily_story` und
`submit_daily_action` antworten `Daily not issued`, solange noch keine Antwort
des Kontos da ist. `daily_feed` und `daily_today` hätten bei der Geschichte von
heute sonst einen Fehler geworfen statt sie wegzulassen; beide nehmen jetzt nur
eine verfügbare Geschichte als heute. Ist die Geschichte von heute archiviert,
bleibt `today` leer, bis die Redaktion eine andere plant. Geschichten zu einem
Entwurf bleiben wie bisher möglich.

## 3. Was dem Sammler bleibt (J74)

| Was | Warum es bleibt | Geprüft |
|---|---|---|
| Eintrag in `collected_facts` | die Tabelle kennt keinen Zustand | ja |
| Münzen, XP, Punkte | Journale, unabhängig vom Fakt | ja, `wallet_balance` und `progress_totals` gleich |
| gespeicherte Medaillenstufen | `medal_values` zählt Sammlungen ohne Zustandsfilter, Stufen steigen nur | ja, `user_medals` gleich |
| Rangliste | rechnet aus dem Journal | nicht eigens, gleiche Quelle |
| Stadtfortschritt in `get_my_medals` | **neu**: ein archivierter Fakt zählt für den, der ihn bestätigt gesammelt hat, in Zähler und Nenner weiter (E-215) | ja, A bleibt bei 1 von 10, B fällt auf 0 von 9 |
| beantwortete Daily-Geschichte | `daily_get` prüft die Verfügbarkeit nur ohne Antwort | ja |
| Lesezeichen entfernen | `set_saved(false)` fragt nicht nach dem Zustand | ja |

## 4. Das Reisebuch des Sammlers (J79)

`public.get_my_archived_facts()` liefert die archivierten Fakten, die das eigene
Konto gesammelt hat, als JSON-Liste mit genau den Schlüsseln einer Zeile aus
`public.facts` (der Test vergleicht sie mit den Spalten der Sicht, damit beide
nicht auseinanderlaufen). `puzzle_fit` ist leer, `next_hints` ist `null`, in
`_i18n` stehen nur freigegebene Texte. Nur mit Konto (`42501` sonst); wer den
Fakt nie gesammelt hat, bekommt eine leere Liste.

Die App liest das noch nicht. Ihr Reisebuch schneidet die Sammlung mit
`allFactsProvider`, und dort fehlt der archivierte Fakt (E-216). Das baut P96;
Dart ist in P92 unverändert.

## 5. Was Dairen prüft

1. `20261222100000_archive_fact.sql` ersetzt vier deiner Funktionen mit
   `create or replace` als `fact_runtime`: `daily_available`, `daily_feed`,
   `daily_today` (je eine Bedingung mehr) und `get_my_medals` (Stadtfortschritt).
   Rechte und Besitzer bleiben. Die Rümpfe sind sonst wortgleich.
2. Ob eine Tagesgeschichte zu einem archivierten Fakt wirklich verschwinden soll
   oder eine eigene Archivierung bekommen soll (heute gibt es keine).
3. Offline-Notizen nach dem Archivieren werden abgelehnt (E-217).

## 6. Ausgeführt

| Prüfung | Ergebnis |
|---|---|
| `91_archivieren` gegen den alten Stand | rot: `function public.archive_fact(...) does not exist` |
| Stadtfortschritt vor der Änderung an `get_my_medals` | rot: `have [0, 9]`, `want [1, 10]` |
| Mutationsprobe: Bedingung in `daily_available` entfernt | 4 von 54 rot (Feed, heute, `get_daily_today`, Raten) |
| Mutationsprobe: Rollenprüfung in `archive_fact` entfernt | rot: die drei Rollenfälle, danach Abbruch des Laufs |
| `npx supabase@2.116.0 db reset` | Exit 0 |
| `npx supabase@2.116.0 test db` | Exit 0, 22 Dateien, 808 Tests |
| `npx supabase@2.116.0 db lint --level warning` | Exit 0; 20 Funktionen in `private` gemeldet wie vor P92 (E-211), keine neue |

Die Mutationen liefen nur gegen die lokale Datenbank und sind durch das
folgende `db reset` wieder weg. Flutter-Tests liefen nicht, die App ist
unverändert.
