# P96 Archivierte Fakten im Reisebuch

Stand 22.12.2026. Grundlage: J74 (Janek), J79 (Empfehlung 1, so gebaut), der
Serverteil aus P92 (`docs/rebuild/p92-archivieren.md`, Abschnitt 4). Register:
E-216 behoben, E-218 gelesen, neu E-226 und E-227. Kein SQL, kein neues Paket.

## Was der Sammler sieht

| Ort | Archivierter Fakt, den dieses Konto gesammelt hat |
|---|---|
| Reisebuch: Regal, Buchrücken, Kapitel, Lesemodus | steht da, zählt in Zähler und Nenner seiner Stadt wie `get_my_medals` (E-215) |
| „Gemerkt“ im Reisebuch | steht da, wenn er gemerkt ist |
| Akte | öffnet sich; ohne Teilen, ohne Merken (ein gemerkter behält das Lesezeichen zum Entfernen); ein Satz unter der Aktenzeile sagt, dass er archiviert ist |
| Karte, Jagd, Daily, Stadtübersicht, Startbild | nicht da, wie für alle anderen |

Wer den Fakt nicht gesammelt hat, sieht nichts davon; die Akte sagt dann
„Fakt nicht gefunden“, wie bei jeder unbekannten Kennung.

Der Satz in der Akte (`fact.archivedNote`, über
`app_strings_supplement.dart`) ist vorläufig: „Archiviert. Auf der Karte steht
diese Geschichte nicht mehr, in deinem Reisebuch bleibt sie.“ / „Archived. This
story is no longer on the map, but it stays in your travel book.“ Der Wortlaut
ist offen an Janek, vermerkt in J79.

## Wie es gebaut ist

Kein Widget spricht mit Supabase. Der Weg ist derselbe wie für die Karte:

1. `FactRemoteDataSource.fetchMyArchivedFacts()` ruft
   `rpc('get_my_archived_facts')`, mit derselben Übersetzung der Fehler wie die
   Tabelle (`PGRST202` wird `FactRequestRejected`, `42501` wird
   `FactAccessDenied`).
2. `FactMapper.mapRecords(raw, archived: true)` setzt `Fact.isArchived` und
   `isApproved: false`. Die Zeile selbst sagt das nicht, sie hat die Form von
   `public.facts` und trägt `is_approved: true` (E-226).
3. `FactRepository.fetchMyArchivedFacts()`: fehlt die Funktion am Server
   (`PGRST202`), kommt eine leere Liste und ein Diagnoseereignis
   `facts.archived_unavailable`; jeder andere Fehlschlag geht als
   `FactFailure` weiter.
4. `myArchivedFactsProvider` (in `facts/application`): fragt nur mit Konto,
   hängt am Konto (Wechsel fragt neu, abgemeldet ist die Liste leer), schluckt
   jede `FactFailure` zu einer leeren Liste, ohne Wiederholung.
5. `travelBookFactsProvider`: veröffentlichte Fakten, dahinter die eigenen
   archivierten, ohne Doppel (`withArchivedFacts` in `facts/domain`). Regal,
   Kapitel, Lesemodus und „Gemerkt“ lesen ihn statt `allFactsProvider`.
6. `factByIdProvider` nimmt einen eigenen archivierten Fakt, wenn der
   Einzelabruf ihn nicht findet (`public.facts` verbirgt ihn).

Karte, Jagd, Daily, Stadtübersicht und Startbild lesen unverändert
`allFactsProvider`; der Test „die Karte sieht davon nichts“ hält das fest.

## Ohne die Funktion am Server

Die Live-Datenbank hat `get_my_archived_facts` erst mit dem gemeinsamen Deploy
aus P91. Bis dahin antwortet PostgREST `404 PGRST202`. Ohne die Funktion gibt es
dort auch noch keinen archivierten Fakt, die App sieht also genau aus wie vor
P96. Getestet auf drei Ebenen: Datenquelle (echte HTTP-Antwort mit `PGRST202`),
Repository (leere Liste plus Ereignis) und Provider (Reisebuch zeigt die
veröffentlichten Fakten).

## Daily (E-218)

Gelesen, nicht gemessen: die App öffnet aus dem Daily keinen Fakt.
`DailyStory.factId` dient nur der Zeile „schon vor Ort gesammelt“
(`daily_city_extras.dart:63`), und die bleibt nach dem Archivieren richtig, weil
die Sammlung bleibt (J74). Es gibt keinen Verweis, der ins Leere führen könnte.
Kommt später ein Sprung vom Daily in die Akte dazu, findet die Akte den Fakt
für seinen Sammler über `factByIdProvider`.

## Was offen bleibt

- **Kein erneuter Versuch.** Scheitert die Frage nach den archivierten Fakten
  (etwa ohne Netz beim Start), fehlen sie bis zum nächsten Start oder
  Kontowechsel. Das Reisebuch ist dann so, wie es vor P96 war, nie kaputt.
- **E-226:** ob `get_my_archived_facts()` `is_approved: false` liefern soll,
  entscheidet Dairen. Die App verlässt sich nicht darauf.
- **E-227:** ein gemerkter, aber nicht gesammelter Fakt verschwindet nach dem
  Archivieren aus „Gemerkt“, das Lesezeichen bleibt am Server. Braucht eine
  Änderung am Serververtrag, also Dairen.
- **Wortlaut** des Hinweises in der Akte: Janek, J79.

## Ausgeführt

| Prüfung | Ergebnis |
|---|---|
| neue Tests gegen den alten Stand | rot: Kompilierfehler (`archived`, `isArchived`, `fetchMyArchivedFacts` fehlen); „Gemerkt“ rot mit `[1]` statt `[9, 1]` |
| Mutationsproben Mapper: `isArchived: false`; `isApproved` aus der Zeile; `archived` nicht durchgereicht | je rot |
| Mutationsproben Repository: `PGRST202` nicht abgefangen; Mapper ohne `archived` | je rot |
| Mutationsproben Anwendung: Akte ohne archivierte; Gast fragt doch; Doppel nicht entfernt; Regal aus `allFactsProvider` | je rot |
| Mutationsproben Akte: Teilen immer; Lesezeichen auch gemerkt weg | je rot |
| `dart format --output=none --set-exit-if-changed lib test tool` | Exit 0 |
| `dart analyze --fatal-infos lib test tool` | Exit 0 |
| `dart run tool/check_architecture.dart` | Exit 0, 856 Dateien |
| `dart run tool/generate_i18n.dart --check` | Exit 0 |
| `flutter test` (ganz), erster Lauf | Exit 1: `app_strings_supplement_test` kannte `fact.archivedNote` nicht; Schlüssel dort mit Begründung eingetragen |
| `flutter test` (ganz), zweiter Lauf | Exit 0, 5121 Tests |

Die Mutationen wurden nach jedem Lauf zurückgesetzt; die Gates liefen danach.
