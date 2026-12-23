# P41 und P109: Fußweg zu „Weg zeigen“, Adresssuche über den eigenen Server

Stand 23.12.2026. Gebaut und mit Tests belegt, aber noch nicht eingespielt: Der
Schlüssel `ORS_API_KEY` fehlt auf dem Server, die beiden Edge Functions auch. Bis
dahin sieht die App aus wie vorher, mit einem Unterschied: Beim gezeigten Weg steht
jetzt dabei, dass die Zahl die Luftlinie ist.

**Kein einziger Aufruf ging an openrouteservice.** Was der Dienst antwortet, stammt aus
seiner Beschreibung und aus Forenbeiträgen, nicht aus einer Messung.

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
| Adresssuche | Text (3 bis 120 Zeichen), Sprache, Kartenmitte auf eine Nachkommastelle | dasselbe |

Weder IP-Adresse noch Konto noch Sitzung gehen weiter. Die Functions schreiben nichts
ins Protokoll. Supabase notiert von sich aus Methode, Pfad und Status jeder Anfrage;
darum stehen die Fragen im Rumpf eines POST und nicht in der Adresse.

## 2. Die Edge Functions

| Datei | Inhalt |
|---|---|
| `supabase/functions/_shared/http.ts` | Wer fragen darf, wie eine Frage gelesen wird, die Kürzel der Ablehnungen |
| `supabase/functions/_shared/provider.ts` | Der einzige fremde Host, Zeitgrenze, Minutenzähler, Pausen |
| `supabase/functions/_shared/geo.ts` | Koordinaten prüfen, runden, Entfernung |
| `supabase/functions/walking-route/` | Fußweg |
| `supabase/functions/place-search/` | Adresssuche |
| `supabase/functions/tests/` | 32 Tests für `node --test` |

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

### Warum `verify_jwt = false`

Gäste haben keine Sitzung, und die neuen `sb_publishable_…`-Schlüssel sind keine JWT.
Mit `verify_jwt = true` bekäme kein Gast eine Antwort. Die Function vergleicht
stattdessen selbst den Kopf `apikey`:
https://supabase.com/docs/guides/functions/auth-headers

CORS-Köpfe gibt es keine. Die App ist kein Browser, und ohne sie kann keine fremde
Webseite die Functions über ihre Besucher benutzen.

### Was Missbrauch bremst, und was nicht

- Der `apikey` hält Zufallsfunde ab. Er steckt in jeder ausgelieferten App, wer ihn
  herausholt, darf fragen.
- Höchstens 30 Fußwege und 80 Suchen je Minute, für alle zusammen. Der Zähler gilt
  **je laufender Instanz** der Function. Startet Supabase mehrere, zählt jede für sich.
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

Fußwege nie, der Start ist der Standort eines Menschen. Suchtreffer bleiben zehn Minuten
im Arbeitsspeicher der Instanz, höchstens 200 Texte, ohne Hinweis darauf, wer gesucht
hat. Ob HeiGIT ein längeres Speichern erlaubt, ist offen.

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

Antwortet der Server mit `not_configured` oder kennt er die Function nicht, fragt die App
bis zum Neustart gar nicht mehr. Sonst ginge der Standort bei jedem Tipp für nichts
hinaus. Bei `limit_reached` wartet sie zehn Minuten.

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

Den Schlüssel der PWA nicht weiterverwenden: Er steht dort im Klartext im Quelltext.

## 7. Nicht geprüft

- Die Functions liefen nie unter Deno, nur unter Node.
- Kein Aufruf an openrouteservice, kein echtes Telefon, kein Emulator.
- Ob die Nennung im Wortlaut genügt und ob das freie Kontingent gewerbliche Nutzung
  erlaubt. HeiGIT verweist dafür im Forum auf eine Anfrage.
