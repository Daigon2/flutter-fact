# P59 Kontowechsel ohne Datenreste

Stand 18.12.2026. Frage aus der Warteschlange: Sieht nach dem Abmelden oder
nach einem direkten Wechsel von Konto A auf Konto B irgendwo noch etwas von A?
Regel aus `.claude/rules/supabase.md`: "Prevent account-scoped cache leakage
after logout or account changes."

## Der Mechanismus, wie er wirklich ist

Der Kommentar an `AuthSessionNotifier` versprach eine zentrale Liste von
`ref.invalidate` in `_apply`. Gebaut wurde die nie, und sie wird auch nicht
gebraucht. Jedes Feature hat einen eigenen Kontoschlüssel, den
`lib/app/bootstrap.dart` aus der Sitzung füllt:

| Schlüssel | Feature |
|---|---|
| `collectedFactsAccountProvider` | `facts` (Sammlung, Merkliste) |
| `progressionAccountProvider` | `progression`, `puzzles` |
| `huntAccountProvider` | `challenges` |
| `dailyAccountProvider` | `daily` |
| `collectionSignedInProvider` | `collection` (nur ob, nicht wer) |
| `moderationAccountProvider` | `moderation` |
| `commentAccountProvider` | `comments` |

Die Features kennen `identity` nicht (Regel 10), sie lesen nur ihren
Schlüssel. Daran hängen sie auf drei Arten:

1. **Familie je Konto:** der Zustand ist ein `family`-Provider mit dem Konto
   im Schlüssel, die Oberfläche liest den Eintrag des aktuellen Kontos. Ein
   anderes Konto liest einen anderen Eintrag.
2. **Speicher je Konto:** der Provider beobachtet einen Speicher, der selbst
   eine Familie je Konto ist (`fact_collected.<Konto>` und so weiter). Wechselt
   das Konto, baut er neu und liest den Speicher des neuen.
3. **Beobachtet den Schlüssel:** der Provider ruft `ref.watch` auf den
   Kontoschlüssel und baut bei jedem Wechsel neu.

Dazu räumt `accountDataWipeGuardProvider` (`lib/app/account/`) beim Verlassen
eines Kontos dessen Schlüssel am Gerät ab und setzt die Jagd im Speicher
zurück.

**Seit P121 (E-690) kommt es darauf an, wer die Sitzung beendet.** Tippt jemand
auf Abmelden, geht alles, und die Rückfrage sagt es vorher. Beendet sie der
Server (Passwort auf einem anderen Gerät geändert) oder meldet ein Link ein
anderes Konto an, geht nur, was der Server auch hat (`serverCopyKeys`). Was es
nur auf dem Handy gibt (`deviceOnlyKeys`: Entwürfe, Jagd, Rundgang,
Lese-Serie, Reiseliste und Ähnliches), bleibt unter dem Schlüssel des Kontos
liegen. Den Unterschied kennt `fact_signed_in_account`: der Knopf löscht den
Eintrag vor dem Abmelden, sonst bleibt er stehen, und die App öffnet die
Anmeldung mit einem Hinweis. Ohne Netz endet keine Sitzung, das prüft
`session_end_reasons_test.dart` mit dem echten Client.

## Inventur

A auf Gast und A direkt auf B, alle Wege in
`test/app/account/account_switch_test.dart` (Gruppen „A, Abmelden, Gast“,
„A, Ende von außen, Gast“ und „A direkt auf B“). Jeder Test liest erst die Daten von A und dann denselben
Weg nach dem Wechsel.

