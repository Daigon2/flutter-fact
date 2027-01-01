# Offene Fragen

Jede Frage trägt ihren Zusammenhang selbst, damit sie ohne Repo beantwortbar
ist (auch per Codex). Beantwortete Fragen wandern mit Antwort und Datum nach
unten in „Beantwortet".

## An Dairen

### D2 Deployt die GitHub-Integration `main` automatisch?
**Beantwortet (22.12.2026, Dairen und Janek im Gespräch):** Automatisch von `main`,
solange keine echten Inhalte in der Datenbank stehen, danach vorsichtiger und mit
Prüfung. Die wartenden Migrationen sind freigegeben. Den Schalter „Deploy to
production“ legt Dairen um, nach PR #97.

**Lage:** Im Supabase-Dashboard ist ein Projekt mit `Daigon2/flutter-fact`
verbunden. Ab jetzt kommen Datenbankänderungen als Migration per PR nach
`main` (Janek merged).
**Frage:** Welches Projekt ist verbunden (Ref), und ist „Deploy to
production" an? Wenn ja, landet jede gemergte Migration sofort live, und wir
behandeln Datenbank-PRs entsprechend vorsichtig.
**Gemessen am 16.12.2026 vormittags (nur gelesen):** `20261216090000_fact_text_hook`
liegt seit der Nacht auf `main`, steht live aber nicht in der Liste der
Migrationen. Der Merge hat sie also nicht ausgespielt. Ob die Integration aus
ist, an einem anderen Projekt hängt oder gescheitert ist, sieht man nur im
Dashboard.
**Damit offen:** Wer spielt die wartenden Migrationen live ein, und auf welchem
Weg? Stand 16.12.2026 abends sind es acht: `20261216090000_fact_text_hook`,
`20261216100000_public_cities`, `20261216110000_puzzle_answers` (vorher D9),
`20261216120000_delete_account` (vorher D10), `20261216130000_puzzle_hints`,
`20261216140000_base_languages` (vorher D11), `20261216150000_puzzle_reward`
(10 Münzen je gelöstem Rätsel, J24) und `20261216160000_read_access` (P52: gelöste
Rätsel, Sprachen, Themennamen, erster Weg-Hinweis; siehe D14, D16, D17). Ohne sie läuft die App, zeigt aber
keine Hooks, statt der Stadt „Unterwegs“, und „Konto löschen“ meldet, dass das
Konto noch besteht.

### D3 Wie kommen die Anreißer (Hooks) in die Datenbank?

Stand 16.12.2026, P28. Die Migration `20261216090000_fact_text_hook.sql`
legt `app.fact_texts.hook` an (leer erlaubt, sonst 1 bis 60 Zeichen) und
zeigt die Spalte in `public.facts`. Drei Dinge brauchen dich:

1. **Es gibt keinen Schreibweg von der Faktenpipeline in dein Schema.**
   `save_editor_fact_draft` und `approve_new_fact_submission` führen eine
   Positivliste der Felder und lehnen `hook` ab. Über welchen Weg soll die
   Pipeline Fakten samt Hook einspielen?
2. `validate_fact` vergleicht jede freigegebene Übersetzung mit dem
   deutschen Text. Hat der deutsche Text einen Hook, muss ihn auch jede
   freigegebene Übersetzung haben, sonst wird nicht veröffentlicht. So
   gewollt?
3. `public.get_fact_text` liefert den Hook nicht. Die App ruft die
   Funktion nicht auf; soll sie ihn trotzdem liefern?

**Empfehlung:** 1 klärt sich mit dem Import-Weg der Pipeline (eigene RPC
mit Dienstrolle); 2 so lassen, das ist dieselbe Regel wie für jedes Feld;
3 ergänzen, sobald jemand die Funktion braucht.

**Gebaut (P93, 22.12.2026), nach Dairens Antwort ohne Dienstrolle:**
`save_editor_fact_draft` nimmt `hook` je Sprache an. Vertrag und offene
Festlegungen: `docs/rebuild/p93-redaktionsvertraege.md`, D33.

### D4 Wie kommt das Bild einer Geschichte in `public.facts`?
**Lage:** Seit P38 zeigt die Akte oben das Bild der Geschichte, mit Lade-
und Fehlerzustand. Die App liest dafür `hint_media` (Adresse, Vorschau,
Bildunterschrift, Quelle, Urheber) aus `public.facts`. Diese Spalte gibt es
in deinem Schema nicht; Bilder liegen in `app.fact_media` (Rolle `hero`)
und `app.media_assets`, mit Speicherpfad statt Adresse. Heute erscheint
deshalb nie ein Bild (Befund E-87).
**Frage:** Soll `public.facts` das Bild mitliefern, und wie wird aus
`storage_bucket` und `storage_path` eine Adresse (öffentlicher Bucket oder
signierte Adresse)?
**Empfehlung:** eine Spalte `hint_media` als `jsonb` in `public.facts`, aus
dem ersten `hero`-Medium im Zustand `ready`, mit `url`, `thumb_url`,
`caption`, `source_url`, `attribution`, `license`, `year`. Bilder in einem
öffentlichen Bucket, weil sie ohnehin jeder sieht; dann bleibt die View
ohne Funktion für signierte Adressen. Die Migration schreibe ich, wenn du
zustimmst.

### D5 Link aus der Passwort-Mail zurück in die App
**Lage:** Seit P40 gibt es den Bildschirm „Neues Passwort“ und die Reaktion
auf `PASSWORD_RECOVERY`. Es fehlt der Weg dorthin: die App hat weder auf
Android noch auf iOS ein Link-Schema, und kein Aufruf übergibt eine
Rücksprungadresse. Deshalb zeigt die Anmeldung auch noch kein „Vergessen?“,
die Mail führte sonst ins Leere.
**Frage:** Ist das Schema `de.factapp.fact` in Ordnung, und trägst du
`de.factapp.fact://passwort-neu` im Supabase-Projekt unter Authentication,
URL Configuration, Redirect URLs ein?
**Empfehlung:** ja, eigenes Schema zuerst. Es braucht keine Domain und keine
Prüfdatei auf einem Server; richtige Web-Links (App Links, Universal Links)
kommen mit dem Teilen von Fakten. In der App sind es dann: ein
`intent-filter` mit `VIEW`, `DEFAULT`, `BROWSABLE` und dem Schema in
`AndroidManifest.xml`, `CFBundleURLTypes` in `Info.plist`, und auf beiden
Plattformen die eingebaute Link-Behandlung von Flutter aus
(`flutter_deeplinking_enabled` und `FlutterDeepLinkingEnabled` auf `false`),
damit nur `supabase_flutter` den Link liest. Dazu `resetPasswordForEmail` mit
`redirectTo` und der Knopf „Vergessen?“. Das baue ich nach deinem Ja; der
Link funktioniert nur auf dem Gerät, das die Mail angefordert hat (PKCE).
Einzelheiten in `docs/rebuild/p40-anmeldung-profil.md`.

**Gebaut (22.12.2026, P74 mit P81):** wie empfohlen, aber mit dem Schema
`com.factguide.app` statt `de.factapp.fact` (J71), also
`com.factguide.app://passwort-neu`. Den Eintrag im Supabase-Projekt und den
Test mit echter Mail macht Dairen (`docs/handover/dairen-todo.md`, Must 5).
Siehe `docs/rebuild/p74-p81-kennung-und-ruecksprung.md`.

### D6 Dürfen wir `url_launcher` direkt verwenden?
**Lage:** Die Datenschutzerklärung steht im Profil seit P40 als markierbare
Adresse, und in der Registrierung ist das Wort hervorgehoben, aber nicht
antippbar. Zum Öffnen einer Webseite fehlt ein freigegebenes Paket.
`url_launcher` (Flutter-Team) liegt als Abhängigkeit von `supabase_flutter`
schon in `pubspec.lock` (6.3.2), kommt also nicht neu in die App.
**Frage:** Freigabe, es in `pubspec.yaml` einzutragen?
**Empfehlung:** ja. Wer einwilligt, muss den Text vorher mit einem Tipp lesen
können, und für die Prüfung in den Stores gehört der Link ohnehin hinein.

**Erledigt (21.12.2026, P72):** Dairen hat freigegeben, `url_launcher 6.3.3`
steht fest gepinnt in `pubspec.yaml`. Der Link ist in Registrierung und Profil
gebaut, siehe `docs/rebuild/p72-datenschutz-link.md`.

### D7 Darf die Stadt-Kennung in den geteilten Kern?
**Lage:** Seit P11 trägt jeder Fakt die Kennung seiner Stadt, und die
Stadtliste trägt dieselbe. Beide Domänen brauchen den Typ `CityId`, dürfen
sich gegenseitig aber nicht importieren (Gate 6). Er liegt deshalb in
`lib/kernel/`, neben den zwei Rätsel-Typen, und steht als Nachtrag in ADR-008.
**Frage:** Einverstanden? ADR-008 verlangt für jeden neuen Typ im Kern eine
Entscheidung.
**Alternative:** auf beiden Seiten ein einfacher Text. Dann kann man Kennung,
Slug und Name wieder verwechseln, und das war E-11.
**Empfehlung, so gebaut:** im Kern lassen. Zurück geht es mit einem Typ und
zwei Feldern.

### D8 Soll `get_player_card` Geschichten und Titel liefern?
**Lage:** Die Spielerkarte der PWA zeigt die Zahl der Geschichten und einen
Titel. `get_player_card` liefert Punkte, Platz, Ausrüstung und Vitrine, aber
keine Zahl der Geschichten und keine XP. Aus den Punkten lässt sich beides
nicht ehrlich ausrechnen: eine Geschichte bringt heute 10 Punkte, die Regel ist
aber änderbar. Jedes neue Feld wäre für alle ohne Konto lesbar und verriete
mehr über eine Person, deshalb baue ich es nicht selbst ein.
**Möglichkeiten:**
1. Zahl der Geschichten und Levelnummer (nicht die XP) in beide Antworten.
2. Nur die Zahl der Geschichten.
3. So lassen, die Karte zeigt Punkte.

**Empfehlung:** 1. Die Levelnummer ist gröber als die XP, und den Titel dazu
kennt die App. Bis dahin ist 3 gebaut.
**Dazu zwei Beobachtungen:** `medals[].title` gibt es nur in einer Sprache,
für Englisch bräuchte es eine zweite oder die App übersetzt über `key`. Und die
Liste enthält auch Konten mit 0 Punkten, etwa das Redaktionskonto; die App
blendet sie aus, über die RPC sind ihre Namen trotzdem lesbar.
Einzelheiten in `docs/rebuild/p10-rangliste.md`.

### D9 Rätsel: Anlass geöffnet, und die Lösung steht im Fragetext
**Lage 1, so gebaut:** `submit_puzzle_answer` wertet Antworten aus
(`20261216110000_puzzle_answers.sql`). Die Belohnung läuft über deine
`reward_causes`. Dafür habe ich `source_kind = 'puzzle'` erlaubt, `submission_id`
darf bei Rätseln leer sein, es gibt einen Zeiger `reward_cause_current`, und drei
deiner Trigger lassen genau diesen Anlass durch. Einreichungen bleiben gesperrt.
Die Regel steht auf 0, bezahlt wird nichts.
**Frage 1:** Einverstanden, oder hattest du für Rätsel etwas anderes vor?
**Lage 2:** Im Seed endet die Frage bei 6 von 35 Rätseln auf
„→ ANTWORT_KURZ: 4“ oder ähnlich, also mit der Lösung. Das liest jeder, auch
ohne Konto, über `public.facts.puzzle_fit` und `get_fact_puzzles` (E-101). Die
App zeigt solche Rätsel nicht an, die Daten verlassen den Server trotzdem. Es
kommt aus dem Altbestand, `tool/import_legacy_facts.dart` übernimmt den Text so.
**Frage 2:** Soll der Import den Teil ab „→ ANTWORT_KURZ“ abschneiden, und soll
`validate_puzzle` solche Fragen ablehnen?
**Empfehlung:** beides, bevor echte Fakten in die Datenbank kommen.

**Umgesetzt (P91, 22.12.2026):** `validate_puzzle` lehnt Lösungsmarker ab, der
Seed und der Import sind bereinigt. Einzelheiten in
`docs/rebuild/p91-einspielbarer-stand.md`.

### D10 Konto löschen: Ausnahme in deinen Wächtern, und vier Dinge am Projekt
**Stand 22.12.2026 (Gespräch):** Dairen weiß, dass beide Stores das Löschen prüfen.
Claude entwirft den Vertrag, Dairen prüft ihn (P105).

**Lage, so gebaut:** `delete_my_account()` löscht ein Konto samt `auth.users`
(`20261216120000_delete_account.sql`). Dafür habe ich in dein Schema eingegriffen:
- Neue Rolle `fact_eraser`. Deine Wächter (`append_only`, `guard_fact`,
  `guard_media` und die drei vom Daily) sind wortgleich, gelten aber für sie
  nicht. Sie besitzt genau eine Funktion, und ihre Zeilenregeln lassen nur das
  Konto aus dem Token zu.
- `published_by`, `created_by` und `planned_by` dürfen leer sein, eine geprüfte
  Einreichung auch ohne `reviewer_id`. Leer heißt „Konto gelöscht“.
- Wer eine aktive Rolle hat, kann sich nicht löschen. Ein Admin muss sie erst
  entziehen.

**Frage 1:** Einverstanden?
**Frage 2, bitte am echten Projekt prüfen:**
1. Darf `postgres` dort aus `auth.users`, `auth.refresh_tokens`,
   `auth.flow_state` und `auth.audit_log_entries` löschen? Lokal ja. Wenn nein,
   bricht die Migration mit klarer Meldung ab.
2. Schreibt Auth sein Protokoll in die Datenbank, und wie lange hält Supabase die
   Protokolle im Dashboard? Darin stehen E-Mail-Adressen, an die die Funktion
   nicht herankommt.
3. Wie lange leben Backups? Nach einem Zurückspielen wären gelöschte Konten
   wieder da. Es bräuchte eine Liste, was danach noch einmal zu löschen ist.
4. Sobald Fotos in den Storage kommen (D4), müssen die Dateien vorher über die
   Storage-API weg, per Edge Function mit dem Token des Nutzers. Bis dahin lehnt
   die Funktion solche Konten ab, und ein Test wird rot, sobald es einen Bucket
   gibt.

**Empfehlung:** so übernehmen, 1 vor dem Ausspielen prüfen, 2 und 3 vor dem
Store-Start. Einzelheiten in `docs/rebuild/p14-konto-loeschen.md`.

**Umgesetzt (P91, 22.12.2026):** nach Dairens Antwort geht der Löschweg nicht
live. `20261216120000_delete_account.sql` ist leer, die Rolle `fact_eraser` und
jede Ausnahme in den Wächtern gibt es nicht. Der neue Weg ist P79.

### D11 Hinweise und Englisch: zwei Zusätze in deinem Schema, zwei Lücken
**Lage, so gebaut:**
- `20261216130000_puzzle_hints.sql`: Hinweise lesen und kaufen. Der Preis kommt
  aus einer Regel für alle Rätsel, nicht aus deinem `puzzle_hints.cost_rule_id`.
  Veröffentlichte Hinweise sind unveränderlich, ein Preis an der Zeile ließe sich
  nie mehr ändern. `cost_rule_id` bleibt leer und gesperrt.
- `20261216140000_base_languages.sql`: veröffentlichen geht nur noch auf Deutsch
  **und** Englisch (E8). `validate_fact` und `validate_puzzle` sind unverändert,
  zwei eigene Trigger prüfen zusätzlich: freigegebener englischer Text, Stadt und
  Kategorie mit Namen in beiden Sprachen, Rätsel und jeder Hinweis in beiden.
- `private.delete_my_account` ist ersetzt und löscht die Käufe mit.

**Frage 1:** Einverstanden, oder willst du die Sprachprüfung lieber in deinen
beiden Funktionen haben? Dann fallen die Trigger weg.
**Frage 2:** `save_editor_puzzle_draft` lehnt Hinweise ab (`0A000`). Gibt es dafür
einen eigenen Editor, oder sollen wir die Funktion erweitern? Bis dahin kommen
Hinweise nur per SQL hinein.
**Frage 3:** Eine Einreichung nur auf Deutsch lässt sich nicht mehr freigeben. Wo
soll die Redaktion das Englische dazuschreiben?
**Empfehlung:** Trigger so lassen. Für 2 und 3 je eine kleine Erweiterung der
Redaktionsfunktionen, bevor echte Inhalte kommen. Einzelheiten in
`docs/rebuild/p15-hinweise.md` und `docs/rebuild/p16-englisch.md`.

**Umgesetzt (P91, 22.12.2026):** die Pflicht bleibt (J75), aber als eine Regel
in `validate_fact` und `validate_puzzle`, die Sprachen stehen in
`private.app_languages()`. Die beiden Trigger gibt es nicht mehr. Der Teil zu
`delete_my_account` entfällt mit D10.

**Gebaut (P93, 22.12.2026):** Frage 2 mit `hints` in `save_editor_puzzle_draft`,
Frage 3 mit `p_translations` in `approve_new_fact_submission`. Vertrag:
`docs/rebuild/p93-redaktionsvertraege.md`, D33.

### D12 Teststadt: Wächter für die Dauer eines Skripts abschalten?
**Lage, so gebaut, aber nirgends live gelaufen:** Janek will eine Teststadt in der
echten Datenbank, die sich restlos entfernen lässt (E4). Deine Wächter verbieten das
Löschen von Veröffentlichtem, Rätseln und Journalen, zu Recht.
`supabase/teststadt/entfernen.sql` sperrt deshalb die beteiligten Tabellen gegen
Schreiben, schaltet zwanzig benannte Trigger aus, löscht nur, was an der Teststadt
hängt, und schaltet sie wieder ein, alles in einer Transaktion. Fremdschlüssel
bleiben an. Es gibt keine neue Rolle und keine Migration.
**Frage 1:** Einverstanden? Gehören die Tabellen auf dem echten Projekt `postgres`?
**Frage 2:** Sollen wir `supabase/teststadt/pruefen.sh` gegen die Wegwerf-Datenbank
der CI laufen lassen? Heute läuft es nur von Hand, eine spätere Schema-Änderung
fiele also erst beim nächsten Lauf auf.
**Frage 3:** Wer spielt sie ein, du oder Janek im SQL-Editor? Und gibt es vor dem
Entfernen ein Backup?
**Empfehlung:** so übernehmen, bei 2 ja. Wege im Vergleich, Münz-Regel und
Messungen in `docs/rebuild/p45-teststadt.md`.

### D13 Sammeln, wenn die Uhr des Telefons falsch geht?
**Lage, gemessen mit P46 (E-120):** `collect_fact` vergleicht `p_measured_at` mit der
Serveruhr und lehnt ab, was älter als 30 Sekunden oder mehr als 5 Sekunden in der
Zukunft ist. Auf einem Telefon mit von Hand gestellter Uhr, die eine Minute falsch
geht, klappt deshalb kein einziges Sammeln. Der Fakt bleibt am Gerät und kommt
später ohne Münzen an.
**Möglichkeiten:**
1. Die App schickt das **Alter** der Messung in Millisekunden statt der Uhrzeit. Die
   Uhr spielt dann keine Rolle mehr.
2. Die App gleicht ihre Uhr mit dem Server ab und rechnet den Unterschied ein. Der
   Vertrag bleibt, wie er ist.
3. Das Fenster weiter öffnen. Hilft nur bei kleinen Abweichungen.

**Empfehlung:** 1. Lügen kann ein manipuliertes Telefon über das Alter genauso wie
heute über die Uhrzeit, der Schutz wird also nicht schwächer. **Noch nichts gebaut.**

**Stand P77 (22.12.2026):** Dairens Bedingung (21.12.) ist unter Android nicht
erfüllbar: `geolocator_android 5.0.3` reicht nur `Location.getTime()` weiter, nicht
die monotone Fixzeit (`p77-messalter.md`). Der Vertrag `p_measured_at` bleibt; die
App misst bei unplausiblem Alter einmal neu und sendet nie einen alten Fix. Offen
bleibt das iPhone mit falsch gestellter Uhr: es sendet, der Server lehnt ab
(E-237). Lösen ließe sich das nur mit `age_ms` plus eigenem Plattformcode für die
monotone Fixzeit unter Android, also einer neuen Entscheidung (Paket oder
Plattformcode). Empfehlung: so lassen, bis Nutzer davon berichten.

### D14 Kategorienamen auch auf Englisch mitliefern?
**Lage, gemessen mit P48 (E-129):** `public.facts` liefert `category_id` und dazu
`kategorie`, das deutsche Label. Das englische aus `app.category_texts` fehlt in der
View. Für die zehn heutigen Kategorien hat die App eigene Texte. Legt ihr eine elfte
an, zeigt sie bis zum nächsten App-Update das Label vom Server, auf Englisch also ein
deutsches Wort.
**Möglichkeiten:**
1. `kategorie` je Sprache in `_i18n` aufnehmen. Die App liest es dort schon.
2. So lassen und neue Kategorien erst nach einem App-Update freischalten.

**Empfehlung:** 1, ein Feld in einer View, ohne Änderung an der App.
**So gebaut mit P52 (16.12.2026):** 1, in `20261216160000_read_access`. Zu deiner
Information, bitte beim Einspielen einmal ansehen.

### D15 Was steht künftig in `app.genres`?
**Lage, im Code gesehen mit P50 (E-131):** In der Schnitzeljagd kann man acht Themen
wählen: Geschichte, Persönlichkeit, Architektur, Mythos, Kurioses, Natur,
Wissenschaft, Kunst & Kultur. Die App sucht diese deutschen Wörter in `genre`. Dein
Schema liefert dort `genre_id`, und im Seed ist `app.genres` leer. Die Auswahl hat
deshalb keine Wirkung, und die App sagt es nicht.
**Möglichkeiten:**
1. Du legst acht feste Kennungen an und die Redaktion pflegt sie je Fakt.
2. Die App filtert nach `category_id`. Sieben Themen passen auf vorhandene
   Kategorien, „Wissenschaft“ hat keine und fiele weg.

**Empfehlung:** 2. Niemand muss dafür ein zweites Feld pflegen, und es geht ohne
Änderung am Server. Wenn du mit `genre` etwas anderes vorhast, sag es vorher.
**Bis dahin gebaut (P51):** 2.

### D16 Woher weiß die App, welche Rätsel gelöst oder gesperrt sind?
**Lage, gesehen mit P21 (E-133, E-134, E-136):** `submit_puzzle_answer` sagt nach jeder
Antwort, ob das Rätsel gelöst oder bis wann es gesperrt ist. Lesen kann die App das
nicht, `app.puzzle_attempts` ist für sie zu. Nach einem Neustart sieht jedes Rätsel neu
aus, und die Schnitzeljagd schickt den Nutzer zu Rätseln, für die er nichts mehr
bekommt. Außerdem steht in `public.facts` nicht, ob ein Rätsel auch auf Englisch
vorliegt. Ein englischer Nutzer merkt es erst an der Station.
**Möglichkeiten:**
1. Eine Funktion `get_my_puzzle_progress()` mit Rätsel, gelöst ja oder nein und Ende der
   Sperre, nur für das eigene Konto. Dazu in der Rätsel-Liste von `public.facts` die
   Sprachen, in denen es das Rätsel gibt.
2. Beides in `get_fact_puzzles` aufnehmen. Dann fragt die Jagd für jeden Fakt einzeln.
3. So lassen.

**Empfehlung:** 1. Die Funktion liest nur und ist klein. Coins kann niemand doppelt
bekommen, es geht allein darum, was die App anzeigt.
**So gebaut mit P52 (16.12.2026):** 1. Die Funktion liefert je versuchtem Rätsel
`puzzle_id`, `solved`, `locked_until` und `attempts_left`, keine Antwort und keine Lösung.
Die Sperre rechnet `private.puzzle_state`, und `submit_puzzle_answer` benutzt seither
dieselbe Funktion. Dafür ist `private.submit_puzzle_answer` ersetzt, ihr Verhalten ist
gleich geblieben. Zu deiner Information, bitte beim Einspielen einmal ansehen.

### D17 Soll es Hinweise auf den Weg zur nächsten Station geben?
**Lage, gemessen mit P21 (E-135):** In der PWA hat jede Station der Schnitzeljagd drei
Hinweise auf den Weg, kostenlos, für 20 und für 30 Münzen. In deinem Schema liegen die
Texte dafür in `app.fact_navigation_hints`, aber die App darf sie nicht lesen, und im
Seed ist die Tabelle leer. Preis und Buchung fehlen ganz. Die App zeigt deshalb immer
denselben Satz: „Schau dich in der Umgebung aufmerksam um.“
**Möglichkeiten:**
1. Alle drei ausliefern und verkaufen wie die Rätsel-Hinweise in P15, mit Kennung und
   Preis vom Server.
2. Nur den ersten pflegen und kostenlos ausliefern, als `next_hints` in `public.facts`.
   Die App liest das Feld schon.
3. Ganz ohne, und der Knopf „Tipps“ verschwindet aus der Pille.

**Empfehlung:** 2 für den Start. Die Generierung der neuen Fakten kann einen Satz je Ort
mitliefern, und Münzen abziehen lohnt sich erst mit dem Kiosk.
**So gebaut mit P52 (16.12.2026):** 2. `next_hints` und `_i18n.<Sprache>.next_hints`
tragen den Hinweis mit der kleinsten Nummer und `kind = 'station'`. Fehlt er in einer
Sprache, zeigt die App den festen Satz. Offen ist nur der Inhalt: die Tabelle ist leer,
und Hinweise lassen sich nur an Entwürfe hängen, nicht an veröffentlichte Fakten. Sie
müssen also mit den neuen Fakten zusammen kommen.

### D18 Soll man die Erklärung zu einem gelösten Rätsel später noch lesen können?
**Lage, gesehen mit P52 (E-140):** Die Erklärung kommt mit der richtigen Antwort, weil sie
die Lösung verrät. Nach einem Neustart kennt die App nur noch „gelöst“. Auch wer noch
einmal dieselbe Antwort schickt, hat dafür kein Feld mehr.
**Möglichkeiten:**
1. `get_my_puzzle_progress()` liefert die Erklärung mit, aber nur für gelöste Rätsel.
2. Eine eigene Funktion für ein einzelnes Rätsel, die die App beim Öffnen fragt.
3. So lassen.

**Empfehlung:** 2. Die Erklärung ist oft das Interessanteste am Rätsel. In der Liste wären
die Texte bei jedem Start dabei, obwohl sie fast nie jemand öffnet. **Bis dahin gebaut:** 3,
dort steht „Gelöst“ ohne Erklärung.

### D19 Wo speichern wir die Fakten für unterwegs ohne Netz?
**Lage, gesehen mit P53 (E-142):** Die App hält die Faktenliste nur im Arbeitsspeicher.
Wer sie ohne Netz neu startet, sieht eine leere Karte und kann auch Gesammeltes nicht
lesen. `docs/architecture/offline-and-sync.md` verlangt einen Zwischenspeicher für den
Katalog, die Wahl der lokalen Datenbank (OD-002) ist aber offen.
**Möglichkeiten:**
1. Die letzte Antwort des Servers als Datei im Cache-Ordner der App ablegen, beim Start
   von dort lesen und im Hintergrund erneuern. Kleiner Eingriff hinter
   `FactRepository`, später austauschbar.
2. Gleich eine lokale Datenbank wählen, dann auch für die Warteschlange beim Sammeln.
3. So lassen, bis die Fakten je Stadt geladen werden.

**Empfehlung:** 1. Die App liest immer die ganze Liste, Abfragen braucht sie keine. Eine
Datenbank lohnt sich erst, wenn wir nach Stadt oder Umkreis nachladen. Offen ist dabei, ob
für den Ordnerpfad `path_provider` direkt in die `pubspec.yaml` darf.
**Bis dahin gebaut:** 3.

### D20 Welche Geschichten stehen im Daily-Feed, und dürfen Gäste raten?
**Lage, gebaut mit P22 (J5):** Dein Schema kennt eine Geschichte je Tag und
Antworten nur von Konten. Janek hat den Feed der PWA gewählt: nach heute weitere
Geschichten aus allen Städten, und Gäste raten mit. Migration
`20261218090000_daily_feed.sql`, ohne neue Tabelle, Tests in `96_daily_feed`.
**Möglichkeiten für den Feed:**
1. Verfügbar ist, was bis heute geplant war, und was veröffentlicht und nie
   geplant ist (die „Reserve“ der PWA). Was für später geplant ist, bleibt zu.
2. Nur, was bis heute geplant war. Der Feed wäre dann das Archiv, eine
   Geschichte am Tag.
3. Eine eigene Freigabe „im Feed“ je Geschichte, mit eigenem Redaktionsbefehl.

**Empfehlung, so gebaut:** 1. Es braucht keine Spalte und keinen Befehl, und
was geplant ist, verrät niemand vorab (E-145). Der Haken: wer eine Geschichte
veröffentlicht und erst später plant, hat sie in der Zwischenzeit im Feed.
**Gäste:** `reveal_daily_guess` (nur `anon`) wertet aus und speichert nichts.
Beim Anmelden geht der Tipp über `submit_daily_action` mit der Kennung vom
Raten hoch; die erste Antwort je Konto bleibt. Wer als Gast rät, kennt danach
die Lösung und könnte sie als Konto richtig abgeben. Ohne Münzen ist das
höchstens eine geschönte Quote. `server_day` ist dabei der Tag der Übergabe,
die Ratezeit steht in `client_recorded_at`.
**Bitte prüfen:** ob die Regel 1 zu deiner Redaktion passt, und ob der Gast-Weg
eine Begrenzung je Adresse braucht.

### D21 Wie vergibt der Server Medaillen und Stufen?
**Lage, gebaut mit P23:** Dein Schema hat `medal_definitions` und `user_medals`
ohne Stufe und ohne Vergabe. Die PWA hat sieben Medaillen mit je vier Stufen.
Migration `20261218100000_medal_tiers.sql`, keine neue Tabelle, Tests in
`97_medaillen`. Neue Spalten: `metric`, `thresholds`, `display_order` am
Katalog, `tier` und `tier_reached_at` an `user_medals`. `fact_runtime` darf
dort jetzt eigene Zeilen anlegen und hochstufen (RLS auf das handelnde Konto),
löschen nicht.
**Möglichkeiten für die Vergabe:**
1. Trigger auf `collected_facts` und `puzzle_attempts` (je Anweisung, nur für
   das handelnde Konto) rechnen nach jeder Änderung nach. Stufen steigen nur.
2. Ein eigener Befehl, den die App nach dem Sammeln aufruft.
3. Ein nächtlicher Lauf über alle Konten.

**Empfehlung, so gebaut:** 1. Die Medaille ist da, sobald der Grund da ist, und
die App kann nichts auslassen oder vortäuschen. Was ein Admin von Hand für ein
fremdes Konto einträgt, vergibt nichts; das holt der nächste eigene Schritt
nach. Für die Teststadt gibt es `private.sync_medals(konto, true)`, nur für
`postgres`, das genau nachrechnet und auch herabstuft;
`teststadt/entfernen.sql` ruft es auf.
**Bitte prüfen:** die neuen Rechte von `fact_runtime` auf `user_medals`, und ob
dir Trigger auf zwei heißen Tabellen recht sind.

### D22 Rangliste je Stadt und Woche: Leserechte und Kosten
**Lage, gebaut mit P24:** Migration `20261218110000_ranking_city_week.sql`,
keine neue Tabelle, Tests in `98_rangliste`. `get_ranking` und
`get_my_ranking` rechnen live aus `private.progress_entries`. Dafür bekommt
`fact_public_reader` Lesezugriff auf das Journal (Policy: nur gelistete
Konten) und auf die Spalten von `reward_claims`, `reward_cause_claims`,
`reward_sources`, `puzzles`, `facts` und `cities`, die zur Stadt führen, dazu
`execute` auf `request_actor` und `request_claims`. Neu ist der Index
`progress_entries_created`. Die Woche beginnt Montag 0 Uhr in der Zeitzone
der Stadt; global zählt jede Buchung in der Woche ihrer Stadt.
Gemessen mit 500 000 Journalzeilen: Wochenlisten 45 bis 120 ms, „Stadt
gesamt“ 0,6 s (Tabelle in `p24-rangliste.md`).
**Möglichkeiten:**
1. Live rechnen wie gebaut.
2. Eine Summe je Konto und Stadt, gepflegt per Trigger auf dem Journal; neue
   Tabelle, also auch in `delete_my_account`.
