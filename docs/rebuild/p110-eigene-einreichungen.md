# P110 Eigene Einreichungen aufräumen

Stand 23.12.2026. Erledigt E-294 und E-295. Baut auf P107 (App) und P108 (Server) auf.
Die Migration ist noch nicht eingespielt.

| Datei | Inhalt |
|---|---|
| `supabase/migrations/20261223100000_story_revisions.sql` | Liste und Einzelansicht nennen die neue Fassung, eine zweite wird abgelehnt |
| `supabase/tests/database/99_creator_fassungen.test.sql` | die Regeln unten als Test |

Die Migration braucht P108 (`20261222180000`). Von PR 97 (D32) hängt sie nicht ab, sie
läuft mit und ohne ihn.

## 1. Die Regel

Zu einer zurückgegebenen Geschichte gibt es höchstens **eine** neue Fassung.

| Stand der neuen Fassung | Lässt sich die alte noch einmal überarbeiten? |
|---|---|
| Entwurf, eingereicht, freigegeben | nein |
| selbst zurückgegeben | nein, weiter geht es an der neueren |
| zurückgezogen | ja |

Die zweite Zeile war zu entscheiden. Wäre die alte dann wieder frei, könnte jemand die
neuere überarbeiten und daneben noch einmal die alte. Die Redaktion bekäme dieselbe
Geschichte doppelt. So entsteht immer eine Kette, und nur ihr letztes Glied ist offen.

Zurückgezogen zählt nicht, weil die App auf diesem Weg Entwürfe löscht. Sonst könnte man
nach dem Löschen nie wieder überarbeiten.

## 2. Vertrag für die App

### `revised_by` in `list_my_submissions` und `get_my_submission`

| Wert | Bedeutung |
|---|---|
| `{"id": "…", "state": "submitted"}` | die neue Fassung und wo sie steht |
| `null` | keine, oder die Geschichte wurde gar nicht zurückgegeben |

Das Feld ist immer da. Alle anderen Felder bleiben, wie sie waren.

### Neuer Fehler `23505`

`save_submission` und `transition_submission` mit `submit` antworten damit, wenn es schon
eine neue Fassung gibt (`submission already has a newer version`). `40001` heißt weiter
„dein Stand ist veraltet“. Die beiden zu trennen ist nötig: nach `40001` legt die App
beim nächsten Tipp eine neue Einreichung an, und die käme hier nie durch.

Dieselbe `operation_id` liefert weiter dieselbe Quittung, auch wenn es inzwischen eine
neue Fassung gibt.

Zwei gleichzeitige Überarbeitungen reiht eine Sperre auf der alten Geschichte. Mit zwei
Sitzungen geprüft: eine geht durch, die andere bekommt `23505`.

Hat jemand aus der Zeit vor dieser Migration zwei Entwürfe zur selben Geschichte, lässt
sich der erste einreichen und der zweite danach nur noch löschen.

### Solange die Migration nicht eingespielt ist

`revised_by` fehlt, und die App verhält sich wie nach P107: „Überarbeiten“ bleibt an der
alten Geschichte stehen. Weiterschreiben und Löschen brauchen nur P108. Mit einem Server
vor P108 ändert sich an der Liste nichts.

## 3. Verwerfen (E-295)

Fängt jemand etwas Neues an und lag der alte Entwurf schon auf dem Server, zieht die App
ihn dort mit `withdraw` zurück. Der neue Entwurf steht sofort da und wartet auf nichts.

- Die Kennung liegt am Gerät (`fact_creator_discarded.<Konto>`), bis der Server geantwortet
  hat. Versucht wird es gleich, nach jedem geglückten Laden der eigenen Geschichten und
  vor dem Abschicken einer Überarbeitung.
- Vorher fragt die App nach dem Stand. Kam das Einreichen doch an, nur die Antwort nicht,
  bleibt die Geschichte bei der Redaktion und steht wieder in der Liste.
- Beim Abmelden geht der Merkzettel mit den anderen Daten des Kontos weg. Was dann offen
  war, steht nach dem Anmelden wieder als „Nicht abgeschickt“ da und lässt sich löschen.
- Ging schon die Antwort auf das Speichern verloren, kennt die App keine Kennung und
  zieht nichts zurück. Auch diese Zeile lässt sich löschen.

## 4. Was man sieht

- **Zurückgegeben, schon überarbeitet:** statt „Überarbeiten“ steht dort „Neuere Fassung
  ansehen“, in der Liste und beim Lesen.
- **Nicht abgeschickt:** „Weiterschreiben“ öffnet den Text im Creator, abgeschickt wird
  dieselbe Einreichung. „Löschen“ fragt nach. Beides gibt es in der Liste und beim Lesen.
- **Zurückgezogen:** steht nicht mehr in der Liste. Zurückziehen heißt in der App immer
  löschen.
- War ein anderes Gerät schneller, sagt es die Vorschau vor dem Abschicken. Der Text
  bleibt gespeichert.

## 5. Gefunden beim Bauen

Nach dem Zurückziehen fiel die Kennung sofort vom Merkzettel, die alte Liste stand aber
noch da, bis die neue geladen war. Die gelöschte Zeile wäre kurz wieder aufgetaucht. Die
App merkt sich Zurückgezogene deshalb, solange sie läuft. Ein Test hält das fest.

## 6. Offen

- Nicht geprüft: Emulator, echtes Telefon, TalkBack und VoiceOver, die App gegen einen
  echten Server.
- Die neuen Texte (DE und EN) hat Janek noch nicht gelesen.
- Lehnt der Server das Zurückziehen dauerhaft ab, bleibt die Kennung auf dem Merkzettel.
  Wer dieselbe Geschichte dann noch einmal überarbeitet, liest beim Abschicken nur, dass
  es nicht geklappt hat. Einen Fall, in dem das passiert, kenne ich nicht.
