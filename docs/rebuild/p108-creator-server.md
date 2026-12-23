# P108 Serverteil des neuen Creators

Stand 22.12.2026. Grundlage: Janeks Entscheidungen zum Creator vom 22.12.2026
(Nummern 3, 5, 6, 11, 12), dazu E-260 und D27. Noch nicht eingespielt.

| Datei | Inhalt |
|---|---|
| `20261222180000_creator_stories.sql` | eigene Geschichten, Ergänzen bei der Freigabe, Name, Überarbeiten, Liste der eigenen Einreichungen |
| `20261222190000_story_reward.sql` | die 50 Münzen, einzeln prüfbar und weglassbar |

Wer die zweite Datei weglässt, lässt auch `99_creator_lohn.test.sql` weg.

## 1. Vertrag für die App

### Neue Spalten in `public.facts` und `get_my_archived_facts()`

| Spalte | Typ | Bedeutung |
|---|---|---|
| `is_mine` | boolean | `true`, wenn die Geschichte vom angemeldeten Konto stammt. Für Gäste immer `false`, nie leer. |
| `author_name` | text oder `null` | heutiger Benutzername, wenn die Person zugestimmt hat |

`is_mine` hängt am Konto. Beim An- und Abmelden muss die App die Fakten neu laden,
und in einen gemeinsamen Speicher gehört die Spalte nicht.

### Neue Felder in der Nutzlast von `save_submission`

Die Funktion und ihre Parameter bleiben. Beide Felder sind freiwillig.

| Feld | Wert | Fehler |
|---|---|---|
| `show_author_name` | `true` oder `false`. Fehlt es, heißt das nein. | `22023`, wenn es kein Boolean ist |
| `revises_submission_id` | Kennung der eigenen abgelehnten Einreichung | `22023` keine Kennung, `42501` fremd oder unbekannt, `40001` nicht abgelehnt |

`city_id`, `category_id` und `sources` dürfen fehlen oder leer sein.
`transition_submission` mit `submit` prüft die beiden neuen Felder noch einmal.

### Neue und geänderte Funktionen

Bei allen gilt `42501` für Gäste. Schreibende Funktionen antworten in der gewohnten
Hülle (`api_version`, `operation_id`, `server_time`, `entity_version`, `data`).

| Aufruf | Antwort | Fehler |
|---|---|---|
| `get_story_terms()` | `{"author_name": true, "approval_coins": 50}` | |
| `set_story_author_name(p_fact_id bigint, p_visible boolean, p_operation uuid)` | `data`: `fact_id`, `show_author_name`, `author_name`; `entity_version` ist `null` | `42501` fremde oder unbekannte Geschichte, `22023` Angabe fehlt oder `operation_id` mit anderem Inhalt |
| `get_my_submission(p_id uuid)` | wie bisher, dazu `fact_id` (`null` bis zur Freigabe) und `show_author_name` (nach der Freigabe die heutige Wahl) | wie bisher |
| `list_my_submissions(p_before_created_at, p_before_id, p_limit)` | wie bisher, dazu fünf Felder je Eintrag, siehe unten | wie bisher |

### Eigene Geschichten in Prüfung auf der Karte

`list_my_submissions` liefert weiter nur eigene Einreichungen, 1 bis 50 je Seite, mit
demselben Zeiger. Die sieben alten Felder sind unverändert. Neu sind:

| Feld | Typ | Inhalt |
|---|---|---|
| `title` | text oder `null` | erster nicht leerer Titel im Entwurf, ohne Leerzeichen am Rand |
| `category_id` | text oder `null` | Kategorie, wenn sie die Form einer Kennung hat |
| `latitude`, `longitude` | Zahl oder `null` | Ort, wenn es eine Zahl im gültigen Bereich ist |
| `review_note` | text oder `null` | Grund, nur bei `state` `rejected` |

