# P45 Teststadt für die Live-Datenbank

Stand 16.12.2026. Entscheidung E4: Testdaten dürfen in die echte Datenbank, als
Stadt, die sich wieder entfernen lässt. Gebaut und geprüft ist alles nur lokal.
**Live ist nichts davon gelaufen.**

**Überholt seit D12 (Dairen, 21.12.2026, von Janek übernommen):** `laden.sql`
und `entfernen.sql` werden im Live-Projekt nicht verwendet, und für Testdaten
werden dort keine Wächter abgeschaltet. Abschnitt 1 beschreibt den alten Weg
über den SQL-Editor und gilt nicht mehr. Beide Skripte laufen nur noch über
`pruefen.sh`, lokal und in der CI (Abschnitt 6).

| Datei | Wofür |
|---|---|
| `supabase/teststadt/laden.sql` | legt die Teststadt an |
| `supabase/teststadt/entfernen.sql` | nimmt sie restlos heraus |
| `supabase/teststadt/pruefen.sh`, `pruefen.sql` | prüfen beide, lokal und in der CI |
| `supabase/teststadt/ziel.sh`, `ziel_test.sh` | Zielsperre für `pruefen.sh` und ihr Test (P75) |
| `tool/build_test_city.dart` | baut `laden.sql` aus `supabase/seed.sql` |

## 1. Anleitung

Du brauchst einen Browser und Zugang zum Supabase-Projekt, sonst nichts. Ein
„SQL-Editor“ ist ein Textfeld auf der Supabase-Seite: Was du dort hineinkopierst
und startest, führt die echte Datenbank sofort aus.

### Vorher klären

- [ ] Janek hat zu genau diesem Schritt Ja gesagt, zum Laden oder zum Entfernen.
- [ ] Die wartenden Migrationen sind eingespielt (Frage D2 in `fragen.md`). Eine
      Migration ist eine Änderung am Aufbau der Datenbank. Fehlt eine, bricht das
      Skript ab und nennt ihren Namen, kaputt geht dabei nichts.
- [ ] Vor dem Entfernen: Dairen weiß Bescheid, ob es ein aktuelles Backup gibt. Das
      Löschen lässt sich nicht rückgängig machen.

### Schritt 1: Bist du im richtigen Projekt?

1. Öffne `supabase.com/dashboard` und das Projekt.
2. Sieh in die Adresszeile. Dort muss `ulnhwlynoecztcykbqtj` stehen. Das ist die
   Kennung des FACT-Projekts. Steht da etwas anderes: nichts ausführen.
3. Klick links auf „SQL Editor“ und öffne eine neue, leere Abfrage.
4. Kopiere das hier hinein und starte es mit „Run“. Es liest nur.

```sql
select
  (select string_agg(slug || ' (' || status || ')', ', ' order by slug) from app.cities) as staedte,
  (select count(*) from app.facts where status = 'published') as fakten,
  (select count(*) from app.profiles) as konten,
  (select count(*) from app.collected_facts) as gesammelt,
  current_user as rolle;
```

So liest du das Ergebnis:

| Spalte | Vor dem Laden | Vor dem Entfernen |
|---|---|---|
| `staedte` | leer, oder nur echte Städte | enthält `teststadt-goettingen (live)` |
| `fakten` | 0, solange es keinen echten Inhalt gibt | 10 mehr als an echten Fakten |
| `rolle` | `postgres` | `postgres` |

Kommt stattdessen „relation app.cities does not exist“, bist du im falschen
Projekt. Steht bei `rolle` nicht `postgres`, stell sie neben „Run“ um.

### Schritt 2: Laden

1. Öffne `supabase/teststadt/laden.sql` auf GitHub, klick auf „Copy raw file“.
2. Leere das Textfeld im SQL-Editor und füge den **ganzen** Text ein. Die letzte
   Zeile muss `where c.slug = 'teststadt-goettingen';` sein.
