# P69 Abgelehntes Sammeln sichtbar machen (E-120)

Stand 19.12.2026. App-Teil von P49. Bis hierher schrieb `bookFactCollect`
eine Ablehnung von `collect_fact` nur als `discovery.collect.rejected` ins
Protokoll. Der Nutzer sah die Figur jubeln und bekam keine Münzen, ohne Grund.
Am Emulator ist genau das passiert, weil seine Uhr 50 Sekunden nachging
(E-120). Jetzt sagt die App es in einem Satz, als `SnackBar` über der Seite,
auf der der Nutzer gerade ist (Karte, Akte oder Rätsel der Jagd). Die
Serverregel selbst (30 s alt, 5 s Zukunft) ist unverändert und wartet auf D13.

## Was der Server ablehnen kann und was die App sagt

Gelesen in `supabase/migrations/20261023124500_discovery_rewards.sql`
(`private.check_collection_measurement`, `private.collect_fact`) und
`20261021225158_editorial_puzzles.sql` (`private.command_begin`).

| Server | Fehlschlag in der Domain | Schlüssel |
|---|---|---|
| `22023` „GPS measurement exceeds 30s age or 5s future skew“, ebenso die Vorprüfung im Gerät | `CollectMeasurementStale` | `collect.notice.clock` |
| `22023` „outside 50 metre collection radius“ | `CollectOutOfRange` | `collect.notice.distance` |
| `22023` „GPS accuracy must be between 0 and 30 metres“, „finite latitude/longitude required“ | `CollectGpsTooInaccurate`, `CollectInvalidPosition` | `collect.notice.location` |
| `22023` „published located fact required“, „live city required“ | `CollectFactUnavailable` | `collect.notice.fact` |
| `42501` „registered account required“ | `CollectAccountRequired` | `collect.notice.account` |
| keine Antwort (Ausnahme außerhalb von PostgREST) | `CollectUnavailable(reachedServer: false)` | `collect.notice.network` |
| `0A000` „discover reward configuration unavailable“, unbekannter Text, Antwort ohne lesbare Daten | `CollectUnavailable(reachedServer: true)` | `collect.notice.unconfirmed` |
| `22023` „operation_id payload conflict“ | `CollectOperationConflict` | `collect.notice.unconfirmed` |
| Erfolg mit `already_claimed` und 0 Münzen | keine Ablehnung | `collect.notice.alreadyCollected` |

Die Zuordnung steht in `collectNoticeKey` (`fact_collect_booking.dart`) als
`switch` über die versiegelte Klasse; kommt ein Fehlschlag dazu, baut der Code
nicht mehr, bis er einen Satz hat.

## Was sich nicht unterscheiden lässt

- **Messung zu alt oder Uhr falsch.** Der Server meldet beides mit demselben
  Text, und auch im Gerät gibt es kein Merkmal: die Vorprüfung vergleicht die
  Zeit der Ortung mit der Uhr des Geräts, und welche Uhr die Zeit der Ortung
  stellt, hängt vom Ortungsdienst ab. Ein Satz deckt beides ab. Er schickt in
  die Einstellungen für Datum und Uhrzeit, weil der Nutzer nur die Uhr selbst
  richten kann, und sagt „wohl“, weil es nicht sicher ist.
- **Abgemeldet.** `42501` kommt nur, wenn das Konto auf dem Server nicht als
  registriert gilt. Als Gast fragt die App den Server gar nicht
  (`collectionSignedInProvider`). Eine abgelaufene Sitzung beantwortet
  PostgREST nach Lehrbuch mit `PGRST301` und nicht mit `42501`; das ist nicht
  gemessen. Sie fiele unter `unconfirmed`, nicht unter `account`.
- **Server antwortet, aber anders als erwartet.** Bei einer Antwort ohne
  lesbare Daten kann der Server gebucht haben. Deshalb sagt `unconfirmed`
  nichts über Münzen, nur dass der Fund gespeichert und nicht bestätigt ist.
  Damit das geht, trägt `CollectUnavailable` jetzt `reachedServer` (E-200).

## Was die Sätze nicht versprechen

Ein abgelehnter Fakt bleibt in der lokalen Sammlung und wird später ohne
Münzen nachgetragen (E-120). Die Karte bietet ihn also nicht noch einmal an.
Kein Satz sagt deshalb „versuch es noch einmal“; der zur Uhr sagt, was für die
nächsten Funde hilft. Ob ein abgelehnter Fakt sammelbar bleiben soll, ist
Teil von J66.

## Barrierefreiheit

Die `SnackBar` ist eine Live-Region, ein Screenreader liest den Satz vor. Sie
steht 6 Sekunden, länger als der Standard, weil die Sätze lang sind. Kontrast und Tippflächen geprüft mit `expectMeetsGuidelines`
(`test/support/accessibility.dart`, darin `text_contrast.dart`) in hell und
dunkel, Deutsch und Englisch. Am Gerät zu prüfen: Lage über der Tab-Leiste
der Karte und über dem Rätsel der Jagd.

## Tests

- `test/features/discovery/presentation/fact_collect_rejection_test.dart`:
  jeder Fehlschlag auf seinen Schlüssel, jeder Satz in beiden Sprachen und
  verschieden, der Satz zur Uhr nennt Datum, Uhrzeit und Einstellungen; am
  Bildschirm Uhr (vier Fälle mit Barrierefreiheit), Abstand, schon gesammelt,
  belohnt ohne Hinweis, Gast ohne Hinweis, Hinweis nach geschlossener Akte.
- `supabase_collection_repository_test.dart`: `reachedServer` für `0A000`,
  Antwort ohne `data` und Netzfehler.

Mutationsprobe von Hand, alle sechs fallen auf: Uhr auf Netz umgebogen,
`reachedServer` in der Zuordnung übergangen, Hinweis bei Ablehnung leer,
Hinweis bei `already_claimed` aus, PostgREST-Antwort und Antwort ohne `data`
als Netzfehler.
