# P24 Rangliste je Stadt und Woche

Stand 18.12.2026. Baut auf P10 auf (`p10-rangliste.md`). Verhaltensquelle ist
die PWA vom 25.10.2026: `RnkLeaderboard` in `screen-profil.jsx:74-226`,
`getLeaderboard`/`getMyRank` in `api.jsx:252-264`, die Funktionen in
`03_Backend/supabase-schema.sql:365-510`, dazu Grill R7-8 und R7-9.

## Server

Migration `20261218110000_ranking_city_week.sql`, Tests in
`98_rangliste.test.sql` (49 Prüfungen). Keine neue Tabelle.

- **`get_ranking(p_city uuid, p_period text, p_limit integer)`** für `anon`
  und `authenticated`. `p_city` null heißt global, `p_period` ist `week` oder
  `all`, `p_limit` 1 bis 100. Sonst `22023`, ebenso für eine unbekannte Stadt
  oder eine im Entwurf. Die Zeilen haben genau die Form von `get_leaderboard`.
- **`get_my_ranking(p_city uuid, p_period text)`** nur für `authenticated`:
  der eigene Eintrag aus dem Token, auch weit hinter der Liste. `null` ohne
  Anmeldung, als anonymes Konto, ausgeblendet, ohne Namen oder ohne Punkte in
  dieser Wertung. Eine Kennung nimmt die Funktion nicht an.
- **Gezählt** werden Punkte aus `private.progress_entries`. Die Stadt kommt
  über den Anspruch zum Fakt: ein Fund über `reward_claims`, ein gelöstes
  Rätsel über `reward_cause_claims` und `reward_sources`. Global und gesamt
  liest `progress_totals`, das dem Journal gleicht (`95_bilanz`).
- **Die Woche** beginnt Montag 0 Uhr in `app.cities.timezone`. Die sieben Tage
  werden in Ortszeit addiert, die Woche der Zeitumstellung hat also 167 oder
  169 Stunden (169 für Berlin im Oktober getestet). Global zählt jede Buchung in der Woche ihrer Stadt.
  Eine Buchung ohne Stadt (eine Einreichung, heute ohne Punkte) zählt in der
  UTC-Woche.
- **Gleichstand:** gleicher Platz, danach Lücke; die Reihenfolge ist Name,
  dann Kennung. Nur Konten mit Punkten stehen in der Liste.
- **Sichtbarkeit:** wer ausgeblendet ist oder keinen Namen hat, fehlt und
  zählt für keinen Platz. Die Leserolle `fact_public_reader` sieht
  Journalzeilen nur von gelisteten Konten (Policy, gemessen) und von
  Ansprüchen, Quellen, Rätseln, Fakten und Städten nur die Spalten zur Stadt.
- **Konto löschen** braucht nichts Neues: `delete_my_account` löscht Journal,
  Ansprüche und Summen. Getestet: das Konto verschwindet, die anderen rücken
  auf.

### Kosten

Gemessen am 18.12.2026 lokal, in einer zurückgerollten Transaktion: 20 000
Konten, 500 000 Journalzeilen über ein Jahr, vier Städte.

| Liste | Zeit |
|---|---|
| Stadt, Woche | 45 bis 55 ms (ohne Index `progress_entries_created` 85 ms) |
| global, Woche | 120 ms (ohne Index 131 ms) |
| global, gesamt | 58 ms |
| Stadt, gesamt (125 000 Zeilen) | 600 bis 640 ms |
| eigener Platz, Stadt, gesamt | 695 ms |

Die Sicht `ranking_entries` hat zwei Zweige statt einer Verknüpfung über
`coalesce`; damit kommt der Stadtfilter bis zum Index der Ansprüche durch
(vorher 1,3 s für Stadt gesamt). Der Index auf `created_at` hält die
Wochenliste bei der Wochenmenge, ohne ihn wächst sie mit dem ganzen Journal.
Für „Stadt gesamt“ wäre eine Summe je Konto und Stadt schneller; das braucht
eine Tabelle und lohnt erst bei echtem Volumen (D22).

## App

- **Ort wie in der PWA:** Bereich „Rangliste“ im Profil, nur mit Konto. Oben
  „Woche“ und „Gesamt“, darunter „Global“ und die freigeschalteten Städte,
  vorgewählt Woche und global. Die Städte reicht `app_routes.dart` aus
  `citiesProvider` herein.
- **Jede Auswahl hat ihren eigenen Stand**, geschlüsselt nach Konto und Filter
  (E-100). Beim Wechsel steht „Lädt …“, nicht die alte Liste. Fehler mit
  „Nochmal versuchen“, leer mit „Noch keine Einträge“.
- **Der eigene Platz** unter der Liste gehört zur gewählten Liste. Der Adapter
  fragt nur, wenn das Token zum Konto passt, und verwirft eine Antwort, wenn
  es danach ein anderes ist.
- **Die Pille im Reisebuch** zeigt jetzt den Platz global in dieser Woche, wie
  `getMyRank('global','weekly')` der PWA. Vorher (P10) war es global gesamt.
- **Die Spielerkarte** behält Platz und Punkte der Zeile, nimmt Name und
  Vitrine frisch vom Server. `get_player_card` kennt nur global gesamt; aus
  der Wochenliste geöffnet stünde sonst ein anderer Platz auf der Karte.
- **Texte:** keine neuen, alle Schlüssel kommen aus der PWA
  (`ranking.weekly`, `ranking.allTime`, `ranking.global`).

## Abweichungen von der PWA

| Was | Warum |
|---|---|
| Woche in der Zeitzone der Stadt | Die PWA rechnet in UTC (E-150). |
| Eigener Platz folgt dem Filter | Die PWA zeigt immer global, Woche (E-152). |
| Punkte statt Zahl der Geschichten, auch in der Woche | Wie P10 (D8), eine Einheit in allen Listen (J43). |
| Eigener Platz aus dem Token | Die PWA nimmt die Kennung vom Gerät (E-151). |
| Gleicher Platz bei Gleichstand | E-99, jetzt auch je Stadt und Woche. |
| Knöpfe 48 statt 36 Punkte hoch | Treffbarkeit. |

## Offen

- J43 Einheit der Wochenwertung, D22 Rechte der Leserolle und Kosten.
- Am Gerät nicht angesehen; nur Tests.
- Ist die Teststadt (P45) in der Produktion `live`, steht sie auch als Filter
  in der Rangliste.
