# P42 Städte-Blatt, P43 Stadt-Intro

Stand 16.12.2026. Verhaltensquelle ist die PWA, HEAD `e24d67d`. Kürzel:
`sm` = `screen-map.jsx`, `app` = `app.jsx`, `ci` = `screen-city-intro.jsx`,
`st` = `storage.jsx`. Grundlage sind P11 und P12 (`p11-p12-stadt.md`).

## 1. Was die PWA tut

### Städte-Blatt

- Die Stadt-Pille ist immer ein Knopf, auch ohne Ortung (`sm:5020-5032`),
  Vorlesehilfe `map.cityListAria`.
- Liste (`mapCityList`, `sm:835-847`): zählt die geladenen Fakten je Stadt über
  die 30-km-Regel, ohne eigene (`is_user_created`) und ungeprüfte (`_pending`).
  Nur Städte mit mindestens einem Fakt, nach Anzahl absteigend.
- N in „FACT gibt es in N Städten“ ist die Länge dieser Liste, nicht fest
  eingetragen (`sm:849-905`). Sie wird beim Öffnen einmal berechnet
  (`useMemo(…, [])`) und danach nicht mehr.
- Zeile: Flagge, Name, „Du bist hier“ bei der Stadt der **Kartenmitte**,
  Anzahl, Pfeil. Darüber ein Knopf zum Stadt-Intro, wenn die Stadt der
  Kartenmitte eines hat.
- Tipp auf eine Stadt (`mapFlyToCity`, `sm:4706-4714`): Blatt zu, Weg und
  Übersicht weg, Kamera frei, Flug auf den Mittelpunkt, Zoom 14,5, 1600 ms.

### Stadt-Intro

- Auslöser ist die Stadt des **GPS**, nicht der Kartenmitte (`app:777-813`).
  Bedingungen: Karte ist der sichtbare Bildschirm, Neuling (`app:80-104`, drei
  Tage ab dem ersten Start), Tutorial nicht offen, die Stadt hat ein Intro und
  wurde auf diesem Gerät noch nicht eingeladen.
- Dann 2500 ms warten. Bewegt sich die Karte, alle 400 ms neu schauen, höchstens
  8 s. Danach erscheint eine **Einladung**, nicht das Intro selbst.
- „Gesehen“ wird beim **Zeigen** der Einladung gemerkt, egal ob man ansieht oder
  wegtippt. Schließen des Intros merkt ebenfalls (`app:815-847`).
- Schlüssel `fact_seen_city_intros`, eine JSON-Liste (`st:223-235`).
- Einladung schließen: ✕, „Nicht jetzt“, Tipp daneben, Escape (`ci:74-149`).
- Intro: fünf Karten, Tipp links (30 %) zurück, sonst weiter, Wischen ab 40 px,
  ✕ jederzeit. Letzter Knopf: gibt es einen offenen Fakt unter 3000 m in dieser
  Stadt, „Zum nächsten Fakt · {d}“, dann fliegt die Karte hin (Zoom 17,
  1200 ms) und zeigt seine Karte (`sm:4193-4211`). Sonst „Los geht's“.
- Unter der Fakt-Akte verschwinden Einladung und Intro und kommen danach
  zurück (`app:1604-1627`).

## 2. Entwurf

### Wem was gehört

| Teil | Ort |
|---|---|
| Regel der Liste, Regel der Einladung, Intro-Inhalt als Typ | `features/city/domain/` |
| Provider, erzeugte Inhalte, nächster offener Fakt | `features/city/application/` |
| „Gesehen“ im Gerätespeicher | `features/city/data/` |
| Blatt, Einladung, Intro-Karten | `features/city/presentation/` |
| Flugwunsch an die Karte | `features/discovery/presentation/notifiers/` |
| Verdrahtung, Zeitpunkt der Einladung | `lib/app/city/`, `app_routes.dart` |

`discovery` kennt das Blatt nicht und `city` die Kamera nicht (Regel 8). Das
Blatt gibt nur zurück, was gewählt wurde. `app_routes.dart` macht daraus einen
Flugwunsch, und `FactCollectOverlay` führt ihn aus, weil dort als einziger
Stelle der Weg gehört (`p27-ballon-tipp.md`): Weg weg, Übersicht ohne
Rückfahrt verlassen, Kamera frei.

### Liste

Grundlage sind die Städte aus `public.cities` (nur `live`). Gezählt wird nach
`city_id` oder Slug am Fakt, mit derselben Auswahl wie in
`FactCatalogStats` (nicht eigen, geprüft, mit Koordinate).

