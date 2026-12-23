# Kommentare, Herzen und Fragen zum Ort (P129, P130)

Stand 23.12.2026. Analyse vor dem Bauen, es gibt noch keinen Code und keine Migration dazu. Pfade mit `pwa:` meinen
`02_Frontend/app/` im Lese-Repo.

Zwei Verwechslungen vorweg. `p25-kommentare.md` handelt von Kommentaren im Quellcode und hilft hier nicht. Und was der Bauplan
„KI-Guide“ oder „Frag Claude“ nennt, heißt im Prototyp seit Oktober „Erfahre mehr über diesen Ort“. Weil „Audio-Guide“ in der
App schon das Vorlesen meint, spricht dieses Dokument von **Ortsfragen**.

## 1. Was der Prototyp heute tut

### Herz und Kommentar auf der Faktseite

1. Unter dem Text steht eine Zeile mit Herz und „💬 0 Kommentare“ (`pwa:screen-fact.jsx:636-650`). Das Herz hat keinen Zähler. Es
   geht auch als Gast und liegt nur auf dem Gerät (`:327-331`).
2. Weiter unten folgen Überschrift, Liste und Feld „Kommentar hinzufügen…“ (`:718-760`). Die Liste scrollt in einem eigenen
   Fenster von 360 px. Neue Kommentare stehen oben. Gibt es keinen, steht nur „0 Kommentare“ da.
3. Abgeschickt wird mit Enter oder dem roten Pfeil. Ein Gast bekommt das Blatt „Konto erstellen“. Tippt er dort auf „Später“,
   ist er zurück auf der Seite. Geht er sich anmelden, ist sein Text weg.
4. Mit Konto erscheint der Kommentar sofort mit Anfangsbuchstabe, Name und „Jetzt“ (`:332-363`). Der erste je Fakt bringt 2
   Coins und beim allerersten Mal ein Fenster „Erste Trophäe freigeschaltet!“, das nicht sagt, welche.
5. Kommentieren darf man jeden Fakt, auch einen, den man nur aus der Vorschau kennt. Ändern, löschen, melden und blockieren gibt
   es nicht. Ohne Netz bleibt der Kommentar auf dem Gerät, ein Nachsenden fehlt.
6. Englisch: „0 comments“, „Add a comment…“, „Now“. Die Texte sind vollständig.

### Ortsfragen im Reisebuch

1. Sie stehen nur auf der Lesebuchseite, nicht auf der Faktseite (`pwa:screen-wallet.jsx:1553-1660`). Man muss den Fakt also
   gesammelt haben.
2. Gast: „Mit einem kostenlosen Konto kannst du zu jeder Geschichte Fragen stellen …“ mit Knopf zur Anmeldung.
3. Konto: „10 von 10 Fragen frei“, ein Feld „Was möchtest du über diesen Ort wissen?“, darüber die letzte Frage samt Antwort.
   Eine Rückfrage schickt genau ein Paar aus Frage und Antwort mit (`:1319-1325`). Blättert man um, ist die Antwort fort.
4. Fehler: „Gerade kommt keine Antwort. Versuch es später noch einmal, deine Frage wurde nicht gezählt.“ Der getippte Text
   bleibt stehen, das ist gut gelöst.
5. Nach der zehnten Frage ist das Feld gesperrt, und „💬 Mehr Fragen im Kiosk“ erscheint. Dort kosten 5 Fragen 300 Coins,
   höchstens zweimal je Woche (`pwa:kiosk.jsx:85`).
6. Auf dem Server beantwortet `supabase/functions/llm` die Frage. Zehn Fragen gelten dort je Konto für immer, nicht je Woche.

## 2. Was ausprobiert ist und was nur gelesen

Ausprobiert am 23.12.2026 an einer lokalen Kopie in einem Browser ohne Fenster, 412 mal 915:

- Kommentar als Gast, Kommentar mit nachgestelltem Konto, Herz, 2 Coins, zweiter Kommentar ohne Coins, ein Text mit über 2.800
  Zeichen, HTML im Text (wird harmlos als Text gezeigt), Englisch, dunkel.
- Das Aufräumen beim Abmelden (`Storage.clearUserScope`, direkt aufgerufen) und danach noch einmal derselbe Fakt.
- Ortsfragen als Gast, mit Konto bei gesperrtem Netz, mit nachgestellter Antwort bis zur elften Frage, dazu dreimal der Kauf im
  Kiosk.

Nur gelesen: alles hinter dem Server, denn die alte Datenbank ist abgeschaltet. Das betrifft die Tabellen, ihre Rechte, die
Function `llm` und jede echte KI-Antwort. **Es gab keinen bezahlten Aufruf.** Wie gut ein Modell antwortet, ist also offen und
Teil von P130c.

