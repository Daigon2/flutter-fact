# P105 Vertrag: Konto löschen (Entwurf für Dairen)

Stand 22.12.2026. **Entwurf, nichts davon ist gebaut.** Grundlage sind Dairens
Vorgaben aus PR #72 (`antworten-dairen-2026-12-21.md`, Abschnitt 3) und die
Vorarbeit `p14-konto-loeschen.md`. Nach Dairens Ja baut Claude Migration, Edge
Function und App-Seite als PR (P79). Beide Stores prüfen das Löschen, darum ist es
Pflicht vor dem Einreichen (E-258).

## 1. Was sich gegenüber P14 ändert

| Vorgabe aus PR #72 | P14, abgelehnt | Dieser Entwurf |
|---|---|---|
| Kein direktes Löschen in `auth.*` | `delete from auth.users` und drei weitere Tabellen | nur `auth.admin.deleteUser` in einer Edge Function |
| Keine Sonderrolle an den Wächtern vorbei | Rolle `fact_eraser` für fünfzehn Trigger | keine Rolle. Der Wächter fragt den Zustand des Kontos (Abschnitt 4) |
| Sofort sperren, auch ausgestellte Tokens | Profilzeile weg, dadurch gesperrt | eigener Schritt „schließen“, wirkt vor allem anderen |
| Historie entkoppeln | Verweise auf `null` umgeschrieben | leere Profilzeile bleibt, an ihr hängt kein Mensch mehr |
| Löschen ohne App | fehlte | derselbe Weg, angestoßen von einem Admin |

## 2. Ablauf

1. **Schließen.** Die App ruft die Edge Function `delete-account` mit dem Token
   der Person. Die ruft mit demselben Token `public.close_my_account`. Ab diesem
   Moment kann das Konto nichts mehr, auch mit einem noch gültigen Token nicht.
2. **Dateien.** Die Function löscht, was dem Konto im Storage gehört. Supabase
   verweigert `deleteUser`, solange jemand dort Dateien besitzt. Heute gibt es
   keinen Bucket, der Schritt ist also leer, muss aber vor dem ersten Foto stehen
   (D23).
3. **Daten.** Die Function ruft `public.erase_closed_account` mit dem geheimen
   Serverschlüssel. Eine Transaktion, wiederholbar.
4. **Login.** `auth.admin.deleteUser(id)`, endgültig, kein „soft delete“.
5. **Abschluss.** `public.finish_account_erasure` trägt den Zeitpunkt ein.

Bricht es nach Schritt 1 ab, ist das Konto trotzdem gesperrt. Ein geplanter Lauf
der Function (Vorschlag: jede Stunde) holt offene Fälle nach. Jeder Schritt darf
beliebig oft laufen.

## 3. Schnittstellen

### Edge Function `delete-account` (die App ruft nur diese)

`POST`, mit dem Token der Person, Körper `{"operation_id": "<uuid>"}`.

| Antwort | Bedeutung | App zeigt |
|---|---|---|
| `200 {"state":"deleted"}` | alles erledigt, auch bei Wiederholung | „Dein Konto ist gelöscht“ |
| `202 {"state":"closed"}` | gesperrt, Rest läuft nach | „Dein Konto ist geschlossen, der Rest wird automatisch gelöscht“ |
| `401` | kein gültiges Token | Anmeldung nötig |
| `403 {"code":"guest"}` | Gast ohne Konto | kein Knopf, sollte nie vorkommen |
| `409 {"code":"active_role"}` | Redaktions- oder Adminrolle noch aktiv | bestehende Meldung `hasRole` |
| `503` | nichts passiert | „Dein Konto besteht noch“ |

Die Kontonummer kommt immer aus dem geprüften Token, nie aus dem Körper.

### SQL

| Funktion | Wer darf | Fehler |
|---|---|---|
| `close_my_account(p_operation uuid)` | `authenticated` | `42501` kein Konto oder Gast, `55000` aktive Rolle, `22023` Kennung fehlt |
| `close_account_for(p_user uuid, p_reason text, p_operation uuid)` | Rolle `admin` | `42501`, `55000`, `22023` ohne Grund |
| `erase_closed_account(p_user uuid)` | nur `service_role` | `55000`, wenn das Konto nicht geschlossen ist |
| `finish_account_erasure(p_user uuid)` | nur `service_role` | `55000`, solange noch Daten da sind |
| `list_open_erasures()` | nur `service_role` | keine |

`erase_closed_account` kann damit nie ein aktives Konto treffen, auch nicht bei
falscher Kennung oder gestohlenem Aufruf aus einem anderen Teil der Function.

## 4. Änderungen am Schema

1. **`app.profiles.closed_at timestamptz`.** `private.is_registered()` verlangt
   zusätzlich `closed_at is null`. Nachgesehen in allen Migrationen: jede
   schreibende Nutzerfunktion geht über `is_registered`, `command_begin` oder
   `has_role`. Übrig bleiben Helfer, die nur lesen oder aus Triggern laufen, und
   das Daily, das auch Gäste erlaubt. Für das Daily braucht es einen eigenen Test.
