# P14 Konto löschen

> **Seit P91 (22.12.2026) nicht mehr gebaut.** Dairen hat diesen Weg für die
> Produktion abgelehnt (D10). Die Migration ist leer, `60_konto_loeschen` prüft,
> dass nichts davon übrig ist. Dieses Dokument bleibt als Vorarbeit für den
> neuen Weg (P79); siehe `docs/rebuild/p91-einspielbarer-stand.md`, Abschnitt 3.

Stand 16.12.2026. Pflicht für beide Stores. Verhaltensquelle ist die PWA.
Kürzel: `sp` = `screen-profil.jsx`, `app` = `app.jsx`.

Migration `supabase/migrations/20261216120000_delete_account.sql`, Tests
`supabase/tests/database/60_konto_loeschen.test.sql`. **Nur lokal ausgespielt.**
Die App-Seite liegt in `lib/app/account/`. Solange die Migration live fehlt,
meldet die App „Dein Konto besteht noch“.

## 1. Was schon da war

| Stück | Befund |
|---|---|
| PWA, Knopf unter „Rechtliches & Konto“ (`sp:2175`) und Dialog (`sp:2278-2303`) | Übernommen. |
| PWA, `sb.rpc('delete_my_account')` (`app:1311`) | Die Funktion gibt es in keinem Backend. Der Knopf endet immer in „Löschen hat nicht geklappt“ (E-103). |
| PWA, `privacy.html:132-134` | Verspricht: beim Löschen des Kontos gehen die personenbezogenen Daten, soweit keine gesetzliche Aufbewahrungspflicht entgegensteht. |
| Schema: alle 27 Verweise auf `app.profiles` mit `on delete restrict` | Keine Vorbereitung auf ein Löschen. Ein Versuch scheitert, statt still Reste zu lassen. Das bleibt so. |
| Schema: `private.append_only` und weitere Wächter auf 15 Tabellen | Verbieten Ändern und Löschen für jede Rolle. |
| `private.is_registered()` | Verlangt eine Profilzeile. Ein alter Token kann nach dem Löschen deshalb nichts mehr schreiben. |

**Braucht es eine Edge Function? Nein.** `auth.users` gehört
`supabase_auth_admin`, aber `postgres` darf dort löschen, und die
Supabase-Dokumentation zeigt genau diesen Weg. `postgres` kann das Recht nicht
weitergeben, deshalb gehört der kleine Teil für `auth` einer eigenen Funktion.
Fehlt das Recht auf dem echten Projekt, bricht die Migration beim Ausspielen ab.
Die Ausnahme sind Dateien: die löscht nur die Storage-API. Heute gibt es keine.

## 2. Was mit welcher Tabelle passiert

### Gelöscht

| Tabelle | Inhalt |
|---|---|
| `app.profiles` | Name, öffentliche Kennung, Sichtbarkeit. Die Spielerkarte ist damit weg. |
| `app.account_preferences` | Sprache, Heimatort. |
| `app.collected_facts`, `app.saved_facts` | Sammlung, Merkliste. |
| `app.wallet_balances`, `app.progress_totals` | Münzen, XP, Punkte. |
| `private.wallet_entries`, `private.progress_entries`, `private.reward_claims`, `private.reward_cause_claims`, `private.reward_sources` | Journale und Belohnungen des Kontos. Spielmünzen, kein Geld. |
| `app.puzzle_attempts`, `app.puzzle_hint_purchases` (seit P15), `app.daily_answers`, `app.daily_account_settings` | Antworten, aufgedeckte Hinweise, Zeitzone. |
| `app.user_cosmetic_items`, `app.user_equipment`, `app.player_customizations`, `app.user_medals`, `app.user_medal_showcase` | Ausrüstung, Medaillen. |
| `app.fact_submissions` des Kontos | Alle Zustände, auch freigegebene: der Text lebt im Fakt weiter. |
| `app.media_assets` ohne Verwendung | Hochgeladenes, das an keinem Fakt hängt. |
| `private.command_receipts` | Quittungen, enthalten Antworten im Klartext. |
| `private.audit_log`, eigene Handlungen als Nutzer | Einstellungen, Einreichen, Zurückziehen. |
| `private.user_roles` des Kontos | Nur entzogene Rollen, aktive sperren das Löschen. |
| `auth.users` und per Kaskade Identitäten, Sitzungen, MFA, Einmalcodes | E-Mail, Passwort-Hash, Metadaten. |
| `auth.refresh_tokens`, `auth.flow_state`, `auth.audit_log_entries` | Hängen an keinem Fremdschlüssel und würden sonst liegen bleiben. Das Protokoll enthält die E-Mail. |

