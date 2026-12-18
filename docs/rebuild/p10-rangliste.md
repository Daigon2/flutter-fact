# P10 Rangliste und Spielerkarte

Stand 16.12.2026. Verhaltensquelle ist die PWA, HEAD `e24d67d`. Kürzel:
`sp` = `screen-profil.jsx`, `sw` = `screen-wallet.jsx`, `api` = `api.jsx`.
Besitzer ist `progression` („Leaderboard“, `lib/features/README.md`).

## 1. Der Vertrag auf dem Server

`supabase/migrations/20261023094152_public_progression_foundation.sql`. Am
16.12.2026 gegen die lokale Datenbank gemessen, in einer Transaktion, die
danach zurückgerollt wurde.

**`public.get_leaderboard(p_limit integer)`** liefert ein JSON-Array,
**`public.get_player_card(p_public_handle uuid)`** ein einzelnes Objekt
derselben Form oder `null`:

| Feld | Bedeutung |
|---|---|
| `public_handle` | öffentliche Kennung, nicht die Konto-ID |
| `username` | Benutzername, `[a-z0-9_]{3,24}` |
| `score` | Ranglistenpunkte, `bigint`, ab 0 |
| `rank` | `rank()` über alle Sichtbaren |
| `equipment[]` | `slot`, `item_key`, `label` |
| `medals[]` | `key`, `title`, höchstens drei, in Vitrinen-Reihenfolge |

- **Reihenfolge:** Punkte absteigend, dann Name, dann Kennung.
- **Gleichstand:** gleicher Platz, danach eine Lücke (gemessen 1, 1, 3, 4).
- **Grenze:** 1 bis 100, sonst `22023` (`leaderboard limit must be 1-100`),
  auch bei `null`.
- **Wer darf:** `anon` und `authenticated`. Es gibt keine Seitenbildung und
  keinen Filter nach Stadt oder Woche (P24).
- **Wer fehlt:** Konten ohne Benutzernamen und ausgeblendete Konten. Sie
  zählen auch für die Plätze der anderen nicht. Ihre Karte ist `null`, genauso
  wie die einer erfundenen Kennung; unterscheiden lässt sich das nicht.
- **Konten mit 0 Punkten kommen mit.** Gemessen: das Redaktionskonto des Seeds
  steht mit 0 Punkten in der Antwort. Haben alle 0, sind alle auf Platz 1.
- **Nicht geliefert:** Zahl der Geschichten, XP, Titel, Avatar.

**Die eigene Zeile.** Der Server markiert sie nicht. `public.profiles` zeigt
einem angemeldeten Konto genau seine eigene Zeile mit `public_handle` (`anon`:
`42501`). Mit dieser Kennung liefert `get_player_card` auch den eigenen Platz
weit hinter der Liste.

**Sichtbarkeit.** `app.profiles.show_in_rankings` steht auf **sichtbar**
(`default true`, `20261021225153_foundation.sql:42`).
`set_rankings_visibility(p_visible, p_expected_version, p_operation)` ändert
das, nur für das eigene Konto; `40001` bei veralteter Version. Nach dem
Ausblenden fehlt das Konto sofort in Liste und Karte (gemessen). Den Stand liest
die App aus `public.profiles.show_in_rankings`, die Version aus derselben Zeile.
Sie ist die des ganzen Profils, ein neuer Benutzername erhöht sie auch.

## 2. Was die PWA tut

- Aufklappbarer Bereich „Rangliste“ im Profil, **nur mit Konto** (`sp:1830`),
  rechts im Kopf der eigene Platz.
- Umschalter Woche/Gesamt und Stadt-Filter, Vorgabe global und Woche
  (`sp:76-77`, `:124-160`). Der Server gibt zehn Zeilen und nur Leute mit
  Punkten (`supabase-schema.sql`, `LIMIT 10`, `score_total > 0`).
- Zeile: Platz (1 bis 3 als Medaille), Name, „(Du)“, kleine Vitrine,
  „N Geschichten“ (`sp:157-198`). Tipp öffnet die Karte (`sp:19-72`): Figur,
  Name, Titel, Platz, Geschichten, Vitrine, „Schließen“.
- Der Titel ist ein gekaufter **Kiosk-Titel** (`sp:1835`), nicht das Level.
- Eigener Platz unter der Liste, wenn man nicht darin steht (`sp:206-222`).
- Pille „#12 🏆“ im Reisebuch, führt ins Profil (`sw:888-899`).
- **Einen Schalter für die Sichtbarkeit gibt es nicht**, und keinen Text dafür.

## 3. Wie es gebaut ist

- **Ort:** Bereich „Rangliste“ im Profil über den Einstellungen. `profile`
  bekommt ihn von `app_routes.dart` hereingereicht (Regel 8). Die Pille im
  Reisebuch zeigt den eigenen Platz und führt ins Profil.