3. Eine materialisierte Sicht, die ein Lauf regelmäßig auffrischt.

**Empfehlung, so gebaut:** 1. Kein zweiter Stand, der vom Journal abweichen
kann, und beim Löschen nichts zusätzlich. Auf 2 umstellen, wenn „Stadt
gesamt“ in der Produktion über 300 ms braucht.
**Bitte prüfen:** die Leserechte der Rolle, und ob „globale Woche = Summe der
Stadtwochen“ zu deinem Bild passt.

### D23 Wohin kommt das Foto aus dem Creator?
**Lage, gesehen mit P55:** Der Creator (P66) kann Text, Ort und Kategorie über
`save_submission` einreichen. Für ein Foto gibt es keinen Speicher: in den
Migrationen steht kein Bucket, und `app.fact_submissions` hat keinen Verweis auf
ein Medium (nur `draft_payload`, höchstens 64 KB). Janek hat am 03.09.2026 entschieden (E-17): Bilder sind in der Regel
kuratiert, ein Nutzerfoto ist die Ausnahme für Orte ohne Bild und liegt dann bei
Supabase. Die PWA schickt das Foto als Base64 im Datensatz mit
(`screen-creator.jsx:249-289`).
**Möglichkeiten:**
1. Privater Bucket `submission-photos`, Hochladen nur in den eigenen Ordner,
   ein Verweis auf `app.media_assets` an der Einreichung, sichtbar erst nach
   Freigabe; beim Löschen des Kontos mit weg.
2. Wie die PWA als Base64 in der Einreichung.
3. Kein Foto in v1, der Creator nimmt nur Text.

**Empfehlung:** 1. Für 2 ist `draft_payload` mit 64 KB zu klein (ein Foto mit
1024 px hat als JPEG meist mehr), und es umginge die Prüfung der Medien. Bis zur Antwort baut P66 den Creator ohne Foto (Möglichkeit 3), das
lässt sich ohne Umbau erweitern.

### D24 Stufe der Vitrinen-Medaillen in Rangliste und Spielerkarte
**Lage, gesehen mit P62:** `get_leaderboard`, `get_player_card` und die
Rangliste je Stadt liefern in `medals[]` nur `key` und `title`. Die PWA zeigt
fremde Vitrinen-Medaillen in ihrer Stufenfarbe (`rnkRowShowcase`,
`screen-profil.jsx:5-15`), las dort aber `id` statt `key` und zeigte darum nie
eine (E-162). Der Neubau zeigt sie jetzt, ohne Stufe in einem neutralen
goldenen Kreis.
**Möglichkeiten:**
1. `'tier', um.tier` in den `jsonb_build_object` der drei Funktionen, aus
   `app.user_medals` (eine Zeile je Funktion, keine neue Spalte).
2. So lassen.

**Empfehlung:** 1, beim nächsten Datenbank-PR. Die Stufe ist so öffentlich wie
die Vitrine selbst, und die App braucht nur ein Feld mehr im Adapter.

### D25 „Schon gelesen“ für Gäste über `reveal_daily_guess`?
**Lage, gebaut mit P63:** Ein Gast hat am Gerät nur Kennung, Stadt und Tipp
jeder gelesenen Geschichte (`fact_daily_answers`), keinen Titel. Für
„Schon gelesen“ am Buchdeckel fragt die App deshalb `reveal_daily_guess`
mit genau dem gespeicherten Tipp noch einmal, einmal je Geschichte der
offenen Stadt. Die Funktion speichert nichts und gibt nur zurück, was der
Gast schon gesehen hat. Konten lesen `get_daily_history` (höchstens 100
Einträge, ältere fehlen in der Liste).
**Möglichkeiten:**
1. So lassen.
2. Eine schmale Lese-Funktion für Gäste: Titel je Fassung ohne Lösung.
3. Titel beim Raten am Gerät mitspeichern (keine Server-Änderung, aber ein
   neues Format von `fact_daily_answers`).

**Empfehlung:** 1, solange niemand mehr als ein paar Dutzend Geschichten als
Gast liest. Wenn die Aufrufe auffallen: 3.

### D26 Zone des Kontos: woher kennt die App die Fassung, und was gilt für Gäste?
**Lage, gebaut mit P64:** Den Daily-Tag rechnet der Server nach der Zone des
Kontos (`app.daily_account_settings`), ohne Eintrag nach `Europe/Berlin`. Die
App setzt die Zone jetzt über `set_daily_timezone`, sobald das Gerät in einer
anderen steht. Die Funktion verlangt die erwartete Fassung
(`p_expected_version`), aber keine Funktion liefert sie zum Lesen. Die App
merkt sich deshalb je Konto die zuletzt bestätigte Fassung am Gerät. Nach einer
Neuinstallation, oder wenn ein zweites Gerät die Zone geändert hat, kennt sie
die Fassung nicht: der Aufruf endet mit `40001`, und die Zone bleibt, wie sie
war, bis zum nächsten Start der App. Gäste können die Zone gar nicht setzen
(nur `authenticated`); für sie wechselt der Tag immer um 4 Uhr Berliner Zeit,
in New York also um 22 Uhr.
**Möglichkeiten:**
1. `get_daily_feed` liefert neben `timezone` auch die Fassung
   (`timezone_version`). Eine Zeile im Vertrag, keine neue Tabelle.
2. `set_daily_timezone` nimmt `null` als „gilt, was zuletzt kam“.
3. Für Gäste ein Parameter `p_timezone` an `get_daily_feed` und
   `reveal_daily_guess`, geprüft wie `daily_valid_timezone`.

**Empfehlung:** 1 jetzt, 3 vor dem Start im Ausland. Bis dahin läuft die App
mit der gemerkten Fassung und gibt bei einem Konflikt still auf.

### D27 Wie wird eine eingereichte Geschichte freigegeben?
**Lage, gesehen mit P66:** Der Creator reicht über `save_submission` ein, in
den Feldern von `approve_new_fact_submission` (`city_id`, `category_id`,
Koordinaten, `texts`, `sources`). Die Freigabe kann daraus heute fast nie
einen Fakt machen:
- `sources` muss 1 bis 50 Einträge haben; in der PWA und hier ist die Quelle
  freiwillig.
- `city_id` muss gesetzt sein; außerhalb von 30 km um eine Stadt kennt die
  App keine.
- Seit `20261216140000_base_languages` braucht jeder veröffentlichte Fakt
  Deutsch und Englisch; der Creator nimmt einen Text in der Sprache der App.
- Eine eingereichte Geschichte kann niemand mehr ändern: `save_submission`
  ändert nur Entwürfe, und nur der Autor.
- Die Kategorien `nat` und `heute` bietet die PWA an, in `seed.local.sql`
  fehlen sie, und eine öffentliche Liste der Kategorien gibt es nicht.
- `list_my_submissions` liefert keinen Titel; „Meine Geschichten“ fragt je
  Eintrag `get_my_submission` (bis zu 20 Aufrufe).

**Möglichkeiten:**
1. Die Redaktion ergänzt vor der Freigabe: eine Funktion, die Übersetzung,
   Quelle und Stadt an der eingereichten Geschichte nachträgt (oder
   `approve_new_fact_submission` nimmt eine geprüfte Fassung entgegen). Dazu
   ein Titel in `list_my_submissions`.
2. Der Creator verlangt Quelle und beide Sprachen und sperrt außerhalb jeder
   Stadt.
3. So lassen; Freigabe nur in Ausnahmefällen.

**Empfehlung:** 1. Von Nutzern Englisch und eine Quelle zu verlangen, würde
kaum jemand schaffen; die Redaktion übersetzt ohnehin. Bis zur Antwort reicht
P66 ein, was es hat, und die Geschichten warten als „In Prüfung“.
**Ergänzt mit P99 (22.12.2026):** Janek will die Grenze von 30 km um eine
FACT-Stadt nicht mehr. Seitdem kann eine Geschichte von überall kommen, auch von
zu Hause aus über einen anderen Ort. Was der Server mit einem Ort ohne Stadt
macht, steht in D36. Der Rest von D27 (Übersetzung, Quelle, Titel in der Liste)
bleibt wie oben.

### D28 Kiosk-Teile, die eine Stadt verraten
**Lage, gesehen mit P44a:** Die PWA verkauft fünf Hüte erst nach zehn
Geschichten in einer bestimmten Stadt (Trachtenhut München, Lorbeerkranz Rom
und so weiter) und acht Sticker, je einer für das Band einer Stadt im
Reisebuch. Im Schema darf eine Stadt-Medaille nie `public_safe` sein, und
`set_equipment` zieht nur `public_safe`-Teile an. Ein Hut in der Rangliste
sagte allen, wo jemand gesammelt hat. Sticker passen außerdem nicht zu
`user_equipment`: dort gibt es je Platz ein Teil, die PWA klebt einen je Stadt.
**Möglichkeiten:**
1. Stadt-Teile wie Stadt-Medaillen: nie öffentlich. `set_equipment` erlaubt
   sie trotzdem, Rangliste und Spielerkarte zeigen sie nicht (die Policy
   `safe_cosmetic` filtert das schon). Sticker werden nicht angezogen; das
   Reisebuch zeigt jeden gekauften Sticker am Band seiner Stadt.
2. Stadt-Teile gelten als öffentlich; wer einen Trachtenhut trägt, zeigt das
   bewusst.
3. Stadt-Teile bleiben draußen.

**Empfehlung:** 1. Es folgt der Regel, die du für Medaillen schon gezogen hast,
und lässt den Kauf trotzdem zu. Bis dahin stehen die 13 Teile mit Preis als
Entwurf in der Datenbank; freischalten ist ein `update` auf `status`.

### D29 Level-Münzen im Belohnungsrahmen: so in Ordnung?
**Lage, gebaut mit P44a:** J4 verlangt Münzen je Level. Ich habe sie in deinen
Rahmen aus `reward_extensibility` gehängt: je Level ein Anlass `level_2` bis
`level_10` mit eigener Regel (nur Münzen, XP und Punkte sind per Prüfung 0),
Quelle `source_kind = 'level'` mit Spalte `level`, gezahlt von einem Trigger
auf `app.progress_totals`, wenn eine Server-Funktion XP erhöht. Weil das Level
mitten in `collect_fact` erreicht wird und die Quittung erst danach entsteht,
ist `reward_sources.command_operation` für Level leer (eine Prüfung erzwingt:
nur für Level). Die Levelkurve steht dafür neu in `private.levels`.
**Möglichkeiten:**
1. So lassen.
2. Statt des Triggers eine eigene Funktion, die die App nach jedem Fund
   aufruft. Dann zahlt ein Konto nur, wenn die App fragt.
3. Ein Anlass `level_up` mit Beträgen je Level in einer eigenen Tabelle; dafür
   müsste `guard_cause_journal` den Betrag anders finden.

**Empfehlung:** 1. Jede Zahlung bleibt an eine Regel, einen Anspruch und eine
Journalzeile gebunden wie beim Rätsel, und kein Client kann eine Zahlung
auslösen oder vergessen. Einzelheiten in `docs/rebuild/p44-kiosk.md`.

### D30 Darf `get_kiosk` ohne Sitzung antworten?
**Lage, gefunden mit P44b:** `get_kiosk` ist für Gastkonten gedacht, aber ein
Gast in der App hat keine Supabase-Sitzung (anonyme Konten gibt es im Neubau
nicht). Die App kann die Funktion für Gäste also nicht aufrufen. Gebaut ist
ein Katalog im Bundle, den ein Test gegen die Migration hält; ändert sich ein
Preis am Server, sieht ein Gast den alten, bis die App neu erscheint. Kaufen
kann er ohnehin nicht, und nach der Anmeldung gilt der Serverpreis.
**Möglichkeiten:**
1. So lassen (Bundle für Gäste).
2. `get_kiosk` für die Rolle `anon` freigeben, nur Katalog und Preise, ohne
   Besitz und Guthaben.
**Empfehlung:** 2, sobald Preise am Server gepflegt werden sollen; bis dahin
ist 1 richtig. Der Katalog enthält nichts Persönliches. Einzelheiten in
`docs/rebuild/p44-kiosk.md`.

### D31 Sollen andere sehen, was jemand im Kiosk gekauft hat?
**Lage, gefunden mit P44c:** Die App zeigt den gekauften Titel jetzt in der
eigenen Zeile der Rangliste und Rahmen und Titel im eigenen Profil. Was andere
Spieler tragen, liefert keine Funktion: `get_leaderboard` und
`get_player_card` nennen Name, Punkte, Platz und Vitrine, aber weder Titel noch
Rahmen noch Figur. Die PWA zeigt aus demselben Grund nur den eigenen Titel
(`screen-profil.jsx:21`, `row.title` gibt es dort nicht). Damit sieht jeder in
der Rangliste bei sich etwas, das die anderen bei ihm nicht sehen; die
Spielerkarte zeigt deshalb bewusst keinen Titel (P10).
**Möglichkeiten:**
1. So lassen: Gekauftes ist nur für einen selbst sichtbar.
2. `get_leaderboard` und `get_player_card` liefern je Eintrag `title_key` und
   `frame_key` aus `user_equipment` (öffentliche Kiosk-Teile, nichts
   Persönliches), die App zeigt sie bei allen.
**Empfehlung:** 2. Ein Titel ist zum Zeigen gekauft, und erst dann ist die
Rangliste für alle gleich. Bis dahin 1, so gebaut.

### D32 Abzug je Hinweis: Zahl in der Funktion oder eigene Regel?
**Dairen bestätigte am 22.12.2026 die Staffel 10/7/4/1 und gab vor:**
Abzug und Untergrenze vor dem ersten Produktionsdeploy versionieren
und ohne spätere Codeänderung anpassbar machen; siehe
`docs/rebuild/antworten-dairen-2026-12-22.md`.
**Lage, gebaut mit P91 (J30):** Hinweise kosten keine Münzen, aber jeder
aufgedeckte Hinweis senkt den Lohn eines Rätsels um 3, nie unter 1 (10, 7, 4,
1). Der Ausgangswert bleibt deine Regel `puzzle_solved`. Die 3 und die 1 stehen
in `private.puzzle_reward_coins`; `guard_cause_journal` rechnet damit nach, und
`submit_puzzle_answer` bucht damit. Migration
`20261222090000_puzzle_reward_hints.sql`, Tests in `75_raetsel_lohn_hinweise`.
**Möglichkeiten:**
1. So lassen. Den Abzug ändert eine neue Migration.
2. Abzug und Untergrenze als Spalten an `reward_cause_versions`, gesetzt über
   `configure_puzzle_reward_rule`. Dann ändert ihn ein SQL-Befehl, und jeder
   Anspruch zeigt auf die Fassung, die beim Lösen galt.
**Empfehlung:** 1. Janek hat genau diese Zahlen entschieden, und eine Spalte
mehr an deiner Regel ändert deren Vertrag für einen Anlass, der sie als
einziger braucht. Umstellen auf 2 geht später ohne Datenverlust, weil jeder
gebuchte Betrag im Journal steht. Einzelheiten in
`docs/rebuild/p91-einspielbarer-stand.md`.

### D33 Redaktionsverträge: vier Festlegungen in P93
**Von Dairen am 22.12.2026 als Grundlage freigegeben:**
Punkte 1 bis 3 als Startpunkt. Zu Punkt 4:
Einreichungen in nicht unterstützten Sprachen mit `22023` ablehnen.
Gebaut mit P103 (`docs/rebuild/p103-blocks-und-sprachen.md`).
Die Pipeline muss Rätsel-Operationen stabil wiederverwenden; vor
wiederholbaren Massenimporten eine externe Rätselkennung prüfen.
**Lage, gebaut mit P93:** Hook, Hinweise und Englisch kommen über die
Entwurfsbefehle und die Freigabe hinein, wie du am 21.12.2026 entschieden hast.
Der Vertrag steht als Tabelle oben in `docs/rebuild/p93-redaktionsvertraege.md`,
Migration `20261222110000_editor_contracts.sql`. Vier Stellen habe ich selbst
festgelegt:
1. `external_ref` im Faktentwurf schreibt in dein `app.fact_external_ids`. Die
   Quelle ist ein kurzer Bezeichner (`^[a-z][a-z0-9_]{1,31}$`), ein Fakt hat je
   Quelle genau eine Kennung, ein zweiter Lauf bekommt `23505` mit der ID im
   `detail`. Rätsel haben keine Kennung: verliert die Pipeline ihre
   `operation_id`, legt ein zweiter Lauf ein zweites Rätsel an.
2. Die Freigabe mit Übersetzungen ist eine zweite Form von
   `approve_new_fact_submission` (Argument `p_translations`), keine Funktion mit
   eigenem Namen. Die alte Form ruft die neue.
3. Höchstens zehn Hinweise je Sprache.
4. Die Freigabe prüft die Sprache des Textes der Person nicht gegen
   `app_languages()` (E-223). Unverändert gelassen.

**Möglichkeiten:** jede Stelle so lassen oder anpassen; bei 1 zusätzlich eine
Kennung für Rätsel, bei 2 ein eigener Name, bei 4 eine Ablehnung mit `22023`.
**Empfehlung:** 1 bis 3 so lassen; die Rätsel-Kennung erst, wenn die Pipeline
wirklich zweimal läuft, weil sie die Rätseltabelle ändert. Bei 4 ablehnen, weil
eine Sprache außerhalb der App nirgends angezeigt und nie übersetzt wird; das
baue ich nach deinem Ja, es ändert das Verhalten für Einreichungen.

### D34 Soll der Server festhalten, dass jemand „mindestens 16“ bestätigt hat?
**Stand 22.12.2026 (Gespräch):** Das Kästchen bleibt. Ob der Server etwas festhält,
entscheiden Dairen und Janek später mit den Nutzungsbedingungen.

**Codex-Empfehlung vom 22.12.2026, noch nicht von Dairen bestätigt:**
Kein Geburtsdatum. Nachweis der
Alters-Selbstauskunft erst zusammen mit versionierten Nutzungsbedingungen
und deren Annahme einführen.
**Lage, gebaut mit P90:** Janek hat entschieden, dass FACT sich an Personen ab
16 richtet (J69). Die Registrierung hat dafür jetzt ein eigenes Kästchen, ohne
Haken wird kein Konto angelegt. Die App schickt dabei **nichts** mit: kein
Geburtsdatum, keinen Zeitstempel, kein Feld. In `supabase/migrations/` gibt es
keine Spalte für Alter oder Zustimmung, und `signUp` schickt wie bisher nur
E-Mail, Passwort, Name und Heimatort. Dasselbe gilt schon für die Zustimmung zur
Datenschutzerklärung. Weder für das eine noch für das andere gibt es also einen
Beleg, wann und unter welcher Fassung jemand zugestimmt hat.
**Möglichkeiten:**
1. So lassen. Die Bestätigung ist eine Selbstauskunft, die App kann sie nicht
   prüfen, und die Datenschutzerklärung stützt sich auf Vertrag und berechtigtes
   Interesse, nicht auf eine Einwilligung.
2. Ein Nachweis ohne neue Daten über die Person: Die App schickt in
   `options.data` beim `signUp` die Fassung der Bedingungen mit, der Trigger auf
   `auth.users` schreibt Fassung und Zeitpunkt der Bestätigung in eine Spalte
   von `app.profiles` (oder eine kleine Tabelle). Kein Geburtsdatum.
3. Wie 2, aber zusätzlich das Geburtsjahr. Nicht empfohlen: neue Angabe über
   die Person, und sie belegt nicht mehr als das Kästchen.

**Empfehlung:** 2, aber erst zusammen mit der Annahme der Nutzungsbedingungen
(E-241), sobald die Bedingungen eine Adresse haben (J81). Dann gibt es eine
Fassung, die sich festhalten lässt, und Alter, Bedingungen und Zeitpunkt landen
in einem Schritt in deinem Schema. Bis dahin bleibt es bei 1. Ich baue den
Serverteil erst nach deinem Ja, als Migration zur Prüfung durch dich.

### D35 Melden, Blockieren, Namensfilter: zwei neue Tabellen zur Freigabe
**Von Dairen am 22.12.2026 als Grundlage freigegeben:** Getrennte Blockarten und die
Startgrenzen sind vertretbar; P84 bleibt Teil der Prüfung vor Produktionsdeploy.
Der spätere Kontolöschpfad muss Meldungen und Blocks einbeziehen.
**Lage, gebaut mit P84:** Beide Stores verlangen Melden und Blockieren für
Geschichten und Benutzernamen (`docs/store/go-live.md`). Migration
`20261222120000_report_block.sql`, pgTAP `99_melden_blockieren.test.sql`
(82 Prüfungen), Begründung in `docs/rebuild/p84-melden-blockieren.md`. Der
Entwurf des Vertrags:

| Teil | Form |
|---|---|
| `app.content_reports` | `reporter_id`, `target_type` (`fact` oder `player`), `fact_id` oder `player_id`, `reason` aus `offensive`, `sexual`, `violence`, `spam`, `personal_data`, `impersonation`, `other`, `details` bis 500 Zeichen, `status` `open`/`resolved`/`dismissed`, `resolved_at`, `resolved_by`, `resolution_note`. Je Konto und Ziel eine offene Meldung (zwei Teilindizes). |
| `app.user_blocks` | `blocker_id`, `blocked_id`, `scope` (`player` oder `stories`), `via_fact_id` bei `stories`, eindeutig je Konto, Person und Art. |
| `private.username_blocked_terms` | `term`, `whole_word`. 61 Einträge, vorläufig. |
| `report_content(type, id, reason, details, operation)` | nur mit Konto; doppelt landet auf der offenen (`duplicate: true`); höchstens 10 neue in 24 Stunden, sonst `54000`. |
| `block_user(type, id, operation)`, `unblock_user(block_id, operation)`, `get_my_blocks()` | nur mit Konto; höchstens 500 Blocks; fremde Blocks hebt niemand auf. |
| `list_open_reports(limit)`, `resolve_report(id, status, note, operation)` | `moderator` und `admin`; Schließen mit Notiz und Zeile in `audit_log`. Die Liste nennt nicht, wer gemeldet hat. |
| Ausblenden | `ranking_board`, `get_leaderboard`, `get_player_card` lassen bei `player` die Zeile weg, die Plätze bleiben die echten. `public.facts` lässt bei `stories` die Geschichten der Person weg. |
| Namensfilter | `guard_initial_username` (beide Wege, einen Namen zu setzen) und `check_username` lehnen mit `23514` ab. |

Vier Stellen habe ich selbst festgelegt:
1. **Zwei Arten von Block.** Eine Geschichte erscheint ohne Namen
   (Nutzungsbedingungen 8.4). Würde ein Block an der Geschichte auch die
   Rangliste leeren, verriete der Vergleich, wer sie geschrieben hat, und
   umgekehrt. Deshalb blendet jeder Block nur aus, woher er kam.
2. **Fremdschlüssel:** auf `app.profiles` überall `on delete restrict` wie bei
   dir (J67, `60_konto_loeschen`). Der Löschweg aus P79 muss deshalb Blocks in
   beide Richtungen und die Meldungen des Kontos selbst entfernen. Auf
   `app.facts` dagegen `on delete cascade`, damit `entfernen.sql` der Teststadt
   nicht an einer Meldung hängen bleibt.
3. **Gäste:** ohne Profil weder Melden noch Blockieren (`42501`). Ein anonymes
   Konto bekommt kein Profil, eine Zeile hätte nichts, worauf sie zeigt.
4. **Grenzen:** 10 Meldungen am Tag, 500 Blocks, `54000` als Code dafür.

**Möglichkeiten:** so einspielen; oder ein Block, der alles ausblendet (dann
mit dem Leck aus 1); oder Meldungen in `private` statt `app`; oder andere
Grenzen.
**Empfehlung:** so einspielen, zusammen mit P91. Ohne Melden und Blockieren
wird die App in beiden Stores voraussichtlich abgelehnt. Die Liste der
verbotenen Namensteile ist ein Anfang; du kannst sie direkt in der Tabelle
ergänzen, ohne Migration.
### D36 Wohin gehört eine Geschichte ohne FACT-Stadt?
**Richtung geklärt (22.12.2026, Dairen und Janek im Gespräch):** Die Geschichte
gehört zu dem Ort, in dem sie wirklich liegt. Im Reisebuch steht sie bei der
nächsten größeren FACT-Stadt, etwa als „München und Umgebung“, damit ein Dorf mit
einer Geschichte kein eigenes Buch bekommt. Das ist Möglichkeit 2 mit einer
Änderung: statt eines gemeinsamen Bands „Unterwegs“ nennt jeder Ort seine Stadt.
„Unterwegs“ bleibt für Orte, die weit weg von jeder FACT-Stadt sind. Vorschlag als
PR in P106. Zum Start kommen die Fakten vor allem von FACT selbst, es eilt nicht.

**Vorschlag (23.12.2026, P106):** `docs/rebuild/p106-orte-ausserhalb.md`, Fragen in
Abschnitt 11. Neu gegenüber Möglichkeit 2: Der Ort nennt seine Bezugsstadt
(`near_city_id`), und alte Apps sehen seine Geschichten im Band dieser Stadt.

**Lage, mit P99:** Janek hat am 22.12.2026 entschieden, dass man Geschichten von
überall einreichen kann, auch weit weg von jeder FACT-Stadt, und dass sie eines
Tages auf der Karte stehen können. Die App reicht sie ein und lässt `city_id` weg,
wie bisher. Freigeben kann sie niemand: `app.facts.city_id` ist `not null`
(`20261021225153_foundation.sql:105`), `approve_new_fact_submission` verlangt
`city_id` als Text (`20261222110000_editor_contracts.sql:285`), und veröffentlicht
wird nur in einer Stadt mit Status `live` (`20261216140000_base_languages.sql:60`).

An der Stadt hängt mehr als der Name. Nachgelesen am 22.12.2026:

| Teil | Was ohne Stadt geschieht |
|---|---|
| Karte | `public.facts` verbindet hart mit `app.cities`. Ohne Stadt fehlt die Geschichte ganz. Die App selbst könnte sie zeigen, `Fact.city` darf dort leer sein. |
| Sammeln | `private.collect_fact` sperrt die Zeile der Stadt und bricht ohne sie ab. Dasselbe gilt für Rätsel, Tipps und offline gemerkte Funde. |
| Reisebuch | Ein Band je Stadt. `libraryCityKeyOf` liefert ohne Stadt nichts: Die Geschichte wäre gesammelt, stünde aber in keinem Band. |
| Fortschritt, Stadtsiegel | Zählen je Stadt. Ein Ort mit einer einzigen Geschichte wäre nach einem Tipp „komplett“. |
| Medaillen, Woche | Brauchen `cities.timezone` für die Ortszeit. |
| Rangliste | Punkte gesamt gehen auch ohne Stadt, die Rangliste je Stadt nicht. |
| Schnitzeljagd | `factsInCity` lässt sie weg. Mit ein, zwei Geschichten ginge ohnehin keine Jagd. |
| Auswahllisten | Städte-Blatt, Heimatort, Tagesgeschichte und Filter der Rangliste nehmen jede Stadt aus `public.cities`. Jedes Dorf stünde dort neben München. |

**Möglichkeiten:**
1. **Ein Ort ist eine ganz normale Stadt.** Die Redaktion legt vor der Freigabe
   eine Zeile in `app.cities` an, mit Name, Mittelpunkt und Zeitzone. Geht ohne
   Migration, aber der Ort steht danach in allen Listen aus der letzten Zeile, und
   sein Umkreis von 30 km verschluckt die Nachbarorte.
2. **Ein Ort ist eine Stadt der Art „Ort“.** Neue Spalte `app.cities.kind`, `city`
   oder `place`, voreingestellt `city`. `city_id` bleibt Pflicht, Karte, Sammeln,
   Rätsel und Zeitzone gehen ohne Änderung. `public.cities` liefert die Art mit. Auswahllisten,
   Rangliste je Stadt, Stadtsiegel und die Zählung „in N Städten“ nehmen nur
   `city`. Im Reisebuch kommen alle Orte zusammen in einen Band „Unterwegs“.
   Bei der Freigabe wählt der Server die nächste Stadt im Umkreis von 30 km selbst
   aus den Koordinaten; gibt es keine, nennt die Redaktion einen vorhandenen oder
   neuen Ort.
3. **`city_id` darf leer sein.** Klingt am kleinsten, ist aber der größte Umbau:
   jede Verbindung aus der Tabelle oben muss den leeren Fall lernen, dazu die
   Zeitzone, das Archiv und die Sichtbarkeitsregeln.

**Empfehlung:** 2, zusammen mit D27, nach dem Start. Der Umbau ist klein und
ändert nichts an vorhandenen Zeilen. Dass der Server die Stadt aus den Koordinaten
nimmt, behebt nebenbei E-279. Eilt vorher ein einzelner Ort, geht 1. Bis zu deiner
Antwort warten solche Geschichten als „In Prüfung“, und die App sagt das vorher:
„Hier gibt es noch keine FACT-Stadt. Einreichen kannst du trotzdem, die Redaktion
entscheidet.“ Ich schreibe die Migration nach deinem Ja, als PR zur Prüfung.

### D37 Statistik für vier kleine Tabellen nach jeder Änderung?
**Lage (P114, E-323):** Postgres unterschätzt die Fakten stark, weil `app.cities`,
`app.city_texts`, `app.category_texts` und `app.city_zones` keine Statistik haben. Von
selbst entsteht sie erst nach rund 50 Änderungen. Mit Statistik fällt eine Abfrage von
1,3 auf 0,47 Sekunden, ein Index bringt nichts.

**Empfehlung:** `autovacuum_analyze_threshold = 0` und `autovacuum_analyze_scale_factor = 0`
für diese vier Tabellen, zusammen mit den neuen Fakten. Das SQL steht in
`docs/rebuild/p113-echter-server.md`. Eilt nicht, bei 10.000 Fakten geht es auch ohne.
Nach deinem Ja schreibe ich die Migration.

## An Janek

### J136 bis J189 Alles nach v1, dazu Fragen aus dem Abschlusstest
Diese Fragen stehen mit Lage, Möglichkeiten und Empfehlung in den Plänen und werden nur dort
gepflegt. Gebaut wird nach der Empfehlung, jede sitzt hinter einer Stelle, die sich ändern lässt.

| Thema | Fragen | Plan |
|---|---|---|
| Rundgang | J136 bis J139, J161 | `nv1-rundgang.md` |
| Rallye | J140 bis J147, J164, J165 | `nv1-rallye.md` |
| Fotos, Damals/Heute | J148 bis J152 | `nv1-fotos.md` |
| Kommentare, Ortsfragen | J153 bis J157 | `nv1-kommentare-und-guide.md` |
| Rest | J158, J15 neu | `nv1-restliste.md` |

**Ohne Janeks Ja geht nicht weiter:** J149 (Pakete `image_picker`, `image`, `path_provider`, am 24.12.2026 mit Ja beantwortet),
J144 (Paket `qr`, am 23.12.2026 mit Ja beantwortet), J155 (Kosten für die KI), J161 und J150 (Wortlaut für den Datenschutz).
Für Dairen: D40 bis D49 und D51, ebenfalls in den Plänen.

**Neu am 23.12.2026, abends:**

- **J167 Ortsblätter für die KI-Fragen in Deutsch und Englisch von Anfang an?** Mit nur
  deutschen Blättern bliebe eine englische Frage öfter ohne Antwort, weil wir den Satz der KI
  nicht am Wortlaut prüfen können (E-494). **Empfehlung:** ja, beide Sprachen.
