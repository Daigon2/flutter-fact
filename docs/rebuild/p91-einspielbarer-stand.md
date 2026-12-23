# P91 Einspielbarer Datenbank-Stand

Stand 22.12.2026. Grundlage: Dairens Antworten vom 21.12.2026
(`docs/rebuild/antworten-dairen-2026-12-21.md`, PR #72), Janeks Entscheidungen
J30 und J75 (`docs/rebuild/fragen.md`), Liste für Dairen
`docs/handover/dairen-todo.md`, Must 4.

## 1. Warum die wartenden Dateien umgeschrieben werden dürfen

Die Produktion `ulnhwlynoecztcykbqtj` steht auf `20261212084716_my_submissions_read`
(Projektübersicht vom 21.12.2026, „Last migration: my_submissions_read“). Keine
der Dateien ab `20261216090000` war je live. Die Supabase-Integration spielt beim
nächsten Deploy alle fehlenden Dateien der Reihe nach ein, und zwar in einem
Schritt. Was dort ankommt, ist also der Endstand aller Dateien, nicht ihre
Geschichte im Repository.

Deshalb ist es hier richtig, eine nie ausgespielte Datei **an Ort und Stelle**
zu ändern, statt eine zweite Migration hinterherzuschicken, die den ersten
Schritt zurückbaut. Ein Rückbau per Folgemigration hätte die Rolle
`fact_eraser` in der Produktion erst angelegt und dann wieder entfernt, und die
gelockerten Spalten wären für einen Moment wirklich locker gewesen.

Diese Regel gilt nur, solange eine Datei nie live war. Sobald Dairen deployt hat,
ist jede ausgespielte Datei unveränderlich, und jede Änderung ist eine neue
Migration.

Die Dateinamen bleiben, damit die Reihenfolge gleich bleibt. Neu ist genau eine
Datei am Ende: `20261222090000_puzzle_reward_hints.sql`. Damit warten jetzt
vierzehn Dateien.

## 2. Was sich je Datei ändert

| Datei | Vorher | Jetzt |
|---|---|---|
| `20261216120000_delete_account.sql` | Rolle `fact_eraser`, Ausnahme in fünfzehn Wächtern, `published_by`, `created_by`, `planned_by` dürfen leer sein, `private.erase_auth_account`, `private.delete_my_account`, `public.delete_my_account`, drei Indizes, Rechte von `postgres` auf `request_actor` | **leer**, nur ein Kommentar, warum. Dairen D10: dieser Weg geht nicht live. |
| `20261216130000_puzzle_hints.sql` | baute auf `fact_eraser` auf (Ausnahme im Wächter der Käufe, Zeilenregeln, neue Fassung von `delete_my_account`) | ohne den Löschteil; der Wächter `puzzle_hint_purchase_immutable` gilt für jede Rolle. Kommentar zu J30. |
| `20261216140000_base_languages.sql` | zwei eigene Trigger `fact_languages` und `puzzle_version_languages` neben `validate_fact` und `validate_puzzle` | **eine Regel**: `private.app_languages()` nennt die Sprachen (heute `de`, `en`), `validate_fact` und `validate_puzzle` fragen sie. Keine Trigger mehr. Dazu P76: `validate_puzzle` lehnt Lösungsmarker ab. |
| `20261222090000_puzzle_reward_hints.sql` | neu | J30: Lohn nach Hinweisen, im Journal geprüft. |

Alle anderen wartenden Dateien sind unverändert. `supabase/seed.sql` verliert die
sechs Lösungsanhänge; der Seed geht ohnehin nicht in die Produktion (die
Integration spielt ihn im Produktionszweig nicht mit aus, und er legt ein
Redaktionskonto mit fester Kennung an).

Neben den Migrationen:

- `supabase/teststadt/laden.sql` (erzeugt von `tool/build_test_city.dart`) und
  `entfernen.sql` prüfen die Migrationen in ihrem neuen Stand. `laden.sql`
  trägt als Herausgeber das älteste Konto mit aktiver Redaktionsrolle ein, weil
  `published_by` Pflicht bleibt; ohne so ein Konto bricht es ab. Die Teststadt
  gehört laut Dairen ohnehin nur in eine Wegwerf-Datenbank (D12).
- `supabase/teststadt/pruefen.sql` ohne die drei Löschfälle; 61 von 61 lokal.
- `tool/import_legacy_facts.dart` schneidet „→ ANTWORT_KURZ: …“ ab, wie die PWA
  (`hunt-generator.jsx:93-104`). Bleibt danach keine Frage übrig, entsteht kein
  Rätsel.

## 3. Konto löschen: was nicht mitgeht, und was für den neuen Weg bleibt

Nicht ausgespielt wird alles aus P14: keine Rolle, keine Zeilenregeln, keine
Ausnahme in einem Wächter, keine Funktion, die in `auth.*` löscht. Die App ruft
die Funktion seit P73 nicht mehr (`inAppAccountDeletionLive = false`). Ruft der
alte Weg sie doch, antwortet PostgREST mit `PGRST202`, und der Adapter macht
daraus `AuthRequestRejected` (Test in
`supabase_auth_delete_account_test.dart`). Ein zweiter Test hält fest: solange
keine Migration `public.delete_my_account` anlegt, bleibt der Schalter aus.

`60_konto_loeschen.test.sql` prüft jetzt das Gegenteil von früher: keine
Funktion, keine Rolle, keine `erase*`-Zeilenregel, keine Funktion, die den alten
Weg nennt, alle sechzehn Wächter ohne `WHEN`, die vier Spalten wieder Pflicht und
jeder Verweis auf ein Konto `on delete restrict`.

Für Dairens neuen Weg über die Admin-API (P79) bleibt aus dem alten Entwurf, was
schon gemessen ist. Der vollständige Entwurf liegt in der Git-Geschichte
(`20261216120000_delete_account.sql` bis Commit `05883eb`) und in
`docs/rebuild/p14-konto-loeschen.md`.

- **Tabellenverzeichnis.** Vierundzwanzig Tabellen gehören einem Konto, acht
  Spalten verweisen nur auf eins (Herausgeber, Prüfer, Planer, Vergeber der
  Rolle, Akteur im Protokoll). Dazu kommt `app.puzzle_hint_purchases`. Weil
  alles `on delete restrict` ist, scheitert jeder Löschweg laut, sobald eine
  Tabelle fehlt.
- **Entkoppelte Historie.** Veröffentlichtes bleibt, ohne Person. Dafür müssen
  `private.fact_revisions.published_by`, `app.daily_stories.created_by`,
  `app.daily_story_versions.created_by` und `app.daily_schedule.planned_by`
  leer werden dürfen, und eine geprüfte Einreichung auch ohne `reviewer_id`. Im
  Abzug einer Fassung steht der Verfasser ein weiteres Mal
  (`snapshot->'fact'->>'author_id'`).
- **Wächter.** Fünfzehn Wächter verbieten Ändern und Löschen auch für
  `postgres`. Der alte Entwurf nahm eine Rolle aus; Dairen will das nicht.
- **Sperrreihenfolge.** Zuerst die Profilzeile (`for update`), denn jede neue
  Zeile eines Kontos braucht sie für ihren Fremdschlüssel. `buy_puzzle_hint`
  schreibt deshalb das Journal vor dem Guthaben.
- **Auth.** Sitzungen, Identitäten, Einmalcodes und MFA hängen mit `on delete
  cascade` an `auth.users`; `auth.refresh_tokens`, `auth.flow_state` und
  `auth.audit_log_entries` nicht. Ausgestellte JWTs leben nach dem Löschen bis
  zum Ablauf weiter, FACT muss sie selbst sperren (Dairen).
- **Storage.** Dateien löscht nur die Storage-API. Heute gibt es keinen Bucket.
- **Wer eine aktive Rolle hat**, sollte sich nicht selbst löschen können.

## 4. Die Sprachregel als eine Regel (J75, D11)

Janek hat am 21.12.2026 endgültig entschieden: jeder Fakt, jedes Rätsel und
jeder Hinweis in jeder Sprache der App, ohne Ausnahme und ohne deutschen
Rückfall. Die Pflicht aus `base_languages` bleibt also. Dairens Punkt aus PR #72
war, sie nicht doppelt zu prüfen.

| Was | Prüft | Meldung (`23514`) |
|---|---|---|
| freigegebener, vollständiger Text des Fakts | `validate_fact` | `approved complete text required in every app language`, `detail` nennt die fehlenden |
| Name der Stadt, Name der Kategorie (auch in der Grundsprache des Fakts) | `validate_fact` | `city and category names required in every app language` |
| Fragetext des Rätsels | `validate_puzzle` | `puzzle text required in every app language` |
| jeder Hinweis | `validate_puzzle` | `every hint required in every app language` |

Die Sprachen stehen an einer Stelle, `private.app_languages()`. Beide Prüfungen
laufen auf jedem Weg zur Veröffentlichung, auch bei direktem SQL über
`guard_fact` und `guard_puzzle_version`. Die alte Prüfung nur auf Deutsch ist
in der neuen aufgegangen; die Regel „eine freigegebene Übersetzung füllt jedes
Feld, das der deutsche Text füllt“ ist unverändert Dairens.

Die Migration bricht ab, falls schon veröffentlichter Inhalt die Regel verletzt.
Die Produktion hat heute keinen.

## 5. Keine Lösung im Fragetext (P76, D9, E-101)

`private.puzzle_question_has_solution_marker(text)` erkennt, unabhängig von
Groß- und Kleinschreibung und nur mit folgendem Doppelpunkt:
`ANTWORT_KURZ`, `ANTWORT KURZ`, `ANTWORTKURZ`, `SHORT_ANSWER`, `SHORT ANSWER`,
`ANSWER_SHORT`, `ANSWER SHORT` (auch mit Bindestrich). Der Altbestand kennt nur
die erste Form (229 Fundstellen in der PWA). `validate_puzzle` lehnt solche
Fragen ab: `puzzle question must not contain a solution marker`.

Eine Frage, die ihre Lösung in freien Worten verrät, erkennt keine Prüfung.
Das bleibt Sache der Redaktion (Dairen, PR #72). Ein Pfeil mit Tipp
(„→ Lies das Schild“) ist kein Marker und bleibt erlaubt.

## 6. Rätsel-Lohn mit Hinweisen (J30)

**Belohnungsänderung, freigegeben von Janek am 22.12.2026.** Hinweise kosten
keine Münzen. Wer Hinweise aufdeckt, bekommt für das Rätsel weniger:

| Aufgedeckte Hinweise | 0 | 1 | 2 | 3 | 4 und mehr |
|---|---|---|---|---|---|
| Münzen | 10 | 7 | 4 | 1 | 1 |

Gebaut als `private.puzzle_reward_coins(regel, hinweise)`: Regel minus 3 je
Hinweis, nie unter 1, solange die Regel Münzen zahlt. Die Regel
`puzzle_solved` bleibt der Ausgangswert (10, J24, von Dairen bestätigt). Setzt
der Eigentümer sie auf 15, gilt 15, 12, 9, 6, 3, 1.

- **Gezählt** werden die Käufe in `app.puzzle_hint_purchases` zu diesem Rätsel,
  egal in welcher Sprache und Fassung, beim Lösen und unter der Sperre je Konto,
  die auch `buy_puzzle_hint` nimmt. Ein Hinweis nach dem Lösen ändert nichts.
- **Gezahlt** wird weiter höchstens einmal je Konto und Rätsel, mit Anlass,
  Anspruch und Journalzeile. `guard_cause_journal` rechnet den Betrag selbst
  nach; die vollen 10 für ein Rätsel mit Hinweis lehnt das Journal ab.
- **Wiederholung** mit derselben Operation liefert dieselbe Quittung.
- **Vertrag:** `submit_puzzle_answer` meldet `credited_coins` nach Abzug und neu
  `hints_used`. Die App zeigt schon heute nur `credited_coins`, also den
  richtigen Betrag.
- **Hinweispreis:** die Regel steht auf `{0}`. Die Migration bricht ab, falls
  jemand sie vorher von Hand geändert hat, damit niemand doppelt zahlt. Die
  Regel bleibt anpassbar (Dairen, PR #72).
- XP und Ranglistenpunkte ändern sich nicht; beide sind beim Rätsel 0.

Tests: `75_raetsel_lohn_hinweise.test.sql` (29), dazu angepasst
`50_raetsel_auswertung` (Feld `hints_used`) und `95_bilanz` (A löst nach drei
Hinweisen und bekommt 1 statt 7). Mutationsprobe: „nie unter 1“ auf 0 gesetzt
und „Hinweise zählen“ auf 0 gesetzt; beide Male rot.

## 7. Was Dairen vor dem Deploy prüft

Gegen eine frische Datenbank (`supabase db reset`, `supabase test db`):

1. **Dieser PR.** Die vierzehn wartenden Dateien, insbesondere die leere
   Lösch-Migration, die Sprachregel in `validate_fact` und `validate_puzzle`
   (beide Funktionen gehören dir, sie sind hier ersetzt) und
   `20261222090000_puzzle_reward_hints.sql`.
2. **D20 Daily-Feed** (`20261218090000_daily_feed.sql`): verfügbar ist alles bis
   heute Geplante plus ungeplante Reserve; Gäste raten über `reveal_daily_guess`
   ohne Speicherung. Braucht der Gast-Weg eine Begrenzung je Adresse?
3. **D21 Medaillen** (`20261218100000_medal_tiers.sql`): Trigger auf
   `collected_facts` und `puzzle_attempts`, Stufen steigen nur. Rechte von
   `fact_runtime` auf `user_medals` und die Schreiblast.
4. **D22 Rangliste** (`20261218110000_ranking_city_week.sql`): live gerechnet;
   auf eine gepflegte Tabelle umstellen, wenn „Stadt gesamt“ über etwa 300 ms
   braucht. Liest `fact_public_reader` das Journal nur wie gedacht?
   (sicherheitsrelevant)
5. **D14, D16, D17, D29** sind wie empfohlen gebaut (`docs/rebuild/fragen.md`).
6. **Neu, D32:** der Abzug von 3 Münzen je Hinweis steht als Zahl in
   `private.puzzle_reward_coins`, nicht als Regel in `reward_cause_versions`.
7. **Lint.** `supabase db lint` meldet für fünfzehn deiner Funktionen in
   `private` „permission denied for function request_actor“, weil der Linter als
   `postgres` prüft und `postgres` dort kein Ausführungsrecht hat. Das ist der
   Stand deines Schemas; verdeckt hatte es bisher die Zeile in der
   Lösch-Migration, die `postgres` das Recht gab. Der Gate-Lauf endet trotzdem
   mit 0. Gemessen am 22.12.2026: mit dem Recht 6 gemeldete Funktionen in
   `private`, ohne 20.

Danach wie in Must 4 bis 7: `pg_dump` und Restore-Probe vor dem Deploy, ein
Deploy, Migrationsliste gegen das Repository, Advisors, Rauchtest.

## 8. Ausgeführt

| Prüfung | Ergebnis |
|---|---|
| `npx supabase@2.116.0 db reset` | Exit 0 |
| `npx supabase@2.116.0 test db` | Exit 0, 21 Dateien, 753 Tests |
| `npx supabase@2.116.0 db lint --level warning` | Exit 0 (Befund siehe 7.7) |
| `bash supabase/teststadt/pruefen.sh` | Exit 0, 61 von 61 |
| Rot vor Grün | 60, 75, 80, 85 rot gegen den alten Stand; Dart-Tests für Import, Teststadt und Adapter rot vor der Änderung |

## 9. Offen

- **Die App sagt „Tipp anzeigen (kostenlos)“** (`puzzle.showTip`,
  `puzzle.hint.next`). Münzen kostet der Tipp nicht, aber er senkt den Lohn um
  3. Der Text stimmt also nur noch halb. Neuer Wortlaut ist Janeks Sache (J78).
- `supabase/seed.local.sql` liegt nur lokal und ist nicht im Repository. Er
  enthält die alten Anhänge, bis ihn jemand mit `tool/import_legacy_facts.dart`
  neu erzeugt.
- P79, der neue Löschweg, wartet auf Dairens Vertrag.

## 10. Nachtrag 23.12.2026: egal, wer einspielt (E-298)

Ohne Datenbankpasswort meldet sich die CLI als `cli_login_postgres` an und schickt dann
`set session role postgres`. Ein `reset role` in einer Migration führt zurück zur
Anmelderolle, und der nächste Befehl scheitert an deren Rechten. Alle Dateien ab
`20261216090000` enden ihre Blöcke deshalb mit `set local role postgres`.
`test/tool/migrations_test.dart` lässt `reset role` in neuen Dateien nicht mehr zu.

Gemessen ab `20261212084716`, 23 Dateien, jede in ihrer eigenen Transaktion:

| Anmeldung | Werkzeug | vorher | jetzt |
|---|---|---|---|
| `postgres` | CLI 2.116.0 | läuft durch | läuft durch |
| `cli_login_postgres` | CLI 2.116.0 | läuft durch | läuft durch |
| `cli_login_postgres` | `psql` | bricht in `20261216140000` ab | läuft durch |

Die CLI in dieser Version schickt nach jedem `reset role` von selbst noch einmal
`set session role postgres`. Sie war also nie betroffen, andere Werkzeuge schon. Lokal
wechselt sie die Rolle nur, wenn die Adresse nicht als lokal gilt, zum Beispiel
`127.0.0.2` statt `127.0.0.1`.

Schema, Besitzer, Rechte, Vorgaben und Policies sind danach gleich wie nach einem
vollständigen Reset, bei der CLI auch die Zeilen in `supabase_migrations`.

`public.cities` nimmt seine Rechte jetzt ausdrücklich zurück, bevor es Lesen erlaubt
(E-299).

## 11. Eingespielt am 23.12.2026

Um 02:08 Uhr mit `supabase db push` von `main` (fec4017), nach Janeks Freigabe. 23
Dateien, Exit-Code 0.

| Prüfung | Ergebnis |
|---|---|
| Vorher | Stand 20261212084716, keine Konten, keine Fakten; Aufbau und Einstellungen gesichert, außerhalb des Repos |
| Liste der Migrationen | alle 35 Dateien |
| Aufbau live gegen lokalen Reset | 12356 Zeilen, kein Unterschied |
| Tabellen ohne Zeilenschutz in `app`, `private`, `public` | keine |
| Rechte der Gäste in `public` | nur Lesen, nur `cities` und `facts` |
| Abfrage wie die App als Gast | Städte, Fakten und Tagesgeschichte antworten leer, Kiosk und eigene Geschichten lehnen ab |

Nicht geprüft: die Hinweise (Advisors) im Dashboard und die App mit einem echten Konto,
denn dafür fehlt noch der Mailversand.

