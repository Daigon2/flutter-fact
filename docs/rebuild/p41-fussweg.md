# P41 und P109: Fußweg zu „Weg zeigen“, Adresssuche über den eigenen Server

Stand 23.12.2026. Gebaut und mit Tests belegt, aber noch nicht eingespielt: Der
Schlüssel `ORS_API_KEY` fehlt auf dem Server, die beiden Edge Functions auch. Bis
dahin sieht die App aus wie vorher, mit einem Unterschied: Beim gezeigten Weg steht
jetzt dabei, dass die Zahl die Luftlinie ist.

**Kein einziger Aufruf ging an openrouteservice.** Was der Dienst antwortet, stammt aus
seiner Beschreibung und aus Forenbeiträgen, nicht aus einer Messung. Die Functions
selbst liefen in der echten Edge Runtime, gegen einen Ersatzdienst auf diesem Rechner
(Abschnitt 7).

## 1. Der Weg der Anfrage

App → Edge Function (`walking-route` oder `place-search`) → `api.heigit.org`.

Der Schlüssel liegt nur im Geheimnis der Function. Den Fußweg gibt es auch ohne
Konto, also muss die Function ohne Anmeldung antworten.

### Die alte Adresse ist abgeschaltet

`api.openrouteservice.org` antwortet seit November 2026 nicht mehr, der Nachfolger ist
`api.heigit.org`. Bestehende Schlüssel gelten weiter:
https://ask.openrouteservice.org/t/deprecating-api-openrouteservice-org-in-favour-of-api-heigit-org/7912

Die PWA fragt noch die alte Adresse (`02_Frontend/app/screen-map.jsx`, ab Zeile 156).
Ihr Fußweg ist damit vermutlich tot, sie fällt still auf die Luftlinie zurück (E-305).
Nachgemessen ist das nicht.

### Was hinausgeht

| | An unseren Server | An openrouteservice |
|---|---|---|
| Fußweg | Start auf vier Nachkommastellen (rund zehn Meter), Ziel | dasselbe |
| Rundgang (P142, `p142-rundgang-fussweg.md`) | Start ebenso gerundet, alle Stopps, wieder der Start | dasselbe |
| Adresssuche | Text (3 bis 120 Zeichen), Sprache, Kartenmitte auf eine Nachkommastelle | dasselbe |

Weder IP-Adresse noch Konto noch Sitzung gehen weiter. Schon die App schickt keine
Sitzung mit: `SupabaseClient.functions` legt sie jeder Anfrage bei, deshalb nutzen beide
Adapter `guestFunctionsProvider` mit nichts als dem öffentlichen Schlüssel. Die
Functions schreiben nichts
ins Protokoll. Supabase notiert von sich aus Methode, Pfad und Status jeder Anfrage;
darum stehen die Fragen im Rumpf eines POST und nicht in der Adresse.

## 2. Die Edge Functions

| Datei | Inhalt |
|---|---|
| `supabase/functions/_shared/http.ts` | Wer fragen darf, wie eine Frage gelesen wird, die Kürzel der Ablehnungen |
| `supabase/functions/_shared/provider.ts` | Der einzige fremde Host, Zeitgrenze, Minutenzähler, Pausen |
| `supabase/functions/_shared/geo.ts` | Koordinaten prüfen, runden, Entfernung |
| `supabase/functions/walking-route/` | Fußweg |
| `supabase/functions/place-search/` | Adresssuche, dazu ihr Zwischenspeicher |
| `supabase/functions/tests/` | 35 Tests für `node --test`, auch in der CI |

`Deno` kommt nur in den beiden `index.ts` vor. Alles andere läuft mit Node:

```
node --test "supabase/functions/tests/*-test.ts"
```

### Ablehnungen

Immer als `{"error": "…"}`:

| Kürzel | Status | Wann |
|---|---|---|
| `invalid_request` | 400 | Felder fehlen, sind zu viel oder haben falsche Werte |
| `not_allowed` | 401 | Der `apikey` gehört nicht zu diesem Projekt |
| `method_not_allowed` | 405 | Kein POST |
| `too_far` | 422 | Mehr als zehn Kilometer Luftlinie |
| `no_route` | 422 | Der Dienst kennt keinen Weg |
| `limit_reached` | 429 | Eigene Minutengrenze oder Kontingent des Dienstes |
| `upstream_down` | 502 | Keine oder keine brauchbare Antwort |
| `not_configured` | 503 | Schlüssel fehlt oder wird abgelehnt |

Bei `limit_reached` steht dabei, nach wie vielen Sekunden eine neue Frage Sinn hat
(`retryAfter`). Daran erkennt die App, ob nur die Minute voll ist oder der Tag.

### Warum `verify_jwt = false`

Gäste haben keine Sitzung, und die neuen `sb_publishable_…`-Schlüssel sind keine JWT.
Mit `verify_jwt = true` bekäme kein Gast eine Antwort. Die Function vergleicht
stattdessen selbst den Kopf `apikey`:
https://supabase.com/docs/guides/functions/auth-headers

