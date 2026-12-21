# Janeks Antwort auf „Antworten auf Fragen an Dairen“ (21.12.2026)

Stand: 21.12.2026. Bezieht sich auf `docs/rebuild/antworten-dairen-2026-12-21.md`
(PR #72). Dieses Dokument ist für Dairen und sein Codex gedacht. Es hält fest, was
Janek als Produktverantwortlicher entschieden hat, was aus PR #72 übernommen wird
und wer was als Nächstes baut.

## 1. Übernommen aus PR #72

Alles aus PR #72 gilt, außer den zwei Punkten in Abschnitt 2. Im Einzelnen:

- **Kein Sammel-Deploy** der dreizehn Migrationen. „Deploy to production“ bleibt
  aus, bis Datenbankzugang (`28P01`), der bisher ausgebliebene Deploy, eine
  Backup- und Restore-Probe und die SQL-Blocker geklärt sind.
- **Konto löschen:** `20261216120000_delete_account.sql` geht so nicht live. Der
  Auth-Delete läuft künftig über einen eng begrenzten serverseitigen Admin-API-Schritt,
  ausgestellte JWTs bleiben für FACT-Aktionen gesperrt. Damit entfällt der Vorschlag
  aus J67 (Skript, das die Kontokennung als Token-Inhalt setzt). Die Löschseite für
  Google Play (`docs/store/konto-loeschen.md`) geht erst online, wenn der neue Weg
  am echten Projekt läuft.
- **Routendienst:** nur über Edge Function mit geheimem Schlüssel, Host
  `api.heigit.org`, Limits je Konto, Cache, Timeout, Luftlinie als Rückfall.
- **Uhr beim Sammeln (D13):** Messalter in Millisekunden statt Geräteuhr, aber erst
  nach dem geforderten Nachweis zur Frische des GPS-Fix auf Android und iOS.
- **Neue Fakten:** bestehende Entwurf- und Freigabestrecke erweitern, kein breites
  Import-RPC mit `service_role`. Lösungsmarker (`→ ANTWORT_KURZ`) aus Import und
  Seed entfernen und in `validate_puzzle` abweisen.
- **Bilder:** erst mit geprüftem Upload-Pfad, ausgeliefert über kurzlebige signierte
  URLs, keine dauerhafte öffentliche Bucket-URL.
- **D5, D6, D7, D8, D9, D12** wie in PR #72 beschrieben. `url_launcher` ist
  freigegeben (fest gepinnt).

## 2. Entscheidungen von Janek

### 2.1 Jeder Fakt in jeder Sprache der App (E8 gilt, D11-Rückfall entfällt)

Janek bestätigt E8 vom 16.12.2026, und zwar ohne Ausnahme (Fassung vom
21.12.2026, ersetzt die Zwischenfassung mit „nur Deutsch“): **Jeder Fakt gibt es
in jeder Sprache der App, heute Deutsch und Englisch.** Alle Nutzer sehen alle
Fakten, jeweils in ihrer Sprache. Eine Ausnahme für einzelne Fakten gibt es
nicht, auch keinen deutschen Rückfall für englische Nutzer.

Folgen:

- `20261216140000_base_languages.sql` muss in diesem Punkt **nicht**
  zurückgebaut werden: Die Pflicht zu beiden Sprachen für Fakten ist gewollt.
  Die übrigen Punkte aus PR #72 (testbare Fachregel, keine doppelte
  widersprüchliche Prüfung in Trigger und Funktion) bleiben gültig.
- Rätsel und Hinweise folgen derselben Regel: spielbar nur in allen Sprachen.
- Kommt später eine Sprache dazu, gilt die Pflicht auch für sie, bevor sie in
  der App wählbar ist.
- Die neuen Fakten aus Janeks Pipeline kommen von Anfang an zweisprachig. Der
  alte Bestand bleibt liegen (Empfehlung zu J31).

### 2.2 Testen ohne „Teststadt“-Skript

Janek nimmt Dairens Einwand an: Kein Skript, das in Produktion Schutztrigger
abschaltet oder Spieljournale umschreibt. `laden.sql` und `entfernen.sql` werden im
Live-Projekt nicht verwendet, `pruefen.sh` läuft in der Wegwerf-CI.

Getestet werden muss die App trotzdem am echten Handy und gegen das echte Projekt.
Deshalb:

- **Zum Testen dienen echte Fakten aus Janeks Pipeline**, eingespielt über den
  normalen Redaktionsweg (Entwurf, Prüfung, Freigabe) wie jeder andere Inhalt.
  Idealerweise liegen sie an Orten, an denen Janek selbst laufen und sammeln kann.
- Gefallen sie nicht, werden sie **nicht gelöscht, sondern auf dem normalen Weg
  zurückgenommen** (`published` nach `archived`, das Schema kennt den Übergang).
  Es gibt keinen Sonderweg und keine Sonderstadt.
- Getestet wird mit echten Konten von Janek und Dairen. Münzen und Fortschritt aus
  diesen Tests bleiben stehen; das ist in Ordnung.

**Frage an Dairen:** Gibt es für „veröffentlicht nach archiviert“ schon eine
Redaktionsfunktion, oder muss sie gebaut werden? Und was soll mit gesammelten
Einträgen und Belohnungen zu einem Fakt passieren, der archiviert wird (bleiben,
ausblenden, nichts)?

## 3. Wer baut was

Damit nicht zwei Seiten dasselbe bauen, schlägt Janek diese Aufteilung vor. Bitte
bestätigen oder ändern.

**Flutter-Repo, gebaut von Claude, jeweils als PR mit Tests, Review durch Dairen
bei allem, was SQL enthält:**

1. `url_launcher` einbinden (Datenschutz-Link), auf Android und iOS geprüft.
2. Passwort-Rücksprung `de.factapp.fact://passwort-neu` in der App, mit Tests.
3. D13 in der App: Messalter in Millisekunden, mit Nachweis zur Fix-Frische und
   Tests für falsche Uhr, alten Cache-Fix und Uhrwechsel. Die zugehörige
   Server-Änderung an `collect_fact` als Migration im selben PR.
4. Lösungsmarker: Seed bereinigen, `validate_puzzle` erweitern, Migration mit Tests.
5. `pruefen.sh` in die Wegwerf-CI.
6. Die App zeigt „Konto löschen“ nicht als betriebsbereit, solange der neue Weg
   nicht live ist.

**Bei Dairen, weil es Zugang zum Projekt oder sein Schema-Design braucht:**

1. Datenbankzugang (`28P01`) reparieren, Ursache des ausgebliebenen Deploys finden,
   Backup und Restore-Probe.
2. Redirect-URL in Supabase Auth eintragen, sobald das Projektziel geprüft ist.
3. Entwurf für den neuen Löschweg (Admin-API-Schritt, Sperre, Storage-Besitz). Wenn
   Dairen nur den Vertrag festlegt, kann Claude ihn bauen.
4. Editor-Verträge für Hook, Übersetzung, Rätsel und Hinweise festlegen (Namen,
   Felder, Fehlercodes). Gebaut werden können sie dann von Claude.
5. Kostenloses ORS-Konto anlegen oder Janek sagen, dass er es anlegen soll; der
   Schlüssel kommt nur in die Edge-Function-Umgebung.
6. Die Frage aus 2.2 zum Archivieren.

Danach prüft Dairen den gesamten ausstehenden SQL-Stand gegen eine frische Datenbank
und gibt den Produktionsdeploy frei.
