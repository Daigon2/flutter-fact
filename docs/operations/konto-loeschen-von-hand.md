---
id: OPS-DELETE-ACCOUNT-BY-HAND
status: accepted
owner: operations
scope:
  - backend
  - identity
load_when:
  - account_deletion
  - backup_restore
---

# Ein Konto von Hand löschen

> Die Befehle gibt es, sobald die Migration `20261223119000_account_deletion.sql`
> live ist. Wie das Löschen gebaut ist, steht in
> `docs/rebuild/p79-vorschlag-konto-loeschen.md`.

Normalerweise löscht jede Person ihr Konto selbst in der App. Diese Seite ist für den
Fall, dass jemand per E-Mail darum bittet (J67). Du brauchst nur
das Supabase-Dashboard im Browser. Nichts davon lässt sich zurückholen, deshalb
prüfst du in Schritt 2 genau, wen du vor dir hast.

SQL führst du so aus: links **SQL Editor**, **New query**, Zeile einfügen, **Run**.
In jeder Zeile ersetzt du `KONTONUMMER` durch die Nummer aus Schritt 2. Die
Hochkommas davor und dahinter bleiben stehen.

## Schritt für Schritt

**1. Kontonummer holen.** **Authentication**, dann **Users**. Die Adresse in die
Suche eingeben, die Zeile anklicken und **User UID** kopieren. Lies die Adresse
danach noch einmal.

**2. Immer erst nachfragen.** Schreib eine neue Mail an die Adresse, die im Dashboard
am Konto steht, auch wenn die Bitte von dort zu kommen scheint. Einen Absender kann
jeder fälschen. Antworte deshalb nicht auf die Mail, sondern tippe die Adresse aus dem
Dashboard ein. Ein Text dafür:

> Wir haben eine Bitte bekommen, dein FACT-Konto zu löschen. Das lässt sich nicht
> rückgängig machen. Antworte auf diese Mail mit „Ja, löschen“, dann machen wir es.
> Schreib dazu, ob auch deine veröffentlichten Geschichten weg sollen. Sonst bleiben
> sie ohne deinen Namen in der App. Wolltest du das gar nicht, musst du nichts tun.

Erst wenn darauf ein Ja kommt, geht es weiter. Kommt nichts, bleibt das Konto. Hat die
Person keinen Zugriff mehr auf ihre Adresse, löschst du nichts und fragst Janek.

**3. Konto schließen.** Das Datum ist der Tag, an dem die erste Mail kam. Das letzte
Wort ist `true`, wenn auch die Geschichten weg sollen, sonst `false`.

```sql
select private.close_account('KONTONUMMER', 'request', '2026-12-24', false);
```

| Antwort | Was das heißt |
|---|---|
| `closed` | Geschafft. Ab jetzt kann niemand das Konto mehr benutzen. |
| `already closed` | Es war schon zu. Weiter mit Schritt 4. |
| `active role` | Die Person hat noch Redaktionsrechte. Siehe unten. |
| `no account` | Die Nummer stimmt nicht. Zurück zu Schritt 1. |

Eine Entscheidung über die Geschichten lässt sich danach nicht mehr ändern.

**4. Eine Stunde warten und nachsehen.** Daten, Dateien und Login löscht der
stündliche Lauf.

```sql
select closed_at, erased_at, login_deleted_at, problem from private.account_closures where user_id = 'KONTONUMMER';
```

Steht in `login_deleted_at` ein Datum, ist das Konto gelöscht. Ist die Spalte nach zwei
Stunden noch leer, geh zu „Wenn der Lauf es nicht schafft“.

Steht dann in `problem` noch `sign_in_log`, durfte die Datenbank das Anmeldeprotokoll
nicht leeren, und die Adresse steht dort noch. Sag Janek Bescheid. Unter
**Authentication**, **Audit Logs** gehört dann **Write audit logs to the database**
ausgeschaltet.

**5. Der Person antworten**, dass ihr Konto gelöscht ist. Das muss spätestens einen
Monat nach ihrer Mail geschehen.