- **J171 Den Level-Namen als Titel tragen?** Der Prototyp lässt „Kenner“ und die anderen
  Level-Namen als Titel wählen. Unser Server kennt nur gekaufte Titel. **Empfehlung:** nach dem
  Start, es braucht eine kleine Datenbankänderung.
- **J172 Kopf einer Geschichte ohne Bild: entschieden (Janek, 23.12.2026).** Ziel ist ein Bild zu
  jeder Geschichte. Bis dahin steht oben niedrig das Bild der Stadt mit „Blick über München“;
  hat eine Stadt keines, das Farbband der Kategorie. Die kleine Karte ist verworfen. Gebaut
  mit 32 % der Bildschirmhöhe, die Höhe liegt Janek mit 26 und 38 % zum Vergleich vor.
- **J173 Kurzer Text vor der Standortabfrage: ja (Janek, 23.12.2026)**, mit einem Link auf alle
  Einzelheiten.
- **J174 Jede begonnene Stadt zählt als Medaille mit: ja (Janek, 23.12.2026).**
- **J176 Geschichte einer Station nach falscher Antwort lesen?** **Empfehlung, so gebaut:** nur,
  wenn sie gesammelt ist, sonst verrät sie die Lösung.
- **J177 30 Minuten mit höchstens vier statt fünf Stationen, auf den Karten „bis zu“?**
  **Empfehlung, so gebaut:** ja, mit fünf dauert es rund 50 Minuten (E-521).
- **J178 Ab wann vor einem weiten Weg zur ersten Station warnen?** **Empfehlung, so gebaut:** ab
  einem Drittel der gewählten Zeit, bei 30 Minuten also ab 10 Minuten Weg.
- **Zu J172, was die Fakten-Pipeline je Bild liefern muss** (P128): Bilddatei, Urheber, Quelle,
  Lizenz mit Link und eine Bildbeschreibung auf Deutsch und Englisch. Das Einspielen macht
  `tool/import_pictures.dart`, sobald Dairen den Vorschlag (PR 124) angenommen hat.
- **J179 „Foto aus Weimar“ statt „Blick über Weimar“?** Drei Stadtbilder (Weimar, Regensburg,
  Göttingen) sind von unten aufgenommen. **Empfehlung, so gebaut:** ja. Die Vorschau im Creator
  behält ihren alten Kopf, bis dort Fotos dazukommen (P127).
- **J180 Zwei Sätze im Datenschutz angepasst.** Die Karte vor der Standortabfrage nennt nur noch
  das Wichtigste, der Text hinter ihrem Link alle drei Fälle. Beide Sprachfassungen sagen das
  jetzt so. Gehört mit zur Prüfung durch den Anwalt.
- **J181 Goldener Ballon nach jedem Start: überholt durch E12 (Janek, 23.12.2026).** Die Geschichte
  des Tages bekommt einen festen goldenen Kreis (P134). Bis der gebaut ist, steht der Ballon nach
  jedem Start da, solange sie ungelesen ist.
- **J182 „Beliebt“ im Kiosk?** So heißt die mittlere Preisstufe, gemessen ist nichts.
  **Empfehlung:** das Wort weglassen, bis die App es wirklich weiß.
- **J183 Heißt eine Rallye mit Freunden auf Englisch „round“ oder „game“?** **Empfehlung, so
  gebaut:** „round“.
- **J185 Schätzrätsel sagen „wer am nächsten dran ist, gewinnt“**, dabei spielt man allein. Das
  steht in elf Rätseln der Datenbank. **Empfehlung:** Die neuen Rätsel aus der Pipeline nennen
  stattdessen, wie nah man dran sein muss.
- **J186 Mails in der Sprache des Kontos?** Heute stehen Deutsch und Englisch in einer Mail.
  **Empfehlung:** für den Start so lassen.
- **Zu E-567:** In zwei von Janeks eigenen englischen Sätzen (P47) sind nur Wörter getauscht:
  „Your travel book keeps every story you've collected.“ und „Crack the clues, solve puzzles on
  the spot and collect stories as you go.“
- **J195 Liste „Geschichten in der Nähe“ für Menschen, die nichts sehen?** Nahe Ballons lassen
  sich jetzt vorlesen, weiter entfernte nicht. **Empfehlung:** ja, als eigener Schritt mit Skizze.
- **J196 Soll der Knopf „Audio-Guide“ auf dem Startbild zeigen, dass er an ist?** **Empfehlung:**
  ja, „Audio-Guide an“, und ein zweiter Tipp schaltet ihn aus.
- **J197 „Spielen“ und „1/2“ im roten Kopf sind etwas blass** (4,2 zu 1 statt 4,5). **Empfehlung:**
  mit P133 dunkler machen.
- **J198 ist gelöst:** Der goldene Kreis (P134) ist für Vorlesehilfen ein Knopf, und seine Blase
  wartet, bis die Standort-Anzeige weg ist.
- **J199 Der Kartennachweis wächst ab 200 Prozent nur so weit, wie er Platz hat.**
  **Empfehlung:** so lassen.
- **J200 Lese-Serie nach dem Abmelden behalten?** Heute wird sie gelöscht, und der Dialog sagt es.
  **Empfehlung:** auf dem Handy unter dem Konto aufheben, dann ist sie nach dem Anmelden wieder
  da. Auf einem neuen Handy beginnt sie trotzdem bei null.
- **J201 Pausen in der Jagd als Spielzeit zählen?** **Empfehlung:** Pausen über drei Stunden nicht.
- **J202 Zählt eine Geschichte um 2 Uhr nachts für „Nachteule“?** Heute zählt sie als
  „Frühaufsteher“. **Empfehlung:** Nachteule von 22 bis 4 Uhr, Frühaufsteher von 4 bis 8 Uhr.
- **J207 Höchstens zehn eingereichte Geschichten in 24 Stunden je Konto?** Gilt auch für die
  Redaktion, und Zurückgezogenes zählt mit. **Empfehlung:** ja.
- **J208 Höchstens 10000 Zeichen je Geschichte?** Die Grenze ist neu. **Empfehlung:** ja.
- **J209 Die Person liest den Grund wörtlich, wenn ihre Geschichte heruntergenommen wird.**
  **Empfehlung:** ja, und die Redaktionsseite sagt es direkt am Feld.
- **J210 Soll der Name der Stelle unter der Geschichte stehen?** **Empfehlung:** ja, die
  Redaktion bestätigt ihn bei der Freigabe.
- **J211 Passen die neuen Texte rund um eigene Geschichten?** Sie stehen im Protokoll des PR.
  **Empfehlung:** ja.
- **J219 Darf die Ortung in Reisebuch und Profil nach zwei Minuten ruhen?** Nicht bei Audio,
  Rundgang, Rallye, Schnitzeljagd oder gekaufter Spur. **Empfehlung:** ja, aber erst nach einer
  Messung am echten Handy, wie viel Akku es spart und wie lange die Ortung danach braucht.
- **J222 „Passwort ändern“ im Profil?** Heute muss man sich dafür abmelden und „Vergessen?“
  antippen. **Empfehlung:** ja.
- **J223 `fun_fact` ist als Name gesperrt,** weil „fact“ als eigenes Wort zählt. **Empfehlung:** so
  lassen.
- **J235 Wann warnt der Rallye-Planer, dass das Zeitlimit nicht reicht?** **Empfehlung, so gebaut:**
  wenn das langsamste Team seine letzte Station nicht mehr schafft.
- **J226 Text, wenn das Konto schon geschlossen, aber noch nicht ganz gelöscht ist (P79)?** Er steht
  im Entwurf PR #130. **Empfehlung:** so lassen.
- **J227 Mit dem Konto verschwinden auch alle Sperren gegen diese Person.** Wer sie blockiert
  hatte, sieht ihre namenlosen Geschichten wieder. **Empfehlung:** in Ordnung.
- **J228 Liest einmal in der Woche jemand die Geschichten gelöschter Konten auf Namen im Text
  durch?** **Empfehlung:** ja, das Löschen wartet nicht darauf.
- **J229 Die Seite zum Löschen verspricht, dass „jeder Verweis“ verschwindet.** Eine Kontonummer ohne
  Person bleibt an veröffentlichten Geschichten. **Empfehlung:** den Satz ändern, sobald Dairen D74
  und D78 beantwortet hat.
- **J247 Schnitzeljagd: lieber eine Station weniger, dafür öfter eine andere Route (E-725)?** Es
  betrifft nur Leute, die neu starten, ohne zu spielen. **Empfehlung, so gebaut:** nein, die volle
  Jagd geht vor.
- **J263 Soll die Überschrift einer Frage bei größter Schrift auf sehr kleinen Handys kleiner
  werden (P133)?** Sie füllt dort das Blatt, die Antworten sieht man erst nach dem Rollen.
  **Empfehlung:** nein, wer so große Schrift einstellt, braucht sie.
- **J260 Was zeigt „Station dazunehmen“ bei „Selbst planen“ (P133)?** Geschichten haben in der App
  keinen Ortsnamen, nur Titel und Anreißer, und der Titel verrät manchmal die Lösung.
  **Empfehlung:** Anreißer, Kategorie und Entfernung, den Titel nur bei „Ich leite nur“.

### J135 Zurückwischen auf dem iPhone bei Fakt, Rätsel und Geschichte des Tages
**Lage (P123):** Die drei Seiten schieben sich jetzt wie im Prototyp von unten herein. Das Wischen
vom linken Rand schließt sie auf dem iPhone deshalb nicht mehr, der Knopf bleibt.

**Entschieden (Janek, 26.12.2026), gebaut in P169:** Zurück geht überall auch per Wischen vom linken Rand. Die drei
Seiten kommen weiter von unten, auf iOS schließt sie ein Streifen am Rand. Die Seite läuft dabei nicht mit.

### J134 „Mehr aus einer Stadt“ schon vor der Antwort?
**Lage (P123):** Im Prototyp steht die Reihe auch vor der Antwort. Dann lässt sich die Frage des
Tages überspringen (P64).

**Empfehlung, so gebaut:** erst nach der Antwort.

### J133 Zahlen neben „Medaillen“ und „Rangliste“ im Profil?
**Lage (P123):** Der Prototyp zeigt „1 / 7“ und den eigenen Rang.

**Empfehlung:** Medaillen ja, Rang später, er braucht bei jedem Öffnen eine Abfrage. Noch nicht gebaut.

### J132 Was zählt „Erstellt“ im Pass?
**Lage (P123):** alle eigenen Geschichten oder nur veröffentlichte.

**Empfehlung, so gebaut:** alle, dann stimmt die Zahl mit „Meine Geschichten“ überein.

### J130 und J131 Blättern durch die ganze Stadt, Bild auf der Leseseite
**Empfehlung, so gebaut (P123):** beides wie im Prototyp. Bilder erscheinen, sobald der Server
welche liefert.

### J128 Ohne die Foto- und Suchbild-Rätsel starten?
**Lage (P122):** 17 Rätsel der Pipeline brauchen ein Foto oder eine Stelle im Bild. Dafür gibt es
in Datenbank und App noch nichts. Ohne sie haben 4 der 50 Fakten kein Rätsel.

**Empfehlung:** ja, ohne sie starten.

### J127 Fakten ohne Aufhänger veröffentlichen?
**Lage (P122):** Keiner der 50 Fakten hatte den Satz, der vor dem Einsammeln neugierig macht, und
ein veröffentlichter Fakt lässt sich nicht mehr ändern.

**Antwort (Janek, 23.12.2026):** erst die Aufhänger schreiben, in der Pipeline. Das Werkzeug liest
`HOOK` und `HOOK_EN` und lehnt die Freigabe ohne sie ab.

### J126 Dürfen Rätsel vor der Begehung erscheinen?
**Lage (P122):** Nach der Regel der Pipeline auf der Karte ja, in der Jagd nein. Die Datenbank kann
nur beides oder nichts.

**Empfehlung, so gebaut:** Fakten nach der Abnahme zeigen, Rätsel erst nach der Begehung.

### J125 Wohin mit „Stadt heute“ und „Wissen & Erfindungen“?
**Lage (P122):** Fünf fertige Fakten hatten eine Kategorie, die der Datenbank fehlte.

**Empfehlung, so gebaut:** „Stadt heute“ ist die elfte Kategorie, „Wissen & Erfindungen“ läuft
unter Geschichte.

### J124 Auch in Rechtstexten und Store-Eintrag „Coins“?
**Antwort (Janek, 23.12.2026, mit J113):** überall „Coins“. In `docs/legal/` und
`docs/store/` geändert (P120), vor der rechtlichen Prüfung.

### J123 Darf ein verworfener Text noch einmal an den Server gehen?
**Lage (P118, E-345):** Bricht beim ersten Abschicken die Verbindung ab, weiß die App nicht,
ob der Text beim Server liegt. Beginnst du danach etwas Neues, fragt sie mit demselben
Text nach und zieht ihn gleich zurück. War er nie angekommen, geht er dafür einmal hin.
Die Redaktion bekommt ihn nicht zu sehen.

**Empfehlung, so gebaut:** ja. Abschicken wolltest du ihn ohnehin, und sonst bliebe
womöglich ein vergessener Entwurf liegen.

### J122 Auch Medaillenrahmen, Kleidung und Titel ohne Netz zeigen?
**Lage (P117):** Ohne Netz zeigt das Profil jetzt die letzten Zahlen. Rahmen, gekaufte
Kleidung und Titel fehlen dort noch, bis wieder Netz da ist.

**Empfehlung:** ja, zusammen mit den Fakten für unterwegs (E-142). Einzeln lohnt es kaum.

### J121 Welche Seite öffnet sich nach dem Bestätigen der E-Mail?
**Lage (P117):** Der Link in der Mail endet auf der Adresse, die Dairen im Projekt einträgt.
Eine passende Seite gibt es noch nicht.

**Empfehlung:** eine kleine Seite auf fact-guide.com, deutsch und englisch: „Deine E-Mail ist
bestätigt, melde dich jetzt in der App an.“ Sie sollte auch den abgelaufenen Link erklären.

### J119 Soll der Satz beim Sammeln ohne Netz auch die Erfahrungspunkte nennen?
**Lage (P117):** Ohne Netz gibt es weder Coins noch Erfahrungspunkte. Der Satz nennt nur die
Coins.

**Empfehlung, so gebaut:** nein, er soll im Gehen lesbar bleiben.

### J118 Sagen, warum der eigene Name fehlt?
**Lage (P116, E-313):** Steht ein Benutzername inzwischen auf der Verbotsliste, zeigt die
Geschichte „Ohne Namen“, obwohl der Schalter an ist. Einen Grund nennt die App nicht.

**Empfehlung, so gebaut (P118):** ein Satz dazu, „Dein Benutzername ist nicht mehr erlaubt,
deshalb steht er hier nicht.“ Englisch: „Your username is no longer allowed, so it isn’t shown here.“

### J117 Soll eine Geschichte warten, wenn die Städteliste nicht lädt?
**Lage (P116, E-279):** Ohne die Liste weiß die App nicht, in welcher Stadt der Ort liegt.
Früher schickte sie die Geschichte dann ohne Stadt ab, und niemand konnte sie freigeben.

**Empfehlung, so gebaut:** ja, sie bleibt als Entwurf liegen, bis der Server die Stadt
selbst bestimmt (D36).

### J116 Zurück-Taste auf Reisebuch, Spielen und Profil?
**Lage (P115):** Auf Android schließt sie dort die App. Viele Apps gehen erst zum ersten
Tab.

**Empfehlung, so gebaut (P117):** erst zur Karte, beim nächsten Mal aus der App.

### J115 Hinweis beim Sammeln ohne Netz?
**Lage (P115, E-336):** Coins gibt es nur für Funde mit Netz, sonst ließe sich der Standort
fälschen. Die Karte verspricht sie trotzdem.

**Empfehlung, so gebaut (P117):** „Ohne Netz kommt der Fund ins Reisebuch, Coins gibt es
dafür nicht.“ Englisch: „Without a connection, this goes into your travel book, but earns
no coins.“

### J114 Kachel „Seit“ auf dem Buchdeckel?
**Lage (P115, E-335):** Sie zeigt immer einen Strich, weil die App das Datum nicht kennt.

**Empfehlung, so gebaut (P118):** weglassen, bis es ein Datum gibt.

### J113 „Coins“ oder „Münzen“?
**Lage (P115):** Auf Deutsch steht beides in der App, beim Rätsel sogar auf einer Seite.
Den Satz „Tipp anzeigen (−3 Münzen Belohnung)“ hast du so freigegeben. Auch die Meldungen
nach dem Sammeln sagen „Münzen“ (E-339). In P117 heißt dieselbe Frage J120.

**Empfehlung:** überall „Coins“, so heißen sie im Kiosk und auf der Karte.

**Antwort (Janek, 23.12.2026):** ja, überall „Coins“. Gebaut (P120).

### J112 Knopf „Mail noch einmal senden“?
**Lage (P115, E-331):** Geht die Bestätigungsmail verloren, kommt niemand ins Konto.

**Empfehlung, so gebaut (P117):** ja, auf der Anmeldung unter „Bitte bestätige zuerst
deine E-Mail“, mit einer Minute Sperre.

### J111 Eigene Texte für die Mails?
**Lage (P115):** Bestätigung und neues Passwort kommen auf Englisch und im Aussehen von
Supabase.

**Empfehlung, so gebaut (P117):** eigene Vorlagen, deutsch und englisch in einer Mail,
denn Supabase kennt je Zweck nur eine. Eintragen muss sie Dairen im Projekt.

### J110 Ab wann lädt die App nur noch die gewählte Stadt?
**Lage (P114, E-324):** Heute lädt die App beim Start die Fakten aller Städte. Bei 10.000
Fakten wären das rund 50 MB, bevor sie für die Übertragung verkleinert werden. Unterwegs
im Mobilnetz ist das zu viel. Reisebuch und Stadtübersicht rechnen aber mit allen
Städten, sie müssten umgebaut werden.

**Empfehlung:** Für den Start mit München so lassen. Umbauen, bevor es 5000 Fakten sind,
als eigenes Paket.

### J109 Fakten anders nachladen, bevor es viele werden?
**Lage (P113, E-322):** Die App lädt Fakten seitenweise und zählt dabei jedes Mal von vorn.
Bei ein paar tausend Fakten wird das zu langsam, Gäste bekämen dann eine Fehlermeldung.

**Empfehlung, so gebaut (P114, 23.12.2026):** ja. Zu sehen ist davon nichts.

### J108 Darf die App sagen, dass es zu einer Adresse schon ein Konto gibt?
**Lage (P113, E-321):** Wer sich mit einer schon benutzten Adresse registriert, bekam
bisher „Bestätige deine Mail“ zu sehen, und es kam nie eine. Jetzt sagt die App, dass es
das Konto schon gibt. Damit kann jemand allerdings ausprobieren, ob eine fremde Adresse
bei FACT ist. Aus der Antwort des Servers ließ sich das schon vorher ablesen.

**Empfehlung, so gebaut:** ja. Sonst kommt niemand weiter, der sein Konto vergessen hat.

### J107 Eine Geschichte während der Prüfung zurückziehen?
**Lage (P111, E-314):** Ist eine Geschichte abgeschickt, lässt sie sich in der App erst
wieder ändern, wenn die Redaktion entschieden hat. Der Server könnte sie vorher
zurückgeben.

**Empfehlung:** Für den Start reicht eine Mail an support@. Den Knopf baue ich, wenn
jemand danach fragt.

### J106 Hinweis zum Blockieren am Namensschalter
**Lage (P111):** „Blockiert dich jemand an dieser Geschichte, verschwinden für diese Person
auch deine Geschichten ohne Namen. Daran kann sie merken, von wem die sind.“ Das macht
die Karte länger, ist aber die Wahrheit.

**Empfehlung, so gebaut:** behalten. Er steht im Creator erst da, wenn der Schalter an ist.

### J105 Wortlaut zu Name und Münzen
**Lage (P111):** „Mit meinem Namen“, „Erzählt von anna_9“, englisch „Show my name“, „Told
by anna_9“. Dazu „50 Münzen, wenn jemand aus der Redaktion deine Geschichte freigibt. Für
selbst freigegebene gibt es keine.“

Seit P112 gibt es zwei seltene Hinweise nach einer abgebrochenen Verbindung: „Deine
Geschichte kam zurück“ mit der Nachricht der Redaktion und „Dein geänderter Text liegt
noch hier. Wenn du ihn behalten willst, kopiere ihn jetzt. Danach ist er weg.“

**Empfehlung, so gebaut:** so lassen.

### J266 Wortlaut im Rundgang
**Lage (P133 S3):** Zwei neue Sätze: „Hier kennst du schon fast alles.“, wenn ringsum kaum neue
Geschichten liegen, und „Drei Stopps bleiben mindestens.“ beim Streichen.
**Empfehlung, so gebaut:** beide so lassen.

### J274 bis J277 Redaktion (P141)
- **J274 Darf jemand die eigene Geschichte freigeben?** Der Server erlaubt es, samt Coins.
  **Empfehlung, so gebaut:** ja, mit Warnung, solange ihr zu zweit seid.
- **J275 Zum Übersetzen geht der Text in eine fremde Übersetzer-App.** **Empfehlung:** zulassen und
  Geschichten mit Telefonnummern oder vollen Namen vorher zurückgeben. Die Seite weist darauf hin.
- **J276 Mit Vorlesehilfe 30 statt 10 Sekunden zum Rückgängigmachen?** **Empfehlung, so gebaut:** ja.
- **J277 Passen die sechs fertigen Sätze zum Zurückgeben?** **Empfehlung:** so lassen und nach den
  ersten echten Geschichten nachschärfen.

### J278 und J279 Fotos (P127)
- **J278 Soll der Foto-Wähler von Android auch vor Android 16 kommen?** Sonst öffnet sich dort die
  Dateiauswahl, die weniger schön ist. Dafür werden zwei Pakete direkt eingetragen, die schon im Bau
  stecken (`image_picker_android`, `image_picker_platform_interface`). **Empfehlung:** ja.
- **J279 Soll beim Überarbeiten einer zurückgegebenen Geschichte das alte Foto mitkommen?** Heute wählt
  man es neu. **Empfehlung:** ja, sobald der Server steht.

### J284 bis J286 Fotos in der Redaktion (P127, F11)
Janek, 24.12.2026: Eingereichte Geschichten prüft später eher ein Agent als ein Mensch (E14). Alle drei
Regeln gelten für ihn genauso.
- **J284 Eine Geschichte geht zurück, das Foto gefällt aber schon. Gleich freigeben?** **Empfehlung, so
  gebaut:** nein, es wartet auf die neue Fassung. Nur ein Nein geht sofort mit.
- **J285 Darf eine Geschichte auf die Karte, während ihr Foto noch wartet?** **Empfehlung, so gebaut:**
  ja, mit „Foto später“.
- **J286 Die Redaktion schreibt die Bildbeschreibung selbst, Deutsch und Englisch?** **Empfehlung, so
  gebaut:** ja, ein Satz je Sprache.

### J287 bis J289 Das Foto in der Geschichte (P127, F14)
- **J287 Fähnchen zum Melden auf dem Foto oder unten bei „Geschichte melden“?** **Empfehlung, so
  gebaut:** auf dem Foto, dann ist klar, was gemeint ist.
- **J288 Foto antippen und ganz ansehen?** Hochkant sieht man sonst nur einen Ausschnitt.
  **Empfehlung, so gebaut:** vorerst nein.
- **J289 Nutzerfoto auch im Reisebuch?** **Empfehlung, so gebaut:** vorerst nein.

### J290 Bleiben die Länderflaggen an den Stadtkugeln Emojis (P140)?
**Empfehlung, so gelassen:** ja. Eine Flagge steht für ein Land und ist kein Symbol.

### J311 bis J313 Kleinigkeiten aus dem Test am Emulator (P145)
- **J311 Zeichen der Kategorie auch beim Einrichten des Rundgangs?** Dort stehen farbige Punkte,
  unterwegs die Zeichen. **Empfehlung:** überall Zeichen, Punkte nur bei der Themenwahl.
- **J312 Wie heißt das Ende einer Jagd ohne gelöstes Rätsel?** **Empfehlung:** „Schnitzeljagd
  beendet“, und „geschafft!“ erst ab einem gelösten Rätsel.
- **J313 Glasleiste schimmert unter roten Karten leicht rosa, so lassen?** **Empfehlung:** ja, sie
  bleibt gut lesbar.

### J309 und J310 Neue Store-Bilder (E-822)
- **J309 Das vierte Tablet-Bild heißt „Jeden Morgen eine neue Geschichte.“ Passt der Titel?**
  **Empfehlung, so gebaut:** ja, der Satz steht so ähnlich schon in der App.
- **J310 Ersetzen die fünf hellen Bilder die acht alten ohne Text?** Google nimmt höchstens acht je
  Sprache. **Empfehlung:** ja, sobald J98 (Städte im Regal) entschieden und die Karte neu
  aufgenommen ist. Die Feature-Grafik dann gleich mit.

### J303 und J304 Zeichen in Rundgang und Rallye (P140, Teil 4)
- **J303 Tragen alle Startorte des Rundgangs dieselbe Nadel?** **Empfehlung, so gebaut:** ja. Die Liste
  bleibt ruhig, der Name sagt, was es ist, und neue Städte brauchen keine Zuordnung.
- **J304 „Gegeneinander in 2 Teams“ zeigt zwei Fahnen statt gekreuzter Schwerter. Passt das?**
  **Empfehlung, so gebaut:** ja, das passt besser zu Familien.

### J300 bis J302 Tablets (P143)
- **J300 Soll es eine eigene iPad-Fassung geben?** Heute läuft auf dem iPad die iPhone-Fassung im kleinen
  Fenster. Nach der Veröffentlichung lässt sich eine iPad-Fassung nicht zurücknehmen, und Apple will
  dann eigene Bilder. **Empfehlung, so gebaut:** noch nicht. Erst auf einem echten iPad ansehen, dann
  mit einem Update einschalten.
- **J301 Dürfen sich Android-Tablets ins Querformat drehen?** **Empfehlung, so gebaut:** ja. Handys
  bleiben hochkant.
- **J302 Eigene Tablet-Bilder für Google Play, 7 und 10 Zoll?** Sie sind freiwillig, ohne sie wirbt Play
  auf Tablets schlechter für die App. **Empfehlung:** ja, vor dem Start. Noch nicht gemacht.

### J296 und J297 Zeichen in der Jagd (P140, Teil 2)
- **J296 Leicht, mittel, schwer sind Hügel, zwei Berge und ein Gipfel mit Fahne. Passt das?**
  **Empfehlung, so gebaut:** ja, man sieht sofort, dass es schwerer wird.
- **J297 Die Themen der Jagd sehen aus wie die Ballons auf der Karte. So lassen?** **Empfehlung, so
  gebaut:** ja, dann lernt man jedes Zeichen nur einmal.

### J298 und J299 Level und Waren in eigenen Zeichen (P140, Teil 3)
- **J298 Die zehn Level sind eine wachsende Stadt, vom Zelt bis zur Burg. Passt das?** **Empfehlung, so
  gebaut:** ja, man sieht ohne Lesen, wer weiter ist.
- **J299 Im Kiosk zeigt jede Ware sich selbst in ihrer Farbe. Passt das?** **Empfehlung, so gebaut:** ja.

### J330 bis J335 Eigene Fragen in der Rallye (P126, R15)
Alle nach der Empfehlung gebaut, bis auf J335.
- **J330 Wie streng prüfen wir Wort-Antworten auf eigene Fragen?** **Empfehlung:** großzügig. Artikel,
  Akzente und „ue“ für „ü“ sind egal, ab fünf Buchstaben zählt ein Vertipper nicht, Ziffern müssen stimmen.
  Wer eine Rallye plant, tippt nur eine Schreibweise.
- **J331 Wer liest die Nachricht nach einer Station?** **Empfehlung:** jedes Team, das dort fertig ist, auch
  nach einer falschen Antwort. Sie führt oft zum nächsten Ort.
- **J332 Sehen alle nach dem Ende die Lösungen eigener Fragen?** **Empfehlung:** ja, darüber redet man danach.
  Lösungen von FACT bleiben verborgen.
- **J333 Sollen eigene Fragen durch den Wortfilter?** **Empfehlung:** nein, solange nur Eingeladene sie sehen.
  Man kann sie melden. Werden Rallyes öffentlich, kommen Filter und Prüfung dazu.
- **J334 Wer darf den Weg einer schnellen Runde speichern?** **Empfehlung:** alle mit Konto, die dabei waren.
- **J335 Soll eine zweite Leitung die Lösungen schon während der Rallye sehen?** **Empfehlung:** ja, wenn sie in
  keinem Team ist. Noch nicht gebaut, der Server muss sie dafür mitschicken. Heute sieht sie sie erst am Ende.

### J387 Wie heißen die kleinen Orte in der App? (E17, P160)
Erfundene Testleser lehnen „Notiz“ ab (7 von 9), es klingt für sie nach selbst Geschriebenem. Vorschlag aus der
Runde: „Ortsinfo“. **Empfehlung:** Ortsinfo.

### J388 Meldet sich FACT auch ohne „Losspazieren“? (P147)
**Empfehlung:** zum Start nur nach „Losspazieren“ und auf einer Tour. Später eine zweite Stufe zum Einschalten,
angeboten mit einer Nachfrage.

### J389 „Dein Tag“ als Zeitachse: Was wird vom Standort gespeichert? (P161)
Du willst durch mehrere Tage wischen und vorbeigekommene Geschichten nachträglich öffnen. Damit speichert die App,
wo jemand war. Das sind neue sensible Daten, **vor dem Bau braucht es deine Entscheidung.** **Empfehlung:** nur auf
dem Gerät, ohne aufgezeichneten Weg, nachträglich einsammeln nur, wo die App den Nutzer vor Ort gesehen hat. Dein
Wunsch „ohne Grenze bis Mitternacht“ weicht von E15 ab, das müsste auch am Server so gelten (Dairen).

### J390 Aufbau: „Karte zuerst“, „Zwei Reiter“ oder „Eine Seite mit Kartenknopf“? (P161, P164)
**Entschieden am 27.12.2026 abends: Zwei Reiter (E20).** Janek hat „Karte zuerst“ durchgeklickt und verworfen.
Die Empfehlung unten war falsch begründet: Die erfundenen Nutzer sahen Standbilder und konnten das Zusammenspiel
von Blatt und Karte nicht beurteilen, an dem es dann hakte.
Drei Aufbauten sind als Skizze durchspielbar. Zwölf erfundene Nutzer am 27.12.: Karte zuerst 8 erste Plätze,
Zwei Reiter 3, Kartenknopf 1 (8 wollen ihn nicht); Stichwahl 8 zu 4 für Karte zuerst. Am 26.12. stand es noch
7 zu 2 für Zwei Reiter, damals war Karte zuerst kaum bebildert. Der Vorsprung ist weich: Wer einen Aufbau zuerst
sah, wählte ihn meist, und niemand hat wirklich am Blatt gezogen. Im Code hat die App heute schon genau die drei
Reiter von „Karte zuerst“, das Risiko liegt in den Gesten von Blatt und Karte.
**Empfehlung (geändert):** Karte zuerst, als erster Bauschritt nur das Blatt über der echten Karte zum Ausprobieren
am Handy. Trägt es nicht, Zwei Reiter. Die Seiten dahinter sind in beiden Aufbauten dieselben.

### J394 Karte zuerst: Blatthöhe beim Öffnen, Schnellwahl, was oben steht (P164)
**Empfehlung:** Blatt beim Öffnen als schmaler Streifen, zu Hause wie unterwegs. Keine vier Knöpfe unter der
Suche. Die Geschichte des Tages als schmaler Streifen, damit Touren ohne Wischen zu sehen sind („Touren erst nach
zweimal Wischen“ war die häufigste Stolperstelle).

### J395 Touren: nach Zeit wählen, großer Knopf am Pin, „Tour beenden“ (P164)
Aus dem Test. **Empfehlung:** Wahl nach Zeit über den Touren (beliebteste Idee der Nutzer), „Geschichte lesen“
als großer Knopf am Pin, „Tour beenden“ als ausgeschriebener Knopf mit Rückfrage.