## 3. Fehler und Lücken

| Nr. | Fund | Beleg | Lösung hier |
|---|---|---|---|
| E-415 | **Niemand sieht je einen fremden Kommentar.** `Api.getComments` hat keinen Aufrufer, die Seite zeigt nur das eigene Gerät. Der eigene verschwindet beim Abmelden. | `pwa:api.jsx:217`, gelesen; das Verschwinden ausprobiert | Der Server liefert die Liste |
| E-416 | **Der Kommentar trägt den echten Namen**, wenn kein Benutzername da ist, und bleibt für immer „Jetzt“, weil das Wort statt der Zeit gespeichert wird. Es gibt keine Höchstlänge und keinen Weg, ihn zu löschen oder zu melden. | `pwa:screen-fact.jsx:337-342`; gespeichertes „Jetzt“ und Länge ausprobiert, der echte Name und die fehlende Lösch-Regel im Schema gelesen | Nur Benutzername, Zeit vom Server, 500 Zeichen, Löschen und Melden |
| E-417 | **Abmelden setzt Belohnung und Zähler zurück.** Nach dem Aufräumen gab derselbe Fakt wieder 2 Coins, und aus 10 verbrauchten Fragen wurden 10 freie. | `pwa:storage.jsx:99-109`, ausprobiert | Beides zählt nur der Server |
| E-418 | **300 Coins für nichts.** Der Kauf erhöht nur den Zähler im Gerät (10 auf 15). Der Server hört trotzdem bei 10 auf, die gekaufte Frage scheitert also. | `pwa:screen-profil.jsx:529`, ausprobiert; Grenze in `2026-06-20_ai_proxy.sql:21-31`, gelesen | Abbuchen und Gutschreiben in einem Befehl auf dem Server |
| E-419 | **Der KI-Zugang steht jedem Konto offen.** Modell, Anweisung und Verlauf kommen vom Gerät. Wer die Adresse kennt, nutzt damit das teuerste Modell für beliebige Zwecke. Die Rückgabe `ai_refund()` darf ebenfalls jeder aufrufen: eine Frage stellen, eine zurückgeben, ohne Ende. | `functions/llm/index.ts:60-62`, `2026-06-20_ai_proxy.sql:53-54`, gelesen | Das Gerät schickt nur Fakt, Sprache und Frage; zurückgeben kann nur die Function |
| E-420 | **Die KI erzählt aus dem Gedächtnis.** Die Anweisung verlangt „etwas NEUES“ über den Text hinaus, mit Namen und Jahreszahlen, ohne Quelle, und verbietet, mit einer Wissenslücke zu enden. Das ist eine Einladung zum Erfinden. Kein Hinweis sagt, dass eine KI antwortet und wohin die Frage geht. | `pwa:api.jsx:360-378` | Nur aus geprüften Texten antworten, mit Beleg, Kennzeichnung und Einwilligung |
| E-424 | **Unsere Wortliste für Benutzernamen passt nicht auf Kommentare.** Sie würde „die Mauer ist dick“ und „in der Nazizeit“ ablehnen. | `20261222120000_report_block.sql:79-96` | Eigene Liste, und ein Treffer lehnt nicht ab, er schickt den Text zur Prüfung |

Drei Schwächen ohne Nummer. Überschrift und Zähler der Ortsfragen und die Zeit am Kommentar stehen in nur 11 px
Schreibmaschinenschrift. Die Liste mit eigenem Scrollfenster in einer scrollenden Seite fängt den Finger ein. Und 2 Coins sofort
für jeden Text laden dazu ein, bei jedem Fakt „Erster“ zu schreiben.

## 4. Wie wir es besser bauen

### Begriffe

| Wort | Bedeutung | Nicht verwechseln mit |
|---|---|---|
| **Kommentar** | kurzer Text eines Kontos unter einem Fakt, ein Beitrag ohne Antwortkette | Geschichte (wird ein eigener Fakt) |
| **Herz** | „gefällt mir“ zu einem Fakt | Merken (persönliche Liste) |
| **wartend, sichtbar, abgelehnt, entfernt, gelöscht** | die fünf Zustände. Abgelehnt war nie zu sehen, entfernt schon. Gelöscht hat die Person selbst | |
| **vertrautes Konto** | drei freigegebene Kommentare und seit 90 Tagen keiner abgelehnt oder entfernt | Rolle der Redaktion |
| **Ortsfrage** | eine Frage an die KI zu genau einem Fakt | Rätsel, Audio-Guide |
| **Ortsblatt** | von uns geprüfter Hintergrundtext zu einem Fakt, nur für Ortsfragen | Fakttext |
| **Beleg** | der Absatz unserer Texte, auf den sich die Antwort stützt | Quelle (die fremde Seite dahinter) |
| **Vorrat** | freie Fragen der Woche plus gekaufte | Coins |

