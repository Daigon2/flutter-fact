# P106 Vorschlag: Orte außerhalb einer FACT-Stadt (Entwurf für Dairen)

Stand 23.12.2026, gelesen am Commit `3c51346`. **Entwurf, nichts davon ist gebaut.** Grundlage ist
das Gespräch von Dairen und Janek am 22.12.2026 (D36, D27): Eine Geschichte darf überall spielen,
gehört zu ihrem wirklichen Ort und steht im Reisebuch bei der nächsten FACT-Stadt, etwa als „München
und Umgebung“. Das Schema gehört Dairen (ADR-011). Gebaut wird nach dem Start.

Mit Datei und Zeile ist gelesen, **gemessen** in einer Wegwerf-Datenbank ausprobiert (Abschnitt 10),
**Annahme** ungeprüft. `1222180000:206` meint die Migration `20261222180000_….sql`, Zeile 206.

## 1. Kurz

- Ein Ort wird eine Zeile in `app.cities` mit der neuen Art `place`. Jeder Fakt hat weiter genau
  eine `city_id`, deshalb laufen Sammeln, Rätsel und Zeitzone ohne Umbau.
- Am Ort steht, bei welcher FACT-Stadt er im Reisebuch erscheint. Das wird beim Anlegen festgehalten
  und ändert sich nur, wenn die Redaktion es ausdrücklich umstellt.
- Alte App-Versionen zeigen solche Geschichten im Band der nahen Stadt, ohne Update.

## 2. Was heute bricht

| Teil | Beleg | Ohne Stadt |
|---|---|---|
| Fakt speichern | `1021225153:105`, `city_id uuid not null` | `23502` (gemessen) |
| Freigeben | `1222180000:206` | `22023`, `missing: city_id` (gemessen) |
| Entwurf der Pipeline | `1222110000:48`, `city_id` muss Text sein | `22023`. Der Vertrag aus P93 kennt keinen Fakt ohne Stadt. |
| Veröffentlichen | `1216140000:60` und `:70` | verlangt eine Stadt mit Status `live` und ihren Namen auf Deutsch und Englisch |
| Karte | `1222180000:465`, fester Join in `public.facts`; Leseregel `1021225158:428` | die Geschichte fehlt ganz |
| Archivierte im Reisebuch | `1222180000:416` | fehlt |
| Sammeln | `1023124500:118` | „live city required“ |
| Offline gemerkte Funde, Lesezeichen | `1022102352:106` und `:120` | „published fact required“ |
| Rätsel und Hinweise | `1222090000:79`, `1216130000:84` und `:108`, `1216160000:46` und `:147` | keine Antwort, kein Hinweis, kein Rätsel |
| Medaillen | `1218100000:53`, Ortszeit aus `cities.timezone` | der Fund zählt nirgends |
| Stadtfortschritt | `1222100000:182` | zählt nicht |
| Rangliste | `1218110000:98`, dort `left join` | Punkte gesamt gehen. Die Woche rechnet in UTC, je Stadt fehlt der Fund. |
| Zonen | `1021225153:113` | kein Problem, `zone_id` darf leer sein |
| Geschichte des Tages | `1209120552:13` | kein Problem, `city_id` darf dort leer sein |
| Schnitzeljagd in der App | `hunt_city.dart:26` | fällt heraus. Zu einer Jagd gehören mehrere Geschichten in Laufweite, bei einem Dorf fehlen die ohnehin. |
| Reisebuch in der App | `library_city_key.dart:109` | gesammelt, steht aber in keinem Band |

Zusammen hängen 14 Stellen auf dem Server fest an der Stadt eines Fakts. Vier weitere Beobachtungen
bestimmen den Entwurf:

1. **Ein veröffentlichter Fakt lässt sich keiner anderen Stadt zuordnen.** `guard_fact` friert ihn
   ein (`1021225158:248`), gemessen: `55000 published fact edits not activated`. Was später
   beweglich sein soll, darf nicht am Fakt stehen.
2. **Ein Dorf als normale Stadt anzulegen geht heute schon, hat aber Folgen.** Gemessen: Es steht
   sofort in `public.cities` neben München, und wer seine einzige Geschichte sammelt, bekommt 100
   Prozent und das Stadtsiegel.