3. „Run“. Es dauert ein paar Sekunden.
4. Unten muss stehen: `Teststadt Göttingen`, `live`, `10`, `28`.

Danach App neu starten. Auf der Karte gibt es „Teststadt Göttingen“, auch im
Städte-Blatt. Sammeln geht wie überall erst ab 50 Metern, also in Göttingen
selbst oder mit gesetztem Standort im Emulator.

**Solange die Teststadt da ist, sieht sie jeder, der die App gegen diese Datenbank
benutzt.** Vor dem Start in den Stores muss sie weg. Ebenso, bevor Göttingen als
echte Stadt freigeschaltet wird: beide lägen aufeinander.

### Schritt 3: Entfernen

Erst nachsehen, was verschwindet. Auch das hier liest nur:

```sql
select count(distinct c.user_id) as konten, count(*) as gesammelt
from app.collected_facts c join app.facts f on f.id = c.fact_id
join app.cities s on s.id = f.city_id where s.slug = 'teststadt-goettingen';
```

1. `supabase/teststadt/entfernen.sql` genauso kopieren und einfügen. Die letzte
   Zeile endet mit `limit 1) l on true;`.
2. „Run“. Supabase kann vor einer löschenden Abfrage warnen. Das stimmt hier und
   ist gewollt: bestätigen.
3. Unten muss stehen: `keine Teststadt mehr da`. Daneben steht, wie viele Fakten,
   Rätsel und Konten betroffen waren.
4. Zur Kontrolle die Abfrage aus Schritt 1 noch einmal: `teststadt-goettingen` darf
   nicht mehr dastehen, die echten Städte schon.

### Wenn etwas Rotes kommt

Es ist nichts passiert. Jedes Skript ist eine einzige Anweisung: entweder klappt
alles, oder die Datenbank bleibt, wie sie war.

| Meldung | Was tun |
|---|---|
| `diese Migrationen fehlen noch: …` | Dairen fragen (D2), danach noch einmal |
| `bitte als Rolle postgres ausführen` | Rolle neben „Run“ auf `postgres` stellen |
| `dort gibt es schon eine echte Stadt` | nicht laden, im Umkreis von 30 km ist schon echter Inhalt |
| `lock timeout` oder `deadlock detected` | gerade hat jemand gespielt: eine Minute warten, noch einmal |
| `an der Teststadt hängt fremder Inhalt` | jemand hat dort einen eigenen Fakt, eine Einreichung, eine Medaille, ein Bild oder eine Tagesgeschichte angelegt. Das löscht kein Skript, das entscheidet ihr mit Dairen |
| etwas anderes | nichts weiter ausführen, Meldung an Dairen |

Zweimal ausführen schadet bei beiden nicht.

## 2. Was in der Teststadt ist

Die zehn Göttinger Fakten des lokalen Seeds, jeder auf Deutsch und Englisch mit
Quellen, dazu 28 Rätsel mit Hinweisen. München geht nicht: kein Fakt hat dort ein
Englisch, und ohne lässt sich nichts veröffentlichen (E8). Das 29. Göttinger Rätsel
(„Wie viele Gleise …“) fehlt aus demselben Grund. In keiner Frage steht die Lösung
(E-101); der Generator bricht ab, wenn doch.

Woran man sie erkennt: Name „Teststadt Göttingen“ / „Test City Göttingen“, Kurzname
`teststadt-goettingen`, jeder Fakt in `app.fact_external_ids` unter
`fact_teststadt`, und eine Zeile `test_city_loaded` in `private.audit_log`. Das
Entfernen verlangt Kurzname **und** Protokollzeile.

**Kein Redaktionskonto.** Der Seed legt eins mit fester Kennung und Rolle an. In
der Produktion wäre das ein Konto mit Schreibrechten, das niemandem gehört.
Als Herausgeber der Fassungen steht das älteste Konto mit aktiver Redaktionsrolle
da, denn `published_by` bleibt Pflicht (P91; bis dahin war es leer). Ohne so ein
Konto bricht `laden.sql` ab. Es gibt kein Passwort, keine Adresse und nichts
aufzuräumen.

