# P122 Stammdaten für die Live-Datenbank und der Weg der Fakten

Stand 23.12.2026. Alles hier ist an einer lokalen Supabase geprobt. An der Live-Datenbank hat
sich nichts geändert.

## Was live fehlt

Die Live-Datenbank hat alle 35 Migrationen, aber keine Stadt und keine Kategorie. Beides stand
nur in `supabase/seed.sql`, und der läuft nie in der Produktion. Jeder Fakt braucht eine Stadt
und eine Kategorie, also ließ sich bisher keiner anlegen.

## Was die Migration bringt

`20261223110000_base_data.sql` legt Zeilen an und ändert am Schema nichts:

- die zehn Kategorien des Seeds mit deutschem und englischem Namen,
- München / Munich, `Europe/Berlin`, Status `live`, Mittelpunkt Marienplatz (48.1374, 11.5755).

Der Seed nennt als Mittelpunkt den Schwerpunkt der alten Fakten, 48.1256 / 11.5344. Das liegt gut
3 km südwestlich vom Marienplatz. Die App fliegt zum Mittelpunkt und zählt 30 km darum herum als
München, deshalb steht jetzt der Marienplatz da.

Zonen, Genres und Aliasse fehlen mit Absicht: die Verträge verlangen sie nicht, und die App
liest sie nirgends. Wer die Migration zweimal ausführt, ändert nichts. Der Seed läuft danach ohne
Fehler, und Münchens Mittelpunkt bleibt der aus der Migration.

### Warum München gleich live ist

`publish_fact` lehnt jeden Fakt ab, dessen Stadt nicht live ist, und kein Vertrag schaltet eine
Stadt live. Als Entwurf bräuchte München vor dem ersten Fakt noch eine Migration. Außerdem ließe
der Seed die Entwurfszeile stehen und scheiterte beim Veröffentlichen.

Bis der erste Fakt da ist, passiert in der App Folgendes. Rangliste und Medaillen prüft ein
pgTAP-Test, der Rest ist im Code nachgelesen und nicht auf einem Gerät angesehen:

| Stelle | Verhalten ohne Fakten |
|---|---|
| Rangliste | leer, kein Fehler |
| Medaillen | keine für München |
| Städteblatt und Städtekugeln | München erscheint nicht |
| Überschrift der Karte, Heimatstadt bei der Anmeldung | München steht da |
| Jagd | meldet, dass es keine Rätsel gibt |
| Stadt-Intro | läuft, der letzte Knopf heißt „Los geht's“ und nennt keine Entfernung |

Zurücknehmen lässt sich das mit einer Migration, die den Status auf `draft` setzt.

## Vom fertigen Fakt zum sichtbaren Fakt

Fertig heißt: der Fakt steht in `00_batch.json` und hat eine `14_final.md`. In München sind das
**50**. Bei allen 50 fehlen noch die Abnahme (Haltepunkt 3) und die Begehung.

| Schritt | Wer | Was |
|---|---|---|
| 1 | Merge und Einspielen | Migration wie die anderen über die CLI |
| 2 | wer SQL-Zugang hat | Janeks Konto die Rolle `editor` geben (`private.user_roles`) |
| 3 | Janek | Abnahme im Runbook, danach `FREIGABE.md` in den Batch legen |
| 4 | jeder | Trockenlauf: `dart run tool/import_pipeline_facts.dart <Lauf>` |
| 5 | Janek, angemeldet | Entwürfe anlegen: dazu `--schreiben --projekt <ref>` |
| 6 | Janek, angemeldet | Freigeben: dazu `--freigeben --nur <slug,slug> --grund "Abnahme …"` |
| 7 | Begeher, dann Janek | `STANDORT_GEPRUEFT` eintragen, Schritt 6 wiederholen: jetzt erscheinen die Rätsel |

Das Werkzeug ruft nur die Redaktionsverträge aus P93 auf. Es nimmt keine Zugangsdaten als
Argument, schreibt keine ins Protokoll und lehnt `service_role` ab. Ohne `--projekt` erreicht es
nur diesen Rechner. Ein zweiter Lauf legt nichts doppelt an und zieht geänderte Entwürfe nach.
**Es muss immer dasselbe Konto importieren**, weil Rätsel keine eigene Kennung haben (D33).