3. **München reicht schon jetzt über die Stadtgrenze.** Im Seed liegt ein Münchner Fakt 31,0 km von
   der Mitte entfernt (gemessen).
4. **Der Creator schickt keinen Ortsnamen mit** (`story_draft.dart:420`), nur die Koordinaten. Den
   Namen muss die Redaktion eintragen.

## 3. Drei Wege

**A. Ort als Art von Stadt (empfohlen).** `app.cities` bekommt `kind` (`city` oder `place`) und
`near_city_id`. Der Fakt zeigt wie bisher auf eine Zeile in `app.cities`.

**B. `facts.city_id` darf leer sein, Orte in eigener Tabelle.** Fachlich am saubersten benannt, aber
alle 14 Stellen müssen den leeren Fall lernen, dazu Zeitzone, Leseregeln und die Verträge der
Pipeline. Wird aus einem Ort später eine FACT-Stadt, müssten seine Fakten umziehen, und genau das
verbietet `guard_fact`.

**C. Eigene Tabelle für Orte, `facts.city_id` nennt die Stadt im Reisebuch.** Der kleinste Umbau,
denn nichts am Sammeln ändert sich. Er verliert aus drei Gründen: die Zuordnung ist mit dem Fakt
eingefroren, eine neue Stadt könnte also nie etwas übernehmen. Für Orte fern jeder Stadt gibt es
keinen richtigen Wert. Und Funde in Garmisch zählten für Siegel und Rangliste von München, im
Ausland mit falscher Zeitzone.

**Empfehlung: A.** Das Umhängen ändert eine Zeile am Ort und keinen Fakt. Ein Ort, der selbst
FACT-Stadt wird, behält seine Kennung und alle Fakten. Beides ist gemessen. Der Preis: `app.cities`
enthält dann auch Dörfer, und wer Städte auflistet, muss `kind` beachten. Das betrifft sieben
Stellen, alle in Abschnitt 5.

## 4. Vertrag: Tabelle und Regeln

```sql
alter table app.cities
 add column kind text not null default 'city' check (kind in ('city','place')),
 add column near_city_id uuid,
 add column near_kind text generated always as
  (case when near_city_id is not null then 'city' end) stored,
 add constraint cities_id_kind unique (id, kind),
 add constraint cities_near_is_city foreign key (near_city_id, near_kind)
  references app.cities (id, kind) on delete restrict,
 add constraint cities_near_only_place check (kind = 'place' or near_city_id is null);
```

`near_kind` ist nur dafür da, dass der Fremdschlüssel auf eine echte Stadt zeigen muss. Gemessen
lehnt die Datenbank damit drei Fälle ohne Trigger ab: ein Ort bei einem Ort, eine Stadt mit
Bezugsstadt, und eine Stadt mit Umgebung zum Ort zurückzustufen.

**Nächste Stadt.** `private.nearest_city(location)` nimmt die nächste Zeile mit `kind = 'city'`,
Status `live` und Mittelpunkt, gemessen als Luftlinie auf dem Erdellipsoid. Bei gleichem Abstand
gewinnt der kleinere Slug, wie in der App (`city_at.dart`, `supabase_city_repository.dart:43`).

| Abstand zur nächsten FACT-Stadt | Vorgabe |
|---|---|
| bis 30 km, egal in welchem Land | gehört zur Stadt selbst, wie heute in der App (`city_at.dart:6`) |
| über 30 bis 100 km, gleiches Land wie die Stadt | eigener Ort, im Reisebuch bei dieser Stadt |
| weiter weg oder anderes Land | eigener Ort ohne Bezugsstadt, im Reisebuch „Unterwegs“ |

Von der Münchner Mitte gemessen: Dachau 17 km, Augsburg 55, Garmisch 78, Innsbruck 96 (anderes Land,
also „Unterwegs“), Regensburg 108, Salzburg 119. Die 100 km sind mein Vorschlag und eine Frage an
Janek. Die Redaktion darf in jedem Fall anders entscheiden.

**Eine Abweichung, die ihr sehen sollt:** „Gehört zum wirklichen Ort“ hieße streng, dass auch Dachau
ein eigener Ort ist. Ich lasse den Umkreis von 30 km bei der Stadt, weil App, Rangliste und
vorhandene Fakten so rechnen. Der wirkliche Ort steht dann im Feld `place` am Text. Soll aus einem
Nachbarort je eine eigene FACT-Stadt werden, legt die Redaktion ihn besser gleich als Ort an, denn
aus München kann später kein Fakt mehr heraus.

