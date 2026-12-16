# P12 Öffentliche Städteliste, P11 Stadt bekommt ein Zuhause

Stand 16.12.2026. Verhaltensquelle ist die PWA vom 26.10.2026 (HEAD
`e24d67d`). Kürzel: `sm` = `screen-map.jsx`, `sc` = `screen-challenge.jsx`,
`app` = `app.jsx`, `hg` = `hunt-generator.jsx`, `sa` = `screen-auth.jsx`.

## 1. Was im Schema da war

- `app.cities`: `id` (uuid), `slug` (eindeutig), `country_code`, `timezone`,
  `center` (geography, **darf leer sein**), `map_bounds`, `status`
  (`draft`, `live`, `archived`).
- `app.city_texts`: `name` je Sprache, dazu `intro`.
- `app.city_aliases`, `app.city_zones`.
- Policies `public_city` (nur `live`) und `public_city_text`; `anon` und
  `authenticated` haben Leserecht auf die Tabellen, erreichen das Schema `app`
  über PostgREST aber nicht.
- In `public` gab es **nichts zu Städten**, nur drei Spalten an jedem Fakt:
  `city` (Name), `city_slug`, `city_id`. Der Mapper las davon nur `city`.
- `public.facts` verbindet `city_texts` mit Inner Join auf Deutsch. Eine Stadt
  ohne deutschen Namen hätte also auch keine Fakten.

## 2. Was die PWA tut

**Städte** sind eine feste Liste von zwölf Namen mit Mittelpunkt (`sm:325`).
Schlüssel ist der deutsche Name.

**Stadt an einem Punkt** (`detectCity`, `sm:356-373`): die nächste Stadt,
aber nur bis **30 km** (`MAP_CITY_MAX_M`, seit `d555f66` vom 17.10.2026),
sonst keine. Luftlinie, Erdradius 6.371.000 m.

**Aktuelle Stadt** (`sm:4786-4805`): die Stadt an der **Kartenmitte**. Erst
wenn es noch keine Kartenmitte gibt, zählt das GPS. Wer die Karte nach Rom
schiebt, liest „Rom“. Außerhalb steht „Unterwegs“ (`map.cityNone`,
`sm:386-390`).

**Für die Schnitzeljagd** gilt laut Kommentar „GPS-Stadt, sonst Stadt der
Kartenmitte“ (`sc:2568-2569`). Im Code schreiben beide dieselbe Variable: jede
Ortung (`app:768-774`) und jeder Wechsel der Kartenstadt (`app:1577`,
`sm:4815-4821`). Mit laufendem GPS gewinnt das GPS.

**Ohne Stadt** fällt nichts auf München zurück. `sc:1371` sagt es wörtlich:
„Kein stiller München-Default.“ Der Kopf des Assistenten zeigt
„Schnitzeljagd vor Ort“ (`sc:488-490`), der Startpunkt-Schritt „Standort wird
gesucht …“ (`sc:1210-1223`), und der Generator findet nichts (`hg:174`).

**Name der laufenden Jagd** ist die Stadt, in der sie erzeugt wurde
(`hunt.city`, `sc:975-977`), nicht die aktuelle. Ohne Namen bleibt nur die
Schwierigkeit stehen.

**Heimatstadt** ist Freitext, freiwillig, nichts vorausgewählt (`sa:680`,
`sa:849-865`). Sie hat **keinen** Einfluss auf die aktuelle Stadt.

**Startkamera**: letzte bekannte Position, sonst München (`sm:2917-2923`).

**Städte-Blatt** (P42, `sm:836-905`, Flug `sm:4707-4714`): nur Städte mit
Fakten, nach Faktenzahl sortiert, je Zeile Flagge, Name, Anzahl. Der Flug
braucht nur den Mittelpunkt, Zoom 14,5.

## 3. P12: die View `public.cities`

Migration `20261216100000_public_cities.sql`, eine Anlage, ein Leserecht.

| Spalte | Inhalt |
|---|---|
| `id` | `app.cities.id`, dieselbe Kennung wie `public.facts.city_id` |
| `slug` | fester Schlüssel |
| `name` | deutsch, sonst englisch, sonst der Slug, nie leer |
| `country_code` | für die Flagge im Städte-Blatt |
| `lat`, `lng` | Mittelpunkt, beide leer, solange keiner gesetzt ist |
| `_i18n` | `{"en": {"name": "Munich"}}`, Form wie bei den Fakten |

- **View statt RPC**, weil es keine Eingabe gibt und `public.facts` das Muster
  vorgibt. `security_invoker`, also gelten Dairens Policies. `status='live'`
  steht zusätzlich in der View, wie bei den Fakten.
- **Left Join statt Inner Join.** Eine live geschaltete Stadt verschwindet
  nicht wegen eines fehlenden Textes.
- **Was P42 braucht:** Flagge (`country_code`) und Mittelpunkt. **Nicht**
  dabei: Faktenzahl (die App zählt sie je `city_id` aus den Fakten, die sie
  ohnehin geladen hat, und eine Zahl in der View läse für jeden Abruf alle
  Fakten), `map_bounds` (der Flug nutzt es nicht), `intro` (P43 entscheidet).