2. **Fremdschlüssel `profiles.id` auf `auth.users` entfällt.** Sonst scheitert
   `deleteUser` an der bleibenden Zeile. `private.create_profile` legt Profile
   weiter nur aus `auth.users` an, ein Test prüft, dass kein anderer Weg entsteht.
3. **`private.account_closures`**: Kontonummer, geschlossen am, Weg (App oder
   Admin), Daten gelöscht am, Login gelöscht am. Kein Name, keine Adresse.
4. **Wächter `private.append_only()`**: erlaubt Löschen (nie Ändern) nur für Zeilen
   eines Kontos, das geschlossen ist. Die Ausnahme hängt damit am Konto und nicht am
   Aufrufer. Für ein aktives Konto gibt es keinen Weg, auch nicht für Admins.

Punkt 4 ist die eigentliche Entscheidung. Ohne ihn bleiben Belohnungs- und
Münzverlauf, Rätselantworten und Quittungen unter der alten Kontonummer stehen.
Darin steckt, wer wann an welchem Ort war. Unsere Löschseite verspricht, dass
dieser Verlauf verschwindet.

## 5. Was mit den Daten passiert

| Gelöscht in Schritt 3 | Bleibt |
|---|---|
| Name, öffentliche Kennung wird neu gewürfelt, Einstellungen, Heimatort | leere Profilzeile mit `closed_at` |
| Sammlung, Gemerktes, Münzen, XP, Verläufe, Belohnungen | veröffentlichte Geschichten |
| Rätsel- und Daily-Antworten, gekaufte Tipps, Zeitzone | frühere Fassungen dieser Geschichten |
| Medaillen, Gegenstände, Aussehen der Figur | Redaktionshandlungen ohne Person |
| alle Einreichungen, auch die Rohfassung freigegebener | Meldungen anderer über veröffentlichte Geschichten |
| eigene Meldungen, Blocks in beide Richtungen, Quittungen | Eintrag in `account_closures` |

Der freiwillig gezeigte Name an einer Geschichte (P108) verschwindet, weil er immer
aus dem Profil gelesen wird und nie im Fakt steht.

**Freitext.** Dairen hat zu Recht angemerkt, dass niemand Namen im Text sucht.
Automatisch geht das nicht zuverlässig. Vorschlag: gibt es veröffentlichte
Geschichten des Kontos, bekommt die Redaktion einen Eintrag zum Durchlesen, ob der
Text auf die Person schließen lässt. Das Löschen wartet nicht darauf.

## 6. Kopie der eigenen Daten vorher

`public.export_my_account()` liefert ein JSON mit allem aus der linken Spalte. Die
App bietet es im Löschdialog an, freiwillig, und das Löschen geht auch ohne.
Kann als eigener kleiner PR vorher kommen.

## 7. Löschen ohne App (J67)

Jemand schreibt an die Support-Adresse. Janek prüft, ob die Mail von der Adresse
des Kontos kommt, und stößt `close_account_for` an. Ab da läuft alles wie oben.
Dafür braucht Janek die Rolle `admin`, dieselbe wie zum Vergeben von Rechten.

## 8. Nach dem Zurückspielen einer Sicherung

Dann sind gelöschte Konten wieder da, und `account_closures` steht auf altem Stand.
Die Function schreibt deshalb jede fertige Löschung (nur Kontonummer und Zeitpunkt)
zusätzlich an einen Ort außerhalb der Datenbank. Nach dem Zurückspielen wird diese
Liste noch einmal abgearbeitet. Wo sie liegt, entscheidet Dairen.

## 9. Tests

- pgTAP: jede Tabelle mit Verweis auf ein Konto, geschlossenes Konto kann nichts,
  aktives Konto bleibt unberührt, Wiederholung, Abbruch nach jedem Schritt. Eine
  neue Tabelle mit Kontoverweis macht den Test rot, bis sie eingeordnet ist.
- Edge Function mit echter Anmeldung lokal: Token vor dem Löschen holen, danach
  jeden Schreibweg und das Daily damit versuchen. Ein gesetzter Claim genügt nicht,
  das war Dairens Punkt.
- Einmal am echten Projekt mit einem eigens angelegten Konto, bevor
  `inAppAccountDeletionLive` auf `true` geht.

## 10. Fragen an Dairen

1. Ist die Ausnahme im Wächter nach Kontozustand in Ordnung (Abschnitt 4, Punkt 4)?
   **Empfehlung:** ja. Sonst müssten Löschseite und Datenschutzerklärung sagen, dass
   ein Verlauf bleibt.
2. Darf der Fremdschlüssel auf `auth.users` weg? **Empfehlung:** ja, das Schließen
   braucht eine Zeile, die den Login überlebt.
3. Wer betreibt den stündlichen Lauf, und wo liegt die Liste aus Abschnitt 8?
4. Wie lange leben Sicherungen, Server- und Anmeldeprotokolle? Die Fristen fehlen in
   `docs/legal/` und auf der Löschseite.

Quellen: [Supabase, User Management](https://supabase.com/docs/guides/auth/managing-user-data)
(Dateibesitz verhindert das Löschen, ein Token gilt bis zu seinem Ablauf),
gelesen am 22.12.2026. Alles andere ist aus den Migrationen gelesen, nicht
ausgeführt.