**Wann es feststeht.** Beim Anlegen des Ortes, gespeichert in `near_city_id`. Kommt Augsburg als
FACT-Stadt dazu, bewegt sich nichts von selbst. Die Redaktion bekommt eine Liste der Orte, die jetzt
näher an Augsburg liegen, und stellt um, mit Grund und Protokoll. Danach wechseln auch schon
gesammelte Geschichten den Band. Punkte, Münzen und Medaillen bleiben unberührt.

**Ort wird Stadt.** `kind` auf `city`, `near_city_id` leeren, echten Slug setzen, dazu die
Stadtinhalte. Das ist selten und bleibt eine Migration. Punkte aus der Zeit davor zählen dann in der
neuen Stadtrangliste mit, weil sie aus dem Journal gerechnet wird.

## 5. Vertrag: Views und Funktionen

| Stelle | Änderung |
|---|---|
| `public.cities` | nur `kind = 'city'`. Damit bleiben Städte-Blatt, Heimatort, Filter der Rangliste, „in N Städten“ und die Daily-Städte auch in alten Apps frei von Dörfern. |
| `public.facts`, `get_my_archived_facts()` | `city`, `city_slug`, `city_id` nennen bei einem Ort dessen Bezugsstadt, ohne Bezugsstadt den Ort selbst. Drei neue Spalten am Ende, siehe unten. |
| `get_my_medals()` | Stadtfortschritt nur für `kind = 'city'` (`1222100000:182`), sonst Siegel für ein Dorf |
| `medal_values` | „Weltenbummler“ zählt nur Städte (`1218100000:58`), alles andere zählt Orte mit |
| `ranking_check` | nur Städte (`1218110000:79`). `fact_public_reader` braucht dafür Leserecht auf `kind`, heute fehlt es (gemessen `42501`). |
| `set_account_preferences` | neuer Heimatort nur `kind = 'city'` (`1211133903:25`) |
| `approve_new_fact_submission` | Stadt aus den Koordinaten, siehe Abschnitt 6 |

| Neue Spalte in `public.facts` | Inhalt |
|---|---|
| `place_id` | Kennung des Ortes, `null` in einer Stadt |
| `place_names` | `{"de": "Garmisch", "en": "Garmisch"}`, `null` in einer Stadt |
| `city_relation` | `inside` in der Stadt, `around` in der Umgebung, `none` fern jeder Stadt |

Unverändert bleiben `collect_fact`, `validate_fact`, Rätsel, Hinweise, Lesezeichen, offline gemerkte
Funde und die Verträge der Pipeline. Sie sehen eine Zeile mit Status `live`, Zeitzone und Namen. Das
Sammeln an einem Ort ist mit der heutigen Funktion gemessen.

**Neue Funktionen.** Alle vier nur für `editor` und `admin`, sonst `42501`. Gäste bekommen kein
Ausführungsrecht. Die schreibenden haben Quittung und Protokoll wie die übrigen Redaktionsverträge.

| Funktion | Aufgabe | Fehler |
|---|---|---|
| `suggest_story_place(p_submission uuid)` | nächste Stadt mit Abstand, vorhandene Orte im Umkreis von 10 km, Vorgabe aus Abschnitt 4 | `42501` |
| `create_place(p_payload jsonb, p_operation uuid)` | legt einen Ort an: Namen `de` und `en`, Land, Zeitzone, Mittelpunkt, `near_city_id` (fehlt es, gilt die Vorgabe, `null` heißt keine) | `22023` bei falschem Land, falscher Zeitzone oder ohne Namen |
| `list_place_changes(p_city uuid)` | Orte, für die diese Stadt inzwischen näher wäre | `22023` keine Stadt |
| `set_place_city(p_place uuid, p_near_city uuid, p_expected uuid, p_reason text, p_operation uuid)` | stellt die Bezugsstadt um, `p_expected` ist die bisherige | `40001` inzwischen geändert, `22023` kein Ort oder keine Stadt |

