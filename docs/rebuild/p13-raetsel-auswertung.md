# P13 Rätsel-Auswertung auf dem Server

Stand 16.12.2026. Verhaltensquelle ist die PWA, HEAD `e24d67d`. Kürzel:
`ps` = `puzzle-sheet.jsx`, `st` = `storage.jsx`. Die App-Seite ist P21.

Migration `supabase/migrations/20261216110000_puzzle_answers.sql`, Tests
`supabase/tests/database/50_raetsel_auswertung.test.sql`. Nur lokal ausgespielt.

## 1. Was schon da war

| Stück | Wofür |
|---|---|
| `app.puzzle_versions.evaluation_type`, `private.puzzle_solutions` (`20261021225158`) | Auswertungsart und Lösung je Sprache. Lösungen liest kein Client. |
| `validate_puzzle` (ebenda) | Veröffentlicht nur, wenn jede Sprache eine Lösung hat. `combination` und `manual` lehnt es ab. |
| `get_fact_puzzles` (`20261209185054`) | Frage und Optionen je Sprache, ohne Auswertungsart und ohne Lösung. |
| `private.command_begin`/`command_finish` | Wiederholung mit derselben Operationskennung. |
| `daily_submit` (`20261209120552`) | Muster für Antwort, Sperre je Konto und Quittung. |
| `reward_causes` und Nachbarn (`20261209115139`) | Belohnungs-Anlässe, angelegt, aber ganz gesperrt. Genutzt hat sie niemand. |

## 2. Regeln der PWA

| Regel | Stelle |
|---|---|
| Text: Groß/Klein, `.,;:!?` und Leerraum zählen nicht; Zahlwörter bis 20 und Ja/Nein gelten in beiden Sprachen | `ps:412-424` |
| Text: Lösung oder eine Alternative aus `accept` | `ps:430-433` |
| Auswahl: Text der Option gegen Text der Lösung | `ps:450-460` |
| Kompass: Richtung als Code, deutsche und englische Namen gleich | `ps:39-61`, `ps:535-553` |
| Zählen: Abweichung bis zur Toleranz gilt als richtig, ohne Angabe 1, eine angegebene 0 gilt | `ps:560-571` |
| Ein zweiter Versuch bei getippten Antworten, keiner bei Auswahl und Kompass | `ps:160-172` |
| Falsch: der Fakt wird trotzdem gesammelt | `ps:178-181` |
| Lohn: 50 Münzen bei richtig, 10 bei falsch, minus Hinweise | `ps:182-187`, `st:370-383` |
| Die Erklärung steht am Ende immer da, auch nach einer falschen Antwort | `ps:917-923` |

**Was bringt ein gelöstes Rätsel in der PWA? Nichts Eigenes.** Die 50 Münzen
sind der Sammellohn des Fakts. Den zahlt hier schon `collect_fact`. Einen Betrag
zusätzlich für das Rätsel nennt die PWA nicht. Janek hat am 16.12.2026 **10 Münzen,
keine XP, keine Punkte** entschieden (J24, P47).

## 3. Der Vertrag

```
public.submit_puzzle_answer(
  p_puzzle_version_id uuid, p_language text, p_answer text, p_operation uuid)
returns jsonb
```

`p_answer` ist bei Auswahl die `choice_id`, sonst der getippte Text. Die App
weiß nicht, ob ein Rätsel Text oder eine Zahl erwartet, und muss es auch nicht.
`p_operation` bleibt bei einer Wiederholung dieselbe, für einen neuen Versuch
ist sie neu. `authenticated` darf aufrufen, Gastkonten und `anon` nicht.

Antwort unter `data`:

| Feld | Bedeutung |
|---|---|
| `puzzle_id`, `puzzle_version_id`, `language` | was geprüft wurde |
| `correct` | richtig oder falsch |
| `already_solved` | vorher schon gelöst; zählt nicht und zahlt nicht |
| `attempts_left` | verbleibende Versuche nach einer falschen Antwort, sonst `null` |
| `locked_until` | Zeitpunkt, wenn keiner übrig ist, sonst `null` |
| `explanation` | nur nach einer richtigen Antwort, kann `null` sein |
| `rewarded`, `credited_coins`, `credited_xp`, `credited_score` | was dieser Aufruf gebucht hat |
| `coin_balance`, `xp`, `score` | Stand danach |

| Code | Wann | Kostet einen Versuch |
|---|---|---|
| `42501` | ohne Konto, Gastkonto | nein |
| `22023` `published puzzle required` | unbekannt, Entwurf, archiviert, Fakt oder Stadt nicht veröffentlicht; absichtlich nicht unterscheidbar | nein |
| `22023` `puzzle not available in this language` | keine Fassung in dieser Sprache | nein |
| `22023` `answer does not fit this puzzle` | keine Zahl, unbekannte Option, nur Satzzeichen | nein |
| `22023` sonst | fehlendes Argument, über 1000 Bytes, Operationskennung mit anderer Antwort | nein |
| `40001` | das Rätsel hat eine neue Fassung: neu laden | nein |
| `55000` | keine Versuche mehr, `detail` nennt das Ende in UTC | nein |
| `0A000` | Auswertungsart nicht freigegeben | nein |

