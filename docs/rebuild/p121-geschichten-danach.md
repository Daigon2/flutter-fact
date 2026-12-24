# P121: Was nach dem Abschicken einer Geschichte geschieht

Stand 24.12.2026. Teil 1 ist gebaut (`supabase/migrations/20261223115000_story_followup.sql`), Teil 2
ist ein **Vorschlag für Dairen**, davon steht nichts im Schema.

Die Datenbank muss vor der App ausgerollt werden. Umgekehrt lehnt der alte Server nur den neuen
Meldegrund ab, alles andere erkennt die App selbst.

## Teil 1: Der Vertrag

### Offene Geschichten für die Redaktion

`public.list_open_submissions(p_after_submitted_at timestamptz, p_after_id uuid, p_limit integer)`

- Nur `editor` und `admin`. Alle anderen bekommen `42501`, auch Moderation und Gäste.
- Die älteste zuerst, 20 je Seite, höchstens 50. `next_cursor` gibt die beiden Werte für die nächste
  Seite, `waiting` zählt alle offenen.
- Zum Entscheiden: `transition_submission` (zurückgeben) und `approve_new_fact_submission`
  (freigeben), beide mit der `version` aus der Liste. Hat jemand schneller entschieden, kommt `40001`.

| Feld | Bedeutung |
|---|---|
| `id`, `version`, `submitted_at` | Kennung, Stand, seit wann sie wartet |
| `target_fact_id` | gesetzt, wenn sie einen erschienenen Fakt betrifft. Freigeben geht dafür noch nicht (`0A000`). |
| `is_mine` | die eigene Geschichte der Person, die gerade prüft |
| `texts`, `sources`, `category_id` | wie eingereicht |
| `latitude`, `longitude`, `place_name` | die Stelle und ihr Name aus der App. Der Name wird nicht von selbst veröffentlicht. |
| `show_author_name`, `author_name` | der Benutzername steht nur da, wenn er auch an der Geschichte stehen soll |
| `city` | gewählte Stadt mit `name`, `distance_m` und `within_reach` |
| `nearest_city` | die nächste Stadt, falls die gewählte nicht passt |
| `nearest_stories` | bis zu drei Geschichten in der Nähe, gegen Doppelte |
| `revises` | die zurückgegebene Fassung davor mit dem Grund |

E-Mail und Kontokennung stehen nirgends.

### Freigeben

- Die Quelle der Person steht danach an der Geschichte (`source_display`, in jeder Sprache). Ändern:
  `source_display` in `p_corrections.texts`. Weglassen: dort `null`.
- Liegt die Mitte der gewählten Stadt weiter als 30 km weg, kommt `22023` „story is too far away from
  the city“. Eine Stadt ohne Mittelpunkt wird nicht geprüft. Wohin Orte ohne Stadt gehören, regelt
  weiter P106.

### Was die Person erfährt

- `list_my_submissions` und `get_my_submission` nennen `taken_down` mit `at` und `reason`, sobald eine
  erschienene Geschichte archiviert ist. `state` bleibt `approved`, damit eine alte App weiter
  funktioniert. **Der Grund aus `archive_fact` ist damit für die Person lesbar.**
- `get_my_submission` nennt `published`: Kategorie und Texte, wie sie heute auf der Karte stehen.
- `get_story_terms` nennt `place_name: true`. Erst dann schickt die App den Namen der Stelle mit.

### Regeln beim Einreichen

Sie stehen versioniert in `private.submission_rules`, geändert wird mit
`private.configure_submission_rules` (nur `postgres`).

| Regel | Wert | Absage |
|---|---|---|
| Geschichten in 24 Stunden je Konto | 10 | `54000` |
| Text mindestens | 80 Zeichen | `23514` |
| Text höchstens | 10000 Zeichen | `22023` |
| Titel | 1 bis 120 Zeichen | `23514`, `22023` |

Entwürfe bleiben frei. Eine zurückgezogene Geschichte zählt mit, sonst ließe sich das Limit umgehen.

### Melden

Neuer Grund `incorrect` („Das stimmt nicht“), nur für Geschichten.

## Teil 2: Vorschlag, nicht gebaut

### Eine Entscheidung zurücknehmen

Heute ist jede Entscheidung endgültig: Eine versehentlich zurückgegebene Geschichte muss die Person
selbst noch einmal schicken, eine heruntergenommene bleibt unten.

- **Zurückgegeben:** `reopen_submission(p_id, p_expected_version, p_reason, p_operation)` setzt
  `rejected` wieder auf `submitted`. Nur solange es keine neuere Fassung gibt, sonst lägen zwei
  Fassungen offen.
- **Heruntergenommen:** `restore_fact(p_id, p_expected_version, p_reason, p_operation)` setzt
  `archived` wieder auf `published`. Funde und Lesezeichen sind noch da. Die Freigabe-Münzen gibt es
  kein zweites Mal, sie hängen an der Einreichung.
- **Versehentlich freigegeben:** dafür reicht Herunternehmen.

Beides braucht `editor`, einen Grund und einen Eintrag im Protokoll. Die zehn Sekunden „Rückgängig“
aus J216 gehen ohne Server: Die Seite schickt die Entscheidung erst nach Ablauf ab.

### Eine erschienene Geschichte ändern (D39)

Das geht heute gar nicht: Ein Fakt bekommt beim Veröffentlichen die Fassung 1, danach lässt er sich
nur herunternehmen. Der Vorschlag aus D39 (P122) gilt auch hier, in zwei Schritten.

- **Schritt 1:** `correct_published_fact(p_id, p_expected_version, p_texts, p_reason, p_operation)`
  für `editor`. Ändert Titel, Text und Quelle je Sprache, legt in `private.fact_revisions` die
  nächste Fassung an und zählt `published_revision` hoch. Kategorie und Stelle bleiben, weil Rätsel
  und Funde daran hängen. `published` in `get_my_submission` zeigt die neue Fassung von selbst.
- **Schritt 2:** Die Person schlägt eine Änderung vor. Der Platz dafür ist da
  (`fact_submissions.target_fact_id`), es fehlt das Übernehmen bei der Freigabe. Bis dahin bleibt die
  alte Fassung auf der Karte.

Schritt 1 genügt zum Start. Ohne ihn führt die Meldung „Das stimmt nicht“ nur zum Herunternehmen.

### Redaktion und Moderation

Meldungen liest heute `moderator`, herunternehmen darf nur `editor`. Wer eine falsche Geschichte
gemeldet bekommt, kann also nicht handeln.

- **Empfehlung:** `moderator` darf `archive_fact` für Geschichten von Nutzern, nicht für die
  redaktionellen Fakten. `editor` darf Meldungen über Geschichten lesen, nicht die über Personen.
- Solange dieselben zwei Leute beides machen, reicht es, ihnen beide Rollen zu geben.

### Ein endgültiges Nein (J217)

Ein Feld `is_final` an der Einreichung, gesetzt beim Zurückgeben. `canRevise` in der App und die
Prüfung in `require_submission_options` fragen es ab. Die Person liest den Grund wie bisher, nur ohne
„Überarbeiten“.