- **Rechte.** Heute darf `fact_runtime` keine Stadt anlegen (gemessen). Nötig sind `insert` auf
  `app.cities` und `app.city_texts` sowie `update(near_city_id)`. `kind` steht fest in
  `create_place`, eine FACT-Stadt entsteht so nie. Für App-Rollen kommt kein Tabellenrecht dazu.
- **Slug.** `create_place` vergibt `ort-` und zwölf Zeichen aus der Kennung. So besetzt kein Dorf
  den Namen einer späteren Stadt, und zwei Neustadts stören sich nicht.
- **Sprachen.** `validate_fact` verlangt den Ortsnamen auf Deutsch und Englisch. Fehlt der
  englische, übernimmt `create_place` den deutschen, wie bei Göttingen im Seed.

## 6. Was die Redaktion bei der Freigabe entscheidet

1. `suggest_story_place` ansehen. Bis 30 km ist dann nichts zu wählen. Die Freigabe nimmt die Stadt
   aus den Koordinaten und glaubt der Angabe der App nicht mehr. Das behebt E-279. Den Ortsnamen als
   `place` ergänzen.
2. Weiter weg: einen vorhandenen Ort wählen oder mit `create_place` anlegen und seine Kennung in
   `p_corrections.city_id` geben. Das Feld gibt es seit P108.
3. Ohne Angabe bleibt es bei `22023`, `missing: city_id`. Der Server legt nie von sich aus einen Ort
   an, sonst stünden „Garmisch“ und „Garmisch-Partenkirchen“ nebeneinander.

Nennt die Redaktion eine Stadt, gilt sie immer, auch entgegen der Rechnung. In der App gibt es dafür
keine Oberfläche, es sind Aufrufe (Annahme: das bleibt so). **Vorher schon möglich:** Eilt ein Ort
in der Nähe, gibt ihn die Redaktion mit `city_id` der Stadt und dem Ortsnamen in `texts[].place`
frei. Das geht ohne Migration, ist aber endgültig und zählt voll zur Stadt.

## 7. Die App je Bildschirm, Texte als Vorschlag für Janek

| Bildschirm | Änderung | Deutsch | Englisch |
|---|---|---|---|
| Creator, „Wo?“ | Hinweis außerhalb der 30 km (`creator.place.outside`) | „Hier gibt es noch keine FACT-Stadt. Erzähl deine Geschichte trotzdem, die Redaktion ordnet sie dem richtigen Ort zu.“ | “There’s no FACT city here yet. Tell your story anyway, our editors will match it to the right place.” |
| Geschichte | Ortszeile, wenn `place` am Text fehlt | „Garmisch, Umgebung von München“, sonst nur „Hamburg“ | “Garmisch, near Munich” |
| Reisebuch, Buchrücken | Zahl der Stadt bleibt, Zusatz ab der ersten gesammelten | „12 von 40, dazu 3 aus der Umgebung“ | “12 of 40, plus 3 from nearby” |
| Reisebuch, Band | Titel mit gesammelter Umgebung, eigenes Kapitel am Ende | „München und Umgebung“, Kapitel „Umgebung“ | “Munich and around”, “Nearby” |
| Reisebuch, Orte fern jeder Stadt | ein gemeinsamer Band ab der ersten gesammelten, ohne „von N“ | „Unterwegs“, „Geschichten fern von jeder FACT-Stadt“ | “On the road”, “Stories far from any FACT city” |
| Schnitzeljagd ohne Stadt | „Hier gibt es FACT noch nicht“ stimmt dann nicht mehr | „Hier gibt es noch zu wenige Geschichten für eine Jagd. Schieb die Karte in eine unserer Städte und starte dort.“ | “There aren’t enough stories here for a hunt yet. Move the map to one of our cities and start there.” |
| Städte-Blatt, Splash | zählen nur `inside`, sonst zählt ein redaktioneller Fakt in Garmisch als Münchner | | |
| Karte, Heimatort, Rangliste, Daily, Kiosk, Medaillen | keine. Der Ballon steht an seinen Koordinaten, der Rest liest `public.cities` oder den Server. | | |

Technisch: `FactCity` bekommt Beziehung, Ortskennung und Ortsnamen. Der Bandschlüssel stimmt für
`around` schon heute, nur `none` braucht den festen Schlüssel für „Unterwegs“. Fehlt
`city_relation`, gilt `inside`, dann läuft die neue App auch am alten Server. Die
Nutzungsbedingungen 8.2 passen weiter, dort entscheidet ohnehin die Redaktion.