### J396 Freigaben für Meldungen und Ton (P164)
Das Paket für lokale Meldungen und die Pakete für Ton bei gesperrtem Handy sind nicht freigegeben. Standort bei
gesperrtem Handy ist zusätzlich Dairens Entscheidung. **Empfehlung:** Meldungen freigeben, Ton als Vorschlag an
Dairen.

Testwerte zu den älteren Fragen (zwölf erfundene Nutzer, 27.12.): Wort am kleinen Ort (J387) „Am Weg“ 5,
„Kurz erklärt“ 3, „Ortsinfo“ 3, „Notiz“ 1. Meldungen (J388) nur auf Tour und nach „Losspazieren“ 10, die Nachfrage
„auch ohne Start“ würden 11 verneinen. „Dein Tag“ (J389) nur der letzte Ausflug 9, Zeitachse 3; beim Standort war
niemandem einfach wohl. Alle Fragen stehen mit Bildern auf der Entscheidungsseite (P164).

### J397 Rätsel und Spiele in Entdecken? (P165, Janek am 27.12. abends)
Janek hört von vielen, dass sie die Rätsel und Quizze mögen, und will sie auf der Startseite sehen. Seit E-1020
liegt „Spielen“ hinter dem Schalter `play` und ist ab Werk aus. Zur Wahl: eine Reihe „Rätsel und Spiele“ in
Entdecken (Eingang zu Schnitzeljagd, Rallye, Rätsel am Ort), der Reiter „Spielen“ wie vor P157, oder zum Start
nichts davon. **Empfehlung:** die Reihe, kein eigener Reiter. Die Reihe zeigt sich erst, wenn es zu einer Stadt
wirklich etwas zu spielen gibt. Das Quiz gibt es schon: Die Geschichte des Tages beginnt mit einer Ratefrage und
führt danach durch weitere (P22). Janek kannte es nicht mehr als Quiz, weil vorn ein Titel steht. **Empfehlung:**
die Frage vorn zeigen („Rate mal“). Die neue Pipeline muss je Geschichte eine Ratefrage liefern, sonst ist der Feed leer.
**Entschieden (29.12.2026, Janek, E22, E23):** Die Reihe bleibt, dazu kommt „Nur Rätsel“. Rallye und Schnitzeljagd
erst in Version 2. Ob es zusätzlich einen Reiter „Spiele“ gibt, steht in J406.

### J398 Startseite: Was wechselt, was bleibt? (P165)
Janek will beides: Bei jedem Öffnen etwas, das man noch nie gesehen hat, und trotzdem dort weitermachen können,
wo man war. **Empfehlung:** Die Plätze bleiben fest, der Inhalt wechselt.
- Neu gemischt wird nach 30 Minuten Pause, an einem neuen Tag oder von Hand. Kurz zu und wieder auf ändert nichts.
- Ganz oben beim ersten Öffnen am Tag die Geschichte des Tages, danach je Mischung eine ungelesene Geschichte.
- Angefangenes steht als Reihe „Weiter“ direkt darunter und mischt nicht mit.
- Medaillen, Rangliste, „Dein Tag“, „Damals und heute“, Einladungen: ein einziger Platz, höchstens eine Karte,
  nur mit Anlass.
- Unten geht die Seite mit ungelesenen Geschichten weiter.
Ohne Testwerte, die erfundenen Nutzer haben diese Fragen nicht gesehen.

### J400 Hören: eines oder zwei? (P162, Janek am 27.12. abends)
Janek findet „Audio-Guide“ und „Hör-Tour“ nicht unterscheidbar und fragt, ob es überhaupt zwei Dinge braucht. Die
Trennung aus E18 (allgemeines Stück zum Thema, eigenes Stück je Halt) war Claudes Vorschlag. **Empfehlung:** nur
noch die Tour, mit zwei Arten sie zu nutzen. „Anhören“ spielt sie am Stück, egal wo. „Tour starten“ geht sie ab,
Halt für Halt, der nächste Halt bleibt zu. Derselbe Ton, einmal erzeugt. Verloren geht das freie Stück ohne feste
Orte. Dazu offen: die Namen der beiden Stimmen (in allen Städten dieselben, „Vroni“ ist zu münchnerisch) und eine
Begrüßung von einem Satz am Anfang jeder Tour. Noch ist kein Ton erzeugt, die Entscheidung kostet jetzt nichts.
**Entschieden (29.12.2026, Janek, E23):** Es bleiben zwei, sie heißen „Einführung“ und „Tour“. Lena und Max stellen
sich am Anfang einer Tour mit einem Satz vor.

### J401 Meldungen, ohne dass man etwas gestartet hat (P150, P151)
Janek fürchtet, dass viele „Losspazieren“ nie drücken und FACT dann den ganzen Tag stumm bleibt. Er hat recht, es
ist die Kernfunktion. „Immer, ohne Nachfrage“ geht technisch nicht: Für die Meldung bei geschlossener App braucht
es den Standort „immer“, und diese Frage stellt das Handy selbst, getrennt von der Erlaubnis für Meldungen.
**Empfehlung:** Stufe 1 wie entschieden (auf Tour und nach Losspazieren). Stufe 2 so früh wie möglich: direkt nach
dem ersten Losspazieren ein eigener Bildschirm, dann die Frage des Handys. Stufe 2 braucht Janeks Ja zum Brief an
Google, Dairens Zustimmung zum Standort bei geschlossener App und die Freigabe der Pakete (J396).
**Entschieden (29.12.2026, Janek, E23):** Nach dem ersten „Losspazieren“ fragen. Der Brief an Google wird neu
geschrieben und erst nach seinem Ja verschickt. Offen: Dairens Zustimmung.

### J402 Entdecken, Schritt 1: was beim Bau entschieden wurde (P167)
Der Reiter steht hinter dem Schalter `discover`. Diese Punkte hat der Bau nach Empfehlung gesetzt, Janek kann
jeden ändern: (1) Nach der Stadtwahl in „Entdecken“ wechselt die App zur Karte, weil die Wahl die Karte
bewegt. (2) Von Hand neu mischen heißt: die Seite von oben ziehen, einen sichtbaren Knopf gibt es nicht.
(3) Die 30 Minuten zählen, seit die Seite zuletzt zu sehen war, auch auf einem anderen Reiter. (4) Die Stufen
der Dauerwahl sind bis 60 Minuten, bis 120 Minuten und darüber. (5) Der Reiter heißt auf Englisch „Discover“.
(6) Alle neuen Wortlaute sind vorläufig, auf Deutsch und Englisch. **Empfehlung:** so lassen bis zur Ansicht am
Gerät. Offen für Schritt 2: Der Beispielinhalt beachtet die Stadt nicht, und die Beispielkarte der Bühne öffnet
die echte Geschichte des Tages, die anders heißt.

### J403 Entdecken, Schritt 2: was beim Bau entschieden wurde (P168)
Nach Empfehlung gesetzt, Janek kann jeden Punkt ändern: (1) Auf der Tourseite stehen die Halte als Namen, nicht
antippbar, mit der Zeile „Jede Geschichte geht am Ort auf.“ (2) Einen Knopf „Tour starten“ gibt es erst, wenn die
App eine fertige Tour gehen kann (P170). (3) Oben steht das Bild. Eine Karte mit der Linie kommt, wenn es echte
Halte mit Koordinaten gibt. (4) Die Tür am Ende heißt „Weiterstöbern“, darunter „Geschichten und Rätsel aus allen
Städten“. (5) Ein Tipp auf eine andere Stadt bewegt die Karte dorthin, wie in der Stadtübersicht. Eine eigene
Stadtseite gibt es nicht. (6) Der Abschnitt zum Anhören fehlt, weil es noch keinen Ton gibt. (7) Kacheln
zeigen ein Bild, ohne Nachweis auf der Kachel: Er steht auf der Seite dahinter und unter „Bildnachweise“ im
Profil. Fehlt nur einem Eintrag der Reihe das Bild, steht dort ein brauner Verlauf. **Empfehlung:** so lassen bis
zur Ansicht am Gerät.

### J404 Fertige Tour: der geschlossene nächste Halt (P170)
Festgelegt ist: In einer laufenden Tour bleibt der nächste Halt zu, bis man da ist (E20). Fünf Dinge daran sind noch
Annahmen: (1) Unter dem geschlossenen Halt steht klein „Trotzdem lesen“, damit schlechter Empfang niemanden
aussperrt. Das sammelt nichts ein. (2) Geschlossen heißt: Bild, Nummer und Kategorie sind zu sehen, Titel und Text
nicht. (3) Es gilt nur für fertige Touren. Beim selbst geplanten Rundgang bleibt alles lesbar wie heute, denn dort
sucht man sich die Halte nach ihren Geschichten aus. (4) Wer einen Halt auslässt, darf ihn lesen. (5) Während einer
Runde mit Freunden fehlt der Startknopf, denn die Runde lässt sich von dort nicht beenden. **Empfehlung, so
gebaut:** so lassen, bis die erste echte Tour am Ort ausprobiert ist.
**Entschieden (29.12.2026, Janek, E22, E23):** „Trotzdem lesen“ bleibt. Neu: Vor der Tour zeigt jeder Halt eine
kurze Auskunft zum Ort, damit man planen kann. Die besondere Geschichte kommt erst vor Ort.

### J406 Reiter „Spiele“ und das Rätsel der Woche (P173, P175)
Mit „Karte zuerst“ hat die Leiste nur noch drei Punkte. Janek fragt, ob jetzt schon ein Reiter „Spiele“ dazukommt,
zum Start nur mit Rätseln und Städtequiz. **Empfehlung:** ja, sichtbar erst, wenn München genug Fragen hat. Die
Reihe in Entdecken bleibt als Tür. Zweite Frage: Beim Rätsel der Woche war er unsicher und mag Bilder, „Wo ist
das?“ mit Ausschnitt oder historischem Foto. **Empfehlung:** genau das, sobald genug Bilder mit geklärten Rechten
da sind, bis dahin reicht die Frage des Tages. Beides entscheidet er an der Skizze aus P173.
**Entschieden (29.12.2026, Janek, E24):** Der Reiter kommt und heißt „Spielen“. Das Rätsel
der Woche entfällt (E25), im Reiter kommt einfach ein Rätsel nach dem anderen.

### J407 Was oben auf der Karte bleibt, wenn „Karte zuerst“ gilt (P173)
Heute stehen dort Coins, Level, Stadtname und Kompass, die Skizze zeigt nur das Suchfeld. **Empfehlung:** Das
Suchfeld ersetzt den Stadtnamen. Coins und Level ziehen ins Profil, denn Coins sollen leise sein, und beim
Einsammeln sieht man sie weiterhin. Der Kompass erscheint nur, wenn die Karte gedreht ist. Die untere Karte
„Nächste Geschichte“ entfällt, das Blatt ersetzt sie. „Von oben ziehen mischt neu“ geht mit dem Blatt nicht mehr,
weil dieselbe Bewegung es schließt; stattdessen mischt jedes Öffnen neu, wie am 27.12. beschlossen. Entscheidet
Janek mit der Skizze, betrifft erst Schritt S8.
**Teils entschieden (29.12.2026, Janek):** Der Knopf für die eigene Position bleibt immer zu sehen, nicht nur bei
gedrehter Karte. Coins und Level im Profil sind noch offen.

### J408 „Karte“ antippen, während eine Tour oder ein Spaziergang läuft (P173)
Ein Tipp auf „Karte“ klappt Entdecken halb auf (E24). Während einer Tour würde das den Weg verdecken.
**Empfehlung, so in der Probe:** Solange eine Tour oder ein Spaziergang läuft, bleibt das Blatt klein.
**So gebaut (P173 S6),** Janek kann es ändern.

### J409 Geschichten, deren genaue Stelle niemand kennt (Kartenpunkte)
Bei manchen Münchner Geschichten ist nur die Gegend überliefert: eine Straße, eine Siedlung, die Festwiese. Ein Punkt
auf der Karte behauptet aber „genau hier“. **Möglichkeiten:** (1) Ungefährer Punkt, und die Geschichte sagt „hier in
der Gegend“. Die Meldung beim Vorbeigehen kommt dann in einem größeren Umkreis. (2) Kein Punkt, die Geschichte steht
nur in Entdecken. (3) Weglassen. **Empfehlung:** 1, aber nur, wenn die Geschichte nichts zeigt, das man vor sich sehen
müsste. Punkte, deren Stelle strittig ist, bleiben bis zur Klärung ohne Meldung.

### J410 Suche und eigene Tour: vier Regeln (P174)
Alles davon wird erst mit dem Suchfeld sichtbar, Janek entscheidet es am besten dort. (1) Dürfen Geschichten mit Titel in
der Suche stehen? Die Startsuche des Rundgangs verbirgt sie (E-378), E22 will jede Geschichte wählbar. **Empfehlung:** ja,
der Ort groß, der Titel klein darunter; geschlossene Halte einer fertigen Tour bleiben ohne Titel. (2) Halte in zwei
Städten? **Empfehlung:** still eine Tour je Gegend, die Meldung nennt sie. (3) Rundweg oder Strecke? **Empfehlung:** vom
ersten zum letzten Halt. (4) Darf schon Gesammeltes hinein, und reicht ein Halt? **Empfehlung:** beides ja, Coins gibt es
dafür nicht noch einmal.

### J405 „Entdecken“, wenn echter Inhalt fehlt (P171)
Sechs Annahmen, bis die ersten Geschichten in der Datenbank stehen: (1) Hat eine Stadt keine Geschichten oder sind
alle eingesammelt, verschwindet „Zum Reinlesen“. Beispiele aus einer anderen Stadt erscheinen dort nicht. (2) Ist die
Geschichte des Tages geladen, fällt die Karte „Ratefrage“ auf der Bühne weg, denn beide führten auf dieselbe
Geschichte. (3) Titel in „Zum Reinlesen“ enden nach drei Zeilen. (4) Vor dem Start der App müssen die
Beispieltouren, Themen und Viertel raus, wenn es bis dahin keine echten gibt. (5) Der Bildnachweis eines Faktbilds
steht erst in der Geschichte, nicht auf der kleinen Kachel. (6) Ohne Netz fehlen Städte, Geschichten und die Karte
des Tages, dafür steht dort „Nochmal versuchen“ (P172). Beispieltouren und Themen bleiben stehen. **Empfehlung, so gebaut:** so lassen; Punkt 4 gehört
auf die Liste vor dem Start.

### J399 Persönlicher Stadtführer, der live erzeugt wird? (P166, Backlog)
Janeks Idee: eine eigene Route bauen, auf Start drücken, und ein Sprachmodell erzählt aus unseren Fakten, mit
erzeugter Stimme, für jeden Nutzer neu. Das widerspricht der Festlegung vom 25.12. („keine live erzeugten Texte“)
und kostet je Nutzung Geld. Beides entscheidet Janek, wenn das Paket an der Reihe ist. Der Schlüssel für ein
Sprachmodell gehört auf den Server, das ist zusätzlich Dairens Entscheidung.

### J391 Hör-Tour am Halt: eine Zeile zum Thema vor dem Hören? (E18, P162)
Ohne Pointe. **Empfehlung:** ja.

### J392 Kleine Orte für Deutschland: wie viel Wochennutzung je Woche? (E19, P163)
Gemessen rund 2 Punkte je 1.500 Artikel, Deutschland hat rund 137.000 Artikel. Zur Wahl stehen bis 10 Punkte je
Woche (etwa vier Monate), bis 20 (etwa zwei) oder nur, was am Ende der Woche übrig ist. **Empfehlung:** bis 10
Punkte je Woche, zuerst Münchner Umland und Bayern, damit die Arbeit an der App Vorrang behält.
**Bis zu deiner Antwort läuft keine weitere Tranche.**
**Entschieden (29.12.2026, Janek, E23):** Pause, bis München geschrieben ist. Danach 30 % je Woche, zuerst das
Umland und Bayern.

### J393 Positionen der kleinen Orte: reicht Wikidata? (E19)
Am 24.12. wurde festgelegt, dass Positionen nie allein aus Wikipedia kommen. Die kleinen Orte nehmen ihre
Koordinate aus Wikidata. **Reicht das für diese einfache Stufe?** **Empfehlung:** ja, mit Kennzeichnung der Quelle.

### J384 Kleine Orte: die Täterorte (E17, P158)
52 Orte sind als Täterort markiert, bewusst weit gefasst. **Sollen sie auf die Karte, und wenn ja alle oder nur
die mit Gedenkort am selben Platz?** **Empfehlung:** zeigen, nüchtern, aber erst nachdem du die Liste gesehen hast.

### J385 Entdecken: wohin mit „Andere Städte“? (P161)
Als Reihe auf der Seite „Entdecken“ oder im Menü hinter dem Stadtnamen? Fünf von neun Teststimmen wollen sie
ins Menü. **Empfehlung:** ins Menü, als Reihe nur, wenn eine neue Stadt dazukommt.

### J386 Audio: allgemeine Guides und Umfang zum Start (E18, P162)
Soll es allgemeine Audio-Guides neben den Hör-Touren geben, und zum Start Hör-Touren nur für die drei bis fünf
stärksten Touren? **Empfehlung:** ja zu beidem.

### J383 Ohne „Spielen“: was noch von Rätseln spricht (P157)
„Spielen“ ist aus (E16). Vier Stellen passen dazu noch nicht:
- **Drei Texte nennen Rätsel oder Jagd:** `map.coinsWithAccount` verspricht Coins „für gelöste Rätsel“,
  `ranking.pointsNote` zählt Rätsel mit, `editorial.quality.title` heißt „Rundgang und Jagd“.
  **Empfehlung:** für Version 1 ohne Rätsel formulieren, Wortlaut in Deutsch und Englisch von dir.
- **Die Medaille „Rätselfuchs“ ist ohne Rätsel nicht zu bekommen,** steht im Profil aber weiter in der Liste.
  **Empfehlung:** in Version 1 ausblenden, in Version 2 kommt sie zurück.
- **Die Geschichte des Tages stellt weiter eine Quizfrage,** und in ihrem Kopf steht „Rätselstadt“.
  **Empfehlung:** bleibt, sie gehört nicht zum Bereich „Spielen“. Das Wort „Rätselstadt“ prüfen.
- **Die Store-Unterlagen bewerben Rätsel und Schnitzeljagd** (`docs/store/`, Bilder 04 und 05, das
  Prüferpaket). **Empfehlung:** vor dem Einreichen neu fassen, zusammen mit der Seite „Entdecken“.

### J382 Überall lesen: der Weg von der Karte und ein Satz der Vorschau (P156)
Der Schalter `read-anywhere` ist gebaut und aus. Bevor er angeht, fehlen zwei Entscheidungen:
- **Wie kommt man von der Karte aus der Ferne zur ganzen Geschichte?** Heute öffnet der Ballon nur die Vorschau.
  **Empfehlung:** Die Vorschau bekommt „Geschichte lesen“ und öffnet die Akte. Der Wortlaut in Deutsch und
  Englisch kommt mit der neuen Skizze.
- **Der Satz „… erfährst du erst vor Ort“ in der Vorschau stimmt dann nicht mehr.** **Empfehlung:** ersetzen
  durch den Hinweis zum Einsammeln, Wortlaut ebenfalls mit der Skizze.

### J381 Losspazieren: zwei Vorgaben aus dem Regelkern (P147)
- **Der Ort, für den es vibriert, bleibt das Ziel, bis man da ist.** **Empfehlung, so gebaut:** ja, höchstens drei
  Minuten. Der Sperrbildschirm zeigt dann immer den Ort der letzten Meldung.
- **Bleibt eine gemeldete Geschichte nach Mitternacht lesbar?** **Empfehlung:** ja, nur die Coins enden. Noch nicht gebaut.

### J380 Geschichten auch aus der Ferne lesen und hören? (P155)
**Janek, 25.12.2026: will er jetzt nicht entscheiden.** Heute gibt es aus der Ferne nur die Vorschau und die
Geschichte des Tages. In rund 3.800 Rezensionen von Reiseführer-Apps fand eine Stichwortsuche etwa 17 Leute, die zu Hause
oder vor der Reise lesen und hören, fast alle zufrieden. **Empfehlung:** Lesen und Einsammeln trennen. Coins,
Reisebuch und Rätsel bleiben vor Ort. Vor dem Bau eine Skizze, danach mit den Testern prüfen. Kleiner Anfang:
drei offene Geschichten je Stadt.

### J377 bis J379 Funde aus dem Durchlauf der Store-Fassung (P153)
- **J377 Soll das Zeichen „Inschrift“ sichtbare Ziffern bekommen?** **Empfehlung, so gebaut:** ja, ausgeschnitten.
- **J378 Soll „Verfasser blockieren“ bei gelöschten Konten verschwinden?** **Empfehlung:** ja, „Geschichte melden“
  bleibt. Dafür muss der Server ein Feld mehr liefern (D129).
- **J379 Sollen Städte-Blatt und Reisebuch gleich zählen?** **Empfehlung, so gebaut:** ja, mit den Geschichten von
  Nutzern. Die Zahl auf dem Startbildschirm zählt sie dann auch mit.

### J374 bis J376 Nächtliche Sicherung der Datenbank (P152, J73)
Skripte und Anleitung sind fertig, eingeschaltet ist nichts: `docs/operations/sicherung.md`.
- **J374 Wohin mit den Sicherungen?** **Empfehlung:** in ein eigenes privates GitHub-Repository, verschlüsselt und kostenlos.
  Der Lauf sieht die Daten kurz im Klartext, vielleicht auf einem Rechner in den USA. Soll das nicht sein,
  bleibt der eigene Rechner, der dann nachts laufen muss.
- **J375 Wie lange aufheben?** **Empfehlung:** 30 Tage. Die Zahl steht dann auch auf der Seite zum Konto-Löschen.
- **J376 Wer hat den privaten Schlüssel?** **Empfehlung:** Passwortmanager und ein USB-Stick an einem anderen Ort. Ohne
  ihn lässt sich keine Sicherung mehr öffnen.

### J371 bis J373 Skizze der fertigen Touren (P150)
- **J371 Wo stehen die Touren?** A als Karten über den Themen, B als breite Karte zum Wischen, C als eigene Frage
  davor. **Empfehlung:** A, wer selbst zusammenstellt, tippt genauso oft wie heute.
- **J372 Darf die Karte hinter der Auswahl und in der Übersicht kleiner werden als heute erlaubt?**
  **Empfehlung:** ja, nur bei fertigen Touren.
- **J373 Die Tour zu NS-Zeit und Widerstand von Anfang an?** **Empfehlung:** ja, wenn sie vorher jemand mit
  Fachwissen im Zusammenhang gelesen hat, sonst startet die Tour an der Isar.

### J354 bis J366 Losspazieren, ernste Orte, fertige Touren, Damals und heute (P147, P150, P151)
- **J354 Wo sitzt der Knopf „Losspazieren“?** **Empfehlung:** unten beim Daumen, er verdeckt dort nichts.
- **J355 Wie dicht melden?** **Janek, 25.12.2026:** an jeder Geschichte, ohne Auswahl und ohne Pause. Wer nicht
  reagiert, hat nach etwa fünf Meldungen Ruhe, die Geschichten sammeln sich still. Die Zahl prüfen echte Menschen.
- **J356 Abends eine leise Erinnerung?** **Janek, 25.12.2026:** ja, einmal, nur wenn noch etwas einzusammeln ist.
- **J357 Postkarte zum Verschicken schon zum Start?** **Empfehlung:** ja.
- **J358 Ernste Orte (Verfolgung, Mord, Trauer)?** **Empfehlung:** erzählen, aber nicht spielen. Sachliche Meldung, Coins
  still, keine Rätsel, Jagd oder Rallye. An Gräbern und Friedhöfen keine Meldung.
- **J359 Fertige Touren als Karten im Rundgang?** **Empfehlung:** ja, neben der eigenen Auswahl.
- **J360 Welche zuerst?** **Empfehlung:** Dunkle Altstadt, Schau genau hin, Königsplatz bis Universität (NS-Zeit
  und Widerstand).
- **J361 Brauerei-Tour?** **Empfehlung:** warten, bis die Pipeline mehr Bierorte gesammelt hat.
- **J362 Dürfen sich während einer Tour andere Geschichten melden?** **Empfehlung:** nur auf langen Stücken, bei
  ernsten Touren nie.
- **J363 Darf „Damals und heute“ die Kamera benutzen?** **Empfehlung:** ja, gefragt beim ersten Antippen. Löst J148 ab.
- **J364 Soll der Knopf schon vor dem Einsammeln da sein?** **Empfehlung:** ja.
- **J365 Erst ein Versuch am Isartor, und Googles Raumverfahren vorerst weglassen?** **Empfehlung:** ja. Dabei gingen
  Kamera- und Standortdaten an Google.
- **J366 Ernste Orte und Bilder mit NS-Symbolen ohne Kamera und Teilen?** **Empfehlung:** ja, vor dem ersten solchen
  Bild ein Anwalt.

### J338 und J339 Rallye und Tastatur (P146)
- **J338 Wer bei einem gespeicherten Weg den Treffpunkt ändert, bekommt einen neuen Weg. Vorher fragen?**
  **Empfehlung, so gebaut:** ja, nur bei gespeicherten Wegen. „Rückgängig“ holt den alten auch weiter zurück.
- **J339 Soll Esc auf ganzen Seiten „Zurück“ bedeuten?** **Empfehlung, so gebaut:** ja. Die App verlässt es nie.
- **J370 Beim Leiten steht das eigene Textfeld fest, auf kleinen Handys sieht man dadurch weniger fertige Sätze.
  So lassen?** **Empfehlung, so gebaut:** ja, die Liste rollt.

### J347 bis J352 Konto löschen und Bilder der Redaktion (P79, P128)
- **J347 Jemand will per E-Mail löschen, hat aber keinen Zugriff mehr auf die Adresse?** **Empfehlung, so
  beschrieben:** nicht löschen, als Einzelfall an Janek geben. Sonst könnte jeder fremde Konten löschen.
- **J348 Neues Passwort nur nach frischer Anmeldung?** **Empfehlung:** ja, als eigener kleiner Schritt (E-963).
- **J349 Wie lange bleibt der Vermerk, dass ein Konto gelöscht wurde?** Nur Nummer und Zeitpunkte.
  **Empfehlung:** so lange wie die älteste Sicherung, sonst käme das Konto beim Zurückspielen wieder.
- **J350 Kleine Bildfassung 800 statt 480 Pixel?** **Empfehlung, so gebaut:** ja, 480 war unscharf.
- **J351 Auch eigene Fotos und Fotos mit schriftlicher Erlaubnis, etwa vom Stadtarchiv?** **Empfehlung:** ja,
  als eigener kleiner Schritt, sobald es ein solches Bild gibt.
- **J352 Bezahlter Tarif vor etwa 2.000 Bildern?** **Empfehlung:** ja. Kostenlos reicht es bis rund 2.300.

### J336 und J337 Eigenes Foto entfernen (P127, E-816)
- **J336 Kein Netz beim Entfernen: gleich sagen oder später nachholen?** **Empfehlung, so gebaut:**
  gleich sagen. Vorgemerkt stünde das Foto für andere weiter da, während die App „weg“ sagt.
- **J337 Auch ein abgelehntes Foto selbst entfernen können?** **Empfehlung, so gebaut:** nein. Es ist
  nirgends zu sehen und wird nach 30 Tagen gelöscht.

### J325 „Gerät“ statt „Handy“ auf dem Tablet (E-908)
Etwa elf Texte sagen „Handy“, auch wenn man ein Tablet hält. **Empfehlung:** nur dort ändern, wo der
Text am Tablet erscheint und falsch wäre. Sonst bleibt „Handy“, es klingt wärmer.

### J328 Name des Fotografen auf Store-Bild 5 (E-915)
**Empfehlung, so gebaut:** ja, klein am Rand wie der Kartennachweis. Die Lizenz verlangt den Namen, und
jedes Store-Bild kann einzeln gezeigt werden.

### J320 bis J324 Der Planer der Rallye (P126, R14)
- **J320 Zeigt der Planer Titel von Geschichten?** **Empfehlung, so gebaut:** nie, nur Ort, Anreißer
  und Kategorie. Ob jemand nur leitet, fragt erst die Verabredung, und ein Titel verrät manchmal die
  Lösung.
- **J321 „Klasse oder Kinder“ ist ein Anlass, die Regeln kennen zwei Tempos.** **Empfehlung, so
  gebaut:** Kindertempo für beide, lieber etwas zu viel Zeit.
- **J322 Wer Treffpunkt oder Dauer ändert, bekommt einen neuen Weg, eigene Änderungen daran sind
  weg.** **Empfehlung, so gebaut:** sofort, mit „Rückgängig“ statt einer Rückfrage.
- **J323 Soll die Rallye an einem anderen Ort enden können?** **Empfehlung:** erst, wenn es jemand
  vermisst. Der Plan könnte es schon.
- **J324 „Rallye planen“ steht immer unter „Spielen“, auch ohne Konto.** **Empfehlung, so gebaut:** ja,
  erst „Speichern“ verlangt ein Konto.

### J316 bis J318 Das Finale der Rallye (P126, R18)
- **J316 Wie viele Schritte hat das Finale?** **Empfehlung, so gebaut:** je Schätzfrage erst die Tipps,
  dann der richtige Wert, danach jeder Platz einzeln. Wer es eilig hat, tippt „Direkt zum Ergebnis“.
- **J317 Bis wann darf die Leitung im Finale noch Punkte ändern?** **Empfehlung, so gebaut:** bis der
  erste Platz aufgedeckt ist. Sonst verliert ein Team einen Platz, den alle schon gesehen haben.
- **J318 Wer darf die Rallye abschließen, wenn das Siegerteam zu sehen ist?** **Empfehlung, so
  gebaut:** jede Person. Zu verraten gibt es dann nichts mehr.

### J305 bis J308 Rallye unterwegs leiten (P126, R17)
- **J305 Darf die Leitung, die selbst nicht mitspielt, mit ihrem Handy für ein Team einspringen?**
  **Empfehlung, so gebaut:** ja. Seit J245 sieht sie keine Antworten mehr und hat keinen Vorteil.
- **J306 Was wird aus nicht abgeholten Coins, wenn die Leitung die Rallye löscht?** **Empfehlung, so
  gebaut:** sie werden vorher gutgeschrieben. Sonst nimmt eine Person den anderen etwas weg.
- **J307 Wer erfährt unterwegs von geänderten Punkten?** **Empfehlung, so gebaut:** das betroffene Team
  sofort mit Grund, alle anderen in der Auswertung.
- **J308 Was darf, wer mitleitet?** **Empfehlung, so gebaut:** alles, auch die Gästeliste sehen. Nur die
  erste Leitung lässt sich nicht absetzen. Höchstens drei leiten zusammen.

### J292 bis J294 Die verabredete Rallye (P126, R16)
- **J292 Wer bekommt die Coins, wenn ein Ersatzhandy einspringt?** **Empfehlung, so gebaut:** das Konto
  auf dem Handy, das am Ende spielt, eins je Team.
- **J293 Wer sieht bei Kindern und Schulklassen die Namen?** **Empfehlung, so gebaut:** nur die
  Spielleitung.
- **J294 Wer darf starten, wenn die Spielleitung ausfällt?** **Empfehlung, so gebaut:** nur sie selbst,
  mit ihrem Konto auch von einem anderen Handy. Eine Vertretung kommt mit R17.

### J268 Was sagt der Rundgang, wenn der echte Weg deutlich länger dauert als gewünscht?
**Lage (P142):** Ab 15 Prozent und zehn Minuten mehr steht da: „Zu Fuß dauert das etwa … Minuten
länger, als du wolltest. Nimm Stopps heraus, wenn es kürzer sein soll.“
**Empfehlung, so gebaut:** der Satz. Die App streicht nichts von selbst.

### J269 Sollen auch die Entfernungen in der Stoppliste vom echten Weg kommen (E-755)?
**Lage (P142):** Die Summe gilt für den echten Weg, die einzelnen Stücke sind noch Luftlinie.
**Empfehlung:** ja, der Server gibt die Längen dann mit. Erst nach dem ersten Test mit dem
echten Dienst.

