# Bilder importieren

So kommt ein Foto an eine Geschichte in FACT. Du brauchst kein Programmierwissen, aber einen Rechner, auf dem das Projekt
eingerichtet ist. Schritt 1 bis 3 machst du allein. Bei Schritt 4 und 5 kann Claude den Befehl für dich tippen, anmelden musst
du dich selbst.

## 1. Darf das Bild überhaupt hinein?

| Steht beim Bild | Geht das? |
|---|---|
| CC0 | ja |
| CC BY oder CC BY-SA, mit Nummer wie 4.0 | ja, mit Namen und Link |
| gemeinfrei („Public domain“) | nur, wenn es auch in Deutschland gilt. Faustregel: Der Fotograf ist seit über 70 Jahren tot |
| CC BY-NC oder CC BY-ND | nein. Die App ist ein Geschäft, und sie schneidet Bilder zu |
| „Alle Rechte vorbehalten“ oder gar nichts | nein |

Schau dir das Bild an, bevor du es nimmst: keine erkennbaren Gesichter, keine Kennzeichen, der richtige Ort. Das prüft kein
Programm für dich.

## 2. Zwei Bilddateien machen

FACT braucht jedes Bild zweimal. Die kleine Fassung sieht man in der Geschichte, die große beim Vergrößern.

| Datei | Längste Seite | Höchstens |
|---|---|---|
| `brunnen_1600.jpg` | 1600 Pixel | 1024 KB |
| `brunnen_800.jpg` | 800 Pixel | 300 KB |

Den Namen vorne wählst du selbst: kleine Buchstaben, Ziffern und Bindestriche. Beide Fassungen müssen denselben Ausschnitt
zeigen. Jedes Bildprogramm mit „Größe ändern“ und „Als JPEG exportieren“ reicht dafür, Qualität 80 passt meistens. Achte beim
Export auf diese zwei Punkte:

- **Farben als sRGB speichern.** Sonst sehen sie in der App blass aus.
- **Das Foto im Programm richtig herum drehen.** Handyfotos liegen in der Datei oft quer, solche lehnt der Server ab.

Aufnahmeort und Kameradaten musst du nicht entfernen, das macht der Server.

## 3. Den Zettel dazu schreiben

Zu jedem Bild gehört eine Textdatei mit demselben Namen und der Endung `.md`, hier also `brunnen.md`. Kopiere die Vorlage und ersetze
alles rechts vom Doppelpunkt:

```
BILD: titelbild
FAKT: muenchen/fischbrunnen
FOTO_TITEL: Fischbrunnen am Marienplatz
FOTO_URL: https://commons.wikimedia.org/wiki/File:Beispiel.jpg
FOTO_URHEBER: Erika Beispiel
FOTO_JAHR: 2019
FOTO_LIZENZ: CC BY-SA 4.0
FOTO_LIZENZ_URL: https://creativecommons.org/licenses/by-sa/4.0/
FOTO_AUSSCHNITT: nein
FOTO_ALT: Ein Brunnen mit drei Bronzefiguren, dahinter das Rathaus
FOTO_ALT_EN: A fountain with three bronze figures, the town hall behind it
FOTO_TEXT: Der Fischbrunnen vor dem Neuen Rathaus
FOTO_TEXT_EN: The Fischbrunnen in front of the New Town Hall
```

| Zeile | Was hineingehört |
|---|---|
| `BILD` | `titelbild`, `damals` (historisches Bild) oder `heute` (dieselbe Ansicht jetzt) |
| `FAKT` | Stadt und Name der Geschichte, wie im Ordner der Fakten |
| `FOTO_URL` | die Seite, auf der du das Bild gefunden hast, nicht die Bilddatei selbst |
| `FOTO_JAHR` | `1910` oder `um 1910`. Unbekannt? Dann die Zeile weglassen |
| `FOTO_LIZENZ` | genau so geschrieben: `CC0`, `CC BY 4.0`, `CC BY-SA 3.0 de`, `PD` für gemeinfrei |
| `FOTO_AUSSCHNITT` | `ja`, wenn du etwas weggeschnitten hast |
| `FOTO_ALT` | was zu sehen ist, für Menschen, die es nicht sehen können. Pflicht, auch auf Englisch |
| `FOTO_TEXT` | die kurze Zeile am Bild. Freiwillig, aber dann in beiden Sprachen |