## 8. Reihenfolge, alte Apps, Rückweg

1. **Migration 1, Schema und Lesen:** Spalten, Views, Medaillen, Rangliste, Heimatort. Ändert an
   vorhandenen Zeilen nichts, alle sind `city`.
2. **Migration 2, Redaktion:** die vier Funktionen, Rechte, Freigabe mit berechneter Stadt.
3. **App-Update** mit Reisebuch und Texten, erst danach der erste Ort. Technisch ginge er früher.

**Alte App-Versionen** holen `public.facts` mit allen Spalten
(`supabase_fact_remote_data_source.dart:59`) und übergehen neue. Eine Geschichte in Garmisch steht
dort im Band München und zählt in „N in der Stadt“ mit. Der Server zählt sie beim Stadtsiegel nicht,
die beiden Zahlen können also um diese Geschichten auseinanderliegen. Ein Ort ohne Bezugsstadt
bekommt in der alten App einen eigenen Band mit seinem Namen. Verloren geht nichts.

**Rückweg.** Ohne angelegten Ort: alte Rümpfe einspielen, `public.facts` neu anlegen (sie verliert
drei Spalten), Spalten löschen. Mit Orten bleiben die Spalten stehen, denn an ihnen hängen
veröffentlichte Fakten. Als Notbremse setzt man einen Ort auf `archived`: Seine Geschichten
verschwinden von Karte und Sammeln, allerdings auch aus dem Reisebuch derer, die sie haben. Milder
ist `archive_fact` je Geschichte (P92). Wird eine Bezugsstadt archiviert, bleiben die Orte sichtbar
und rutschen zu „Unterwegs“ (gemessen).

## 9. Tests und Größe

- **pgTAP:** die drei verbotenen Zuordnungen, Vorgabe an den Grenzen 30 und 100 km und bei anderem
  Land, `public.cities` ohne Orte, die drei Spalten als Gast und mit Konto. Sammeln, Rätsel und
  Hinweis an einem Ort. Kein Siegel und kein „Weltenbummler“ durch Orte. Freigabe mit falscher
  `city_id` aus der App. Umhängen mit altem Stand, Wiederholung, fremde Rolle. `00_katalog`,
  `30_hook` und `91_archivieren` nennen die Spalten und ändern sich mit.
- **App:** Zeile ohne neue Spalten, `around` und `none` im Regal, Zähler ohne Umgebung, Band
  „Unterwegs“ leer und gefüllt, Texte in beiden Sprachen, 320 Punkte mit doppelter Schrift. Ein Lauf
  am Emulator vom Einreichen bis ins Reisebuch.

**Größe, geschätzt:** Migration 1 mittel (drei Spalten, drei Lesewege, vier Funktionen mit je einer
Bedingung mehr), Migration 2 mittel (vier neue Funktionen, eine geänderte, Rechte). In der App ist
das Reisebuch mittelgroß, vor allem das Kapitel „Umgebung“. Creator, Jagd und Zähler sind klein,
ebenso die Anleitung für die Redaktion.

## 10. Gemessen und nicht geprüft

**Gemessen** am 23.12.2026: Postgres 17.6 aus dem lokalen Supabase-Abbild, ohne Netz, alle 32
Migrationen und der Seed von null, danach gelöscht. Nur `auth.users.is_anonymous` habe ich von Hand
ergänzt, das legt sonst der Anmeldedienst an. Probeweise liefen dort die Spalten aus Abschnitt 4 und
die geänderten Views für Städte und Fakten, gelesen als Gast.

**Nicht geprüft:** die neuen Funktionen (nur entworfen), Rätsel an einem Ort (nur gelesen),
PostgREST, die App gegen dieses Schema, die Laufzeit von `public.facts` mit zwei Joins mehr, das
Umhängen mit den Rechten von `fact_runtime` statt als `postgres`, und die Produktion.

## 11. Fragen an Dairen

1. **Orte als `kind = 'place'` in `app.cities`?** Empfehlung: ja. Nur so bleiben Fakten beim
   Umhängen und beim Aufstieg zur Stadt unberührt.