CORS-Köpfe setzen die Functions nicht, denn die App ist kein Browser. Als Schutz zählt
das nicht: Das Tor des lokalen Stacks (Kong) fügt `access-control-allow-origin` von sich
aus hinzu und beantwortet auch die Voranfrage. Wie es online ist, wurde nicht gemessen.

### Was Missbrauch bremst, und was nicht

- Der `apikey` hält Zufallsfunde ab. Er steckt in jeder ausgelieferten App, wer ihn
  herausholt, darf fragen.
- Höchstens 30 Fußwege und 80 Suchen in jeweils 60 Sekunden, für alle zusammen. Das
  Fenster gleitet, an der Minutengrenze geht also kein doppelter Schwung durch. Der
  Zähler gilt **je laufender Instanz** der Function. Startet Supabase mehrere, zählt jede
  für sich.
- Meldet der Dienst seine Grenze, fragt die Instanz eine Minute lang nicht, bei
  erschöpftem Kontingent 15 Minuten.
- Die Adresse des Dienstes steht fest im Code, Weiterleitungen werden nicht verfolgt.

Bleibt: Jemand kann das Tageskontingent leeren. Dann sehen alle wieder die Luftlinie.
Kosten entstehen nicht, der Tarif ist frei. Ein Tageszähler in der Datenbank würde das
begrenzen, braucht aber eine Migration (E-307).

### Grenzen des freien Tarifs

| | Je Tag | Je Minute | Beleg |
|---|---|---|---|
| Fußwege | 2000 | 40 | Forenbeitrag: https://ask.openrouteservice.org/t/quota-exceeded-on-directions-while-dashboard-shows-full-quota-standard-key/8068 |
| Adressen | 3000 | 100 | ebenda, Minutenwert aus `queue.md` |

**Nicht an der Quelle geprüft.** https://account.heigit.org/info/plans baut sich erst im
Browser auf und ließ sich hier nicht lesen. Vor dem Einspielen dort nachsehen.

### Zwischenspeicher

Fußwege nie, der Start ist der Standort eines Menschen. Suchtreffer gelten zehn Minuten,
höchstens 200 Texte liegen im Arbeitsspeicher der Instanz, ohne Hinweis darauf, wer
gesucht hat. Jede gültige Anfrage räumt Abgelaufenes zuerst weg. Kommt keine mehr, bleibt
es liegen, bis Supabase die Instanz beendet; so steht es auch in der
Datenschutzerklärung. Ob HeiGIT ein längeres Speichern erlaubt, ist offen.

## 3. „Weg zeigen“ in der App

Der Vertrag steht in `lib/features/discovery/domain/walking_routes.dart`, die Regeln in
`application/way_route.dart`, der Abruf in `data/server_walking_routes.dart`.

**Zuerst kommt immer die Luftlinie.** Trifft der Fußweg ein, ersetzt er sie auf derselben
Linie. Scheitert etwas, bleibt sie stehen, ohne Meldung.

### Wann gefragt wird

| Lage | Anfrage |
|---|---|
| „Weg zeigen“ angetippt, Ortung da | eine |
| Ortung auf dem Weg oder bis 60 m daneben | keine |
| Weiter daneben, oder noch kein Weg | eine neue, aber erst 100 m nach der letzten Stelle und frühestens nach 30 s |
| Karte verdeckt oder anderer Reiter | keine |
| Ziel weiter als 10 km | keine |
| Drei Fehlschläge oder zehn Anfragen für denselben Weg | keine mehr |
| „Weg ausblenden“, neues Ziel, Ankunft | die laufende wird abgebrochen, eine späte Antwort zählt nicht |

Was eine Ablehnung für die nächste Anfrage heißt:

| Antwort | Folge |
|---|---|
| 404, `not_configured`, `not_allowed` | Bis zum Neustart fragt die App gar nicht mehr. Sonst ginge der Standort bei jedem Tipp für nichts hinaus |
| `invalid_request` | Für diesen Weg nicht mehr. Ein anderes Ziel kann der Server verstehen |
| `limit_reached` | Pause nach `retryAfter`, ohne Angabe eine Minute, nie länger als 15. Kein Fehlschlag |
| Alles andere, auch 500, 503 oder 504 ohne unser Kürzel | Ein Fehlschlag, geht vorbei |

Während einer Pause geht nichts hinaus. Das zählt weder als Anfrage noch als Fehlschlag,
und danach kommt der Weg mit der nächsten Ortung, ohne dass man weitergehen muss.

Bis 120 m neben dem Weg bleibt die alte Linie liegen, damit nichts flackert. Darüber
gilt wieder die Luftlinie.

### Die Entfernung sagt, was sie ist

Auf der Karte steht jetzt eine eigene Zeile: „850 m zu Fuß“ oder „600 m Luftlinie“,
englisch „on foot“ und „as the crow flies“. Sie zählt mit, wie weit es noch ist. In der
Pille daneben steht dann nur „Weg ausblenden“, für beides war auf schmalen Telefonen
kein Platz. Die Zeile steht vom Tipp an da; die Antwort ändert nur ihre Wörter und
verschiebt nichts. Neue Bewegung gibt es keine, bei reduzierter Bewegung ändert sich
also nichts.