| Zustand | Wie er zurückgesetzt wird | Test |
|---|---|---|
| `collectedFactsProvider` (dazu `isFactCollectedProvider`, `collectedFactCountProvider`, `accountHasProgressProvider`, Bibliothek) | Speicher je Konto (2) | „Sammlung: collectedFactsProvider“ |
| `collectionSyncProvider`, fertiger Abgleich | beobachtet den Schlüssel (3) | „Sammlung: collectedFactsProvider“ |
| `collectionSyncProvider`, laufender Abgleich | **Leck, behoben:** buchte nach dem Wechsel die übrigen Funde von A unter der neuen Sitzung nach | „laufender Abgleich der Sammlung bucht nichts von A unter der nächsten Sitzung“ |
| `confirmedCollectionProvider` | Tabelle je Konto, nur das Löschen liest sie, mit Kennung | `account_data_wipe_test.dart`: „ein direkter Kontowechsel löscht nur das verlassene Konto“ |
| `savedFactsProvider`, `savedFactsForAccountProvider` (dazu `librarySavedFactsProvider`) | Familie je Konto (1), Speicher je Konto (2) | „Merkliste: savedFactsProvider“ |
| `savedFactsSyncProvider` | beobachtet den Schlüssel (3), prüft nach jedem Schritt | „Merkliste: savedFactsProvider“ |
| `SavedFactsNotifier`, laufendes Merken | **Leck, behoben:** schickte eine Änderung von A nach dem Wechsel unter der neuen Sitzung | „laufendes Merken schickt nichts von A unter der nächsten Sitzung“ |
| `progressProvider`, `shownProgressProvider`, `shownLevelProvider` (Münzen, XP, Punkte, Level) | Familie je Konto (1) | „Münzen, XP, Punkte: shownProgressProvider“ |
| `myMedalsProvider`, `earnedMedalCountProvider` | Familie je Konto (1) | „Medaillen: earnedMedalCountProvider“ |
| `ownRankedPlayerProvider`, `ownRankProvider` (eigener Ranglistenplatz) | Familie je Konto und Filter (1) | „eigener Ranglistenplatz: ownRankProvider“ |
| `leaderboardProvider` | Familie je Konto und Filter (1); die Liste selbst ist öffentlich | „eigener Ranglistenplatz: ownRankProvider“ (gleicher Schlüssel) |
| `rankingVisibilityProvider` (Einstellung am Konto) | Familie je Konto (1) | „Sichtbarkeit in der Rangliste: rankingVisibilityProvider“ |
| `puzzleProgressProvider`, `puzzleProgressSyncProvider` | Familie je Konto (1), Abgleich beobachtet den Schlüssel (3) | „Rätselfortschritt: puzzleProgressProvider“ |
| `puzzleSessionProvider` | Familie je Konto und Rätsel (1) | „Rätselsitzung: puzzleSessionProvider“ |
| `dailyFeedProvider` (Daily, beantwortete Geschichten) | Familie je Konto und Sprache (1) | „Daily: dailyFeedProvider“ |
| `dailySessionProvider` | Familie je Konto und Sprache (1) | „Daily: dailySessionProvider“ |
| `dailyHandoverProvider` | beobachtet den Schlüssel (3); übergibt Gast-Einträge, nie Einträge eines Kontos | „Daily: dailySessionProvider“ |
| `dailyGuestRecordsProvider`, `fact_daily_answers` | gehört dem Gast: geschrieben wird nur ohne Konto | kein Kontozustand |
| `huntRunProvider`, `activeHuntProvider` | beobachtet den Schlüssel (3), Speicher je Konto (2), dazu `forgetAccount` und `invalidate` im Löschen | „Jagd: huntRunProvider und activeHuntProvider“ |
| `huntResumedProvider` (Meldung „Jagd fortgesetzt“) | **Leck, behoben:** hing an nichts; beobachtet jetzt den Schlüssel (3) | „Hinweis „Jagd fortgesetzt“: huntResumedProvider“ |
| `passwordRecoveryProvider` | fällt mit dem Ende der Sitzung; ein Merker, keine Daten | `new_password_notifier_test.dart`: „fällt mit dem Ende der Sitzung, …“ |
| Gerät: `fact_collected.<Konto>`, `fact_saved.<Konto>`, `fact_active_challenge.<Konto>` | `accountDataWipeGuardProvider` löscht beim Verlassen | `account_data_wipe_test.dart` |
| `readDaysProvider`, `readingStreakProvider` (Lese-Serie, E-690) | beobachtet den Schlüssel (3), Speicher je Konto (`fact_read_days.<Konto>`); die Tage eines Gastes gehen beim Anmelden mit | `session_end_test.dart` |
| `endedSessionProvider`, `fact_signed_in_account` (E-690) | fällt mit dem Anmelden oder wenn der Hinweis gelesen ist; trägt nur die Kennung | `session_end_test.dart`, `session_end_app_test.dart` |
| `equippedItemKeysProvider`, `ownedItemKeysProvider`, das letzte bekannte Outfit (P121, E-554) | Familie je Konto (1), Speicher je Konto (`fact_last_outfit.<Konto>`) über `accountScopedKeys` | `last_standing_test.dart`, Gruppe „Outfit“; `account_data_wipe_test.dart` |
| `kioskNudgeProvider` (P131e), Hinweis auf den Kiosk | beobachtet den Schlüssel (3), Speicher je Konto über `accountScopedKeys` | `kiosk_nudge_provider_test.dart`: „das nächste Konto am selben Gerät bekommt seinen eigenen“ |
| `creatorDraftProvider` (P66) | Speicher je Konto, `accountScopedKeys` | „Creator-Entwurf: creatorDraftProvider“ |
| `mySubmissionsProvider` (P66) | beobachtet `creatorAccountProvider` | „Meine Geschichten: mySubmissionsProvider“ |
| `myBlocksProvider` (P98) | Familie je Konto (1) | „Blockierte Personen: myBlocksProvider“ |
| `commentThreadProvider`, `myCommentsProvider`, `commentNewsProvider`, `commentComposerProvider`, `factLikeProvider` (P129) | Familie je Konto (1), Entwürfe in `accountScopedKeys` | „Kommentare: Verlauf, eigene, neue und Entwurf“ |
| `allFactsProvider`, `fetchedFactProvider` (P104): `is_mine` und die ausgeblendeten Geschichten blockierter Personen | beobachtet den Schlüssel (3). Die alten Fakten bleiben bis zur Antwort stehen, deshalb trägt jeder eigene Fakt in `mineFor` das Konto der Abfrage | „eigene Geschichte: allFactsProvider und fetchedFactProvider“ |