### Kommentare und Herzen

- **Lesen** dürfen alle, auch Gäste, aber erst auf der offenen Faktseite. Vorher könnte ein Kommentar die Pointe verraten. Unter
  dem Fakt stehen die neuesten drei, „Alle 12 Kommentare“ öffnet ein Blatt mit dem Rest. Aussehen von Karte, Feld und Pfeil wie
  im Prototyp.
- **Schreiben** darf, wer ein Konto mit Benutzernamen hat und den Fakt gesammelt oder selbst geschrieben hat. Das passt zum
  Spiel („ich war dort“) und nimmt Werbekonten den Anreiz.
- **1 bis 500 Zeichen**, ab 400 läuft ein Zähler mit. Keine Links. 10 Kommentare in 24 Stunden, 3 je Fakt. Derselbe Text an zwei
  Fakten am selben Tag wird abgelehnt.
- **Erst prüfen, dann zeigen:** der eigene Kommentar steht sofort da, mit „Wird noch geprüft, nur du siehst ihn“. Ein vertrautes
  Konto erscheint gleich für alle, außer die Wortliste schlägt an (J153).
- **Ablehnen und Entfernen** nennen einen Grund. Die Person sieht ihren Text mit Grund und dem Weg zum Widerspruch per Mail.
  Still verschwinden lassen wir nichts.
- **2 Coins** je Fakt einmal, erst wenn der Kommentar sichtbar wird, höchstens fünfmal am Tag. Löschen und neu schreiben zahlt
  nicht noch einmal (J154).
- **Herz** zählt je Konto einmal. Die Zahl steht erst ab 1 da. Bei Gästen bleibt das Herz auf dem Gerät und geht beim Anmelden
  mit, wie heute schon die Merkliste.
- **Verfasserin benachrichtigen:** in „Meine Geschichten“ steht „2 neue Kommentare“, am Reiter ein Punkt. Keine Push-Nachricht,
  denn die hat weder der Prototyp noch die App. Schreibt sie selbst unter ihre Geschichte, bekommt sie nur dann ein Zeichen als
  Verfasserin, wenn ihr Name dort ohnehin steht. Sonst verriete der Kommentar, von wem die Geschichte ist.
- **Archivierter Fakt:** wer ihn gesammelt hat, liest die Kommentare weiter. Neue gehen nicht.
- **Sprachen:** gemischt in einer Liste. Ein deutscher Kommentar trägt bei englischer App das Zeichen „DE“ und wird vom Vorleser
  deutsch gesprochen. Übersetzt wird nicht.
- **Ohne Netz:** zuletzt Geladenes bleibt lesbar, der Entwurf bleibt je Fakt auf dem Gerät. Keine Warteschlange, die Stunden
  später etwas veröffentlicht. Derselbe Entwurf übersteht den Weg durch die Anmeldung, damit ist der verlorene Gasttext behoben.
- **Was wegbleibt:** Antworten auf Kommentare, Erwähnungen mit @, Bilder, Bearbeiten, Herzen an Kommentaren. Jedes davon macht
  aus der Faktseite ein Forum, das jemand hüten muss.

### Ortsfragen

- **Wo:** wie im Prototyp auf der Lesebuchseite, dazu auf der Faktseite nach dem Sammeln. Beide zeigen dasselbe Bauteil. Es
  erscheint nur, wenn der Fakt ein Ortsblatt hat.
- **Einwilligung vor der ersten Frage:** „Hier antwortet eine KI. Deine Frage und unsere Texte zu diesem Ort gehen dafür an
  Anthropic in den USA. Schreib nichts Persönliches hinein.“ Mit „Einverstanden“ und „Lieber nicht“. In den Einstellungen
  widerrufbar.
- **Kennzeichnung:** über jeder Antwort steht „KI-Antwort“, darunter „Aus: Ortsblatt, Bau des Turms“ mit Link zur Quelle.
  Daneben „Antwort melden“.
- **Wahr bleiben:** die KI bekommt nur Fakttext und Ortsblatt als Dokumente mit eingeschalteter Zitierfunktion. **Kommt eine
  Antwort ohne einen einzigen Beleg zurück, zeigt der Server sie nicht**, sondern „Dazu steht in unseren Texten nichts. Frag
  gern etwas anderes zu diesem Ort.“ Das kostet keine Frage. Die Prüfung ist ein Vergleich im Code, kein guter Vorsatz im
  Prompt. Sie sichert, dass es einen Beleg gibt, nicht, dass jeder Halbsatz stimmt. Das misst der Fragensatz aus P130c.
