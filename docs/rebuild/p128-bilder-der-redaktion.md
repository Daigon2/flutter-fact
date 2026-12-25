# P128: Bilder der Redaktion und Bildrätsel

Stand 25.12.2026: Migration und Bildspeicher sind **live**, die Function `editor-pictures` noch nicht, sie wartet auf
Janeks Ja. Bis dahin lässt sich kein Bild importieren. D47 (Bilder auch für veröffentlichte Fakten, Rätselart `region`) und D59
(öffentlicher Speicher) gelten damit wie empfohlen. Regeln und Fälle stehen in `nv1-fotos.md` und `nv1-fotos-faelle.md`.
Bilder einspielen, für Menschen ohne Technikhintergrund: `docs/operations/bilder-importieren.md`. Fotos von Nutzern sind ein
eigenes Paket (`vorschlag/p127-fotos`).

Solange die Redaktion kein Bild einspielt, sieht die App aus wie vorher.

## Was gebaut ist

| Teil | Inhalt |
|---|---|
| Speicher `published-media` | öffentlich lesbar, nur JPEG, höchstens 1 MB je Datei. Schreiben kann nur der Server, auflisten niemand |
| Neue Tabellen | `app.media_texts` (Alternativtext, Unterschrift, Jahr, Bearbeitung je Sprache), `private.puzzle_regions` (gesuchte Stelle) |
| Neue Spalten | an `media_assets` Titel, Lizenzlink und Standpunkt, `fact_media.counterpart_media_id` (Heute-Bild), `puzzle_versions.solvable_without_picture` und `credit_reveals_answer`, `puzzle_attempts.route` |
| Für die App | `get_fact_media`, `get_fact_picture_puzzles` und die Spalte `hint_media` in `public.facts` |
| Für die Redaktion | `register_picture`, `withdraw_picture`, `attach_fact_media`, `set_puzzle_picture` |
| Nur für den Server | `finish_picture`, `unused_picture_files` |
| Ersetzt | `guard_media`, `puzzle_state`, `puzzle_is_correct`, `submit_puzzle_answer`, `validate_puzzle`, `get_editor_puzzle_draft`, `get_fact_puzzles`, die View `public.facts` und der Trigger an `fact_media`. Spätere Änderungen müssen von hier ausgehen |
| Edge Function | `editor-pictures`: prüft beide Dateien, entfernt Metadaten, legt sie ab, zieht Bilder zurück |
| Werkzeug | `tool/import_pictures.dart`: ohne `--schreiben` nur eine Probe, meldet sich als Redaktion an, lehnt den Serverschlüssel ab |

## Wer was darf

Ausgeführt gegen den lokalen Server, jeweils als Gast, mit einem normalen Konto und mit einem Redaktionskonto:

| Versuch | Ergebnis |
|---|---|
| Datei direkt in den Speicher laden, überschreiben oder löschen, signierten Upload holen, Speicher umstellen | abgelehnt, auch für die Redaktion |
| Inhalt des Speichers auflisten | leere Liste |
| Bild über die Function einspielen oder zurückziehen | Gast 401, Konto 403 |
| entzogene Rolle mit altem Token, geschlossenes Redaktionskonto mit altem Token | 403 |
| Serverfunktionen `finish_picture`, `unused_picture_files` | abgelehnt |
| PNG, SVG, HTML hinter einem JPEG-Anfang, zu große Datei | abgelehnt, nichts gespeichert |
| Foto mit Kameramarke und GPS-Position | gespeichert, beides ist nicht mehr in der Datei |

Ein Bild ohne Freigabe steht schon im öffentlichen Speicher. Seine Adresse enthält eine zufällige Kennung, die niemand
auflisten oder raten kann. Wer sie kennt, sieht das Bild.

Der Server prüft den Aufbau der Datei. Ob ein Gesicht oder ein Kennzeichen darauf ist, muss ein Mensch sehen.

## Bildnachweis

Die Datenbank nimmt ein Bild nur mit Fundstelle (`https`), Lizenz und Alternativtext auf Deutsch und Englisch. Der Titel ist
freiwillig, nicht jedes Foto hat einen.
Erlaubt sind CC0, gemeinfrei (`Public domain`), CC BY und CC BY-SA. Bei den letzten beiden sind Urheber und Lizenzlink Pflicht.
Lizenzen ohne kommerzielle Nutzung oder ohne Bearbeitung lehnt sie ab, weil die App zuschneidet.

Der Nachweis mit Urheber, Lizenz, Links und Hinweis auf die Bearbeitung steht im Kopf der Geschichte, bei Damals/Heute, am
Bildrätsel, im Lesemodus und dort auch auf dem großen Bild. Beim Teilen als Bild (nur im Daily) kommt kein Redaktionsbild vor.

## Tauschen, zurückziehen, archivieren

- **Ein fertiges Bild ändert sich nie.** Tauschen heißt zurückziehen und ein neues freigeben.
- **Zurückziehen** nimmt das Bild von jeder Geschichte und aus jedem Rätsel und löscht beide Dateien, in einem Aufruf. Die App
  zeigt es beim nächsten Laden nicht mehr. In Zwischenspeichern des Netzes kann die alte Adresse **bis zu einer Stunde**
  weiterleben, vorher war es ein Tag. Sofort leeren lässt sich das erst im Pro-Tarif.
