# P141: Die Seite für die Redaktion

Stand 24.12.2026. Hier werden eingereichte Geschichten gelesen und entschieden, in der App, eine nach
der anderen, die älteste zuerst (J213 = A). J214 bis J217 gelten nach Empfehlung. Code:
`lib/features/editorial/`, Seite `/editorial`, Eintrag im Profil nur mit Rolle.

## Was der Server heute kann

Gelesen in `supabase/migrations/`, zuletzt `20261223115000_story_followup.sql`, und in den Tests dazu.

| Schritt | Funktion | Rolle |
|---|---|---|
| Offene Geschichten lesen | `list_open_submissions` | editor, admin |
| Zurückgeben, mit Satz von 1 bis 4000 Zeichen | `transition_submission`, Aktion `reject` | editor, admin |
| Freigeben, mit Übersetzung und Korrekturen | `approve_new_fact_submission` (sieben Angaben) | editor, admin |
| Eine erschienene herunternehmen | `archive_fact` | editor, admin |

- Jede Entscheidung nennt die `version` aus der Liste. War jemand schneller oder hat die Person
  zurückgezogen, kommt `40001`. Doppelt gesendet mit derselben Kennung gibt dieselbe Quittung.
- Freigeben verlangt Deutsch und Englisch, eine Kategorie, eine Quelle und eine Stadt im Umkreis von
  30 km. Jedes gefüllte deutsche Feld muss auch englisch da sein.
- `list_open_submissions` steckt in `20261223115000`, seit dem 23.12.2026 live. An einem Server ohne sie sagt die
  Seite „noch nicht freigeschaltet“, und im Profil steht nichts.

### Was fehlt

| Was | Was die App bis dahin tut |
|---|---|
| Eigene Rollen abfragen (D92) | Ein Versuch mit `list_open_submissions` je Konto und App-Start. Wird er abgelehnt, bleibt der Eintrag weg |
| Endgültiges Nein (D93, J217) | Nur „Zurückgeben“. Das Blatt sagt, dass die Person sie noch einmal schicken darf |
| Eine Einreichung zu einem erschienenen Fakt übernehmen | Der Server lehnt mit `0A000` ab. Nur „Zurückgeben“, mit Erklärung |
| Orte ohne Stadt in der Nähe (P106) | Dasselbe |
| Eigene Geschichte freigeben | Der Server erlaubt es. Die App warnt (J274, D94) |

## Ablauf

1. **Anfang.** Wie viele warten, die älteste als Karte, „Anfangen“. Darunter „Schon genommen“, „Zuletzt
   entschieden“, „Alle ansehen“.
2. **Lesen.** Karte mit Stelle, Auffälliges ganz oben, Text, Quelle, die nächsten Geschichten mit
   Entfernung. „Zurückgeben“, „Nehmen“ oder „Später“.
3. **Offene Fragen**, nur soweit nötig: Kategorie, dann die zweite Sprache (kopieren, übersetzen,
   einfügen, vergleichen). „Später, am Stück“ geht zur nächsten Geschichte.
4. **Letzter Blick.** Beide Sprachen, so wie sie auf der Karte stehen. Ausbessern, Name der Stelle, wie gern
   Rundgang und Jagd vorbeikommen. „Auf die Karte“.
5. **Zehn Sekunden Rückgängig.** Erst danach schickt die App ab.

Auf dem Handy liegt je Konto nur die eigene Arbeit: genommen oder nicht, Kategorie, Übersetzung,
Korrekturen, der angefangene Satz. Fremde Texte bleiben im Arbeitsspeicher. Beim Abmelden ist alles weg.

## Was schiefgehen kann

| Lage | Was geschieht |
|---|---|
| Zwei Redakteure zugleich | Der zweite bekommt `40001`. In „Zuletzt entschieden“ steht „War schon entschieden“, oben auf jeder Seite ein Hinweis |
| Die offene Geschichte verschwindet beim Neuladen | „Diese Geschichte ist nicht mehr offen“, weiter zur nächsten |
| Kein Netz beim Laden | Satz mit Ursache, „Nochmal versuchen“, lädt von selbst nach |
| Kein Netz beim Abschicken | Bleibt als „Nicht angekommen“ stehen. „Noch einmal schicken“ nimmt dieselbe Kennung. Von selbst geht nichts hinaus |
| App in den zehn Sekunden zu | Nichts ist entschieden. Übersetzung und Satz sind noch da |
| App in den zehn Sekunden im Hintergrund | Die Zeit hält an und beginnt beim Zurückkommen neu |
| Zweite Entscheidung in den zehn Sekunden | Jede hat ihre eigene Zeit, beide stehen in „Zuletzt entschieden“ |
| Eigene Geschichte | Hinweis oben, freigeben geht (J274) |
| Zurückgezogen, Konto gelöscht | Wie „nicht mehr offen“ |
| Leere Schlange | „Alles gelesen“ |
| Kontowechsel | Alles hängt am Konto. Was noch in den zehn Sekunden steckt, verfällt |
| Rolle entzogen | Der nächste Aufruf wird abgelehnt: ein Satz und der Weg zurück |
| Einfügen ohne Übersetzung | Leere Ablage, das Original oder fehlende Trennzeichen werden erkannt und gesagt |
| Große Schrift, kleines Handy | Knöpfe rollen mit, statt den Text zu verdecken |
| Vorlesehilfe | Hinweis mit Rückgängig wird angesagt und bleibt 30 statt 10 Sekunden (J276) |

Seit F11 gehört auch das Foto zu einer Geschichte hierher, hinter `creator-photo`. Reihenfolge und Fehlerfälle stehen in
`nv1-fotos.md` unter „Stand von F11“.

## Tests

- `domain`: Auffälliges finden, Blatt für die Übersetzung teilen, offene Fragen, was in der Freigabe steht.
- `data`: Antworten lesen, auch krumme; was hinausgeht; jeder Fehlercode; Kontowechsel.
- `application`: Schlange, Zugang, Arbeit am Gerät, zehn Sekunden mit Hintergrund und Kontowechsel.
- `presentation`: der ganze Weg, jede Zeile der Tabelle oben, 320 × 568 mit Schrift 3,0, hell und dunkel.
- `app`: Eintrag im Profil, Weg dorthin, Abmelden löscht.

## Entwurf für Dairen

Nichts davon ist gebaut. Texte zum Übernehmen:

**D92, own roles.** The app has no way to ask which roles an account holds, so it probes
`list_open_submissions(p_limit := 1)` once per account and app start and treats `42501` as "no role".
Every ordinary user therefore produces one rejected call. Proposal: `public.get_my_roles() returns text[]`,
`security invoker` wrapper around a `security definer` function owned by `fact_runtime`, returning the active
rows of `private.user_roles` for `private.request_actor()`, empty for guests. Execute for `authenticated`
only. It is a hint for the UI; every command keeps its own `has_role` check.

**D93, final rejection.** Add `is_final boolean not null default false` to `app.fact_submissions` and an
action `decline` to `transition_submission` that behaves like `reject` and sets it. Refuse a revision of a
final rejection in `require_submission_options` with its own error code, and return `is_final` from
`list_my_submissions` and `get_my_submission` so the app can drop "Revise". An old app keeps showing
"Revise" and gets the error, which is acceptable.

**D94, own submissions.** `approve_new_fact_submission` lets an editor approve their own submission,
including the coins for an approved story. With one or two editors that is needed. Proposal: keep it
allowed, but write `self_approved: true` into the audit row, and add a switch in `private.submission_rules`
to forbid it once there are more editors. Deliver the decision, not only code: do you want the switch now?