- **Warum ein Ortsblatt nötig ist:** in vier gemessenen Datensätzen des Prototyps hat ein Fakt im Mittel 700 bis 1.000 Zeichen.
  Wer den Text gerade gelesen hat, fragt nach etwas, das nicht darin steht. Allein auf dieser Grundlage käme meist „steht nicht
  in unseren Texten“ (J156).
- **Vorrat:** 5 freie Fragen je Woche, neu ab Montag. 5 weitere für 300 Coins, höchstens zweimal je Woche. Gekaufte verfallen
  nicht. Gezählt wird nur eine Frage mit Antwort (J157).
- **Bremsen gegen Dauerfeuer:** 300 Zeichen je Frage, 10 Versuche je Stunde, 20 am Tag, auch die ohne Antwort.
- **Gast:** Hinweis und Weg zur Anmeldung wie im Prototyp, die Frage bleibt als Entwurf stehen.
- **Budget leer oder Anbieter gestört:** „Die Ortsfragen machen gerade Pause. Deine Fragen bleiben dir.“ Der Kiosk verkauft dann
  keine.
- **Antwort bleibt** auf dem Gerät, bis man das Buch verlässt, auch beim Umblättern. Auf dem Server liegt weder Frage noch
  Antwort, nur dass gefragt wurde.

### Kosten

Preise laut offizieller Preisliste, abgerufen am 23.12.2026, je Million Token Eingabe und Ausgabe: Haiku 5.5 0,10 und 0,50 $,
Sonnet 5.6 2 und 10 $, Opus 5.6 4 und 20 $.

Annahmen, geschätzt und nicht gemessen: 600 Token Anweisung, 2.000 Token Texte und Frage, 350 Token Antwort samt kurzem
Nachdenken. Ungünstig gerechnet mit Rückfrage und längerem Nachdenken 3.000 und 1.200. Ein Monat hat 4,33 Wochen.

| Modell | je Frage | 1.000 Nutzer, je 3 Fragen die Woche | 1.000 Nutzer, alle schöpfen 15 aus |
|---|---|---|---|
| **Haiku 5.5** | 0,04 bis 0,09 Cent | 6 bis 12 $ im Monat | 28 bis 58 $ |
| Sonnet 5.6 | 0,9 bis 1,8 Cent | 113 bis 234 $ | 565 bis 1.170 $ |
| Opus 5.6 | 1,7 bis 3,6 Cent | 226 bis 468 $ | 1.130 bis 2.340 $ |

Die Zahlen sind eine Obergrenze, denn die meisten werden nie fragen. Beträge in US-Dollar und Cent, ohne Steuern.

**Drei Schlösser vor der Rechnung:** ein Monatsbetrag und ein Tagesbetrag in unserer Datenbank, darüber eine Ausgabengrenze beim
Anbieter, und Guthaben ohne automatisches Nachladen. Jede Frage reserviert ihren Höchstpreis, bevor sie hinausgeht. So
überziehen auch hundert gleichzeitige Fragen das Budget nicht.

## 5. Vorschlag für die Datenbank (Dairen, D48 und D49)

**Vorhanden und nutzbar:** `command_begin` und `command_finish` für Quittungen, `reward_causes` mit Versionen, `wallet_entries`,
`content_reports`, `user_blocks`, `list_open_reports`, `resolve_report`, `private.audit_log`, `private.has_role`,
`private.is_registered`, `private.story_blocked`, `private.ranking_week`, `private.app_languages`. Alle neuen Tabellen bekommen
RLS ohne Rechte für `anon` und `authenticated`, wie bei P84. Zugriff nur über Funktionen.

### Kommentare (D48)

| Tabelle | Spalten und Regeln |
|---|---|
| `app.fact_comments` | `id uuid`, `fact_id` (cascade wie bei Meldungen), `author_id` (restrict), `language_code`, `body` 1 bis 500 Zeichen, `state` (`pending`, `visible`, `rejected`, `removed`, `deleted`), `created_at`, `decided_at`, `decided_by`, `decision_reason`, `decision_note`. Prüfregel: `body is null` genau bei `deleted`. Indizes auf (`fact_id`, `created_at`), auf wartende und auf (`author_id`, `created_at`) |
| `app.fact_likes` | `user_id`, `fact_id`, `created_at`, Schlüssel aus beiden |
| `app.comment_news_seen` | `user_id`, `seen_at`, eine Zeile je Verfasserin |
| `private.comment_review_terms` | wie `username_blocked_terms`, eigene Einträge |
| `private.comment_settings` | eine Zeile: `enabled`, `review_mode` (`all`, `trusted`, `none`), Grenzen |
| `app.content_reports` | dazu Ziel `comment`, `comment_id`, `reported_text` als Abschrift. Sonst löscht jemand seinen Text, bevor ihn die Moderation liest |