Bei `PD` kommt eine Zeile dazu, die den Grund für Deutschland nennt: `FOTO_GEMEINFREI_DE: Fotograf 1937 gestorben`. Bei einem
Damals-Bild kannst du mit `HEUTE: brunnen-heute` das Bild von heute nennen. Die App zeigt dann beide mit einem Schieber.

Alle Dateien kommen zusammen in einen Ordner, zum Beispiel `C:\Bilder\muenchen`.

## 4. Prüfen und hochladen

Öffne PowerShell im Projektordner. Auf Janeks Rechner steht statt `dart` immer `C:\flutter-fresh\bin\dart.bat`. Die Probe schreibt nichts und nennt alles, was noch fehlt:

```powershell
dart run tool/import_pictures.dart C:\Bilder\muenchen
```

Am Ende muss dort „0 abgelehnt“ stehen. Danach meldest du dich an. Diese Zeilen fragen nach E-Mail und Passwort deines
Redaktionskontos. Die Anmeldung gilt etwa eine Stunde und nur in diesem Fenster. `<ref>` und den öffentlichen Schlüssel findest du im
Supabase-Dashboard unter „Project Settings“, „API Keys“. Nimm den, der mit `sb_publishable_` beginnt, nie den geheimen.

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

Jetzt hochladen. Sehen kann die Bilder danach noch niemand:

```powershell
dart run tool/import_pictures.dart C:\Bilder\muenchen --schreiben --projekt <ref>
```

Bricht es mittendrin ab, gib denselben Befehl noch einmal ein. Doppelt entsteht dabei nichts, solange du dasselbe Konto
benutzt.

## 5. Freigeben

Erst dieser Befehl hängt die Bilder an ihre Geschichten. Bei `--nur` stehen die Namen der Bilder, mit Komma getrennt:

```powershell
dart run tool/import_pictures.dart C:\Bilder\muenchen --schreiben --projekt <ref> --freigeben --nur brunnen --grund "Von Janek angesehen"
```

Öffne die Geschichte in der App und tippe auf den Namen des Fotografen. Es müssen Urheber, Lizenz und Fundstelle erscheinen.

## Ein Bild muss weg

Zum Beispiel, weil sich ein Fotograf beschwert oder das falsche Bild dranhängt:

```powershell
dart run tool/import_pictures.dart --zurueckziehen muenchen/fischbrunnen --projekt <ref> --grund "Beschwerde vom 3. Januar"
```

Statt der Geschichte geht auch die Internetadresse des Bildes. Hängen mehrere Bilder an der Geschichte, nennt das Werkzeug ihre
Nummern, und du setzt die richtige ein. Bei einem Rätselbild brauchst du immer die Adresse oder die Nummer.

Das Bild verschwindet sofort aus der App, und die Dateien werden gelöscht. Wer die genaue Adresse kennt, kann es noch bis zu einer
Stunde lang sehen. **Zurückziehen lässt sich nicht rückgängig machen.** Die Geschichte nur zu archivieren reicht bei einer Beschwerde
nicht, weil die Datei dann liegen bleibt.

**Bild tauschen:** erst das alte zurückziehen, dann das neue wie oben hochladen und freigeben. Willst du genau dasselbe Bild später
wieder zeigen, schreib `FASSUNG: 2` in den Zettel.

## Wenn das Werkzeug etwas ablehnt

| Meldung | Was tun |
|---|---|
| „ist größer als 1024 KB“ oder „300 KB“ | mit etwas niedrigerer Qualität neu speichern, zum Beispiel 70 |
| „die beiden Fassungen haben verschiedene Formate“ | die kleine Fassung aus der großen machen |
| „die Lizenz … erlaubt das nicht“ | ein anderes Bild nehmen |
| „den Fakt … gibt es nicht“ | Schreibweise prüfen. Die Geschichte muss vor dem Bild importiert sein |
| „am Fakt hängt schon ein anderes Bild“ | erst das alte zurückziehen |
| `editor role required` oder `sign_in_required` | neu anmelden (Schritt 4). Hilft das nicht, fehlt dem Konto die Rolle |
