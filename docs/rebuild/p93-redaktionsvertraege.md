# P93 Redaktionsverträge für die Faktenpipeline

## Contract (for Dairen: yes or adjust)

Migration `supabase/migrations/20261222110000_editor_contracts.sql`, tests
`supabase/tests/database/89_redaktionsvertraege.test.sql` (59 checks). Built
on your answer of 21.12.2026, section 6: extend the editorial draft and
approve path, no `service_role` import RPC.

**Common to every write below:** caller must be a registered account with an
active `editor` or `admin` role (`private.has_role`); `anon` and `service_role`
have no execute right. `p_operation` is required (`22023 operation_id
required`). Same operation with the same arguments returns the stored receipt
and writes nothing; same operation with different arguments is `22023
operation_id payload conflict`. Every successful write adds one row to
`private.audit_log`. Languages come from `private.app_languages()` (today
`de`, `en`, J75); whether content may be published is still decided only by
`validate_fact` and `validate_puzzle`.

| Function | Inputs (new parts in bold) | Output `data` | Error codes |
|---|---|---|---|
| `public.save_editor_fact_draft(p_id bigint, p_expected_version bigint, p_payload jsonb, p_operation uuid)` | payload v1 as before. `texts[]`: at most one per app language, **`hook`** string (1 to 60 characters after trimming) or `null`. **`external_ref`** `{source_system, external_id}`: `source_system` matches `^[a-z][a-z0-9_]{1,31}$`, `external_id` 1 to 256 bytes, not blank. New draft: `p_id null`, version `0`. | `fact_id`, `state: draft`; `entity_version` | `42501 editor role required`; `22023 hook must be 1 to 60 characters`; `22023 invalid external_ref`; `22023 fact already has another external id in this source system`; `22023 unique app-language texts and explicit translation_status required`; `22023 fact array limit exceeded`; `23505 external id already linked` (`detail` = existing fact id); `40001 editorial fact draft state/version conflict` |
| `public.get_editor_fact_draft(p_id bigint)` | draft id | `fact`, `texts` (now with `hook`), `sources`, **`external_ids`** | `42501` |
| `public.save_editor_puzzle_draft(p_id uuid, p_fact_id bigint, p_expected_version bigint, p_payload jsonb, p_operation uuid)` | payload v1 as before. `texts[]`: at most one per app language, **`hints`** array of 0 to 10 non-blank strings (16 KiB each), hint number = position from 1. Every save replaces all hints of the draft. | `puzzle_id`, `puzzle_version_id`, `fact_id`, `state: draft`; `entity_version` | `42501 editor role required`; `22023 hints must be a list of up to 10 nonempty texts`; `22023 unique app-language question and choices required`; `22023 invalid puzzle arrays/numbers`; `40001 new puzzle draft state/version conflict`; `0A000` now only for media and operands |
| `public.get_editor_puzzle_draft(p_id uuid)` | draft id | as before, each text with **`hints`** | `42501` |
| `public.publish_fact(...)`, `public.publish_puzzle(...)` | unchanged, reason required | unchanged | unchanged; J75 via `23514 approved complete text required in every app language`, `23514 every hint required in every app language`, `23514 approved translation must cover all populated German base fields` (hook included) |
| **`public.approve_new_fact_submission(p_id uuid, p_expected_version bigint, p_quality_score smallint, p_translations jsonb, p_reason text, p_operation uuid)`** (new overload) | `p_translations`: `null` or array of submission-shaped texts (`language_code`, `title`, `body`, `body_extra`, `body_background`, `body_today`, `place`, `caption`, `source_display`). Only app languages the author did **not** write, each once. Stored as approved. | `submission_id`, `state: approved`, `fact_id`, `fact_version`, `revision`; audit row gets `translated_languages` | `42501 editor role required`; `22023 review reason required`; `22023 translations must be a list of app-language texts`; `22023 translation language must be a unique app language`; `22023 translation must not replace an authored language`; `22023 unsupported text fields`; `22023 invalid typed text fields`; `40001 submission state/version conflict`; `23514` from `validate_fact` |
| `public.approve_new_fact_submission(p_id, p_expected_version, p_quality_score, p_reason, p_operation)` | unchanged | unchanged | unchanged; now calls the overload with `null`, so its receipt hash is identical to before |