| Funktion | Wer | Antwort | Fehler |
|---|---|---|---|
| `get_fact_comments(p_fact_id, p_before, p_limit)` | alle | `comment_count`, `like_count`, `liked`, `can_comment` samt Grund, `items[]` mit Text, Sprache, Zeit, `is_mine`, Benutzername und `player_handle` (leer, wenn die Karte abgeschaltet ist), beim eigenen auch `state` und Grund, `next_before` | `22023` |
| `post_comment(p_fact_id, p_text, p_language, p_operation)` | Konto | der Kommentar mit `state` | `42501` kein Konto; `55000` `username required`, `fact not collected`, `fact archived`, `comments disabled`; `22023` Länge, `links not allowed`; `23505` gleicher Text; `54000` Grenze, Sekunden im `detail` |
| `delete_comment(p_comment_id, p_operation)` | Verfasserin | `state: deleted`, wiederholbar | `42501`, `22023` |
| `set_fact_like(p_fact_id, p_liked, p_operation)` | Konto | `liked`, `like_count` | `42501`, `22023` |
| `get_comment_news()`, `mark_comment_news_seen(p_until)` | Konto | je eigener Geschichte die Zahl | `42501` |
| `list_pending_comments(p_limit)` | `moderator`, `admin` | Text, Treffer der Wortliste, Fakt, ohne E-Mail | `42501` |
| `decide_comment(p_comment_id, p_decision, p_reason, p_note, p_operation)` | dieselben | neuer Zustand, Zeile im Protokoll | `42501`, `22023`, `40001` schon entschieden |

- **Blockieren:** `block_user` nimmt `comment` als Ziel und legt einen Block der Art `player` an. Der blendet auch die
  Kommentare aus. Ein Block der Art `stories` darf Kommentare **nicht** ausblenden: verschwände mit einer namenlosen Geschichte
  zugleich ein Kommentar, wäre klar, wer sie schrieb. Das ist dieselbe Falle wie in P84.
- **Coins:** Anlass `comment_visible`, Anspruch eindeutig je Konto und Fakt, nicht je Kommentar. Gebucht in der Transaktion, die
  ihn sichtbar macht, nach dem Muster von `20261222190000_story_reward.sql`. Wer den eigenen freigibt, bekommt nichts.
- **Konto löschen:** `erase_closed_account` (P105) löscht Kommentare, Herzen und Gesehen-Stand ganz und leert die Abschrift in
  Meldungen. Antwortketten gibt es nicht, also bleibt keine Lücke.

### Ortsfragen (D49)

| Tabelle | Spalten und Regeln |
|---|---|
| `private.place_sheets` | `fact_id`, `language_code`, `sections jsonb` (Überschrift, Text, Nummer aus `fact_sources`), zusammen höchstens 12.000 Zeichen, `status`, `version` |
| `private.place_questions` | `operation_id`, `user_id`, `fact_id`, `kind` (`free`, `extra`), `state` (`reserved`, `answered`, `unanswered`, `failed`), `attempts`, Zeiten, Token und Kosten. **Kein Text** |
| `app.place_question_credits` | `user_id`, `balance >= 0` |
| `private.place_question_settings` | `enabled`, Wochenzahl, Paketgröße, Preis, Pakete je Woche, Tages- und Monatsbudget |
| `private.place_answer_reports` | Konto, Fakt, Frage, Antwort, Grund, Zustand. Entsteht nur, wenn jemand meldet, und wird sechs Monate nach der Entscheidung geleert |
| `app.account_consents` | `user_id`, `kind`, `version`, `given_at`, `withdrawn_at` |

| Funktion | Wer | Zweck |
|---|---|---|
| `get_place_question_status(p_fact_id)` | alle | ob es Ortsfragen gibt, freie und gekaufte, ab wann neue, ob die Einwilligung fehlt, Paket und Preis |
| `set_consent(p_kind, p_version, p_given, p_operation)` | Konto | Einwilligung geben und widerrufen |
| `begin_place_question(p_user, p_fact_id, p_language, p_operation)` | nur `service_role` | prüft Konto, gesammelten Fakt, Einwilligung, Vorrat und Budget, reserviert, liefert die Dokumente. Fehler `42501`, `55000` (`consent required`, `no questions left`, `paused`, `no sheet`), `54000` |
| `finish_place_question(p_operation, p_outcome, p_input_tokens, p_output_tokens)` | nur `service_role` | bucht ab oder gibt zurück |
| `buy_place_questions(p_shown_price, p_operation)` | Konto | Coins und Gutschrift in einem Schritt, Muster `buy_cosmetic_item`. `40001` Preis geändert, `55000` zu wenig Coins oder Pause, `54000` Wochengrenze |
| `report_place_answer(...)` | Konto | Frage und Antwort kommen vom Gerät und können gefälscht sein, sie sind ein Hinweis und kein Beweis |