- Die Felder sind immer da. Ein kaputter Entwurf ergibt `null` und lässt die Liste
  nicht scheitern. `latitude` und `longitude` können einzeln `null` sein; einen Ballon
  gibt es nur mit beiden.
- Der Titel kommt in der Sprache, die in `texts` zuerst steht. Die App stellt deshalb
  die Sprache der Person an die erste Stelle.
- `category_id` ist nicht gegen die Tabelle geprüft. Eine unbekannte behandelt die App
  wie keine.
- Titel und Ort kommen aus der Einreichung. Nach der Freigabe gilt die Zeile in
  `public.facts`, und dort kann der Wortlaut korrigiert sein. Ballons für Einreichungen
  also nur bei `state` `submitted`.

### Überarbeiten nach einer Ablehnung

Eine abgelehnte Einreichung ist abgeschlossen. `save_submission` antwortet darauf mit
`40001`. Die kleinste Lösung ist eine neue Einreichung mit Verweis auf die alte:

1. `get_my_submission(alte Kennung)` liefert `draft_payload` und `review_note`.
2. Den Text im Creator öffnen und ändern lassen.
3. `save_submission` mit `p_id` `null`, `p_expected_version` 0 und
   `revises_submission_id` in der Nutzlast.
4. `transition_submission` mit `submit`.

Seit P110 gibt es je zurückgegebene Geschichte nur eine neue Fassung, siehe
`p110-eigene-einreichungen.md`.

Die alte bleibt mit Grund und Text lesbar. Der Server zählt nicht mit, wie oft jemand
überarbeitet. Eine Rückfrage der Redaktion ist eine Ablehnung mit Grund.

### Was die App über die Münzen sagen darf

`approval_coins` ist der Betrag für eine Geschichte, die **jemand anderes** freigibt. Wer
die eigene freigibt, bekommt nichts, und `get_story_terms` sagt das nicht dazu. Einem
Konto mit der Rolle `editor` oder `admin` darf die App deshalb nichts versprechen. Heute
liest die App keine Rollen. Solange das so ist, muss der Satz für alle stimmen, zum
Beispiel: „50 Münzen, wenn jemand aus der Redaktion deine Geschichte freigibt. Für
selbst freigegebene gibt es keine.“ Den endgültigen Wortlaut legt Janek fest. Nach der
Freigabe zeigt die App den neuen Kontostand und bucht nichts selbst dazu.

### Solange die Migration nicht eingespielt ist

- `get_story_terms` fehlt, PostgREST antwortet dann mit `PGRST202`. Die App zeigt in dem
  Fall weder den Namensschalter noch einen Betrag und schickt `show_author_name` nicht mit.
- Den Betrag immer aus `approval_coins` nehmen, nie fest in die App schreiben. Bei 0
  nichts versprechen.
- Fehlt `is_mine` in einer Zeile, gilt `false`. Nicht danach filtern und die Spalte
  nicht einzeln anfordern, sonst lehnt der alte Server die Abfrage ab.
- Fehlen Ort und Titel in der Liste, zeigt die App keine blassen Ballons, statt je
  Geschichte einzeln nachzufragen.
- `revises_submission_id` darf die App schon mitschicken. Der alte Server speichert es
  ungeprüft; freigeben kann solch eine Einreichung erst der neue.
- Für die heutige App kommen nur Spalten und Felder dazu.

## 2. Freigabe mit Ergänzungen

```
approve_new_fact_submission(p_id uuid, p_expected_version bigint,
  p_quality_score smallint, p_translations jsonb, p_corrections jsonb,
  p_reason text, p_operation uuid)
```

`p_corrections` ist ein Objekt. Jedes Feld ist freiwillig, andere gibt es nicht:

| Feld | Wirkung |
|---|---|
| `city_id`, `category_id` | gelten statt der Angabe in der Einreichung |
| `sources` | ersetzt die ganze Liste, 1 bis 50 Einträge in der bisherigen Form |
| `texts` | Liste aus `language_code` und den geänderten Feldern, nur Sprachen, in denen die Person geschrieben hat |