**Der Inhalt ist nicht geprüft.** Die englischen Rätsel habe ich übersetzt (J31),
und auch die Fakten gehören gegengelesen, siehe E-107 und E-108.

Nicht dabei: Stadt-Intro, Startpunkte der Schnitzeljagd und eigene Farben im
Reisebuch. Sie hängen in der App am Namen der echten Stadt. Die Jagd bietet in der
Teststadt deshalb nur „Hier wo ich bin“ an.

## 3. Was beim Entfernen mit Münzen, XP und Punkten passiert

Regel: **hinterher steht jedes Konto da, als hätte es die Teststadt nie gegeben,
nur nie im Minus.**

| Fall | Ergebnis |
|---|---|
| Münzen, XP, Punkte aus der Teststadt | werden abgezogen, ihre Buchungen gelöscht |
| In der Teststadt für Hinweise bezahlt | kommt zurück |
| Münzen von dort woanders ausgegeben | das Gekaufte bleibt, das Guthaben wird 0 statt negativ. Im Journal steht der Ausgleich als `adjustment` mit Begründung |
| Alles aus echten Städten | bleibt Zeile für Zeile gleich |
| Heimatort = Teststadt | wird leer |

Guthaben und Summe des Journals stimmen danach überein. Ohne Abzug behielten
Testende Plätze in der Rangliste, die niemand sonst erreichen kann. Alle Buchungen
eines betroffenen Kontos zu löschen, zerstörte dagegen das Journal der echten Funde.

Gelöscht werden auch die Quittungen, also die gespeicherten Antworten. Sonst bekäme
eine App, die ihre Anfrage wiederholt, weiter „gesammelt“ zurück.

**Was absichtlich liegen bleibt:**

- Die Kategorien `fun`, `hist` und `pers`, falls sie vorher fehlten. Sie gehören zur
  festen Liste der App. Echter Inhalt kann sie längst mitbenutzen oder sich beim
  Einspielen auf sie verlassen. Eine vorhandene Kategorie wird nie geändert.
- `private.audit_log`: geladen, entfernt, wie viel. Ohne Personenbezug.

**Auf den Handys der Testenden** bleibt die lokale Liste der Funde. Die App zeigt nur,
was es noch gibt; am Gerät nicht geprüft. Offene Uploads von dort lehnt der Server
danach ab.

## 4. Für Dairen: wie es an den Wächtern vorbeikommt

Veröffentlichtes ist unveränderlich, Rätsel lassen sich gar nicht löschen, Journale
sind nur zum Anhängen. Vier Wege standen zur Wahl:

| Weg | Warum (nicht) |
|---|---|
| Rolle `fact_eraser` aus P14 erweitern | Sie darf nur das Konto aus dem Token anfassen, und genau darin liegt ihr Wert. Für eine Stadt müsste diese Grenze fallen, dauerhaft. |
| Neue Löschrolle oder Funktion per Migration | Bliebe nach dem Testen als zweite Hintertür im Schema stehen. |
| `session_replication_role = replica` | Schaltet auch die Fremdschlüssel ab. Dann blieben Reste unbemerkt liegen. |
| **Zwanzig benannte Trigger in der Transaktion aus- und wieder einschalten** | **So gebaut.** Keine neue Rolle, kein neues Recht, nichts bleibt zurück. |

Warum das im Betrieb nichts schwächt:

- Zuerst nimmt das Skript `SHARE ROW EXCLUSIVE` auf alle beteiligten Tabellen. Lesen
  geht weiter, Schreiben wartet. Niemand sonst schreibt, solange ein Wächter aus ist.
- `ALTER TABLE` ist in Postgres Teil der Transaktion. Bricht etwas ab, stehen Daten
  und Wächter wie vorher. Am Ende vergleicht das Skript den Zustand aller Trigger
  mit dem Anfang.