Eine Reservierung ohne Ergebnis zählt nach zwei Minuten nicht mehr. Es braucht also keinen geplanten Lauf. Ging die Antwort
unterwegs verloren, darf dieselbe `operation_id` einmal neu fragen, ohne den Vorrat zu belasten. `begin_place_question` gehört
nicht in die Hand der App, sonst liest jemand damit alle Ortsblätter aus. Beim Löschen des Kontos verschwinden alle Zeilen der
Person, auch gekaufte Fragen und Meldungen.

### Edge Function `ask-place`

`POST {fact_id, language, question, previous?, operation_id}` mit dem Token der Person. Ablauf: Token prüfen (Gast und anonyme
Sitzung abweisen), `begin`, Modell fragen, Beleg prüfen, `finish`, antworten. Modell, Anweisung und Budget stehen auf dem
Server. Neue Kürzel neben denen aus `_shared/http.ts`: `consent_required`, `no_questions_left`, `paused`, `no_answer`.

- Aufruf der Messages-Schnittstelle mit `claude-haiku-5-5`, `output_config.effort: "low"`, `max_tokens: 1000`, Dokumente mit
  `citations: {enabled: true}`. Zitate und erzwungenes JSON schließen sich dort aus, darum prüfen wir die Zitatblöcke.
  `stop_reason` `refusal` oder `max_tokens` heißt keine Antwort, die Frage geht zurück. Zeitgrenze 20 Sekunden.
- **Eingeschleuste Befehle:** die Frage und eine frühere Antwort stehen als Text der Person da, nie als Anweisung und nie als
  Aussage der KI. Die KI hat keine Werkzeuge, kein Geheimnis und keine fremden Daten. Im schlimmsten Fall überlistet jemand
  seine eigene Antwort. Der gefährlichere Weg ist ein Fakt aus der Community mit verstecktem Befehl, denn der träfe andere.
  Deshalb gibt es Ortsfragen nur mit einem Ortsblatt der Redaktion.
- Nichts davon wird protokolliert, wie bei `walking-route`.

## 6. Aufbau in der App

Zwei neue Domänen, Eintrag in `domain-map.md` nötig: `comments` (Kommentar, Herz) und `place_questions` (Ortsfrage, Vorrat).
Keine sieht die andere.

```dart
abstract interface class CommentRepository {
  Future<CommentPage> page(int factId, {CommentCursor? before});
  Future<Comment> post(int factId, String text, {required String operationId});
  Future<void> delete(String commentId, {required String operationId});
  Future<LikeState> setLiked(int factId, {required bool liked, required String operationId});
}
abstract interface class PlaceQuestionRepository {
  Future<PlaceQuestionStatus> status(int factId);
  Future<PlaceAnswer> ask(PlaceQuestion question);
  Future<void> report(PlaceAnswer answer, String reason, {String? details});
}
```

Beide Module sind tief: hinter `post` liegen Vertrauen, Wortliste, Grenzen und Coins, die App lernt nur den Zustand kennen.
Jeder Port hat von Anfang an zwei Adapter, Supabase und Fake, die Naht ist also echt. In der Edge Function gibt es zwei weitere
Nähte: `AnswerModel` (Anthropic und eine feste Antwort für Tests, später vielleicht ein anderer Anbieter) und `QuestionLedger`
(`begin`, `finish`).

- **Einbau:** `FactPage` hat schon den Platzhalter `moderation` vom Typ `Widget? Function(Fact)` (`fact_page.dart:343`). Genauso
  kommen `conversation` und `placeQuestions` dazu, gefüllt in `lib/app/comments/` und `lib/app/place_questions/`. Die
  Lesebuchseite bekommt denselben zweiten.
- **Wiederverwendet:** `ModerationActions` und `ModerationTarget` (neues Ziel Kommentar), `reloadHiddenByBlock`,
  `EdgeFunctionCall`, `return_to_origin.dart`, `guestFunctionsProvider`, `LinkOpener`, Kauf und Wiederholung aus
  `lib/app/kiosk`.
- **Auf dem Gerät:** Entwürfe und Gastherzen je Konto, eingetragen in `account_data_wipe.dart`.
- **Neue Route:** `/profile/review` für die Moderation, sichtbar nur mit Rolle, geprüft vom Server. Heute gibt es dafür nur SQL.
- **Schalter:** aus P124, dazu `enabled` auf dem Server. Aus heißt: der Abschnitt fehlt ganz.