### Beantwortet am 24.12.2026: J95, J129, J149, J161, J184, J187 bis J189, J203, J204, J213 bis J218, J240 bis J246, J261, J262, J265, J267, J271
- **J95 (Janek):** „München und Umgebung“ reicht 100 km weit, nur im selben Land (P106).
- **J129, J184 (Janek):** Überall „Geografie & Natur“ und „Kurioses“. Die Schwierigkeit heißt überall
  leicht, mittel, schwer. Gebaut mit P144.
- **J203 = A (Janek):** Drei Level im Kiosk sinken jetzt (P144). Coins für die Geschichte des Tages (C)
  kommen nach dem Start.
- **J204 = nein (Janek):** Zum Start erscheinen alle Geschichten sofort, nichts wird zurückgehalten.
- **J218 = nein (Janek):** Tablets werden nicht ausgeschlossen. Viele probieren die App erst zu Hause
  auf dem Tablet aus, also passen wir die Seiten an (P143).
- **J240 bis J246 (Janek, wie empfohlen):** Frage für Frage. Ein Handy je Team, umstellbar. Anlässe
  Geburtstag, Firma oder Verein, Junggesellenabschied, Klasse oder Kinder, einfach so. Nachrichten der
  Leitung: vier fertige Sätze und ein eigener bis 160 Zeichen, ohne Antwort. Zweimal 15 Minuten
  verlängern. Punkte der anderen erst im Finale. Die Coins bekommt, wer mit seinem Konto spielt, und die
  App sagt es vorher.
- **J261 (Janek):** Highlights wie empfohlen. **J262:** Keine feste Zahl je Stadt, weder höchstens noch
  mindestens: Ein kleiner Ort hat vielleicht drei oder keins, Paris viele. Siehe E13 in `queue.md`. 72 Orte
  sind nach dieser Regel ergänzt, Janek hat sie noch nicht einzeln gesehen.
- **J149 (Janek):** Ja, die drei Pakete für Fotos dürfen hinein.
- **J187 (Janek):** Alles selbst gezeichnet, damit es überall gleich aussieht, hell und leicht. Die neue
  Fassung D ist freigegeben, nur „Dunkel & Kriminell“ bekommt einen Fingerabdruck.
- **J188, J189 (nach Empfehlung):** Schüssel statt Bierkrug, Stadttor statt
  Tokyo Tower. Sticker, Herz und Podestplätze behalten vorerst ihr Emoji, Medaillen und Stufen nicht.
- **J213 = A (Janek):** Redaktion in der App, eine Geschichte nach der anderen.
- **J214 bis J217 (nach Empfehlung):** Erst entscheiden, später am Stück übersetzen. Ohne KI, mit
  Kopieren und Einfügen. Zehn Sekunden „Rückgängig“ nach jeder Entscheidung. Ein endgültiges Nein
  neben „Verbessern lassen“, sobald der Server es kennt.
- **J271 (nach Empfehlung):** Die Blase am Tageskreis sagt „Jeden Morgen steht hier eine neue
  Geschichte. Tipp drauf!“, denn der Kreis schwebt nicht mehr.
- **Functions (Janek):** `walking-route` und `place-search` sind eingespielt.
- **J161 = b (Janek):** Der ganze Rundgang samt Startpunkt und Rückweg darf über unseren Server an
  openrouteservice gehen. Der Datenschutztext bekommt dafür einen Satz mehr (P142).
- **J265 (nach Empfehlung):** Der Mindestabstand der Stopps gibt nach, wenn viel Zeit übrig bleibt.
- **J267 (nach Empfehlung):** Im Rundgang heißt das Thema „Menschen“ statt „Persönlichkeiten“.

### J103 Wann wechselt die Adresssuche zu openrouteservice?
**Lage (P109):** Beide Dienste sind eingebaut, gewählt wird beim Bauen der App. Wie gut
der neue in Dörfern und bei Hausnummern trifft, weiß noch niemand.

**Empfehlung:** Umschalten, sobald der Schlüssel hinterlegt ist und dieselben zehn
Suchen wie in `p107-ort-suche.md` mindestens so gut ausgehen, auf jeden Fall vor dem
Start in den Stores. Den Vergleich mache ich.

### J102 Tageszähler gegen Missbrauch der Wegsuche?
**Lage (P41, E-307):** Jemand könnte das freie Tageskontingent absichtlich leeren. Dann
zeigt „Weg zeigen“ für den Rest des Tages die Luftlinie. Geld kostet es nicht.

**Empfehlung:** Erst bauen, wenn das Kontingent wirklich einmal leer ist.

### J101 Bei HeiGIT nachfragen, ob FACT den Dienst so nutzen darf?
**Lage (P41, P109):** HeiGIT in Heidelberg betreibt openrouteservice. Die Bedingungen
verbieten gewerbliche Nutzung nicht, erlauben sie aber auch nicht ausdrücklich. Offen
sind auch der Vertrag zur Datenverarbeitung, was dort protokolliert wird und wie der
Dienst genannt werden muss, auch ob der Hinweis nach fünf Sekunden hinter ein „i“ klappen darf (E-753).

**Empfehlung:** ja, vor dem Start, eine kurze Mail von dir. Ich schreibe den Entwurf.

### J100 Wortlaut des Satzes zum Standort
**Lage (P41):** Der Satz auf der Erklärkarte und in der Abfrage von iOS nennt jetzt auch
den Fußweg.

**Empfehlung, so gebaut:** „Damit FACT dir zeigt, was um dich herum passiert ist, braucht
die App deinen Standort. FACT bekommt ihn nur, wenn du etwas tust, das ihn braucht. Beim
Sammeln prüfen wir damit, ob du vor Ort bist. Solange du dir mit ‚Weg zeigen‘ einen Weg
anzeigen lässt, geht er über unseren Server an den Dienst openrouteservice, der den
Fußweg berechnet. …“ Der Rest wie bisher.

### J99 Was steht auf der Karte zu einer schon gesammelten Geschichte?
**Lage (P101):** Tippst du von weiter weg auf den Ballon einer Geschichte, die du schon
hast, versprach die Karte bisher noch einmal Münzen.

**Empfehlung, so gebaut:** „Schon gesammelt. Vor Ort kannst du die Geschichte wieder
öffnen.“ / “Already collected. Once you’re there, you can open the story again.”

### J98 Store-Bilder: welche Städte im Regal, und passen die englischen Titel?
**Lage (P100):** Auf dem letzten Bild stehen München, Regensburg, Passau, Weimar und
Göttingen im Regal. Zum Start ist nur München sicher dabei. Wer das Bild sieht, sucht
die anderen Städte in der App.

**Empfehlung:** Beim Einreichen zeigt das Regal nur Städte, die dann wirklich live
sind. Das Bild baut ein Befehl neu, entschieden wird also erst kurz vorher.

**Dazu zum Lesen:** „You only see what you know.“, „There’s a story under every
balloon.“, „To read it, go there.“, „Some places ask questions.“, „A volume for every
city on your shelf.“ **Empfehlung:** so nehmen.

### J97 Was passiert, wenn eine neue FACT-Stadt näher liegt?
**Lage (P106):** Jemand hat eine Geschichte aus Landsberg im Buch „München und
Umgebung“. Dann startet Augsburg, und Augsburg liegt näher.

**Empfehlung:** Nichts wandert von allein. Die Redaktion bekommt beim Start der neuen
Stadt eine Liste und verschiebt, was dorthin gehört. Beim Sammler steht die Geschichte
danach im Buch Augsburg, Münzen und Punkte bleiben.

### J96 Zählen Geschichten aus der Umgebung für die Stadt?
**Lage (P106):** Wer 80 Prozent der Geschichten einer Stadt hat, bekommt das
Stadtsiegel. Zählte Garmisch bei München mit, müsste man dafür auch in die Berge
fahren, und jede neue Geschichte dort senkte den Fortschritt aller.

**Empfehlung:** nein. Münzen, Punkte und Medaillen wie „Geschichtensammler“ gibt es
trotzdem voll, nur Siegel und Rangliste der Stadt bleiben bei der Stadt.

### J94 Muss man zu einer eigenen Geschichte eine Quelle angeben?
**Lage, gefunden mit P107 (E-287):** Du hast entschieden, dass „Woher weißt du das?“
im neuen Creator freiwillig ist. Die Nutzungsbedingungen (Entwurf, Abschnitt 8.1)
lassen einen aber zusichern, „du eine Quelle angibst, wo es eine gibt“. Wer das Feld
leer lässt, verstößt damit gegen die Bedingungen, obwohl die App es erlaubt.

**Möglichkeiten:** den Satzteil streichen, sodass nur bleibt, dass die Geschichte nach
bestem Wissen stimmt, oder das Feld zur Pflicht machen.
**Empfehlung:** streichen, Deutsch und Englisch. Die Quelle prüft und ergänzt ohnehin
die Redaktion vor der Freigabe. Der Rechtsprüfung mitgeben.

### J93 Wortlaut für „Blockierte Personen“
**Lage, gebaut mit P98:** Im Profil unter „Rechtliches & Konto“ steht jetzt
„Blockierte Personen“ / “Blocked people”, nur mit Konto. Dort hebt man Blocks
wieder auf. Alle Texte sind vorläufig, in `app_strings_supplement.dart` unter
`moderation.blocks.*`. Die wichtigsten:
- Einträge: der Name aus der Rangliste, sonst „Verfasser von „Der Mönch““ / “Author
  of “The monk””. Bei einer Geschichte steht nie ein Name, sonst verriete der
  Block, wer sie geschrieben hat.
- Knopf „Aufheben“ / “Unblock”, danach „Der Block ist aufgehoben.“ / “Unblocked.”
- Leer: „Du hast niemanden blockiert.“ / “You haven't blocked anyone.”
- Beim Blockieren steht dazu: „Das kannst du später wieder aufheben.“, danach
  „Aufheben kannst du das im Profil unter „Rechtliches & Konto“ bei „Blockierte
  Personen“.“

**Möglichkeiten:** so lassen, umformulieren, oder „Verfasser“ zusammen mit J83
geschlechtsneutral fassen, etwa „Geschichte „Der Mönch““.
**Empfehlung:** so lassen. Entscheidest du J83 neu, ziehe ich diese Seite mit.
**Entschieden (22.12.2026, Janek):** Wortlaut so lassen.

### J92 Drei Stellen in der Einführung zu München
**Lage, geprüft mit P87:** Die erste Karte steht auf einem Store-Bild, deshalb
habe ich ihre Aussagen nachgelesen, dazu die letzte Karte (E-272). Die Texte
kommen aus der PWA.
- „Gegründet 1158“: belegt ist, dass München in dem Jahr zum ersten Mal erwähnt
  wird. Die Stadt feiert danach ihren Geburtstag, streng genommen kann sie älter
  sein.
- „heute Heimat von BMW und Siemens“: stimmt. Im Store-Bild stehen damit aber zwei
  fremde Marken.
- „Heute stehen am Eisbach Surfer im Neoprenanzug Schlange“: die Welle war 2025
  monatelang weg, seit Ostern 2026 wird wieder gesurft. Das kann sich schnell
  ändern.

**Möglichkeiten:**
1. Alles so lassen.
2. Karte 1 ändern: „1158 zum ersten Mal erwähnt“ / “First mentioned in 1158”, ohne
   die beiden Firmen. Karte 5 vor dem Start noch einmal prüfen.
3. Für das Store-Bild eine andere Karte nehmen. Die Fotos dort stehen unter CC
   BY-SA, das wollte ich auf Werbebildern vermeiden.

**Empfehlung:** 2. Der Text wird in der PWA geändert und dann übernommen.
**Entschieden (22.12.2026, Janek, wie empfohlen):** 2. In der App fertig seit P101
(23.12.2026). Die PWA zeigt weiter den alten Satz (E-302).

### J91 Soll auf den Store-Bildern eine Zeile Text stehen?
**Lage, gebaut mit P87:** Die Bilder zeigen nur die App, ohne Überschrift. Google
will Text nur, wenn er nötig ist, und auf höchstens einem Fünftel der Fläche.
Viele Apps schreiben trotzdem eine Zeile darüber, weil man die Bilder in der Suche
klein sieht.
**Möglichkeiten:**
1. Ohne Text, wie jetzt.
2. Eine kurze Zeile über jedem Bild. Vorläufiger Vorschlag:

| Bild | Deutsch | Englisch |
|---|---|---|
| Karte | Hier gibt es was zu erzählen | There is a story here |
| Akte | Geh hin und sammle sie | Walk over and collect it |
| Reisebuch | Was du schon gefunden hast | What you have found so far |
| Rätsel | Schau genau hin | Take a close look |
| Schnitzeljagd | Eine Runde durch die Stadt | A round through the city |
| Tagesgeschichte | Jeden Tag eine Frage | One question a day |
| Stadt-Intro | Erst mal ankommen | Get your bearings |
| Rangliste | Wer kennt die Stadt besser? | Who knows the city better? |

**Empfehlung:** 1 für den ersten Eintrag. Das hält die Bilder ehrlich und spart
das Übersetzen bei jeder neuen Aufnahme. Wenn nach dem Start wenige von der
Store-Seite aus installieren, 2 ausprobieren.
**Dazu eine Sache zum Ansehen:** Das erste Bild ist die Karte mit der gezeichneten
Figur. Sie zeigt am besten, worum es geht, kann bei Google aber die Frage
auslösen, ob die App sich an Kinder richtet (Zielgruppe ab 16, J69). Dann käme
die Akte nach vorn.
**Entschieden (22.12.2026, Janek):** Doch mit Text, also 2. Die Außenwirkung ist ihm sehr
wichtig, die Bilder dürfen nicht nach Vorlage aussehen. Mehrere Entwürfe zur
Wahl in P100; die Zeilen oben sind nur ein erster Vorschlag.
**Gewählt (22.12.2026, Janek):** die helle Reihe, die dunkle bleibt in Reserve.
Fertig am 23.12.2026, `docs/rebuild/p100-store-bilder.md`.

### J90 Welches Bild passt zu „Surfen mitten in der Stadt“?
**Lage, gebaut mit P95:** Die letzte Karte zu München erzählt von den Surfern am
Eisbach. Darüber steht jetzt ein gemeinfreies Foto, das den Bach mit Felsen im
Englischen Garten zeigt, ohne Welle und ohne Surfer. Das Bild ist schön, zeigt
aber nicht, wovon der Text spricht.
**Möglichkeiten:**
1. So lassen.
2. Ein eigenes Foto von der Welle, auf dem niemand zu erkennen ist (von hinten
   oder aus der Entfernung). Es braucht dann keinen fremden Nachweis.
3. Den Text der Karte ändern. Das müsste in der PWA geschehen, weil der Text von
   dort kommt.

**Empfehlung:** 2, sobald du einmal dort bist. Bis dahin 1. Der Tausch ist eine
Datei und ein Eintrag in `lib/features/city/application/city_pictures.dart`.
**Entschieden (22.12.2026, Janek, nach der Regel „ohne Antwort gilt die Empfehlung“):** 1
bis zum eigenen Foto, dann 2.

### J89 Wortlaut der Bildnachweise
**Lage, gebaut mit P95:** Auf jedem Stadtbild steht kurz „Urheber · Lizenz“. Ein
Tipp öffnet den ganzen Nachweis, unter Rechtliches gibt es „Bildnachweise“ mit
allen 16. Die PWA hat dafür keine Texte, sie sind vorläufig, in
`app_strings_supplement.dart` unter `cityintro.credit.*`:
- Einleitung der Seite: „Diese Fotos zeigt FACT in den Einführungen zu den
  Städten. Danke an alle, die sie freigegeben haben.“ / „FACT shows these photos
  in its introductions to the cities. Thanks to everyone who made them free to
  use.“
- Nachweis: „‚Titel‘ von Urheber“, dazu „Ausschnitt, verkleinert“, bei Bedarf
  „eingefärbt“ oder „Autokennzeichen unkenntlich gemacht“.
- Links: „Quelle: Wikimedia Commons“, „Original bei Flickr“, „Lizenz: CC BY 2.0“,
  „Gemeinfrei, Erklärung des Urhebers“.

**Frage:** Passt das so?
**Empfehlung:** so lassen. Die Angaben zu Änderungen müssen bleiben, die Lizenzen
verlangen sie; die Einleitung ist frei.
**Entschieden (22.12.2026, Janek):** Wortlaut so lassen.

### J88 Auch native Abstürze an Sentry melden?
**Lage, gebaut mit P88:** Die App meldet Fehler aus dem eigenen Dart-Code.
Stürzt stattdessen nativer Code ab (die Karte, das Betriebssystem, zu wenig
Speicher), schickt Sentry einen eigenen Bericht. Den kann unser Filter nicht
lesen, und an ihm hängt eine Kennung der Installation. Deshalb ist dieser Teil
aus. Google und Apple zeigen solche Abstürze kostenlos in der Play Console und in
App Store Connect, allerdings nur von Nutzern, die dem Teilen zugestimmt haben.
**Frage:** Reichen dir diese beiden Übersichten?
**Möglichkeiten:** 1. Ja, so lassen. 2. Native Berichte einschalten, dann mit
Installationskennung und einer Änderung an Datenschutzerklärung und
Store-Angaben.
**Empfehlung:** 1. Du hast „keine personenbezogenen Daten“ entschieden, und nur
so ist es belegbar. Zeigen die Stores nach dem Start viele Abstürze, die niemand
erklären kann, neu entscheiden.
**Entschieden (22.12.2026, Janek, wie empfohlen):** 1, native Abstürze bleiben aus.

### J87 Absturzberichte: Einwilligung, Schalter oder nichts davon?
**Lage, gebaut mit P88:** Sobald ein Build die Adresse des Sentry-Projekts
bekommt, meldet die App Fehler ohne Nachfrage. Die Berichte tragen weder Konto
noch Standort. Zwei Punkte sind trotzdem rechtlich offen: Sentry sieht beim
Empfang die IP-Adresse, und das SDK legt auf dem Gerät eine zufällige Kennung und
wartende Berichte ab. Für das Speichern auf dem Gerät gilt § 25 TDDDG, für das
Senden Art. 6 DSGVO. Ob „berechtigtes Interesse“ und „unbedingt erforderlich“ das
tragen, muss eine Fachperson sagen.
**Frage an die Rechtsprüfung:** Geht es ohne Einwilligung? Wenn ja, braucht es
einen Schalter zum Abwählen?
**Möglichkeiten:**
1. Nichts weiter, nur der Abschnitt in der Datenschutzerklärung.
2. Schalter „Absturzberichte senden“ im Profil unter Rechtliches, anfangs an.
3. Derselbe Schalter, anfangs aus, oder eine Frage beim ersten Start.

**Empfehlung:** 2, falls die Prüfung eine Einwilligung für unnötig hält: der
Schalter macht den Widerspruch nach Art. 21 DSGVO leicht. Verlangt sie eine
Einwilligung, dann 3. Noch nicht gebaut, weil Grundstellung und Wortlaut an der
Antwort hängen. **Bis dahin keinen Build mit DSN an Nutzer geben.**
**Stand 22.12.2026:** Ein Konto bei Sentry gibt es schon, es fehlt ein eigenes
Projekt für FACT. Dabei prüfen, dass der Speicherort die EU ist, sonst nimmt die
App die Adresse nicht an. Die Frage oben bleibt offen.

### J86 Rätsel eines gesammelten Fakts im Reisebuch?
**Lage, gesehen mit P97 (E-259):** Die Rätsel zu einem Fakt stehen nur in der
Akte, und zwar erst nach dem Sammeln. So hast du es mit J39 entschieden
(„Rätsel nur vor Ort in der Akte“). Die Akte öffnet sich aber direkt nach dem
Sammeln, und wer sie schließt, landet beim nächsten Mal im Leser des
Reisebuchs. Dort gibt es seit P97 „Geschichte melden“, aber keine Rätsel. Wer
die Akte zu früh zumacht, kommt an ungelöste Rätsel dieses Fakts womöglich
nicht mehr heran. Nicht gemessen ist, ob ein erneuter Tipp auf den goldenen
Ballon vor Ort die Akte wieder öffnet.
**Frage:** Sollen die Rätsel eines gesammelten Fakts auch im Leser des
Reisebuchs stehen?
**Möglichkeiten:**
1. Nein, bei J39 bleiben. Dafür sicherstellen, dass ein Tipp auf den Ballon
   eines gesammelten Fakts vor Ort die Akte mit den Rätseln wieder öffnet
   (erst messen, dann bei Bedarf bauen).
2. Ja, unter dem Text im Leser, dieselben Rätsel wie in der Akte. Dann sind sie
   auch zu Hause lösbar, und J39 ist zurückgenommen.
3. Im Leser nur ein Hinweis „Rätsel offen, vor Ort lösbar“ ohne die Rätsel
   selbst.

**Empfehlung:** 1. Die Begründung aus J39 gilt weiter: viele Fragen lassen sich
nur vor Ort beantworten, und zu Hause verbraucht man die zwei Versuche mit
Raten. Es fehlt nur der Weg zurück vor Ort, nicht ein zweiter Ort für die
Rätsel. Nicht gebaut; P97 hat nur das Melden in den Leser gebracht.
**Entschieden (22.12.2026, Janek, wie empfohlen):** 1. Kein Rätsel im Reisebuch, aber ein
Tipp auf den Ballon vor Ort öffnet sie wieder. Umsetzung in P101.

### J85 Store-Texte für Google Play und App Store freigeben
**Lage, mit P86:** Titel, Kurz- und Langtext, Apples Untertitel, Werbetext und
Schlüsselwörter stehen Deutsch und Englisch in `docs/store/eintrag-google-play.md`
und `eintrag-app-store.md`, mit gezählten Zeichen. Der Langtext beginnt mit zwei
Münchner Beispielen (Lenin in Schwabing, die geflickte Fassade der Alten
Pinakothek); beide müssen zum Start als Fakten live sein. Dazu die Antworten für
Datensicherheit, App Privacy und die Altersfreigabe, mit 30 Stellen `[PRÜFEN]`.
**Frage:** Passen Titel und Texte? Empfohlene Titel, gleich in beiden Stores:
- Deutsch: „FACT: Stadtgeschichten“
- Englisch: „FACT: City Stories“ (wie der Name der PWA)

Apple-Untertitel: „Sammle Geschichten vor Ort“ / „Stories you collect on site“.
**Möglichkeiten:** so nehmen; „vor Ort“ in den Titel ziehen („FACT:
Stadtgeschichten vor Ort“, genau 30 Zeichen); München in den Titel (bindet
den Eintrag an eine Stadt, obwohl weitere kommen sollen).
**Empfehlung:** so nehmen. Ist der Name bei Apple vergeben, die längere
Fassung mit „vor Ort“. Vor dem Einreichen stehen noch E-258 (Löschen in der
App, P79) und die Adressen aus J81.
**Titel entschieden (22.12.2026, Janek):** „FACT: Stadtgeschichten“, FACT in
Großbuchstaben. Englisch nach Empfehlung „FACT: City Stories“. Die übrigen
Store-Texte sind noch nicht freigegeben.
**Stand 22.12.2026:** Janek liest die übrigen Texte selbst. Bis dahin gelten sie
**nicht** als freigegeben.

### J84 Standort-Satz auf der Karte und die Texte der Pflichtangaben
**Lage, gebaut mit P83:** Dein Satz auf der Standort-Erklärkarte (J13) sagte
„Er geht nur beim Sammeln an FACT und wird dort nicht gespeichert.“ Das stimmt
nicht: mit jeder eingereichten Geschichte geht der genaue Standort mit und wird
als ihr Ort gespeichert (E-238). Vorläufig steht jetzt da
(`map.locPrime.bodyTrue` in `app_strings_supplement.dart`):
- „Damit FACT dir zeigt, was um dich herum passiert ist, braucht die App deinen
  Standort. FACT bekommt ihn nur in zwei Fällen: beim Sammeln, um zu prüfen, ob
  du vor Ort bist, und wenn du eine eigene Geschichte einreichst. Dann wird er
  als Ort der Geschichte gespeichert.“
- „To show you what happened right where you are standing, FACT needs your
  location. FACT only receives it in two cases: when you collect a story, to
  check that you are really there, and when you submit a story of your own. It
  is then saved as that story's location.“

Ein Test verlangt, dass beide Fälle genannt sind und nichts „nicht gespeichert“
verspricht; der Wortlaut selbst ist frei. Ebenfalls neu und vorläufig: unter
Rechtliches „Impressum“, „Hilfe und Kontakt“ (öffnet eine Mail an
support@fact-guide.com, Betreff „FACT: Frage oder Problem“, im Text die
Version), „Open-Source-Lizenzen“ und „Version 1.0.0 (1)“; auf der Karte unten
links „© OpenStreetMap-Mitwirkende · OpenFreeMap · © OpenMapTiles“. Das
Impressum folgt `docs/legal/impressum.de.md`, ohne die `[PRÜFEN]`-Zeilen. Die
Anschrift steht seit dem 22.12.2026 drin (E-250).
**Frage:** Passt der Standort-Satz? Und soll der Creator vor dem Einreichen
zusätzlich sagen, dass der Ort öffentlich wird (etwa „Reich nicht von zu Hause
ein“)?
**Empfehlung:** Satz so lassen, er ist lang, aber sagt beides. Den Creator-
Hinweis bauen, als eigener kleiner Schritt nach deinem Wortlaut. Die Anschrift
brauche ich vor dem ersten Upload.
**Entschieden (22.12.2026, Janek):** Kein Hinweis „nicht von zu Hause“. Stattdessen ist der
eigene Standort voreingestellt, und man kann einen anderen Ort auf der Karte
wählen, auch weit weg von jeder FACT-Stadt. Gebaut mit P99
(`docs/rebuild/p99-ort-waehlen.md`). Der Standort-Satz sagt jetzt, dass FACT den
Ort einer Geschichte speichert und dass man dafür auch eine andere Stelle wählen
kann. Wo man den Ort bestätigt, steht: „Nach der Freigabe sehen alle diesen Ort
auf der Karte.“

### J83 Wortlaut für Melden und Blockieren
**Lage, gebaut mit P84:** Unter jeder Geschichte stehen „Geschichte melden“ und,
bei einer Geschichte aus der Community, „Verfasser blockieren“. Auf einer
fremden Spielerkarte stehen „Melden“ und „Blockieren“. Die PWA kennt beides
nicht (E-243), alle Sätze sind vorläufig, in `app_strings_supplement.dart`
unter `moderation.*`, dazu „Nicht erlaubt“ am Namensfeld (`username.notAllowed`).
Gründe: „Beleidigend oder hetzerisch“, „Sexuelle Inhalte“, „Gewalt oder
Extremismus“, „Werbung oder Spam“, „Private Angaben über andere“ (nur
Geschichten), „Gibt sich als jemand anderes aus“ (nur Spieler), „Etwas
anderes“.
**Möglichkeiten:** so lassen oder umformulieren; „Verfasser“ geschlechtsneutral
fassen, etwa „Person blockieren“.
**Empfehlung:** so lassen. Wer die Texte ändert, ändert nur die Datei.
**Entschieden (22.12.2026, Janek):** Wortlaut so lassen.

### J82 Wortlaut der Altersbestätigung
**Lage, gebaut mit P90:** Unter „Ich habe die Datenschutzerklärung gelesen und
bin einverstanden.“ steht jetzt ein zweites Kästchen. Die PWA hat dafür keinen
Text (E-242). Vorläufig, in `app_strings_supplement.dart`:
- Kästchen `signup.ageConfirm`: „Ich bin mindestens 16 Jahre alt.“ / „I am at
  least 16 years old.“
- Meldung ohne Haken `signup.errConfirmAge`: „Bitte bestätige, dass du
  mindestens 16 Jahre alt bist.“ / „Please confirm that you are at least 16
  years old.“

Zwei Kästchen statt einem gemeinsamen, weil die Nutzungsbedingungen noch keine
Adresse haben (J81) und ein Satz „ich akzeptiere die Bedingungen“ ohne Link
nichts zum Nachlesen böte. Sobald es sie gibt, lassen sich Alter und Bedingungen
in einem Kästchen zusammenführen (E-241).
**Frage:** Passt der Wortlaut so?
**Empfehlung:** So lassen. Kurz, in der Ich-Form wie die Zustimmung darüber.
**Entschieden (22.12.2026, Janek):** Wortlaut so lassen.

### J81 Wo liegen die Rechtstexte auf www.fact-guide.com?
**Lage, mit P89:** Die Entwürfe für Datenschutzerklärung, Nutzungsbedingungen,
Impressum, Hilfe und Konto löschen liegen deutsch und englisch in `docs/legal/`
(Übersicht und offene Punkte in `docs/legal/README.md`). Die App verlinkt heute
noch die alte Datenschutzerklärung der PWA,
`fact-cityguide.netlify.app/privacy.html` (`lib/services/links/legal_links.dart`).
Beide Stores verlangen feste Adressen: die Datenschutzerklärung im Store-Eintrag
und in der App, Google zusätzlich die Löschseite. Diese Adressen ändern sich
nach dem ersten Upload nur mit einem neuen Build, und einmal eingereicht sind sie
ein Versprechen wie die geteilten Links (J80).
**Gemessen am 22.12.2026:** Impressum und Datenschutz gibt es auf der Website
nur als Klappfenster der Startseite, ohne eigene Adresse; `/impressum` und
`/datenschutz` antworten mit 404. Für die Stores reicht das nicht. Die Domain
hat außerdem noch keinen Mail-Eintrag (MX), `support@fact-guide.com` kann also
noch keine Post empfangen.
**Stand 22.12.2026:** `https://www.fact-guide.com/impressum` und `/datenschutz`
sind live (gemessen, 200), ohne `www` leitet die Domain mit 301 weiter. Für die
übrigen acht Seiten gelten die Pfade aus Möglichkeit 1, angelegt werden sie mit
den geprüften Texten. **App und Store verlinken `/datenschutz` erst, wenn dort der
Abschnitt für diese App steht:** heute beschreibt die Seite nur die Website und
verweist für die App auf die PWA.
**Frage:** Unter welchen Pfaden sollen die Seiten liegen? Und gibt es auf der
Website schon eine Sprachumschaltung, an die sie sich halten müssen?
**Möglichkeiten:**
1. Deutsch ohne Präfix, Englisch unter `/en/`: `/datenschutz`,
   `/nutzungsbedingungen`, `/impressum`, `/support`, `/konto-loeschen` und
   `/en/privacy`, `/en/terms`, `/en/imprint`, `/en/support`,
   `/en/delete-account`.
2. Eine Seite je Thema mit beiden Sprachen untereinander (`/datenschutz` mit
   englischem Teil darunter).
3. Beide Sprachen mit Präfix (`/de/…`, `/en/…`).

**Empfehlung:** 1. Kurze deutsche Adressen passen zum Impressum, das ohnehin
deutsch erwartet wird, und die App kann je nach Sprache die passende Seite
öffnen. Alle zehn Seiten einzeln, ohne Endung `.html`, damit ein späterer
Wechsel des Webhosters die Adressen nicht bricht. Die Adressen schreibt erst P83
in die App, nach deiner Antwort. **Offen an Janek.**
**Nachtrag P83 (22.12.2026):** P83 kam ohne Website-Adresse aus. Impressum und
Hilfe stehen in der App selbst, Hilfe als Mail an support@fact-guide.com, die
Lizenzen über Flutters eigene Seite. Die Datenschutzerklärung zeigt weiter auf
die alte PWA-Seite. Offen bleiben damit nur Datenschutz, Bedingungen und die
Löschseite; sobald du antwortest, kommt die Adresse an genau eine Stelle
(`lib/services/links/legal_links.dart`), mit Test.

### J80 Geteilte Links: Seiten auf der Website und der Satz davor
**Lage, gebaut mit P94:** Akte und Geschichte des Tages lassen sich teilen (J49).
Geteilt wird ein kurzer Satz und darunter ein Link auf die eigene Website (J71):