## Die Person hat noch Redaktionsrechte

Frag im Team nach, ob die Rolle weg darf. Dann nimmst du sie ihr und wiederholst
Schritt 3.

```sql
update private.user_roles set revoked_at = now() where user_id = 'KONTONUMMER' and revoked_at is null;
```

## Wenn der Lauf es nicht schafft

Sieh zuerst nach, ob der Lauf überhaupt hinausgeht:

```sql
select private.request_deletion_sweep();
```

`sent` ist gut. `not set up` heißt, dass im Vault die Adresse oder der Schlüssel des
Projekts fehlt, dann muss Claude ihn neu eintragen. Was die Function geantwortet hat,
steht eine halbe Minute später hier. Erwartet ist 200 und `"open":0`:

```sql
select status_code, content from net._http_response order by id desc limit 1;
```

Die Spalte `problem` aus Schritt 4 nennt den Schritt, an dem es hängt: `files`, `data`,
`login` oder `finish`. Dieselben Schritte gehen auch einzeln. Die Reihenfolge ist
wichtig, und jeder Schritt weigert sich, solange der davor fehlt.

1. Nach Dateien sehen. Steht in der Antwort etwas anderes als `{}`, löschst du genau
   diese Dateien unter **Storage** in dem genannten Ordner.

   ```sql
   select private.list_account_files('KONTONUMMER');
   ```

2. Daten löschen. Hier kommt keine Antwort, nur „Success“.

   ```sql
   select private.erase_closed_account('KONTONUMMER');
   ```

3. Login löschen: **Authentication**, **Users**, die Person öffnen, **Delete user**.
4. Abschließen, dann wie in Schritt 4 oben nachsehen.

   ```sql
   select private.finish_account_erasure('KONTONUMMER');
   ```

Meldet ein Schritt `account data left:` und dahinter einen Namen mit Punkten, hör
auf und schick Dairen die ganze Zeile. Dann gibt es eine neue Tabelle, für die noch
niemand das Löschen eingebaut hat. Gelöscht ist in dem Fall noch nichts, das Konto
bleibt aber zu.

## Einmal in der Woche

Fälle, die seit einem Tag hängen, oder bei denen das Anmeldeprotokoll nicht leer
wurde. Hier sollte nichts stehen:

```sql
select user_id, closed_at, last_run_at, erased_at, problem from private.account_closures
where (login_deleted_at is null and closed_at < now() - interval '1 day') or problem = 'sign_in_log';
```

Veröffentlichte Geschichten gelöschter Konten, die noch niemand gelesen hat. Steht
im Text ein Name oder eine Adresse der Person, muss die Redaktion ihn ändern:

```sql
select c.user_id, f.id, t.language_code, t.title, t.body
from private.account_closures c join app.facts f on f.author_id = c.user_id join app.fact_texts t on t.fact_id = f.id
where c.stories_read_on is null and f.origin = 'community' order by 1, 2, 3;
```

Danach abhaken:

```sql
update private.account_closures set stories_read_on = current_date where user_id = 'KONTONUMMER';
```

## Nach dem Einspielen einer Sicherung

In einer alten Sicherung sind Konten wieder da, die seitdem gelöscht wurden. Deshalb
gehört zu jeder nächtlichen Sicherung diese Liste, getrennt davon aufbewahrt.
`tool/backup/` erzeugt sie und führt sie beim Zurückspielen aus, siehe `sicherung.md`.
Von Hand geht es so, jede Zeile ist schon der fertige Befehl:

```sql
select format('select private.close_account(%L, ''restore'', null, %L);', user_id, remove_stories)
from private.account_closures order by closed_at;
```

Nach dem Einspielen führst du alle Zeilen der letzten Liste auf einmal aus, bevor die
App wieder ans Netz geht. Der stündliche Lauf löscht die Konten dann noch einmal. War
jemand davon früher in der Redaktion, nimmt der Befehl die Rolle gleich mit.