- Fehlt danach noch Stadt, Kategorie oder Quelle, kommt `22023 invalid typed submission
  fields`, und `detail` nennt sie: `missing: category_id,sources`.
- Es gelten dieselben Prüfungen wie für die Nutzlast. Unbekannte Stadt oder Kategorie:
  `23503`, wie bisher. Ein leerer Titel oder Text: `23514`.
- Ein Textfeld hat höchstens 16384 Bytes, `p_corrections` höchstens 65536.
- Mit einer anderen Stadt fällt eine mitgeschickte `zone_id` weg.
- Koordinaten und Namensschalter kann die Redaktion nicht ändern.

`draft_payload` bleibt unverändert. `private.audit_log.changes.corrections` nennt Stadt
und Kategorie vorher und nachher, die Zahl der Quellen und je Sprache die geänderten
Felder. Der neue Wortlaut steht in `private.fact_revisions`, weil ein Protokolleintrag
höchstens 16 KB fasst.

Die beiden älteren Formen (ohne `p_corrections`, ohne `p_translations`) gelten weiter.

## 3. Name an der Geschichte

Der „Anzeigename“ ist `app.profiles.username`. Einen anderen gibt es nicht. Die
Zustimmung ist eine Zeile in der neuen Tabelle `private.story_author_credits`, denn
`guard_fact` friert einen veröffentlichten Fakt ein. Der Name wird nirgends kopiert.

`author_name` ist `null`, wenn

- die Person nicht zugestimmt oder die Zustimmung zurückgenommen hat,
- sie keinen Benutzernamen hat oder der Name inzwischen auf der Verbotsliste steht,
- der Leser sie als Spielerin blockiert hat (die Geschichte bleibt dann sichtbar),
- der Fakt keine Verfasserin mehr hat oder das Profil keinen Namen mehr.

Der letzte Punkt gilt für den künftigen Löschweg (P79). Er muss dafür nichts Neues tun,
solange er `author_id` leert oder den Namen entfernt. Ein weiches Löschen, das nur
`auth.users.deleted_at` setzt, reicht nicht: das sieht diese Abfrage nicht.

Solange eine Geschichte in Prüfung ist, lässt sich die Wahl nicht ändern, außer durch
Zurückziehen. Nach der Freigabe geht es mit `set_story_author_name`.

`show_in_rankings` wirkt hier nicht. Wer sich aus der Rangliste nimmt und beim
Einreichen trotzdem den Namen einschaltet, hat das eigens gewählt.

## 4. 50 Münzen

Der vorhandene Weg reicht: Anlass `story_approved`, Regel in `reward_cause_versions`,
Quelle mit Quittung, Anspruch, Buchung. Ausgelöst wird die Zahlung von der Quittung der
Freigabe, in derselben Transaktion. Scheitert sie, scheitert die Freigabe. Keine XP und
keine Punkte. Ohne Verfasserin wird freigegeben und nichts gezahlt.

Entschieden am 22.12.2026: Die eigene Geschichte darf man freigeben, sie zahlt aber
nichts. Es entstehen weder Quelle noch Anspruch noch Buchung. `pay_story_reward` hört
vorher auf, und `validate_reward_source` lehnt so eine Quelle mit `23514` ab, falls ein
anderer Weg sie schreiben will. Ohne Quelle gibt es keinen Anspruch und ohne Anspruch
keine Buchung.

Ändern oder abschalten geht ohne Migration, nur als `postgres`:
`private.configure_story_reward_rule(p_coins, p_expected_version, p_reason, p_operation)`.

**Was Dairen ansehen sollte:** Bisher buchte ein Konto nur für sich selbst. Hier gibt
die Redaktion frei, und das Geld geht an jemand anderen. Vier neue Zeilenregeln für
`fact_runtime` öffnen das für Personen, deren Geschichte das Konto freigegeben hat.
Keine API-Rolle bekommt etwas dazu.