## 1. Wie die Pipeline damit arbeitet

Die Pipeline meldet sich mit Janeks Konto an, das in der Produktion die Rolle
`editor` braucht (Must 6). Kein Schlüssel mit Dienstrolle, kein eigener
Importweg. Ein Fakt kommt in vier Aufrufen hinein:

1. `save_editor_fact_draft(null, 0, …)` mit deutschem und englischem Text, je
   mit Hook, Quellen und `external_ref` (zum Beispiel
   `{"source_system":"fact_pipeline","external_id":"GOE-0001"}`).
2. `save_editor_puzzle_draft(null, fact_id, 0, …)` je Rätsel, Frage, Lösung
   und Hinweise in beiden Sprachen.
3. `publish_fact(fact_id, version, Grund, …)`.
4. `publish_puzzle(puzzle_id, version_id, version, Grund, …)` je Rätsel.

Bricht ein Lauf ab, wiederholt die Pipeline den Aufruf mit derselben
`operation_id` und bekommt dieselbe Quittung. Hat sie die Operation verloren
und legt den Fakt neu an, antwortet die Datenbank `23505 external id already
linked` und nennt im `detail` die ID des Fakts. Damit liest sie den Entwurf über
`get_editor_fact_draft` und speichert mit `p_id` weiter. Einen zweiten Fakt
gibt es nicht.

## 2. Was gebaut ist

| Stelle | Vorher | Jetzt |
|---|---|---|
| Hook (D3, Frage 1) | `save_editor_fact_draft` lehnte `hook` ab (`unknown or missing draft fields`) | Feld `hook` je Text, 1 bis 60 Zeichen nach dem Trimmen wie die Prüfregel `fact_texts_hook_length`, aber mit eigener Meldung `22023` statt der Meldung der Prüfregel. Zurückgelesen über `get_editor_fact_draft`. |
| Englisch eines redaktionellen Fakts | ging schon, aber mit `de`/`en` fest im Code | dieselbe Form, Sprachen aus `private.app_languages()`, höchstens ein Text je Sprache der App |
| Englisch einer Einreichung (D11, Frage 3) | eine Einreichung in einer Sprache ließ sich seit J75 nicht mehr freigeben, und die Redaktion hatte keinen Ort für die zweite | `p_translations` bei der Freigabe. Die Redaktion schreibt nur Sprachen dazu, die die Person nicht geschrieben hat; den Text der Person ändert sie nicht. Auch eine englische Einreichung bekommt so ihr Deutsch. |
| Rätsel | ging schon, Sprachen fest | Sprachen aus `private.app_languages()` |
| Hinweise (D11, Frage 2) | `save_editor_puzzle_draft` brach mit `0A000` ab, sobald ein Hinweis da war; Hinweise kamen nur per SQL | Liste `hints` je Sprache, Nummer gleich Stelle. Ob jeder Hinweis in jeder Sprache da ist, prüft `validate_puzzle` bei der Veröffentlichung (J75). |
| Stabile Kennung (Dairen, Abschnitt 6) | `app.fact_external_ids` gab es, aber keinen Schreibweg | `external_ref` im Entwurf, eine Kennung je Fakt und Quelle |

`fact_runtime` bekam genau die Rechte, die das braucht: `insert` und `delete`
auf `private.puzzle_hints`, `select` und `insert` auf `app.fact_external_ids`
samt Zeilenregel `runtime_access`. Clients lesen Hinweistexte weiter nicht
direkt (geprüft).