- **Laden:** erst beim Aufklappen, bei jedem Aufklappen neu und nach jedem
  neuen Punktestand. Bei einem Fehler Text und „Nochmal versuchen“. Es gibt
  kein Ziehen zum Aktualisieren, weil der Bereich nur ein Teil des Profils ist.
- **Kontowechsel:** jeder Stand hängt am Konto (`family`). Ein anderes Konto
  hat einen eigenen Stand, eine späte Antwort trifft einen entsorgten. Eine
  offene Karte schließt sich.
- **Karte:** zeigt sofort die Werte der Zeile und fragt `get_player_card`
  nach. `null` heißt, die Person ist nicht mehr gelistet; dann verschwinden
  ihre Angaben. Ohne Netz bleiben die Werte der Zeile stehen.
- **Eine unlesbare Zeile** lässt die ganze Antwort scheitern. Eine Liste, in
  der still jemand fehlt, wäre falsch.

### Der Schalter „In der Rangliste zeigen“ (P10b)

In den Einstellungen des Profils, nur mit Konto. `profile` bekommt ihn wie die
Rangliste von `app_routes.dart`.

- **Er zeigt nur Bestätigtes.** Solange der Stand nicht gelesen ist, steht
  „Lädt …“ da und kein Schalter. Beim Speichern bleibt er gesperrt auf dem alten
  Stand, mit „Speichert …“. Danach gilt, was der Server zurückgibt.
- **Bei einem Fehler** liest die App einmal nach, denn der Server kann
  geschrieben haben, obwohl die Antwort verloren ging. Stimmt der Stand dann,
  ist alles gut. Sonst springt der Schalter zurück, mit „Speichern hat nicht
  geklappt …“. Nach 10 Sekunden ohne Antwort gilt ein Versuch als gescheitert.
- **Kontowechsel:** der Stand hängt am Konto (`family`), wie bei
  `progressProvider`. Vor dem Schreiben prüft der Adapter, ob noch dasselbe
  Konto angemeldet ist: der Server nimmt das Konto aus dem Token.
- **Danach** laden Liste und eigener Platz neu, auch wenn man das Profil beim
  Speichern verlässt. Scheitert das Neuladen, verschwindet der Platz. Vorher
  blieb in dem Fall der alte stehen.
- **Version:** vor jedem Schreiben frisch gelesen. Zwei Geräte überschreiben
  sich also, das letzte gewinnt; bei einem Ja/Nein ist das gewollt.

## 4. Abweichungen von der PWA

| Was | Warum |
|---|---|
| „N Punkte“ statt „N Geschichten“ | `score` sind Punkte, eine Geschichte bringt 10. Drei Geschichten hießen sonst „30 Geschichten“. Durch 10 teilen wäre geraten: die Regel ist änderbar. D8. |
| Kein Titel, auch nicht auf der eigenen Karte | XP liefert die RPC nicht. Nur bei sich selbst einen Titel zu sehen, zeigte eine andere Karte als die, die alle sehen. D8. |
| ~~Keine Filter~~ | Seit P24 mit Woche, Gesamt und Städten, siehe `p24-rangliste.md`. |
| Niemand mit 0 Punkten, kein eigener Platz bei 0 Punkten | Wie die PWA („Gesamt“). Sonst bekämen beim Start alle Gold. |
| Gleicher Platz bei gleichen Punkten | Der Server macht es richtig, die PWA nicht (E-99). |
| Keine kleine Vitrine in der Zeile | Medaillen-Bilder kommen mit P23; bis dahin sähen alle gleich aus. |
| Kein Hinweis „Vitrine und Titel stellst du … ein“, kein „zusammen gespielt“ | Kiosk, Medaillen-Auswahl und gemeinsames Spielen gibt es noch nicht. |
| Figur 🧭 bei allen | Der Server liefert keinen Avatar, und die eigene Figur hat noch keine Einstellung. |
| Kein Platz rechts im Kopf des Bereichs | Er stünde nur da, wenn das Profil bei jedem Öffnen lädt. Die Pille im Reisebuch zeigt ihn. |
| „Sammler-Rang bald verfügbar“ im Reisebuch entfällt | Die PWA zeigt es seit Oktober nicht mehr, und es stimmt nicht mehr. |
| Schalter zum Ausblenden | Die PWA hat keinen. Wer öffentlich gelistet wird, muss das abstellen können. J22. |

Befunde der PWA: E-97 (Fehler sieht aus wie leere Liste), E-98 (Screenreader
hört weder Platz noch Punkte), E-99 (Gleichstand).

## 5. Offen

- J22: Schalter gebaut, anfangs an; der Eigentümer kann es noch ändern.
- J23: Texte und Gäste.
- D8: Geschichten und Titel auf der Karte.
- ~~P24: je Stadt und Woche.~~ Erledigt, `p24-rangliste.md`.
