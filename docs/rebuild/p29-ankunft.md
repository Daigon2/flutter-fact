# P29 Ankunftsregeln: PWA-Stand

Gelesen am 16.12.2026 im Lese-Repo, `02_Frontend/app/screen-map.jsx` (kurz
`sm`) am Stand `e24d67d`, sofern nicht anders angegeben. Die Regeln kamen
mit `d555f66` (17.10.2026, „Auto-Open mit Guards (sichtbar, keine Hunt,
Schritttempo)“) und `68566b7` (25.10.2026, „Fakten poppen nur beim Ankommen
auf, nicht beim App-Start und nicht als Kette am selben Fleck“).

## Was „Aufpoppen“ ist

`scanAutoOpenRef.current` (`sm:2362-2391`) sucht den nächsten offenen Fakt
in höchstens **18 m** (`d <= 18`, `sm:2382-2383`) und ruft `triggerCollect`
(`sm:4870-4922`). Das ist eine **Buchung** mit Münzflug, das Blatt folgt
1400 ms später (E-68, `fact_auto_collect.dart`). Der Scan läuft bei jeder
angenommenen Ortung (`sm:3990`) und 600 ms nach dem Schließen eines Blatts
(`sm:2445-2453`).

## Die Sperren, in der Reihenfolge der Quelle (`sm:2363-2369`)

| Regel | Quelle | Wirkung |
|---|---|---|
| keine Ortung | `if (!pos) return` | nichts |
| **nur wenn sichtbar** | `if (!isVisibleRef.current) return` | `isVisible = isMapView`, also Route `map`, `map-fact` oder `fact` (`app.jsx:1564`, `:1577`). Im Hintergrund kommt gar keine Ortung, `sm:4138-4139` stoppt `watchPosition` bei `document.hidden`. |
| Blatt offen | `factSheetOpenRef.current` | nichts |
| Sammel-Animation | `collectAnim` | nichts |
| **ohne laufende Jagd** | `if (activeHuntRef.current) return` | Stationen laufen über das Rätsel, nicht über das Aufpoppen. |
| Tour-Panel offen | `tourRätselFact \|\| hintPanelFact` | im Neubau noch ohne Gegenstück |
| **im Schritttempo** | `if (!mapWalkingSpeedOk()) return` | siehe unten |

Jede Sperre kehrt **vor** dem Scharfschalten zurück. Wer gesperrt ist,
schaltet also auch nicht scharf.

## Schritttempo

- `mapWalkingSpeedOk = speedRef.current == null || speedRef.current <= 2`
  (`sm:2361`). Grenze **2 m/s** (7,2 km/h), einschließend.
- Die Geschwindigkeit wird **nicht berechnet**, sie ist `coords.speed` des
  Geräts, gesetzt bei jeder angenommenen Ortung (`sm:4121-4122`); keine Zahl
  oder nicht endlich ergibt `null`. **Unbekannt heißt erlaubt** (Kommentar
  `sm:2360`: „coords.speed fehlt oft (null) → dann erlaubt“).
- Dieselbe Grenze sperrt auch das Sammeln per Tipp, dort mit dem Hinweis
  `map.tooFast` (`sm:4882-4886`, `translations.jsx:999`, `:2426`). Das ist
  nicht Teil von P29, siehe „Nicht gebaut“.

## Nicht beim App-Start (`sm:2153`, `:2386-2387`)

`autoScanArmedRef` startet `false`. Der **erste Scan, der alle Sperren
passiert**, merkt alle Fakten im 18-m-Radius in `autoOpenedRef` vor und kehrt
zurück, ohne zu sammeln. Es gibt keine Wartezeit und keine Mindeststrecke;
entscheidend ist allein „erster durchgelassener Scan“. Wer beim Start neben
einem Fakt steht, sieht nur die Karte unten („Du bist da“).

## Keine Kette am selben Fleck (`sm:2389`)

Beim Aufpoppen kommen **alle** Fakten im Radius in `autoOpenedRef`, nicht nur
der gesammelte. Der Rescan nach dem Schließen (600 ms) findet sie deshalb
nicht mehr.