2. **Dürfen `city`, `city_slug` und `city_id` in `public.facts` bei einem Ort die Bezugsstadt
   nennen?** Empfehlung: ja, sonst legen alte Apps je Dorf ein Buch an. Der Preis ist, dass
   `city_id` dort nicht mehr immer `app.facts.city_id` ist.
3. **Darf die Redaktion Orte selbst anlegen?** Dafür darf `fact_runtime` erstmals Zeilen in
   `app.cities` einfügen. Empfehlung: ja, nur über `create_place` mit fester Art.
4. **Soll die Freigabe die Stadt berechnen und die Angabe der App übergehen?** Empfehlung: ja
   (E-279).
5. **30 und 100 km als feste Zahlen in einer Funktion oder als Spalten je Stadt?** Empfehlung: feste
   Zahlen, bis eine Stadt wirklich eine Ausnahme braucht.

## 12. Fragen an Janek

1. **Wie weit reicht „Umgebung“?** Bis 30 km um die Mitte zählt eine Geschichte zur Stadt selbst,
   Dachau also zu München. Danach beginnt die Umgebung. Bei 60 km gehören Augsburg und Rosenheim
   dazu, bei 100 km auch Garmisch, Regensburg nicht mehr. Alles dahinter steht im Buch „Unterwegs“,
   ebenso Orte in einem anderen Land als die Stadt. **Empfehlung:** 100 km im selben Land. Das ist
   ungefähr ein Tagesausflug, und die Redaktion kann im Einzelfall anders entscheiden.
2. **Zählen Geschichten aus der Umgebung für die Stadt?** Wer 80 Prozent der Geschichten einer Stadt
   hat, bekommt das Stadtsiegel. Zählte Garmisch mit, müsste man für München auch in die Berge
   fahren, und jede neue Geschichte dort senkte den Fortschritt aller. **Empfehlung:** nein. Münzen,
   Punkte und Medaillen wie „Geschichtensammler“ gibt es trotzdem voll, nur Siegel und Rangliste der
   Stadt bleiben bei der Stadt.
3. **Was passiert, wenn eine neue FACT-Stadt näher liegt?** Jemand hat eine Geschichte aus Landsberg
   in „München und Umgebung“, dann startet Augsburg. **Empfehlung:** Nichts wandert von allein. Die
   Redaktion prüft beim Start der neuen Stadt eine Liste und verschiebt, was dorthin gehört. Beim
   Sammler steht die Geschichte dann im Buch Augsburg.

## 13. Zeilen für die anderen Dokumente

**`queue.md`, statt des bisherigen Eintrags P106:**

> - [?] **P106 Orte außerhalb einer FACT-Stadt** (D36, D27). Der Vorschlag liegt seit 23.12.2026 bei
>   Dairen: `docs/rebuild/p106-orte-ausserhalb.md`. Orte werden Zeilen in `app.cities` mit einer
>   neuen Art und fester Bezugsstadt. *Fertig, wenn* Dairen und Janek geantwortet haben; gebaut
>   wird nach dem Start in zwei Migrationen und einem App-Update.

**`fragen.md`, in D36 nach „Richtung geklärt“:**

> **Vorschlag (23.12.2026, P106):** `docs/rebuild/p106-orte-ausserhalb.md`, Fragen in Abschnitt 11.
> Neu gegenüber Möglichkeit 2: Der Ort nennt seine Bezugsstadt (`near_city_id`), und alte Apps sehen
> seine Geschichten im Band dieser Stadt.

Dazu unter „An Janek“ drei Einträge mit den nächsten freien Nummern, Text aus Abschnitt 12.

**`dairen-todo.md`, statt „Should, can wait“, Punkt 4:**

> 4. **Stories outside any FACT city (D36, P106).** Proposal ready for your review:
>    `docs/rebuild/p106-orte-ausserhalb.md`, five questions in section 11. Nothing is built, and
>    nothing will be before launch. In short: places are rows in `app.cities` with `kind = 'place'`
>    and a fixed `near_city_id`; `facts.city_id` stays mandatory; collecting, puzzles and pipeline
>    contracts stay unchanged; `public.cities` keeps listing real cities only; approval derives the
>    city from the coordinates (closes E-279). Needs one new right: `fact_runtime` may insert places
>    through `create_place`.
