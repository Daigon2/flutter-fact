# P84 Melden und Blockieren

Stand 22.12.2026. Grundlage: Pflicht in beiden Stores (`docs/store/go-live.md`,
Apple-Richtlinie 1.2), Nutzungsbedingungen Abschnitte 4 und 9
(`docs/legal/nutzungsbedingungen.de.md`). Migration
`supabase/migrations/20261222120000_report_block.sql`, Test
`supabase/tests/database/99_melden_blockieren.test.sql` (82 Prüfungen).
Freigabe durch Dairen: D35. Wortlaut: J83. Funde: E-243 bis E-246.

Die PWA hat nichts davon (E-243). Verhalten, Gründe und Grenzen sind deshalb
hier festgelegt und nicht aus der Quelle übernommen.

## 1. Datenmodell

| Tabelle | Inhalt |
|---|---|
| `app.content_reports` | eine Meldung: wer, was (`fact` oder `player`), Grund, optionaler Satz bis 500 Zeichen, Zustand `open`, `resolved` oder `dismissed`, wer sie geschlossen hat und mit welcher Notiz |
| `app.user_blocks` | ein Block: wer, wen, Art (`player` oder `stories`), bei `stories` die Geschichte, an der er entstand |
| `private.username_blocked_terms` | verbotene Namensteile, `whole_word` für Teile, die in harmlosen Wörtern stecken (`sex` in `essex`) |

Alle drei mit RLS, ohne Rechte für `anon` und `authenticated`. Lesen und
Schreiben nur über Funktionen mit `security definer`, Besitzer `fact_runtime`,
wie bei Dairens übrigen Befehlen.

**Fremdschlüssel.** Auf `app.profiles` überall `on delete restrict`, weil
`60_konto_loeschen` (J67) das für jede Spalte verlangt, die auf ein Profil
zeigt. Der neue Löschweg (P79, D10) muss also Blocks in beide Richtungen und die
eigenen Meldungen entfernen, bevor er das Profil löscht. Auf `app.facts`
dagegen `on delete cascade`: die Teststadt (`supabase/teststadt/entfernen.sql`)
löscht ihre Fakten, und eine Meldung an einem Testfakt darf das nicht
aufhalten.

## 2. Befehle

| Befehl | Wer | Antwort |
|---|---|---|
| `report_content(p_target_type, p_target_id, p_reason, p_details, p_operation)` | Konto mit Profil | `data`: `report_id`, `status`, `duplicate` |
| `block_user(p_target_type, p_target_id, p_operation)` | Konto mit Profil | `data`: `block_id`, `scope` |
| `unblock_user(p_block_id, p_operation)` | Konto mit Profil, nur eigene Blocks | `data`: `block_id`, `removed` |
| `get_my_blocks()` | Konto mit Profil | Liste; Name nur bei `player`, bei `stories` Fakt und Titel |
| `list_open_reports(p_limit)` | `moderator`, `admin` | offene Meldungen ohne den, der gemeldet hat, mit Zahl der offenen Meldungen am selben Ziel |
| `resolve_report(p_report_id, p_status, p_note, p_operation)` | `moderator`, `admin` | schließt mit Notiz, Zeile in `private.audit_log` |

| Fall | Code |
|---|---|
| Gast, anonymes Konto | `42501` (kein Profil, worauf eine Zeile zeigen könnte) |
| Grund nicht in der Liste, Satz über 500 Zeichen, unbekanntes Ziel, eigenes Konto, redaktioneller Fakt beim Blockieren | `22023` |
| mehr als 10 neue Meldungen in 24 Stunden, mehr als 500 Blocks | `54000` |
| dieselbe Meldung noch einmal, solange die erste offen ist | kein Fehler, `duplicate: true` |
| Meldung schon geschlossen | `40001` |

Gründe: `offensive`, `sexual`, `violence`, `spam`, `personal_data`,
`impersonation`, `other`. Die App bietet bei Geschichten `personal_data` an und
bei Spielern `impersonation`, der Server nimmt beide an beiden Zielen an.

## 3. Was ein Block ausblendet

