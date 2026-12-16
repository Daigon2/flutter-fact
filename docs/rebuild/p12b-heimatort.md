# P12b Heimatort auf den Server

Stand 16.12.2026. Verhaltensquelle ist die PWA, HEAD `e24d67d`. Kürzel:
`sa` = `screen-auth.jsx`, `api` = `api.jsx`. Grundlage sind P06 (Benutzername)
und P11/P12 (`p11-p12-stadt.md`).

## 1. Der Vertrag auf dem Server

`supabase/migrations/20261211133903_private_account_preferences.sql`. Am
16.12.2026 gegen die lokale Datenbank nachgemessen, in einer Transaktion, die
danach zurückgerollt wurde.

**`public.get_account_preferences()`** liefert
`{content_language, hometown_city_id, version}` des angemeldeten Kontos. Die
Zeile legt der Trigger beim Anlegen des Kontos an, `version` beginnt bei 1.

**`public.set_account_preferences(p_content_language text,
p_hometown_city_id uuid, p_expected_version bigint, p_operation uuid)`**

- **Schreibt beide Felder.** Wer nur die Stadt setzen will, muss die gelesene
  Sprache unverändert mitschicken, sonst ist sie danach leer.
- Antwort: Umschlag mit `api_version`, `operation_id`, `entity_version`.
- Dieselbe `p_operation` mit denselben Werten liefert die gespeicherte Antwort
  noch einmal und schreibt nicht doppelt.
- Für `anon` nicht ausführbar, nur für angemeldete, nicht anonyme Konten.

| Code | Meldung | Bedeutung |
|---|---|---|
| `42501` | `registered account required` | nicht angemeldet oder Gastkonto |
| `40001` | `preferences version conflict` | inzwischen anderswo geändert |
| `22023` | `selectable city or NULL required` | Stadt unbekannt oder nicht `live` |
| `22023` | `supported language or NULL required` | Sprache nicht `de` oder `en` |
| `22023` | `operation_id payload conflict` | Kennung mit anderen Werten benutzt |

`22023` hat also drei Bedeutungen. Nur die Meldung sagt, ob die Stadt gemeint
ist. Ein Test liest sie aus der Migration nach, wie bei P07.

`hometown_text` (Freitext) gibt es als Spalte, der Server lässt die App aber
ausdrücklich nicht heran („Never grant hometown_text capability“).

## 2. Was die PWA tut

- Heimatstadt ist **Freitext, freiwillig, nichts vorausgewählt** (`sa:680`,
  Feld `sa:849-875`, höchstens 60 Zeichen, Platzhalter „z. B. Hamburg“).
- Beim Tippen bis zu fünf Vorschläge aus einer festen Liste (`sa:656-667`,
  `sa:713-718`). Darin stehen auch Berlin, Hamburg und Köln, wo es FACT nicht
  gibt. Gemeint ist der Wohnort, nicht eine FACT-Stadt.
- Leer heißt `null` (`sa:731-733`), der Wert geht in die Metadaten des Kontos
  (`api:46-54`).
- Keine Faktenzahlen und kein „+50 XP Bonus“ mehr am Feld.

Unsere Registrierung trug noch den Stand vom Sommer: vier feste Städte mit
alten Faktenzahlen, München vorausgewählt und nicht abwählbar, obwohl
„optional“ dransteht, dazu ein Bonus, den niemand vergibt (E-96).

## 3. Wie es gebaut ist

**Auswahl.** Der Picker zeigt die Städte aus `citiesProvider`
(`features/city/application`), im Namen der App-Sprache. Nichts ist
vorausgewählt, ein zweiter Tipp auf die gewählte Stadt nimmt sie zurück.
Höchstens fünf Karten wie in der PWA, der Rest über die Suche; die gewählte
bleibt immer sichtbar. Die Suche findet eine Stadt unter jedem ihrer Namen
(„Munich“ und „München“).

**Ohne Städte ist das Feld ausgeblendet:** solange die Liste lädt, wenn sie
leer ist und wenn sie nicht zu laden ist. Das ist heute der Zustand gegen die
Live-Datenbank. Die Registrierung geht dann ohne Heimatort durch.