Die geänderten Funktionen behalten Signatur, Besitzer (`fact_runtime`) und
Rechte. Die alte Form von `approve_new_fact_submission` ruft die neue auf, der
Rumpf steht also nur einmal da. Ohne Übersetzungen ist ihr Quittungsinhalt
wortgleich mit dem bisherigen; eine Wiederholung über den Deploy hinweg trifft
dieselbe Quittung, und spätere Belohnungsquellen erkennen den Befehlsnamen
`approve_new_fact_submission` weiter.

## 3. Was bewusst nicht drin ist

- **Kein Weg mit Dienstrolle.** Alles läuft mit dem Konto eines Menschen mit
  Rolle, wie von dir entschieden.
- **Veröffentlichtes ändern.** Ein veröffentlichter Fakt oder ein
  veröffentlichtes Rätsel bleibt unveränderlich (`guard_fact_child`,
  `guard_puzzle_child`). Eine Korrektur braucht eine neue geprüfte Fassung, die
  es noch nicht gibt. Weil J75 beide Sprachen schon zum Veröffentlichen
  verlangt, muss eine Übersetzung nie nachträglich an Veröffentlichtes.
- **Hook bei Einreichungen.** Der Creator der App schreibt keinen Hook, die
  Freigabe nimmt also auch keinen an.
- **`get_fact_text` mit Hook.** Du hast geschrieben: erst wenn der Client die
  Funktion benutzt. Er tut es nicht; der Hook steht in `public.facts`.
- **Bilder und Operanden in Rätseln.** Weiter `0A000`, bis Paket 012 einen
  geprüften Upload hat.
- **Kennung für Rätsel.** Siehe D33.

## 4. Was Dairen prüft (D33)

1. `external_ref` ist eine Ergänzung über die vier bestellten Teile hinaus,
   nach deinem Satz zur stabilen externen ID. Form, Muster der Quelle und die
   Regel „eine Kennung je Fakt und Quelle“.
2. Die Freigabe mit Übersetzungen ist eine zweite Form derselben Funktion.
   PostgREST wählt sie über die Namen der Argumente; wer `p_translations`
   nicht schickt, ruft die alte. Lieber ein eigener Name?
3. Höchstens zehn Hinweise je Sprache. Der Seed hat 1 bis 3, der Lohn fällt
   ab dem dritten auf 1 Münze (J30).
4. Die Freigabe prüft die Sprache des Textes der Person weiter nicht gegen
   `app_languages()` (E-223). Empfehlung: ablehnen; gebaut erst nach deinem Ja,
   weil es das Verhalten für Einreichungen ändert.

## 5. Ausgeführt

| Prüfung | Ergebnis |
|---|---|
| `89_redaktionsvertraege` gegen den alten Stand | rot: `unknown or missing draft fields` beim ersten Entwurf mit Hook, dazu Prüfung 2 (Freigabe mit Übersetzungen fehlt) und 3 (Sprachen fest im Code) |
| Mutationsprobe: Rollenprüfung in `save_editor_fact_draft` entfernt | 1 von 59 rot („ohne Redaktionsrolle kein Entwurf“) |
| Mutationsprobe: Schutz des Textes der Person in der Freigabe entfernt | 1 von 59 rot („den Text der Person überschreibt die Redaktion nicht“) |
| Mutationsprobe: Grenze 10 Hinweise auf 20 gesetzt | 1 von 59 rot („höchstens zehn Hinweise“) |
| `npx supabase@2.116.0 db reset` | Exit 0 |
| `npx supabase@2.116.0 test db` | Exit 0, 23 Dateien, 867 Tests |
| `npx supabase@2.116.0 db lint --level warning` | Exit 0; 20 Funktionen in `private` gemeldet wie vor P93 (E-211). Bei den beiden Entwurfsbefehlen nur die alte Meldung zu `langs:='{}'` aus Dairens Rumpf, nichts Neues. |

Die Mutationen liefen nur gegen die lokale Datenbank und sind durch das
folgende `db reset` wieder weg. Flutter-Tests liefen nicht, die App ist
unverändert.
