# P38 Akte

Stand 16.12.2026. Quelle ist die PWA vom 25.10.2026 (E9), Datei
`02_Frontend/app/screen-fact.jsx` auf `b61af1e` (letzte Änderung an der Datei,
identisch mit HEAD). Kurz `sf`. Die Oktober-Commits dazu: `d7474cf`
(ehrliche Münzen, mehr/weniger, Vorlesen-Knopf, Teilen), `d6ab624`
(Lesbarkeit), `12f154f` (deckender Knopf), `286b4ab` (Vorlesen beim Wechsel),
`70314b3` (Bildzeile), `b61af1e` (`lang=de`), `03959e1` (Radius 50 m).

## 1. Was die PWA zeigt

**Lesen oder Anreißer** (`sf:256-262`). `canReadAll = isCollected || inRange`,
`inRange` heißt Luftlinie bis 50 m (`sf:119-120`, `COLLECT_RADIUS_M`,
`storage.jsx:382`). Ohne Ortung ist `inRange` falsch. Live gerechnet: wer mit
offener Akte eines ungesammelten Fakts weggeht, sieht wieder den Anreißer.

**Der Text** (`sf:581-619`):

* Der erste Absatz (`text`) steht immer.
* Ohne `canReadAll` folgt eine Hinweiskarte (`sf:593-609`): Überschrift
  `fact.teaserRest` („Den Rest liest du vor Ort.“), wenn es weitere Absätze
  gibt, sonst `fact.teaserCollect`. Darunter `fact.teaserDist` („Noch {dist}
  entfernt.“) mit Ortung, sonst `fact.teaserNoGps`. Zeichen 🚶 mit Ortung,
  📍 ohne.
* Mit `canReadAll` und weiteren Absätzen (`text2` bis `text4`, je nur bei
  `isRealProse`, `sf:586-588`): `fact.showMore`, aufgeklappt alle drei und
  darunter `fact.showLess` (`sf:610-616`), beide mit `aria-expanded`,
  Mindesthöhe 44.

**Ehrliche Münzanzeige** (`d7474cf`). Eine Quelle für alle Zahlen,
`FACT_ECONOMY` (`storage.jsx:370-384`): `COLLECT_COINS` 50, `COLLECT_XP` 10.
Der Knopf sagt `fact.collect` = „✓ Fakt sammeln · +{coins} Coins · +{xp} XP“
mit `collectCoins = max(0, 50 − Hinweis-Ausgaben)` (`sf:241-244`, `:881`).
Vorher standen feste „+10“ und „⭐+50“ im Reveal und `fact.xpCoins` im Banner;
das Banner nach dem Sammeln (`sf:621-635`) sagt jetzt nur noch
`fact.discovered` und `fact.inTravelBook`, ohne Zahl.

**Der Knopf unten** (`sf:873-902`), nur ungesammelt oder an der Jagdstation,
schwebend über dem Text (`bottom: 100`), das Blatt hält dafür 140 statt 80
Pixel frei (`sf:490`):

| Lage | Knopf |
|---|---|
| im Radius | `fact.collect`, sammelt (`sf:877-882`, `handleCollect` `:282-296`) |
| fern, mit Ortung | `fact.walkThere` „Noch {dist} · Hinlaufen“: schließt die Akte, zentriert die Karte (`sf:883-892`, `:266-270`) |
| ohne Ortung | gesperrt, `fact.gpsRequired` (`sf:893-900`), deckend seit `12f154f` |

Genauigkeit und Tempo prüft die Akte der PWA nicht; `handleCollect` sammelt
im Radius immer. Die Tempo-Sperre hat nur die Karte (`screen-map.jsx:4882-4886`).

**Entfernung** (`sf:122-127`, `sfFmtDist`): unter 1000 m `320 m`, darüber
`1,2 km` deutsch und `1.2 km` englisch. Die Pille 📏 steht nur mit Ortung
(`sf:564-579`), ohne Ortung fehlt sie (vorher „null entfernt“).

**Bild der Geschichte.** `hint_media.thumb_url || hint_media.url`
(`sf:365-366`), `loading="lazy"`, `objectPosition: center 25%`
(`sf:400-406`). Solange es lädt oder wenn es scheitert, steht der Verlauf
darunter. Die Bildzeile (`sf:414-426`, `70314b3`): mit Bildbeschreibung
`[ Beschreibung ]` (60 Zeichen); sonst Ort und Bildunterschrift, wobei die
Pipeline-Klammern `[ … ]` entfernt werden, ein Ort nicht doppelt steht und
„Historisches Foto“ **nur mit Bild** einspringt; ohne beides keine Zeile.

**Vorlesen-Knopf** (`sf:543-562`, `d7474cf`): beschrifteter Knopf **unter**
dem Titel statt des Kopfhörer-Zeichens daneben. `🎧 Vorlesen`, `⏸ Pause`
während des Vortrags, `Weiter` nach einer Pause; `aria-label` aus
`audio.listenAria`, `audio.listenPause`, `audio.listenResume`; Mindesthöhe
44, gefüllt in Kategoriefarbe während des Vortrags. Für den Anreißer liest
er nur Titel und ersten Absatz und dann `audio.teaserRest` („Den Rest hörst
du vor Ort.“, `audio-player.jsx:54-68`, G15), auch beim Vorlesen von selbst
(`sf:197-204`).