Zwei Arten, weil Geschichten ohne Namen erscheinen (Bedingungen 8.4, E-246):

- **`player`** (Spielerkarte): die Person fehlt für den, der blockiert, in
  `ranking_board`, `get_leaderboard` und `get_player_card`. Die Plätze der
  anderen bleiben die echten, es rückt niemand nach. Sonst stünde in zwei
  Listen eine andere Nummer am selben Namen.
- **`stories`** (Geschichte): `public.facts` lässt die Community-Geschichten der
  Person weg. Die Rangliste bleibt, wie sie ist.

Ein Block für beides würde verraten, wer eine Geschichte geschrieben hat: Block
an der Geschichte, Blick in die Rangliste, wer fehlt. Redaktionelle Fakten
haben niemanden zum Blockieren; die App zeigt dort nur „Geschichte melden“.

`public.facts` ist neu angelegt, der Text ist bis auf die eine Bedingung gleich
`20261216160000`. Die drei Ranglistenfunktionen sind ersetzt, Besitzer bleibt
`fact_public_reader`.

## 4. Namensfilter

`private.username_allowed(name)` macht den Namen klein, streicht Unterstriche
und ersetzt `0134578` durch `oieastb`, dann sucht es jeden Eintrag als Teil
oder, bei `whole_word`, als ganzes Wort zwischen Unterstrichen. Der Filter
greift an beiden Wegen: `guard_initial_username` (der Trigger hinter
`set_username` und hinter einem direkten Update) und `check_username` (die
Prüfung während des Tippens). Beide antworten `23514 username not allowed`.

Die App zeigt dann am Feld „Nicht erlaubt“ und sperrt das Absenden
(`UsernameStatus.notAllowed`). Kommt die Prüfung nicht durch und der Name
scheitert erst beim Setzen nach der Registrierung, ist das derselbe Weg wie
bei einem inzwischen vergebenen Namen: das Konto entsteht ohne Namen.

Die Liste ist vorläufig (61 Einträge) und lässt sich in der Tabelle ergänzen,
ohne Migration. Schon vergebene Namen prüft niemand nach.

## 5. App

- `lib/features/moderation/`: Domäne (`ModerationTarget`, `ReportReason`,
  `ModerationRepository`), Supabase-Adapter, Notifier, `ModerationActions`.
- `lib/app/moderation/moderation_composition.dart` setzt die Aktionen in die
  Akte (`FactPage.moderation`) und in die Spielerkarte
  (`LeaderboardSection.playerActions`), weil `facts` und `progression` nicht
  voneinander und nicht von `moderation` wissen dürfen.
- Melden öffnet ein Blatt mit Gründen und einem optionalen Satz; Blockieren
  fragt erst. Ohne Konto sagt die App das sofort, ohne Netz.
- Seit P97 stehen dieselben Knöpfe auch unter jeder Seite im Leser des
  Reisebuchs (`CollectionPage.moderation`, `readerStoryModerationActions`),
  mit derselben Regel wie in der Akte (E-259).
- Nach einem Block lädt die Karte neu und die Akte geht zurück, oder die
  Rangliste lädt neu und die Spielerkarte schließt sich. Im Leser fällt die
  Geschichte aus dem Reisebuch, und das Inhaltsverzeichnis steht wieder da.
- Eigene Geschichten erkennt die App nicht, weil `public.facts` kein
  `created_by` liefert; dort steht also auch „Verfasser blockieren“ (E-260).
- An der eigenen Zeile der Rangliste und an archivierten Fakten gibt es keine
  Aktionen.
- `PGRST202` (Funktion fehlt, solange die Migration nicht eingespielt ist)
  ergibt „noch nicht freigeschaltet“.
- Blocks hebt man seit P98 im Profil auf, unter „Rechtliches & Konto“ bei
  „Blockierte Personen“ (E-245, `p98-blocks-aufheben.md`).

## 6. Was Dairen prüft

Siehe D35 in `docs/rebuild/fragen.md` und Punkt 4 unter „Must before store
submission“ in `docs/handover/dairen-todo.md`.