**Versuche:** zwei bei getippten Antworten, einer bei Auswahl und Kompass,
gezählt je Konto und Rätsel über 24 Stunden, beide Sprachen zusammen. Die PWA
zählt je Jagd, das kennt der Server nicht (J25). Gespeichert wird in
`app.puzzle_attempts`, ohne den getippten Text.

**Sprache:** verglichen wird mit der Lösung der gefragten Sprache, ohne
Rückfall auf Deutsch (E-08). Tausenderzeichen folgen der Sprache: „1.200“ ist
auf Deutsch 1200, auf Englisch 1,2.

## 4. Die Belohnung

Ein eigener Anlass `puzzle_solved` neben `discover`, mit eigener Regel. Der
Aufrufer kann keinen Betrag nennen, und das Journal nimmt nur den der Regel.
Seit `20261216150000_puzzle_reward.sql` gilt 10/0/0, das ist `config_version` 2.
Ändern geht ohne neue Migration, nur als `postgres`:

```sql
select private.configure_puzzle_reward_rule(
  15, 0, 0,             -- Münzen, XP, Ranglistenpunkte
  2,                    -- zuletzt gültige config_version
  'Grund der Änderung', gen_random_uuid());
```

Dreimal 0 schaltet wieder aus. Seit P91 (J30) ist die Regel der Ausgangswert:
jeder aufgedeckte Hinweis zieht 3 Münzen ab, nie unter 1
(`20261222090000_puzzle_reward_hints.sql`, `docs/rebuild/p91-einspielbarer-stand.md`). Wer ein Rätsel löst, solange die Regel aus ist,
bekommt später nichts nachgezahlt.

**Höchstens einmal** sichern drei Dinge unabhängig voneinander: die Sperre je
Konto (dieselbe wie in `collect_fact`), der Index `puzzle_solved_once` und die
Eindeutigkeit von Anlass und Anspruch. Mit acht gleichzeitigen richtigen
Antworten gemessen: ein Anspruch, einmal gezahlt. Ohne die Sperre scheitern
die anderen sieben an der Tabelle, gezahlt wird auch dann nur einmal.

## 5. Abweichungen

| Was | Warum |
|---|---|
| Keine Erklärung nach einer falschen Antwort | Sie nennt meist die Lösung, und nach 24 Stunden darf man wieder raten. J25. |
| Nur Satzzeichen sind keine Antwort | In der PWA ist „?“ richtig, wenn die Lösung fehlt (E-102). |
| Auswahl vergleicht die Kennung statt des Textes | Sprachneutral, und der Server hat Kennungen. |
| Kein Trostpreis von 10 Münzen | Den zahlt die PWA statt des Sammellohns. Hier zahlt das Sammeln immer voll. J24. |
| Anders als `daily_submit` ein Textargument für alles | Siehe oben: die App kennt die Auswertungsart nicht. |
| Anlässe aus `20261209115139` für Rätsel geöffnet | Die Sperre verlangte eine geprüfte fachliche Regel, und die gibt es jetzt. Einreichungen bleiben gesperrt. D9. |

## 6. Für P21

- Nicht übersetzte Rätsel gar nicht erst anbieten: `get_fact_puzzles` liefert
  je Sprache nur, was es gibt.
- Gäste können nicht lösen. Was sie sehen, ist noch offen.
- Bei Netzfehler dieselbe Operationskennung wiederverwenden, sonst kostet die
  Wiederholung einen Versuch.
- Der Server prüft nicht, ob jemand vor Ort ist. Die PWA tut es auch nicht.

- **Seit P52** rechnet `private.puzzle_state` die Sperre, für `submit_puzzle_answer` und
  für `get_my_puzzle_progress()`. Wer die 24 Stunden ändert, ändert sie nur dort.

## 7. Offen

- D9 an Dairen. J24 und J25 sind entschieden und gebaut.
- E-101: in einem Teil der Fragetexte steht die Lösung.
- Die 35 Rätsel des Seeds gibt es nur auf Deutsch. Mindestens vier kann auch
  dort kaum jemand richtig beantworten, weil als Lösung eine Notiz hinterlegt
  ist: „Nein, dann Ja“, „1328, 14. Jahrhundert“, „etwa 30–40 Kassetten“,
  „offene Antwort (vor Ort zählen)“. Das ist E-79, kein Fehler der Auswertung.