Die Sitzung gilt etwa eine Stunde und steht nur in der offenen PowerShell. Dieser Aufruf ist
noch nicht erprobt:

```powershell
$env:FACT_SUPABASE_URL = 'https://<ref>.supabase.co'
$env:FACT_SUPABASE_PUBLISHABLE_KEY = '<öffentlicher Schlüssel>'
$konto = Get-Credential
$body = @{ email = $konto.UserName; password = $konto.GetNetworkCredential().Password } | ConvertTo-Json
$env:FACT_EDITOR_TOKEN = (Invoke-RestMethod -Method Post `
  "$env:FACT_SUPABASE_URL/auth/v1/token?grant_type=password" -ContentType 'application/json' `
  -Headers @{ apikey = $env:FACT_SUPABASE_PUBLISHABLE_KEY } `
  -Body ([Text.Encoding]::UTF8.GetBytes($body))).access_token
```

### Die Probe

Alle 50 echten Münchner Fakten, nur lokal, aus einer Kopie außerhalb des Repositorys:

| Schritt | Ergebnis |
|---|---|
| Konto ohne Rolle | abgelehnt |
| Anlegen | 45 Fakten und 68 Rätsel als Entwurf, 5 Fakten abgelehnt (J125) |
| Noch einmal anlegen | 45 und 68 unverändert |
| Vor der Freigabe ohne Sitzung gelesen | nicht sichtbar (an einem Fakt geprüft) |
| Freigeben ohne `FREIGABE.md` | abgelehnt |
| Freigeben ohne Begehung | Fakt sichtbar, Rätsel wartet |
| Alles freigeben, mit `--ohne-begehung` | 45 Fakten und 68 Rätsel erschienen |
| `public.facts` ohne Sitzung gelesen | 45, alle auch mit englischem Titel |
| Rätsel gelöst | 68 auf Deutsch, 68 auf Englisch, je 10 Coins |

Die `FREIGABE.md` lag für die Probe nur in der Kopie. Der Ordner der Pipeline ist unverändert.

## Was kein Zuhause hat

**Die Pipeline liefert es, der Vertrag nimmt es nicht:**

| Feld | Folge |
|---|---|
| `HINWEIS_1` bis `3`, `REVEAL` | Die Tabelle gibt es, und die App zeigt den ersten Hinweis. Kein Vertrag schreibt sie (D38). |
| `STANDORT_GEPRUEFT` | „Auf der Karte, aber nicht in der Jagd“ kennt die Datenbank nicht (D38). |
| Hotspot, Foto | 17 Rätsel fallen weg. |
| `STANDARD_B` ohne Foto | 13 zweite Kandidaten bleiben draußen, bis die Begehung wählt. |
| `STANDORT_TEXT`, `STANDPUNKT_TYP`, `VERKEHR`, `BARRIEREFREI` | gehen verloren |
| `STIMMUNG`, `EPOCHE`, `KERNJAHR`, `THEMEN`, `GEEIGNET`, `PUBLIKUM`, `GENRE`, `EMOTION` | gehen verloren |
| `SENSIBEL`, `PRUEFEN_BIS`, `QID`, `KLASSE` | gehen verloren, bleiben aber in der Pipeline nachlesbar |
| `WEITERERZAEHL_SATZ`, `MISSION`, Belegzitate | gehen verloren, die Adressen der Quellen kommen mit |

**Der Vertrag oder die App kennt es, die Pipeline liefert es nicht:** Hook (J127), englischer
Ortsname (es steht der deutsche da), Bilder, die Zusatztexte `body_extra`, `body_background` und
`body_today`, Bildunterschrift, GPS-Radius, Auffindbarkeit, Genre und Zone.

**Umgerechnet wird dreierlei.** Eine Toleranz in Prozent wird zur festen Spanne. Auswahlantworten
werden je Rätsel fest gemischt. Als Quelle zählt jede Adresse aus den Belegen einmal, mit Titel
und Abrufdatum.

## Risiken

- **Ein veröffentlichter Fakt lässt sich nicht mehr ändern** (D39). Hook und Weg-Hinweise müssten
  also vor der Freigabe da sein.
- Ein veröffentlichtes Rätsel ist sofort überall spielbar, auch in der Jagd.
- Das Runbook nennt an Haltepunkt 4 noch `publish.py` für die alte Datenbank (E-357).

## Funde

- **E-352, behoben, wartet aufs Einspielen:** Stadt und Kategorien gab es nur im Seed.
- **E-353, offen:** Der Creator bietet zwölf Kategorien an, die Datenbank kennt zehn. `nat` und
  `heute` fehlen. Eine Geschichte mit einer der beiden scheitert bei der Freigabe am
  Fremdschlüssel, solange die Redaktion sie nicht umhängt (im Code gelesen, siehe J125).
- **E-354, im Werkzeug behoben:** Bei 52 von 61 Auswahlrätseln der Pipeline steht die richtige
  Antwort zuerst. Ihr Schema verlangt, dass die App mischt. Die App tut das nicht. Nach dem Import
  verteilen sich die 46 übertragenen auf 17, 13 und 16.
- **E-355, offen:** Weg-Hinweise haben keinen Schreibweg (D38).
- **E-356, offen:** Einen Stand „ungeprüft“ gibt es nicht. Das Werkzeug hält Rätsel deshalb bis
  zur Begehung als Entwurf zurück (J126, D38).
- **E-357, offen, im Repository der Pipeline:** Das Runbook führt an Haltepunkt 4 zum alten Weg.
- **E-358, offen:** Die Pipeline verlangt bei Wort-Antworten, dass „ae“ als „ä“ gilt und ein
  Tippfehler durchgeht. Der Server prüft strenger. Es betrifft derzeit 2 übertragene Rätsel.

## Fragen an Janek

**J125 Wohin mit „Stadt heute“ und „Wissen & Erfindungen“?** Fünf fertige Fakten hängen daran
(drei und zwei). Die Datenbank hat dafür keine Kategorie, die App kennt „Stadt heute“ schon mit
Name und Farbe.
**Empfehlung:** „Stadt heute“ wird die elfte Kategorie, „Wissen & Erfindungen“ läuft unter
Geschichte, und „Natur“ verschwindet aus der Auswahl des Creators, weil es „Geografie & Natur“
gibt. Dafür braucht es eine kleine Migration und zwei Zeilen im Werkzeug.

**J126 Dürfen Rätsel vor der Begehung erscheinen?** Die Regel der Pipeline sagt: auf der Karte ja,
in der Jagd nein. Die Datenbank kann nur beides oder nichts.
**Empfehlung:** Fakten nach der Abnahme zeigen, Rätsel erst nach der Begehung. So arbeitet das
Werkzeug jetzt.

**J127 Fakten ohne Hook veröffentlichen?** Keiner der 50 hat einen, und nachtragen geht nach der
Freigabe nicht.
**Empfehlung:** Erst Hooks auf Deutsch und Englisch in der Pipeline ergänzen, dann freigeben. Das
Werkzeug braucht dafür den Feldnamen. Ohne Hook zeigt die Karte beim Einsammeln bei jedem Fakt
denselben festen Satz.

**J128 Ohne die 17 Foto- und Hotspot-Rätsel starten?** Ohne sie haben 4 der 50 Fakten gar kein
Rätsel, 2 davon sollten nie eines bekommen.
**Empfehlung:** Ja. Der Vertrag für Fotos kann nach dem Start kommen.

## Fragen an Dairen

**D38 Schreibweg für Weg-Hinweise und ein Stand „ungeprüft“?** `app.fact_navigation_hints` hat
keinen Redaktionsvertrag. **Vorschlag:** `hints` als optionales Feld je Sprache im
Faktenentwurf, so wie `hook`, und am Rätsel ein Merkmal, das es aus der Jagd hält.

**D39 Wie wird ein veröffentlichter Fakt korrigiert?** Er lässt sich nur archivieren, und seine
externe Kennung bleibt dabei am alten Fakt. Eine berichtigte Fassung bekommt sie nicht mehr.
**Vorschlag:** eine neue Fassung desselben Fakts, wie es `published_revision` schon andeutet.
Dazu passt ein Lesevertrag „Fakt zur externen Kennung“. Das Werkzeug schlägt heute über eine
absichtlich ungültige Koordinate nach.