**Wie weit muss man sich bewegen? Gar nicht, es hilft nichts.**
`autoOpenedRef` lebt so lange wie `MapScreen` und wird nie geleert
(`sm:2152`, einzige Schreibstellen `:2387`, `:2389`). Ein so vorgemerkter
Fakt springt in dieser Sitzung nie mehr von selbst auf, auch wenn man weggeht
und wiederkommt. Antippen sammelt ihn weiterhin. Keine Zeitregel.
**Der Neubau weicht hier ab**, siehe „Wiederkommen ist wieder ein Ankommen“.

## Was der Neubau dazu tun muss

- **Scharfschalten erst mit geladenen Fakten.** In der PWA ist
  `window.FACTS` gebündelt (`data.jsx:2981`) und beim ersten Fix da. Hier ist
  die Überlagerung ein `FutureProvider`; schaltete der erste Fix ohne Fakten
  scharf, würde der zweite Fix am selben Fleck aufpoppen, also doch beim
  Start. Kein Defekt der Quelle, eine Folge der anderen Ladeart.
- **Die Genauigkeitsgrenze E2 (30 m) ist eine Sperre wie die anderen** und
  steht vor dem Scharfschalten. Sonst schaltete ein ungenauer Fix scharf, aus
  dessen falscher Lage der Fakt nebenan „außer Reichweite“ schien, und der
  erste genaue Fix daneben poppte auf.
- **Sichtbar heißt hier zwei Dinge:** der Karten-Zweig ist der aktive Reiter
  (`TickerMode`, wie in `map_page.dart`) und die App ist im Vordergrund. Die
  PWA bekommt das zweite über das Abschalten der Ortung; `geolocator` liefert
  unter Android auch im Hintergrund weiter, solange der Prozess lebt.
- **Geschwindigkeit des Geräts statt Differenz zweier Fixe.** `geolocator`
  meldet `speed` mit `hasSpeed`; iOS gibt ohne gültigen Wert gar keinen
  (`LocationMapper.m:38`), Android ohne `hasSpeed()` einen Platzhalter 0,0.
  Ohne Wert, negativ oder nicht endlich wird `null`, also erlaubt. Eine
  Differenz zweier Fixe wäre bei 5 m GPS-Rauschen je Sekunde oft über 2 m/s
  im Stehen.

## Gebaut

- Regel: `lib/features/discovery/domain/fact_arrival.dart`, Tests in
  `test/features/discovery/domain/fact_arrival_test.dart`.
- Verdrahtung: `fact_collect_overlay.dart` (`_scanForAutomaticCollect`),
  Widget-Tests in der Gruppe „Ankunftsregeln (P29)“ von
  `fact_collect_overlay_test.dart`.
- Geschwindigkeit: `DevicePosition.speedInMetersPerSecond`, gesetzt in
  `devicePositionOf`.

## Nicht gebaut

- Die Tempo-Sperre beim **Tipp** mit `map.tooFast`. **Seit P36 gebaut**,
  als Zeile der Fakten-Karte statt als Toast unter der Münzpille, siehe
  `docs/rebuild/p36-gps.md`.
- Die Tour-Sperre: es gibt noch kein Tour-Panel.

## Wiederkommen ist wieder ein Ankommen (J9, P47)

Am 16.12.2026 entschieden und gebaut, Abweichung von der PWA. Die Vormerkung
fällt, sobald man mehr als **28 m** entfernt ist (18 m Radius und 10 m Abstand,
`factArrivalReleaseMarginInMeters`). Genau 28 m zählt noch als nah. Wer am Rand
zwischen 17 und 28 m hin und her springt, weil das GPS zittert, löst nichts aus.

- **Weggehen zählt auch, während nichts aufspringen darf**: im Bus, in einer Jagd,
  mit offenem Reisebuch. `FactArrivals.release` läuft deshalb auch bei einer Sperre.
- **Ein ungenauer Fix (über 30 m) ist kein Weggehen**, sonst gäbe ein Ausreißer den
  Fakt frei, neben dem man steht.
- Fehlt ein Fakt in der Überlagerung, bleibt er vorgemerkt.

Grenze: Im Hintergrund kommt keine Ortung. Wer mit gesperrtem Handy weggeht und
am selben Fleck wieder aufschließt, war für die App nie weg.