## 7. Arbeitspakete

Jedes beginnt mit einem roten Test an der genannten Naht. „frei“ geht sofort mit dem Fake.

| Paket | Liefert | Tests an welcher Naht | Hängt an |
|---|---|---|---|
| P129a | Kommentare lesen: Domäne, Port, Fake, Abschnitt auf der Faktseite | Widget-Test der `FactPage` mit Fake: leer, drei, viele, archiviert, Englisch, größte Schrift | frei, P124 |
| P129b | Schreiben, Entwurf durch die Anmeldung, Löschen, alle Fehlersätze | Notifier am Port, Router-Test Gast bis zurück mit Text | P129a, J153, J154 |
| P129c | Herz mit Zahl, Gastherzen beim Anmelden | Notifier am Port | P129a |
| P129d | Migration nach Abschnitt 5 | pgTAP über die öffentlichen Funktionen: Block-Falle, doppelte Operation, Coins einmal je Fakt, Löschen | D48 |
| P129e | Supabase-Adapter, Melden und Blockieren am Kommentar | Vertragstest gegen den lokalen Stapel | P129b, P129d |
| P129f | Prüfseite für die Moderation, „neue Kommentare“ für Verfasser | Widget-Test mit Fake, pgTAP je Rolle | P129d |
| P130a | Bauteil Ortsfragen mit Fake auf beiden Seiten: Einwilligung, Antwort, Beleg, keine Antwort, Pause | Widget-Test, Notifier am Port | frei, P124 |
| P130b | Function `ask-place` mit fester Antwort | `node --test` an `AnswerModel` und `QuestionLedger`: ohne Beleg keine Antwort, Abbruch gibt zurück, Modell nie vom Gerät | frei |
| P130c | Fragensatz: 60 Fragen zu 10 Fakten mit erwarteten Antworten, davon 20, auf die es keine gibt. Bezahlter Lauf, geschätzt unter 2 $ für Haiku und Sonnet zusammen | Auswertung von Hand und je Modell | J155, J156, eigenes Ja vor dem Lauf |
| P130d | Migration, Budget, Kauf im Kiosk | pgTAP: gleichzeitige Reservierung am Budgetrand, Kauf doppelt gesendet | D49 |
| P130e | Adapter, Rechtstexte, Ortsblätter im Importwerkzeug | Vertragstest | P130a bis P130d |

**Rechtstexte dazu** (`docs/legal/`, danach juristisch prüfen): Datenschutz 5 (Kommentare, Benutzername öffentlich), neuer
Abschnitt 9.10 für den KI-Anbieter, 12 (Fristen), 13 (Alter), 14 (USA). Nutzungsbedingungen 4, 8 und 9: Regeln für Kommentare,
Begründung bei Entfernung, Widerspruch, KI-Antworten können falsch sein. In den Store-Angaben ändern sich Nutzerinhalte,
Altersfreigabe und Datenweitergabe.

## 8. Selbst gegrillt

- **Produkt: Wozu überhaupt Kommentare?** `feature-roadmap.md:42` verlangt einen klaren Zweck. Der beste, den ich finde:
  Ortskundige ergänzen („die Glocke läutet nur noch samstags“) und melden Fehler. Für „schön!“ gibt es das Herz.
- **Produkt: Leere Kommentarfelder wirken tot.** Stimmt. Bei null Kommentaren steht deshalb nur eine Zeile „Warst du dort?
  Erzähl, was dir aufgefallen ist.“, kein Kasten mit „0 Kommentare“.
- **Schummler: Ich lösche und schreibe neu.** Der Anspruch hängt an Konto und Fakt, es zahlt einmal. **Und mit fünf Konten?**
  Jedes muss dafür zum Ort laufen und auf Freigabe warten, für 2 Coins.
- **Schummler: Ich breche die Antwort kurz vor dem Ende ab.** Die Function läuft zu Ende und bucht. Weil wir keine Antworten
  speichern, fragt dieselbe Kennung die KI genau ein weiteres Mal. Danach ist Schluss.
- **Eltern: Was liest mein Kind dort?** Die App ist laut Bedingungen ab 16. Kommentare sind geprüft, die KI kennt nur unsere
  Texte. Trotzdem sind 16- und 17-Jährige minderjährig, und Anthropic verlangt für Produkte mit Minderjährigen eigene
  Schutzmaßnahmen (J157).
- **Datenschutz: Was geht hinaus?** Frage, vorige Frage mit Antwort, unsere Texte, Sprache. Keine Kontonummer, keine IP-Adresse
  der Person, kein Standort. Der Anbieter löscht im Normalfall nach 30 Tagen, bei Verdacht auf Missbrauch bis zu zwei Jahre, und
  trainiert damit nicht ohne Erlaubnis. Im direkten Zugang gibt es keine Verarbeitung nur in der EU (J155).