- Fakt: `https://www.fact-guide.com/fact/<Nummer>`, Satz „FACT · {Titel}“.
- Tagesgeschichte: `https://www.fact-guide.com/daily/<Kennung>`, Satz
  „FACT · Geschichte des Tages: {Anreißer}“ (der Satz kommt aus der PWA).

Im Link steht nie, wer teilt, nur was geteilt wird. **Die Website kennt diese
Adressen noch nicht.** Wer heute einen geteilten Link antippt, landet auf einer
Fehlerseite. Die PWA verlinkte ihre Netlify-Adresse, und für die Tagesgeschichte
nur die Startseite (E-224, E-225).

**Frage 1, die Seiten:**
1. Zwei schlichte Seiten auf `www.fact-guide.com`: Titel des Fakts oder Frage
   der Tagesgeschichte, ein Bild, dazu „App laden“ für Android und iOS. Kein
   ganzer Fakt-Text, denn den liest man in der App nur vor Ort. Bei
   „Welche Stadt?“ verrät die Seite die Stadt nicht.
2. Nur eine Weiterleitung von `/fact/*` und `/daily/*` auf die Startseite.
3. Weiterleitung in die Web-App.

**Empfehlung:** 2 sofort (eine Weiterleitungsregel beim Webhoster), 1 vor dem
öffentlichen Start. Mit 1 kann später auch ein App-Link die App direkt öffnen
(J49, Möglichkeit 2), weil die Pfade dafür schon feststehen. Die Adressen sind
ab jetzt ein Versprechen: einmal geteilte Links lassen sich nicht zurückholen.

**Frage 2, der Satz vor dem Fakt-Link:** Die PWA teilt nur den Titel. Gebaut ist
vorläufig „FACT · {Titel}“ in beiden Sprachen, nach dem Muster der
Tagesgeschichte. Möglich wäre etwas Einladenderes, etwa „Kennst du diese
Geschichte? {Titel}“ / „Do you know this story? {title}“. **Empfehlung:** so
lassen, bis die Website-Seite steht; der Link trägt die Einladung. **Offen an
Janek**, beide Fragen.
**Entschieden (22.12.2026, Janek):** Der Empfänger sieht die Geschichte als Webseite, so wie
in der App, darunter „App laden“. Eine Vorlage für alle Geschichten, der Inhalt
kommt aus der Datenbank, keine Web-App dahinter. Umsetzung in P102, nach T0, sie
gehört zur Website. Dort klären, ob die Seite den ganzen Text zeigt oder nur den
Teil, den die App fern vom Ort zeigt. Bis dahin die Weiterleitung aus 2. Der Satz
vor dem Link bleibt.

### J79 Wie zeigt sich ein archivierter Fakt dem, der ihn gesammelt hat?
**Lage, gebaut mit P92:** Die Redaktion kann einen Fakt jetzt archivieren. Danach
ist er auf der Karte, in Jagd, Rätseln und Daily weg. J74 sagt, wer ihn gesammelt
hat, behält ihn samt Münzen. Offen war, wie er für diese Person aussieht.
**Möglichkeiten:**
1. Er bleibt im eigenen Reisebuch lesbar und zählt im Stadtfortschritt weiter mit.
   Auf der Karte erscheint er nicht mehr, auch nicht für den Sammler.
2. Er verschwindet überall, nur die Zahl der gesammelten Fakten bleibt.
3. Er bleibt auch auf der Karte des Sammlers stehen.

**Empfehlung, so gebaut:** 1. Wer dort war, soll seine Geschichte wieder lesen
können, und ein Stadtsiegel darf nicht verschwinden, weil wir aufräumen. Auf der
Karte hätte er nichts mehr zu tun: sammeln und Rätsel gehen nicht mehr. Der
Server liefert ihn über `get_my_archived_facts()`. Die App liest das noch nicht;
das baut P96.

Zwei Kleinigkeiten, ebenfalls nach Empfehlung gebaut:

- **Daily:** Eine Tagesgeschichte zu einem archivierten Fakt erscheint nicht mehr
  im Feed und nicht mehr als „heute“. Wer sie schon beantwortet hat, liest sie
  weiter. Ist die archivierte Geschichte für heute geplant, bleibt „heute“ leer,
  bis die Redaktion eine andere plant.
- **Offline gemerkt, nach dem Archivieren übertragen:** wird abgelehnt. Wann das
  Gerät den Fakt gemerkt hat, kann der Server nicht prüfen, und eine solche
  Notiz bringt keine Münzen.

Rückholbar: alles liegt in einer Migration, Daten ändern sich dadurch nicht.

**App-Teil gebaut (P96, 22.12.2026):** Der Fakt steht im Reisebuch, zählt im
Buchrücken seiner Stadt mit und öffnet sich in der Akte. Dort fehlen Teilen
und Merken (ein schon gemerkter behält das Lesezeichen, damit es sich
entfernen lässt). Unter der Aktenzeile steht ein Satz, vorläufig formuliert:
„Archiviert. Auf der Karte steht diese Geschichte nicht mehr, in deinem
Reisebuch bleibt sie.“ / „Archived. This story is no longer on the map, but it
stays in your travel book.“ (`fact.archivedNote`). **Offen an Janek:** nur der
Wortlaut, oder ob der Satz ganz wegfallen soll.
**Entschieden (22.12.2026, Janek):** Der Satz bleibt.

### J78 „Tipp anzeigen (kostenlos)“ stimmt nur noch halb
**Lage:** Seit P91 kostet ein Tipp keine Münzen, senkt aber den Lohn für das
Rätsel (J30: 10, 7, 4, nie unter 1). Auf dem Knopf steht weiter „Tipp anzeigen
(kostenlos)“ und „Noch einen Tipp anzeigen (kostenlos)“, englisch „(free)“.
Was gutgeschrieben wird, zeigt die App schon richtig, sie liest den Betrag vom
Server.
**Möglichkeiten:**
1. „Tipp anzeigen (−3 Münzen Belohnung)“ / „Show a tip (−3 coins reward)“.
2. Nur „Tipp anzeigen“ / „Show a tip“, und unter dem Knopf ein Satz: „Jeder Tipp
   senkt deine Belohnung um 3 Münzen.“
3. So lassen.

**Empfehlung:** 2. Der Knopf bleibt kurz, und der Satz erklärt die Regel, ohne
dass jemand „−3 Münzen“ für einen Preis hält. **Offen an Janek**, gebaut wird
erst mit dem Wortlaut.
**Entschieden (22.12.2026, Janek, wie empfohlen):** 2. Umsetzung in P101.

### J49 Teilen von Akte und Tagesgeschichte
**Lage, gesehen mit P55:** Die PWA teilt einen Fakt als Link `?fact=<id>` und
die Tagesgeschichte als Bild (`screen-fact.jsx:302-326`, `daily-story.jsx`).
Im Neubau fehlt beides. Zum Teilen braucht die App ein neues Paket
(`share_plus`, Flutter Community), und ein Link öffnet heute nur die Web-App,
weil App-Links nicht eingerichtet sind (dasselbe Thema wie D5).
**Möglichkeiten:**
1. Teilen mit Text und einem Link auf die Web-App (`?fact=`), ohne App-Links.
   Wer die App hat, landet trotzdem im Browser.
2. Wie 1, dazu App-Links, damit der Link die App öffnet. Das braucht eine
   Domain mit Prüfdatei und Arbeit von Dairen (iOS und Android).
3. Kein Teilen in v1.

**Empfehlung:** 1 für v1, 2 danach. Teilen bringt neue Nutzer, und der Link
funktioniert auch bei jemandem ohne App. Das neue Paket braucht deine Freigabe.
Die Tagesgeschichte als Bild kommt danach, sie braucht zusätzlich ein Bild aus
einem Widget.
**Entschieden (22.12.2026, Janek):** Teilen ist wichtig. Teilen als Link in
Version 1 mit `share_plus` (neues Paket freigegeben), als Bild danach (P94).
**Umgesetzt (P94, 22.12.2026):** Link auf `www.fact-guide.com`, Akte und
Tagesgeschichte, auch für Gäste. Was die Website dafür braucht: J80.

### J50 Damals/Heute in v1?
**Lage, gesehen mit P55:** In der PWA zeigt die Akte bei Fakten mit altem Foto
einen Knopf „Damals/Heute“: die Kamera läuft als Sucher, das alte Foto liegt
darüber, ein Regler blendet über (`damals-heute.jsx`, E-20). Es wird kein Foto
gespeichert. Im Neubau fehlt es (Schritt 24). Zwei Dinge hängen daran: ein
Kamera-Paket (neue Abhängigkeit, Berechtigung mit Zweckangabe) und die alten
Fotos selbst, die heute nicht in der App ankommen (D4).
**Möglichkeiten:**
1. Nach v1, zusammen mit den Bildern aus D4.
2. In v1 ohne Kamera: altes und heutiges Foto übereinander mit Regler.
3. In v1 wie die PWA, mit Kamera.

**Empfehlung:** 1. Ohne D4 gibt es kein altes Foto, und eine Kamera-Berechtigung
für eine Funktion, die nur bei wenigen Fakten erscheint, ist viel Aufwand im
Store-Text und in der Datenschutzerklärung.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** nach v1, die Bilder hängen an D4.

### J51 Soll der Weg verschwinden, wenn man die Karte verschiebt?
**Lage, gesehen mit P27:** Nach „Weg zeigen“ liegt eine Linie zum Ziel. Die PWA
löscht sie auch, wenn man die Karte mit dem Finger verschiebt
(`screen-map.jsx:2948-2952`). Der Neubau behält sie beim Verschieben, weil die
Karte kein Ereignis „Nutzer hat geschoben“ liefert (`p27-ballon-tipp.md`);
Variante 2 braucht dafür eigene Arbeit am Karten-Host.
**Möglichkeiten:**
1. Linie bleibt beim Verschieben (so gebaut).
2. Linie verschwindet beim Verschieben, wie in der PWA.

**Empfehlung:** 1. Wer die Karte schiebt, schaut sich meist an, wohin der Weg
führt. Verschwindet die Linie dabei, muss er neu tippen. Das Wegnehmen bleibt
ein Tipp entfernt.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** nein, der Weg bleibt beim Verschieben stehen.

### J52 Passnummer im Profil
**Lage, gesehen mit P60:** Die PWA schreibt über den Pass „Reisepass · #1234“.
Die Zahl rechnet sie aus der Konto-ID (`profPassNo`,
`screen-profil.jsx:1309-1314`), modulo 10.000. Bei jedem zehntausendsten Konto
wiederholt sie sich, sieht aber aus wie eine Kennung, unter der man jemanden
finden könnte. Der Server kennt keine Passnummer.
**Möglichkeiten:**
1. Keine Nummer, nur „Reisepass“ (so gebaut).
2. Wie die PWA, als Schmuck, mit dem Risiko, dass zwei Leute dieselbe haben.
3. Eine echte Nummer vom Server; das wäre eine Frage an Dairen (neues Feld).

**Empfehlung:** 1. Die Nummer hat keine Funktion, und eine Kennung, die keine
ist, führt in die Irre. Fehlt sie dir, ist 2 in einer Zeile zurück.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** Möglichkeit 1, die Passnummer entfällt. Gebaut in P60.

### J53 Wie heißen die Stimmen in der Auswahl?
**Lage, gesehen mit P61:** Die Stimmenwahl im Profil zeigt die Namen, die das
Gerät meldet, wie die PWA die Namen des Browsers zeigt. Auf dem iPhone sind
das Vornamen („Anna“, „Helena“). Android meldet technische Namen wie
`de-de-x-deb-local` oder `de-de-x-nfh-network`, mit denen niemand etwas
anfangen kann.
**Möglichkeiten:**
1. Die Namen des Geräts, wie die PWA (so gebaut).
2. Auf Android durchzählen: „Stimme 1“, „Stimme 2“, mit dem Zusatz „braucht
   Internet“ für Netzstimmen. Das braucht zwei neue Texte in Deutsch und
   Englisch.
3. Eine Probe zum Anhören neben jeder Stimme, statt sich auf den Namen zu
   verlassen.

**Empfehlung:** 1, bis ein echtes Android-Gerät zeigt, was dort steht. Sind
es die technischen Namen, dann 2; der Umbau ist klein und zurückholbar. 3 ist
schön, aber eine eigene Funktion.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** vorerst die Namen des Geräts, nach der Prüfung am Gerät neu ansehen.

### J54 Was steht auf dem Stempel am Buchdeckel?
**Lage, gebaut mit P62:** Die PWA stempelt „Stadt komplett“ auf den Deckel,
sobald das Stadtsiegel erreicht ist, und das ist bei 80 Prozent der
Geschichten (`screen-wallet.jsx:479-487`, `wltCitySealed`). Daneben stünde
ab P63 „Noch 12 Geschichten“: komplett ist die Stadt dann nicht.
**Möglichkeiten:**
1. „Stadtsiegel“ / „City seal“, der Name aus der Medaillenübersicht, ab 80
   Prozent (so gebaut, Schlüssel `medal.seal`).
2. „Stadt komplett“ erst bei 100 Prozent, das Siegel bleibt bei 80 ohne
   Stempel.
3. Beides: Stempel „Stadtsiegel“ ab 80, „Stadt komplett“ ab 100.

**Empfehlung:** 1. Ein Wort für eine Sache, und es braucht keinen neuen Text.
Rückholbar in einer Zeile.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** „Stadtsiegel“, so gebaut in P62.

### J55 Wohin führt „Auf der Karte suchen“ im Reisebuch?
**Lage, gebaut mit P63:** Die Lücken-Zeile („3 Geschichten in Göttingen
warten noch auf dich“) hat einen Knopf zur Karte. Die PWA schaltet nur auf
den Karten-Reiter (`screen-wallet.jsx:247`); wer in München steht und den
Band Göttingen offen hat, sieht dort keine der fehlenden Geschichten (E-165).
Ähnlich beim Intro aus dem Reisebuch: tippt man darin auf einen Ort, fliegt
die Karte hin.
**Möglichkeiten:**
1. Die Karte fliegt zum Mittelpunkt der Stadt, dann der Reiterwechsel. Beim
   Intro geht es nur auf die Karte, wenn darin ein Ort gewählt wurde (so
   gebaut).
2. Nur der Reiterwechsel wie in der PWA, die Karte bleibt, wo sie war.

**Empfehlung:** 1. Der Knopf verspricht „auf der Karte suchen“, und das geht
nur, wenn die Stadt zu sehen ist. Rückholbar in einer Zeile
(`findVolumeOnMap` in `lib/app/collection/library_links.dart`).

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** die Karte fliegt zur Stadt, so gebaut in P63.

### J56 Was passiert mit der Reiseliste beim Anmelden und Abmelden?
**Lage, gebaut mit P64:** In der PWA gehört die Reiseliste
(`fact_trip_wishlist`) dem Gerät. Beim Abmelden bleibt sie stehen, und wer
sich danach anmeldet, sieht die Reiseziele des Vorgängers (E-168). Im Neubau
gehört sie dem Gast oder einem Konto, das Abmelden löscht die des Kontos.
Offen ist, was beim Anmelden mit der Liste des Gastes passiert.
**Möglichkeiten:**
1. Sie wandert ins Konto, wie die gesammelten Fakten (so gebaut). Danach ist
   die Gast-Liste leer.
2. Sie bleibt beim Gast, das Konto beginnt leer.
3. Die Liste kommt auf den Server und ist auf jedem Gerät dieselbe (braucht
   eine Tabelle, also Dairen).

**Empfehlung:** 1. Wer sich nach dem Merken anmeldet, will seine Städte
behalten. Rückholbar in `TripWishlist.build`
(`lib/features/daily/application/daily_extras_providers.dart`). 3 erst, wenn
jemand mehrere Geräte nutzt.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** die Reiseliste des Gastes geht beim Anmelden ins Konto, so gebaut in P64.

### J57 Liegt der Himmelsdunst über den nahen Ballons?
**Lage, gebaut mit P65:** In der PWA liegen Himmelsverlauf und Vignette über
allen Ballons (`screen-map.jsx:5001-5017`, `zIndex:1` über den Markern). Ein
Ballon am oberen Bildrand steht dort im hellblauen Dunst, im dunklen Modus
unter einem fast schwarzen Rand. Im Neubau sind die Ballons der näheren 150
Meter, die Figur und die Karte unten eigene Flächen über der Karte.
**Möglichkeiten:**
1. Dunst über dem Kartenbild, nahe Ballons, Figur und Karte unten darüber
   (so gebaut). Ferne Ballons liegen wie in der PWA im Dunst.
2. Dunst über allen Ballons wie in der PWA, Figur und Karte unten darüber.

**Empfehlung:** 1. Die nahen Ballons sind die, die man antippt und sammelt;
im Dunst sind sie schwerer zu erkennen, und der Ring am Ziel verlöre seine
Farbe. Rückholbar in einer Zeile (`MapAtmosphere` im `Stack` von
`lib/features/discovery/presentation/pages/map_page.dart` hinter
`FactCollectOverlay` setzen, dann aber auch über der Figur).

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** der Dunst liegt unter den nahen Ballons, so gebaut in P65.

### J58 Creator ohne Foto: drei Schritte statt vier?
**Lage, gebaut mit P66:** Die PWA hat vier Schritte, der erste heißt „Foto &
Ort“. Ohne Foto (D23) stünde dort nur noch die Ortskarte.
**Möglichkeiten:**
1. Drei Schritte: Ort und Wissen auf einer Seite, dann Quelle, dann Vorschau
   (so gebaut). Kopf „Schritt 1/3 · Dein Wissen“.
2. Vier Schritte wie in der PWA, der erste nur mit dem Standort.

**Empfehlung:** 1. Ein Schritt, in dem man nur wartet, bis GPS da ist, ist
leer. Kommt das Foto (D23), wird es wieder der erste Schritt. Rückholbar in
`creator_page.dart`.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** drei Schritte statt vier, so gebaut in P66.

### J59 Creator: was steht da, wenn es keine Münzen gibt, und wohin danach?
**Lage, gebaut mit P66:** Die PWA verspricht 12 Münzen, mit Quelle 17, „nach
der Freigabe“, und sagt, die Geschichte stehe bis dahin als „In Prüfung“ auf
der Karte. Beides gibt es nicht: der Server hat keine Belohnung für
Einreichungen, und auf der Karte steht nichts. Nach dem Einreichen führt die
PWA auf die Karte.
**Möglichkeiten:**
1. Ohne Münzen (so gebaut): „Die Redaktion prüft deine Geschichte. Bis zur
   Freigabe siehst nur du sie, unter „Meine Geschichten“ im Reisebuch.“ Nach
   dem Einreichen „Danke! Deine Geschichte ist eingereicht und wird jetzt
   geprüft.“ und ein Knopf zu „Meine Geschichten“. Englisch in
   `p66-creator.md`.
2. Münzen nach Freigabe einführen (Belohnungsregel, Dairen, Kosten der
   Wirtschaft) und die Texte der PWA behalten.

**Empfehlung:** 1 jetzt. Ob es für freigegebene Geschichten Münzen gibt, ist
eine Frage der Belohnungen und gehört mit D27 zusammen entschieden. Die
Wörter stehen in `app_strings_supplement.dart` und sind schnell geändert.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** Texte ohne Münzen, so gebaut in P66.

### J60 Kiosk schon jetzt, obwohl Gekauftes noch nirgends zu sehen ist?
**Lage, gebaut mit P44b:** Kaufen, Anziehen und Anprobieren gehen. Was man
kauft, sieht man danach aber nirgends: die 3D-Figur kann keine Kleidung
tragen (E-183), Spur, Funkeln, Einband, Rahmen und Titel zeigt noch kein
Bildschirm. Die PWA verspricht unter jeder Kategorie, wo das Teil erscheint
(„Spur hinter dir auf der Karte“ und so weiter), und die Profil-Kachel sagt
„Kleidung für deinen Avatar“. Die Unterzeilen der Kategorien habe ich
deshalb weggelassen und ersetze sie durch einen Satz über der Liste:
„Was du kaufst, gehört dir und bleibt ausgewählt. Zu sehen ist es auf
Karte, Figur, Reisebuch und Profil mit einem der nächsten Updates.“
(englisch in `p44-kiosk.md`). Neues Paket dafür: P44c in `queue.md`.
**Möglichkeiten:**
1. Kiosk jetzt mit diesem Hinweis, P44c vor der Veröffentlichung (so gebaut).
2. Kiosk erst zeigen, wenn P44c fertig ist (Zugänge ausblenden).
3. Ohne Hinweis, wie die PWA.

**Empfehlung:** 1. Münzen ausgeben ist das, worauf die Level-Münzen zielen,
und der Satz verspricht nichts Falsches. 3 wäre wieder ein Versprechen, das
die App nicht hält (E-44). Mit P44c fällt der Satz weg, und die Unterzeilen
der PWA kommen zurück. Zweite Frage dazu: sind dir die neuen Texte recht?
„Kaufen geht mit einem Konto. Ansehen kannst du alles auch so.“, „Der Preis
hat sich gerade geändert, er liegt jetzt bei {n} Coins. Abgebucht wurde
nichts.“, „Der Kauf kam nicht durch. Versuch es noch einmal, doppelt bezahlst
du nicht.“ Alle stehen in `app_strings_supplement.dart`.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** Möglichkeit 1, P44c vor der Veröffentlichung. Die neuen Texte sind vorläufig und liegen Janek noch zum Lesen vor, wie J41 und J42.

**Nachtrag P44c (19.12.2026):** Der Satz über der Liste ist weg. Unter
„Avatar“ und „Profil“ steht wieder die Unterzeile der PWA, weil Figur,
Rahmen und Titel jetzt zu sehen sind. Unter „Karte“ und „Reisebuch“ steht,
bis P44d fertig ist: „Was du hier kaufst, gehört dir und bleibt ausgewählt.
Zu sehen ist es mit einem der nächsten Updates.“ (`kiosk.notVisibleYet`).

**Nachtrag P44d (19.12.2026):** Spur, Funkeln, Einband und Sticker sind zu
sehen, `kiosk.notVisibleYet` ist gelöscht. Unter jeder Abteilung steht die
Unterzeile der PWA. J60 ist damit ganz erledigt.
**Entschieden (22.12.2026, Janek):** so lassen.

### J61 Gekauftes zeigen: Farbe des Titels, Anprobe ohne Drehen
**Lage, gebaut mit P44c:** Die PWA setzt den gekauften Titel in Gold,
`#F5C518` im Pass, `#C99A00` auf der Spielerkarte. Auf dem roten Pass (J47)
erreicht dieses Gold nur etwa 3,9 : 1, `#C99A00` auf Creme etwa 2,3 : 1; beides
unter der Grenze aus P57. Gebaut: Titel im Pass in Weiß wie der Name, in der
eigenen Ranglistenzeile in `ink2` unter dem Namen. Die PWA zeigt den eigenen
Titel nicht in der Zeile, sondern auf der Spielerkarte; die zeigt hier aber,
was andere sehen (P10, D31). Dazu die 3D-Anprobe im Kiosk: sie schaut nach
vorn und lässt sich nicht drehen; die PWA dreht sie per Wischen und lässt sie
einmal winken.
**Möglichkeiten:**
1. So lassen (Weiß, `ink2`, Zeile, feste Vorderansicht).
2. Gold behalten und den Titel auf einen dunklen Grund setzen, etwa als
   kleines Schild.
3. Drehen per Wischen nachbauen (die Figur nimmt heute keine Gesten an, das
   bräuchte eine eigene Geste über dem WebView).
**Empfehlung:** 1 jetzt. 2 ist eine Gestaltungsfrage, die sich lohnt, wenn
Titel für alle sichtbar werden (D31). 3 erst, wenn jemand die Rückseite in der
Anprobe vermisst: Rucksack und Schal sieht man auch auf der Karte.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** so gebaut in P44c.

### J62 Einband Leinen: dunkler als in der PWA?
**Lage, gemessen mit P44d:** Die PWA dunkelt helle Einbände für weiße
Schrift um 35 Prozent ab. Beim Leinen ergibt das `#8C8472`, Weiß darauf
3,7 : 1; in den Chips der Kapitel-Kopfkarte (weißer Schleier) nur noch
3,1 : 1 (E-189). Auch der Zurück-Link auf dem Deckel (Weiß zu 60 Prozent)
fällt im Leinen auf 3,6 : 1 (E-188).
**Möglichkeiten:**
1. Leinen so weit abdunkeln, bis Weiß 6 : 1 erreicht (`#615B4F`, ein
   dunkles Graubraun), Zurück-Link in `smallTextColor` (Weiß zu 85 Prozent)
   auf jedem Deckel.
2. Leinen hell lassen und die Schrift im Leinen dunkel setzen, wie der
   Buchrücken es seit J47 tut.
3. Leinen aus dem Kiosk nehmen.
**Empfehlung:** 1, gebaut. Rückholbar mit einer Zahl. 2 wäre näher am Stoff,
braucht aber eine zweite Schriftfarbe auf Deckel, Kopfkarte und Leser.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** so gebaut in P44d.

### J63 Die Spur zeichnet nur, solange sie angezogen ist
**Lage, gebaut mit P44d:** Die PWA zeichnet den gelaufenen Weg einer Sitzung
immer mit und zeigt ihn, sobald eine Spur angezogen wird; sie zählt daraus
auch Kilometer. Hier entsteht der Verlauf erst mit angezogener Spur und
verschwindet beim Ablegen: wer die Spur mitten im Gang kauft, sieht nur den
Weg ab dann. Einen Kilometerzähler gibt es im Neubau nicht.
**Möglichkeiten:**
1. So lassen: kein Bewegungsverlauf im Speicher ohne sichtbaren Zweck.
2. Wie die PWA immer mitzeichnen (nur im Speicher, nie gesendet).
**Empfehlung:** 1, gebaut. 2 ist eine Zeile, wenn Kilometer kommen.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** so gebaut in P44d.

### J64 Stadtfarbe als Schrift auf dunklem Papier, Orange unter Weiß
**Lage, gemessen mit P67:** Im Leser des Reisebuchs stehen Kategorie, Titel
und Initiale in Stadtfarbe auf dem Papier. Im dunklen Theme ist das
Dunkelblau auf Dunkelbraun: der Titel misst je nach Stadt 1,3 bis 2,5 : 1,
im Einband Tinte 1,03 : 1, die Kategorie bis 1,05 : 1 (E-190). Im hellen
Theme reicht jede Stadt und jeder Einband. Dazu trägt der Knopf „Stadt-Intro
ansehen“ in der Stadtübersicht weißen Text auf einem Verlauf, dessen
oranges Ende `#F07A2A` nur 2,8 : 1 schafft (E-191).
**Möglichkeiten:**
1. Rechnen statt festlegen: die Stadtfarbe bleibt, wo sie reicht, und
   bekommt sonst gerade so viel Weiß beigemischt, bis sie besteht (3 : 1 für
   Titel und Initiale, 4,5 : 1 für die Kategorie). Der Farbton bleibt, die
   Titel werden im Dunkeln heller und etwas blasser, etwa Münchens Titel
   `#4A6B90` statt `#0D3A6B`. Das Orange wird um 10 Prozent dunkler
   (`#D86E26`, 3,4 : 1).
2. Im dunklen Theme die helle Schwester `colorLt` jeder Stadt nehmen.
   Kräftiger, aber für jede Stadt und jeden Einband einzeln zu prüfen.
3. Titel im Dunkeln in Papierweiß, Stadtfarbe nur für Initiale und Pille.
**Empfehlung:** 1, gebaut (`readableInkOn` in
`lib/core/theme/readable_ink.dart`); jede neue Stadt und jeder neue Einband
besteht damit von selbst. Rückholbar in einer Zeile je Stelle.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** Möglichkeit 1, so gebaut in P67.

### J65 Weiße Schrift auf Verläufen: Stadtkugel und Kopf des Rätsels
**Lage, gemessen mit P68:** Die Kontrastprüfung misst jetzt jede Farbe eines
Verlaufs, die unter der Schrift liegt. Zwei Stellen fallen dabei durch, weil
die Schrift in einen zu hellen Teil des Verlaufs reicht:
- Die Zahl auf der Stadtkugel der Karte (18 bis 22 Pixel, fett, Weiß) steht
  zum Teil auf dem Lichtpunkt `#F39C0E`: 2,36 : 1, verlangt sind 3 : 1
  (E-197).
- Die Stationszeile im Kopf des Rätsels („RÄTSEL ZU DIESEM ORT“, 11 Pixel,
  Weiß) reicht bis hinter das Markenrot des Verlaufs: 4,06 : 1 statt 4,5
  (E-199).
**Möglichkeiten:**
1. Den Verlauf so weit ändern, dass die Schrift besteht, und Weiß behalten.
   Kugel: Lichtpunkt 15 Prozent dunkler (`#CF850C` statt `#F39C0E`), die
   Zahl misst 3,11. Rätselkopf: `redFill` statt `red` und der Stop bei 70
   statt 60 Prozent, 4,74; das helle Ende rechts unten bleibt.
2. Die Verläufe wie in der Quelle lassen und die Schrift dunkel setzen. Auf
   dem Orange der Kugel wäre dunkle Schrift kräftiger lesbar, sieht aber
   anders aus als jede andere Marke im Spiel.
3. Den Lichtpunkt der Kugel weiter an den Rand schieben. Reicht für „1“,
   nicht für dreistellige Zahlen (gerechnet 2,8 bei „120“).
**Empfehlung:** 1, gebaut. Die Kugel wirkt etwas wärmer und weniger
golden, der Rätselkopf ist kaum anders. Rückholbar: je eine Konstante in
`lib/core/theme/map_colors.dart` und `puzzle_sheet.dart`.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** so gebaut in P68.

### J66 Abgelehntes Sammeln: Wortlaut der Hinweise
**Lage, gebaut mit P69:** Lehnt der Server ein Sammeln ab, gab es bisher keine
Münzen und keinen Grund (E-120). Jetzt erscheint ein Satz unten über der
Seite. Die PWA hat dafür keinen Text, alle acht Sätze sind neu und vorläufig
(`lib/core/localization/app_strings_supplement.dart`, Schlüssel
`collect.notice.*`). Der wichtigste ist der zur Uhr: „Für diesen Fund gab es
keine Münzen, weil die Uhrzeit deines Handys wohl nicht stimmt. Prüf Datum und
Uhrzeit in den Einstellungen, am besten auf automatisch.“ Dazu Abstand,
ungenauer Standort, Fakt nicht freigegeben, abgemeldet, keine Verbindung,
„gespeichert, aber nicht bestätigt“ und „schon einmal gesammelt“. Englisch
steht daneben. Liste und Zuordnung in `docs/rebuild/p69-sammeln-abgelehnt.md`.
Ein abgelehnter Fakt bleibt gesammelt und wird später ohne Münzen nachgetragen;
deshalb verspricht kein Satz einen zweiten Versuch.
**Möglichkeiten:**
1. Die Sätze so lassen, jeder beginnt mit „Für diesen Fund gab es keine
   Münzen, weil …“ und nennt den Grund.
2. Kürzer und ohne Grund („Dieser Fund hat nicht gezählt.“), der Grund nur
   im Protokoll. Weniger Text, aber die Uhr behebt dann niemand.
3. Wie 1, und zusätzlich bleibt ein abgelehnter Fakt sammelbar, damit der
   Nutzer nach dem Stellen der Uhr noch einmal tippen kann. Das ändert den
   Ablauf der lokalen Sammlung und wäre ein eigenes Paket.
**Empfehlung:** 1, gebaut. Der Grund ist der Zweck des Pakets, und bei der Uhr
kann nur der Nutzer selbst helfen. Option 3 lohnt erst, wenn D13 entschieden
ist: wird das Zeitfenster auf dem Server großzügiger, tritt der Fall kaum noch
auf. Rückholbar: nur Texte.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** so gebaut in P69; die Sätze sind vorläufig, Janek liest sie.
**Entschieden (22.12.2026, Janek):** Wortlaut so lassen.