- **Ein Rätsel mit zurückgezogenem Bild** verschwindet und braucht ein neues Rätsel.
- **Archivieren reicht bei einer Beschwerde nicht.** Die Geschichte verschwindet, die Datei bleibt unter ihrer Adresse. Das
  Zurückziehen geht auch danach noch, dann über die Adresse oder die Kennung des Bildes.
- **Löscht eine Redakteurin ihr Konto**, bleiben Bilder und Dateien. Sie gehören dem Server, an keiner Datei steht ein Konto.

## Größen und Kosten

Je Bild eine Fassung mit 1600 Pixeln (höchstens 1 MB, im Mittel 330 KB) und eine mit 800 (höchstens 300 KB, im Mittel
103 KB). Geschichte und Lesemodus laden die kleine, erst das Vergrößern die große. Damals/Heute lädt beide nacheinander. Die
kleine hatte vorher 480 Pixel, das war im Kopf der Geschichte sichtbar unscharf.

| | 1.000 Bilder | 5.000 Bilder | Kostenlos | Pro |
|---|---|---|---|---|
| Speicher | 0,44 GB | 2,2 GB | 1 GB, also etwa 2.300 Bilder | 100 GB |
| 10.000 Aufrufe der kleinen Fassung | 1 GB | 1 GB | 5 GB aus dem Zwischenspeicher und 5 GB direkt im Monat | je 250 GB |

Die Zahlen des Tarifs sind am 25.12.2026 nachgelesen. Der Verkehr der Datenbank zählt in dieselben 5 GB. **Wer im kostenlosen
Tarif eine Grenze überschreitet, bekommt nach einer einmaligen Frist überall Fehler 402, auch bei Karte und Anmeldung.** Vor etwa
2.000 Bildern oder einer größeren Kampagne braucht es also Pro.

## Einspielen

**Voraussetzung:** `20261223119000_account_deletion.sql` ist live. Die Migration liefe auch ohne sie, aber ihre Nummer liegt
davor, und die CLI lehnt eine ältere Datei nach einer neueren ab.

**Claude über die CLI**, im Hauptordner des Repositorys, nach dem Merge:

1. Stand sichern:
   `npx supabase@2.116.0 db dump --linked -f <Ordner außerhalb des Repositorys>/vor-p128.sql`
2. Probe: `npx supabase@2.116.0 db push --linked --dry-run`. Es darf nur `20261223119500_editorial_pictures.sql` dastehen.
3. Einspielen: `npx supabase@2.116.0 db push --linked`
4. Function: `npx supabase@2.116.0 functions deploy editor-pictures --project-ref <ref>`. Sie braucht kein Geheimnis, die
   Schlüssel stellt die Plattform. Aus dem Repository heraus aufrufen, sonst fehlt `verify_jwt = false` aus `config.toml`.
5. Nachsehen, ohne etwas zu schreiben:
   - `select public,file_size_limit,allowed_mime_types from storage.buckets where id='published-media';` ergibt `true`,
     `1048576`, `{image/jpeg}`
   - `select policyname from pg_policies where schemaname='storage';` nennt keine Regel für `published-media`
   - `POST /functions/v1/editor-pictures` ohne Anmeldung ergibt 401

**Janek im Dashboard:** nichts Neues. Ein Konto mit der Rolle `editor` braucht es erst für den Import (`p141-redaktion.md`).

**Erster Import:** ein einziges Bild einspielen und freigeben, in der App ansehen, wieder zurückziehen. Erst dann die übrigen.
Hochladen mit einem `sb_secret_`-Schlüssel ist nur lokal ausgeführt und für das gehostete Projekt nachgelesen.

## Rückweg

Solange kein Bild eingespielt ist, geht dabei nichts verloren.

1. Alle Bilder zurückziehen. Das Skript bricht ab, solange eins da ist oder es ein Bildrätsel gibt.
2. `docs/rebuild/p128-rueckweg.sql` ausführen, im SQL-Editor oder mit `psql`. Es stellt den Stand nach `20261223119000` her und
   nimmt die Migration aus der Liste. Lokal ausgeführt: Das Schema von `app`, `private` und `public` ist danach Zeile für Zeile
   dasselbe wie vorher.
3. `npx supabase@2.116.0 functions delete editor-pictures --project-ref <ref>`
4. Den leeren Speicher `published-media` im Dashboard löschen. Er kann auch stehen bleiben.

Das Skript gilt nur, solange `20261223119500` die letzte Migration ist, sonst bricht es ab. Die App verträgt den alten Server: Ohne
`hint_media` und ohne die neuen Funktionen zeigt sie keine Bilder.

## Was man wissen muss

- **Quittungen gehören einem Konto.** Spielt ein zweites Konto denselben Ordner ein, entstehen alle Bilder doppelt.
- **Den Nachweis kann man über die Schnittstelle vor dem Lösen lesen.** Die App verbirgt ihn, wenn er die Antwort verrät. Es geht um
  höchstens 10 Coins.
- **Farbprofile fallen weg.** Bilder müssen als sRGB gespeichert sein, sonst wirken die Farben blass.
- `private.stored_file` und `stored_files` gehören `postgres`. `fact_runtime` müsste sonst jeden Speicher lesen dürfen.
- Die Datenbank liefert Pfade statt Adressen, denn sie kennt die Adresse des Projekts nicht.