**Wo der Wunsch wartet.** Als `hometown_city_id` in den Metadaten des Kontos,
wie der Name aus P06, und **nirgends am Gerät**. Damit gehört er von Anfang an
zum Konto: er überlebt die Bestätigung per E-Mail, auch auf einem anderen
Gerät, und ein zweites Konto auf demselben Gerät sieht ihn nie. In
`account_data_wipe.dart` ist deshalb nichts zu ergänzen. Wer nichts wählt,
schickt den Schlüssel gar nicht mit.

**Wann geschrieben wird.** `homeCityClaimProvider` hängt an der Sitzung, nicht
am Anmeldeknopf: bei jeder neuen Anmeldung, direkt nach einer Registrierung
ohne E-Mail-Bestätigung und bei jedem Start mit bestehender Sitzung. Der Name
aus P06 wird nur beim Anmelden nachgeholt; das reicht hier nicht, weil nach
einer Registrierung mit sofortiger Sitzung monatelang keine Anmeldung folgt.

**Was dabei passiert** (`claimPendingHomeCity`):

1. Kein Wunsch in den Metadaten: fertig, ohne eine Anfrage.
2. Einstellungen lesen. Hat das Konto schon einen Heimatort, wird er **nicht**
   überschrieben.
3. Schreiben, mit gelesener Version und unveränderter Sprache.
4. Den Wunsch aus den Metadaten nehmen, auch wenn die Stadt nicht mehr live
   ist. Sonst käme er bei jedem Start wieder und machte später eine bewusst
   geleerte Auswahl rückgängig.

| Ausgang | Wunsch bleibt? | Nächster Versuch |
|---|---|---|
| gespeichert, oder Ort war schon gesetzt | nein | keiner |
| Stadt nicht mehr live | nein | keiner, Meldung an die Diagnose |
| kein Netz, Zeitlimit, `40001`, anderer Fehler | ja | nächster Start oder nächste Anmeldung |

Kein Ausgang berührt die Anmeldung: der Vorgang läuft daneben, ein Fehler geht
an die Diagnose und nicht auf den Bildschirm.

**Kontowechsel mitten im Vorgang.** Zwischen Lesen und Schreiben prüft die App,
ob noch dasselbe Konto angemeldet ist, und vor Schritt 4 noch einmal. Ohne das
schriebe der Client mit dem Token, das beim Absenden gerade gilt, also den Ort
von A in das Konto von B. Ein begonnener Vorgang läuft nach dem Zeitlimit
weiter, der Fall ist also erreichbar.

## 4. Abweichungen von der PWA

1. **Auswahl statt Freitext.** Der Server nimmt nur eine Stadt-ID. Ein Feld, in
   das man „Hamburg“ tippt und das es dann still verwirft, wäre schlechter.
   Ob wir den Wohnort wollen, ist J21.
2. **Ausgeblendet statt leer**, solange es keine Städte gibt. Die PWA zeigt ihr
   Textfeld immer.
3. **Kein Text „hometown“ mehr in den Metadaten.** Niemand liest ihn im neuen
   Schema, und was niemand liest, speichern wir nicht.
4. **„Keine Stadt gefunden“** (`onboarding.noCityFound`) steht jetzt da, wenn
   die Suche nichts findet. Der Text existiert, die PWA benutzt ihn nicht.
5. **Der Namensvorschlag nimmt den Anfangsbuchstaben des Slugs.** Mit Städten
   vom Server könnte „Überlingen“ dabei sein, und `…fuchs_ü` ist kein gültiger
   Name.

## 5. Offene Kanten

- Nur am Konto sichtbar: die App zeigt den Heimatort noch nirgends an und hat
  keinen Bildschirm zum Ändern.
- Dass ein `null` den Schlüssel aus den Metadaten entfernt, ist am 16.12.2026
  gegen einen lokalen GoTrue v2.196.0 gemessen. Bliebe bei einer anderen
  Version ein `null` stehen, gilt es genauso als „kein Wunsch“.
- Meldet sich jemand ab und ein anderer an, während Schritt 4 noch unterwegs
  ist, setzt der Client den Nutzer aus der Antwort in die neue Sitzung
  (`gotrue 2.27.2`, `updateUser`). Dasselbe gilt schon heute für das neue
  Passwort. Das Fenster ist eine einzelne Anfrage lang.