- **Datenschutz: Dürfen wir Kommentare der KI zum Filtern geben?** Technisch leicht, aber es wäre eine neue Weitergabe. Deshalb
  nicht.
- **Stores:** Apple 1.2 will Filter, Melden, Blockieren und einen Kontakt, 5.1.2(i) die Erlaubnis vor der Weitergabe an eine
  fremde KI. Google Play will KI-Antworten in der App meldbar haben. Die EU-KI-Verordnung verlangt seit August 2026 den Hinweis,
  dass man mit einer KI spricht. Alles vier steht in Abschnitt 4.
- **Dairen: Schon wieder `service_role`?** Nur zwei Funktionen, wie bei P105. Ohne sie müsste die App selbst reservieren dürfen
  und käme an die Ortsblätter. Kein Tabellenrecht.
- **Dairen: Was, wenn niemand moderiert?** Dann bleibt alles wartend, nach außen passiert nichts. Das ist der Grund für die
  Prüfung vorab. Meldungen brauchen trotzdem eine Frist, die ihr einhaltet.
- **Schwer rückholbar** ist vor allem ein Satz: KI-Antworten kommen nur aus eigenen, belegten Texten. Er verdient später einen
  ADR.

## 9. Offene Fragen

- **J153 Wer sieht einen Kommentar ab wann?** (a) Erst nach Freigabe, vertraute Konten sofort. (b) Sofort, Prüfung nur bei
  Meldung. (c) Keine Kommentare, nur Herzen. **Empfehlung:** a. Einer von euch schaut einmal am Tag auf die Prüfseite. Kann das
  niemand, dann c.
- **J154 Wer darf schreiben, und bleiben die 2 Coins?** (a) Nur wer den Fakt gesammelt hat, 2 Coins nach Freigabe. (b) Jedes
  Konto, wie im Prototyp. (c) Ohne Coins. **Empfehlung:** a.
- **J155 Modell, Anbieter und Monatsbudget für Ortsfragen?** (a) Haiku 5.5 direkt bei Anthropic. (b) Sonnet 5.6, rund zwanzigmal
  so teuer. (c) Über Amazon Bedrock mit fester Region, etwa zehn Prozent Aufschlag und ein Vertrag mehr. Ob Haiku 5.5 dort in
  einer EU-Region läuft, ist nicht geprüft. **Empfehlung:** a mit 20 $ Grenze im Monat, nachdem der Fragensatz zeigt, dass Haiku
  reicht. Das sind laufende Kosten und eine Weitergabe in die USA, beides braucht dein ausdrückliches Ja.
- **J156 Woher kommt das Wissen?** (a) Ortsblätter aus der Fakten-Pipeline, geprüft wie Fakten, zuerst für die 50 Münchner. (b)
  Nur der Fakttext, dann bleibt vieles ohne Antwort. (c) Das Gedächtnis der KI wie im Prototyp, mit erfundenen Details als
  Risiko. **Empfehlung:** a. Das ist zusätzliche Arbeit in der Pipeline, ohne sie lohnt der Teil nicht.
- **J157 Fragen je Woche, und ab welchem Alter?** (a) 5 je Woche, 5 weitere für 300 Coins, ab 16 wie die ganze App, vorher
  juristisch geprüft. (b) Wie a, aber die Einwilligung verlangt „Ich bin mindestens 18“. (c) 10 Fragen für immer wie im
  Prototyp. **Empfehlung:** a. Sagt die Prüfung nein, dann b.
- **D48 Vertrag Kommentare:** Tabellen und Funktionen aus Abschnitt 5 so in Ordnung, samt Erweiterung von `content_reports` und
  dem Anlass `comment_visible`? **Empfehlung:** ja, als eigener PR-Entwurf.
- **D49 Vertrag Ortsfragen:** zwei Funktionen nur für `service_role`, der Schlüssel als Secret der Function, das Budgetschloss
  in der Datenbank, und das offizielle Paket `@anthropic-ai/sdk` mit fester Version in Deno? **Empfehlung:** ja. Das Paket
  bleibt hinter der Naht `AnswerModel`.

**Quellen, abgerufen am 23.12.2026:** platform.claude.com/docs (Preise, Modelle, Zitate, Datenstandort, Aufbewahrung),
privacy.claude.com, support.claude.com Artikel 9307344 (Minderjährige), Apple App Review Guidelines, Google-Play-Richtlinien zu
KI- und Nutzerinhalten. Zu Art. 50 der KI-Verordnung nur Kanzleitexte, der Gesetzestext gehört in die Rechtsprüfung.