### J67 Konto löschen ohne App: Frist und Nachweis
**Lage:** Google Play verlangt eine Webseite, über die man sein Konto ohne App
löschen lassen kann (P14b). Der Text steht in `docs/store/konto-loeschen.md`, der
Weg ist eine E-Mail. Das Team kann ein fremdes Konto heute aber nicht löschen:
`delete_my_account()` nimmt nur das Konto aus dem Token, und „Delete user“ im
Supabase-Dashboard scheitert an `on delete restrict`. Offen ist außerdem, welche
Frist die Seite nennt und wie wir prüfen, dass eine Anfrage wirklich vom Konto
kommt.
**Möglichkeiten:**
1. E-Mail von der Adresse des Kontos, erledigt innerhalb eines Monats
   (Höchstfrist nach Art. 12 Abs. 3 DSGVO). Ausgeführt mit einem SQL-Skript, das
   die Kontokennung als Token-Inhalt setzt und dieselbe Funktion aufruft. Dairen
   prüft das am echten Projekt.
2. Wie 1, aber mit kürzerer Zusage, etwa 7 Tage.
3. Eine Webseite mit Anmeldung, die selbst `delete_my_account()` aufruft. Keine
   Handarbeit im Team, dafür muss außerhalb dieses Repos gebaut werden.
**Empfehlung:** 1. Solche Anfragen werden selten sein, ein Monat hält die
gesetzliche Frist ein, und gelöscht wird mit genau der getesteten Funktion. Kommt
eine Mail nicht von der Kontoadresse, schreiben wir an die Kontoadresse und
löschen erst nach Bestätigung.

**Entschieden (19.12.2026, nach Janeks Regel wie empfohlen):** Möglichkeit 1.
Das Skript schreibt und prüft Dairen am echten Projekt; bis dahin geht die Seite
nicht online.

### J68 Was sagt die App, wenn die Datenschutzerklärung nicht aufgeht?
**Lage:** Seit P72 öffnet ein Tipp auf die Datenschutzerklärung (Registrierung
und Profil) die Seite im Browser. Ist keiner da oder lehnt das Gerät ab, zeigt
die App unten eine kurze Meldung. Die PWA kennt den Fall nicht, sie öffnet einen
Browser-Tab. Der Text ist vorläufig, Schlüssel `legal.privacyOpenFailed`:
„Die Datenschutzerklärung ließ sich nicht öffnen. Du findest sie unter
fact-cityguide.netlify.app/privacy.html.“ Englisch: „Couldn't open the privacy
policy. You can find it at fact-cityguide.netlify.app/privacy.html.“
**Möglichkeiten:**
1. So lassen: die Adresse steht in der Meldung, man kann sie abschreiben.
2. Kürzer, ohne Adresse („Die Seite ließ sich nicht öffnen.“).
**Empfehlung:** 1. Wer keinen Browser hat, braucht die Adresse, sonst ist die
Meldung eine Sackgasse.
**Entschieden (22.12.2026, Janek):** Wortlaut so lassen.

### J69 Zielgruppe und Mindestalter
**Lage:** Beide Stores fragen nach Zielgruppe und Altersfreigabe. Ein Stadtspiel
mit Figur und Münzen kann für Google kindlich wirken; unter 13 gilt die strenge
Families-Richtlinie. In Deutschland braucht die Einwilligung in die
Datenverarbeitung unter 16 die Eltern (DSGVO Art. 8).
**Entschieden (21.12.2026, Janek):** Zielgruppe ab 16. Die App lässt sich das
bei der Registrierung bestätigen (P90).
**Gebaut (22.12.2026, P90):** eigenes Kästchen, Wortlaut vorläufig (J82);
ein Nachweis auf dem Server ist D34.

### J70 Kontoart und Anbieter in den Stores
**Lage:** Renova Studio ist ein Kleingewerbe. Apple nimmt Einzelunternehmen nur
als Person auf, Handelsnamen nicht.
**Entschieden (21.12.2026, Janek):** Die App läuft unter Janeks Namen und gehört
ihm. Google Play: das bestehende Privatkonto, also Pflichttest mit 12 Testern
über 14 Tage. Apple: Anmeldung als Person. Die eigene Adresse darf öffentlich
im Store stehen (DSA-Händlerangaben).

### J71 Endgültige App-Kennung
**Lage:** Die Kennung lässt sich nach dem ersten Upload nicht mehr ändern. Heute
gibt es drei: Android `de.factapp.fact_app`, iOS `de.factapp.factApp`, Deep Link
`de.factapp.fact`. Eine Kennung in umgekehrter Domain-Schreibweise sollte zu
einer Domain passen, die uns gehört.
**Offen an Janek:** Welche Domain hat die bestehende Website? Ist in der Play
Console schon eine App angelegt oder ein Build hochgeladen?
**Antwort Janek (21.12.2026):** In der Play Console ist noch keine App angelegt.
Die Kennung ist also frei wählbar. Offen bleibt die Domain.
**Empfehlung:** Eine einzige Kennung für Android und iOS, passend zur eigenen
Domain, festgelegt vor dem ersten Upload (P81).
**Entschieden (22.12.2026, Janek):** Die Website ist `www.fact-guide.com`. Die
App-Kennung wird `com.factguide.app` für Android und iOS (Bindestrich ist bei
Android nicht erlaubt). Daraus folgt der Passwort-Rücksprung
`com.factguide.app://passwort-neu` (D5). Support-Adresse
`support@fact-guide.com`, legt Janek bei Hostinger an (P81, P89).

### J72 „Konto löschen“ per E-Mail: Wortlaut, Adresse und Frist
**Lage:** Dairen lässt den Löschweg aus P14 nicht live gehen (D10). Seit P73
ruft „Konto löschen“ den Server deshalb nicht mehr, sondern erklärt den Weg per
E-Mail und öffnet auf Wunsch eine vorbereitete Mail. Der Eintrag bleibt, weil
beide Stores ihn in der App verlangen. Alle Texte sind vorläufig
(`app_strings_supplement.dart`, `profil.deleteByMail*`, `profil.deleteMail*`):
- Titel „Dein Konto löschen“ / „Delete your account“.
- „In der App geht das gerade noch nicht. Schreib uns eine E-Mail an
  {address}, am besten von der Adresse, mit der du bei FACT angemeldet bist.
  Wir löschen dein Konto innerhalb eines Monats und schreiben dir, sobald es
  erledigt ist.“ Darunter die bekannten Sätze, was verloren geht und was
  bleibt.
- Knopf „E-Mail schreiben“ / „Write an email“; ohne Mailprogramm „Das
  E-Mail-Programm ließ sich nicht öffnen. Schreib uns bitte an {address}.“
- Die Mail: Betreff „Konto löschen“, Text „Bitte löscht mein FACT-Konto.“ und
  eine Zeile „Mein Username:“.

**Offen an Janek:**
1. **Die Adresse** (`[Kontakt-E-Mail]` in `docs/store/konto-loeschen.md`).
   Heute steht `kontakt@fact.invalid` in `lib/services/links/legal_links.dart`,
   eine Adresse, die nie zugestellt wird. Vor dem ersten Upload ersetzen.
2. **Die Frist** (`[Bearbeitungsfrist]`). Die App sagt „innerhalb eines Monats“,
   wie in J67 entschieden.
3. **Der Wortlaut**, Deutsch und Englisch.

**Empfehlung:** Eine Adresse, die jemand wirklich liest, und der Wortlaut wie
oben. Die Zusage ist erst ehrlich, wenn das Team ein fremdes Konto auch löschen
kann (J67, D10, E-209); das muss vor dem Store-Start stehen. Sobald Dairens
neuer Löschweg live ist, wird `inAppAccountDeletionLive` in
`lib/app/account/account_deletion.dart` auf `true` gesetzt, und die App löscht
wieder selbst.
**Teilweise entschieden (22.12.2026):** Adresse ist `support@fact-guide.com`
(J71), Frist ein Monat (J67). Der Wortlaut bleibt vorläufig, bis Janek ihn liest.
**Wortlaut entschieden (22.12.2026, Janek):** so lassen.

### J73 Backups ohne Pro-Tarif
**Lage:** Tägliche Backups gibt es bei Supabase erst im Pro-Tarif (25 USD im
Monat). Heute gibt es gar keine.
**Entschieden (21.12.2026, Janek):** vorerst kein Pro-Tarif, eventuell auch beim
öffentlichen Start noch nicht. Stattdessen kostenlos: ein vollständiger
`pg_dump` von Hand vor dem Deploy und ein nächtlicher, verschlüsselter Dump an
einem privaten Ort, nie im öffentlichen Repository. Steht in
`docs/handover/dairen-todo.md`.

### J74 Archivierte Fakten
**Entschieden (21.12.2026, Janek):** Wer einen später archivierten Fakt gesammelt
hat, behält ihn samt Münzen (P92).
**Umgesetzt (P92, 22.12.2026):** `archive_fact` für die Redaktion. Sammlung,
Münzen, XP, Punkte und Medaillen bleiben, getestet in `91_archivieren`. Wie der
Fakt dann für den Sammler aussieht: J79.

### J75 Sprachen, endgültige Fassung
**Entschieden (21.12.2026, Janek):** Jeder Fakt, jedes Rätsel und jeder Hinweis
gibt es in jeder Sprache der App, heute Deutsch und Englisch. Alle sehen alles in
ihrer Sprache. Keine Ausnahme „nur Deutsch“, kein deutscher Rückfall. Ersetzt die
Zwischenfassung; P78 entfällt.

### J76 Mailversand für Bestätigung und Passwort
**Lage:** Der eingebaute Versand von Supabase schickt nur an Teammitglieder.
Kostenlos: Brevo (300 am Tag, EU) oder Resend (100 am Tag, 3.000 im Monat, USA).
Der Wechsel ist später nur ein Eintrag in Supabase.
**Empfehlung:** Brevo zum Start. **Offen an Janek.**

### J77 Absturzberichte
**Entschieden (22.12.2026, Janek):** Sentry, kostenloser Tarif mit Speicher in
der EU, ohne personenbezogene Daten. Neues Paket freigegeben. Der Schlüssel
(DSN) kommt beim Bauen hinein, nie ins Repository (P88).

### J45 Zu blasse Schrift: welche Farben bekommen Texte?
**Lage, gemessen mit P20:** Flutter prüft in Tests den Kontrast nach WCAG
(4,5 : 1 für normale Schrift, 3 : 1 ab 18 Punkt). Auf Karte, Akte,
Reisebuch, Profil, Daily und Anmeldung fallen rund fünfzig Texte durch, alle
wegen der Farben der PWA, nicht wegen des Baus. Auf dem cremefarbenen
Hintergrund (`#FDF5E8`) misst die leise Schrift `ink3` 3,1 : 1, Rot als
Schrift („Direkt lesen“, Links) 3,9 : 1, das dunkle Gold der Überschrift
„GESCHICHTE DES TAGES“ 2,4 : 1, Weiß auf rotem Knopf 4,2 : 1. Im dunklen
Modus misst `ink3` 3,5 : 1. Viele dieser Texte sind 8 bis 11 Pixel klein.
**Möglichkeiten:**
1. Eigene Textfarben für Schrift auf hellem Grund, Flächen bleiben wie sie
   sind: `ink3` als Schrift etwa `#7A6440` (5,2 : 1), Rot als Schrift
   `#C02E0A` (5,3 : 1), Gold als Schrift `#8A6A00` (4,7 : 1). Knöpfe und
   Punkte behalten das bekannte Rot und Gold.
2. Farben lassen und kleine Texte größer oder fetter setzen, bis sie als
   große Schrift zählen (3 : 1).
3. So lassen, wie die PWA aussieht.

**Empfehlung:** 1. Der Charakter (Creme, Rot, Gold) bleibt, nur Schrift wird
lesbar, auch draußen in der Sonne, wo die App benutzt wird. 2 ändert das
Layout überall. Die Prüfung `textContrast` ist in den Tests bis zur
Entscheidung ausgesetzt (`test/support/accessibility.dart`), danach läuft sie
auf allen sechs Seiten.

**Entschieden (18.12.2026, nach Janeks Regel wie empfohlen):** eigene, dunklere Textfarben, Flächen und Knöpfe bleiben. Paket P57. Die Farbwerte sieht Janek am Gerät und kann sie dort noch ändern.

**Gebaut (P57, 18.12.2026):** `ink3Text` `#745E3E`, `redText` `#C02E0A`, `goldText` `#846500`, Weiß auf `redFill` `#DC360D` (4,6 : 1); dunkel `#958C82`, `#F2522A`, `#C49A0A`. Tabelle mit Messwerten in `docs/rebuild/p57-kontrast.md`. Was auf farbigen Markenflächen steht, ist J47.

### J46 Android verlangt 48 Pixel große Tippflächen, die PWA hat 44
**Lage, gemessen mit P20:** Die runden Knöpfe (Standort, Zurück, Merken) und
die Wahlchips im Profil (DE/EN, Normal/Groß) sind 44 × 44 Pixel groß. Das ist
Apples Maß, und die prüfen jetzt alle Tests. Googles Richtlinie verlangt 48.
Was darunter lag, auch für Apple (Eingabefelder der Anmeldung nur 20 Pixel
hoch, „ZEIGEN“ 37 × 13, „Konto erstellen“ 18 hoch), ist schon behoben (E-155).
**Möglichkeiten:**
1. Unsichtbare Tippfläche auf 48 vergrößern, die sichtbaren Knöpfe bleiben
   44. Abstände verschieben sich um bis zu 4 Pixel.
2. Knöpfe sichtbar auf 48 vergrößern, nur auf Android.
3. Bei 44 bleiben.

**Empfehlung:** 1. Leichter zu treffen, ohne dass sich das Bild ändert. Die
Prüfung `androidTapTarget` ist bis zur Entscheidung ausgesetzt; der Umbau
steht als Teil von P57 in der Warteschlange.

**Entschieden (18.12.2026, nach Janeks Regel wie empfohlen):** unsichtbare Tippfläche 48, sichtbar bleibt 44. Paket P57.

**Gebaut (P57, 18.12.2026):** Standort, Zurück, Merken und die Wahlchips mit unsichtbarem Rand, dazu Felder und Links von Anmeldung und Registrierung. Sichtbar wuchsen nur Eingabeboxen (2 bis 4 Pixel), Liste in `docs/rebuild/p57-kontrast.md`.

### J47 Schrift auf farbigen Markenflächen
**Lage, gemessen mit P57:** Drei Stellen bestehen den Kontrast nicht, und eine
dunklere Textfarbe hilft dort nicht, weil die Schrift weiß oder golden auf
einer farbigen Fläche steht:
- die Kopfkarte des Reisebuchs: weiße und goldene Schrift auf dem Verlauf von
  Hellorange `#FF8A55` nach Rot, gemessen 2,0 bis 3,4 : 1. Selbst volles Weiß
  bestünde erst auf einem Rot ab etwa `#DC360D`, Gold auf Rot bei kleiner
  Schrift gar nicht;
- die Buchrücken: Bandnummer und Zähler in halbtransparentem Weiß (2,7 bis
  3,9 : 1). Unter den zwölf Städtefarben sind helle (Gelb `#F5C518`, Grün
  `#34D399`, Hellblau `#38BDF8`), auf denen auch volles Weiß zu blass ist;
- die Ortszeile auf dem Bild der Akte, Weiß 40 % (2,2 : 1). Sie steht dort,
  wo das Bild in den hellen Grund übergeht.
In den Tests sind genau diese Teilbäume bis zur Entscheidung ausgenommen
(`textAwaitingDecision`), alles andere auf den Seiten wird geprüft.
**Möglichkeiten:**
1. Kopfkarte im Verlauf dunkler (Rot statt Hellorange, etwa `#C0340C` nach
   `#8E1E05`), Zahlen weiß statt gold; Buchrücken wählen Weiß oder dunkle
   Schrift je nach Helligkeit der Stadtfarbe; Ortszeile auf dem Bild deckend
   weiß mit leichtem Schatten.
2. Flächen lassen, Schrift dort größer und fett (3 : 1 reicht dann). Hilft
   bei der Kopfkarte nur teilweise.
3. So lassen; die Stellen sind Zierde, die Zahlen stehen auch anderswo.

**Empfehlung:** 1. Die Kopfkarte ist das Erste, was man im Reisebuch liest,
und draußen in der Sonne heute kaum lesbar. Der Charakter (Rot, Gold auf den
Münzen) bleibt. Die Farbwerte gehören Janek, deshalb nicht ohne Ja gebaut.

**Entschieden (18.12.2026, nach Janeks Regel wie empfohlen):** Möglichkeit 1, Paket P58. Janek sieht die Farben am Gerät und kann sie dort noch ändern.

**Gebaut (P58, 18.12.2026):** Kopfkarte `#B8300A` nach `#8E1E05` (etwas dunkler als vorgeschlagen, weil `#C0340C` unter den Chips nur 4,3 : 1 hielt), Zahlen und Kopfzeile deckend weiß. Buchrücken: Weiß, nur Weimar (Ocker `#9A7C10`) dunkel `#1A1208` auf heller Zählerplatte. Ortszeile deckend weiß mit Schatten auf einer Unterlage Schwarz 55 %. Messwerte in `docs/rebuild/p57-kontrast.md`, Abschnitt 4; `textAwaitingDecision` ist entfernt.

### J48 Gast meldet sich mitten in einer Schnitzeljagd an
**Lage, gebaut mit P21b:** Eine laufende Jagd gehört seit E-158 zu einem Konto
(vorher galt sie fürs ganze Gerät, ein anderes Konto hätte sie nach einem
Neustart übernommen). Offen war, was passiert, wenn ein Gast mitten in der Jagd
ein Konto anlegt oder sich anmeldet.
**Möglichkeiten:**
1. Die Jagd wandert mit ins Konto, man spielt einfach weiter.
2. Die Jagd endet beim Anmelden.

**Empfehlung:** 1. Wer sich unterwegs anmeldet, will nicht von vorn anfangen;
die Geschichte des Tages hält es genauso (Gast rät, gibt beim Anmelden ab).

**Entschieden (18.12.2026, nach Janeks Regel wie empfohlen):** 1, gebaut in P21b.

### J44 Sprechblasen am Tagesballon
**Lage, gebaut mit P54:** Der goldene Ballon steht neben der Figur, mit Schild
„Heute“ oder „Mehr“, er schwebt und pulst. In der PWA spricht er außerdem:
beim allerersten Mal „Jeden Morgen schwebt hier eine neue Geschichte. Tipp
drauf!“ (6,5 s), danach einmal am Tag „Heute: München“ (3,5 s). Dazu dreht
sich sein Kopf alle fünf Sekunden wie eine Münze und ein Glanz läuft darüber.
Gebaut ist das nicht. Die Blasen sind in der PWA für Screenreader
ausgeblendet (`aria-hidden`), die Erklärung hört dort also niemand (E-153).
**Möglichkeiten:**
1. Blasen nachbauen, mit Vorlesetext, als kleines eigenes Paket. Drehen und
   Glanz weglassen.
2. Blasen und Drehen nachbauen wie in der PWA.
3. So lassen: Schild und Pulsring reichen.

**Empfehlung:** 1. Die erste Blase erklärt, was der Ballon ist; ohne sie
tippt ein Neuling ihn vielleicht nie an. Das Drehen kostet Akku und sagt
nichts Neues. Texte gibt es schon (`daily.balloon.intro`,
`daily.balloon.today`).

**Entschieden (18.12.2026, nach Janeks Regel wie empfohlen):** Sprechblasen mit Vorlesetext, ohne Drehen. Paket P56.
### J43 Was zählt die Wochenrangliste, und welcher Platz steht im Reisebuch?
**Lage, gebaut mit P24:** Die PWA zählt in der Woche gesammelte Geschichten
und zeigt „N Geschichten“. Hier zählt jede Liste Punkte, wie die Gesamtliste
seit P10 („N Punkte“, eine Geschichte bringt 10, D8). Kommt für Rätsel einmal
ein Punktwert dazu, zählt er mit. Die Pille im Reisebuch zeigt jetzt wie in
der PWA den Platz global in dieser Woche; bisher war es global gesamt.
**Möglichkeiten:**
1. Punkte in allen Listen, Pille global und Woche (so gebaut).
2. In der Woche Geschichten zählen wie die PWA, gesamt Punkte.
3. Pille global gesamt wie bisher.

**Empfehlung, so gebaut:** 1. Eine Einheit in allen Listen, sonst steht unter
„Woche“ eine andere Zahl als unter „Gesamt“ für dieselbe Geschichte. Die
Pille folgt der PWA; jeden Montag fängt sie neu an, das macht sie lebendig.
Neue Texte gibt es keine.
**Entschieden (18.12.2026, nach Janeks Regel wie empfohlen):** 1.

### J42 Medaillen ohne Grundlage auf dem Server, und Gäste
**Lage, gebaut mit P23:** Die PWA zeigt sieben Medaillen und rechnet sie am
Gerät, auch für Gäste. Hier entscheidet der Server. Daraus folgen drei Fragen.
Erstens: Fußgänger (Kilometer) und Teamspieler (Gruppenrunden) kann in v1
niemand verdienen, der Server kennt weder Wege noch Gruppen (E-148). Zweitens:
Gäste haben keine Medaillen; sie sehen den Satz „Medaillen verdienst du mit
einem Konto.“ (Englisch: „You earn medals with an account.“), dazu bei einem
Ladefehler „Die Medaillen ließen sich nicht laden. Hast du gerade Netz?“.
Drittens: der Stadtkenner ist ein Anteil am heutigen Katalog. Kommen in einer
Stadt Geschichten dazu, kann das Stadtsiegel wieder weggehen, wie in der PWA.
**Möglichkeiten:**
1. Fußgänger und Teamspieler ausblenden, bis es die Daten gibt; Satz für Gäste
   wie oben; Stadtkenner bleibt ein Anteil.
2. Beide grau mit „kommt bald“ zeigen.
3. Das Stadtsiegel einmal erreicht behalten (braucht eine Tabelle je Stadt).

**Empfehlung, so gebaut:** 1. Eine Medaille, die man nicht bekommen kann, ist
dieselbe Enttäuschung wie bei den Trophäen (E-95). Beim Siegel wäre Behalten
freundlicher, kostet aber eine Tabelle und Arbeit beim Löschen; das lohnt erst,
wenn Städte wirklich wachsen.
**Texte:** bitte die zwei Sätze lesen, sie stehen in
`app_strings_supplement.dart`.
**Entschieden (18.12.2026, nach Janeks Regel wie empfohlen):** 1. Offen bleibt nur das Lesen der Texte.
**Texte bestätigt (22.12.2026, Janek):** so lassen.

### J41 Wo öffnet man die Geschichte des Tages?
**Lage, gebaut mit P22:** In der PWA führen fünf Wege hinein: ein goldener Ballon
neben der Figur, eine Karte unten auf der Karte, die Zeile „Heute“ im Reisebuch,
„Schon gelesen“ je Stadt und ein Schalter im Profil. Gebaut ist die Zeile im
Reisebuch. Dazu kommen vier neue Texte für Fehler und Leere, die es in der PWA
nicht gab (sie las alles aus dem Bündel): „Die Geschichten ließen sich nicht
laden“, „Deine Antwort ist noch nicht angekommen“, „Die letzte Geschichte gibt
es nicht mehr“, „Gerade gibt es noch keine Geschichte“.
**Möglichkeiten:**
1. Ballon und Karte auf der Karte als eigenes Paket nach P24, mit Schalter im
   Profil. „Schon gelesen“ kommt mit dem Stadt-Intro.
2. Nur die Zeile im Reisebuch für v1.
3. Ein eigener Platz in der Tab-Leiste.

**Empfehlung:** 1. In der PWA ist der Ballon der Haupteingang, im Reisebuch sucht
die Geschichte niemand. Bis dahin bleibt es bei der Zeile.
**Entschieden (18.12.2026, nach Janeks Regel wie empfohlen):** 1, Paket P54.
**Texte:** bitte einmal lesen, sie stehen in `app_strings_supplement.dart`.
**Gebaut (P54, 18.12.2026):** Ballon, Karte unten und Schalter im Profil, mit
den Texten der PWA; neue Texte brauchte es nicht. Offen bleiben die
Sprechblasen (J44).
**Texte bestätigt (22.12.2026, Janek):** so lassen.

### J40 Soll die Karte zu einem gemerkten Fakt fahren?
**Lage, gesehen mit P09c (E-138):** Im Reisebuch steht jetzt „Gemerkt“. Tippst du dort auf
einen Fakt, den du noch nicht hast, öffnet sich seine Akte über der Karte. Schließt du sie,
zeigt die Karte deinen eigenen Standort. Wo der Fakt liegt, siehst du nicht.
**Möglichkeiten:**
1. Die Karte fährt beim Öffnen zum Fakt und bleibt dort, bis du sie bewegst oder auf
   den Standort-Knopf tippst.
2. Zusätzlich steht in der Akte „Auf der Karte zeigen“.
3. So lassen. Zum Hinlaufen gibt es in der Akte schon den Knopf.

**Empfehlung:** 1. Wer sich etwas merkt, will meistens hin, und dann ist die erste Frage,
wo es liegt.
**So gebaut mit P53 (16.12.2026):** 1. Dazu steht unten auf der Karte das Kärtchen des
Fakts mit „Weg zeigen“, wie nach dem Stadt-Intro. Ein neuer Befehl war nicht nötig, den
Flug gab es schon.

### J39 Wo stehen die Rätsel zu einem Fakt?
**Lage:** In der PWA gibt es Rätsel nur in der Schnitzeljagd. Seit P21 kann man sie auch
einzeln lösen und bekommt einmal 10 Coins. Dafür brauchen sie einen Platz.
**Möglichkeiten:**
1. Unten in der Akte, sobald der Fakt gesammelt ist.
2. In der Akte auch vorher, dann aber verschlossen.
3. Zusätzlich im Reisebuch. Dort kann man sie auch zu Hause lösen.

**Empfehlung:** 1. Viele Fragen lassen sich nur vor Ort beantworten, und die Akte liest
man, wenn man gerade davorsteht. Wer die Frage zu Hause im Buch findet, verbraucht seine
zwei Versuche mit Raten. **Bis dahin gebaut:** 1.
**Entschieden (22.12.2026, Janek, wie empfohlen):** 1, Rätsel nur vor Ort in der Akte.

### J38 Wie sollen die Kategorien heißen?
**Lage, gesehen mit P48 (E-130):** App und Datenbank benennen fünf Kategorien
verschieden. Die Nutzer sehen überall den Namen aus der App.

| In der App | In der Datenbank |
|---|---|
| Historisch | Geschichte |
| Kunst & Kultur | Kultur |
| Mythos | Mythen & Legenden |
| Geografie | Geografie & Natur |
| Kulinarik | Kulinarisch |

**Möglichkeiten:**
1. Die Namen der App gelten, Dairen trägt sie in der Datenbank nach.
2. Die Namen der Datenbank gelten, ich ändere die Texte der App.
3. So lassen.

**Empfehlung:** 1. Die Namen der App sind kürzer und passen in die Pille und auf die
Karte. Wer Fakten pflegt, liest dann dasselbe Wort wie der Nutzer. **Bis dahin
gebaut:** die App zeigt ihre eigenen Namen, die Farbe hängt nicht mehr daran.
**Entschieden (22.12.2026, Janek, wie empfohlen):** 1, die Namen der App.

### J37 Soll „Das bist du“ auch beim allerersten Start kommen?
**Lage, gesehen mit P46:** Beim ersten Start läuft das Tutorial, bevor die App nach
dem Standort fragt. Ohne Standort gibt es noch keine Figur, also fällt „Das bist du“
weg und das Tutorial zählt bis 3. Alle vier Schritte sieht nur, wer es später im
Profil noch einmal startet.
**Möglichkeiten:**
1. So lassen.
2. Erst nach dem Standort fragen, dann das Tutorial zeigen.

**Empfehlung:** 1. Die eigene Figur erkennt man auch ohne Erklärung, und eine
Standort-Abfrage als allererstes Bild schreckt ab.
**Entschieden (22.12.2026, Janek, wie empfohlen):** 1.

### J33 Wo willst du die Teststadt ausprobieren?
**Lage:** Die Teststadt liegt in Göttingen. Von den Testdaten gibt es nur dort
Geschichten auf Deutsch und Englisch, aus München keine einzige. Sammeln kann man erst ab 50 Metern. Wer nicht in Göttingen
ist, sieht sie auf der Karte, kann dort aber nichts sammeln.
**Möglichkeiten:**
1. Im Emulator mit gesetztem Standort testen (P46), und am echten Handy nur Karte,
   Texte und Profil.
2. Dieselben Geschichten an Orte in deiner Nähe legen. Du kannst dann richtig laufen
   und sammeln, die Texte passen aber nicht zum Ort, und Rätsel wie „Lies die Tafel“
   sind dort nicht lösbar.
3. Nach Göttingen fahren.