- Die Fremdschlüssel bleiben scharf. Eine neue Tabelle, die auf Fakten oder Rätsel
  zeigt und hier fehlt, lässt das Entfernen scheitern.
- Vorher wartet es höchstens fünf Sekunden auf laufende Aufrufe.

Grenzen: Wer als `postgres` SQL ausführen darf, konnte Trigger schon immer
abschalten, das Skript schafft keine neue Macht. Auf dem echten Projekt müssen die
Tabellen `postgres` gehören; lokal ist das so, dort ungeprüft. Frage D12.

## 5. Gemessen

`bash supabase/teststadt/pruefen.sh`: 65 Prüfungen, mit und ohne Seed. Neben der
Teststadt steht eine echte Stadt mit Redaktion, Fakten, Rätseln und Konten.
Verglichen wird jede Zeile aus `app`, `private`, `auth` und `storage`.

- Beide Skripte je zweimal, mit Commit, auf einer Datenbank ohne Seed. Der zweite
  Lauf ändert keine Zeile. Nach dem Entfernen unterscheiden sich die Datenabzüge nur
  in drei Kategorien und zwei Protokollzeilen.
- Konto löschen (P14) vor und nach dem Entfernen, auch mit Korrekturbuchung.
- Abbruch mitten im Löschen: keine Zeile fehlt, jeder Wächter steht.
- Zwei Verbindungen: jemand sammelt, während entfernt wird. Hält der Aufruf 3 s,
  wartet das Skript und nimmt den neuen Fund mit. Hält er 8 s, bricht es ab.
- Neun gezielte Fehler im Entfernen-Skript, sechs davon an der Stadtgrenze. Jeder
  macht die Prüfung rot.

**Nicht geprüft:** das echte Projekt, der SQL-Editor selbst (nur nachgestellt, das
ganze Skript als eine Abfrage) und die App gegen eine geladene Teststadt.

Seit P91 sind es 61 Prüfungen, drei Löschfälle sind mit dem alten Löschweg
herausgefallen.

## 6. In der CI (P75)

Seit dem 22.12.2026 läuft die Prüfung im Job `schema` von
`.github/workflows/gates.yml` als Gate 5d, nach `supabase test db` und an
derselben Wegwerf-Datenbank. Ändert eine Migration das Schema so, dass Laden oder
Entfernen bricht, wird der Pull Request rot. Lokal gemessen: unter drei Sekunden.

`pruefen.sh` kennt keine Verbindungsadresse. Es ruft `docker exec` im Container
der lokalen Supabase auf. Drei Sperren halten es vom Live-Projekt fern:

1. `ziel.sh` weist jeden Container außer `supabase_db_*` und jeden Docker-Dienst
   außer `localhost`, `127.0.0.1` und `::1` ab, aus `DOCKER_HOST` wie aus dem
   Docker-Kontext. Exit 3, bevor Docker etwas anspricht.
2. psql läuft im Container ohne `PGHOST`, `PGHOSTADDR`, `PGPORT`, `PGSERVICE`
   und Verwandte, spricht also nur über den eigenen Socket.
3. `pruefen.sql` bricht vor dem ersten Schritt ab, wenn die Serveradresse weder
   leer (Socket) noch Loopback ist.

`ziel_test.sh` prüft die erste Sperre mit 23 Fällen, ohne Datenbank und ohne Netz:
Docker ist dort durch eine Funktion ersetzt, die jeden Aufruf mitschreibt. Zwei
Fälle laufen ganz durch `pruefen.sh` und belegen, dass bei fremdem Ziel kein
einziger Docker-Befehl abgesetzt wird. Die CI startet es im selben Schritt vor
`pruefen.sh`. Lokal: `bash supabase/teststadt/ziel_test.sh`.

`test/tool/build_test_city_test.dart` erlaubt in den Workflows genau diese zwei
Aufrufe aus `supabase/teststadt/`, keinen weiteren.