### Bleibt, ohne Verweis auf die Person

| Tabelle | Geleert | Warum es bleibt |
|---|---|---|
| `app.facts` | `author_id` | Veröffentlichte Geschichten und Redaktionsentwürfe gehören zum Stadtinhalt. Andere haben sie gesammelt. |
| `private.fact_revisions` | `published_by`, `submission_id`, Verfasser im Abzug | Fassungen der Inhalte. |
| `app.fact_submissions` anderer | `reviewer_id` | Die Einreichung gehört der anderen Person. |
| `app.media_assets` an einem Fakt | `owner_id` | Teil des Fakts. |
| `app.daily_stories`, `app.daily_story_versions`, `app.daily_schedule` | `created_by`, `planned_by` | Redaktionsinhalt. |
| `private.user_roles` anderer | `granted_by` | Die Rolle gehört der anderen Person. |
| `private.audit_log`, Redaktionshandlungen | `actor_id` | Man sieht weiter, dass veröffentlicht oder abgelehnt wurde, nicht von wem. |

Vier Spalten waren Pflicht und dürfen jetzt leer sein: `published_by`,
`created_by` (zweimal), `planned_by`. Geprüfte Einreichungen dürfen ohne
`reviewer_id` stehen.

**Grenze:** Freitext wird nicht durchsucht. Schreibt jemand seinen Namen in eine
veröffentlichte Geschichte oder eine Redakteurin ihn in eine Begründung, bleibt
er stehen.

## 3. Der Vertrag

`public.delete_my_account()`, ohne Parameter, nur für `authenticated`.

Antwort: `{"api_version":1,"server_time":…,"data":{"deleted":true,"already_deleted":false}}`

| Code | Bedeutung |
|---|---|
| `42501` | Kein Konto im Token, oder ein Gast-Token. |
| `55000` | Das Konto hat noch eine aktive Rolle. Sonst verschwände ein Admin unbemerkt. |
| `0A000` | Dem Konto gehören Dateien im Storage. |

- **Wessen Konto** sagt allein der Token.
- **Alles oder nichts:** eine Transaktion.
- **Wiederholen** ist harmlos: ist das Konto weg, kommt `already_deleted: true`.
  Es gibt keine Operationskennung, denn die Quittung wäre selbst ein Rest.
- **Gleichzeitige Aufrufe:** die Profilzeile wird zuerst gesperrt. Ein Schreiben,
  das schon läuft, wird abgewartet und mit gelöscht. Eines, das später kommt,
  scheitert mit `42501` oder am Fremdschlüssel (`23503`).
- **Der Name** ist sofort wieder frei, die öffentliche Kennung kommt nie wieder.
- **Alter Token:** gilt bis zu seinem Ablauf, findet aber kein Profil. Lesen
  liefert nichts Eigenes, Schreiben endet in `42501`.

## 4. Wie die Ausnahme von „nur anhängen“ begrenzt ist

Die neue Rolle `fact_eraser` kann sich nicht anmelden, umgeht keine Zeilenregeln
und besitzt genau eine Funktion. Die Wächter sind wortgleich, bekamen aber die
Bedingung `when (current_user <> 'fact_eraser')`.

Für diese Rolle gibt es eigene Zeilenregeln: löschen nur, was dem Konto aus dem
Token gehört, Verweise nur leeren, nie umschreiben. Selbst ein Löschen ohne jede
Bedingung träfe kein fremdes Konto. Die Tests prüfen das, und auch, dass niemand
eine zweite Funktion unter die Rolle legt.

**Neue Tabellen:** Wer eine Tabelle mit Verweis auf ein Konto anlegt, bekommt
einen roten Test, bis sie in Testdaten und Migration steht. Dasselbe gilt für
eine Spalte wie `last_editor_user_id` ohne Fremdschlüssel und für den ersten
Storage-Bucket.