PR 97 ersetzt `guard_cause_journal`. Damit sich beide nicht überschreiben, bleibt diese
Funktion hier unberührt. Der Trigger am Münzjournal bekommt eine Bedingung, und
Geschichten prüft `guard_story_journal`.

## 5. Offene Entscheidungen

1. **Block an einer Geschichte mit Namen.** Er blendet alle Geschichten der Person aus,
   auch die ohne Namen. Wer vorher und nachher vergleicht, kann eine namenlose zuordnen.
   Empfehlung: so lassen und am Schalter sagen.
2. **Rechtstext.** `docs/legal/nutzungsbedingungen.de.md` 8.4 sagt, dass Geschichten ohne
   Benutzernamen veröffentlicht werden. Das stimmt nicht mehr, sobald der Schalter in
   der App ist.

## 6. Zurücknehmen

Die Münzen schaltet `configure_story_reward_rule(0, …)` ab, ohne etwas zu löschen.
Gebuchte Münzen bleiben, das Journal ist unveränderlich. Die erste Migration nimmt nur
eine neue Migration zurück, die die alten Rümpfe aus `20261222120000`, `20261222170000`
und `20261212084716` wieder anlegt. Vorher muss die App ohne `is_mine` auskommen.

## 7. Gemessen

Lokal, Supabase-CLI 2.116.0, nur der Datenbank-Container:

| Prüfung | Ergebnis |
|---|---|
| Neue Tests gegen den alten Stand | rot: beide neuen Dateien brachen ab, `00_katalog` 1 Fehler. Die Erweiterung der Liste ebenso, 8 Fehler. |
| `db reset` von null | Exit 0 |
| `db lint --level warning` | Exit 0. Zu `set_story_author_name`, `require_submission_options` und `get_my_submission` steht dort `permission denied for function request_actor`, wie bei vielen älteren Funktionen auch. |
| `test db` | Exit 0, 29 Dateien, 1222 Tests, davon 214 neu (161 und 53) |
| `ziel_test.sh`, `pruefen.sh` | Exit 0, 23 von 23 und 61 von 61 |
| 33 Mutationen | im ersten Lauf überlebte eine (redaktionelle Fakten als eigene). Test verschärft, danach alle rot. |
| Vergleich aller Funktionen, Besitzer und Rechte vorher und nachher | nur die gewollten Unterschiede |
| Mit PR 97 (Commit `c1f9357`) in einer Kopie | `db reset` Exit 0, 1225 Tests grün, gemessen vor der Regel zur eigenen Geschichte |
| Dieselbe Kopie ohne die Münz-Migration | `db reset` Exit 0, 1184 Tests grün |

Kosten der neuen Spalten, gut 2000 Geschichten auf einmal gelesen: ohne sie 69 ms, mit
`is_mine` 74 ms, mit `author_name` 1021 ms. Der Name kostet also rund eine halbe
Millisekunde je Geschichte, die einen zeigt. Ohne Zustimmung sind es unter 0,01 ms.
Einzeln gemessen brauchen Verbotsliste (0,04 ms) und Block-Prüfung (0,03 ms) nur einen
kleinen Teil davon. Vermutlich plant Postgres die verschachtelten Funktionen bei jedem
Aufruf neu, nachgewiesen ist das nicht. Für den Start reicht es. Bei einigen hundert
sichtbaren Namen sollte man es noch einmal ansehen.

`00_katalog` und `30_hook` nennen die Spalten von `public.facts` und sind um die zwei
neuen ergänzt.

## 8. Nicht geprüft

- Kein Lauf gegen die Produktion und keiner in der CI.
- Die App lief nicht gegen diesen Stand, auch nicht über PostgREST. `PGRST202` und die
  Auswahl der richtigen Form von `approve_new_fact_submission` sind nicht gemessen.
- Zwei gleichzeitige Freigaben derselben Geschichte. Die Zeilensperre ist die alte.
- Der Löschweg ist nachgestellt, weil es ihn noch nicht gibt.
