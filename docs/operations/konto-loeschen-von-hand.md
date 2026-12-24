---
id: OPS-DELETE-ACCOUNT-BY-HAND
status: proposed
owner: operations
scope:
  - backend
  - identity
load_when:
  - account_deletion
  - backup_restore
---

# Ein Konto von Hand löschen

> **Vorschlag, noch nicht benutzbar.** Gehört zu
> `docs/rebuild/p79-vorschlag-konto-loeschen.md`. Die Befehle gibt es erst, wenn
> Dairen die Migration `20261223180000_account_deletion.sql` angenommen hat und
> sie eingespielt ist.

Für den Fall, dass jemand per E-Mail um das Löschen bittet (J67). Du brauchst nur
das Supabase-Dashboard im Browser. Nichts davon lässt sich zurückholen, deshalb
prüfst du in Schritt 2 genau, wen du vor dir hast.

SQL führst du so aus: links **SQL Editor**, **New query**, Zeile einfügen, **Run**.
In jeder Zeile ersetzt du `KONTONUMMER` durch die Nummer aus Schritt 2. Die
Hochkommas davor und dahinter bleiben stehen.

## Schritt für Schritt

**1. Kommt die Mail wirklich von der Person?** Steht als Absender die Adresse, mit
der sie bei FACT angemeldet ist, reicht das. Sonst schreibst du an die Adresse des
Kontos, fragst nach und wartest auf die Bestätigung. Ein Benutzername allein beweist
nichts, den sieht jeder.

**2. Kontonummer holen.** **Authentication**, dann **Users**. Die Adresse in die
Suche eingeben, die Zeile anklicken und **User UID** kopieren. Lies die Adresse
danach noch einmal.

**3. Konto schließen.** Das Datum ist der Tag, an dem die Mail kam.

```sql
select private.close_account('KONTONUMMER', 'request', '2026-12-24');
```

| Antwort | Was das heißt |
|---|---|
| `closed` | Geschafft. Ab jetzt kann niemand das Konto mehr benutzen. |
| `already closed` | Es war schon zu. Weiter mit Schritt 4. |
| `active role` | Die Person hat noch Redaktionsrechte. Siehe unten. |
| `no account` | Die Nummer stimmt nicht. Zurück zu Schritt 2. |

**4. Eine Stunde warten und nachsehen.** Daten, Dateien und Login löscht der
stündliche Lauf.

```sql
select closed_at, erased_at, login_deleted_at from private.account_closures where user_id = 'KONTONUMMER';
```

Steht in `login_deleted_at` ein Datum, ist alles weg. Ist die Spalte nach zwei
Stunden noch leer, geh zu „Wenn der Lauf es nicht schafft“.

**5. Der Person antworten**, dass ihr Konto gelöscht ist. Das muss spätestens einen
Monat nach ihrer Mail geschehen.

## Die Person hat noch Redaktionsrechte

Frag im Team nach, ob die Rolle weg darf. Dann nimmst du sie ihr und wiederholst
Schritt 3.

```sql
update private.user_roles set revoked_at = now() where user_id = 'KONTONUMMER' and revoked_at is null;
```

## Wenn der Lauf es nicht schafft

Dieselben Schritte gehen auch einzeln. Die Reihenfolge ist wichtig, und jeder
Schritt weigert sich, solange der davor fehlt.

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

Fälle, die seit einem Tag hängen. Hier sollte nichts stehen:

```sql
select user_id, closed_at, last_run_at, erased_at from private.account_closures
where login_deleted_at is null and closed_at < now() - interval '1 day';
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
gehört zu jeder nächtlichen Sicherung diese Liste, getrennt davon aufbewahrt:

```sql
select user_id from private.account_closures order by closed_at;
```

Nach dem Einspielen schließt du alle auf einmal, bevor die App wieder ans Netz geht.
Der stündliche Lauf löscht sie dann noch einmal.

```sql
select u, private.close_account(u, 'restore') from unnest(array['KONTONUMMER', 'KONTONUMMER']::uuid[]) u;
```