## 5. Ablauf in der App

Profil, „Rechtliches & Konto“, „Konto löschen“, nur angemeldet. Der Dialog nennt,
was verloren geht und was bleibt. „Endgültig löschen“ ist gesperrt, bis das
Kästchen gesetzt ist.

1. **Vorher fragen**, ob es das Konto gibt. Kein Netz: Meldung, es ging nichts
   hinaus. Fehlt das Profil schon, geht der Auftrag trotzdem hinaus: ob auch der
   Login weg ist, bestätigt nur der Server, und Wiederholen ist harmlos.
   War ein früherer Versuch noch offen, heißt eine fehlende Antwort hier
   „Noch nicht sicher“ und nicht „besteht noch“.
2. **Merken** am Gerät (`fact_account_deletion_pending`), dann der Auftrag. Die
   App ist so lange gesperrt.
3. Aktive Rolle: Merkung weg, eigene Meldung.
4. **Jede andere Absage und jede fehlende Antwort:** noch einmal fragen. Da:
   „besteht noch“. Weg: weiter mit 5, sofern das Profil in Schritt 1
   noch da war. Sonst und ohne Auskunft: „Noch nicht sicher“, die Merkung
   bleibt, am Gerät wird nichts gelöscht.
5. **Abmelden, dann alles vom Konto löschen**, auch unbestätigte Funde. Die
   Bestätigung steht über dem Startbildschirm.

Eine Merkung wird beim Start geprüft und jedes Mal, wenn die App nach vorn kommt.
Ist das Konto dann nicht mehr angemeldet, räumt die App auf, ohne zu fragen.

Gast-Sammlung, Sprache, Schriftgröße und Tutorial bleiben. Das Passwort fragen
wir nicht noch einmal ab (J28).

**Bekannte Grenze:** Meldet sich jemand nach „Noch nicht sicher“ selbst ab, sind
unbestätigte Funde weg, auch wenn das Konto doch noch besteht.

## 6. Abweichungen von der PWA

| PWA | Hier | Grund |
|---|---|---|
| Nennt Konto, Username und Rang | Dazu Sammlung, Münzen, Medaillen, Geschichten | E-104 |
| Ein Tipp löscht | Erst das Kästchen, dann der Knopf | Nicht umkehrbar |
| Jeder Fehler heißt „hat nicht geklappt“ | Nachfragen, sonst „Noch nicht sicher“ | Eine verlorene Antwort ist kein Fehlschlag |

## 7. Stores und Recht

Am 16.12.2026 auf den offiziellen Seiten gelesen.

- **Apple** (Offering account deletion in your app): Löschen in der App, leicht zu
  finden, ohne Umweg über den Support. Sagen, was bleibt. Apple nennt auch
  Inhalte, die mit anderen geteilt sind, siehe J27. Mit „Sign in with Apple“ käme
  das Widerrufen des Apple-Tokens dazu.
- **Google Play** (Hilfe, Antwort 13327111): **zusätzlich eine Webadresse**, über
  die man ohne App löschen lassen kann, und Angaben im Formular zur
  Datensicherheit. Offen als P14b.

**Von jemandem mit Rechtskenntnis zu prüfen, hier nicht entschieden:**
Aufbewahrungspflichten (heute gibt es keine Zahlungen), ob anonyme
veröffentlichte Geschichten nach Art. 17 DSGVO bleiben dürfen, wie lange Backups
und Server-Protokolle leben und ob die Datenschutzerklärung das nennen muss.

## 8. Gemessen, nicht nur gelesen

- 0,5 Sekunden für ein Konto mit 3000 Quittungen und 2000 Belohnungen, neben 199
  ebenso großen. Drei neue Indizes tragen das.
- Drei Wettläufe mit zwei echten Verbindungen: Schreiben vor Löschen, Schreiben
  während des Löschens, zwei Löschungen zugleich. Nie blieb eine Zeile zurück.

**Nicht geprüft:** die echte Anmeldung (GoTrue) und PostgREST gegen ein
gelöschtes Konto, weil lokal nur die Datenbank läuft, und das echte Projekt.
