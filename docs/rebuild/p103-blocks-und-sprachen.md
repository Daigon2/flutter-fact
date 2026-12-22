# P103 Blockierte Geschichten und Sprachen von Einreichungen

Stand 22.12.2026. Grundlage: Dairens Antworten zu D33 und D35
(`docs/rebuild/antworten-dairen-2026-12-22.md`), Befunde E-223 und E-275.
Migration `supabase/migrations/20261222170000_blocked_stories_submission_languages.sql`.
Die versionierten Hinweisabzüge (D32) gehören nicht dazu, die baut Dairens Seite
in PR 97.

## 1. Geschichten blockierter Verfasser (E-275)

`public.facts` lässt sie seit P84 weg. Zwei andere Lesewege taten das nicht:

| Funktion | Vorher | Jetzt |
|---|---|---|
| `private.get_my_archived_facts()` | eine archivierte Geschichte blieb im Reisebuch, auch nach dem Block | fehlt, solange der Block besteht |
| `public.get_fact_text(id, sprache)` | gab Titel und Text jeder veröffentlichten Geschichte heraus | liefert `null`, wie bei einem unbekannten Fakt |

Beide fragen `private.story_blocked`, dieselbe Funktion wie `public.facts`. Sonst
sind die Rümpfe unverändert. Die Sammlung selbst bleibt, und nach dem Aufheben
des Blocks ist alles wieder da. Ein Spieler-Block blendet weiter keine Geschichte
aus, sonst verriete er den Verfasser. Die App ruft `get_fact_text` heute nicht auf.

**Geprüft und so gelassen**, weil dort kein Text der Person herauskommt:

- `get_fact_puzzles` und `get_puzzle_hints` liefern zu einer bekannten Fakt- oder
  Rätselkennung weiter die Rätsel einer blockierten Geschichte. Rätsel schreibt
  die Redaktion. Die Karte zeigt den Fakt nicht mehr an.
- Das Daily kann auf einen Community-Fakt verweisen. Sein Text ist ein eigener,
  von der Redaktion geschriebener. Ob ein Block auch dort gelten soll, ist eine
  Produktfrage.
- `get_my_blocks` nennt den Titel der Geschichte mit Absicht, damit man den Block
  wiederfindet.

## 2. Einreichungen nur in Sprachen der App (D33, E-223)

Gemessen vor der Änderung, je einmal gespeichert, eingereicht und freigegeben:

| Sprachen der Texte | Ergebnis vorher |
|---|---|
| `de`, `en`, `fr` | ging durch, Französisch stand öffentlich in `_i18n` |
| `de-DE`, `de`, `en` | ging durch |
| nur `fr` | erst bei der Freigabe `23514`, wegen der fehlenden Sprachen |
| `DE`, `en` | erst bei der Freigabe `23514`, aus der Domäne |

Jetzt antworten `save_submission`, `transition_submission` (nur beim Einreichen)
und beide Formen von `approve_new_fact_submission` mit `22023 submission language
must be an app language`; `detail` nennt die erlaubten. Die Liste kommt aus
`private.app_languages()`. Mehr Wege für eine Einreichung gibt es nicht, die
Tabelle selbst ist für Clients nur lesbar.

- Ein Entwurf darf weiter unfertig sein, auch ohne Text oder ohne Sprachangabe.
- Zurückziehen und Ablehnen gehen weiter, auch wenn eine alte Zeile eine fremde
  Sprache enthält.
- Die Sprache einer Quelle zählt nicht: eine französische Quelle bleibt erlaubt.
- Die Prüfung steht hinter `command_begin`. Wer einen Befehl wiederholt, der vor
  dem Deploy gelungen ist, bekommt seine alte Quittung.

Die App meldet `22023` schon als „Inhalt abgelehnt“ (`SubmissionFailureKind.invalid`).

## 3. Gemessen

Lokal, Supabase-CLI 2.116.0:

| Prüfung | Ergebnis |
|---|---|
| Neue Tests gegen den alten Stand | rot: 9 Fehler und Abbruch in `94_einreichung_sprachen`, 6 Fehler in `99_blockierte_geschichten` |
| `db reset` von null | Exit 0 |
| `db lint --level warning` | Exit 0, keine Meldung zu einer der geänderten Funktionen |
| `test db` | Exit 0, 27 Dateien, 1008 Tests, davon 49 neu (26 und 23) |
| `ziel_test.sh`, `pruefen.sh` | Exit 0, 23 von 23 und 61 von 61 |
| Sechs Mutationen, je eine Prüfung entfernt oder verkürzt | jede rot, danach wieder 1008 grün |
| Vergleich der Funktionen vorher und nachher | nur die gewollten Bedingungen in den Funktionen; Besitzer und Rechte gleich, neu nur `private.require_app_languages` |
| Zusammen mit dem Stand von PR 97 vom 22.12.2026 | `db reset` Exit 0, 1023 Tests grün, ohne Teststadt |

## 4. Nicht geprüft

- Kein Lauf gegen die Produktion und keiner in der CI.
- Die App lief nicht gegen diesen Stand.
- Dass eine Quittung von vor dem Deploy weiter gilt, ist aus der Reihenfolge im
  Code gelesen, nicht getestet.
- Kommt eine App-Sprache wieder weg, lassen sich offene Einreichungen darin nicht
  mehr freigeben, nur noch ablehnen oder zurückziehen.