### Nennung

Solange ein Fußweg zu sehen ist, steht im Kartennachweis unten links zusätzlich
„© openrouteservice by HeiGIT“. OpenStreetMap steht dort immer.

## 4. Der Satz zum Standort

`map.locPrime.bodyTrue` sagte, der Standort gehe nur in zwei Fällen an FACT. Mit dem
Fußweg stimmt das nicht mehr (E-306). Der neue Satz nennt ihn mit dem Namen des Dienstes.

Er erscheint **immer**, nicht nur, wenn der Fußweg aktiv ist. iOS zeigt denselben Text in
der Systemabfrage, und der ist fest in die App eingebaut. Zwei verschiedene Fassungen
wären schlechter als eine, die etwas ankündigt, das noch nicht läuft.

**Seit J173 (23.12.):** Auf der Karte und in der Systemabfrage steht ein kurzer Text
(`map.locPrime.short`). Der Satz mit dem Fußweg steht unverändert in
`map.locPrime.details`, auf der Karte hinter „Was mit deinem Standort passiert“.

Angepasst sind auch `ios/Runner/*.lproj/InfoPlist.strings`, `Info.plist`, die
Datenschutzerklärung (Abschnitte 2, 4 und neu 9.9, beide Sprachen) und die Zeilen in den
Store-Texten. Alles Entwurf, wie bei P107.

## 5. Adresssuche: umschalten beim Bauen

`--dart-define=PLACE_SEARCH=ors` nimmt die eigene Function, ohne Angabe bleibt Photon.

**Warum nicht nach Erreichbarkeit?** Unter dem Suchfeld steht, an wen der Text geht,
bevor jemand tippt. Wiche die App unterwegs auf den anderen Dienst aus, bekäme den Text
jemand, der dort nicht genannt ist. Der Satz und der Dienst kommen deshalb aus derselben
Wahl (`lib/app/creator/place_search_choice.dart`).

Zwei Unterschiede zu Photon sind bekannt und ungemessen:

- Die zweite Anfrage ohne Hausnummer gibt es hier nicht. Wie openrouteservice eine
  unbekannte Hausnummer beantwortet, zeigt erst ein echter Aufruf.
- Wie gut die Treffer in Dörfern sind, weiß niemand. Vor dem Umschalten dieselben zehn
  Suchen aus `p107-ort-suche.md` vergleichen.

## 6. Einschalten

1. Schlüssel als Geheimnis `ORS_API_KEY` setzen, am besten im Dashboard unter Edge
   Functions, Secrets. So landet er in keiner Befehlshistorie.
2. `npx supabase@2.116.0 functions deploy walking-route place-search --project-ref ulnhwlynoecztcykbqtj`
3. In der App „Weg zeigen“ antippen. Steht dort „zu Fuß“, läuft es.
4. Für die Suche einen Build mit `PLACE_SEARCH=ors` ansehen, dann Abschnitt 9.8 der
   Datenschutzerklärung streichen.

Dafür einen neuen Schlüssel anlegen und nicht den der PWA nehmen.

## 7. In der echten Edge Runtime geprüft

Am 23.12.2026 lokal mit `supabase functions serve` (CLI 2.116.0, Edge Runtime 1.74.3,
Deno 2.1.4). Zuerst die Functions aus dem Repository ohne Schlüssel. Danach eine Kopie
außerhalb, deren beide `index.ts` statt des festen Hosts einen Ersatzdienst auf diesem
Rechner fragten, mit einem erfundenen Schlüssel. Im Repository bleibt der Host fest.

| Geprüft | Ergebnis |
|---|---|
| Lokaler `sb_publishable_…` und alter `anon`-Schlüssel | beide angenommen, die lokale Runtime kennt `SUPABASE_PUBLISHABLE_KEYS` |
| Kein oder falscher `apikey` | 401 `not_allowed` |
| Ohne `ORS_API_KEY` | 503 `not_configured` |
| Kaputte Frage, Feld zu viel, zu weit, GET | 400, 400, 422, 405 |
| Weg, Suche, dieselbe Suche noch einmal | 200, die zweite aus dem Speicher |
| Kein Weg, Weiterleitung, 500, Kontingent leer | 422, 502, 502, 429 mit 900 Sekunden |
| Dienst antwortet nie | 502 nach 8,0 Sekunden |
| Mehr als 30 Wege in einer Minute | 429 mit 60 Sekunden |
| Was der Ersatzdienst sah | Schlüssel, Frage, `user-agent` der Runtime. Keine Adresse, keine Sitzung |

## 8. Nicht geprüft

- Kein Aufruf an openrouteservice, kein echtes Telefon, kein Emulator.
- Das Tor von Supabase online: ob es etwas anders macht als Kong, zeigt erst das
  Einspielen.
- Ob die Nennung im Wortlaut genügt und ob das freie Kontingent gewerbliche Nutzung
  erlaubt. HeiGIT verweist dafür im Forum auf eine Anfrage.
