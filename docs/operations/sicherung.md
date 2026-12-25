---
id: OPS-BACKUP
status: proposed
owner: operations
scope:
  - backend
  - backup
load_when:
  - backup_restore
  - migration
---

# Datenbank sichern und zurückspielen

Stand 25.12.2026. **Noch nicht eingeschaltet.** Janek entscheidet, wo die Sicherungen
liegen (J374). Bis dahin gibt es nur die Skripte in `tool/backup/`. Sie sind mit einer
lokalen Datenbank durchgespielt, nie gegen das echte Projekt.

## Worum es geht

Supabase sichert erst im bezahlten Tarif jeden Tag
([Quelle](https://supabase.com/docs/guides/platform/backups)). Wir holen uns die Daten
deshalb jede Nacht selbst (J73).

Die Sicherung wird mit einem **öffentlichen Schlüssel** verschlossen. Man kann ihn sich
wie ein Vorhängeschloss vorstellen: Zudrücken kann es jeder, aufsperren nur, wer den
**privaten Schlüssel** hat. Der Rechner, der nachts sichert, hat nur das Schloss. Wer
die Dateien stiehlt, kann mit ihnen nichts anfangen.

Geht der private Schlüssel verloren, ist jede Sicherung wertlos. Er gehört deshalb an
zwei Orte.

## Was gesichert wird

| Drin | Nicht drin |
|---|---|
| Alle Geschichten, Rätsel, Städte, Tagesgeschichten | Bilddateien, nur ihre Einträge |
| Konten samt Passwort (als Hash) und Anmeldungen | Einstellungen im Supabase-Dashboard, etwa Mailversand und Vorlagen |
| Sammlungen, Münzen, Punkte, Medaillen | Edge Functions und ihre Geheimnisse, zum Beispiel `ORS_API_KEY` |
| Rollen der Redaktion, Meldungen, Protokolle | Adresse und Schlüssel im Vault |
| Liste der gelöschten Konten, als eigene Datei | Tabellen, die Supabase nur für sich führt |

Den Aufbau der Datenbank (Tabellen, Regeln, Funktionen, der stündliche Löschauftrag)
legen beim Zurückspielen die Migrationen aus diesem Repository neu an. In der Sicherung
steht er noch einmal als Vergleich. Hat jemand live etwas von Hand geändert, meldet das
Zurückspielen den Unterschied.

Eine Sicherung zählt nur, wenn sie vollständig ist. `sichern.sh` zählt in der Datenbank
die Zeilen jeder Tabelle, liest den fertigen Abzug noch einmal und vergleicht. Eine
leere oder halbe Sicherung endet mit einem Fehler, und es bleibt keine Datei liegen.

## Wo die Sicherungen liegen

| | Privates GitHub-Repository | Eigener Rechner | Objektspeicher in der EU |
|---|---|---|---|
| Kosten | 0. Enthalten sind im Monat [Rechenzeit für 12 Dollar](https://docs.github.com/en/get-started/learning-about-github/githubs-plans), das sind etwa 2.000 Minuten, und [500 MB Ablage](https://docs.github.com/en/billing/concepts/product-billing/github-actions). Wir brauchen geschätzt 100 Minuten | 0 | Hetzner [6,49 Euro im Monat](https://www.hetzner.com/storage/object-storage/) ohne Steuer. Cloudflare R2 [bis 10 GB frei](https://developers.cloudflare.com/r2/pricing/), Speicherort EU [wählbar](https://developers.cloudflare.com/r2/reference/data-location/) |
| Läuft nachts | ja, auch wenn dein Rechner aus ist | nur wenn er an ist und Docker läuft | braucht trotzdem einen Rechner, der sichert |
| Altes verschwindet | von selbst, [1 bis 400 Tage einstellbar](https://docs.github.com/en/organizations/managing-organization-settings/configuring-the-retention-period-for-github-actions-artifacts-and-logs-in-your-organization) | eigenes Aufräumen nötig | über eine Regel im Speicher |
| Datenschutz | Dateien verschlüsselt. Der Lauf selbst sieht die Daten für etwa eine Minute im Klartext, auf einem GitHub-Rechner, der [auch in den USA](https://github.com/customer-terms/github-data-protection-agreement) stehen kann | Daten verlassen den Rechner nicht | Dateien verschlüsselt und in der EU |
| Fällt es aus | Mail von GitHub | merkt niemand | wie der Rechner, der sichert |

**Empfehlung: das private GitHub-Repository, Sicherungen 30 Tage aufheben.** Es kostet
nichts, läuft ohne dich, meldet Fehler und löscht Altes selbst. Leg es in einer eigenen
kostenlosen Organisation an und nicht im persönlichen Konto. Ob GitHubs
[Vertrag zur Datenverarbeitung](https://github.com/customer-terms/github-data-protection-agreement)
im kostenlosen Tarif gilt, steht dort nicht ausdrücklich. Das gehört vor dem Start
geklärt, und GitHub gehört dann in die Datenschutzerklärung. Soll gar nichts in die
USA, ist der eigene Rechner der einzige kostenlose Weg.

**Warum 30 Tage.** Wer sein Konto löscht, steht noch in den alten Sicherungen. Die
Löschseite verspricht eine Frist (Platzhalter `[BACKUP-FRIST]` in `docs/legal/`), und
dort sollte dann „spätestens 30 Tagen“ stehen. Kürzer hieße, einen Schaden zu spät zu
bemerken: Wer nur 7 Tage aufhebt und nach zwei Wochen merkt, dass Geschichten fehlen,
hat nichts mehr. Wer Dateien herunterlädt, muss sie nach 30 Tagen selbst löschen.

## Einrichten

Etwa eine Stunde Arbeit für einen Menschen. Schritt 1 bis 3 macht Janek, Schritt 4
jemand mit Zugang zur Datenbank.

**1. Schlüsselpaar erzeugen.** In Git Bash, in einem Ordner außerhalb des Projekts:

```bash
MSYS_NO_PATHCONV=1 openssl req -x509 -newkey rsa:4096 -days 36500 -subj /CN=FACT-Sicherung \
  -keyout sicherung-privat.pem -out sicherung-oeffentlich.pem
```

OpenSSL fragt nach einem Passwort. Nimm ein langes aus dem Passwortmanager. Danach
liegen dort zwei Dateien:

- `sicherung-privat.pem` und das Passwort: in den Passwortmanager und zusätzlich auf
  einen USB-Stick, der woanders liegt. Nie ins Internet, nie in ein Repository.
- `sicherung-oeffentlich.pem`: das Schloss, darf jeder sehen.

**2. Privates Repository anlegen**, zum Beispiel `fact-sicherung`. Sichtbarkeit
**Private**, Zugriff nur für Janek und Dairen.

**3. Werte eintragen**, unter **Settings**, **Secrets and variables**, **Actions**.

| Name | Art | Woher |
|---|---|---|
| `PGHOST`, `PGUSER`, `PGPASSWORD` | Secret | Supabase, **Connect**, **Session pooler**. Der direkte Zugang geht von GitHub aus [nicht](https://supabase.com/docs/guides/database/connecting-to-postgres), er braucht IPv6 |
| `FACT_DB_CA` | Variable | Supabase, **Database Settings**, [SSL Configuration](https://supabase.com/docs/guides/platform/ssl-enforcement), Text der heruntergeladenen Datei |
| `FACT_ZERTIFIKAT` | Variable | Text von `sicherung-oeffentlich.pem` |

**4. Eine Rolle, die nur lesen darf** (D127, Dairen). Mit dem Hauptpasswort könnte ein
Dieb die Datenbank auch löschen. Diese Rolle kann lesen und sonst nichts:

```sql
create role fact_backup login bypassrls password 'LANGES-PASSWORT';
grant pg_read_all_data to fact_backup;
```

`PGUSER` heißt dann `fact_backup.` und dahinter die Kennung des Projekts. Die Rolle
sieht auch die Passwort-Hashes, ihr Passwort ist also trotzdem streng geheim.

**5. Den nächtlichen Lauf anlegen**, im **privaten** Repository als
`.github/workflows/sicherung.yml`:

```yaml
name: Sicherung

on:
  schedule:
    # 1:23 Uhr UTC. Zur vollen Stunde lässt GitHub Läufe öfter aus.
    - cron: '23 1 * * *'
  workflow_dispatch:

permissions:
  contents: read

concurrency: sicherung

jobs:
  sichern:
    runs-on: ubuntu-latest
    timeout-minutes: 20
    steps:
      # Fester Stand: Dieser Lauf kennt das Datenbank-Passwort und soll nichts
      # ausführen, was niemand gelesen hat. Beim Hochsetzen die Änderungen ansehen.
      - uses: actions/checkout@v4
        with:
          repository: Daigon2/flutter-fact
          ref: HIER-DIE-40-STELLIGE-COMMIT-NUMMER
          persist-credentials: false

      - name: Sichern und verschlüsseln
        env:
          PGHOST: ${{ secrets.PGHOST }}
          PGUSER: ${{ secrets.PGUSER }}
          PGPASSWORD: ${{ secrets.PGPASSWORD }}
          FACT_DB_CA: ${{ vars.FACT_DB_CA }}
          ZERTIFIKAT: ${{ vars.FACT_ZERTIFIKAT }}
        run: |
          printf '%s\n' "$ZERTIFIKAT" > "$RUNNER_TEMP/zertifikat.pem"
          bash tool/backup/sichern.sh "$RUNNER_TEMP/zertifikat.pem" sicherung

      - uses: actions/upload-artifact@v4
        with:
          name: sicherung
          path: sicherung/
          retention-days: 30
          if-no-files-found: error
          compression-level: 0
```

**6. Einmal von Hand starten:** **Actions**, **Sicherung**, **Run workflow**. Danach die
Datei herunterladen und sofort eine Probe machen (nächster Abschnitt). Erst dann gilt
die Sicherung als eingerichtet. Solange die Datenbank kein Konto und keine Geschichte
hat, endet der Lauf absichtlich mit einem Fehler.

## Zurückspielen

Du brauchst Docker, Git Bash, diesen Projektordner, den privaten Schlüssel und vom Lauf
unter **Actions** die Datei `sicherung`. Darin stecken `fact-….cms` und
`loeschliste-….cms`. Nimm die Löschliste **immer vom neuesten Lauf**, auch wenn du eine
ältere Sicherung einspielst. Sonst sind Konten wieder da, die inzwischen gelöscht wurden.

Das Ziel muss leer sein und dieselben Migrationen haben wie die Sicherung. Passt etwas
nicht, sagt das Skript, was, und ändert nichts.

### Probe auf dem eigenen Rechner

Einmal im Vierteljahr und vor jeder größeren Änderung an der Datenbank:

```bash
npx supabase@2.116.0 start
npx supabase@2.116.0 db reset --no-seed
export PGHOST=host.docker.internal PGPORT=54322 PGUSER=postgres PGPASSWORD=postgres PGSSLMODE=disable
bash tool/backup/zurueckspielen.sh fact-….cms loeschliste-….cms sicherung-privat.pem
npx supabase@2.116.0 stop --no-backup
```

Die letzte Zeile löscht die Probe wieder. Das ist wichtig, denn darin stehen echte Konten.
Wer auf diesem Rechner schon eine lokale FACT-Datenbank zum Entwickeln hat, verliert sie dabei.

### Ernstfall im selben Projekt

Der beste Weg, wenn das Projekt noch lebt und nur die Daten kaputt sind. Adresse,
Schlüssel, Functions, Vault und Bilder bleiben stehen. **Das löscht die Live-Datenbank.**
Nur zu zweit, und vorher noch einmal sichern, auch wenn der Zustand kaputt ist.

1. Im Dashboard neue Anmeldungen abschalten (**Authentication**, **Allow new users to
   sign up**), damit niemand dazwischenkommt.
2. Im **SQL Editor** ausführen. Ohne diesen Schritt scheitert Schritt 3, weil die Rollen
   von früher noch da sind:

   ```sql
   drop schema app, private cascade;
   revoke all on schema extensions from fact_runtime;
   drop role fact_runtime, fact_public_reader;
   ```

   Lass das Schema `public` in Ruhe. Wird es gelöscht, verliert die App ihre
   Leserechte, und das fällt erst auf, wenn man sie benutzt.
3. Alles neu aufbauen, mit dem Stand des Repositorys, zu dem die Sicherung gehört:
   `npx supabase@2.116.0 db reset --linked --no-seed`
4. `PGHOST`, `PGUSER`, `PGPASSWORD` und `FACT_DB_CA` setzen, dieses Mal mit dem Benutzer
   `postgres`, und `zurueckspielen.sh` starten wie oben.
5. Die Liste „Danach von Hand“ durchgehen, Anmeldungen wieder einschalten.

### Neues Projekt

Nur wenn das alte Projekt weg ist. `supabase link`, `supabase db push`, dann
`zurueckspielen.sh`. Das neue Projekt hat eine andere Adresse. Die App in den Stores
kennt nur die alte und braucht ein Update.

### Danach von Hand

| Was | Selbes Projekt | Neues Projekt |
|---|---|---|
| Vault, damit gelöschte Konten wirklich verschwinden | bleibt | `project_url` und `publishable_key` eintragen, Befehl unten |
| Edge Functions | bleiben | alle neu einspielen, dazu `ORS_API_KEY` und `ANTHROPIC_API_KEY`, soweit benutzt |
| Bilder | bleiben | aus der eigenen Kopie hochladen, siehe unten |
| Mailversand, Mailvorlagen, Seitenadresse, Weiterleitung in die App | bleiben | neu eintragen |
| Rolle `fact_backup` | bleibt | neu anlegen, neue Werte im privaten Repository |

```sql
select vault.create_secret('ADRESSE-DES-PROJEKTS', 'project_url');
select vault.create_secret('OEFFENTLICHER-SCHLUESSEL', 'publishable_key');
select private.request_deletion_sweep();
```

Die letzte Zeile muss `sent` antworten. Zum Schluss selbst prüfen: mit einem alten Konto
anmelden, eine Geschichte einsammeln, ein Bild öffnen und die zwei Abfragen aus „Einmal
in der Woche“ in `konto-loeschen-von-hand.md` ausführen.

**Eine Lücke bleibt.** Wer sein Konto nach der letzten Nacht gelöscht hat, steht auf
keiner Liste und ist nach dem Zurückspielen wieder da. Auch Einreichungen und
Sammlungen dieses Tages fehlen. Das sind höchstens 24 Stunden.

### Bilder

Bilder stecken in keiner Sicherung. Fehlt die Datei, antwortet der Server mit einem
Fehler, obwohl der Eintrag da ist. Neu hochladen über die Redaktion hilft nicht, weil
das Bild dabei einen neuen Namen bekommt. Eine Kopie des Speichers behält die Namen:

```bash
npx supabase@2.116.0 storage cp -r ss:///published-media bilder --linked --experimental
```

Und zurück: `npx supabase@2.116.0 storage cp -r bilder/published-media ss:/// --linked --experimental`.
In Git Bash gehört vor beide Befehle `MSYS_NO_PATHCONV=1`. Es sind veröffentlichte Bilder der
Redaktion, sie dürfen also unverschlüsselt auf deinem Rechner liegen. Sobald Nutzer
eigene Fotos hochladen, gilt das nicht mehr.

## Merken, wenn der Lauf ausfällt

- **Der Lauf scheitert:** GitHub schickt eine Mail, aber
  [nur an die Person](https://docs.github.com/en/actions/concepts/workflows-and-actions/notifications-for-workflow-runs),
  die den Lauf angelegt oder die Uhrzeit zuletzt geändert hat.
- **Der Lauf startet gar nicht:** Dann kommt keine Mail. GitHub kann Läufe bei hoher Last
  [auslassen](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows).
  Deshalb einmal in der Woche unter **Actions** nachsehen, ob der oberste Eintrag von
  heute Nacht und grün ist.
- **Verdächtig wenig:** Im Lauf steht eine Zeile wie `103 Tabellen, 875 Zeilen`. Wird die
  Zahl plötzlich viel kleiner, stimmt in der Datenbank etwas nicht.
- **Kostenloses Projekt pausiert:** Supabase hält Projekte nach
  [sieben Tagen mit wenig Betrieb](https://supabase.com/docs/guides/platform/free-project-pausing)
  an. Dann scheitert auch der Lauf. Ob er allein genug Betrieb ist, ist offen.

## Was geprüft ist

Am 25.12.2026 mit einer lokalen Supabase, fünf Konten, 20 gesammelten Geschichten, zwei
Bildern und zwei gelöschten Konten.

| Probe | Ergebnis |
|---|---|
| Sichern | 3 Sekunden, 103 Tabellen, 875 Zeilen, 1,1 MB |
| Alles löschen und neu aufbauen | 55 Sekunden |
| Zurückspielen mit Vergleich | 2 bis 3 Sekunden, jede Tabelle stimmt |
| Anmelden, einsammeln, neues Konto | geht, Münzen und Nummern laufen richtig weiter |
| Nach der Sicherung gelöschtes Konto | wieder geschlossen und vom Löschlauf entfernt |
| Selbes Projekt über `db reset`, lokal nachgestellt | geht mit den drei Zeilen SQL, ohne sie scheitert es |
| Abgeschnittene Datei, ein verändertes Bit, falscher Schlüssel, alte Löschliste | abgelehnt, Ziel unverändert |
| Leere Datenbank, falsches Passwort, falsches Zertifikat, Abbruch mittendrin | Fehler, keine Datei |

**Ungeprüft** sind der Lauf auf GitHub, der Session pooler von Supabase, `db reset --linked`
und die Rolle `fact_backup` im echten Projekt. Das zeigt Schritt 6 beim Einrichten.

**Grenze:** OpenSSL verschlüsselt jede Größe, kann aber Dateien über etwa 1,5 GB nicht
mehr entschlüsseln (gemessen: 1,5 GB geht, 2,5 GB nicht). `sichern.sh` bricht deshalb bei
1,4 GB ab. Vorher werden bei 30 Sicherungen die 500 MB von GitHub knapp, nämlich ab
etwa 16 MB je Nacht. Dann scheitert das Hochladen sichtbar, und es wird Zeit für den
Objektspeicher.

Ohne Datenbank prüft `bash tool/backup/sicherung_test.sh` die Skripte, auch in der CI.