- **Live ungefährlich:** nichts wird gelöscht oder geändert. Wird die
  Migration vor der App live, liest sie niemand. Kommt die App zuerst, siehe
  Abschnitt 5.

## 4. P11: wo die Stadt wohnt

`features/city`, wie `domain-map.md` es vorsieht („active city selection“,
„future city rollout state“).

```text
lib/kernel/city_id.dart                    CityId
lib/features/city/domain/                  City, CityPoint, cityAt, CityRepository
lib/features/city/application/             citiesProvider, currentCityProvider,
                                           positionCityProvider
lib/features/city/data/                    Adapter auf public.cities
lib/features/challenges/application/       huntCityProvider (GPS vor Karte)
```

- **`CityId` liegt im geteilten Kern.** `facts/domain` (Stadt eines Fakts) und
  `city/domain` brauchen denselben Typ, und eine Feature-Domäne darf keine
  andere importieren (Gate 6). `domain-map.md` §6 sieht genau das vor, die
  vier Aufnahmeregeln aus ADR-008 sind erfüllt und dort nachgetragen.
- **`currentCityProvider`**: Stadt an der Kartenmitte, sonst an der Ortung,
  höchstens 30 km. `null` heißt „in keiner Stadt“, und jede Anzeige muss damit
  umgehen.
- **`positionCityProvider`**: die Stadt, in der man wirklich steht. Braucht die
  Jagd und später das Stadt-Intro (P43, `app:777-789`).
- **Die Ortung kommt über `cityPositionProvider`** aus der App-Komposition:
  den gefilterten Standort besitzt `discovery/presentation`, und dort darf kein
  Feature hineinsehen (Regel 8). Die Kartenmitte liest `city` selbst über
  `mapHostProvider`, der für Features gedacht ist.
- **`FactCity`** trägt jetzt `id` und den Slug der Datenbank. Der Slug wird nur
  noch aus dem Anzeigenamen gerechnet, wenn der Server keinen schickt. Ob ein
  Fakt in einer Stadt liegt, entscheidet die Kennung. Das beantwortet E-11 für
  diese App.

**Platzhalter „München“:** `MapPage.placeholderCityName` und
`ChallengesPage.placeholderCityName` sind gelöscht, ebenso der feste Text
„München Altstadt“ im Kopf des Assistenten (jetzt `challenge.hero.cityIn` und
`cityAny`, wie die PWA).

**Was von München bleibt, und warum:**

| Stelle | Art |
|---|---|
| `MapPage.placeholderCamera` | Startinhalt: irgendwo muss die Karte vor der ersten Ortung stehen, wie `sm:2923` |
| `wallet_cities.g.dart`, `hunt_hotspots.g.dart`, `wallet_trophies.g.dart`, `library_illustrations.dart` | redaktioneller Inhalt je Stadt, München ist eine Zeile unter mehreren |
| `library_city_key.dart` | Schreibweisen derselben Stadt |
| Sprachdateien | Texte der PWA |

## 5. Abweichungen und offene Kanten

1. **Die Liste kommt vom Server, nicht aus dem Code.** Solange sie lädt, ganz
   fehlt oder leer ist, gibt es keine aktuelle Stadt: die Karte zeigt
   „Unterwegs“, der Assistent „Schnitzeljagd vor Ort“. Das ist heute der
   Zustand gegen die leere Live-Datenbank.
2. **Die Stadt wechselt beim Schieben**, nicht erst am Ende der Bewegung
   (`moveend`, `sm:4798`). Neu gebaut wird trotzdem nur beim Wechsel der Stadt.
3. **Die Jagd merkt sich keine frühere Stadt.** In der PWA bleibt die letzte
   stehen, auch wenn man längst woanders ist. Hier ist dann keine Stadt da.
4. **Mit Ortung, aber außerhalb jeder Stadt**, sagt die PWA „Standort wird
   gesucht … Erlaube den Standortzugriff“. Der Standort ist da, der Satz also
   falsch. Seit P47 (J18) steht dort „Hier gibt es FACT noch nicht. Schieb die
   Karte in eine unserer Städte und starte dort.“ Aber nur, wenn die Städte
   geladen sind und es welche gibt. Ohne Netz wäre der Satz mitten in München
   falsch, dann steht der aus J19 („Die Städte lassen sich gerade nicht laden“),
   ohne freigeschaltete Stadt „Noch ist keine Stadt freigeschaltet“.
5. **Die Namen der Jagd-Startpunkte** gibt es nur für die elf kuratierten
   Städte. Eine neue Stadt zeigt ohne GPS den Leerzustand; die PWA bietet dort
   „Startpunkt automatisch wählen“ (`sc:1256-1258`). Gehört zum
   Jagd-Feinschliff nach v1.
6. **Registrierung:** die App wählt München als Heimatstadt vor und schickt
   das mit, wenn niemand es ändert. Die PWA wählt nichts vor. **Mit P12b behoben**,
   siehe `p12b-heimatort.md`.
7. **Kein Zwischenspeicher.** `offline-and-sync.md` sieht ihn für Städte vor,
   für die Fakten gibt es ihn aber auch noch nicht. Beides gehört zusammen.