| Lage | Anzeige |
|---|---|
| Städte laden oder Fakten laden | „Lädt …“, kein N |
| Fakten da | Städte mit mindestens einem Fakt, Anzahl absteigend, bei Gleichstand nach Slug |
| Fakten gescheitert, Städte da | alle Städte ohne Anzahl, nach Slug |
| Städte gescheitert | Hinweis und „Nochmal versuchen“ |
| Liste leer | Hinweis „noch keine Stadt“ |

Das Blatt bleibt lebendig: kommen die Fakten nach, steht die richtige Zahl da.
Eine Stadt ohne Mittelpunkt steht in der Liste und zählt mit, ist aber kein
Knopf und hat keinen Pfeil.

### Inhalt des Intros

`tool/generate_curated_data.dart` liest `city-intros.jsx` und schreibt
`lib/features/city/application/generated/city_intros.g.dart`, Schlüssel ist der
Slug. Fehlt ein Text in einer der beiden Sprachen, bricht der Lauf ab. Vom Bild
schreibt er nur die Kennung; Datei und Nachweis gehören der App (P95). Die
Datenbank hat mit `app.city_texts.intro` ein Feld, das heute leer ist und nur
einen Absatz fasst, keine fünf Karten.

### Reihenfolge über der Karte

Tutorial, dann Standort-Erklärkarte, dann Einladung, dann Intro.

`cityIntroInviteAllowed` verlangt alles zugleich: GPS-Stadt mit Intro, nicht
gesehen, Neuling, kein Tutorial offen oder ausstehend, Karte steht nach dem
Sky-Fall, keine Erklärkarte, Karte liegt oben (keine Akte, kein Blatt, kein
anderer Reiter). Fällt eine Bedingung während der 2500 ms weg, beginnt die
Wartezeit später neu. Wird während der Einladung das Tutorial aus dem Profil
noch einmal gestartet, liegt das Tutorial allein da.

Eine laufende Schnitzeljagd hält die Einladung **nicht** zurück, wie in der PWA.

### Gesehen: Gerät, nicht Konto

`fact_seen_city_intros` gehört dem Gerät und bleibt beim Abmelden liegen.
Gründe: `clearUserScope` nennt „gesehene Intros“ ausdrücklich unter dem, was
bleibt (`st:96-97`), und die Neulingsregel hängt ebenfalls am Gerät. Der Wert
sagt nur, welche Städte-Einladung hier schon erschien. Gespeichert werden Slugs
statt deutscher Namen.

### Neuling und Konto

Nur ein **Konto** mit Fortschritt beendet den Neuling (`app:928-933`). Bis P33
tat das hier auch der erste Fund eines Gasts; die Einladung für eine zweite
Stadt fiele damit weg. Die Tour selbst bleibt unverändert: sie gilt nach dem
ersten Fund als erledigt.

## 3. Abweichungen

1. Wien hat Intro und Reiseführer, fehlt aber in der Liste des Städte-Blatts
   (E-90). Hier entscheidet `public.cities`.
2. „Du bist hier“ steht an der Stadt, in der man steht, nicht an der, die man
   gerade ansieht (E-91).
3. Der Bildnachweis steht überall, wo das Bild steht, auch auf der Einladung
   und auf den eingefärbten Karten (E-92). Seit P95 öffnet ein Tipp darauf den
   vollständigen Nachweis, und Bilder unter CC BY-SA werden nicht eingefärbt.
4. Bei null oder unbekannter Anzahl entfällt die Zeile „0 Geschichten hier“
   (E-93).
5. Fließtext linksbündig statt Blocksatz, den Flutter ohne Silbentrennung mit
   großen Lücken setzt.
6. Bei „Bewegung reduzieren“ gibt es keine Einblendung. Die Kamerafahrt bleibt,
   wie bei allen Flügen der Karte.
7. Für Vorleser hat die Karte zwei eigene Knöpfe, „Weiter“ und „Zurück“. Die PWA
   hat nur Tippflächen ohne Namen.
8. Ist bei großer Systemschrift ein Wort breiter als die Zeile, wird die
   Überschrift gerade so weit verkleinert, dass es passt (`CityHeading`). Sonst
   stünde bei 320 px und Schrift 2.0 „Willkom-men“ ohne Trennstrich da.
9. Auf Geräten unter 640 px Höhe hat das Intro oben und unten 24 px Abstand statt
   78 und 60.

## 4. Bekannte Grenzen

- Wer ohne Ortung in eine Stadt fliegt und danach die Ortung einschaltet, wird
  beim ersten Fix zu sich geholt. So macht es die PWA auch (Sky-Fall beim ersten
  Fix, `sm:3962`).
- Seit P95 kommen die Bilder mit der App (J20), siehe `p95-stadtbilder.md`. Ein
  neues Bild braucht deshalb ein App-Update, wie der Text auch.
- Ist die View `public.cities` nicht da, gibt es keine Städte, also auch keine
  Einladung.