**Empfehlung:** 2, wenn du am echten Handy testen willst, denn Ankommen, Kompass und
Vibration zeigt kein Emulator. Schick mir dann zehn Punkte auf der Karte, zu denen
du gern läufst. **Bis dahin gebaut:** Göttingen.
**Erledigt (22.12.2026):** Es gibt keine Teststadt in Produktion mehr (Dairen,
PR #72; Janek, `antworten-janek-2026-12-21.md` 2.2). Getestet wird mit echten
Pipeline-Fakten in München.

### J20 Woher kommen die Bilder der Stadt-Intros?
**Lage:** Die 16 Bilder liegen bei Wikimedia und werden, wie in der PWA, bei
jedem Nutzer direkt von dort geladen. Drei Dinge sprechen auf Dauer dagegen:
Wikimedia drosselt (beim Prüfen kamen für sieben Städte Antworten „zu viele
Anfragen“), das Bild zu Rom ist das Original mit 4 MB, und die IP-Adresse der
Nutzer geht an einen Dritten, was in die Datenschutzerklärung gehört.
**Möglichkeiten:** so lassen, die Bilder in unseren eigenen Speicher legen, oder
sie mit der App ausliefern (funktioniert auch ohne Netz, macht sie größer).
**Empfehlung, geändert am 16.12.2026:** die 16 Bilder verkleinert mit der App
ausliefern, mit demselben Bildnachweis. Das braucht keinen Speicher und geht
ohne Netz. Ein neues Stadt-Intro braucht ohnehin ein App-Update, weil auch sein
Text in der App steckt. Janek hat nachgefragt, seine Antwort steht aus.
**Bis dahin gebaut:** wie in der PWA, ohne Bild bleibt ein Farbverlauf stehen.
Einzelheiten in `docs/rebuild/p42-p43-staedte.md`.
**Entschieden (22.12.2026, Janek: „so wie du es am besten hältst“):** die 16
Bilder verkleinert mit der App ausliefern, mit Bildnachweis (P95).
**Gebaut am 22.12.2026:** alle 16 liegen in der App, drei davon durch
gemeinfreie Bilder ersetzt. Einzelheiten in `docs/rebuild/p95-stadtbilder.md`,
neue Fragen J89 und J90.

### J30 Kostet ein Hinweis beim Rätsel Münzen?
**Lage:** Wer bei einem Rätsel nicht weiterkommt, kann sich einen Hinweis zeigen
lassen, je nach Rätsel bis zu drei nacheinander. In der PWA ist der Tipp zum
Rätsel kostenlos, das steht sogar auf dem Knopf. Die 20 und 30 Münzen dort gelten
für etwas anderes, nämlich für Hinweise auf den Weg zur nächsten Station. Ein
gelöstes Rätsel bringt bald 10 Münzen (J24).
**Möglichkeiten:**
1. Alle Hinweise kostenlos, wie in der PWA.
2. Der erste kostenlos, jeder weitere 3 Münzen. Auch mit allen dreien bleiben von
   den 10 Münzen noch 4 übrig.
3. Wie beim Weg 0, 20 und 30. Wer alle drei nimmt, zahlt fünfmal so viel, wie
   das Rätsel einbringt.

**Empfehlung:** 1 für den Start. Wer vor Ort steht und nicht weiterkommt, soll
weiterspielen statt aufgeben, und Münzen kann man noch nirgends sonst ausgeben
(Kiosk, J3). Gäste sehen keine Hinweise, sie können Rätsel auch nicht lösen.
**Bis dahin gebaut:** 1. Umstellen ist ein SQL-Befehl ohne App-Update. Wer einen
Hinweis schon offen hat, zahlt nie nach. Einzelheiten in
`docs/rebuild/p15-hinweise.md`.
**Entschieden (22.12.2026, Janek):** Hinweise kosten keine Münzen. Wer Hinweise
nimmt, bekommt für das Rätsel weniger: 10 Münzen ohne Hinweis, 7 mit einem, 4
mit zwei, nie weniger als 1. Gebaut am Server im gebündelten Datenbank-PR (P91).

### J31 Wer übersetzt die alten Geschichten und Rätsel?
**Lage:** Seit du Englisch zur Grundsprache gemacht hast, erscheint nur noch, was
es auf Deutsch und Englisch gibt. Vom alten Bestand erfüllen das 17 von 710
Geschichten und kein einziges der 828 Rätsel. Verloren ist nichts, aber
veröffentlichen lässt sich der Rest erst mit Übersetzung. Aus München ist keine
Geschichte dabei.
**Möglichkeiten:**
1. Alte Inhalte liegen lassen. Die neu erzeugten Fakten kommen gleich in beiden
   Sprachen, mit Rätseln und Hinweisen.
2. Die besten alten Geschichten maschinell übersetzen und gegenlesen, zuerst
   München.
3. Alles übersetzen.

**Empfehlung:** 1, weil du die Fakten ohnehin neu erzeugst. Wichtig ist dann nur,
dass die Erzeugung von Anfang an beide Sprachen liefert.
**Bis dahin gebaut:** für die Testdaten habe ich 28 Göttinger Rätsel selbst
übersetzt. Bevor sie in der Teststadt (P45) landen, sollte jemand sie lesen.

## Beantwortet

- 16.12.2026, J34, J35 und J36 nach Empfehlung (Funde aus P46, Umsetzung P50):
  die Akte zeigt die echte Kategorie mit ihrer Farbe. „Gruppe“ und
  „Mit Einladungscode beitreten“ verschwinden bis zur Gruppen-Jagd, und die
  Texte versprechen keine Freunde; Tutorial-Schritt 3 heißt „Schnitzeljagd“ mit
  „Unten bei ‚Spielen‘ startest du eine Schnitzeljagd durch die Stadt.“ Auf dem
  Buchdeckel wird die Schrift fast weiß, die kleinsten Wörter zwei Punkt größer.
- 16.12.2026, J32 nach Empfehlung erledigt: Tutorial-Schritt 4 heißt auf Englisch
  „Your Travel Book keeps every story you've collected.“, wie der Reiter.
- 16.12.2026, Janek, J1 bis J29 ohne J20: „alles andere passt“, also überall die
  Empfehlung. Der Wortlaut steht unten unter „Nach Empfehlung entschieden“. Was
  dadurch noch zu bauen ist: P41, P44 und P47 in `docs/rebuild/queue.md`.
- 16.12.2026, Janek, D1 hat sich erledigt: „Testdaten in der Produktion sind
  schon in Ordnung.“ Es braucht kein eigenes Testprojekt. Eine löschbare
  Teststadt kommt in die Live-Datenbank (P45). Die Nummer bleibt frei.
- 16.12.2026, J17 hat sich erledigt (Abmelden ohne Netz): Funde, die der Server
  noch nicht bestätigt hat, bleiben am Gerät unter dem Konto liegen und gehen
  beim nächsten Anmelden hoch. Kein neuer Text nötig. Die Nummer bleibt frei.
- 15.12.2026, Janek: Runde 1 und 2 nach Empfehlung, siehe
  `docs/rebuild/queue.md`, Abschnitt „Entscheidungen".

## Nach Empfehlung entschieden (16.12.2026)

J1 bis J29 ohne J20. Es gilt jeweils die Empfehlung, „bis dahin gebaut“ ist
überholt, wo es davon abweicht.

**Abgleich mit dem Code am 16.12.2026 (P47):** J9, J10, J13, J18 und J24 sind jetzt
gebaut. Noch offen, weil sie eigene Pakete sind: J3 und J4 (Kiosk und Level-Münzen,
P44), J5 (Daily als Feed, P22), J7 (Fußweg über den Server, P41). Bis P44 nennt die
Münz-Blase den Kiosk, so empfiehlt es J12. Alle übrigen stehen wie empfohlen im Code.
**Entschieden (22.12.2026, Janek, wie empfohlen):** die alten Geschichten und
Rätsel bleiben liegen; die Pipeline erzeugt alles neu und zweisprachig.

### J1 Sehen Gäste im Münzflug „+50 🪙“?
**Lage:** Seit P08c bucht nur ein angemeldetes Konto Münzen auf dem Server
(Runde 2: Gäste sammeln lokal). Der Münzflug läuft aber für alle und zeigt
„+50 🪙“, auch für Gäste, die nichts gutgeschrieben bekommen.
**Empfehlung, so gebaut:** vorerst unverändert lassen. Der Flug ist das
Belohnungsgefühl des Sammelns, und die Münzen sind ein Anreiz, ein Konto
anzulegen.
**Alternative:** für Gäste der Flug ohne Zahl, oder mit dem Hinweis
„Mit Konto: +50 🪙“. Das wäre ein kleiner Umbau am Münzflug.

### J2 Was wird aus der Gast-Sammlung beim Anmelden?
**Lage:** Seit P09b hat jedes Konto auf dem Handy seine eigene Liste. Wer
als Gast sammelt und dann ein Konto anlegt, hätte sonst plötzlich eine
leere Sammlung.
**Empfehlung, so gebaut:** Die Gast-Funde gehen beim ersten Anmelden ins
Konto über, als „offline gesammelt“, also ohne Münzen (so will es Dairens
Schema). Danach ist die Gast-Liste leer, damit ein zweites Konto auf
demselben Handy sie nicht noch einmal bekommt.
**Alternative:** Gast-Funde bleiben beim Gast und gehen nicht mit.

### J3 Kiosk in v1?
**Lage:** Die PWA verkauft Avatar-Kleidung gegen Münzen (100 bis 2500).
Dairens Schema hat die Tabellen, aber ausdrücklich keine Kauf- und
Preislogik. Das ist eine Entscheidung über die Münz-Ökonomie.
**Empfehlung:** In v1, mit den Preisen der PWA (P44). Ohne Kiosk haben
Münzen in v1 keinen Zweck. Gebaut wird es erst nach dem Kern (P26 bis
P40), bis dahin ist Zeit, Nein zu sagen.
**Alternative:** Kiosk nach v1, Münzen bleiben bis dahin ein Zähler.

### J4 Zahlt ein Level-Aufstieg Münzen?
**Lage:** Die PWA zahlt je Aufstieg 50 bis 1000 Münzen und zahlt schon
erreichte Level einmal nach. Im Schema gibt es dafür keine Regel.
**Empfehlung:** Ja, zusammen mit dem Kiosk (P44), über eine eigene
Belohnungsregel auf dem Server. Die Anzeige „Dein Weg“ kommt schon vorher
ohne Münzen (P35).
**Alternative:** Nur die Anzeige, keine Münzen.

### J5 Daily: eine Geschichte am Tag oder ein Feed?
**Lage:** Dairens Schema plant eine Geschichte je Tag, nur Konten dürfen
antworten. Die PWA zeigt danach beliebig viele weitere aus allen Städten
und lässt Gäste antworten (Upload beim Login).
**Empfehlung:** Wie die PWA (E9): Feed, Gäste dürfen raten, Münzen gibt es
beim Daily ohnehin keine. Das Schema erweitere ich in P22 per Migration.
**Alternative:** Bei einer Geschichte je Tag bleiben.

### J6 Rundgang-Knopf und Modus-Umschalter in v1?
**Lage:** Rundgang ist nach E3 nicht in v1. Die PWA hat aber auf der Karte
den Umschalter Entdecken/Rundgang, und Tutorial-Schritt 3 zeigt darauf.
**Empfehlung:** Umschalter in v1 ausblenden, Tutorial-Schritt 3 zeigt
stattdessen auf den Spielen-Tab. Ein Knopf, der „kommt bald“ sagt,
enttäuscht beim ersten Start.
**Alternative:** Umschalter zeigen, Rundgang als „bald“ markieren.

### J7 Fußweg für „Weg zeigen“: Routendienst über den Server?
**Lage:** Die PWA fragt OpenRouteService mit einem Schlüssel, der im
Klartext im Code steht (`screen-map.jsx:156`). Der Schlüssel sollte in der
PWA ausgetauscht werden. Im Neubau darf er nicht in die App.
**Empfehlung:** Eine Supabase Edge Function hält den Schlüssel und fragt
ORS, die App spricht nur mit ihr. ORS hat einen kostenlosen Rahmen; die
genaue Grenze und die Kosten darüber prüfe ich vor dem Bau. Bis zur Freigabe zeigt „Weg zeigen“ die Luftlinie.
**Alternative:** Nur Luftlinie in v1.

### J8 Wer schreibt die Hooks für den Ballon-Tipp?
**Lage:** Beim Antippen eines Ballons zeigt die PWA statt des Titels einen
kurzen Anreißer (`hook`, Grill-Runde 9, R9-5). Kein einziger Fakt hat
einen. Deshalb steht heute bei jedem Ballon derselbe Satz: „Was hier
passiert ist, erfährst du erst vor Ort.“ Außerdem widersprechen sich die
Längen: die Spezifikation sagt 50 bis 110 Zeichen, der Linter
`lint_facts.py` erlaubt 25 bis 60.
**Empfehlung:** Die App baut den Teaser jetzt wie die PWA, mit dem festen
Satz als Rückfall (P27a). Die Spalte in der Datenbank (P28) kommt erst,
wenn Hooks geschrieben werden, dann mit der Länge, die du festlegst. Mein
Vorschlag dafür: 25 bis 60 Zeichen, weil die Zeile auf dem Handy einzeilig
bleiben muss.
**Antwort Janek, 15.12.2026:** Die Hooks erzeugt die Faktenpipeline neu.
Damit kommt P28 (Spalte in `app.fact_texts`, View, Import) in die
Warteschlange zurück. Die Länge bleibt offen; bis dahin gilt, was der
Linter der Pipeline prüft (25 bis 60 Zeichen).

### J9 Springt ein Fakt beim Wiederkommen wieder auf?
**Lage:** Seit P29 öffnet sich ein Fakt nur beim Ankommen. Wer beim Start
schon neben einem steht, und die Nachbarn eines gerade gesammelten, werden
für die Sitzung vorgemerkt. Die PWA hebt das nie auf
(`screen-map.jsx:2152`): geht man weg und kommt eine Stunde später zurück,
springt der Fakt trotzdem nicht auf. Antippen sammelt ihn weiterhin.
**Empfehlung:** Die Vormerkung fällt, sobald man den Radius (18 m) mit etwa
10 m Abstand verlassen hat. Dann ist Wiederkommen wieder ein Ankommen, und
GPS-Zittern am Rand löst nichts aus.
**Gebaut:** wie die PWA, bis du entscheidest. Einzelheiten in
`docs/rebuild/p29-ankunft.md`.

### J10 Welcher Text steht in Tutorial-Schritt 3?
**Lage:** Nach J6 zeigt Schritt 3 des Tutorials auf den Spielen-Tab statt
auf den Rundgang-Knopf. Für diesen Schritt hat die neue PWA-Tour keinen
Text. Gebaut ist ein vorhandener aus der alten Tour: „Gegen Freunde.“ und
„„Spielen“ unten startet eine Schnitzeljagd mit deinen Leuten.“ (englisch
„Versus friends.“ / „“Play” at the bottom starts a scavenger hunt with your
crew.“). Schritt 4 sagt danach noch einmal: „Unter „Spielen“ startest du
eine Schnitzeljagd, allein oder mit Freunden.“ Wer die Tour durchtippt,
liest also zweimal dasselbe.
**Empfehlung:** Schritt 3 behält den Spielen-Tab und den alten Text,
Schritt 4 zeigt nur noch auf das Reisebuch, mit einem neuen Satz von dir
nur über das Reisebuch (deutsch und englisch). So erklärt jeder Schritt
eine Sache.
**Alternative:** In v1 nur drei Schritte, Schritt 3 entfällt, bis es den
Rundgang gibt.
**Gebaut:** Spielen-Tab mit dem alten Text, Schritt 4 wie in der PWA.
Einzelheiten in `docs/rebuild/p33-tutorial.md`.

### J11 Startbild: nur die Kachel, und das „!“ in PWA-Größe?
**Lage:** Das Startbild der App zeigt jetzt auf Android und iOS die orange
Kachel mit „!“ auf dunklem Grund. Die PWA zeigt darunter noch den Schriftzug
„FACT“. Android ab Version 12 erlaubt im Startbild nur ein Symbol in einem
Kreis, und alle Startwege müssen gleich aussehen, sonst springt das Logo beim
Übergang in die App. Zweitens: am 28.08.2026 hast du für das Android-Symbol
ein größeres „!“ freigegeben (0,72 der Kachel). Die PWA vom 23.10.2026 zeigt
es kleiner (0,5), und nach E9 ist sie der Zielstand.
**Empfehlung:** Nur die Kachel im Startbild, das „!“ in PWA-Größe auf allen
Symbolen. Der Schriftzug steht ohnehin gleich danach auf dem
Startbildschirm.
**Alternative:** Kachel und Schriftzug, auf allen Startwegen verkleinert, damit
sie in den Kreis von Android 12 passen; oder das größere „!“ zurück, dann für
App-Symbol und Startbild gemeinsam.
**Gebaut:** nur die Kachel, „!“ in PWA-Größe. Ein Wechsel ist eine Zeile in
`tool/generate_launcher_icon.py` und ein Neulauf. Einzelheiten in
`docs/rebuild/p34-splash.md`.

### J12 Was sagen Münz-Blase und „Dein Weg“, bis es Kiosk und Level-Münzen gibt?
**Lage:** Seit P35 öffnet ein Tipp auf die Münzen eine Blase mit dem Text
der PWA: „Coins bekommst du für jede gesammelte Geschichte. Du gibst sie für
Tipps bei Rätseln und im Kiosk im Profil aus. …“. Den Kiosk gibt es erst mit
P44 (J3), einen Knopf „Zum Kiosk“ deshalb noch nicht. Das Blatt „Dein Weg“
zeigt in der PWA je Level „+50“ bis „+1000“ Münzen und darüber den Satz
„Jedes Level bringt Coins, einen Titel und manchmal ein neues Kiosk-Teil.“
Ein Aufstieg zahlt im Neubau noch nichts (J4).
**Empfehlung, so gebaut:** Die Münz-Blase behält den Text der PWA, weil er
nach J3 mit P44 wahr wird und sonst nichts in der Blase stünde. „Dein Weg“
zeigt bis P44 nur Level, Namen, Stand und Titel, ohne Münzen, ohne Kiosk und
ohne den Satz über Coins. Mit P44 kommen alle drei dazu.
**Alternative:** Für die Zeit bis P44 ein kürzerer Untertitel für „Dein
Weg“, etwa „Jede gesammelte Geschichte bringt 10 XP.“ (englisch „Every story
you collect earns 10 XP.“). Das ist der erste Satz des vorhandenen Textes und
bräuchte nur dein Ja. Sagst du bei J3 oder J4 Nein, braucht die Münz-Blase
einen neuen Text.
Einzelheiten in `docs/rebuild/p35-muenz-level.md`.

**Erledigt mit P44b (19.12.2026):** „Zum Kiosk“ steht in der Münz-Blase und
unten in „Dein Weg“; „Dein Weg“ zeigt für ein Konto Untertitel, Münzen je
Level (vom Server) und die Teile, die ein Level freischaltet. Gäste bekommen
keine Münzen und sehen weiter nur Level, Namen, Stand und Titel.

### J13 Was sagt die Standort-Erklärkarte über den Standort?
**Muss vor der Veröffentlichung entschieden sein:** der heutige Satz ist
falsch, und eine falsche Datenschutzaussage darf nicht in den Store.
**Lage:** Seit P36 kommt vor der Systemabfrage die Erklärkarte der PWA. Ihr
Text endet mit „Er bleibt auf deinem Gerät.“ (englisch „It stays on your
device.“). Das stimmt nicht: beim Sammeln schickt die App Breite und Länge an
den Server (`collect_fact`), der prüft damit die 50 m. Gespeichert wird dort
nur eine Prüfsumme, nicht der Ort. Gebaut ist bis zu deiner Antwort der Text
der PWA (Befund E-85).
**Empfehlung:** Den letzten Satz ersetzen. DE „Er geht nur beim Sammeln an
FACT und wird dort nicht gespeichert.“, EN „It is only sent to FACT when you
collect a story and is not stored.“ Ein Satz, der stimmt und trotzdem
beruhigt.
**Alternative:** Den Satz streichen. Kürzer, sagt aber nichts mehr über den
Umgang mit dem Standort, und genau das fragen Leute vor dem Erlauben.
Einzelheiten in `docs/rebuild/p36-gps.md`.

### J14 Was verspricht der Sammelknopf der Akte einem Gast?
**Lage:** Seit P38 hat die Akte unten den Knopf der PWA: „✓ Fakt sammeln ·
+50 Coins · +10 XP“ (englisch „✓ Collect fact · +50 coins · +10 XP“). Die
Zahlen sind die, die der Server beim ersten Sammeln bucht, aber nur für ein
Konto. Ein Gast sammelt lokal und bekommt nichts; beim Anmelden gehen seine
Funde ohne Münzen ins Konto (J2). Dieselbe Lage wie beim Münzflug (J1).
**Empfehlung, so gebaut:** wie J1 entscheiden und beide Stellen gemeinsam
ändern. Bis dahin steht der Text der PWA, weil die Münzen auch hier ein
Grund sind, ein Konto anzulegen.
**Alternative:** für Gäste „✓ Fakt sammeln“ ohne Zahlen, oder mit dem
Zusatz „Mit Konto: +50 Coins“. Das bräuchte einen neuen Text in beiden
Sprachen.
Einzelheiten in `docs/rebuild/p38-akte.md`.

### J15 Liest die App weiter, wenn der Bildschirm gesperrt ist?
**Lage:** Der Prototyp liest mit einem Mini-Player weiter. Weiterlesen bei gesperrtem Bildschirm
braucht auf dem iPhone eine Berechtigung, die Apple bei der Prüfung begründet sehen will.

**So gebaut (P131b):** Das Vorlesen läuft beim Seitenwechsel im Mini-Player weiter und endet, wenn
der Bildschirm gesperrt wird oder die App in den Hintergrund geht.

### J16 Fakt nur teilweise übersetzt: was liest die App auf Englisch vor?
**Lage:** Die Stimme folgt seit P39 dem Text. Hat ein Fakt englischen Titel
und Text, wird er englisch gelesen, sonst ganz deutsch mit deutscher Stimme.
Offen ist der Zwischenfall: Titel und erster Absatz englisch, ein späterer
Absatz nur deutsch. Der Bildschirm zeigt diesen Absatz deutsch. Die PWA
liest ihn mit englischer Stimme vor, und das klingt unverständlich.
**Empfehlung, so gebaut:** englisch vorlesen und den nur deutschen Absatz
weglassen. Wer Englisch hört, versteht so alles, was er hört.
**Alternative:** den ganzen Fakt deutsch vorlesen, sobald ein Absatz fehlt.
Vollständig, aber für die meisten englischen Nutzer nicht verständlich.
Einzelheiten in `docs/rebuild/p39-audio.md`.

### J18 Was sagt die Schnitzeljagd, wenn es hier keine Stadt gibt?
**Lage:** Wer die Schnitzeljagd mehr als 30 km von jeder FACT-Stadt entfernt
öffnet, kann keine starten. Die PWA sagt dort „Standort wird gesucht … Erlaube
den Standortzugriff“, auch wenn der Standort längst bekannt ist. Das führt in
die Irre. Die App zeigt stattdessen den vorhandenen Satz „Für diese Stadt sind
noch keine Hotspots vorhanden.“, und der passt auch nur halb.
**Möglichkeiten:** den Satz lassen, oder einen eigenen schreiben.
**Empfehlung:** ein eigener Text. Vorschlag: „Hier gibt es FACT noch nicht.
Schieb die Karte in eine unserer Städte und starte dort.“, englisch „FACT isn't
here yet. Move the map to one of our cities and start there.“
**Bis dahin gebaut:** der vorhandene Satz.

### J19 Was sagt das Städte-Blatt, wenn es keine Städte zeigen kann?
**Lage:** Ein Tipp auf den Stadtnamen öffnet „FACT gibt es in N Städten“. Ist
noch keine Stadt freigeschaltet oder fehlt das Netz, zeigt die PWA ein fast
leeres Blatt („FACT gibt es in 0 Städten“). Dafür gibt es keinen Text.
**Möglichkeiten:** die Vorschläge unten, oder eigene Sätze von dir.
**Empfehlung, so gebaut:**
- Überschrift, solange N unbekannt ist: „Unsere Städte“, englisch „Our cities“.
- Keine Stadt: „Noch ist keine Stadt freigeschaltet. Schau bald wieder vorbei.“,
  englisch „No city is live yet. Check back soon.“
- Laden gescheitert: „Die Städte lassen sich gerade nicht laden. Prüf deine
  Verbindung.“, englisch „We can't load the cities right now. Check your
  connection.“, dazu der Knopf „Nochmal versuchen“.

Ändern heißt: zwei Zeilen je Satz in `app_strings_supplement.dart`.

### J21 Heimatstadt bei der Registrierung: FACT-Stadt oder Wohnort?
**Lage:** Die PWA fragt in einem freien Textfeld, wo jemand wohnt („z. B.
Hamburg“), auch in Städten ohne FACT. Unsere Datenbank speichert nur eine Stadt
aus der eigenen Liste. Die App bietet deshalb die freigeschalteten Städte zur
Auswahl an. Solange keine freigeschaltet ist, ist das Feld ausgeblendet. Wer in
Hamburg wohnt, kann das also nicht angeben.
**Möglichkeiten:**
1. So lassen: man wählt seine Stadt, wenn es FACT dort gibt.
2. Wohnort als freien Text speichern. Das zeigt, wo Leute auf FACT warten, ist
   aber eine Angabe mehr über jede Person, gehört in die Datenschutzerklärung
   und braucht eine Änderung an der Datenbank durch Dairen.
3. Das Feld ganz weglassen. Heute nutzt die App den Heimatort noch nirgends.

**Empfehlung, so gebaut:** 1. Es speichert nur, was wir verwenden können, und 2
lässt sich später ergänzen.
Einzelheiten in `docs/rebuild/p12b-heimatort.md`.

### J22 Darf man sich aus der Rangliste ausblenden?
**Sollte vor der Veröffentlichung entschieden sein**, es geht um Privatsphäre.
**Lage:** Wer einen Benutzernamen wählt, ist sofort für alle sichtbar, mit Name,
Punkten und Platz. Technisch lesbar ist das auch ohne Konto. Bei der
Registrierung steht „Sichtbar in der Rangliste“ am Namen. Die PWA hat keinen
Schalter zum Ausblenden und keinen Text dafür.
**Möglichkeiten:**
1. Schalter im Profil unter „Einstellungen“, anfangs an. DE „In der Rangliste
   zeigen“, EN „Show me on the leaderboard“.
2. Derselbe Schalter, anfangs aus: man meldet sich selbst an. Am meisten
   Privatsphäre, aber die Liste bleibt lange leer. Braucht eine Änderung an
   der Datenbank.
3. Kein Schalter.

**Empfehlung:** 1. Der Hinweis bei der Registrierung informiert vorher, und wer
nicht mehr will, kommt mit einem Tipp heraus.
**So gebaut** am 16.12.2026 (P10b), mit den Texten aus Möglichkeit 1. Du kannst
es noch umwerfen: 3 heißt eine Zeile weniger im Profil, 2 braucht eine Migration.
Einzelheiten in `docs/rebuild/p10-rangliste.md`.

### J23 Rangliste: Texte, und sehen Gäste sie?
**Lage, Texte:** Vier Sätze fehlen in der PWA und sind von mir:
- „{n} Punkte“, englisch „{n} points“. Die PWA schreibt „{n} Geschichten“, der
  Server zählt aber Punkte, zehn je Geschichte.
- „Die Rangliste lässt sich gerade nicht laden. Prüf deine Verbindung.“,
  englisch „We can't load the leaderboard right now. Check your connection.“
- „Diese Person steht nicht mehr in der Rangliste.“, englisch „This person is no
  longer on the leaderboard.“

**Lage, Gäste:** Am 02.09.2026 hast du gesagt, die Liste darf auch ohne
Anmeldung zu sehen sein. Die PWA vom Oktober zeigt sie nur noch mit Konto, und
die ist seit dem 15.12.2026 der Zielstand.
**Empfehlung, so gebaut:** Texte wie oben, Liste nur mit Konto.
**Alternative:** Gäste sehen die Liste ohne eigenen Platz. Der Server erlaubt es
schon, es sind wenige Zeilen in der App.

### J24 Was bringt ein gelöstes Rätsel?
**Lage:** Der Server kann Rätsel jetzt auswerten und belohnen, einmal je Konto
und Rätsel. In der PWA gibt es dafür keinen eigenen Betrag: die 50 Münzen nach
einem gelösten Rätsel sind der Lohn für den gesammelten Fakt, und den zahlt die
App beim Sammeln schon. Wer falsch liegt, bekommt dort 10 statt 50. Ob jemand
vor Ort ist, prüft niemand, man kann Rätsel also auch vom Sofa aus lösen.
**Möglichkeiten:**
1. 10 Münzen zusätzlich, keine XP und keine Ranglistenpunkte.
2. Mehr, zum Beispiel 25 Münzen, oder auch XP.
3. Nichts, wie in der PWA. Das Rätsel ist dann reiner Spaß.

**Empfehlung:** 1. Ein gelöstes Rätsel soll sich lohnen, aber klar weniger als
der Weg zum Fakt. Ohne XP und Punkte bleiben Level und Rangliste ein Maß für
gesammelte Geschichten, und Raten vom Sofa bringt dort nichts. Die 10 habe ich
gewählt, weil die PWA mit 50 und 10 rechnet.
**Einen Trostpreis für falsche Antworten** würde ich nicht bauen: der Fakt zahlt
hier immer voll, auch wenn das Rätsel danebengeht.
**Bis dahin gebaut:** 3. Einschalten ist ein SQL-Befehl. Wer vorher ein Rätsel
löst, bekommt nichts nachgezahlt, deshalb am besten vor dem Start entscheiden.
Einzelheiten in `docs/rebuild/p13-raetsel-auswertung.md`.

### J25 Wie oft darf man raten, und was steht nach einer falschen Antwort da?
**Lage:** In der PWA hat man bei getippten Antworten zwei Versuche, bei Auswahl
und Kompass einen. Danach ist die Station vorbei, und die Erklärung mit der
Lösung erscheint. In einer neuen Jagd geht es von vorn los. Der Server kennt
keine Jagd, er braucht eine Zeitgrenze.
**Möglichkeiten:**
1. Gleich viele Versuche, nach 24 Stunden wieder frei. Die Erklärung kommt nur,
   wenn die Antwort stimmt.
2. Gleich viele Versuche und danach für immer vorbei. Dann darf die Erklärung
   auch nach dem letzten Fehler erscheinen, wie in der PWA.
3. Versuche wie 1, Erklärung auch nach Fehlern. Wer wartet, kennt dann die
   Lösung. Harmlos, solange Rätsel nichts zahlen.

**Empfehlung, so gebaut:** 1. Niemand verliert ein Rätsel für immer wegen eines
Tippfehlers, und die Lösung bleibt etwas wert.

### J26 Konto löschen: Passen die Texte?
**Lage:** Titel, erster Satz und Knopf kommen aus der PWA. Sie verschweigt aber
Sammlung und Münzen und kennt weder einen zweiten Schritt noch eine verlorene
Antwort. Diese Sätze sind von mir:

| Wann | Deutsch | Englisch |
|---|---|---|
| Dialog, was weg ist | Weg sind dann auch deine Sammlung, gemerkte Fakten, Münzen, Level, Medaillen und Rätselantworten, ebenso Geschichten, die noch nicht veröffentlicht sind. | You'll also lose your collection, saved facts, coins, level, medals and riddle answers, along with any stories that aren't published yet. |
| Dialog, was bleibt | Veröffentlichte Geschichten von dir bleiben in der App, aber ohne Hinweis auf dich. | Stories of yours that are already published stay in the app, with nothing pointing to you. |
| Kästchen | Ich weiß, dass niemand mein Konto zurückholen kann. | I know that nobody can bring my account back. |
| Läuft | Konto wird gelöscht … | Deleting your account … |
| Fertig | Dein Konto ist gelöscht. Auch auf diesem Gerät liegt nichts mehr davon. Du kannst FACT als Gast weiter benutzen. | Your account is deleted. Nothing from it is left on this device either. You can keep using FACT as a guest. |
| Kein Netz | Dein Konto besteht noch. Keine Verbindung, deshalb wurde nichts gelöscht. Versuch es mit Netz noch einmal. | Your account is still there. No connection, so nothing was deleted. Try again once you are online. |
| Antwort verloren | Noch nicht sicher. Die Verbindung brach ab, bevor eine Antwort kam. Vielleicht ist dein Konto schon gelöscht, vielleicht auch nicht. Wir prüfen das, sobald du die App mit Netz wieder öffnest. Du kannst es auch gleich noch einmal versuchen. | Not sure yet. The connection dropped before we got an answer. Your account may already be deleted, or it may not. We check as soon as you open the app again while online. You can also try again right away. |
| Teammitglied | Du hast noch Redaktionsrechte. Lass sie dir erst vom Team entziehen, danach kannst du dein Konto hier löschen. | You still have editor rights. Ask the team to remove them first, then you can delete your account here. |

**Empfehlung, so gebaut:** wie oben.

### J27 Was passiert mit veröffentlichten Geschichten eines gelöschten Kontos?
**Lage:** Eine Geschichte, die jemand eingereicht hat und wir veröffentlicht
haben, steht auf der Karte, und andere haben sie gesammelt. Apple schreibt, beim
Löschen sollten auch Inhalte verschwinden, die man mit anderen geteilt hat.
**Möglichkeiten:**
1. Sie bleibt, aber ohne jede Verbindung zur Person. Der Dialog sagt das vorher.
2. Sie verschwindet. Dann fehlt sie auch denen, die sie gesammelt haben.
3. Die Person entscheidet im Dialog selbst.

**Empfehlung, so gebaut:** 1. Die Geschichten handeln von Orten, nicht von der
Person, und die Redaktion hat sie geprüft. Ob das rechtlich reicht, sollte jemand
mit Rechtskenntnis ansehen, ebenso den Fall, dass jemand über sich selbst
schreibt. Einreichen kann man in der App noch nicht, die Frage eilt also nicht.

### J28 Passwort noch einmal abfragen, bevor ein Konto gelöscht wird?
**Lage:** Wer ein entsperrtes Handy in die Hand bekommt, kann das Konto darauf
löschen. Ein Passwort würde das verhindern. „Passwort vergessen“ geht in der App
aber noch nicht (D5): wer es nicht mehr weiß, käme ohne Hilfe nicht an das
Löschen heran, und das wollen beide Stores nicht.
**Empfehlung, so gebaut:** kein Passwort, dafür ein Kästchen vor dem Knopf. Neu
entscheiden, wenn D5 gelöst ist.

### J29 Ist der Name eines gelöschten Kontos sofort wieder frei?
**Lage:** Nach dem Löschen kann sich jemand anderes denselben Namen nehmen und in
der Rangliste damit auftreten.
**Möglichkeiten:**
1. Sofort frei.
2. Für immer gesperrt. Dann müssten wir den Namen aufheben, obwohl die Person
   gelöscht werden wollte.

**Empfehlung, so gebaut:** 1. Der neue Besitzer fängt bei null an, und von uns
bleibt nichts übrig.