Nicht kontobezogen, geprüft und bewusst ohne Zurücksetzen: Sprache,
Schriftgröße, Audio-Modus, Kartenausrichtung, Standort-Erklärkarte,
Tutorial und Neulingsmerkung, gesehene Stadt-Intros, die Daily-Schalter und
-Merker am Gerät (`fact_daily_balloon`, `fact_daily_sessions`,
`fact_daily_hidden`, `fact_daily_last_active`, `fact_daily_intro_seen`,
`fact_daily_bubble_day`), die Lösch-Merkung aus P14. Alle gehören dem Gerät,
wie in `p40-anmeldung-profil.md` und `p22-daily.md` begründet. Das Profil
zeigt außer Medaillen, Rangliste und Sichtbarkeit keine Kontodaten; ein
Benutzername wird im Client nicht gehalten. `playerCardProvider` liest
öffentliche Karten über die öffentliche Kennung.

## Was die drei Lecks gemeinsam haben

Im Ruhezustand war nichts zu sehen: jeder angezeigte Zustand hing schon am
Konto. Zwei Lecks lagen **in laufenden Aufrufen**. `record_offline_collection`
und `set_saved` tragen keine Kennung, der Server bucht auf das Konto des
Tokens. Eine Schleife, die nach dem Wechsel weiterläuft, schreibt deshalb
Daten von A in das Konto von B, und zwar auf dem Server. `ref.mounted` allein
genügt beim `autoDispose`-Notifier nicht, weil er erst etwas nach dem Wechsel
entsorgt wird; beide Stellen vergleichen deshalb zusätzlich das Konto, für
das sie arbeiten, mit dem aktuellen Schlüssel.

Das dritte Leck ist klein: die Meldung „Jagd fortgesetzt, Station 3 von 7“
blieb nach dem Wechsel stehen.

Mutationsprobe: alle sechs Fälle (drei Lecks, je zwei Wege) waren vor der
Änderung rot und sind danach grün.

## Für den nächsten kontobezogenen Provider

Kein Eintrag in einer zentralen Liste. Stattdessen: Konto in den
Familienschlüssel oder `ref.watch` auf den Kontoschlüssel des Features, einen
Test in `account_switch_test.dart` für beide Wege, und eine Zeile oben. Ruft
der Provider den Server ohne Kennung auf (der Server liest dann das Token),
prüft er vor jedem weiteren Aufruf, ob die Sitzung noch seinem Konto gehört.