**Teilen** (`sf:311-326`): Link `?fact=<id>`, geöffnet von `app.jsx:481-508`.
Nicht in P38 (braucht App-Links).

## 2. Wie ein ferner Fakt in die Akte kommt

In der PWA gibt es fünf Wege, gemessen an `app.jsx` und den Aufrufern von
`onSelectFact`:

1. Sammeln auf der Karte, danach die Akte (`screen-map.jsx:4870-4922`): nah.
2. Ein **gesammelter** Ballon öffnet die volle Akte aus jeder Entfernung
   (`screen-map.jsx:3415-3419`, `:4877-4880`).
3. „Gemerkt“ im Reisebuch: ungesammelt öffnet die Akte über der Karte, dort
   gilt der Anreißer (`screen-wallet.jsx:1770-1775`).
4. Rundgang: ein Tipp auf einen Stopp der laufenden Tour
   (`screen-map.jsx:4551`).
5. Geteilter Link `?fact=` (`app.jsx:481-508`).

**Im Neubau gibt es davon nur Weg 1.** Merken, Rundgang und Teilen fehlen,
und ein Tipp auf einen gesammelten fernen Ballon zeigt die Vorschau statt der
Akte (`fact_collect_decision.dart`, der gesammelte Zustand fehlt dort mit
Absicht). Die Anreißer-Regel ist deshalb heute nur zu sehen, wenn ein
ungesammelter Fakt in der Akte steht und die Ortung wegfällt oder man
weggeht. Gebaut wird sie trotzdem jetzt, damit jeder spätere Einstieg sie
schon vorfindet; Weg 2 bis 5 bringen ihre Pakete mit.

## 3. Was der Neubau daraus macht

* **Lesen oder Anreißer** hängt an derselben Regel wie die Karte:
  `decideFactTap` aus `discovery`, gerechnet im Kompositions-Adapter
  `FactRoute` (`app_routes.dart`), weil `facts` das `presentation` von
  `discovery` nicht lesen darf (Regel 8). Die Akte bekommt nur das Ergebnis
  als `FactCollectGate`. „Vor Ort“ heißt wie auf der Karte: im Radius, auch
  wenn das Sammeln gerade gesperrt ist.
* **Münzen und XP** kommen aus der Regel `discover` des Servers
  (`MapPage.collectCoinAmount` 50, `xpPerStory` 10, beide per Test an die
  Migration gebunden). Hinweise gibt es noch nicht, also nichts abzuziehen.
  Das Banner nach dem Sammeln nennt keine Zahl.
* **Gesperrt mit Grund**, wie die Karte seit P36: im Radius mit zu
  ungenauem GPS `map.teaser.gpsTooInaccurate`, zu schnell `map.tooFast`.
  Die PWA ließe hier sammeln, und der Server lehnte die Ortung ab; der
  Knopf verspräche also Münzen, die nicht kommen. Abweichung mit Absicht.
* **Sammeln in der Akte** bucht über denselben Weg wie die Karte
  (`fact_collect_booking.dart`, aus `map_page.dart` herausgezogen): lokale
  Sammlung, `collect_fact` mit der Ortung, Stand vom Server.
* **„Hinlaufen“** schließt die Akte und führt zurück auf die Karte. Das
  Zentrieren auf den Fakt (`fact-focus`) fehlt: die Karte hat dafür noch
  keine Absicht von außen. Kommt mit dem ersten fernen Einstieg (Abschnitt 2).
* **Bild**: `Image.network` wie bisher (`cached_network_image` ist keine
  Abhängigkeit), jetzt mit sichtbarem Ladezustand und Fehlerzustand, beide
  zeigen den Verlauf. Die Bildzeile folgt `70314b3`.
* **Vorlesen-Knopf** ist sichtbar und aktiv. Der Sprachweg steht seit
  Schritt 25 (`factSpeechProvider`), P39 verbessert nur Stimme und Sprache;
  ein versteckter Knopf nähme Blinden die Akte, für die der Audio-Modus
  gebaut ist. Der Anreißer liest nur Titel und ersten Absatz.
* **Nicht in P38:** Teilen, Merken, Herz, Kommentare, Lightbox,
  Damals/Heute, Rundgang-Abzeichen, das Reveal nach dem Sammeln in der Akte
  (der Münzflug der Karte deckt den einzigen heutigen Weg ab), der Hinweis
  „Nur auf Deutsch verfügbar“ samt `lang=de` und „Akte erst nach dem
  Stadt-Intro“ aus der Delta-Zeile.

## 4. Befunde

* **Das Bild kommt heute nie an.** `public.facts` hat keine Bildspalte
  (`20261216090000_fact_text_hook.sql:26-43`); Bilder liegen in
  `app.fact_media` und `app.media_assets` mit Speicherpfad statt Adresse.
  Der Mapper liest `hint_media`, das es im Vertrag nicht gibt. Frage D4.
* **Die PWA-Akte sammelt ohne Genauigkeits- und Tempoprüfung**
  (`sf:285`), die Karte sperrt das Tempo (`screen-map.jsx:4882-4886`). Zwei
  Regeln für dieselbe Handlung; der Neubau hat eine.
* **Gäste**: der Knopf verspricht „+50 Coins · +10 XP“, gebucht wird für
  Gäste nichts (Frage J14, hängt an J1).
