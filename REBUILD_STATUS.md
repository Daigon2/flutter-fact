# Neubau-Status

> **Seit dem 15.12.2026 ist dies das Nachschlagewerk, nicht mehr der Plan.**
> Die Übersicht der 50 Schritte (Status, Server-Schnittstelle, Besitzer) steht
> in `docs/rebuild/steps.md`, die Arbeitsreihenfolge in
> `docs/rebuild/queue.md`, offene Fragen in `docs/rebuild/fragen.md`, die
> Entscheidungen vom 15.12.2026 in `docs/decisions/open-decisions.md`.
>
> **Alles hier über das Datenbankschema vom 03.09.2026 ist Geschichte:** die
> acht Migrationen, ADR-010, `supabase/tests/zusicherungen.sql` als „Gate 5c",
> `reward_ledger` und die Übergabe in `docs/handover/dairen-schema-2026-09-03.md`.
> Gültig ist Dairens Schema in `supabase/migrations/` (zwölf Migrationen, live
> seit 21.–23.10.2026, erweitert 09.–12.12.2026) nach ADR-011, geprüft durch
> den Job `schema` in `.github/workflows/gates.yml` (Gate 5, 5b, 5c mit pgTAP).
> Die Befunde E-xx über das **alte** PWA-Backend bleiben als Beschreibung des
> alten Projekts richtig.

Fortschritt des Flutter-Neubaus. Diese Datei ist die dauerhafte Quelle, nicht der
Gesprächsverlauf. Wer nach einem Kontextverlust weiterarbeitet, liest zuerst hier.

**Reihenfolge und Inhalt der 50 Schritte** stehen in `08_Flutter/REBUILD_PLAN.md`
im Lese-Repo, die Anforderungen pro Screen in
`06_Planung/specs/2026-07-23-flutter-rebuild-parity-spec.md`. Beide sind dort
nicht in Git eingecheckt und existieren nur lokal.

**Achtung:** Der REBUILD_PLAN gibt die Reihenfolge vor, nicht die Architektur.
Sein Grundprinzip 4 nennt `provider` und ein globales `AppState`. Das widerspricht
ADR-003 und ADR-005 und gilt hier nicht. Die nachgewiesenen Sachfehler des
Plans und der Parity-Spec stehen unten unter „Korrekturen an den
Quelldokumenten". Es sind inzwischen zwölf, und **auch Kommentare in der PWA
selbst** sind darunter.

> **Zu den Datumsangaben, und das betrifft fast alles unterhalb.** Diese
> Arbeitssitzung lief über **drei** Kalendertage, und das Protokoll kennt nur
> einen. Fast jeder Eintrag seit dem Fragenblock an Dairen trägt „31.08.2026",
> auch wenn er am 1. oder 2. September entstanden ist; die Wörter „am selben
> Tag" sind entsprechend oft falsch. Gemessen an den Commit-Zeitstempeln:
> `574c305` und alles davor liegt am **31.08.2026** (bis 22:58), `e1dd722` bis
> `6f955a8` am **01.09.2026** (14:53 bis 23:29), `add0394` bis `d559abe` am
> **02.09.2026** (00:17 bis 03:58).
>
> **Ein Rundumschlag wäre schlimmer als der Fehler.** Von den 65 falsch
> datierten Zeilen verweisen einige zu Recht auf den 31.08., etwa auf Dairens
> Antworten oder auf die Backend-Aufnahme. Wer eine einzelne Angabe braucht,
> holt sie mit `git log --format="%h %ad %s" --date=format:"%Y-%m-%d"` und
> setzt **diese eine** richtig. Die Überschriften der Protokolleinträge vom
> 2. September sind bereits nachgezogen.


## Legende

`[x]` fertig und verifiziert · `[~]` in Arbeit · `[ ]` offen · `[!]` blockiert
durch eine offene Entscheidung

## Phase 0, Fundament

- [x] **1. Projekt-Gerüst.** `flutter create` mit Android und iOS, Store-IDs aus
  dem alten Port übernommen (`de.factapp.fact_app`, `de.factapp.factApp`), damit
  der Neubau im Store dieselbe App bleibt. Seit P81 (22.12.2026) überall
  `com.factguide.app` (J71, E-228). Feature-Ordner nach Domain-Map,
  Ownership in `lib/features/README.md`.
- [x] **2. Pakete festgenagelt.** Abweichungen von der Planliste siehe
  „Paket-Abweichungen" unten.
- [x] **3. Design-Tokens.** `lib/app/theme/`, Werte aus `styles.css`, per Test
  festgenagelt. Schriftgrößen und Schatten bewusst nicht global, siehe
  „Bewusste Auslassungen".
- [x] **4. i18n-Fundament.** Generiert aus `translations.jsx` und
  `audio-strings.jsx`, kein ARB und kein `gen_l10n`, weil die punktierten
  PWA-Schlüssel sonst verloren gehen. **716 Schlüssel je Sprache**, DE und EN
  deckungsgleich. Generator unter `tool/generate_i18n.dart` mit `--check` für
  Drift-Erkennung. 47 Tests.
- [x] **5. Datenmodell und Supabase-Client.** Defensives `Fact`-Mapping. Fünf
  bekannte Cast-Fallen, siehe „Datenvertrag". (Das Kästchen stand bis zum
  27.08.2026 fälschlich auf offen, obwohl der Schritt laut Protokoll in
  `HANDOFF.md` und laut `test/features/facts/` fertig war.)
- [x] **6. App-Shell.** Typisierte Routen über `go_router_builder`, vier Tabs
  aus `chrome.jsx:55-60` belegt, `StatefulShellRoute` für unabhängige Stapel,
  schwebende Tab-Leiste mit den Werten der Quelle, reservierter
  Mini-Player-Platz, Supabase im Start verdrahtet. Der Scroll-Freiraum kommt
  über `Scaffold(extendBody: true)`, sodass keine Seite ihn selbst kennen muss.
  Fehlt die Supabase-Konfiguration, startet ein Fehlerbildschirm mit dem
  nötigen Befehl statt eines stillen Absturzes.
  Nicht nachgebaut: der Inset-Anteil des Leisten-Schattens (`BoxShadow` kann
  das nicht) und der Challenge-Punkt, weil dessen Sitzungszustand
  (`window.__huntActive`) im Neubau noch nicht existiert. Maße für beides im
  Code dokumentiert.

## Phase 1, Auth und Onboarding

- [x] **7. Startbildschirm.** `/splash` außerhalb der Shell, Weiche als reine
  Funktion in `lib/app/routing/route_guards.dart`, `FirstLaunchStore` in
  `lib/features/identity/domain/`. **Kein Ladebildschirm und kein Timer**: der
  zeitgesteuerte Boot-Splash der PWA ist seit Commit `83be52f` (06.06.2026)
  entfernt, die Zahlen 1200 ms und 15000 ms in den Vorlagen gehören zu totem
  Code. Drei gleichrangige Ausgänge, darunter der Gastmodus „Ohne Konto
  erkunden", der in beiden Vorlagen fehlt.
  Bewusste Abweichungen, jede im Code begründet: die Erstlauf-Merkung wird
  **nur** auf dem Gast-Weg gesetzt, nicht wie in `app.jsx:477` bei jeder
  Navigation (dort sieht man den Startbildschirm nach einem abgebrochenen
  Signup nie wieder); Überlauf über `IntrinsicHeight` statt Abschneiden, weil
  Flutter sonst einen Overflow-Fehler zeigt; `MediaQuery.disableAnimations`
  schaltet beide Animationen ab, was gleichzeitig Systemeinstellung und
  Testbarkeit erfüllt.
  **`onboarding.quote` ist ein toter Schlüssel:** er existiert, wird in der PWA
  nirgends benutzt und weicht im Text ab (»…« statt „…", plus „(vermutlich)").
  Für das sichtbare Goethe-Zitat gibt es also keinen Schlüssel, und Invariante 4
  („kein Text hartcodieren") hat hier keine Quelle.
  **Die Safe Area liegt andersherum als angenommen:** `index.html:101-107` setzt
  `env(safe-area-inset-*)` als `padding` an den **`body`**, die PWA rückt also
  den ganzen Bildschirm samt Verlauf und Pins ein. Eine `SafeArea` nur um die
  Inhaltsspalte hätte die Wortmarke richtig und die fünf Pins um die Notch-Höhe
  zu hoch gesetzt.
  Offen: der Startbildschirm deckt nur die erste Hälfte von `app.jsx:69` ab.
  Die zweite (`&& !Storage.getUser()`, also „angemeldet heißt kein Splash")
  braucht die Sitzung und gehört in Schritt 9 in die Weiche, nicht in den
  Speicher.
- [x] **8. Audio-Aktivierungsdialog.** `showDialog` mit
  `barrierDismissible: false`, weil die Quelle kein Schließen durch Tippen auf
  den Hintergrund kennt. `AudioModeStore` in `lib/features/settings/domain/`,
  denn die Audio-Präferenz gehört `settings`, während der auslösende Knopf
  `identity` gehört; verdrahtet über den von Regel 10 vorgesehenen
  App-Kompositions-Adapter in `SplashRoute.build`.
  **Die Präferenz bewirkt noch nichts**, weil es keine Wiedergabe gibt. Nicht
  gebaut und jeweils dokumentiert: iOS-DeviceMotion-Berechtigung, gesprochene
  Hilfe (Schritt 25, E-15), `fact_audio_help_shown`.
  Der Lautstärke-Hinweis der Quelle **entfällt**, siehe E-28: sein i18n-
  Schlüssel existiert in der PWA nicht, sie zeigt dem Nutzer den rohen
  Schlüsselnamen.
  Bewusste Abweichung: die beiden Knöpfe bekommen Nunito statt der
  Browser-Standardschrift, in der die PWA sie unbeabsichtigt rendert. Ein
  `<button>` erbt `font-family` nicht, und `styles.css` holt das nur für
  `.tab-pill button` nach, während jeder andere Knopf der App Nunito
  ausdrücklich setzt. Folge, die dazugehört: Arial kennt kein Gewicht 900, in
  der PWA sehen beide Knöpfe gleich fett aus, hier nicht.
  **Mit echten Schriften fielen zwei echte Überläufe aus Schritt 7 auf**, beide
  bei doppelter Systemschrift und damit innerhalb von Androids Maximum: die
  Wortmarke um 65 Pixel und die Sprachzeile um 3,8 Pixel. Die Wortmarke skaliert
  jetzt bewusst nicht mit, weil CSS-`px` der Betriebssystem-Textgröße nicht
  folgt und eine feste Kachel neben einem mitwachsenden Schriftzug ein halb
  skaliertes Logo wäre; der Kopfhörer-Knopf ist auf 115 Pixel gedeckelt. Ein
  `LayoutBuilder` wäre dort der
  naheliegende Weg und ist unmöglich: die Inhaltsspalte liegt in einem
  `IntrinsicHeight`, und der bricht mit `LayoutBuilder does not support
  returning intrinsic dimensions`.
- [x] **9. Anmeldung.** Vertrag in `identity/domain/repositories/`, damit Regel
  13 greift, Supabase-Anbindung in `data/`, Zugang über einen auf den Vertrag
  typisierten Provider mit untätigem Standard plus Override in `bootstrap.dart`.
  Direkt geht es nicht: `presentation` darf `data` nicht importieren. Der
  Standard fällt zur sicheren Seite aus und kann keinen angemeldeten Nutzer
  erfinden; `flutter test` läuft weiter ohne `--dart-define`.
  Fehlerübersetzung in drei Stationen: Vendor-Ausnahme in der Datenquelle,
  `AuthFailure` ohne Text und ohne Backend-Meldung in der Domäne, i18n-Zuordnung
  in `presentation/formatting/`. `AuthException.code` ist brauchbar, die
  Aufzählung `ErrorCode` kennt aber `invalid_credentials` nicht, deshalb bleibt
  der Teilstring-Vergleich als Rückfallebene an genau einer Stelle.
  Die Weiche erfüllt jetzt **beide** Hälften von `app.jsx:69`: ein angemeldeter
  Nutzer sieht keinen Startbildschirm.
  Bewusste Abweichungen: im Fehler-Restfall generischer Text statt der rohen
  englischen Supabase-Meldung (`cross-cutting-concerns.md` verbietet
  Backend-Details); kein Beitrittsdatum, weil die Quelle dort bei jeder
  Anmeldung das heutige Datum schreibt; „Angemeldet bleiben" ist gebaut, aber
  wirkungslos, genau wie in der Quelle, siehe E-33.
  **Passwort-Reset entfällt**, siehe E-34.
  Zwei Verdrahtungsfallen, beide mit Wegwerf-Proben belegt: Regel 7 meldet in
  `presentation` **jeden** Konstruktoraufruf einer Klasse, deren Name auf
  `Repository`, `DataSource` oder `Client` endet, ein `const
  UnavailableAuthRepository()` im Provider wäre also ein Verstoß (gelöst über
  einen kleingeschriebenen `const`-Wert im Vertrag; die drei bestehenden
  Store-Provider überleben die Prüfung nur, weil ihre Klassen auf `Store`
  enden). Und `Override` aus `flutter_riverpod 3.4.2` ist **nicht exportiert**,
  eine Funktion `List<Override> productionOverrides()` ist nicht schreibbar,
  deshalb gibt die benannte, testbare Funktion die `ProviderScope` selbst zurück.
  **Überholt durch P19 (18.12.2026):** nur `flutter_riverpod.dart` exportiert
  den Typ nicht, `package:flutter_riverpod/misc.dart` schon. Seitdem gibt es
  `productionOverrides`, siehe `docs/rebuild/p19-overrides.md`.
  **Aus der Review vom 28.08.2026** (47 Mutationen, 13 überlebend, kein
  blockierender Fund): der eine echte Defekt waren die Fremdanmeldungs-Knöpfe,
  die auf Flutters Standard `center` standen, während CSS auf
  `align-items: stretch` steht. `CrossAxisAlignment.stretch` allein wirft, weil
  beide Bildschirme die Zeile in ein `SingleChildScrollView` stellen und die Höhe
  dort unbeschränkt ist (`BoxConstraints forces an infinite height`); es braucht
  ein `IntrinsicHeight` darum. Ehrlich mitgeschrieben: **tragend ist das
  `IntrinsicHeight`, nicht das `stretch`**, weil der `Container` seinen Inhalt
  ohnehin zentriert, wer nur `stretch` entfernt, bricht heute nichts.
- [x] **10. Registrierung.** Username-Feld mit fünf Statuszuständen und
  entprellter Prüfung über `check_username`, Passwort-Stärkeanzeige, Stadt-Picker
  mit Suche und Username-Vorschlag, Einwilligung, Fortschrittsleiste (statisch,
  die Quelle hat nur einen Schritt). Nutzt die geteilten Bausteine aus Schritt 9.
  Drei Defekte der Quelle bewusst **nicht** übernommen: der Wettlauf der
  Username-Prüfung (die Quelle bricht den geplanten Check erst nach dem `return`
  ab, ein älterer Check setzt danach „frei", obwohl das Feld ungültig ist), das
  rote Kreuz am geleerten Feld, und das Verschlucken des Fehlers beim Schreiben
  des Usernames. Der Bestätigungshinweis bei unbestätigter E-Mail steht in einer
  positiven Box, nicht wie in der Quelle in der roten Fehlerbox.
  Gemeldet, nicht gelöst: die AGB-Zustimmung wird nirgends übertragen, es gibt
  also keinen Nachweis; der Client schreibt direkt in `profiles`, dieselbe Klasse
  wie E-24; `raw_user_meta_data` ist frei beschreibbar und trägt trotzdem `name`
  und `hometown`; und `check_username` vergleicht case-insensitiv, während der
  Eindeutigkeitsindex case-sensitiv ist.
- [x] **11. Tutorial-Overlay.** Neun Schritte unter `lib/app/onboarding/`
  (E-26), aufgehängt über `AppShellRoute.builder` um `AppShell`, ohne eigene
  Route: das Overlay hängt über der ganzen Shell, ein Tipp auf einen fremden
  Tab-Knopf schaltet den Schritt weiter statt den Zweig zu wechseln.
  Anker-Registry in `lib/core/anchors/` (E-27), Mechanismus dort, Kennungen bei
  der besitzenden Oberfläche (`ShellTab.anchorId`, `DiscoveryAnchors`).
  Vier Schritte sind heute voll baubar (1, 5, 7, 9), fünf degradieren
  paritätstreu ohne Pfeil und Ring, weil ihre Anker auf dem Kartenbildschirm
  liegen und der noch ein Platzhalter ist (Korrektur 13).
  `fact_tour_shown` in `lib/app/onboarding/tour_store.dart`, nach dem
  Speichermuster von `language_preference_store.dart`, unabhängig von
  `fact_has_launched` und **nicht** in `route_guards.dart`.
  Zwei goldene Meta-Zeilen der Hero-Schritte als E-39-Ergänzung nachgetragen
  (`tour.step1.meta`, `tour.step9.meta`), wortwörtlich aus der Quelle.
  Zwei Funde einer unabhängigen Review behoben: `OnboardingHost` hätte mit der
  naheliegenden `if (shown) return child;`-Fassung beim Tourende die ganze
  Shell samt aller vier Navigationsstapel neu aufgebaut; `TourBubble` schnitt
  Text bei großer Systemschrift lautlos ab, weil `Stack` clippt statt einen
  Überlauf zu melden.
  Bemerkt wurde der erste Fund nicht in einem Layout-Test, sondern über ein
  `assert` der Anker-Registry: die neue Tab-Leiste meldete ihre Anker an, bevor
  die alte entsorgt war, und die Registry sagt das laut. Ein
  Sicherheitsmechanismus aus Block 1 hat damit einen Fehler in Block 2 gefangen,
  für den kein Test dieser Art vorgesehen war.
  Der Sichtbarkeitslauf der Registry erkennt einen Anker in einem inaktiven
  Shell-Zweig zuverlässig, obwohl `IndexedStack` allein das nicht verrät; nur
  das zusätzliche `Offstage` von `go_router` tut es.
  **605 → 761 Tests an diesem Tag**, in sechs geprüften Blöcken: E-38, zehn
  Review-Lücken aus Schritt 9/10, die Anker-Registry, die i18n-Ergänzung, das
  Overlay, zwei weitere Review-Funde.

## Phase 2, Map-Kern

**Die Strukturfrage vor Schritt 12 ist am 28.08.2026 entschieden**, siehe unten
unter „Offene Entscheidungen". Der Karten-Host entsteht unter `lib/map/`, die
Bewachung dazu steht seit demselben Tag im Prüfskript.

**Das Fundament steht seit der Nacht zum 29.08.2026**, gebaut vor Schritt 12,
weil der Kameravertrag entscheidet, was der Host danach kostet. Fünf reine
Domänenverträge unter `lib/map/domain/`, 149 Tests:

| Datei | Was darin steht |
|---|---|
| `map_position.dart` | Wertobjekt Breite/Länge plus Haversine. Erdradius `6371000` aus `screen-map.jsx:297`, nicht der Lehrbuchwert. |
| `map_camera.dart` | `MapCameraView` (Ist-Zustand), `MapCameraChange` (`null` heißt unverändert), `MapCameraMotion` (animiert oder sofort, als Typ und nicht über `Duration.zero`). |
| `map_camera_intent.dart` | Versiegelt: Befehl (Rang 1), Einmal-Absicht (Rang 3), Dauerabsicht (Rang 4), je mit Herkunft. |
| `map_camera_gate.dart` | Die reine Entscheidung samt Schwellwerten, plus die Einrast-Regel. Keine Uhr, kein Zustand. |
| `map_host.dart` | `abstract interface class`, die veröffentlichte Fassade. |

**Bewusst nicht gebaut:** Überlagerung und Projektion. Ob es überhaupt eine
Projektion braucht, hängt daran, ob Cluster und Marker SDK-Layer werden oder
Flutter-Widgets über der Karte, und das fällt in Schritt 15 bis 18. Der
Auslöser für `MapProjection` ist der erste geografisch verankerte
**Flutter**-Aufbau, also Avatar (18) und Münz-Animation (17), nicht Cluster.

**Ebenfalls nicht gebaut, mit benanntem Auslöser:** die Rücknahme einer
Dauerabsicht. Die Quelle hat dafür heute keinen Aufrufer, der einzige echte
Abschaltfall ist das Einrasten der Blickrichtung, und das ist Zustand am Gate.
Gebraucht wird sie beim ersten Feature, das eine Dauerabsicht beendet, also
beim Tourende in Phase 6.

**Vorrangregel 2 hat zwei Eingänge, weil es zwei verschiedene Dinge sind.** Der
erste Entwurf reduzierte „direkte Manipulation schlägt Automatik" auf einen
Zeitpunkt, also eine Karenzzeit nach der letzten Nutzerbewegung, mit dem
Argument, ein Zeitpunkt könne beide Lesarten ausdrücken und ein `bool` nur eine.
Für das GPS-Folgen stimmt das (`screen-map.jsx:2668` prüft wirklich nur
`!isEasing()`), für die zweite Dauerabsicht ist es **falsch**: `:2837` prüft
zusätzlich `!userInteracting`, gesetzt ab `touchstart`, also **bevor** sich die
Kamera überhaupt bewegt hat. Ein Fenster nach der Bewegung sperrt am Anfang zu
spät und am Ende zu lange. Schlimmer als die Lücke war, dass der Code die
Verkürzung als quellentreu dokumentierte.

**Zwei Belege aus dem Testbau des Fundaments.** `MapCameraChange` durfte zwei
seiner vier Felder aus der Gleichheit fallen lassen, ohne dass ein Test anschlug;
sein Zwilling `MapCameraView` hatte den Test, er nicht. Und der erste Prüfwert
für die Haversine-Strecke war **in der Richtung** falsch geraten: ein Längengrad
auf 60° Breite ist als Großkreisstrecke nicht länger als der halbe
Meridiangrad, sondern 0,53 Meter kürzer, weil die kürzeste Linie polwärts
ausweicht. Dass der Test fiel, belegt, dass er gegen eine unabhängige Herleitung
prüft und nicht gegen die Implementierung.

### Was `maplibre_gl 0.26.2` nicht kann

Alles am Pub-Cache gemessen, nichts davon steht in der Paketdoku, und jede Zeile
prägt entweder den Host, die Überlagerung oder den Stil. Diese Tabelle ist die
Sammelstelle: was hier fehlt, ist auch nicht anderswo dokumentiert.

| Lücke | Fundstelle | Folge für den Neubau |
|---|---|---|
| **Kein `isEasing()`** | null Treffer im ganzen Paket | Vorrangregel 3 hängt genau daran. Der Host führt seinen Animationszustand selbst. |
| **`isCameraMoving` ist kein Ersatz, sondern eine Falle** | gesetzt über `onCameraMoveStartedPlatform`, `lib/src/controller.dart:185` | Gilt für **jede** Bewegung, auch fürs Ziehen mit dem Finger, während `isEasing` nur programmgesteuerte Animation meint. |
| **Kein `stop()`, kein `cancel()`** am Controller | — | Vorrangregel 1 heißt „bricht alles ab"; der harte Reset kann nur überschreiben. |
| **`animateCamera` liefert auf iOS immer sofort `null`**, auf Android echte Werte über einen Listener | `controller.dart:416`, eigene Doku; gilt genauso für `moveCamera` | Taugt nicht zum Abwarten. `if (await animateCamera(...) != true)` wäre auf Android richtig und auf iOS fatal: der Host löschte seinen Animationszustand nie mehr und unterdrückte danach jede Dauerabsicht. Regel: `true` und `false` löschen, `null` heißt „keine Auskunft" und lässt stehen. Ein Animationszustand mit Start und **ohne** geplantes Ende gilt sonst als „läuft ewig" und friert jede Dauerabsicht dauerhaft ein. |
| **Keine Bewegungsursache im Rückruf** | `OnCameraMoveCallback = void Function(CameraPosition)`, ohne Ursache, ohne `isGesture`; `onCameraMoveStarted` gibt es als Widget-Rückruf nicht | „Der Nutzer hat angefasst" ist nur als **unerklärte Kamerabewegung** erkennbar. |
| **Kein `setPaintProperty`, kein `setLayoutProperty`** | vorhanden ist nur `setLayerProperties`, das laut eigener Doku unbelegte Eigenschaften auf den Standard zurücksetzt | Der Stil wird **gebacken** statt zur Laufzeit umgefärbt, erzwungen und nicht gewählt. Die PWA ändert je Layer genau eine Eigenschaft und lässt den Rest stehen; nachbauen hieße, für jeden der **111 Layer** den vollständigen Eigenschaftssatz zurückzulesen und über den Plattformkanal zurückzuschieben. |
| **Kein `setPadding`, aber `updateContentInsets` leistet dasselbe** | `updateContentInsets(EdgeInsets, [bool animated])`, `controller.dart:958-962`; Android macht daraus `CameraUpdateFactory.paddingTo` **mit** `density`-Skalierung (`MapLibreMapController.java:867-875`), iOS `mapView.setContentInset` (`MapLibreMapController.swift:311-323`) | `screen-map.jsx:1694` setzt `map.setPadding({ top: 320 })` und schiebt den wirksamen Kartenmittelpunkt um 320 Pixel nach unten, damit die Figur im unteren Drittel steht. Das ist nachbaubar, und die eigene Doku der Methode beschreibt genau diese Wirkung: „if the only the top edge is inset, the map center is effectively shifted downward" (`controller.dart:950-954`). `setCameraBounds` ist dagegen **nicht** das Gesuchte, sie grenzt den erlaubten Ausschnitt ein und sperrt damit das Schieben ein, statt die Kamera zu versetzen. Wo Nutzermarker und Avatar landen, bleibt Entscheidung der Schritte 15 bis 18, aber **nicht mehr wegen einer Paketlücke**. |
| **`maxPitch` und `minPitch` haben kein Gegenstück** | `screen-map.jsx:1677-1678` | Das SDK klemmt die Neigung zoomabhängig und still. Folgenlos, solange die Auto-Neigung bei 58 endet. `dragRotate: false` (`:1681`) ist auf dem Gerät gegenstandslos, es betrifft nur die Maus. |
| **Kein `getClusterExpansionZoom`** | null Treffer im ganzen Paket, ebenso `getClusterChildren` und `getClusterLeaves` | Die PWA rechnet damit die Zoomstufe, ab der genau dieser Cluster zerfällt (`screen-map.jsx:2447-2451`). Das ist die einzige Stelle, an der die Überlagerung in den **fertigen** Kameravertrag hineingreift, siehe D-12. |
| **`addGeoJsonSource` kann nicht clustern** | reicht auf Android nur `withSynchronousUpdate` durch, `MapLibreMapController.java:448` | Die Methode, deren Name genau das verspricht, hat keinen Cluster-Schalter; eine so angelegte Quelle clustert **nie**, ohne Fehlermeldung. Tragend ist `addSource` mit `GeojsonSourceProperties`, das `cluster`, `clusterRadius` und `clusterMaxZoom` führt, umgesetzt in `SourcePropertyConverter` auf beiden Plattformen. Dieselbe Sorte Falle wie `PLAIN_MAP_LOOK`: der naheliegende Name liefert das Falsche, und wer den Fehler beim Layer sucht, sucht Stunden. |
| **Der Antipp-Rückruf liefert keine `properties`**, nur die Top-Level-`id` | Android schickt `layerId` und `feature.id()`, iOS `id`, `layerId` und die Positionen; Dart macht daraus blind `payload["id"].toString()` | Die Fakt-Kennung muss die **Top-Level-`id`** des GeoJSON-Merkmals sein. Die PWA legt sie nach `properties.id` (`screen-map.jsx:1896`); wer das GeoJSON eins zu eins übernimmt, bekommt beim Antippen die Zeichenkette `"null"`, ohne Ausnahme und ohne Warnung. `promoteId` rettet das nicht, es wirkt laut eigener Doku nur im Web und wird vom Android-Konverter gar nicht gelesen. **Kein Test in diesem Repository kann das finden**, weil ohne Plattformkanal kein Controller entsteht; es fällt am Gerät auf, und dort als „beim Tippen passiert nichts". |

**Teilweise doch möglich, entgegen einem eigenen Kommentar:**
`setGeoJsonFeature` aktualisiert einzelne Punkte sehr wohl. Der Kommentar dazu
schloss aus `:451`, das gehe mit diesem Paketstand nicht; `:451` ist eine
Leerzeile, der Eintrag steht auf `:450` und ein zweiter auf `:477`, in genau der
Methode, die bei jeder Aktualisierung läuft. Richtig ist nur „vor dem ersten
`setGeoJsonSource` nicht".

**Zweite Korrektur an dieser Tabelle, 31.08.2026: das Kamera-Padding gibt es
doch.** Die Zeile hieß „Kein dauerhaftes Kamera-Padding, `setPadding` fehlt" und
zog daraus, dass die 320 Pixel der Quelle nicht nachbaubar seien und die
Schritte 15 bis 18 deshalb entscheiden müssten, wo Nutzermarker und Avatar
landen. Beides stimmte nicht: `updateContentInsets` steht im Dart-Controller
(`controller.dart:958-962`) und wird auf **beiden** Plattformen umgesetzt,
Android über `CameraUpdateFactory.paddingTo` (`MapLibreMapController.java:867-875`),
iOS über `mapView.setContentInset` (`MapLibreMapController.swift:311-323`).

**Warum die Suche daran vorbeiging, und das ist das Lehrreiche:** gesucht wurde
nach dem Namen der **Quelle**, `setPadding`. Das Paket nennt dieselbe Sache
`updateContentInsets`, nach der iOS-Vokabel `contentInset`. „Null Treffer im
ganzen Paket" ist damit eine Aussage über den gesuchten Namen und keine über
die Fähigkeit. Dieselbe Falle wie bei `addGeoJsonSource`, nur umgekehrt: dort
verspricht der naheliegende Name etwas, das er nicht kann, hier kann etwas mehr,
als sein Name vermuten lässt.

**Was daran noch nicht gemessen ist**, und das gehört dazu: alles oben ist am
Quelltext des Plugins gelesen, nicht am Gerät. Ungeprüft bleibt, ob ein
gesetztes Inset die Projektion (`toScreenLocation`) mitverschiebt, und die
Einheit ist auf Android **nicht** dieselbe wie bei der Projektion:
`updateContentInsets` skaliert mit `density` (`Convert.java:58-61`, `:205`,
`:208-209`), `toScreenLocation` und `queryRenderedFeatures` tun das nicht
(`MapLibreMapController.java:913-925`, `:1041-1054`). Wer das Padding einbaut,
misst zuerst diese beiden Dinge, sonst wandert die Einheitenverwechslung von
Schritt 17 in die Kameramitte.

**Am 30.08.2026 gemessen: ja, `moveCamera` verwirft eine laufende
`animateCamera`** auf maplibre-native unter Android. Zwei unabhängige Signale,
Belege unter „Die vier offenen Gerätemessungen". Vorrangregel 1 trägt damit,
allerdings nur, solange der harte Reset eine **vollständige** Kamera setzt; die
Bedingung steht dort als Fund B. Für iOS fehlt die Messung weiterhin, und dort
fehlt auch das zweite Signal, weil `animateCamera` immer `null` liefert.

### Am 29.08.2026 von Janek entschieden: vier Fragen zur Karte

**1. Die Karte bekommt eine Karenzzeit** (`manualMoveGrace`, Lesart B). Wer
die Karte wegzieht, wird für N Sekunden nicht zurückgerissen. Sichtbare
Abweichung von der PWA, und sie ist begründet: dort ist die Sperre für die
Blickrichtung vorhanden, für den Mittelpunkt fehlt sie, weil `userInteracting`
im Closure des Kompass-Effekts liegt und für `applyPos` gar nicht erreichbar
ist (`screen-map.jsx:2807` gegen `:2668`). Ob das gewollt war, ist aus dem Code
nicht ablesbar. **N ist noch zu wählen**, das Gate trägt beide Lesarten bereits.

**2. Die Fakt-Ballons werden nativ gezeichnet**, mit einer ausdrücklichen
Auflage: *„aber Animation und Glühen, Drehung müssen dann später aber
kommen!!"*. Das ist eine **Zusage, keine Option.** Der native Weg ist damit
eine Vertagung und kein Verzicht, und Schritt 17 ist nicht abgeschlossen,
bevor die Ballons wieder stufenlos wachsen, sich drehen und glühen.

**Korrektur an der Einschätzung, die dieser Entscheidung zugrunde lag.** Beim
Vorbereiten von Schritt 17 nachgemessen: es ist **nicht** nur der
nächstgelegene Ballon. Größe, Drehung und Glühen gelten für **jeden** nicht
gesammelten Ballon innerhalb von `COIN_RADIUS = 150` Metern
(`screen-map.jsx:2207`, `:2234-2295`). Nur das Auf-und-ab (`coinFloatNear`)
bekommt allein der nächste (`:2298-2308`), und genau darauf bezieht sich der
Korrekturkommentar bei `:2217-2222`. In einer dichten Altstadt sind das
mehrere gleichzeitig, und das Beispiel dafür steht in der Quelle selbst:
Weimars Altstadt.

Die gemessenen Kurven, alle je Bild gerechnet, mit `t = 1 - dist / 150`:

| Größe | `26 + 22 * pow(t, 1.5)` Pixel, also 26 fern bis 48 nah (`:2250-2255`) |
|---|---|
| Drehung | `0.12 + 17.88 * pow(t, 2.2)` Grad je Bild, aufsummiert (`:2207-2209`, `:2273-2278`) |
| Glühen | Radius `4 + t * 8` px, Deckkraft `0.15 + t * 0.55` (`:2281-2283`) |

**Was das für den Entwurf bedeutet**, und es ist eher eine Chance als ein
Problem: Größe und Glühen hängen nur an der Entfernung, nicht an der Zeit. Sie
sind als datengetriebene Stil-Ausdrücke über eine Merkmalseigenschaft
darstellbar, die beim GPS-Takt (1 bis 5 Hz) aktualisiert wird, nicht beim
Bildtakt. Wirklich je Bild ist nur die **Drehung**, und die ist eine
Y-Achsen-Spiegelung, die `icon-rotate` nicht kann. Ob daraus eine
Flutter-Überlagerung je Ballon wird oder nur eine für den nächsten, ist die
Entwurfsfrage von Schritt 17.

**3. Die Ballon-Bilder entstehen zur Laufzeit**, nicht als Dateien im
Repository. Sie folgen damit den Design-Tokens automatisch. Die Zahl der
Bilder bleibt Kategorie mal Sammelzustand; die **Entfernungsstufe darf
niemals** in die Bildfabrik, sie ist stufenlos (`:2252-2256`) und machte sie
unbegrenzt.

**4. Keine Deckelung über Zoom 16.** Die PWA zeigt dort nur die 25 nächsten,
und ihr Kommentar nennt als Grund ausdrücklich den Lag-Schutz im Browser
(`:2050`). Nativ gezeichnet gibt es diesen Grund nicht. Die App zeigt mehr
Fakten als die PWA, das ist bewusst.

**Selbst entschieden, Kleinkram:** ein Cluster heißt im Domänenvertrag
**Gruppe**, nicht Cluster. „Cluster" ist Vokabular des Karten-SDK, und
`map/domain` soll keine Vendor-Sprache tragen.

### Vor Schritt 15 geprüft: was Marker und Cluster kosten

Die drei Paketfallen dazu stehen in der Tabelle oben: `addGeoJsonSource`
clustert nicht, `getClusterExpansionZoom` fehlt, und der Antipp-Rückruf liefert
nur die Top-Level-`id`. Alle drei sind lautlos und keine ist dokumentiert.

**Korrektur an einer Annahme, die naheliegt und falsch ist:** die PWA animiert
**einen** Ballon, nicht alle. `screen-map.jsx:2217-2232` ist ausdrücklich als
Korrektur dokumentiert, vorher hüpften alle und „auf dichten Karten wie
Weimars Altstadt sahen Nutzer dauerndes Gehüpfe". Animiert wird nur der
nächstgelegene innerhalb 150 Metern. Und die vier Cluster-Layer wippen gar
nicht, `clusterBob` gehört allein dem Stadt-Marker.

**Folge für den Entwurf:** Cluster und Fakt-Ballons werden native Layer, der
Nutzermarker kann es nicht werden (er trägt den Avatar-Container, und eine
WebView ist kein Symbol-Layer). Eine `MapProjection` braucht `map/domain`
deshalb in Schritt 15 **nicht**. Der Auslöser ist auch nicht „der erste
Flutter-Aufbau", wie es unten stand, sondern „der erste Aufbau, der
**zwischen zwei Kamerabildern** seine Bildschirmlage braucht": bei geneigter
Kamera bis 58 Grad ist die Abbildung perspektivisch, und Sichtfeld und
Kamerahöhe gibt das Paket nicht heraus. Das trifft die Münz-Animation
(Schritt 17) und den Avatar (18).

### Schritt 12 ist fertig, und drei Dinge daran prägen alles Weitere

**Ein Feature kann den Karten-Host niemals selbst mounten.** Gemessen mit
einer Wegwerf-Probe: `map_page.dart` darf `map/presentation/` nicht
importieren, Regel 18 bricht mit Exit-Code 1 ab. Die Kartenfläche kommt als
Widget-Parameter herein und wird vom Routen-Adapter in `app_routes.dart`
gesetzt, dasselbe Muster wie `onAudioGuidePressed` aus Schritt 8. Für jedes
weitere Karten-Bauteil gilt derselbe Weg. Bis zu diesem Schritt war
`maplibre_gl` in `lib/` an keiner Stelle importiert, Regel 18 und 20 waren
also nie erprobt.

**Die Grenze zwischen Feature und Host hängt am Typ, nicht an einer
Konvention.** Zwei Provider zeigen auf dasselbe Objekt: Features lesen
`Provider<MapHost>` und sehen kein `attach`, `map/presentation` liest
`Provider<MapHostRegistry>`. Gemessen: der Versuch über den falschen Provider
bricht `dart analyze` mit Exit-Code 3 ab. Damit ist keine neue Prüfregel
nötig. Dass die Registry selbst `MapHost` ist, erledigt zwei Dinge nebenbei:
kein Feature hält je einen veralteten Host, und ein Abonnement auf
`cameraChanges` überlebt einen Hostwechsel.

**`lib/map/application/` ist das erste `application/`-Verzeichnis im
Repository**, und sein Inhalt ist Komposition, keine Anwendungsfälle. Als
Ausnahme in `architecture-overview.md` festgehalten, weil kein anderer Ort
übrig bleibt: die Domäne darf kein Riverpod, und `presentation/` ist für
Features durch Regel 18 unerreichbar.

**Vier Entscheidungen, die beim Bauen fielen und im Code begründet sind:** die
Identität einer Dauerabsicht ist eine geschlossene Aufzählung statt einer
freien Zeichenkette (ein Tippfehler sähe sonst wie eine neue Dauerabsicht aus
und liefe ohne jede Totzone); eine Absicht vor der Karte wird fallen gelassen
und gemeldet, nicht aufgehoben; `zoomend` gibt es im SDK nicht, Ersatz ist
`onCameraIdle` plus Vergleich mit dem Zoom beim letzten Stillstand; und
`steeringGrace` steht auf 200 ms, ausdrücklich geschätzt und nicht gemessen.

**Zwei Angaben der Quelle sind dabei als veraltet aufgefallen:** der Kommentar
bei `screen-map.jsx:1752` nennt 65 oder 75 Grad Neigung, wirksam sind **58**
(`:1758`). Und der lange Kompassdruck löscht in `:3165` nur `lastCameraPosRef`,
den Zeitstempel `lastCameraAtRef` fasst er nicht an; `clearsFollowAnchor`
leert deshalb den Ort und lässt den Zeitpunkt stehen.

**Sichtbar anders als die PWA:** der native Attributions-Knopf bleibt stehen.
Die PWA setzt `attributionControl: false`, `maplibre_gl 0.26.2` hat dafür
keinen Schalter, nur Position und Rand. Nicht behoben, weil eine Attribution
auch rechtlich hingehört.

### Schritt 12, weitere Belege

1017 → 1084 Tests, danach eine unabhängige Review mit 25 Mutationen, 11
überlebend.

- **Die Falle beim Stil heißt `PLAIN_MAP_LOOK`.** `screen-map.jsx:13` steht auf
  `true` und der Kommentar darüber liest sich wie „schlichte Karte". Der
  Schalter kippt aber nur vier Dinge, `applyGameStyle` läuft **unbedingt** bei
  jedem `style.load`, und die rund 250 Zeilen Umfärbung gelten immer. **Die
  Häuser sind sichtbar:** eine unbedingte Liste blendet sie aus, der große
  Durchlauf schaltet sie danach wieder sichtbar. Wer nur die erste Stelle liest,
  backt eine Karte ohne Häuser.
- **Das Steuerfenster stand dauerhaft offen.** Die 200 ms, in denen eine
  Kamerarückmeldung als eigene gilt, verlängerten sich bei **jeder** eigenen
  Bewegung und verkürzten sich nie; das Blickrichtungs-Folgen tickt häufiger als
  alle 200 ms, also **rastete eine echte Zwei-Finger-Drehung nie ein**. Der
  Kommentar nannte den Preis „verschluckt eine Drehung kurz danach", tatsächlich
  war er „gar nicht mehr einrastbar". Auch ein Fenster, das an den **letzten**
  Aufruf gebunden ist statt verlängert zu werden, steht bei 100-ms-Ticks
  dauerhaft offen: **„steuert der Host gerade" ist als reine Zeitfrage nicht
  beantwortbar.** Der Host merkt sich jetzt die zuletzt selbst gesetzte
  Blickrichtung; weicht die eintreffende darüber hinaus ab, hat kein eigener
  Aufruf sie verursacht.
- **`@visibleForTesting` an einem Feld bewacht nur das Lesen.** Ein
  Konstruktoraufruf `MapSurface(debugCreateHost: …)` aus `lib/` lief anstandslos
  durch, also genau der Missbrauch, um den es geht. Erst die Annotation am
  **Konstruktorparameter** meldet ihn. Wer sich auf die Absicherung aus D-5
  verlässt, muss wissen, wo sie greift.
- **Zwei Dinge, die eine unabhängige Prüfung vor dem Bauen verhindert hat.** Ein
  Host, der seine Buchführung im `State` hält, wäre unprüfbar, weil ohne
  Plattformkanal `onPlatformViewCreated` nie läuft und **nie ein Controller
  entsteht**. Und Riverpod verbietet Provider-Mutation in `initState` **und**
  `dispose`, im Release still statt werfend. Die Registry ist deshalb ein
  gewöhnliches Objekt wie `AnchorRegistry`.
- **Vertragslücke, die erst in Schritt 13 aufgefallen wäre:**
  `MapCameraSituation` verlangt Zustand *zu dieser* Dauerabsicht, aber
  `MapCameraFollow` trug keine Identität, und nach der Herkunft zu schlüsseln
  ist beweisbar falsch, weil GPS-Folgen und Blickrichtungs-Folgen beide
  `discovery` sind. Jetzt kostete es ein Feld.
- Kleinkram mit Reichweite: `LatLng` normalisiert den Längengrad
  verlustbehaftet, aus 11.582 wird 11.581999999999994, also mit `closeTo`
  messen. Und Methoden-Tear-offs sind `==`, aber **nicht** `identical`; ein Test
  auf `identical` fällt gegen richtigen Code.

### Schritt 13, was daran gemessen ist

Ortungsdienst, GPS-Folgen, Sky-Fall und die drei Bedienelemente des Top-Chrome,
1116 → 1198 Tests.

- **Nicht von D-9 blockiert.** `domain-map.md:153-156` führt den `geolocation
  provider` unter „The following are **not** business domains", in derselben
  Liste wie `map rendering`, und genau dieser Absatz trägt den Umzug von
  `map rendering` nach `lib/map/`. Also `lib/services/location/` und kein
  Feature. `DevicePosition` ist bewusst so klein, dass ein „ja, gemeinsamer Typ"
  die Datei ersatzlos löscht.
- **Bestandsdefekt am Kompass-Knopf.** Er benutzte `GestureDetector.onLongPress`
  und damit Flutters `kLongPressTimeout` von **500 ms**, die Quelle wartet
  **700**. Unsichtbar, solange beide Rückrufe `null` waren. Teurer ist die
  Nebenwirkung: `tester.longPress` hält `kLongPressTimeout + kPressTimeout` =
  600 ms und wäre ab jetzt ein **kurzer** Druck gewesen, der bestehende Test
  hätte lautlos den falschen Rückruf gemessen.
- **Zwei Zahlen der Quelle, die man ohne Nachschlagen falsch baut:** jede Ortung
  schlechter als **35 Meter** wird verworfen, sonst springt der Marker während
  der Aufwärmfolge Funkzelle → WLAN → GPS. Und die **12 Meter Totzone gehören
  der Kamera**, nicht dem Ortungsdienst; wer sie zusätzlich als `distanceFilter`
  setzt, lässt die Schwelle zweimal wirken.
- **Der leere Befehl.** Der Kompass-Tipp ohne Ortung erzeugte eine
  `MapCameraChange` ohne Änderung; der Kommentar nannte das unsichtbar, „weil es
  ohne Position auch keinen Sky-Fall gab". Die Aufzählung war unvollständig,
  **die Auto-Neigung braucht keine Position**: der leere Befehl verwarf den
  Animationszustand und fror die Neigung auf halbem Weg ein. Behoben im Host,
  eine Änderung ohne Inhalt fasst die Kamera nicht mehr an. Der Vertrag sagte
  das längst, der Host hielt es nicht ein.
- **Widerlegte Begründung, ausdrücklich als widerlegt stehen geblieben:** die
  bedingte Erzeugung der Gesten-Erkenner war mit „nähme sonst an der Gestenarena
  teil" begründet. `TapGestureRecognizer.isPointerAllowed` lehnt jeden Zeiger
  ab, solange alle Rückrufe `null` sind. Der Preis, den es wirklich gibt:
  `RawGestureDetector` leitet seine Sprachausgabe-Aktionen aus den vorhandenen
  **Erkennern** ab, nicht aus deren Rückrufen, der Knopf sagt also Bedienungen
  an, die ins Leere laufen.
- **Die Kompassnadel zeigte eine Richtung an, die die Karte nicht hat.** Sie
  stand fest auf 0, obwohl die Quelle sie ohne jeden Gerätekompass gegen die
  Kartenblickrichtung dreht (`:1792`); sobald der Nutzer mit zwei Fingern
  drehte, log sie. Behoben, der Bildschirm abonnierte `cameraChanges` ohnehin.

### Schritte 15 und 16, was daran gemessen ist

Zusammen gebaut, weil gruppierte und einzelne Punkte nativ **eine** GeoJSON-
Quelle teilen; die Trennung des Plans ist für diesen Weg künstlich. 1203 → 1308
Tests. **Antippen ist bewusst nicht gebaut:** das Aufklappen einer Gruppe hängt
an einer offenen Entscheidung, und der Punkt-Tipp hat bis Schritt 21 keinen
Empfänger.

- **Die teuerste Lücke fand die Review, nicht die Gates.** `MapOverlayHost` war
  vorbildlich getestet, die Registry auch, der Bildschirm gegen einen Fake, und
  **genau die sechs Zeilen Durchreichung im echten Host, die in der App wirklich
  laufen, hatten null Tests.** Macht man `setOverlay` zu einer leeren Methode,
  erscheint **kein einziger Fakt auf der Karte**, ohne Fehler, ohne Meldung, und
  alle 1290 Tests bleiben grün. Dasselbe Muster wie bei Anmeldung und
  Registrierung am 28.08.2026.
- **17 von 17 Mutationen der Review überlebten**, weil die Bildtests das
  Rechteck maßen statt des Inhalts; nach der Behebung fallen alle 26. Bei den
  zwölf Kategorien hatte der Autor eine zweite, unabhängige Abschrift aus der
  Quelle angelegt, bei den **45 Farbwerten** der Gruppen-Layer nicht.
- **`Picture.toImage` kommt in einem `testWidgets` doch zurück**, aber nur, wenn
  `pumpWidget` selbst innerhalb von `tester.runAsync` läuft. Der Unterschied ist
  die **Zone**, nicht die Zeit: ein Future, das in der fingierten Zeit erzeugt
  wird, kommt auch in `runAsync` nicht an. Die erste Messung war für ihren
  Aufbau richtig und ihre Verallgemeinerung falsch, und sie hatte bereits eine
  öffentliche Testfläche am Bildschirm gerechtfertigt; die ist ersatzlos weg.
- **Riverpod 3 wiederholt einen gescheiterten Provider von selbst**, zehnmal
  über rund 38 Sekunden, und nimmt dabei nur `Error` und `ProviderException`
  aus. `FactFailure` ist eine `Exception`, wird also wiederholt. Das trifft jeden
  künftigen Bildschirm mit einem `FutureProvider`.

### Schritt 15, das Antippen der Gruppen, 31.08.2026

1885 → 1979 Tests, in drei Blöcken mit je einer unabhängigen Review. **Damit ist
Schritt 15 wirklich fertig**, nachdem er seit dem 29.08.2026 als `[x]` galt und
das Antippen ausdrücklich nicht enthielt. Das ist der zweite Fall, in dem
Kästchen und Wirklichkeit auseinanderlagen, diesmal in der anderen Richtung als
bei Schritt 19: dort war das Kästchen zu vorsichtig, hier war es zu großzügig.
An der Zahl 22 ändert das nichts, sie war schon vorher so gezählt.

**Der Entwurf weicht von D-12s Vorhersage ab, und der Grund ist eine Messung.**
D-12 sagte, Variante (b) koste ein neues Feld im Kameravertrag und einen zweiten
Bewegungspfad im Host. Gebaut ist keines von beidem, siehe „Was in denselben
Block gehört, aber keine Frage ist" unter „Fragen an Dairen". Kurz: das Rechteck
ist eine **Rechnung vor der Absicht**, am Ende steht eine gewöhnliche
`MapCameraOneShot` mit Mittelpunkt und Zoom, und Neigung und Blickrichtung
bleiben deshalb von selbst stehen.

**Die Zahlen und ihre Herkunft.** Zwei stehen in der Quelle, eine ist
abgeleitet, und der Unterschied steht in den Kommentaren:

| Zahl | Herkunft |
|---|---|
| 700 ms Fahrtdauer | `screen-map.jsx:2450`, `duration: 700` |
| Obergrenze Zoom 18 | `screen-map.jsx:2449`, `Math.min(zoom + 0.4, 18)` |
| Untergrenze Zoom 16 | **abgeleitet** aus `clusterMaxZoom: 15` (`:1911`), gerechnet als `maxZoom.floorToDouble() + 1` |

Die Untergrenze ist der billigste Teil des Entwurfs: ab Zoom 16 gruppiert
MapLibre überhaupt nicht mehr, ein Fahrziel von mindestens 16 lässt die
angetippte Gruppe also **sicher** aufgehen, ohne dass irgendwer MapLibres
Gruppierung nachrechnet. Gerechnet und nicht als 16 hingeschrieben, weil Android
`clusterMaxZoom` ohnehin abschneidet und deshalb nur ganze Zoomstufen unten
ankommen.

**Größenordnung, damit die Zahlen nicht überraschen.** Bei Zoom 15 und 48 Grad
Breite ist ein Stilpixel rund 1,6 m, 70 px also rund 112 m; ein Rechteck von
etwa 224 m Kante passt bei 800 px Höhe auf Zoomstufe 17,5, die Obergrenze greift
dort **nicht**. Bei Zoom 11 sind 70 px dagegen rund 25 km, ein gekettetes
Stadt-Cluster kann 50 km spannen, und die Rechnung landet unter 16. Dann greift
die Untergrenze, und **nicht alle Mitglieder sind danach im Bild**. Das ist die
dokumentierte Abweichung: die Quelle garantiert dort ebenfalls nur das Aufgehen,
sie fährt auf `expansionZoom + 0,4` ohne jedes Rechteck.

**Die Auswahl der Punkte ist eine Näherung, und die Fehlerrichtung ist der
Grund für sie.** `getClusterLeaves` und `getClusterChildren` fehlen im Paket,
das SDK sagt nicht, welche Punkte in einer Gruppe stecken. Gewählt sind die
eigenen Punkte innerhalb des Gruppierungsradius um die getippte Stelle, die im
**selben** Projektionsaufruf mitprojiziert wird, damit beide Seiten im selben
Raster liegen und die Einheitenfrage in diesem Vergleich gar nicht entsteht.
Supercluster kettet, die Näherung wählt also im Zweifel zu wenige Punkte, das
Rechteck wird zu klein, die Kamera fährt **zu weit** hinein. Zu weit hinein
heißt: die Gruppe geht auf. Zu wenig weit hinein hieße: noch einmal tippen, und
genau dafür hat D-12 die Variante (a) verworfen.

**Vom Antipp-Payload ist nur die Hälfte brauchbar**, gemessen am Pub-Cache:

- `x` und `y` sind plattformasymmetrisch, Android liefert rohe Gerätepixel
  (`MapLibreMapController.java:2128-2131`), iOS UIKit-Punkte (`.swift:1425-1432`).
  Benutzt werden deshalb nur `lng` und `lat`.
- `id` ist für ein von MapLibre erzeugtes Gruppen-Merkmal im Pub-Cache **nicht
  als vorhanden nachweisbar**, der Typ liegt in `maplibre-native`. Ist sie
  `null`, macht `payload["id"].toString()` (`controller.dart:121`) daraus die
  Zeichenkette `"null"`, und alle Gruppen trügen dieselbe Kennung, lautlos.
  Verlässlich ist einzig `layerId`, denn die Kennungen vergibt der Host selbst.
- Ein Tipp erzeugt **höchstens ein** Ereignis: Android prüft ein Rechteck von
  20x20 Gerätepixeln gegen die interaktiven Layer, von oben nach unten, und
  nimmt den ersten Treffer (`:2123-2135`, Auswahl `:816-822`), iOS ebenso
  (`.swift:1386-1432`). Und die Layer sind **schon** interaktiv,
  `enableInteraction` ist Standard (`controller.dart:810`, `:620`).

**Die Reviews haben in allen drei Blöcken etwas gefunden, insgesamt zehn
Punkte**, und das Verhältnis der Mutationsläufe hält sich: die eigenen des
Bauenden fielen 11 von 11, 13 von 13 und 12 von 13, die fremden der Review
überlebten 3 von 12, 3 von 13 und 4 von 15.

Der teuerste Fund kam **ohne Mutation** zustande, durch Vergleich mit zwei
Nachbarstellen: `_onGroupTap` hatte keine Sequenzsicherung. Zwei Tipps kurz
hintereinander starten zwei Projektionsanfragen, und kommt die Antwort auf den
älteren zuletzt zurück, überschreibt die **veraltete** Absicht die frische; die
Karte zieht kurz auf die richtige Gruppe und fährt dann wieder weg.
`discovery_balloon_anchor.dart:470-538` und `FactBalloonOverlay._requestProjection`
lösen genau das schon, **beide älter als dieser Code**. Das ist Muster 10 in
seiner unangenehmsten Form: nicht zwei Stellen, von denen eine ungeprüft ist,
sondern eine dritte Stelle, die eine bereits bezahlte Lehre nicht mitgenommen
hat. Die dritte Umsetzung weicht bewusst in einem Punkt ab: eine veraltete
Antwort löst hier **gar keine** Absicht mehr aus, weil eine `MapCameraOneShot`
nicht zurücknehmbar ist, während die beiden Vorbilder laufende Bildschirmzustände
beschreiben.

Die weiteren Funde, jeder mit einer Gegenprobe belegt:

- **Eine zugesagte Eigenschaft ohne Zusicherung.** Der Konstruktorkommentar von
  `MapPositionRect` sagte zu, `rectFitZoom` behandle vertauschte Ecken robust.
  `.abs()` war ersatzlos löschbar, weil die vorhandene Probe nur die **Länge**
  vertauscht und die Breitenspanne bei null lässt.
- **Eine Klemmgrenze, die nur als „irgendwo" zugesichert war.** Die Konstante
  85,051129 auf 84,051129 zu verschieben lief durch. Jetzt auf das Intervall
  zwischen 85,0 und 85,051129 eingegrenzt, ohne die Zahl abzuschreiben.
- **Kein Test installierte zwei Überlagerungen gleichzeitig.** Die Zuordnung
  Layer zu Überlagerung konnte immer die erste installierte Kennung
  zurückgeben, und alle 642 Tests blieben grün. Vier Features teilen sich diese
  Karte.
- **Eine abgeschriebene Begründung.** `broadcast` war mit „mehrere dürfen
  gleichzeitig zusehen" begründet, tatsächlich abonniert genau ein Hörer. Der
  echte Grund ist, dass `attach`, `detach`, `attach` zweimal auf denselben Strom
  hört und ein Einzelabonnement-Strom dann wirft. **Die Reichweite dieser
  Begründung ist dabei kleiner, als der erste Entwurf behauptete:** die einzige
  heute belegte Aufrufer-Kette erzeugt die Folge nicht, weil
  `MapSurface.initState` bei jedem Mount einen frischen Host baut. Das steht so
  im Kommentar.
- **Eine falsche Fundstelle**, `controller.dart:663` gehört zu `addLineLayer`.
- **`dispose` war unbeprobt**, die zwei Zeilen zum Abmelden waren ersatzlos
  löschbar.
- **Zwei konstante `hashCode`** liefen durch.
- Dazu die zwei neuen Blindheitsmuster 20 und 21, beide hier entstanden.

**Was am Gerät zu prüfen bleibt:**

1. Stimmt die Zoomstufe aus `rectFitZoom` bei 58 Grad Neigung? Die Formel
   rechnet flach. Bei Neigung deckt die Karte oben mehr Boden ab, das Rechteck
   erscheint also kleiner als gerechnet, die Fahrt ist tendenziell zu
   vorsichtig. Die Untergrenze fängt den Fall auf, in dem das wirklich stört.
2. Trägt ein Gruppen-Merkmal eine `id`? Betrifft diesen Pfad nicht mehr, aber es
   entscheidet, ob der Punkt-Tipp später über `id` gehen kann.
3. Die Referenzkachelgröße 512 in `rectFitZoom` ist hergeleitet und hat im
   Repository **keinen** Beleg. Nachzumessen mit einem bekannten Rechteck über
   `rectFitZoom`, Kamera setzen, `toScreenLocation` gegenprüfen.

### Schritt 17, was daran gemessen ist

Größe, Glühen und Drehung für **jeden** nicht gesammelten Ballon innerhalb der
150 Meter, 1308 → 1421 Tests. Damit ist Janeks Auflage aus Entscheidung 2
eingelöst.

- **Der Entwurf ist an der Größe gescheitert, nicht an der Drehung.** Der Plan
  war, Größe und Glühen nativ über eine Merkmalseigenschaft zu machen und nur
  die Drehung als Widget. `icon-size` skaliert aber das **ganze** Bild, während
  die Quelle nur den Kopf vergrößert (`:2257-2258` fasst allein `.coin-head`
  an); der 50 Pixel lange Stiel wäre mitgewachsen und der Ballon bei Annäherung
  vom Boden abgehoben. Die nahen Punkte verlassen deshalb die native
  Überlagerung und werden als Widgets gezeichnet, alles übrige bleibt nativ. Das
  Ergebnis ist **einfacher**: keine Betonungszahl im Vertrag, keine Farbe, kein
  Neubau von 600 Features im GPS-Takt, und der Kartenvertrag wächst um genau
  eine Sache, die Projektion.
- **Die Perspektive erreicht den Ballonkopf in der PWA gar nicht.**
  `perspective:300px` sitzt an `el` (`:1841`), der Kopf ist ein **Enkel**, und
  der Wrap dazwischen hat kein `preserve-3d`; `grep` über die ganze Quelle
  findet `preserve-3d` genau einmal, an `:1850`, also am Kopf selbst.
  CSS-Perspektive gilt nur für direkte Kinder, aus `rotateY(θ)` wird dort ein
  symmetrisches `scaleX(cos θ)` ohne Verkürzung. **Entschieden: die Perspektive
  bleibt**, weil die Quelle sie ausdrücklich wollte und nur an einer CSS-Feinheit
  scheitert, derselbe Fehlertyp wie der statische `coinShadowFar`. Sichtbare
  Abweichung, Janek informiert, eine Zeile in beide Richtungen.
- **Vier Zahlen im eigenen Bestand waren falsch.** Sie waren korrekt aus
  `coinMakeEl` abgeschrieben, aber diese Funktion beschreibt einen Zustand, den
  es **weniger als ein Bild lang** gibt: `coinRafTick` läuft ab `:2325`
  unbedingt und überschreibt ihn, auch ohne Ortung. Der ruhende Ballon ist 26
  Pixel breit statt 28, sein Emoji **10,01 statt 15**. Ein Drittel, und es wäre
  nie aufgefallen, weil beide Zahlen belegt aussahen.
- **Vierzehn Mutationen überlebten**, weil der Bildtest wieder die Fläche maß:
  man konnte den harten Farbring entfernen, die Drehrichtung umkehren, die
  Perspektive streichen und den Stiel mitwachsen lassen, ohne dass etwas
  anschlug. Jetzt fallen alle zwanzig.
- **Zwei Testentwürfe haben sich beim Bauen selbst widerlegt.** Das
  **Verhältnis** zweier Zuwächse trägt einen Zeitbezug nicht: bei 100 und 200 ms
  liefern die richtige und die falsche Fassung dasselbe Verhältnis 2, gemessen
  werden muss der absolute Winkel. Und die Perspektive lässt sich nicht durch
  zeilenweises Abtasten belegen, weil die Kopfmitte bei 48,07 nicht auf einer
  Pixelgrenze liegt und daraus schon ohne Perspektive eine Scheinasymmetrie von
  1,14 Pixeln entsteht.
- **Zwei Fehler der Quelle bewusst nicht nachgebaut**, beide belegt: der
  statische `coinShadowFar` (`:1866` gegen `:2316-2320`), der bei jedem Ballon
  atmet, der **nie** nah war, und bei keinem, der einmal nah war; und „Grad je
  Bild", das auf einem 120-Hz-Gerät doppelt so schnell dreht. Der Nah-Schatten
  dagegen **ist** gebaut, er ist mit dem Hüpfen gepaart und kein Unfall.
- **Bekannte, offene Abweichung:** `:1851` blendet den Schattenwechsel über 0,4
  Sekunden weich, bei uns schlägt er um. Teuer, weil die 150-Meter-Grenze
  zugleich der Wechsel zwischen nativem Layer und gezeichnetem Widget ist; eine
  Blende müsste beide Seiten kennen.

### Erster vollständiger Gerätelauf, 29.08.2026 abends

Nicht mehr nur der Stil über eine Wegwerf-Probe, sondern **die ganze App mit
echten Daten**: Supabase verbunden, Standort erlaubt, Karte, Fakten,
Näherungs-Animation.

Aufbau: Pixel 8 als Emulator, 1080 × 2400 physisch, Dichte 420, also **411
logische Pixel und Skalierungsfaktor 2,625**. Künstliche Position über
`adb emu geo fix <lon> <lat>`, ohne die es keine Näherungs-Animation zu sehen
gibt. Testfakt 3262 bei 48.14680, 11.56340.

| Frage | Ergebnis |
|---|---|
| Liefert `toScreenLocation` logische oder Geräte-Pixel? | ~~**Der Code stimmt, wie er ist.** Gegenprobe mit und ohne Division durch 2,625: die Ballons stehen beide Male an derselben Stelle.~~ **Am 30.08.2026 widerlegt**, siehe „Ungefragter Fund A". Es sind Gerätepixel, und die Division fehlt. Der Eintrag bleibt stehen, damit sichtbar ist, dass zwei verglichene Bilder eine abgelesene Zahl nicht ersetzen. |
| Bekommen die Gruppen ihre Zahlen? | **Ja**, 17, 2, 32, 4 und 5 gesehen. Der Glyphen-Endpunkt liefert, das war ungeprüft. |
| Laufen Sky-Fall und GPS-Folgen? | **Ja.** Das Gate arbeitet nachweislich: `map.host.intent_suppressed reason=distanceDeadZone` im Log, die 12-Meter-Totzone greift. |
| Läuft die Näherungs-Animation? | **Ja**, Größe, Glühen und Drehung, sechs Fakten gleichzeitig in Reichweite. |
| Ist das Launcher-Symbol noch das Flutter-Logo (E-37)? | **Nein**, der native Startbildschirm zeigt das FACT-Symbol. E-37 ist insoweit veraltet. |

**Diese vier waren offen und sind es seit dem 30.08.2026 nicht mehr:** ob
`moveCamera` eine laufende `animateCamera` verwirft (davon hängt Vorrangregel 1
ab), ob die 200 ms `steeringGrace` tragen, was für einen Punkt hinter dem
Horizont zurückkommt, und ob die Projektion bei schneller Kartenbewegung
sichtbar hinterherhängt. Ergebnisse im nächsten Abschnitt.

**Zwei Datenfunde, die erst die redende Diagnose-Senke sichtbar gemacht hat:**

- `discovery.facts.unknown_category categories=Archäologie,Geschichte,Kunst count=3`.
  Drei Kategorien der echten Daten stehen in keiner der beiden
  Kategorietabellen und fallen auf `hist` zurück, sind also rot statt in ihrer
  Farbe. Der Rückfall ist Parität (`screen-map.jsx:259-262`), die Lücke in den
  Daten ist neu und gehört ins andere Repository.
- `facts.mapping_defects degraded=14 optionalFieldUnusable=14`, Felder
  `puzzle_fit[0..2].question`. Vierzehn Fakten tragen unbrauchbare
  Rätselfragen. Fällt in Phase 4 auf die Füße, nicht vorher.

**Ein Fehler von mir, der hier steht, weil er lehrreich ist.** Der erste Lauf
zeigte an der Nutzerposition keinen Ballon, und zwei Fotos hintereinander waren
bytegleich. Daraus habe ich geschlossen, die Überlagerung zeichne nicht, und
über zwei Runden eine Ursachenkette bis zur Einheitenverwechslung gebaut.
**Der Zustand war ein Startzeit-Artefakt**, es waren schlicht noch keine Fakten
geladen. Belegt hat es erst eine Wegwerf-Probe, die Zahlen ausgibt:
`zoom=16.5 inRange=6 toDraw=6 screen=6`. Eine Beobachtung ist keine Messung,
und genau diesen Vorwurf hatte ich in derselben Woche sechsmal an anderer
Stelle erhoben. Merksatz für den nächsten Gerätelauf: **erst warten, bis die
Daten da sind, dann messen**, und im Zweifel eine Zahl ausgeben lassen statt
ein Bild zu deuten.

### Die vier offenen Gerätemessungen, 30.08.2026 nachts

Alle vier beantwortet, dazu zwei ungefragte Funde. Gemessen mit einer
Wegwerf-Probe, die **direkt mit dem SDK redet** und bewusst nicht über
`MapCameraHost` oder `MapCameraDriver` läuft: gemessen werden sollte
`maplibre_gl`, nicht der eigene Wrapper. Ein Host-Aufruf wäre durch das Gate
gelaufen und hätte die Antwort verfälscht.

Aufbau: Pixel 8 als Emulator, 1080 × 2400 physisch, 411 logische Pixel,
Skalierungsfaktor 2,625. Gastmodus, Position über `adb emu geo fix 11.56340
48.14680`, Kamera beim Start 48.146798 / 11.563398, Zoom 16,5, Neigung 58,
Blickrichtung 0. Die Probe startet **14 Sekunden nach dem Kartenaufbau**, damit
Sky-Fall und erstes GPS-Folgen durch sind; bei stehender Position unterdrückt
die 12-Meter-Totzone danach jede weitere Dauerabsicht.

**Jede Zeile trug eine laufende Nummer**, weil Logcat bei hoher Rate Zeilen
verwirft und die Senke absichtlich nicht puffert. 79 von 79 sind angekommen,
keine Lücke. Ohne diese Nummern wäre ein unvollständiges Protokoll nicht von
einem vollständigen zu unterscheiden gewesen.

| Frage | Ergebnis |
|---|---|
| Verwirft `moveCamera` eine laufende `animateCamera`? | **Ja**, auf Android. Zwei unabhängige Signale, beide einig. |
| Tragen die 200 ms `steeringGrace`? | **Ja**, mit rund zwanzigfachem Abstand: 3,7 bis 9,6 ms. |
| Was liefert ein Punkt hinter dem Horizont? | **Eine endliche Zahl, die gültig aussieht.** Kein `NaN`, keine Ausnahme, stattdessen eine stille Spiegelung. |
| Hängt die Projektion bei schneller Bewegung hinterher? | **Nein, sie ist die frischere von beiden.** Hinterher hängt die gemeldete Kamera. |

**1. `moveCamera` bricht ab, Vorrangregel 1 trägt.** Die Positionsspur: bei
593 ms steht die Kamera mitten im Flug auf 48.153743, der Sprung geht raus, bei
700 ms steht sie auf 48.126798, also exakt auf dem Sprungziel, und bleibt dort
bis zum Ende der Messung. Unabhängig davon liefert `animateCamera` bei 607 ms
`false` zurück, und das Paket sagt selbst „false if the movement was canceled"
(`controller.dart:409-416`). Der harte Reset durch Überschreiben funktioniert
also, obwohl es kein `stop()` gibt. **Gilt für Android. iOS ist nie compiliert
worden, und dort liefert `animateCamera` laut Paketdoku ohnehin immer `null`;
das zweite Signal fehlt dort also.**

**2. Die 200 ms `steeringGrace` sind reichlich bemessen.** Gemessen wurde die
Spanne zwischen dem eigenen `moveCamera` und der ersten Kamerarückmeldung, die
die Position wirklich ändert, fünf Läufe: 6,9 / 3,7 / 5,3 / 9,6 / 4,8 ms. Der
erste Lauf ist der langsamste, danach pendelt es sich ein. Das Fenster hat damit
rund den Faktor 20 Luft. **Was die Messung nicht zeigt:** einen Emulator ohne
Last. Auf einem belasteten Gerät kann die Spanne wachsen, und die Regel bleibt,
dass sie nur unterhalb von 200 ms tragen darf.

**3. Der gefährlichste Fund: hinter der Kamera wird still gespiegelt.** Zwei
Leitern entlang des Meridians, Bildschirmlage in Gerätepixeln.

> **Korrektur vom 30.08.2026, noch in derselben Nacht.** Die Spalte
> „Entfernung" ist gegen die **Startposition der Probe** gemessen, nicht gegen
> die Kamera: Messung 1 hatte die Kamera vorher um 0,02 Grad nach Süden
> gesprungen, also rund 2,2 km. Jeder Wert der Leiter ist damit um diese
> Strecke nach Norden verschoben, und der Zoom stand bei 14,94 statt 16,5. Das
> **qualitative** Ergebnis trägt trotzdem, weil es nur die Reihenfolge der
> Werte braucht: das Vorzeichen kippt, und danach läuft alles gegen denselben
> Fluchtwert. Die **Entfernungen** stimmen nicht. Richtig ist: der Umschlag
> liegt zwischen rund 1,2 km und 2,8 km hinter der Kamera. Wer eine genauere
> Grenze braucht, misst sie mit stehender Kamera nach.

| Entfernung | nach vorn (y) | nach hinten (y) |
|---|---|---|
| 0,1 km | 1533,23 | 1774,76 |
| 1 km | 815,38 | 3825,91 |
| 5 km | −215,73 | **−3241,45** |
| 20 km | −779,01 | −1391,32 |
| 100 km | −991,74 | −1112,72 |
| 500 km | −1038,86 | −1063,01 |
| 2000 km | −1047,95 | −1053,83 |

Nach vorn ist alles plausibel: der Wert wandert nach oben aus dem Bild und
läuft gegen etwa −1050, den Fluchtpunkt. **Nach hinten kippt das Vorzeichen
zwischen 1 und 5 km**, und ab da liegen die Werte in genau demselben Bereich wie
die weit vorne liegenden Punkte. Ein Punkt hinter der Kamera ist an seinen
Koordinaten allein **nicht** von einem weit voraus liegenden zu unterscheiden.
Es gibt kein `NaN`, keine Ausnahme und keinen Sonderwert, an dem ein Aufrufer
das erkennen könnte. Wer der Projektion glaubt, zeichnet ein Bauteil an eine
Stelle, an der es geometrisch nichts zu suchen hat.

Heute trifft das die App nicht, weil nur Punkte innerhalb von 150 Metern
gezeichnet werden und in dieser Nähe nichts hinter der Kamera liegen kann, was
nicht ohnehin sichtbar wäre. **Es trifft Schritt 18**, sobald der Avatar
geografisch verankert wird, und jeden künftigen Aufrufer der Projektion. Der
Vertrag braucht deshalb eine Aussage darüber, was ein Punkt hinter der Kamera
bedeutet, und die kann nicht aus dem Rückgabewert kommen.

**4. Die Projektion hängt nicht hinterher, die gemeldete Kamera tut es.** In
26 Stichproben über eine 1500-ms-Animation ändert sich die Bildschirmlage
mehrfach, **während `cameraPosition` unverändert bleibt**: bei 140 ms wandert
die Lage von 674,99 auf 441,93, die gemeldete Kameramitte steht beide Male auf
48.150798. Dasselbe bei 763 ms. Umgekehrt gibt es keinen einzigen Fall. Beide
Werte kommen über denselben Plattformkanal, aber `cameraPosition` ist ein in
Dart zwischengespeicherter Wert aus `onCameraMove` und wird nur alle 70 bis
140 ms nachgeführt, während `toScreenLocation` jedes Mal wirklich fragt.

**Die Folge ist eine Regel und kein Fehler:** wer eine Bildschirmlage mit der
gemeldeten Kamera **desselben Bildes** verrechnet, mischt zwei verschiedene
Zeitpunkte. Für die Näherungs-Animation ist das heute folgenlos, sie benutzt nur
die Projektion. Ein zweiter Verbraucher, der beides kombiniert, hätte einen
Fehler, den kein Test dieser Art fände.

**Was die Messung 4 ausdrücklich nicht kann:** sie trennt nicht, ob eine
Abweichung von der Projektion selbst kommt oder von der Latenz des
Plattformkanals, denn beide Werte werden nacheinander über denselben Kanal
geholt. Sie zeigt die Richtung des Unterschieds, nicht seine Ursache.

#### Ungefragter Fund A: `toScreenLocation` liefert Gerätepixel

`controller.dart:1779` sagt „screen pixels (not display pixels)", und
`map_surface.dart` hält seit Schritt 12 fest, dass dieser Satz beides heißen
kann. **Er heißt das Geräteraster**, und zwar mit dem Faktor genau und ohne
jeden Versatz.

**Belegt mit einer zweiten Probe, die die Kameramitte selbst projiziert.** Die
erste Fassung dieses Absatzes führte zwei Argumente, und das zweite war falsch
hergeleitet: es schätzte die Bildmitte als Mittelwert zweier Leiterpunkte, aber
bei geneigter Kamera ist dieser Mittelwert nicht die Mitte, und die Leiter lief
außerdem gegen eine Position, an der die Kamera nicht mehr stand. Das Ergebnis
stimmte, die Begründung nicht, und genau diese Sorte Begründung wird hier nie
nachgeprüft. Deshalb steht sie nicht mehr da.

Gemessen wird stattdessen die Abbildung selbst, alles aus einem Messsatz und
alles abgelesen statt geschlossen:

| Größe | Wert |
|---|---|
| Kartenfläche, logisch | 411,43 × 914,29, Ursprung im Fenster (0 \| 0) |
| Kartenfläche, Gerätepixel | 1080,00 × 2400,00, Skalierungsfaktor 2,6250 |
| Kameramitte projiziert auf | **(540,75 \| 1200,94)** Gerätepixel |
| Mitte der Fläche wäre | (540,00 \| 1200,00) Gerätepixel |
| dieselbe Lage geteilt durch 2,625 | (206,00 \| 457,50) logisch, Mitte wäre (205,7 \| 457,1) |

Die Kameramitte landet also in der Mitte der Fläche, und sie tut es **im
Geräteraster**. Damit sind Maßstab und Ursprung zugleich geklärt: der Faktor
ist der Skalierungsfaktor, ein Versatz existiert nicht, und `toScreenLocation`
bezieht sich auf die Kartenfläche und nicht auf das Fenster. Die
Restabweichung von unter einem Pixel ist die Rundung des SDK.

Zur Gegenprobe vier Punkte in 100 Metern Abstand, jeweils in logischen Pixeln
ab der Mitte: Osten +177,5, Westen −177,5, Norden −84,8, Süden +105,6. Die
Achsen sind sauber getrennt, und die kleinere senkrechte Strecke ist die
Neigung von 58 Grad, nicht ein zweiter Maßstab.

**Das widerspricht dem Eintrag vom 29.08.2026**, der aus einer Gegenprobe mit
und ohne Division durch 2,625 schloss, „der Code stimmt, wie er ist". Beide
Aussagen können nicht zugleich gelten. Die hier gemessene ist die direktere: sie
liest eine einzelne Zahl ab, statt zwei Bilder zu vergleichen, und genau dieser
Unterschied steht seit dem 29.08.2026 als Merksatz im Dokument.

**Die betroffene Stelle ist bekannt und benannt.**
`fact_balloon_overlay.dart` sagte wörtlich: „Ergibt eine Gerätemessung, dass
dort das Geräteraster liegt, gehört genau hier eine Division durch
`MediaQuery.devicePixelRatioOf(context)` hin, und nirgendwo sonst." Genau das
ist am 30.08.2026 passiert, von Janek freigegeben, weil es ändert, was der
Nutzer sieht. **Dass es nur eine Stelle war, war der Zweck des Aufbaus aus
Schritt 17 und hat sich ausgezahlt: die Behebung ist eine Zeile.**

#### Wie die Behebung geprüft ist, und warum kein Bild dabei gedeutet wird

Drei Prüfungen, und keine davon beruht auf einem Eindruck.

**1. Zwei Skalierungsfaktoren im Test statt einem.** Der Platzierungstest läuft
jetzt über 2,625 und 1,5. Mit nur einem Faktor wäre die Division durch eine
beliebige Konstante zu ersetzen, und der Test bliebe grün. Gesetzt wird über
`tester.view.devicePixelRatio` und nicht über eine eigene `MediaQuery`, denn
die läge unter der echten und wäre wirkungslos, siehe „Wie Tests hier blind
werden", Muster 11.

**2. Mutationsprobe, angelegt und wieder gelöscht.** Beide Divisionen entfernt,
Suite gefahren: **beide** Testfälle fallen, für 2,625 wie für 1,5. Danach
zurückgenommen.

**3. Die Gegenprüfung am Gerät, als Zahl gegen Zahl.** Der Emulator stand 80 m
südwestlich des Testfakts 3262, der damit innerhalb der 150 Meter lag und als
Flutter-Widget gezeichnet wurde. Die Probe hat die Projektion dieses Fakts
mitgeloggt: **(768,27 | 1059,30) Geräte-Pixel**. Ein Bildschirmfoto liegt im
selben Raster, die Zahl ist also direkt gegen das Bild prüfbar. Gemessen im
Foto: der Stielfuß mit seinem Bodenschatten sitzt bei **(768 | 1049)**. Die
x-Achse trifft auf unter einen Pixel, die zehn Pixel in y sind das Hüpfen des
nahen Ballons, das innerhalb seines Kastens läuft.

**Der eigentliche Beleg ist aber ein anderer, und er braucht gar keine
Genauigkeit:** ohne die Division stünde derselbe Ballon bei **logisch**
(768 | 1059), und die Kartenfläche ist logisch nur 411 × 914 groß. Er wäre
vollständig außerhalb und damit unsichtbar. Sichtbar war er trotzdem nie als
Fehler aufgefallen, weil ein fehlender Ballon aussieht wie ein Fakt, der eben
nicht in Reichweite ist.

#### Ungefragter Fund B: eine abgebrochene Flugbewegung lässt ihren Zoom stehen

Beim Abbruch aus Messung 1 blieb der Zoom auf 14,94 statt der 16,5 vom Anfang.
Ursache ist keine Eigenart des Abbruchs, sondern die Flugkurve: `animateCamera`
zoomt für eine weite Strecke erst heraus und dann wieder herein, und wer sie in
der Mitte abbricht, erwischt sie unten. Die Probe hat mit `newLatLng` nur den
Mittelpunkt überschrieben, der Zwischen-Zoom blieb.

**Die App ist davon nicht betroffen, und das ist gemessen, nicht angenommen:**
`MapLibreCameraDriver.updateFor` baut immer ein
`CameraUpdate.newCameraPosition` mit Mittelpunkt, Zoom, Blickrichtung und
Neigung. Jeder Sprung des Hosts setzt also eine **vollständige** Kamera und
räumt einen liegengebliebenen Zwischenzustand mit weg. Der Fund steht trotzdem
hier, weil er die Bedingung benennt, unter der Vorrangregel 1 trägt: sie trägt,
solange der harte Reset vollständig ist. Eine spätere Teiländerung an dieser
Stelle wäre lautlos falsch.

### Der Kartenstil am Gerät, 29.08.2026

Erster Gerätebuild **mit verdrahteter Karte**, Exit-Code 0. Das war nicht
selbstverständlich: `maplibre_gl` ist ab diesem Commit zum ersten Mal in `lib/`
wirklich importiert, und genau dieses Paket hat im Juli den Android-Build
zerlegt. Die KGP-Warnung dazu steht unter „`maplibre_gl` ist eine Zeitbombe im
Build".

**Gesehen über eine Wegwerf-Probe**, die nur die Kartenfläche mountet, ohne
Supabase und ohne Anmeldung: der gebackene Stil trifft. Grüne Grundfläche,
sattere Parks, fast weiße Fahrbahnen mit sandfarbenem Saum, flache
Klötzchen-Häuser mit Umriss, keine einzige Beschriftung. Der Attributions-Knopf
unten rechts ist da und lässt sich nicht abschalten.

**Der Gerätelauf der App selbst blieb blockiert**, nicht technisch: URL und
Schlüssel für Supabase kommen über `--dart-define` und stehen bewusst nicht im
Repository, ohne sie zeigt die App die Startfehler-Seite. Genau die hat einen
Fehler offenbart, und der Rundgang danach einen zweiten:

- **Gelbe Doppellinien** im Text der Startfehler-Seite. `MaterialApp(home:
  ColoredBox(...))` hat keinen `Material`-Vorfahren, und beide Textstile setzen
  Farbe und Größe, aber keine `decoration`, also überlebt die der Ersatzschrift
  den Merge. Kein Test hat es gefunden, weil `takeException()` leer bleibt: es
  ist kein Fehler, es ist Flutters absichtlich grelle Ersatzschrift.
- **Zweite Stelle, für Nutzer sichtbar:** der Audio-Aktivierungsdialog. Er ist
  eine eigene Route im Overlay, das `Scaffold` des Startbildschirms steht daneben
  und nützt ihm nichts, und `DialogRoute` bringt selbst kein `Material` mit.
- **Der Nebeneffekt der Behebung ist der Merksatz:** ein `Material` ohne eigenen
  `textStyle` vererbt `theme.textTheme.bodyMedium` an jeden Text darunter, der es
  nicht selbst setzt. Wer ein `Material` einzieht, um die Doppellinie
  loszuwerden, holt sich Materials Typografie ins Haus, wenn er den Basisstil
  nicht ausdrücklich hinschreibt.
- **Nachgemessen, und eine naheliegende Annahme fiel:** die **Laufweite** kommt
  **nicht** durch. `letterSpacing` ist unter dem `Material` überall `null`, auch
  vor der Behebung, weil E-38 in `ThemeData.typography` sitzt und `bodyMedium`
  deshalb schon keine Laufweite mehr trägt. Durchgekommen ist ausschließlich
  `height: 1.43`. Wer „Materials Typografie" liest, muss wissen, welcher Teil
  davon in dieser App noch scharf ist.

### Fundstellen des Karten-Chrome: 41 von 138 waren falsch

Ein vollständiger Rundgang über die zehn Chrome-Dateien und ihre Testdatei, am
29.08.2026. **138 Fundstellen, 41 falsch**, also fast ein Drittel. Nur
Kommentartext geändert, kein Verhalten, Testzahl unverändert 1198. Der Nachweis
ist nicht der grüne Lauf: `git diff -U0`, gefiltert auf Zeilen ohne `//`, ist
**leer**, und die Dateilängen sind unverändert.

**Warum das kein Aufräumen war.** Fundstellen sind hier Vertragsfläche, die
nächste Sitzung liest sie **statt** der Quelle. Eine falsche Angabe wird nie
nachgeprüft, weil sie sich als belegt ausgibt.

**Der Versatz war uneinheitlich**, ein bis drei Zeilen, mal zu hoch, mal zu
tief. Es gibt keine Formel, jede Angabe muss einzeln aufgeschlagen werden. An
drei Stellen zeigte die Angabe auf die schließende Klammer statt auf die
Eigenschaft. Eine Vermutung zur Ursache, **nicht belegt**: im Lese-Repo liegen
mehrere Arbeitskopien mit eigener `screen-map.jsx`; wer gegen eine andere als
die in `CLAUDE.md` benannte liest, bekommt genau so einen wandernden Versatz.

**Zwei Funde sind keine Zahlen, sondern Aussagen**, und deshalb stehen
geblieben: `actBg` und `actText` zeigen buchstäblich richtig auf ihre
**Verwendungsstelle**, die Farbwerte selbst stehen sieben Zeilen höher. Und eine
Zahl trägt zwei Aussagen, von denen nur eine stimmt. Beides ist eine
Formulierungsfrage und gehört in einen eigenen Durchgang.

### Schritt 19 wurde vorgezogen

Das Top-Chrome des Kartenbildschirms entstand **vor** Schritt 12, weil dieser an
einer Architekturentscheidung hing und das Chrome über der Karte davon nicht
abhängt. Damit wurden **sieben von neun Tutorial-Schritten** voll baubar statt
vier (Korrektur 13 beschreibt den Stand davor). Dazu kamen vier neue Regeln ins
Prüfskript, die `lib/map/` bewachen, bevor es entsteht.

**Der Widerspruch, der hier stand, ist aufgelöst.** Dieser Absatz meldete bis
zum 15.12.2026, das Kästchen in der Liste unten stehe auf offen. Es steht dort
auf `[x]` („D-5 am 29.08.2026 abgeschlossen"), und das alte `HANDOFF.md`
(jetzt `docs/protocol/2026-08-bis-12.md`) zählt ihn ebenfalls als fertig.
Falsch war der Absatz, nicht das Kästchen.

- [x] 12. MapLibre mit gebackenem Style · [x] 13. Kamera-Verhalten
- [x] 14. Kompass-Rotation (am 31.08.2026 in zwei Teilen gebaut; am Gerät ungeprüft wie alles seit dem 29.08.2026) ·
  [x] 15. Cluster-Layer **und Antippen** (das Antippen am 31.08.2026 nachgezogen)
  · [x] 16. Einzel-Marker
- [x] 17. Münz-Proximity-Animation · [x] 18. 3D-Avatar (04.09.2026; WebView mit Three.js, und vorher zeigte die Karte den eigenen Standort überhaupt nicht)
- [x] 19. Top-Chrome (vorgezogen, D-5 am 29.08.2026 abgeschlossen) · [x] 20. Sammel-Erlebnis (02.09.2026; der Punkt-Tipp hatte gar keinen Empfänger, und die Ballons innerhalb von 150 Metern lagen zusätzlich im `IgnorePointer`)

## Phase 3, Fakt-Akte und Audio

### Schritt 21, was daran gemessen ist

Der größte einzelne Bildschirm des Neubaus bis hierher. 1421 → 1540 Tests, 41
plus 19 Mutationen, alle gefallen.

- **Der Zuschnitt kam aus einer Produktregel, nicht aus dem Plan.** Ein
  Ballon-Tipp führt **nicht** in die Akte: innerhalb von 150 Metern löst er das
  Sammeln aus, außerhalb zeigt er nur eine Mini-Kachel. Der Grund steht als
  ausdrücklicher Fix in der Quelle (`screen-map.jsx:2137-2142`): „ohne GPS NIE
  die Fakt-Detail-Seite direkt öffnen. Sonst könnte man durch Antippen aus
  1000 km Entfernung einen Fakt ‚lesen'". Es gab dort ein Schlupfloch, und ein
  Nutzer in Italien bekam einen München-Fakt vollständig angezeigt.
- **Die Akte ist deshalb ohne Einstieg gebaut**, und ein Test bewacht das: er
  durchsucht `lib/` nach der Route und fällt, sobald jemand einen Einstieg legt.
  Die Regel steht wörtlich an der Route. Öffnen darf sie erst Schritt 20.
- **Die Akte zeigt eine andere Kategoriefarbe als die Karte, und das ist
  Parität.** Die Quelle hat dort eine eigene, kleinere Tabelle
  (`screen-fact.jsx:245-249` gegen `KAT_MAP`), und für `kult`, `dark` und
  `kirche` gibt es in den erzeugten Sprachtabellen **gar keinen**
  `cat.`-Eintrag; wer die große Tabelle einsetzt, zeigt dem Nutzer den nackten
  Schlüssel. Sichtbare Folge: ein „Persönlichkeiten"-Fakt ist auf der Karte pink
  und in der Akte rot.
- **Zwei Anzeigefehler der Quelle sind nicht mitportiert.** Ohne Ortung schreibt
  sie buchstäblich „null entfernt" in die Pille, weil JavaScript das `null` in
  den String schreibt (`:395`), und der Ortsname hat „Passau" als fest
  verdrahteten Ersatzwert (`:394`), was der Mehrstädtigkeit widerspricht. Gebaut
  ist der Text, den die Quelle an derselben Bedingung wenige Zeilen später selbst
  wählt.
- **Zwei Sprachschlüssel über die Ergänzungs-Map (E-39)**, beide wortwörtlich
  aus der Quelle: `fact.fileNumber` steht in **beiden** Sprachkarten deutsch,
  weil die PWA „Akte #7" auch im englischen Modus so zeigt, genau wie
  `tour.step9.meta`. `fact.sourceMissing` hat in der Quelle beide Sprachen.
- **Aufräumarbeit, die Voraussetzung war:** `css_gradient_geometry.dart` ist von
  `features/identity/presentation/widgets/` nach `lib/core/widgets/` gezogen. Die
  Datei trug den Vermerk „sobald ein zweiter Bildschirm dieselbe Umrechnung
  braucht, zieht diese Datei um", und `project-structure.md:200` nennt genau
  diese Bedingung.

- [x] 21. Fact-Detail-Sheet · [x] 22. Collect-Reveal-Overlay (**war mit Schritt 20 bereits gebaut**, am 02.09.2026 nachgemessen, siehe unten)
- [!] 23. Akte-Interaktion (Zitat-Tap steht seit Schritt 21, der Rest gesperrt) · [ ] 24. Damals/Heute · [x] 25. Audio-Service (02.09.2026; „normal“ heißt im Paket 0,5 und nicht 1,0, und die Quelle hat einen echten API-Schlüssel ausgeliefert)
- [x] 26. Map-Audio-Kopplung (03.09.2026; der Hinweiston mit Hysterese, und die Ansage geht **nicht** über den Fakt-Vorleser)

### Schritt 18, der 3D-Avatar, und vorher zeigte die Karte den Standort nicht

2888 Tests (von 2838), 22 Mutationen, 21 gefallen, eine gleichwertig und
erklärt. Die Karte zeigt jetzt, wo man ist: eine Figur aus Three.js in einem
durchsichtigen WebView, geografisch verankert, mit Pulsring darunter.

**Der erste Fund war die Ausgangslage.** Erwartet hatte ich, eine 2D-Figur
durch eine 3D zu ersetzen. Nachgesehen: es gab **keine**. Kein
`myLocationEnabled`, kein Nutzermarker, und `DiscoveryAnchors.userMarker` trug
seit dem Tutorial einen Anker ohne Gegenstand. Der Avatar ist nicht der Ersatz,
er ist der erste eigene Standort auf dieser Karte.

#### Was aus der Quelle wörtlich übernommen ist

`three.min.js` (669.884 Bytes) und `tourist-character.js` (30.893 Bytes) liegen
unverändert in `assets/avatar/`, Prüfsummen gegen
`08_Flutter/assets/tourist/` abgeglichen. `index.html` ist neu.

**Die Zahl in diesem Dokument war falsch.** Hier stand „270 KB Assets"; gemessen
sind es **704 KB**, weil `three.min.js` allein 670 KB wiegt. Korrigiert.

**Und es ist die letzte UMD-Fassung, die three.js ausgeliefert hat.** Die erste
Zeile der Datei ist ihre eigene Warnung: deprecated ab r150, entfernt mit r160,
und dies *ist* r160. Neuere Fassungen liefern nur ES-Module.
`tourist-character.js` ist gegen das globale `THREE` geschrieben; ein Umstieg
heißt, die Figur neu zu schreiben, und das ist eine eigene Entscheidung. Steht
mit Lizenz in `assets/avatar/LICENSE-three.js.txt`.

#### Drei Zuschnitte, die das Ergebnis prüfbar machen

Ein `WebViewController` entsteht in **keinem** Widget-Test. Ohne Zuschnitt wäre
alles an diesem Schritt nur auf einem Gerät prüfbar. Herausgezogen sind
deshalb:

* **`avatar_motion.dart`** — wann gelaufen wird. Zwei reine Funktionen über
  zwei Ortungen und die Uhr, kein Zeitgeber, kein Zustand. Die Quelle und der
  eingefrorene Port lösen es mit `setTimeout` beziehungsweise `Timer` und
  `setState`; damit ist „nach 2,9 Sekunden läuft sie noch, nach 3,1 nicht mehr"
  ein Test über einen Zeitgeber statt über zwei Zahlen.
* **`avatar_bridge.dart`** — welcher JavaScript-Aufruf hinausgeht.
  `runJavaScript` meldet **keinen** Fehler des Skripts: wer die Funktion in der
  HTML-Datei umbenennt, bekommt eine stehende Figur und keine Meldung. Ein Test
  liest deshalb das Asset und prüft, dass es hält, was Dart aufruft.
* **`avatar_providers.dart`** — wer die Figur baut. Dieselbe Naht wie
  `MapProjectionDriver`, und sie ist mehr als eine Testhilfe: der Nutzermarker
  ist damit ohne WebView prüfbar, also seine Lage, sein Verschwinden und die
  Animation, die er weitergibt.

#### Der teuerste Fehler des Tages, und er hatte 88 Fehlschläge

Der Pulsring läuft über einen `AnimationController.repeat()`, und der wird
**nie fertig**. `pumpAndSettle` wartet darauf, dass nichts mehr aussteht. Ein
Ring, der immer läuft, lässt damit **jeden** Test hängen, der die App aufbaut:
gemessen 88 Fehlschläge in der ganzen Suite, alle mit „pumpAndSettle timed
out", und **keiner** mit einem Hinweis auf den Avatar.

Behoben mit derselben Sperre, die `fact_balloon_overlay.dart` für den Akku hat:
der Taktgeber läuft nur, solange der Marker sichtbar ist.

**Und die Mutation dazu hat zuerst überlebt.** Der naheliegende Test („ohne
Ortung läuft nichts") tötet sie nicht: ohne Ortung wird die Zeile gar nicht
gerufen, weil sie an der Antwort der Projektion hängt. Erst der Weg sichtbar →
unsichtbar prüft beide Richtungen. Das ist Muster 25 in einer neuen Gestalt:
ein Test, der Abwesenheit prüft, ohne dass die geprüfte Zeile überhaupt läuft.

#### Zwei Architekturregeln haben den Entwurf umgestellt, und beide zu Recht

Der Nutzermarker lag zuerst in `features/discovery/presentation/`. **Regel 18**
hat ihn abgelehnt: ein Feature sieht vom Karten-Host nur `map/domain/`. Der
Marker braucht aber die Figur, und die liegt wegen **Regel 19** in
`map/presentation/avatar/`.

Also liegt er dort, und die Nutzerposition kommt von außen herein — über
`app_routes.dart`, genau wie `mapSurface` und wie `HuntPill.userPosition`.
Regel 10 nennt das „an app-level composition adapter". Der Gewinn ist nicht
formal: dieses Widget kennt jetzt weder einen Provider für den Standort noch
ein Feature, es bekommt eine Koordinate und zeichnet eine Figur.

#### Eine Härtung, die die Quelle nicht hat

`onNavigationRequest` lässt nur das eigene Asset durch. Ein WebView ist ein
Browser, und dieser führt 700 KB fremdes JavaScript aus; heute lädt die Seite
nichts aus dem Netz, und ein Test hält das fest. Ändert das jemand, wäre der
Weg nach draußen offen, ohne aufzufallen.

#### Ein Fund, den erst die CI gemacht hat

Der Assettest verlangte eine Byte-Größe, und die ist bei einer Textdatei eine
Aussage über die Zeilenenden: lokal 30.893, auf dem Linux-Läufer 29.962, und
die Differenz von 931 sind genau die 931 CRLF-Zeilen der Datei. Der zweite
Anlauf mit der normalisierten Länge lag auch daneben, um 46 Zeichen, weil
`readAsStringSync().length` **Zeichen** zählt und nicht Bytes. Jetzt steht dort
die Zeichenzahl **und** ein Kennzeichen aus dem Inhalt. Neues Blindheitsmuster
29.

#### Was fehlt, und zwar mit Grund

* **Die Entfernungspille** über der Figur (`screen-map.jsx:658-669`,
  `:2974`). Sie zeigt die Entfernung zum nächsten Fakt. Es fehlen ein Provider
  „welcher Fakt ist der nächste" — heute rechnen das Audio-Beacon und
  Selbstsammeln jeder für sich — und eine Formatierung für Entfernungen, und
  die zweite ist eine Entscheidung über Einheiten und Wortlaut.
* **Die Einflug-Animation** (`touristDropIn`). Sie gehört zum ersten
  GPS-Empfang, also zu demselben Moment wie `skyFall` auf der Kameraseite, und
  wer sie ohne jene baut, lässt die Figur einfliegen, während die Kamera noch
  woanders steht.
* **Die Wahl der Fassung** (`male`/`female`). Aufgenommen als **E-84**.
* **Der Pulsring liegt in Flutter und nicht im WebView**, anders als die
  Vorlage. Kein Geschmack: eine CSS-Animation kann
  `MediaQuery.disableAnimations` nicht lesen.

### Schritt 47, zweite Hälfte: der Lesemodus

2838 Tests (von 2777), 26 Mutationen, alle gefallen. **Schritt 47 ist damit
fertig**, und die Kapitelkarte hat ein Ziel. Der Reiseführer hält jetzt vier
Zustände in einem Reiter, nicht drei: Regal, Deckel, Inhaltsverzeichnis,
Buchseite. Der Kopf der Quelldatei zählt drei, ihr `view` kennt vier
(`screen-wallet.jsx:1868-1905`), und die vier sind die richtige Zahl.

#### Blättern ist drei Gesten und ein Aufruf

Wischen, Tippen auf das linke oder rechte Seitendrittel, und die zwei Knöpfe
unten. Alle rufen dasselbe: den Nachbarn öffnen. Eine Buchseite kennt ihre
Nachbarn, mehr Zustand braucht es nicht.

**Die Reihenfolge ist nach Kennung sortiert und nicht nach Sammelzeit**, und
der Kommentar an der Quellenstelle nennt den Anlass: eine frühere Fassung
sortierte nach Leseverlauf, und weil das Öffnen den Verlauf ändert, führte
„Nächste" zurück auf die Seite davor. Uns kann das nicht passieren, aber aus
einem anderen Grund als dort: es gibt keinen Leseverlauf, „gesammelt ist
gelesen" (E-80).

#### Zwei Seitenzahlen, die verschiedene Dinge zählen

Die Kapitelliste zeigt „S. 7", die Buchseite darunter „1 / 4". Das sieht
widersprüchlich aus und ist es nicht: die erste ist die Seite **im Band** über
alle Kapitel, die zweite die Position **im aktuellen Zusammenhang**. Beide
stehen so in der Quelle (`:748`, `:1783`). Ein Test hält beide Zahlen fest.

#### Ein gemessener Defekt der Quelle, behoben

**Die Buchseite zeigt Zitat-Hochziffern, ohne eine Quellenliste zu haben.** Sie
gibt den Rohtext aus (`:1651`), also steht `[3]` mitten im Fließtext; darunter
kommt nur der Link „Mehr erfahren" (`:1671-1679`) und keine Liste. In der Akte
ist die Hochziffer richtig, dort steht die Liste darunter. Auf der Buchseite
verweist sie auf nichts.

Behoben, ohne dass es eine Wortlaut-Entscheidung braucht: es wird nichts
erfunden, sondern etwas weggelassen. Das Entfernen gab es schon, für die
Sprachausgabe (Schritt 25), als private Funktion in `spoken_fact_text.dart`.
Sie liegt jetzt als `factTextWithoutReferences` in
`features/facts/domain/fact_prose.dart`, mit **einer** Definition und zwei
Verbrauchern.

#### Zwei Umzüge in die Domäne, beide aus demselben Grund

`isRealProse` lag in `features/facts/presentation/cited_text.dart`. Der
Lesemodus braucht es, und Regel 8 verbietet jedem Feature den Import aus dem
`presentation` eines anderen. Dasselbe Muster wie bei `spoken_fact_text.dart`
in Schritt 25, dessen Kopf die Begründung schon trägt: reines Dart auf einer
Zeichenkette gehört in die Domäne. `cited_text.dart` gibt beides weiter nach
außen, damit die Akte und ihre Tests unverändert bleiben.

#### Was nicht gebaut ist, und warum jeweils

* **Die Frage-Leiste „Frag Claude"** (`:1685-1755`). Sie schickt Fakt und Frage
  an die Anthropic-Schnittstelle, führt ein Kontingent von zehn Fragen und
  braucht einen Schlüssel. Laufende Kosten, ein Geheimnis und ausgehende
  Nutzerdaten: nach `docs/ai/escalation.md` eine Entscheidung des Eigentümers.
  Aufgenommen als **E-83**.
* **Der Link „Mehr erfahren"** (`:1671-1679`). Bräuchte `url_launcher`. Genau
  dieselbe Lage wie bei der Quellenliste der Akte, und dieselbe Antwort: ein
  Ding, das wie ein Link aussieht und keiner ist, wäre die schlechtere Hälfte.
* **Die Wiedergabeliste beim Vorlesen** (`:1551-1559`). Die Quelle legt die
  ganze Blätterfolge in den Abspieler. `SpeechService` kennt einen Text und
  keine Liste; der Knopf liest **diese** Seite vor. Weniger, aber nichts
  Falsches, und der Knopf tut etwas.
* **Die Leseposition** (`:1420-1435`). Hängt an einem Leseverlauf mit
  Zeitstempeln, siehe E-80.
* **Die Tastaturbedienung** (`:1438-1447`). Die einzige der vier Gesten, die
  hier nichts hinzufügt: die Quelle läuft im Browser.
* **Die Reiterleiste bleibt stehen**, anders als in der Quelle (`:1919`).
  Aufgenommen als **E-82**, weil es sichtbar ist.

#### Die Initiale schwimmt nicht, und das ist eine Grenze von Flutter

`float: left` (`:1648`) lässt die ersten zwei Zeilen um den großen Buchstaben
herumlaufen. Flutters Textsatz kennt kein Umfließen; es gäbe es nur mit einem
eigenen `RenderObject`. Die Initiale steht deshalb **in** der ersten Zeile, in
ihrer Größe und ihrer Farbe.

#### Ein Fund über Farben, den man leicht als Nachlässigkeit liest

Der Lesemodus setzt sich drei eigene Marken-Konstanten (`:1562`). Zwei sind die
CSS-Variablen, die dritte nicht: `BRAND_DK` ist `#B82707`, `FactColors.redDark`
ist `#A82508`. Nachgesehen, woher das kommt: `#B82707` ist `--brand-dk` in den
**Entwurfsdateien** des Reiseführers (`variants.html:15`,
`wallet-final.html:12`, `wallet-variants.html:12`), `#A82508` in `styles.css`,
und jeder andere Bildschirm nimmt die Variable. Der Reiseführer trägt den Wert
seines Prototyps weiter.

Genommen ist `#B82707`, und zwar nicht aus Paritätstreue: derselbe Wert steht
seit Schritt 45 als dritte Stützstelle in `libraryHeaderColors`, wo er eine
sichtbare Verlaufsfläche ist. Zwei verschiedene Rot-Dunkel in einem Bildschirm
wären schlechter als eines, das um vier Prozent von der Variable abweicht.

#### Und ein Zeichensatz-Unterschied, der kein Fehler ist

Die Karte nimmt `CAT.emoji` (🏛), der Reiseführer `WalletCats.glyph` (§). Zwei
Zeichensätze für dieselben Kategorien, und die Quelle benutzt sie getrennt: das
Emoji auf dem Ballon, das Schriftzeichen im Buch. Der erste Testlauf ist genau
darüber rot geworden, weil die Erwartung das Emoji trug.

### Schritt 47, erste Hälfte: das Inhaltsverzeichnis

2734 → 2769 Tests, zwölf Mutationen, alle gefallen. **Schritt 47 ist
damit nicht fertig**, sondern wie Schritt 49 aufgeteilt: die Kapitelliste
steht, der Lesemodus ist der Rest. Eine Kapitelkarte ist deshalb tippbar
und ohne Ziel.

Der Reiseführer hat jetzt drei Zustände in einem Reiter, genau wie der
Kopf von `screen-wallet.jsx` sie aufzählt: Regal, Buchdeckel,
Inhaltsverzeichnis. Der Bildschirm hält dafür **zwei** Felder,
`_openCityKey` und `_view`, und das ist kein Zierrat: der Weg vom
Inhaltsverzeichnis zurück führt auf den Deckel **derselben** Stadt, und
mit einem Feld müsste die Stadt mitgeschleppt werden. Ein Test hält genau
diesen Weg fest.

#### Zwei Unterschiede, die gleich aussehen und keine sind

* **Ein Kapitel, für das die Stadt keine Fakten hat, fehlt ganz**
  (`.filter(ch => ch.allCatFacts.length > 0)`).
* **Ein Kapitel ohne gesammelten Fakt steht da**, auf 45 Prozent
  Deckkraft, trägt „noch nicht entdeckt" statt seines
  Namens und nimmt keinen Tipp an.

Der Kopf der Quelldatei nennt das Prinzip dahinter: „Lücken-Counter
auf jeder Ebene". Ein Kapitel, das man nicht sieht, weckt keinen
Ehrgeiz; eines, das es in dieser Stadt nicht gibt, wäre eine Lüge.

#### Zwei Zahlen, die nach Fehlern aussehen

* **Die römische Zahl zählt über alle sechs Kapitel, nicht über die
  sichtbaren.** `wltToRoman(idx + 1)` mit `idx` **vor** dem Filter. Eine
  Stadt, die nur Mythos-Fakten hat, zeigt ein einzelnes Kapitel
  „III". Das ist die Kennung des Kapitels im Band und keine
  laufende Nummer der Liste.
* **Die Seitenzahl läuft über die gesammelten Fakten, nicht über alle.**
  Ein Kapitel ohne Gesammeltes verbraucht keine Seite, das nächste fängt
  auf derselben an. Die Buchmetapher zu Ende gedacht: das Buch enthält,
  was man gelesen hat, und wächst mit dem Sammeln.

Beide sind mit einer Mutation festgenagelt, weil ein späterer „Fix" sie
sonst lautlos verschöbe.

#### Was beim Bauen überrascht hat

* **Die Kategorietabelle ist jetzt erzeugt, und die Reihenfolge stand
  vorher von Hand da.** `libraryCategoryOrder` war eine abgeschriebene
  Liste aus Schritt 46; bei einer siebten Kategorie wäre sie stumm
  veraltet. Sie kommt jetzt aus `wallet-colors.jsx`, und das Werkzeug
  bricht ab, wenn Tabelle und Reihenfolge Löcher bekommen. Vierter
  Eintrag der Registrierung, dritter auf derselben Quelldatei.
* **Der Schlüssel steht in der Quelle zweimal**, als Kartenschlüssel und
  als Feld `key` im Objekt. Das Werkzeug prüft jetzt, dass beide gleich
  sind: liefen sie auseinander, könnte niemand sagen, welche Seite falsch
  ist.
* **Der Rückfall `t('cat.' + key) || c.kategorie` ist wieder toter Code**,
  wie bei E-63 und E-73, **richtet hier aber keinen Schaden an**: alle
  sechs Schlüssel existieren in beiden Sprachen. Nachgezählt statt
  behauptet, mit einem Test über alle sechs.
* **Und dabei fiel das Argument für E-78 auf:** die Namen für drei der
  fünf zusammengefalteten Kategorien liegen schon übersetzt vor. Die
  Inhaltsentscheidung kostet damit höchstens zwei Wortlaute.

### Schritt 46, das Cover, und zwei Städte haben gar keine Silhouette

2716 → 2734 Tests, vierzehn Mutationen. Damit steht der zweite der drei
Zustände von `screen-wallet.jsx`: aus dem Regal führt ein Tipp auf den
Buchrücken in den Buchdeckel und von dort zurück. Der Knopf „Alle Kapitel"
bleibt ohne Ziel, das ist Schritt 47.

**Der Wechsel ist Zustand und keine zweite Route.** `WalletScreen` hält `view`
und `cityKey` als React-State, und E-25 hat die öffentliche Routenfläche auf
sieben Pfade festgelegt. Dieselbe Bauform wie `ChallengesPage`.

#### Der größte Fund: die Silhouetten sind unvollständig

`WltCityIllustration` hat genau **drei** Zweige, für München, Rom und
Regensburg, danach einen Rückfall. **Passau und Weimar bekommen den
Rückfall**, obwohl sie in `WalletCities` eine eigene Palette haben, in der
Regalfolge stehen und Fakten tragen. Das ist kein Versäumnis des Neubaus, es
ist der Stand der Quelle: die Silhouetten sind Handarbeit, und für zwei der
fünf Pilotstädte hat sie noch niemand gezeichnet. Weil die Farben aus der
Palette kommen, sieht der Rückfall trotzdem nach der jeweiligen Stadt aus.

#### Die Paketfrage ist bewusst nicht gestellt worden

Die Quelle ist wörtliches SVG, und `flutter_svg` wäre der offensichtliche Weg.
Es ist **nicht** freigegeben, und ein neues Paket ist eine Entscheidung des
Eigentümers. Für vier Zeichnungen aus Rechtecken, Kreisen, Ellipsen, Linien und
quadratischen Kurven braucht es keins; alles davon kann `Canvas`.

**Wo die Frage wieder aufkommt, steht im Kopf von
`library_illustrations.dart`:** sobald eine sechste Stadt eine eigene
Silhouette bekommen soll. Eine SVG-Datei je Stadt ist besser zu pflegen als ein
Painter je Stadt, und mehrstädtisch wächst genau diese Zahl. Heute wäre das
Paket ein Vorgriff, morgen ist es vielleicht die richtige Antwort.

#### Was beim Bauen überrascht hat

* **Die Geometrie steckte in einem Attribut.** `preserveAspectRatio="xMidYMax
  slice"` heißt: **größerer** Maßstab, waagerecht mittig, senkrecht **unten**.
  Mit `contain` stünde die Silhouette in der Luft, mit mittiger senkrechter
  Ausrichtung verschwände die Häuserzeile aus dem Bild. Zwei Mutationen prüfen
  genau diese zwei Verwechslungen.
* **Die Türme sind nicht symmetrisch, und zwar beide gleich unsymmetrisch.**
  Die Kuppel der Frauenkirche greift auf jeder Seite zwei Pixel über den
  Schaft; die Spitze des Regensburger Doms greift **nur links** vier Pixel
  über und endet rechts an der Schaftkante. Zweimal derselbe Versatz an zwei
  Türmen, also die Quelle und kein Zufall. Beim Zusammenfassen der zwei
  ausgeschriebenen Türme in eine Funktion sind zuerst fünf Koordinaten um
  einen Pixel verrutscht, weil die Ableitung aus der Mitte plausibel aussah;
  nachgerechnet gegen **beide** Türme fiel es auf.
* **Eine Pflichtmutation hat überlebt, und der Grund war Muster 18.** Die
  Zusicherung für die 58 Prozent Bildhöhe lautete
  `closeTo(844 * LibraryCoverView.illustrationHeightFactor, 0.01)`, las also
  auf beiden Seiten dieselbe Konstante. Jetzt steht dort die Zahl 489,52 aus
  der Quelle, plus eine eigene Zusicherung auf die Konstante. Danach fielen
  0,50 **und** 0,60.
* **Das `data-cover-interactive`-Attribut der Quelle braucht keine
  Entsprechung.** Sie stapelt Zeiger-Ereignisse und muss `stopPropagation`
  rufen; in Flutter gewinnt der innerste Erkenner von selbst. Der Test hängt
  deshalb am Verhalten („ein Tipp auf Zurück öffnet nicht die Kapitel") und
  nicht an einer Umsetzung.
* **Fünf Kategorien fallen still in „Historisch"**, siehe E-78. Aufgefallen
  beim Bau der einen Kennzahl „Kapitel", die auf dem Cover steht.

### Schritt 45, der Reiseführer, und die Quelle gruppiert nach Luftlinie

2630 → 2688 Tests, acht Mutationen, alle gefallen. Gebaut ist der erste der
drei Zustände, die der Kopf von `screen-wallet.jsx` aufzählt: **Bibliothek**,
also Kopfkarte, Bücherregal und Trophäenzeile. Stadt-Band (Schritt 46) sowie
Kapitel und Lesemodus (Schritt 47) folgen; ein Buchrücken ist deshalb heute
tippbar und ohne Ziel, dieselbe Bauform wie die Fakt-Akte in Schritt 21.

**Der Bildschirm gehört `collection` und nicht `library`.** Das war am
31.08.2026 entschieden (`lib/features/README.md`, ADR-006) und ist beim Bauen
nicht wieder aufgemacht worden.

#### Die Abweichung, die den Schritt geprägt hat

`wltCityKey` fragt `detectCity(lat, lng)`, und das ist eine
Nächster-Nachbar-Suche über zwölf Stadtmitten **ohne Entfernungsgrenze**. Ein
Fakt in Paris landet bei Heidelberg, `f.ort` wird nie erreicht, und die
Stadt-Trophäen kommen aus einer anderen Quelle als die Bände. Gruppiert wird
deshalb nach `FactCity.slug`, der Spalte in der Normalisierung von
`public._slugify`. Alles dazu in E-75 und im Kopf von `library_city_key.dart`.

**Wichtig für die Zukunft:** damit entsteht **keine** sechste
Stadtschlüssel-Variante. Genau das ist die Falle von E-56, und `FactCity.slug`
liegt seit Schritt 4 im Repository. Wer hier eine eigene Normalisierung
schreibt, macht E-56 schlimmer.

#### Vier weitere Funde derselben Datei

* **E-73**, dreißig von sechsunddreißig Trophäen zeigen ihren rohen Schlüssel.
* **E-74**, die Schlagzeile zeigt das Doppelte der gesammelten Fakten.
* **E-76**, 410 Zeilen toter Code, darunter ein Buchrücken, der **nicht** der
  gebaute ist.
* **E-77**, im dunklen Theme sind alle Trophäen-Beschriftungen unlesbar.

Drei davon sind behoben oder nicht nachgebaut, E-76 ist nachgebaut wie er ist.

#### Was beim Bauen überrascht hat

* **Der eigene JS-Leser konnte den Schlüssel `münchen` nicht lesen.**
  `_identifier()` in `tool/generate_curated_data.dart` nahm nur
  `[A-Za-z0-9_$]`, las bei `münchen:` das `m` und meldete „Kein `:` nach dem
  Schlüssel". Das war **laut** und nicht still, der Leser hat sich also
  richtig verhalten. Erlaubt ist jetzt `U+00C0` bis `U+024F`, also Latin-1
  und Latin Extended-A/B; alles darüber wirft weiter.
* **Zwei Einträge der Registrierung auf derselben Quelldatei.** Trophäen
  gehören `progression`, Städte gehören `collection`. Ein gemeinsamer
  Ausgabepfad hätte ein Feature das Datum des anderen importieren lassen. Die
  Datei wird deshalb zweimal gelesen. Die Nebenwirkung aus Schritt 49 ist damit
  ein drittes Mal aufgetreten, diesmal nicht in der Zahl der Dateien, sondern
  in der Zahl der Blöcke je Datei: die Ersatz-PWA im Test braucht jetzt beide.
* **Der gestrichelte Rahmen war schon einmal gebaut.** Flutter hat keinen, und
  `challenge_setup_view.dart` trug seit Schritt 34 einen privaten Maler. Der
  Leerplatz des Regals ist die zweite Stelle, Regel 8 verbietet den Zugriff auf
  die Presentation eines anderen Features, und eine zweite Abschrift wäre genau
  das Muster, an dem dieses Repository sonst zu suchen anfängt. Ausgelagert nach
  `core/widgets/dashed_border_painter.dart`, mit `BorderRadius` statt eines
  einzelnen Radius, weil ein Buchrücken ungleiche Ecken hat.
* **`aria-label` ersetzt den Inhalt, es ergänzt ihn nicht.** Ohne
  `excludeSemantics: true` lagen Titel, Zähler und Bandnummer als eigene Knoten
  unter dem Satz, und ein Screenreader hätte beides vorgelesen. Der Test hat es
  gefunden, weil die Beschriftung ein angehängtes `\n` trug.
* **Der Fehlerzustand ließ sich nur mit einem `Error` prüfen, nicht mit einer
  `Exception`.** `defaultRetry` wiederholt zehnmal über rund 38 Sekunden und
  nimmt nur `Error` und `ProviderException` aus. Mit einer `Exception` wechselt
  der Zustand zwischen Fehler und Ladekreis, und jeder Zeitgeber überlebt das
  Testende. Das ist keine Testklemme, sondern das Verhalten am Gerät, und es
  steht schon bei `factOverlayProvider`.
* **Der Ladezustand war im ersten Bild schon vorbei.** Ein `async`-Override ist
  nach dem ersten Mikrotask fertig, und `pumpWidget` führt Mikrotasks aus.
  Nötig ist ein `Completer`, der nie erfüllt wird, wie in `fact_page_test.dart`.

### Der goldene Ballon, 03.09.2026

Nicht Teil der 50 Schritte, aber er schließt eine Lücke, die Schritt 22
aufgemacht hat: seit dem Sammel-Speicher weiß die App, welcher Fakt gesammelt
ist, und auf der Karte sah man es nicht. 2594 → 2599 Tests, fünf Mutationen.

**Der Auslöser stand seit Schritt 16 in `fact_balloon_images.dart`** und lautete
„das erste Feature, das den Sammelzustand kennt". Er ist am 02.09.2026
eingetreten, die Zeichenarbeit kam einen Tag später.

Der goldene Ballon der Quelle ist vollständig belegt (`screen-map.jsx:2147-2181`)
und musste nicht erfunden werden: Radialverlauf `#EAD58E → #B0974A → #6E5826`
mit Mitte bei 35/28 Prozent, `saturate(0.62)`, Rahmen `rgba(240,220,150,0.55)`,
drei Schatten, ein grüner Haken oben rechts, das Emoji auf 0,8 Deckkraft und
`grayscale(0.38)`, dazu ein bräunlicher Bodenschatten mit **kräftigeren**
Deckkraftstufen als der ungesammelte.

**Zwei Stellen, an denen die Übersetzung von CSS nach Canvas nicht wörtlich
ist:**

* `filter: saturate(0.62)` am Kopf ist ein `Paint.colorFilter` und keine eigene
  Ebene. Der Filter wirkt auf die Farben genau eines Zeichenbefehls, und mehr
  braucht ein Kreis nicht. Beim **Emoji** geht das nicht: ein `TextPainter`
  malt mehrere Befehle, dort ist eine `saveLayer` nötig, und sie trägt
  gleichzeitig die Deckkraft.
* Der Haken ist 17 und nicht 14 Pixel breit. CSS rechnet mit
  `box-sizing: content-box`, die 14 sind der Inhalt, der 1,5 Pixel breite
  weiße Rahmen kommt darauf.

**Der Sammelzustand entscheidet über zwei Dinge, und sie müssen zusammenpassen:**
das Bild (über die Stil-Kennung) und das Feld `MapOverlayPoint.state`. Das Feld
liest `factProximityOf`, um gesammelte Fakten von der Näherungsanimation
auszunehmen, und das ist genau das Verhalten der Quelle: „gold coins animate
via CSS only" (`screen-map.jsx:2245-2246`). Ein Test hält beide Richtungen
zusammen, weil ein halber Umbau einen goldenen Ballon ergäbe, der trotzdem
wächst.

**`factOverlayProvider` beobachtet die Sammlung jetzt mit `watch`.** Ein
Sammelvorgang lässt die Überlagerung damit neu entstehen, und der
Kartenbildschirm schickt sie über den Plattformkanal. Das ist derselbe Preis,
den die Quelle mit ihrem Neuzeichnen zahlt, und er fällt höchstens so oft an,
wie jemand sammelt.

### Schritt 31 war schon gebaut, und Schritt 32 ist an E-19 gefallen

Am 03.09.2026 nachgemessen, beim Suchen nach dem nächsten freien Schritt.

**Schritt 31, die Hinweis-Ökonomie, steht vollständig.** Sie ist mit den
Schritten 36 und 37 mitgekommen, ohne dass jemand das Kästchen gesetzt hat.
Nachgewiesen an vier Stellen: `huntHintCosts` in
`challenges/domain/hunt_hints.dart` hält `[0, 20, 30]` wie
`screen-map.jsx:1031`, `HuntRun.unlockHint` addiert den Betrag auf
`hintCostSpent` der Station statt ihn vom Konto abzuziehen (wie
`app.jsx:927-935`), `HuntRun.solveStop` rechnet
`max(0, pointsAwarded - hintCostSpent)` (wie `app.jsx:908-909`), und
`hunt_pill.dart:443` hängt den Knopf „Tipp freischalten" daran. **Fünfter
Fall**, in dem Kästchen und Wirklichkeit auseinanderliegen, nach 19, 15, 23
und 22.

**Schritt 32, Punkte gegen Coins, ist dagegen gesperrt, und zwar durch eine
Antwort, die es damals noch nicht gab.** Der Schritt besteht in der Quelle aus
drei Zeilen, und alle drei bestimmen im Client einen gutgeschriebenen Betrag:

* `screen-challenge.jsx:4364`: `onAwardCoins(Math.floor(score / 8))`, also der
  Umtauschkurs 8 Punkte je Münze am Ende einer Jagd.
* `puzzle-sheet.jsx:585`: `onAwardCoins(netCoins)` nach einem gelösten Rätsel.
* `screen-map.jsx:3542`: `onAwardCoins(-cost)`, eine **negative** Gutschrift.

`onAwardCoins` selbst ruft `Storage.addCoins(n)` und `Api.addCoins(userId, n)`
(`app.jsx:766-773`). **Genau diese Bauform hat Dairen mit E-19 verworfen:** „der
Client rechnet keine Zeit, an der eine Belohnung hängt", Zwillingsregel zu „der
Client bestimmt nie einen gutgeschriebenen Betrag". Am 31.08.2026 stand der
Schritt als frei in der Liste, weil die Antwort noch nicht vorlag; sie kam am
selben Abend.

**Was der Schritt bräuchte, um baubar zu werden**, steht damit fest und ist
eine Entscheidung des Eigentümers, nicht eine Frage der Umsetzung: ein
serverseitiger Abschluss der Jagd, der den Umtauschkurs kennt und die Münzen
selbst bucht. Das ist dasselbe Buchungsjournal, das J-C für das Sammeln
verlangt (`coin_ledger`), und dieselbe Stufe 3. Bis dahin kann der Neubau die
Punkte **anzeigen** und nichts verbuchen, genau wie bei E-19 für das
Sitzungsende festgehalten.

### Schritt 26, der Audio-Beacon, und die Hysterese ist der Kern

2593 Tests, vierzehn Mutationen, alle gefallen. Wer im Fakt-Finder-Modus mit
eingeschaltetem Audio-Guide an einem Fakt vorbeikommt, hört einen Ton und
danach „Alter Peter, 80 Meter, auf 2 Uhr".

Gebaut sind `lib/services/audio/` (Vertrag, `audioplayers`-Adapter, Provider),
**Regel 26** als fünftes Heimatverzeichnis für ein Vendor-SDK,
`fact_audio_beacon.dart` mit der reinen Regel und `FactBeaconNotifier` als
Auslöser am Ortungsstrom. Der Hinweiston selbst ist unverändert aus
`02_Frontend/app/assets/beacon.mp3` übernommen.

#### Die Hysterese ist leicht zu übersehen und der eigentliche Inhalt

Der Ton kommt unter **150** Metern, der Merkzustand fällt erst über **200**.
Dazwischen passiert nichts. Wer die zweite Zahl auf die erste zieht, weil zwei
Grenzen für dieselbe Sache wie ein Versehen aussehen, baut genau den Fehler,
den die Spanne verhindert: jemand, der an der Grenze steht und sich um zwei
Meter bewegt, bekäme alle fünf Sekunden denselben Ton.

Dazu kommt die Fünf-Sekunden-Sperre, und die steht **vor** der Suche: höchstens
ein Ton je Fenster, nicht einer je Fakt.

#### Die Ansage läuft nicht über den Fakt-Vorleser, und das ist der Punkt

Die Quelle schiebt für ihre Ansagen eine Fakt-Attrappe mit leerem Titel in
ihren Spieler, weil ihr `AudioPlayer` den laufenden Fakt selbst hält. Ihr
eigener Kommentar nennt die Folge: „passing { titel: '' } made MiniPlayer pop
up with an empty title for every beacon" (`audio-player.jsx:347-348`). Im
Neubau hält `factSpeechProvider` den Fakt und `SpeechService` spricht nur Text;
der Beacon spricht deshalb **am Dienst vorbei am Fakt-Zustand**, und der
Kopfhörer-Knopf in der Akte bekommt davon nichts mit. Genau dafür war die
Trennung aus Schritt 25 da.

#### Drei Eigenheiten des Pakets, wieder im Quelltext nachgelesen

1. **Der Pfad trägt kein `assets/`**, `AudioCache` setzt seinen eigenen Präfix
   davor. Wer ihn mitschreibt, sucht unter `assets/assets/…`.
2. **`play` nimmt die Stereo-Verteilung als Parameter mit.** Ein `setBalance`
   davor wäre ein zweiter Kanalaufruf ohne Wirkung.
3. **Die Bedeutung von `balance` passt genau auf die Quelle**, `-1` links bis
   `1` rechts, und die Quelle rechnet `Math.sin(bearing)` auf denselben
   Bereich. Hier gibt es **nichts** umzurechnen, anders als bei der
   Sprechgeschwindigkeit in Schritt 25. Das ist der Grund, warum jede
   Eigenheit einzeln nachgelesen gehört, statt von der einen auf die andere zu
   schließen.

**Und eine vierte, die einen Testlauf gekostet hat:** der Konstruktor von
`AudioPlayer` greift sofort auf den Plattformkanal zu. Der Adapter legt seinen
Spieler deshalb erst beim ersten Ton an. Das ist auch die bessere Bauform: die
App belegt beim Start keine Audio-Ressourcen für ein Merkmal, das die meisten
nie einschalten. Aufgefallen ist es, weil `bootstrap_test` **ohne jede
Fehlermeldung** rot wurde.

#### Was aus Schritt 26 bewusst fehlt

**Der Tour-Zweig** (`screen-map.jsx:2721-2733`), der im Tour-Modus den nächsten
ungesammelten Stopp vorliest. Er braucht `tourRoute` und `tourReady`, also
Phase 6.

**Die Kopfhörer-Verteilung ist gebaut, aber nicht einschaltbar.** Die Quelle
verteilt nur bei `Storage.getHeadphoneMode()`, und diese Einstellung hängt am
Einstellungs-Bildschirm wie die Sprechgeschwindigkeit (E-71). Der Weg ist
durchgezogen und geprüft, der Schalter fehlt; ohne ihn klingt der Ton mittig.

### Schritt 25, der Audio-Dienst, und die Zahl 1,0 wäre die schnellste Stufe

2539 Tests, vierzehn Mutationen. Der Audio-Modus hat nach vier Tagen seinen
ersten Abnehmer: die Fakt-Akte hat einen Kopfhörer-Knopf, und wer den Modus
eingeschaltet hat, bekommt den Fakt beim Öffnen von selbst vorgelesen.

Gebaut sind `lib/services/speech/` mit Vertrag, Geräte-Adapter und Provider,
`spokenFactText` in der Fakt-Domäne, `factSpeechProvider` als Naht zwischen
„welcher Fakt" und „was tut die Sprachausgabe", und **Regel 25**, die
`flutter_tts` auf sein Heimatverzeichnis festnagelt, mit zwei Verstoß- und
einer Gegenprobe wie die Regeln 21, 22 und 24.

#### Vier Eigenheiten des Pakets, alle im Quelltext nachgelesen

Sie sind der Grund, warum es den Adapter gibt und nicht einen direkten Aufruf.
Jede einzelne wäre am Gerät ein Fehler, den kein Widget-Test zeigt.

1. **„Normal" ist im Paket `0.5` und nicht `1.0`.** Die Doku am
   `setSpeechRate` sagt „0.0 (slowest) to 1.0 (fastest)", der Android-Teil
   rechnet `rate * 2.0f` mit dem eigenen Kommentar „Android 1.0 is mapped to
   flutter 0.5" (`FlutterTtsPlugin.kt:390-396`), und auf iOS geht der Wert
   unverändert an `AVSpeechUtterance.rate`, dessen Normalwert ebenfalls `0.5`
   ist. **Die Quelle rechnet umgekehrt**, dort ist `1.0` normal
   (`audio-player.jsx:262`, Rückfall `1.0` in `storage.jsx:168`). Wer die Zahl
   unbesehen übernimmt, bekommt die schnellste Stufe. Der Vertrag trägt
   deshalb die menschliche Einheit, der Adapter rechnet um.
2. **Es gibt kein `resume()`.** Fortgesetzt wird durch ein erneutes `speak`:
   iOS ruft dann `continueSpeaking()` und ignoriert den Text, Android setzt an
   der gemerkten Stelle fort, **aber nur wenn derselbe Text kommt** („Ensure
   the text hasn't changed"). Der Adapter merkt sich den Text; ohne das wäre
   `resume` auf Android ein Neustart des Vortrags.
3. **Anhalten ist auf Android nachgebaut**, über `onRangeStart()`, und
   deshalb erst ab SDK 26. Auf älteren Geräten setzt es von vorn fort. Eine
   Eigenschaft der Plattform, nicht zu reparieren, aber zu wissen.
4. **`awaitSpeakCompletion` bleibt aus**, damit `speak` zurückkehrt, sobald
   der Text übergeben ist. Nebenwirkung: der Android-Teil setzt sein internes
   `speaking` dann nie auf `true`, und die Sperre, die einen zweiten `speak`
   verwerfen würde, greift nie. Wer die Einstellung einschaltet, muss sie
   mitbedenken.

#### Zwei Defekte der Quelle, die nicht mitgebaut sind

**Der Vorlesetext enthält die Zitat-Hochziffern.** `buildFullText` schickt den
Rohtext an den Sprecher, und der Bestand trägt sie als `[3]`. Was die
Sprachausgabe daraus macht, ist in jeder Variante unbrauchbar: „Der Turm
**drei** wurde" oder „Der Turm **Klammer auf drei Klammer zu** wurde".
`audio.dialog.body` sagt, für wen dieser Modus gebaut ist: für blinde und
sehbehinderte Nutzer. Für sie ist der Vortrag nicht die Beigabe zum Text,
sondern der Text. `spokenFactText` entfernt sie samt dem Leerraum davor; es
wird nichts erfunden, sondern etwas weggelassen, das nicht zum Sprechen
gedacht war.

**Ein fehlender Titel wird mitgesprochen.** Die Quelle legt `fact.titel`
bedingungslos in die Liste (`const parts = [fact.titel]`), und bei einem Fakt
ohne Titel liest die Sprachausgabe wörtlich „undefined" vor, danach einen
Punkt.

**Und die Akte vergleicht den falschen Schlüssel.** `isCurrent` in
`screen-fact.jsx:136` prüft `audioState.fact.titel === fact.titel`, also den
**Titel**. Zwei Fakten mit gleichem Titel gelten damit als derselbe, und die
drei Ansage-Aufrufe der Quelle schieben Attrappen mit leerem Titel in den
Zustand, die zu jedem titellosen Fakt passen. `FactSpeechStatus` vergleicht
die `FactId`.

#### Die iOS-Gestensperre wird nicht nachgebaut

Die Quelle hängt zwei globale Lauscher auf `touchend` und `click`, nur um zu
wissen, ob sie überhaupt sprechen darf, und überspringt das Vorlesen sonst
(`audio-player.jsx:41-50`, `screen-fact.jsx:120-121`). Der Kommentar nennt den
Grund: „speechSynthesis.speak() ohne vorherige User-Geste wird auf iOS Safari
stillschweigend verworfen". **Das ist eine Regel des Browsers und keine der
Plattform.** `AVSpeechSynthesizer` und `TextToSpeech` verlangen keine Geste.
Die Sperre nachzubauen hieße, das Vorlesen beim ersten Öffnen ohne Grund
ausfallen zu lassen, und genau dieses erste Öffnen ist der Fall, für den der
Modus gebaut ist.

#### Drei Dinge, die erst beim Bauen aufgefallen sind

1. **Riverpod verbietet, einen Provider im Lebenszyklus eines Widgets zu
   ändern**, und `fireImmediately` ruft den Hörer synchron in `initState`. Die
   Fehlermeldung nennt `initState` ausdrücklich. Das Vorlesen läuft deshalb
   über `addPostFrameCallback`, und der erste Testlauf hat es gezeigt: der
   Fehler ging in die abgekoppelte Arbeit, und der Vortrag blieb aus.
2. **Der Audio-Modus musste umziehen**, von
   `features/settings/presentation/notifiers/` nach
   `features/settings/application/`. Sein erster Verbraucher sitzt in einem
   anderen Feature, und Regel 8 verbietet den Import aus fremdem
   `presentation`. Derselbe Zwang wie bei `fact_providers.dart`, eine
   Verschiebung ohne Verhaltensänderung.
3. **`didUpdateWidget` legte bei jedem Wechsel der Kennung ein weiteres
   Abonnement an**, ohne das vorige zu schließen. Aufgefallen beim Nachsehen,
   warum eine Mutation überlebt hat.

#### Zwei überlebende Mutationen, und beide waren blinde Tests von mir

**Die erste:** `_guard` von `on Object` auf `on Exception` zu ändern brach
nichts. Der Test dazu setzte `failWith`, aber nicht `failEverything`, und der
Doppelgänger wirft nur, wenn das zweite Feld gesetzt ist. Es warf also gar
nichts. Muster 5 des Blindheitskatalogs.

**Die zweite ist die lehrreichere:** den Vermerk gegen doppeltes Vorlesen zu
entfernen brach nichts, weil der Fakt-Provider im Test mit einem **festen
Wert** überschrieben war. Ein fester Wert meldet genau einmal, und dann liest
die Seite mit und ohne Vermerk einmal vor. Zwei zusätzliche `pump()` helfen
nicht, sie erzeugen keine Meldung. Erst ein Override mit einem echten
`Future`, also `AsyncLoading` und danach Daten, plus ein `invalidate`, stellt
den Fall her. Steht als Muster 27.

### Schritt 22 war mit Schritt 20 schon fertig, und dafür fehlt etwas anderes

Am 02.09.2026 vor dem Zuschnitt nachgemessen, und es ist das **vierte Mal**,
dass Kästchen und Wirklichkeit auseinanderliegen (nach den Schritten 19, 15 und
23).

„Collect-Reveal-Overlay" ist in der Quelle die Komponente `CollectAnimOverlay`
(`screen-map.jsx:1157-1200`): zehn Münzen auf festen Winkeln, eine
Beschriftung `+12 🪙`, und der Aufrufer `triggerCollect` legt danach mit
`setTimeout(..., 1400)` das Fakt-Blatt auf (`:3070-3077`). Genau das steht seit
Schritt 20 als `FactCollectBurst` samt `factCollectRevealDelay` und der
Reihenfolge „Animation weg, dann Blatt auf". **Ein eigener Bauteil ist daran
nicht übrig.** Das Kästchen ist gesetzt, ohne dass eine Zeile dazugekommen ist.

#### Der Fund daneben: man sammelt in der Quelle auch ohne jeden Tipp

**Im Neubau gibt es davon keine Zeile, und in diesem Dokument stand bis heute
kein Wort.** Gesucht wurde nach `autoOpen`, `autoToast`, „automatisch öffnen",
„30 Meter" und „20 Meter"; kein Treffer in `lib/` und keiner hier.

`scanAutoOpenRef` (`screen-map.jsx:1471-1489`) läuft bei **jeder** neuen Ortung
(`:2650`) und zusätzlich 600 ms nachdem ein Blatt geschlossen wurde (`:1544`,
mit dem Kommentar „maybe the user is still standing near another fact"). Er
sucht den nächsten Fakt, der weder gesammelt noch in dieser Sitzung schon
automatisch ausgelöst wurde, und ruft `triggerCollectRef.current?.(nearest)`.

**Das verschiebt, was Schritt 20 überhaupt ist.** Der Tipp aus Schritt 20 ist
nur für die **mittlere** Entfernung nötig. Wer nah genug herangeht, sammelt
ohne jede Eingabe, und das Blatt öffnet sich als Folge davon.

Drei Dinge stimmen an der Stelle nicht, alle am 02.09.2026 nachgemessen, und
sie sind nach der Regel aus `CLAUDE.md` zu trennen:

1. **Der Kommentar sagt 30 Meter, der Code prüft 18** (`d <= 18` in `:1483`,
   gegen „when entering 30m" in `:1470`). Das Verhalten ist die Referenz, also
   **18**. Ein Kommentardefekt der Quelle, keine Verhaltensfrage.
2. **Der Kommentar sagt „pop a fact's full sheet", der Code sammelt.** Der
   Unterschied ist nicht kosmetisch: `triggerCollect` ruft `onCollectFact` und
   bucht damit die Münzen. Das Blatt ist nur die Folge nach 1400 ms. Wer den
   Kommentar liest, hält es für eine Anzeige; es ist eine Buchung.
3. **Die 20-Meter-Meldung ist tote Anzeige.** Der Kasten wird gerendert
   (`:3808-3822`, mit dem Kommentar „appears for 1.8s when entering 20m zone"),
   aber `setAutoToast` wird **in der ganzen PWA nie aufgerufen**; die einzige
   Fundstelle ist die Deklaration selbst (`:1370`), dazu die Kopie in
   `screen-map.original.jsx:1123`. Dasselbe Muster wie der Vorrangzweig
   `stop.locationHints` aus E-60 und wie `audio.dialog.volumeHint` aus E-28:
   eine Anzeige, die nie erscheinen kann. **Sie wird nicht nachgebaut.** Was
   dort stehen soll, wäre eine Inhaltsfrage, und erfundener Nutzertext ist
   nach derselben Linie wie bei E-28 keine Lösung.

Ein vierter Punkt gehört dazu, weil er den Neubau trifft und nicht die Quelle:
`onCollectFact` beginnt mit `if (!requireAuth()) return;` (`app.jsx:681`). In
der Quelle springt einem also beim **Vorbeigehen** eine Anmeldeaufforderung
entgegen, ohne dass man etwas angetippt hat. Steht als E-68.

#### Was gebaut ist, und die eine Entscheidung, die anders ausfällt als bisher

2468 Tests. Drei neue Bauteile, dazu eine Verdrahtung:

- **`features/facts/domain/collected_facts_store.dart`**, der sechste Speicher
  am `KeyValueStore`, Schlüssel `fact_collected` wie in der Quelle
  (`storage.jsx:4` und `:48`). **Ohne ihn war das automatische Sammeln nicht
  baubar**, denn `scanAutoOpenRef` sucht den nächsten **noch nicht**
  gesammelten Fakt, und dieses Wort gab es im Neubau nicht.
- **`features/facts/data/key_value_collected_facts_store.dart`**. Hier fällt
  eine Entscheidung **umgekehrt** aus als beim Jagd-Speicher: ein einzelner
  unlesbarer Eintrag verwirft **nicht** die ganze Sammlung. `ActiveHunt`
  verwirft alles, und das ist dort richtig, weil eine halbe Jagd keine Jagd
  ist. Hier sind die Einträge unabhängig, und wer wegen einer kaputten Zahl
  die Sammlung von zwei Wochen verliert, hat den schlechteren Tausch gemacht.
  Verworfen wird, was keine positive ganze Zahl ist; gemeldet wird die Anzahl.
- **`features/facts/application/collected_facts_providers.dart`**. In
  `application/` und nicht in `presentation/notifiers/`, weil der Verbraucher
  `features/discovery` ist und Regel 8 gilt; dieselbe Zwangslage, die
  `fact_providers.dart` daneben ausführlich aufschreibt. Der Kreis wächst
  ohnehin: Schritt 45 und 49 lesen dieselbe Liste.
- **`features/discovery/presentation/fact_auto_collect.dart`** hält die Regel,
  und `fact_collect_overlay.dart` löst sie am Ortungsstrom aus. Beides endet
  in genau demselben `_startCollect` wie der Tipp; ein zweiter Ort mit einer
  zweiten Sperre wären zwei Sammelvorgänge, die sich überlagern können.

Drei Dinge daran sind erst beim Bauen aufgefallen:

1. **Die Sperre „ein Blatt liegt darüber" braucht keinen eigenen Zustand.**
   `ModalRoute.isCurrentOf(context)` hängt an einem `InheritedModel`, dessen
   `updateShouldNotify` ausdrücklich `isCurrent` vergleicht
   (`flutter/lib/src/widgets/routes.dart:1032-1038`), also ruft Flutter
   `didChangeDependencies`, sobald eine Route darüber auf- oder zugeht. Das ist
   auch der Auslöser für die zweite Suche nach 600 Millisekunden. Ohne
   `NavigatorObserver` und ohne ein zweites „Blatt offen"-Feld.
2. **Der Scan muss auch am Fakten-Hörer hängen, nicht nur am Ortungsstrom.**
   Die Quelle sucht nur bei einer Ortung, weil `window.FACTS` dort längst
   geladen ist. Hier ist es ein `FutureProvider`: trifft die Ortung **vor** den
   Fakten ein, hatte der Scan keine Überlagerung und kehrte still zurück.
   Gefunden hat es der Test „eine Ortung, die schon vorlag, sammelt beim
   Entstehen".
3. **Der Rand ist ein eigenes Prädikat, `factAutoCollectsAt`.** Aus demselben
   gemessenen Grund wie bei `factTapCollectsAt`: genau 18,0 Meter sind über
   zwei Koordinaten nicht erreichbar, ein Test am Rand wäre also blind
   gegenüber `<=` gegen `<`. Und **hier ist es `<=`**, anders als bei der 150:
   diese Zahl hat genau eine Fundstelle, und die ist einschließend. Es gibt
   nichts zu vereinheitlichen.

Was **Schritt 22** selbst betrifft, ist damit nichts dazugekommen; das Kästchen
steht, weil die Quelle dort nichts weiter hält.

### Schritt 23 ist zur Hälfte schon fertig, und zwar seit Schritt 21

Am 31.08.2026 beim Suchen nach unblockierter Arbeit aufgefallen. Der Plan
verlangt für Schritt 23 „Klickbare Zitate `[n]` (URL öffnen / zu Quellen
scrollen)" und nennt als Abnahmekriterium „Zitat-Tap springt/öffnet". **Beides
steht schon**, gebaut mit der Fakt-Akte: `fact_page.dart` hängt an der
Hochziffer ein `onTap: _jumpToSources` und springt mit
`Scrollable.ensureVisible(alignment: 0.5)` zur Quellenliste, wie
`screen-fact.jsx:29-33`.

**Und der zweite Weg der Quelle ist für diese App unerreichbar**, was
`cited_text.dart` bereits nachgemessen hat: die Hochziffer wird dort zu einem
Verweis, wenn der Quelleneintrag eine `url` trägt, aber `quellenListe` steht
**nicht** im Supabase-Schema; in der PWA kommt das Feld ausschließlich aus den
eingebauten JS-Datendateien. Es gibt hier also genau ein Verhalten, und das ist
gebaut. **Damit braucht dieser Teil auch kein `url_launcher`.**

Was von Schritt 23 übrig bleibt, ist gesperrt: Kommentare mit Münzgutschrift
(E-06, und es gibt keine Serveranbindung dafür), echtes Teilen (`share_plus`,
ein neues Paket ist zustimmungspflichtig), der Lesezeichen-Hinweis (braucht
einen Lesezeichen-Zustand) und das Vorlesen (E-15).

## Phase 4, Rätsel-Engine

### Schritt 27, was daran gemessen ist

1554 → 1625 Tests. Gebaut ist der typisierte Rätselvertrag und der Rahmen des
Sheets, **ohne jeden Einstieg**, wie die Fakt-Akte in Schritt 21.

- **Der Zuschnitt ist gemessen und nicht abgeleitet.** Zwei Wegwerf-Proben,
  angelegt, ausgeführt, gelöscht: `puzzles/domain` mit einem Import aus
  `facts/domain` bricht den Architektur-Check mit **Exit-Code 1** ab, genau eine
  Meldung („Domain-Erlaubnisliste"); derselbe Import aus `puzzles/application`
  läuft auf **Exit-Code 0** durch und `dart analyze` bleibt sauber. Deshalb
  liegt der Übersetzer in `application` und ist die **einzige** Datei des
  Features, die `FactPuzzle` kennt.
- **Der naheliegende Entwurf wäre falsch gewesen.** Eine versiegelte Klasse,
  deren Auswahl an `type` hängt, trifft die Quelle nicht: `puzzle-sheet.jsx:247`
  liefert bedingungslos die Auswahlform, sobald Antwortoptionen vorliegen, und
  zwar **bevor** `type` gelesen wird; erst danach kommt `switch` ab `:250` und
  ein ausdrücklicher Standardzweig bei `:270`. Der Kommentar der Quelle
  (`:243-246`) nennt den Grund selbst: der Typ wird im Konverter geraten und
  trägt das mcq-Signal nicht zuverlässig.
- **Der Standardzweig ist der Mengenschwerpunkt, keine Ausnahme.** Von elf
  Typwerten der Live-Daten kennt die Tabelle der Quelle sechs nicht, zusammen
  1469 Vorkommen (`fact_puzzle.dart:88-93`). Eine Aufzählung über `type` hätte
  sie verworfen oder umbenannt.
- **Zwei Typkopien, und das ist D-9 zum zweiten Mal.** `PuzzleDifficulty` und
  `PuzzleOperand` entstehen wortgleich neu, weil Gate 6 die Domäne sperrt.
  Beide tragen den Verweis im Kopfkommentar. Nachtrag bei D-9.
- **Der teuerste Fund der Review war eine Wache mit einem Loch.** Die
  Einstiegs-Sperre schnitt jede Zeile ab dem ersten `//` ab, um ihren eigenen
  Kommentar nicht zu finden. Damit war sie umgehbar: ein Konstruktoraufruf muss
  nicht **in** einer Zeichenkette stehen, sondern nur dahinter auf derselben
  Zeile, ein Kartenschlüssel `'//r':` reicht. Die Probe kam durch Format,
  Analyzer, Architektur-Check **und** die Wache. Nach der Behebung meldet die
  Wache genau diese Datei, während der Architektur-Check im selben Zustand
  weiter auf 0 durchläuft: **hier ist der Test die Regel und nicht die
  Maschine**, zum zweiten Mal gemessen nach E-27.
- **Elf Mutationen an der Optik überlebten die erste Fassung**, darunter die
  hergeleitete Verlauf-Endfarbe, der Schimmer, die Lichtkante und alle drei
  Zierkreise. Nach einem Bildtest der Marken-Blase fallen **elf von elf**.
  Gemessen wird dabei die gezeichnete Fläche und nicht das Rechteck, siehe
  Muster 4.
- **Zwei neue Blindstellen sind beim Bauen selbst entstanden**, beide jetzt als
  Muster 18 und 19 festgehalten: eine Zusicherung gegen die Konstante, die sie
  festnageln soll, und `toImage()`, das im Rumpf von `testWidgets` bis zur
  Zeitüberschreitung hängt.
- **Vier hartcodierte Texte der Quelle** kommen über die Ergänzungs-Map aus
  E-39: Stationszeile, Rätselüberschrift, die Beschriftung „Aufgabe" und die
  Bildunterschrift des Zeitreise-Fotos. Der Gedankenstrich in
  „Damals — was hat sich verändert?" bleibt stehen, weil es Text der
  Verhaltensquelle ist und keiner, den wir schreiben.

- [x] 27. Puzzle-Sheet mit vollem Mapping · [!] 28. Alle Rätseltypen
  (sprachneutrale Auswertung) · [ ] 29. In-Puzzle-Hint · [ ] 30. Reveal-Screen
- [x] 31. Hinweis-Ökonomie (**war mit Schritt 36/37 bereits gebaut**, am 03.09.2026 nachgemessen) · [!] 32. Punkte gegen Coins (**gesperrt, seit E-19 beantwortet ist**: der Schritt besteht genau darin, dass der Client einen Betrag bestimmt)

## Phase 5, Challenge

### Schritte 33 und 34, was daran gemessen ist

Zusammen gebaut, weil sie in der Quelle **derselbe Bildschirm** sind: der
Assistent hält seine Schritte selbst, Schritt 1 ist die Solo- und Gruppenwahl,
Schritt 2 sind Schwierigkeit, Dauer und Genres, und der Generator hängt am
Ausgang von Schritt 2. 1625 → 1725 Tests.

- **Der größte Fund kam vor dem Bau und betrifft den Plan, nicht den Code.**
  Die Solo-Jagd läuft in der Quelle auf der **Karte**, nicht im Challenge-Reiter.
  Damit beschreiben die Plan-Schritte 36 und 37 den Demo-Pfad. Steht als E-43,
  und deshalb endet dieser Block nach 34 statt nach 37.
- **Der Generator löst D-9 nicht zum dritten Mal aus.** Zwei Wegwerf-Proben:
  `challenges/domain` mit Importen auf `facts/domain` **und** `map/domain`
  bricht mit **Exit-Code 1** und zwei Verstössen ab, dieselben zwei Importe aus
  `challenges/application` laufen auf **0** durch. Er benutzt deshalb die
  vorhandene Haversine-Rechnung aus `map/domain/map_position.dart`, und es
  entsteht kein vierter Koordinatentyp. Der Preis ist eine andere Ausnahme,
  Datenklassen in `application`, dritter Nachtrag bei D-9.
- **Drei der vier Auswahlstufen des Generators laufen im echten Bestand nie.**
  `confidence` steht durchgehend auf `curated`, `quality` und `findability`
  kommen im ausgelieferten Bestand gar nicht vor; gemessen in Schritt 5, zitiert
  in `fact_puzzle.dart`. Die Stufen sind trotzdem gebaut, weil die Pipeline die
  Felder setzen kann, und jede trägt den Vermerk, dass sie heute kein Nutzer
  erreicht.
- **Eine vierte tote Stelle, diesmal in der Quelle selbst.** Die gestufte
  Auswahl der ersten Station trägt den Kommentar „FIX (Daniel-Feedback): erste
  Station muss nah am Startpunkt sein" und **kann das Ergebnis nicht ändern**:
  die Liste ist aufsteigend sortiert, die beiden engeren Stufen sind
  Anfangsstücke davon, genommen wird immer das erste Element. Alle drei Zweige
  liefern denselben Kandidaten. Nachgerechnet und bestätigt. Der Nachbau lässt
  die Stufung weg und trägt den Beweis im Kommentar, mit dem Satz, dass drei
  Zweige, die kein Test trennen kann, drei Zweige sind, die niemand prüft.
- **Auch der Zufallszweig ist unerreichbar**, weil die einzige Aufrufstelle des
  Generators immer einen Startpunkt übergibt. Gebaut ist er trotzdem, sonst wäre
  der Generator vor Schritt 35 gar nicht prüfbar; der Vermerk steht dran.
- **Die Themenrouten sind ganz herausgefallen, und das ist Parität.** Sie sind
  eine kuratierte Datendatei nach deutschem Stadt-Anzeigenamen verschlüsselt,
  mit den Texten in den Daten statt in den Sprachtabellen, und der Tourplaner
  benutzt sie mit. Ihr Ort ist damit eine feature-übergreifende Frage und
  berührt E-11. Ausschlaggebend war aber die Quelle selbst: sie blendet den
  ganzen Routenblock aus, wenn eine Stadt keine kuratierten Routen hat. Was
  dasteht, ist also der vorgesehene Zustand und kein Platzhalter. Gemessen
  nebenbei: das `stopCount` einer Route liest der Generator nirgends, es gewinnt
  die Stationszahl aus der Dauer. Der Tourplaner liest es sehr wohl, es ist also
  keine Altlast.
- **Die Review hat 51 Mutationen gefahren, 22 haben überlebt**, davon vier
  verhaltenswirksam: die Bonuswerte des Scorings waren nur in ihrer **Richtung**
  geprüft, nie in ihrem **Wert**. Sie sind jetzt gegen ihre Kippgrenze
  eingegrenzt, jeweils mit einem Test „gewinnt" und einem „verliert", und die
  Grenzen stehen als Intervall im Kommentar. Dazu der Genre-Code, der gegen
  `facts.genre` in der geteilten Datenbank läuft und dessen Tippfehler still
  ausfiele. Nach der Behebung fallen alle dreizehn benannten Mutationen.
- **Der teuerste Einzelfund war wieder eine Begründung, nicht Code.** Der
  Kommentar am umgezogenen Knopf behauptete Regel 10 und dass das Prüfskript
  den Verstoss nicht meldet. Es ist Regel 8, und das Skript bricht mit
  Exit-Code 1 ab. Zweimal unabhängig gemessen. Die Schlussfolgerung stimmte,
  der Weg dorthin nicht. Siehe E-35.

### Schritt 35, was daran gemessen ist

1729 → 1813 Tests. Der Picker schließt den Ausgang des Assistenten an: „Starten"
führt jetzt in ihn, und er ruft den Generator aus Schritt 34.

- **Er braucht keine Karte, und das ist gemessen.** `HotspotPickView` ist eine
  Liste mit höchstens vier Radioknöpfen; die zwei `map`-Treffer darin sind
  `Array.map`. Die Regel aus Schritt 12, dass ein Feature den Karten-Host nie
  selbst mountet, ist gar nicht berührt, und am Kameravertrag fehlt nichts.
- **Zwei verschiedene Dichten, nicht eine.** Für „Hier wo ich bin" werden Fakten
  im Umkreis von 600 Metern gezählt, für die Hotspots wird das Feld `density`
  gelesen. Beide Wege ergeben eine Beschriftung „Hohe Faktendichte", aber mit
  verschiedenen Zeichen, `✓` gezählt und `💎` gelesen. Wortgleich übernommen und
  als zwei getrennte Werte modelliert.
- **Die kuratierten Datendateien haben jetzt ein Muster statt einer Lösung.**
  `tool/generate_curated_data.dart` liest die PWA direkt, schreibt eine
  eingecheckte Dart-Datei und meldet mit `--check` Drift. Es trägt eine
  **Registrierung**: `wallet-colors.jsx`, `hunt-routes.jsx`, `damals-heute.jsx`
  und `city-intros.jsx` kosten je einen Listeneintrag, kein zweites Werkzeug.
  Fünf Werkzeuge mit fünf Aufrufen vergisst nach dem dritten Mal jemand.
- **E-11 kostet damit eine Stelle statt zehn.** Die erzeugte Tabelle trägt den
  Schlüssel wörtlich wie die Quelle, normalisiert wird über `FactCity.slug`. Der
  Stadtname geht nirgends als roher String durch. Nebenbei belegt: es sind
  **drei** Schreibweisen im Umlauf, nicht zwei, denn `wallet-colors.jsx` nimmt
  Kleinschreibung mit Umlauten.
- **Der lehrreichste Teil sind die zwei Mutationsläufe.** Der Bauende fuhr zwölf
  Mutationen, zwölf fielen. Die Review fuhr zwölf andere, **zwölf überlebten**.
  Wer seine eigenen Zusicherungen mutiert, misst, wie gut er getroffen hat, was
  er ohnehin im Blick hatte; erst ein fremder Blick misst, was fehlt. Nach der
  Nachbesserung fallen alle zwölf, dazu zwei Lücken, die beim Messen auffielen.
- **Der schwerste Fund war eine Wiederholung von Schritt 15.** Die Faktenliste
  der Kartenüberlagerung auf leer zu setzen liess **kein einziges Fakt** auf der
  Karte erscheinen, bei 1792 grünen Tests. Dieser Block hatte genau diese Ebene
  angefasst, mit der Begründung „sichtbar ändert sich nichts", die stimmte und
  nirgends belegt war. Belegt ist sie jetzt: gemessen bleibt die Wiederholkette
  bei elf Repository-Aufrufen, vorher wie nachher.
- **Eine Grenze liess sich nicht so prüfen, wie sie dasteht.** Der 600-Meter-Fall
  ist mit einem Punkt „genau 600 Meter nördlich" nicht messbar, weil die
  Umrechnung real 599,9999999999262 Meter ergibt und die Zusicherung dann mit
  `<=` **und** mit `<` grün wäre. Geprüft wird deshalb gegen die gemessene
  Entfernung selbst.

- [x] 33. Wizard · [x] 34. Solo-Setup · [x] 35. Hotspot-Picker
- [x] 36. Phasen-Maschine · [x] 37. Active-UI (beide am 31.08.2026 im neuen Zuschnitt gebaut: Regeln, `HuntRun`, Zustandshalter, Jagd-Pille auf der Karte)
  · [!] 38. Rätsel und Ökonomie (**der Grund stand bis zum 31.08.2026 nirgends**, als einziges Sperrzeichen im ganzen Dokument. Nachgetragen und nachgeprüft: die Sperre ist **E-08 über Schritt 28**, nicht die Ökonomie. Ohne Rätselkörper gibt es keine Antwort zu prüfen, und `puzzle_sheet.dart` sagt selbst, dass an dieser Stelle bewusst nichts steht. Die Ökonomie-Fragen E-06 und E-24 sind **nicht** der Blocker: dieselben Fragen sind bei den Schritten 31 und 32 am 31.08.2026 ausdrücklich als Restrisiko freigegeben worden)
- [x] 39. Pause und Results (31.08.2026, dabei den seit Schritt 35 durchtrennten Jagdstart wieder angeschlossen) · [ ] 40. Gruppen-Flow (Realtime mit ADR-009 entschieden, seit dem 31.08.2026 frei; erbt E-21, E-54 und E-57 aus dem Backend)

## Phase 6, Tour

- [!] 41. TourSetupSheet · [!] 42. Route (OpenRouteService) · [ ] 43. HUD
- [!] 44. Hint und Rätsel

## Phase 7, Reiseführer und Profil

### Die Trophäenliste, der baubare Teil von Schritt 49

1813 → 1859 Tests. **Schritt 49 ist damit nicht fertig**, sondern aufgeteilt:
der Plan bündelt dort drei unabhängige Dinge, und zwei davon sind gesperrt. Der
Stimmen-Picker hängt an E-15, das Sitzungsende im Entdecken-Modus an E-19.
Gebaut ist die Liste, ohne Einstieg, wie die Fakt-Akte und das Rätsel-Sheet.

- **Es sind 36 Trophäen, nicht die 34 aus dem Plan.** Gezählt in
  `wallet-colors.jsx`.
- **Die Texte stehen zweisprachig in den Daten** (`label_de`, `label_en`,
  `desc_de`, `desc_en`), wie bei den Themenrouten. Kein i18n-Schlüssel, kein
  erfundener Text.
- **Der Freischaltstand ist ein Parameter mit leerer Vorgabe.** Er käme aus
  `user_trophies`, und `progression` hat keine Datenschicht. Heute zeigt die
  Ansicht 36 gesperrte Trophäen, und das ist der **richtige** Zustand für einen
  neuen Nutzer, kein Platzhalter.
- **Die Registrierung des Datenwerkzeugs hat beim zweiten Fall getragen, ohne
  gebogen zu werden.** Ein Eintrag plus eine Render-Funktion, kein zweites
  Werkzeug, kein zweiter Gate-Aufruf. Der JS-Leser trug die strukturell andere
  Quelle unverändert: eine **Liste** statt einer Abbildung, Einträge mit
  **unterschiedlichen Feldern**, dazu `§`, `⌂`, `☾`, `⚓` und deutsche
  Anführungszeichen.
- **Eine Nebenwirkung der Registrierung ist gemeldet und nicht verschwiegen:**
  das Werkzeug verlangt **jede** registrierte Quelle, bevor es überhaupt
  rendert. Jeder Test, der bisher nur eine Quelle schrieb, wäre ab der
  Registrierung mit Exit-Code 2 abgebrochen, auch wenn er mit der neuen nichts
  zu tun hat. Bei der fünften Quelle wächst dieser Kopplungspunkt weiter.
- **Zwei von fünf Pflicht-Mutationen haben echte Lücken aufgedeckt**, statt nur
  die Mutation zu bestätigen. Die Graustufe zu entfernen überlebte, weil eine
  gesperrte Karte ohnehin nur neutrale Töne trägt und der Bildpunktabstand zur
  offenen Karte groß genug bleibt. Und eine Stufenfarbe zu ändern überlebte,
  weil kein Test je den Farbwert prüfte, nur die Zuordnung des Wortes. Beides
  ist jetzt gegen die **Quelle** festgenagelt, nicht gegen die eigene Konstante.
- **Zwei Funde am Rand.** Das Feld `color` jeder Trophäe wird von der Quelle
  **nie gelesen**, gefärbt wird ausschließlich über die drei Stufenfarben; es
  fehlt deshalb bewusst im erzeugten Datensatz. Und „Silber" gibt es in
  derselben Datei zweimal mit verschiedenen Werten: `#B0BEC5` für die
  Trophäenstufe, `#A8A8A8` für das Rang-Abzeichen.

- [x] 45. Library (03.09.2026, die Bibliothek) · [x] 46. Cover und Illustrationen (03.09.2026; drei Städte haben eine eigene Silhouette, Passau und Weimar nicht)
  · [x] 47. Chapters und Reader (03.09.2026 in zwei Hälften; die Frage-Leiste
  „Frag Claude" ist **nicht** gebaut und liegt als E-83 beim Eigentümer)
  · [~] 48. Leaderboard (globale Liste steht, P10) · [~] 49. Trophäen (Liste steht,
  Stimmen-Picker hängt an E-15, Sitzungsende an E-19)

## Phase 8, Abschluss

- [!] 50. Creator (Foto-Storage) und Paritäts-Sweep

## Der `balloon`-Anker, 31.08.2026

Nicht Teil der 50 Schritte, aber er macht einen Tutorial-Schritt voll baubar
statt degradiert. 1859 → 1885 Tests. `DiscoveryAnchors.knownMissing` führt jetzt
nur noch `userMarker`.

**Der Fund, der aus keinem Auftrag kam.** Die Quelle sucht den Kartenmarker
nächst der Rahmenmitte und verwirft alles unter 30 mal 30, mit der Begründung,
das sei der Nutzermarker (rund 28 mal 28). Beim Nachrechnen der Animation zeigt
sich: **ein ruhender Ballon ist selbst nur 26 Pixel breit** und fällt damit
durch dieselbe Schwelle. `screen-map.jsx:2252` setzt `sizePx = 26` unbedingt,
und der Zoomfaktor hilft ihm nicht, denn er sitzt an `.coin-float-wrap`, einem
**Nachfahren** des Markerelements; eine Transformation an einem Nachfahren
ändert `getBoundingClientRect()` des Vorfahren nicht. Die gemessene Markerbreite
ist also konstant. Die Regel, die den Nutzermarker aussortieren sollte,
sortiert damit **jeden ruhenden Ballon gleich mit aus**; die Quelle zeigt nur
dann auf einen echten Ballon, wenn der Nutzer nah genug steht, sonst auf ihr
Ersatzrechteck.

Das deckt sich mit dem, was Schritt 17 schon gemessen hat: der ruhende Ballon
ist 26 Pixel breit statt 28, und `coinRafTick` überschreibt den Zustand aus
`coinMakeEl` unbedingt.

**Wichtig: die Kette ist aus der CSS-Semantik hergeleitet und nicht am
laufenden Browser nachgemessen.** Ein Blick mit den Entwicklerwerkzeugen auf
die Breite eines Ballons bei zwei Zoomstufen entscheidet sie in dreissig
Sekunden. Bis dahin ist sie eine Ableitung.

**Offene Verhaltensfrage bei Janek, siehe E-48.** Der Neubau misst nicht den
Kopf, sondern die Zeichenfläche samt zwölf Pixel durchsichtigem Schattenrand je
Seite, und wählt deshalb ab Zoom 14,6 auch ferne, ruhende Ballons. Bei jedem
normalen Gehzoom zeigt der Pfeil also auf einen echten Ballon, wo die Quelle ihr
Ersatzrechteck zeigte. Gemessen: 29,17 Pixel bei Zoom 14,5, 30,00 bei 14,6,
41,67 bei 16,0.

**Zwei Mutationsläufe, wieder mit gegensätzlichem Ergebnis.** Der Bauende fuhr
fünf, alle fielen, eine erst nach Korrektur seines eigenen Tests, den er selbst
als blind erkannt hatte: ein Punkt außerhalb des Rahmens kann rechnerisch nie
näher an der Rahmenmitte liegen als einer in der Mitte, der Ausschluss war also
nicht prüfbar, wie er geschrieben war. Die Review fuhr zwölf, **sechs
überlebten**, vier davon in genau diesem Filter: die ganze senkrechte Prüfung,
der rechte Rand, die Größenschwelle und die Betonung des Kandidaten. Nach der
Nachbesserung fallen alle sechs.

**Drei veraltete Zusagen im Bestand mitgezogen.** Die Umrechnung von Geräte- auf
logische Pixel stand bis dahin an einer Stelle, und `fact_balloon_overlay.dart`,
`map_screen_point.dart` und die Liste „Was bewusst fehlt" sagten alle drei noch
„nirgendwo sonst" beziehungsweise führten den Anker als fehlend.


## Schritt 39, Pause und Ergebnis, und die Kette schließt sich, 02.09.2026

2266 → 2287 Tests. Der Challenge-Reiter zeigt jetzt, was die Quelle dort zeigt,
solange eine Jagd läuft: den Pausebildschirm mit Stationsliste, Kacheln und
Abbruch-Rückfrage, und nach der letzten Station den Ergebnisbildschirm.

**Neun Mutationen, neun Treffer.** Fünf aus dem Auftrag, vier danach von der
prüfenden Seite gesetzt: die aktuelle Station nie markieren, im Ergebnis alle
Stationen als gelöst zählen, „Doch weiterspielen" heimlich abbrechen lassen, und
die Punktekachel des Pausebildschirms auf `0` festnageln. Keine hat überlebt.

### Der eigentliche Fund: die Kette war seit Schritt 35 durchtrennt

`_startHunt` hat den fertig erzeugten Jagdplan **weggeworfen**. Nicht vergessen,
sondern begründet: D-16 war offen, und der Kommentar an dieser Stelle sagte das
auch. Nur ist D-16 seit dem 31.08.2026 beantwortet, ADR-007 und ADR-009 stehen,
`huntRunProvider` ist seit Schritt 36 gebaut, und **niemand hat den Draht wieder
angeschlossen**. Der Schritt, zu dem die Stelle gehörte, war abgehakt; die Lücke
saß in einem Kommentar, den kein Tor liest.

Das ist die allgemeine Form: **eine dokumentierte Lücke in einem erledigten
Schritt findet niemand wieder.** Sie steht nicht auf der Schrittliste, sie
erzeugt keine Warnung, und der Kommentar, der sie erklärt, liest sich beim
Überfliegen wie eine Absicht.

### Was sie doch gefunden hat, war ein Test, der genau dafür gebaut war

Der Test „mit genug Fakten erscheint keine Meldung" sicherte zu, dass nach dem
Start **nichts** passiert, und sein Kommentar sagte wörtlich: „Diese Zusicherung
ist die Stelle, die auffällt, sobald jemand den Empfänger einhängt." Genau das
ist eingetreten. Er wurde rot, sein Kommentar erklärte warum, und die Änderung
ist im Diff sichtbar begründet statt stillschweigend.

**Eine Zusicherung auf eine bekannte Lücke ist billiger als jede Notiz**, weil
sie sich meldet, statt gelesen werden zu müssen. Sie gehört an die Stelle, an
der die Lücke sitzt, mit dem Satz dazu, wer sie wann auflösen darf.

### Die Zeit steht als Platzhalter da, und das ist E-62

Die Quelle rechnet `Date.now() - hunt.startedAt` und lässt dafür einen
Sekundentakt laufen. `HuntRun` trägt bewusst keine Zeitstempel, E-19 ist mit
„der Server rechnet“ entschieden, und Dairens Satz dazu deckt genau diesen Fall
ab: „der baubare Teil ist alles, was den Ablauf anzeigt."

**Kachel und Zeile bleiben stehen und zeigen `—`.** Das Layout ist damit das der
Quelle, und der Tag, an dem ein Startzeitstempel vom Server kommt, kostet eine
Zeile statt eines Umbaus. Der Sekundentakt ist ausdrücklich **nicht** gebaut: er
hätte ohne laufende Zeit keinen Zweck, und ein Zeitgeber ohne Zweck ist im
Widget-Test ein „A Timer is still pending". Das Zeichen `—` ist das
Platzhalter-Idiom der Quelle selbst (`:2828`).

### Die Wiederherstellungslücke wird zum ersten Mal sichtbar

Verzweigt wird auf `huntRunProvider` und **nicht** auf `activeHuntProvider`.
Letzterer liefert auch eine aus dem Speicher wiederhergestellte Jagd, und die
trägt weder Stationszustände noch Punkte, also genau das, was diese beiden
Bildschirme zeigen.

Die Folge davon habe ich beim Schreiben **falsch behauptet**, und die
unabhängige Prüfung derselben Nacht hat es widerlegt. Hier stand: „ist auf der
Karte als Pille sichtbar, im Challenge-Reiter aber nicht". `HuntPill` liest
aber ebenfalls `huntRunProvider` (`hunt_pill.dart:136`), und
`activeHuntProvider` hat in `lib/` **keinen Verbraucher**. Nach einem Neustart
ist die Jagd **nirgends** sichtbar. Der ganze Trost, dass der Nutzer sie
wenigstens auf der Karte behält, war erfunden. Als **E-65** aufgenommen, samt
der Feststellung, dass die Produktvorgabe aus ADR-007 damit an keiner Stelle
eingelöst ist. Ein abgespeckter Pausebildschirm ist weiterhin nicht gebaut,
jetzt aber, weil die Entscheidung offen ist.

### Zwei Kleinigkeiten aus dem Bericht, beide richtig entschieden

**Kein Rückfalltext für einen leeren Fakt-Titel.** `HuntPill` baut
`stop.factTitle || stop.title || '—'` nach, `HuntStopRow` nicht: die Quelle hat
den Rückfall dort schlicht nicht (`:2930`, roher Zugriff). Nicht nachgebaut, weil
erfundene Robustheit eine Abweichung ist wie jede andere.

**Keine harten Bildpunkte `paddingTop 44 / paddingBottom 80`.** Dieser Bildschirm
sitzt innerhalb der bestehenden App-Chrome und nicht in einem eigenen
`ScreenFrame`, genau wie `HuntStartPointView` es vormacht.

### Die Stufe geht über `AppStrings`, mit den Rohwerten als Text

Die Quelle zeigt `hunt.difficulty` roh an, also „leicht", „mittel", „schwer" in
Kleinschreibung. Der Kopf von `kernel/puzzle_difficulty.dart` verlangt dagegen,
dass Anzeigetext über `AppStrings` läuft und nicht über `code`. Beides zusammen:
drei Schlüssel, deren Werte genau die Rohwerte sind. Sichtbar identisch zur
Quelle, strukturell auf dem vorgeschriebenen Weg, und wer später englische
Wörter will, ändert zwei Werte und keine Zeile Code.

22 neue Schlüssel unter `challenge.huntPause.` und `challenge.huntResult.`, in
beiden Sprachkarten mit demselben deutschen Wert. Der Grund ist E-61 und
unverändert: die Quelle hält diese Beschriftungen hartcodiert deutsch.

### E-44 war falsch zugeordnet, und das ist nachgemessen

Der Faktor 1,5 am letzten Stopp (angezeigt, nicht gutgeschrieben) stand im
Register unter „Schritt 37". Beide Zeilen liegen in `SnjdActiveView`
(`screen-challenge.jsx:2158`), also im **alten** Jagd-Ablauf. Der neue, den die
Schritte 36 bis 39 nachbauen, kennt den Faktor überhaupt nicht: `1.5` kommt in
`screen-map.jsx` kein einziges Mal als Rechenfaktor vor, in `puzzle-sheet.jsx`
nur als Zeilenhöhe und Rahmenstärke, im Jagd-Reduzierer gar nicht. **Der Neubau
erbt diesen Widerspruch nicht.** Die Zeile im Register steht richtiggestellt da.


## Schritt 37, die Jagd-Pille, 02.09.2026

2240 → 2266 Tests. Damit ist die laufende Solo-Jagd auf der Karte sichtbar:
Stationszähler, Titel, Navigationshilfen nach Schwierigkeit, gestufte Hinweise
mit ihren Kosten, aufklappbar.

**Der Weg ins Bild folgt der dokumentierten Bauform:** `challenges` liefert sein
Overlay über die App-Komposition (`lib/features/README.md`). `MapPage` bekommt
einen nullbaren Parameter dafür, `app_routes.dart` baut die Pille und versorgt
sie mit der Nutzerposition. Das ist nötig und nicht bequem: `userLocationProvider`
liegt in `discovery/presentation` und ist für `challenges` nach Regel 8 gesperrt,
und ein eigenes Abonnement wäre der dritte Ortungsstrom im Projekt.

**Fünf Pflichtmutationen, fünf Fälle**, ohne Nachschärfen.

### Die Texte gibt es nur auf Deutsch, und das ist Parität

Sechs Einträge in der Ergänzungs-Map aus E-39, Präfix `challenge.huntPill.`.
Nicht `challenge.pill.`: die erzeugten Tabellen führen bereits `challenge.pills.*`
für vier Marketing-Kacheln eines anderen Bildschirms, und zwei fast gleich
geschriebene Präfixe wären eine Verwechslungsfalle.

Warum nur Deutsch, steht als **E-61**: die Quelle hält diese Beschriftungen als
hartcodiertes Deutsch ohne i18n-Schlüssel, englischsprachige Nutzer sehen dort
also Deutsch. Erfundener englischer Text wäre die schlechtere Lösung, dieselbe
Linie wie bei E-28.

### Zwei Korrekturen nach dem Bericht, und die zweite war mein Fehler

**1. `MapPosition` fehlte die Peilung, und der Pfeil stand deshalb still.** Der
Bauende hat die Lücke gemeldet, statt die Formel im Widget nachzubauen, und das
war richtig: eine Peilung ist domänenwertig und gehört neben
`distanceInMetersTo`. Sie ist jetzt da, nach `screen-map.jsx:647-653`, mit sieben
Tests gegen die **vier Himmelsrichtungen** statt gegen eine nachgerechnete Zahl.
Der Fall „genau westlich" ist der, der ohne das abschließende `+ 360) % 360`
falsch wäre: `atan2` liefert dort negativ.

Damit fiel auch der Platzhalter-Parameter der Pille weg: sie rechnet die Peilung
aus denselben zwei Punkten wie die Distanz, eine Zeile darunter. **Der Pfeil
erscheint jetzt wirklich**, statt geprüft und unverdrahtet dazustehen.

**2. „Die letzte Station bekommt keine Hinweise" war meine Vorgabe und falsch.**
Der Bauende hat gemeldet, dass das von der Quelle abweicht, und die Quelle
gewinnt: ihr Ausdruck fällt an der letzten Station in den `else`-Zweig, und der
setzt den Rückfallsatz an Index 0. Ein Nutzer sieht dort also einen offenen
ersten Hinweis mit „Schau dich in der Umgebung aufmerksam um.", keine leere
Fläche. Behoben, und die Probe fällt.

### Der Test, der grün war, während das Verhalten falsch war

Der Test zur letzten Station prüfte nur, dass die Texte `Hinweis n.m` und
`Tipp freischalten` **fehlen**. Beides fehlt auch bei der richtigen Fassung, er
konnte den Unterschied also gar nicht sehen. Erst die zusätzliche Forderung, dass
der Rückfallsatz **da** ist, macht ihn scharf. Als Muster **25** im Katalog.

### Ein echter Bug, gefunden vom Widget-Test

`GestureDetector` reagiert im Standardverhalten nicht auf Tipps in der leeren
Fläche neben linksbündigem Text. In der Quelle ist die ganze Zeile klickbar
(`cursor:pointer` am `div`, `:1080`). Ohne `HitTestBehavior.opaque` blieb die
Pille unaufklappbar, und das war kein Testartefakt, sondern hätte auf dem Gerät
genauso ausgesehen.

### Zwei Kleinigkeiten, die dazugehören

Der Platzhalter `—` hat in der Quelle **zwei** Fundstellen, nicht eine: auch ein
freigeschalteter Hinweis ohne Text zeigt ihn (`:1115`). Mit unserer Domäne ist
dieser Zweig unerreichbar, weil ein Freischalt-Knopf nur existiert, wo Text
vorliegt; er ist trotzdem mit demselben Schlüssel abgesichert.

Und der zweite Farbwert des Verlaufs (`#c02a05`) hat kein Token; nur der erste
ist `FactColors.red`. Er steht als rohe Zahl mit Fundstelle daneben.


## Schritt 36, der Zustandshalter, und damit ist Schritt 36 zu

2232 → 2240 Tests. `HuntRunNotifier` besitzt die laufende Jagd, setzt sie und
schreibt danach in den Speicher, genau wie es der Kopfkommentar von
`active_hunt_providers.dart` seit Tagen vorschreibt. Die Naht ist geschlossen.

`activeHuntProvider` behält seinen Typ und bekommt zwei Quellen mit klarer
Rangfolge: **läuft eine Jagd, gilt der Halter; läuft keine, gilt der Speicher.**
Die zweite Quelle ist kein Rest, sondern der Ertrag der Persistenz von heute
Vormittag: eine Jagd, die einen Neustart überlebt hat, steht im Speicher und
**soll** sichtbar bleiben, obwohl es keinen laufenden `HuntRun` gibt.

**Nachtrag vom 02.09.2026, und er entwertet den Absatz darüber teilweise:**
diese zweite Quelle wird nie abgefragt, weil `activeHuntProvider` in `lib/`
keinen Verbraucher hat. `HuntPill` liest seit Schritt 37 direkt
`huntRunProvider`. Die Rangfolge ist als Entwurf richtig und als Beschreibung
des laufenden Programms falsch. E-65.

**Keine Wiederherstellung eines spielbaren Laufs**, und das ist die von ADR-007
gezogene Grenze: aus einem gespeicherten `ActiveHunt` lässt sich kein `HuntRun`
bauen, weil der Plan mit Fakten und Rätseln nicht gespeichert wird. Das steht am
`build()`, damit niemand es für eine Lücke hält.

### Eine Mutation hat zuerst überlebt, und der Grund ist Muster 24

„Lies immer aus dem Speicher" überlebte, weil der Test den Halter in genau den
Speicher schreiben ließ, den er danach abfragte. Beide Quellen sagten dasselbe,
die Rangfolge war also gar nicht geprüft. Der Test schreibt jetzt nach dem Start
**am Halter vorbei** einen abweichenden Wert und erzwingt echte Divergenz.

**Und eine Lehre über Mutationsproben selbst.** Ich habe die Gegenrichtung
zuerst als `run != null || true` gefahren. Das wäre vermutlich schon am
Übersetzer gescheitert, und ein Übersetzungsfehler macht `flutter test`
ebenfalls rot: er ist damit ein **schwächerer** Beleg als ein fallender Test.
Wiederholt in einer Fassung, die kompiliert und nur den Rückfallzweig auf `null`
setzt.

### Ein gemeldetes Risiko, sofort geschlossen

Der Bauende hat selbst gemeldet, was sein Auftrag nicht abdeckte: die Wache
`active_hunt_write_access_test.dart` bewachte `discovery` gegen den Namen
`activeHuntStoreProvider`, und der neue `huntRunProvider` stand nicht darauf.
Über `.notifier` ist der aber ein **vollwertiger Schreibzugang**, also genau
das, was ADR-007 Regel 2 dem Kartenbildschirm verbietet.

Die Wache führt jetzt eine Liste statt eines Namens. **Nachgewiesen, dass die
neue Hälfte beißt:** eine Wegwerf-Datei unter `lib/features/discovery/`, die
`huntRunProvider` nur erwähnt, macht sie rot, nach dem Löschen wieder grün.

### Ein Framework-Befund, der beim nächsten Mal Zeit spart

Riverpod 3 benachrichtigt Beobachter eines abgeleiteten Providers **nicht
synchron**: der Scheduler sammelt sie bis zum Ende der Ereignisschleife, und
zwar unabhängig von `await`. `container.read` liefert dabei immer den richtigen
Wert, nur der Beobachter hinkt. Ein Benachrichtigungstest braucht deshalb
`await container.pump()`. Steht jetzt im Testkommentar, weil es sonst wie ein
Fehler des Notifiers aussieht.

## Schritt 36, die Phasen-Maschine, 31.08.2026

2212 → 2232 Tests. Eine Datei, `challenges/application/hunt_run.dart`, mit
`HuntStopStatus`, `HuntRunStop` und `HuntRun`. Rein, unveränderlich, ohne
Riverpod, ohne Widget, ohne Uhr.

**In `application` und nicht in `domain`**, weil `HuntRun` einen `HuntPlan` hält
und der `Fact` und `FactPuzzle` trägt. Das ist die bestehende, in
`hunt_plan.dart` begründete Ausnahme, nicht eine neue.

| Übergang | Was er tut |
|---|---|
| `start` | alle Stationen offen, Zeiger auf 0, Punkte 0 |
| `unlockHint` | Kosten auf die **aktuelle** Station, Index in die Liste |
| `solveStop` | Nettopunkte, Status gelöst, Weiterschaltung |
| `skipStop` | Status übersprungen, dieselbe Weiterschaltung |
| `collectStop` | Status eingesammelt, **keine** Weiterschaltung |
| `toActiveHunt` | die dauerhafte Projektion, eins-basiert |

### Uhrenfrei, und das ist eine Entscheidung mit Beleg

Die Quelle schreibt `solvedAt` und `finishedAt` als Zeitstempel. Hier gibt es
keine, und `isFinished` ist abgeleitet statt gespeichert. Der Grund steht in
E-19: `finishedAt` wird in der Ergebnisansicht als **Dauer** gelesen
(`screen-challenge.jsx:2954`), und der Client rechnet keine Zeit, an der eine
Belohnung hängt. Die Zeitstempel gehören zu Schritt 39 und zum Backend-Auftrag.
Das steht im Kopfkommentar, damit sie niemand später beiläufig einbaut.

**`collected` zählt ausdrücklich nicht als erledigt**, das ist die Quelle:
`allDone` prüft nur `solved` und `skipped`. Ein Fakt kann eingesammelt sein,
ohne dass sein Rätsel gelöst ist.

### Zwei Mutationen haben zuerst überlebt, und das ist der Ertrag dieser Runde

Sechs Pflichtmutationen, vier fielen sofort. Die anderen zwei überlebten, und
beide Gründe sind allgemein genug, dass sie jetzt als Muster **22** und **23**
in „Wie Tests hier blind werden" stehen.

**Die Untergrenze war unsichtbar, weil die Zahlen gleich waren.** Der Test
prüfte 50 Punkte gegen 50 Münzen Hinweiskosten und erwartete 0. Genau diese
Zahlen machen `max(0, 50 - 50)` und `50 - 50` ununterscheidbar. Scharf wird es
erst, wenn die Kosten die Punkte übersteigen: 10 gegen 50 ergibt 0 statt −40.

**Die Weiterschaltung war unsichtbar, weil vor der aktuellen Station nie etwas
offen war.** Die Jagd sucht die nächste offene Station mit **größerem** Index.
In jedem naheliegenden Testaufbau waren die früheren Stationen längst gelöst,
und dann findet eine Suche ab Index 0 dieselbe Station wie eine ab `index + 1`.
Scharf wird es erst, wenn eine Station **vor** der aktuellen noch offen ist.

Nach dem Nachschärfen fallen alle sechs. **Ich habe drei davon selbst
nachgefahren**, die zwei vorher überlebenden und die Projektion auf die Platte;
alle drei fallen auch bei mir.

### Vier Zugaben des Bauenden, alle gemeldet und alle richtig

- `HuntRunStop` hat einen **privaten** Konstruktor. Damit kann von außen keine
  Station mit widersprüchlichem Zustand entstehen, etwa `pending` mit
  vergebenen Punkten. Dasselbe Muster wie bei `ActiveHunt`.
- `solveStop`, `skipStop` und `collectStop` **werfen** bei einem Index außerhalb
  des Bereichs, statt still nichts zu tun. Das ist ein Programmfehler des
  Aufrufers und keine ungeprüfte Eingabe von außen, dieselbe Linie wie bei
  `isHuntHintFree`.
- Zwei zusätzliche Tests zum gratis Hinweis, der kostenlos bleibt und nicht in
  die Liste wandert.
- **Der Hinweiszustand wird nur zurückgesetzt, wenn sich der Zeiger wirklich
  bewegt.** Das ist genauer als mein Auftrag und näher an der Quelle: dort hängt
  der Rücksetz-Effekt an einer Änderung von `currentStopIdx`, und die bleibt an
  der letzten Station aus. Praktische Folge: wer die letzte Station löst,
  behält seine freigeschalteten Hinweise, statt sie im letzten Moment zu
  verlieren.

### Was `toActiveHunt` bei `null` bedeutet

`ActiveHunt.tryFrom` kann an einer Jagd aus dieser Maschine nur an **einem**
scheitern: an einer kaputten Koordinate des zugrunde liegenden Fakts.
`currentStopIndex` liegt strukturell in `[0, stops.length - 1]`, und
`unlockHint` lässt keinen ungültigen Index in die Liste. Ein `null` heißt
deshalb „diese Jagd ist nicht speicherbar" und wird nicht repariert, dieselbe
Doktrin wie bei `ActiveHunt` selbst.

## Schritt 36, die reinen Regeln der laufenden Jagd, 31.08.2026

2192 → 2212 Tests. Drei Dateien in `challenges/domain`, ohne Widget, ohne
Zustand, ohne Riverpod. Das ist der erste Teil des neu zugeschnittenen Schritts
36; die Phasen-Maschine und die Pille folgen.

| Datei | Inhalt |
|---|---|
| `hunt_hints.dart` | `huntHintCosts = [0, 20, 30]`, `huntHintCount`, `isHuntHintFree` |
| `hunt_navigation_aids.dart` | Pfeil und Distanz nach Schwierigkeitsstufe |
| `hunt_arrow.dart` | Peilung in Grad auf einen von acht Pfeilindizes |

**Fünf Pflichtmutationen, fünf Fälle.** `% 8` entfernt, Winkelnormalisierung
entfernt, `null` wie `leicht` statt wie `mittel`, `schwer` wie `mittel`,
`isHuntHintFree` auf `index <= 1`.

### Der Ersatzwert für die fehlende Stufe hat jetzt einen Ort, und es ist der richtige

ADR-008 verbietet einen Ersatzwert für `PuzzleDifficulty` **im geteilten Kern**,
weil dort mehrere Domänen mit verschiedenen Antworten säßen: `puzzle-sheet.jsx`
nimmt für die Münz-Berechnung `mittel`, der alte Flutter-Port nahm `leicht`.
Derselbe Kommentar sagt, wohin die Entscheidung gehört, nämlich zu dem, der sie
braucht.

`HuntNavigationAids.forDifficulty(null)` verhält sich wie `mittel`, und das ist
**nicht** dieselbe Entscheidung: die Quelle schreibt es an genau dieser Stelle so
(`screen-map.jsx:1049`), und sie gilt nur für das Navigations-Gating. Über eine
Belohnung sagt sie nichts. Das ist der erste Fall, in dem die Trennung aus
ADR-008 praktisch trägt statt nur behauptet zu sein.

### Die Pfeilformel ist nachgerechnet, und das war nötig

`Math.round(((deg % 360) + 360) / 45) % 8` sieht nach einer reinen Übersetzung
aus und ist keine. Zwei Unterschiede zwischen JavaScript und Dart stecken darin,
beide gemessen und im Kopfkommentar festgehalten:

1. **`%` bei negativen Zahlen.** JavaScript behält das Vorzeichen des
   Dividenden, `-10 % 360` ist dort `-10`. Genau dafür steht in der Quelle das
   `+ 360`. Dart rechnet euklidisch, `-10 % 360` ist `350`. Das `+ 360` ist in
   Dart damit **beweisbar wirkungslos** und bleibt trotzdem stehen, damit der
   Code Zeile für Zeile neben der Quelle lesbar ist. „Beweisbar wirkungslos" ist
   ein anderer Zustand als „nicht geprüft".
2. **`Math.round` gegen `.round()` bei `.5`.** JavaScript rundet aufwärts, Dart
   von der Null weg. Der Unterschied ist hier **unerreichbar**, und zwar nicht
   zufällig: weil `%` in Dart schon nach `[0, 360)` normalisiert, ist das
   Argument von `.round()` immer mindestens `8` und nie negativ.

**Und dazu ein Test, der die naive Übersetzung erschlägt.** Ohne die
Normalisierung liefert `(-22.5 / 45).round() % 8` in Dart `7`, richtig wäre `0`.
Dieser eine Eingabewert ist der einzige unter den erreichbaren, an dem der
Unterschied sichtbar falsch wird statt nur zufällig richtig zu bleiben.

### Eine Lehre über das Arbeiten mit Agenten, und sie hat fast etwas gekostet

Der bauende Agent ist am Ende in eine **Warteschleife** geraten: er hat mehrfach
eine „fertig"-Meldung ausgelöst, deren Inhalt jeweils „ich warte noch auf einen
Testlauf" war. Ich habe die erste davon für das Ende gehalten, die Gates gefahren
und angefangen, seine Dateien zu lesen.

**Dabei habe ich eine Datei mitten in einer seiner Mutationsproben gelesen.**
`isHuntHintFree` stand für einen Moment auf `index <= 1`, also auf genau der
Mutation, die ich selbst beauftragt hatte. Für ein paar Minuten sah es aus wie
ein ausgelieferter Fehler, den die Tests nicht fangen. Beides war falsch: der
Agent hat die Probe kurz darauf zurückgenommen, und der Test fängt sie sehr wohl,
nachgewiesen.

Zwei Dinge folgen daraus, und beide gehören ins Protokoll:

- **Eine „completed"-Meldung ist kein Beweis, dass der Arbeitsbaum still ist.**
  Der Hinweistext sagt es sogar dazu: dieselbe Aufgabe kann mehrfach melden. Wer
  danach misst, misst möglicherweise gegen einen halben Stand. Genau das ist die
  Zwei-Schreiber-Falle aus dem Protokoll vom 31.08.2026, nur mit vertauschten
  Rollen: diesmal war **ich** der zweite Schreiber.
- **Ein Agent in einer Warteschleife wird beendet, nicht abgewartet.** Der
  fachliche Teil seiner Arbeit war zu diesem Zeitpunkt fertig und gut; was fehlte,
  waren die Mutationsproben, und die habe ich selbst gefahren. Danach `TaskStop`,
  und erst dann war der Arbeitsbaum wirklich meiner.

Der Wert der Sache liegt woanders: **die Mutationsproben waren der einzige Teil
des Auftrags, den der Agent nicht mehr geschafft hat**, und ohne sie hätte ich
drei Dateien mit grünen Tests eingecheckt, ohne zu wissen, ob die Tests etwas
halten. Sie halten, alle fünf.

## Ein Fund beim Zuschnitt von Schritt 36, 31.08.2026

Beim Lesen der Quelle für die laufende Jagd sind zwei Dinge aufgefallen, die
zusammen eine Produktfrage ergeben. Beide sind mit `grep` über das ganze
PWA-Verzeichnis gemessen, nicht aus dem Code geschlossen.

### 1. Der Vorrangzweig der Hinweise ist tot

`screen-map.jsx:1035` liest die Hinweise so:

```js
const hints = stop.locationHints || (dbHints && (...) ? [...] : [...]);
```

**`stop.locationHints` wird in der gesamten PWA nirgends gesetzt.** Die einzigen
zwei Treffer im ganzen `02_Frontend/app/` sind diese Lesestelle und dieselbe
Zeile in `screen-map.original.jsx`, also der Sicherungskopie. Der Vorrangzweig
läuft damit **nie**, und der Rückfall auf `stop.nextHints` ist in Wirklichkeit
der einzige Pfad.

Das allein wäre nur toter Code. Es wird erst durch den zweiten Fund wichtig.

### 2. Das Hinweis-Trio gehört der **nächsten** Station

`hunt-generator.jsx:319-338`, wörtlich:

```js
const nextStop  = stops[i + 1];
const trio      = nextHintsFor(nextFact, lang);
stop.nextHints  = trio;
```

An Stopp `i` liegt also das Trio des Fakts von Stopp `i + 1`. Und die letzte
Station bekommt ausdrücklich `nextHints = null`, sie hat gar keine.

**Zusammengesetzt ergibt das:** die Pille zeigt an der aktuellen Station die
Hinweise zur **übernächsten**. Denn `currentStopIdx` springt beim Lösen sofort
auf die nächste Station (`app.jsx:915-918`), und die Pille liest immer
`stops[currentStopIdx].nextHints`. Wer Station 3 sucht, bekommt Hinweise zu
Station 4. Auf den Ort, den er gerade sucht, sieht er nie einen.

### Zwei Lesarten, und ich entscheide sie nicht

**Absicht.** Der Kommentar der Quelle nennt den ersten, kostenlosen Hinweis
einen „atmospheric teaser", der „sofort sichtbar" sein soll. Als Vorschau auf
den nächsten Ort ergibt das Sinn: man löst hier, und der Text stimmt einen auf
das ein, was als Nächstes kommt.

**Defekt.** Dagegen steht die Beschriftung des gesperrten Hinweises:
„🔒 Tipp freischalten (−20 🪙 vom Fakt-Lohn)". Zwanzig und dreißig Münzen für
einen Hinweis auf einen Ort, den man noch nicht sucht, ist keine Hilfe, sondern
eine Fehlausgabe. Und die Navigationshilfen daneben (Pfeil und Distanz) zeigen
eindeutig auf die **aktuelle** Station, die Pille mischt also zwei Ziele in einer
Zeile.

Festgehalten als **E-60**. Der Neubau kann beide Lesarten, der Unterschied ist
ein Index, und die Struktur wird so gebaut, dass die Entscheidung eine Zeile
kostet und keine Umstellung.

### Eine Verschärfung, gefunden beim Prüfen des Faktvertrags

`Fact.stationHints` ist in unserem eigenen Vertrag als „`next_hints`, gestufte
Hinweise auf den **Ort dieses Fakts**" dokumentiert. Die Spalte beschreibt also
den Ort des Fakts, an dem sie hängt. Der Generator liest sie vom Fakt der
**nächsten** Station und legt sie an der aktuellen ab. Damit ist die Kette
lückenlos: die Hinweise an Station `i` beschreiben nachweislich den Ort von
Station `i+1`, und das ist keine Auslegung mehr, sondern zwei zusammenpassende
Belege.

**Und die Stufe `schwer` macht daraus möglicherweise mehr als einen Schönheitsfehler.**
Dort schaltet die Quelle Pfeil **und** Distanz ab, der Kommentar sagt „nichts;
reines Rätsel, Hints geben nur Text". Wer auf `schwer` spielt, hat zum Finden der
Station also nur den Stationstitel und die Hinweise, und die Hinweise
beschreiben einen anderen Ort.

Ob das die Jagd auf `schwer` unspielbar macht, hängt daran, ob der Titel allein
genügt („Dom St. Stephan" findet man auch ohne Hinweis, ein „Brunnen im
Hinterhof" nicht). Das ist eine Produktfrage und keine technische, und sie
gehört mit E-60 zusammen entschieden.

### Was daran nicht offen ist

Dass die **letzte** Station keine Hinweise hat, ist keine der beiden Lesarten,
sondern folgt aus beiden: in der einen gibt es keinen nächsten Ort, in der
anderen ist das Feld schlicht leer. Der Neubau muss diesen Fall also so oder so
tragen, und die Quelle fällt dort auf einen einzigen Satz zurück
(„Schau dich in der Umgebung aufmerksam um.").

## Schritt 14, die Wahl des Sensorpakets, 31.08.2026

D-13 ist mit „ein neues Paket ist freigegeben" beantwortet worden, und die
Auswahl war ausdrücklich zu recherchieren und zu begründen. Hier ist sie, mit
Quellen, damit niemand sie nachschlagen muss.

### Das entscheidende Kriterium steht in der Quelle, nicht im Paketvergleich

`screen-map.jsx:2817-2823` liest die Richtung so:

```js
if (e.webkitCompassHeading != null) {
  heading = e.webkitCompassHeading;           // iOS
} else if (e.absolute && e.alpha != null) {
  heading = (360 - e.alpha + 360) % 360;      // Android absolute
} else {
  return;                                      // relatives Event — ignorieren
}
```

**Der `else`-Zweig ist das Kriterium.** Die Quelle braucht eine **absolute**
Richtung und verwirft eine relative ausdrücklich. Ein Paket, das nur Rohwerte
liefert, erfüllt das nicht, ohne dass wir die Sensorfusion selbst schreiben.

### Die drei Kandidaten, am 31.08.2026 auf pub.dev nachgelesen

| Paket | Absolute Richtung? | Letzte Veröffentlichung | Befund |
|---|---|---|---|
| `flutter_rotation_sensor` | ja, Azimut, Bezugsrahmen wählbar seit 0.3.0 | 0.4.0 am 27.08.2026 | **gewählt**, in `^0.3.1` |
| `flutter_compass` | ja, 0 bis 360 | 0.8.1, seit 21 Monaten nichts | Präzedenzfall des eingefrorenen Ports, aber ohne Pflege |
| `sensors_plus` | **nein** | 7.1.0, vor zwei Monaten | nur Rohwerte, keine Fusion |

**`sensors_plus` fällt am Kriterium.** Es liefert `AccelerometerEvent`,
`UserAccelerometerEvent`, `GyroscopeEvent`, `MagnetometerEvent` und
`BarometerEvent`, also fünf Rohströme und **keine** fusionierte Orientierung.
Wir müssten Azimut, Neigungskompensation und Tiefpass selbst rechnen. Das macht
die Plattform besser, und es wäre Gerätelogik in unserem Baum, die kein Test
erreicht. Dass es ein Flutter Favorite mit verifiziertem Herausgeber ist, ändert
daran nichts: es ist das richtige Paket für eine andere Aufgabe.

**`flutter_compass` fällt an der Pflege**, nicht an der Fähigkeit. Es liefert
genau, was gebraucht wird, und der eingefrorene Port unter `08_Flutter/` benutzt
es. Aber seine letzte Veröffentlichung liegt 21 Monate zurück, und dieses
Repository weiß aus dem `maplibre_gl`-Eintrag weiter unten sehr genau, was ein
Paket kostet, das der Werkzeugkette nicht mehr folgt. Zusatzbefund aus seiner
eigenen Dokumentation: auf Android liefert es `null` als Richtung, wenn kein
Sensor da ist, was den Wachhund der Quelle nicht ersetzt, aber immerhin nicht
verschleiert.

### Warum `^0.3.1` und ausdrücklich nicht `^0.4.0`

**Das ist gemessen und nicht vorsichtshalber.** Mit `^0.4.0` bricht
`flutter pub get` ab:

> Because flutter_rotation_sensor >=0.4.0 depends on intl ^0.20.3 and every
> version of flutter_localizations from sdk depends on intl 0.20.2,
> flutter_rotation_sensor >=0.4.0 is incompatible with flutter_localizations
> from sdk.

Die Ursache steht im Änderungseintrag: **0.4.0 hat Web-Unterstützung bekommen**
und dafür `flutter_web_plugins`, `web` und `intl` aufgenommen. Die Flutter-SDK
nagelt `intl 0.20.2` fest, unser `flutter_localizations` hängt daran, und damit
ist 0.4.0 für dieses Projekt unerreichbar, solange die SDK nicht nachzieht.

**Web brauchen wir nicht.** 0.3.1 ist deshalb kein Verzicht, sondern die Fassung
ohne das Web-Plugin. Sie hat den Bezugsrahmen (seit 0.3.0) und ausgerechnet
„corrected iOS orientation values" (0.3.1, 13.08.2026).

Und die Notation trägt es von selbst: bei einer 0.x-Fassung bedeutet `^0.3.1`
`>=0.3.1 <0.4.0`, 0.4.0 ist also ausgeschlossen, ohne dass jemand daran denken
muss. Wieder anheben, sobald die Flutter-SDK `intl 0.20.3` mitbringt.

**Das ist dasselbe Muster wie bei `maplibre_gl 0.27.0`**, zum zweiten Mal: die
neueste Fassung eines Pakets ist unerreichbar, weil eine festgenagelte
Flutter-SDK eine transitive Abhängigkeit einfriert. Wer hier ein drittes Mal
darauf trifft, weiß jetzt, wo er nachsieht.

### Die Dart-Untergrenze steigt, und zwar ohne Spielraum

`flutter_rotation_sensor 0.3.1` verlangt `sdk: ^3.12.1`, nachgelesen an der
pub.dev-API und nicht vermutet. `pubspec.yaml` stand auf `^3.9.0` und steht jetzt
auf `^3.12.1`.

**Die installierte SDK ist Dart 3.12.1, also genau die Untergrenze.**
`.github/workflows/gates.yml` nagelt Flutter 3.44.1 fest, das dieselbe
Dart-Fassung mitbringt. Der Neubau baut damit ab jetzt nicht mehr auf einer
älteren Flutter-Fassung. Wer eine ältere benutzt, bekommt einen
Auflösungsfehler, und das ist die billigste Form dieser Nachricht.

Zwei Pakete kommen dadurch in den Bau, nicht eines: `flutter_rotation_sensor
0.3.1` und transitiv `native_device_orientation 2.1.1`. Das zweite ist der Grund,
warum Regel 24 die **Paketfamilie** per Präfix verbietet und nicht nur den einen
Namen, genau wie Regel 21 es bei `geolocator_platform_interface` tut.

### Schritt 14 Teil 1: der Sensordienst und die Glättung

2148 → 2180 Tests. Vier neue Dateien unter `lib/services/orientation/`, eine
unter `lib/map/domain/`, dazu Regel 24 und vier Testdateien. **Die Verdrahtung in
`map_page.dart` ist ausdrücklich nicht dabei**, das ist Teil 2.

| Datei | Rolle |
|---|---|
| `services/orientation/device_heading.dart` | Wertobjekt, Zugang nur über `tryFrom` |
| `services/orientation/orientation_service.dart` | Vertrag plus untätiger Standard |
| `services/orientation/rotation_sensor_orientation_service.dart` | Vendor-Adapter, einziger Ort mit dem Paket |
| `services/orientation/orientation_providers.dart` | Provider |
| `map/domain/bearing_smoothing.dart` | Glättung und Wachhund-Schwelle, reine Rechnung |

**Der Zuschnitt spiegelt den Ortungsdienst**, bis zur Begründung: der Dienst
liefert die Richtung und glättet **nicht**. Eine Glättung im Vendor-Adapter liefe
nur auf einem Gerät, und eine Rechnung, die kein Test erreicht, ist beim nächsten
Umbau weg. Dieselbe Arbeitsteilung wie bei `locationAccuracyLimitInMeters`, das
beim Vertrag steht und nicht im Geolocator-Adapter.

**Sechs Pflichtmutationen, sechs Fälle.** Glättungsfaktor auf 1,0 (3 Tests rot),
Winkelnormalisierung entfernt (2), abschließendes `% 360` entfernt (6),
`NaN`-Abweisung entfernt (1), Normalisierung auf `[0, 360)` entfernt (5), das
`>` des Wachhunds zu `>=` (1).

#### Zwei Abweichungen von meiner Vorgabe, beide gemeldet und beide richtig

**1. Die Glättung ruft `shortestBearingDeltaDegrees` auf, statt die Formel
abzuschreiben.** Mein Auftrag sagte „wörtlich in derselben Form", was eine eigene
Kopie zugelassen hätte. Die Konstruktion `((x + 540) % 360) - 180` steht aber
schon geprüft in `map_camera_gate.dart`, und dieselbe Datei warnt im eigenen Kopf
vor getrennten Kopien („Getrennt driften sie"). Der Aufruf ist die konsequentere
Wahl, und beide liegen in derselben Domäne, Gate 6 erlaubt ihn also.

**2. Regel 24 bekommt keinen Eintrag für `flutter_rotation_sensor` in
`_domainBans`, und das war beim Schreiben des Auftrags nicht vorhersehbar.** Der
Paketname beginnt selbst mit `flutter_`, und damit greift in einer Domäne bereits
Regel 1 („Domain darf Flutter nicht importieren"). Ein zusätzlicher Regel-4-Eintrag
hätte für denselben Import **zwei** Meldungen erzeugt, also genau das Muster, das
das Skript an drei anderen Stellen ausdrücklich vermeidet (Test „Ä2"). Den
Regel-4-Eintrag hat deshalb `native_device_orientation` bekommen, das kein
`flutter_`-Präfix trägt.

**Das ist ein neuer Fall in der Regelmechanik:** `flutter_rotation_sensor` ist das
erste Vendor-Paket des Projekts, dessen Name mit `flutter_` beginnt. Wer das
nächste Heimatverzeichnis baut, prüft zuerst, ob sein Paket schon unter Regel 1
fällt.

#### Was die Paket-API tatsächlich hergibt, nachgelesen im Pub-Cache

- `RotationSensor` ist eine `@sealed class` mit **nur statischen** Mitgliedern,
  ohne Konstruktor. Anders als bei `Geolocator` gibt es damit **keine
  injizierbare Naht** für einen Testdoppelgänger. Das begrenzt, was am Adapter
  prüfbar ist, und steht im Kopf der Testdatei.
- Bezugsrahmen über `RotationSensor.referenceFrame`, Aufzählung `ReferenceFrame`,
  Standard `magneticNorth`. Der Adapter setzt ihn **ausdrücklich**, damit eine
  Änderung des Pakets nicht still die Richtung dreht.
- Der Azimut steht als `OrientationEvent.eulerAngles.azimuth` in **Radiant**,
  Bereich `[0, 2π)`, 0 bei Blick nach Norden, π/2 bei Osten. Derselbe Drehsinn
  wie eine Kompass-Gradzahl, die Umrechnung ist reine Skalierung.
- **Empirisch geprüft und nicht angenommen:** ein Quaternion mit einer
  `NaN`-Komponente trägt die `NaN` ohne Ausnahme bis zum Azimut durch, und genau
  deshalb hat `DeviceHeading.tryFrom` seine `NaN`-Wache. Ein **Null**-Quaternion
  dagegen löst in `Quaternion.toRotationMatrix()` ein `assert` aus (`l != 0.0`);
  unter `flutter test` sind Asserts aktiv, dieser Weg taugt also nicht als
  Testfall und ist verworfen.

#### Ein Befund am Rand, den ich nicht erklären kann

`dart analyze` meldet **24 Hinweise**, alle `prefer_initializing_formals`,
verteilt über 15 Dateien. Gate 2 bleibt auf Exit-Code 0, denn ein `info` kippt
`dart analyze` nicht.

**Ich habe vier Ursachen einzeln ausgeschlossen, alle gemessen:**

1. Die Anhebung der Dart-Untergrenze. Mit `^3.9.0` sind es dieselben 24.
2. Die Sprachfassung im `package_config.json`. Von Hand auf `3.9` gesetzt, wieder
   dieselben 24.
3. `analysis_options.yaml`. Unverändert, `git diff` leer.
4. Die Fassungen von `flutter_lints` und `lints`. In `pubspec.lock` unverändert;
   die 17 neuen Zeilen dort sind die zwei Sensorpakete und die SDK-Zeile.

Dazu eine Gegenprobe, die die Sache nur schärfer macht: `anchor_registry.dart`
wurde zuletzt am **28.08.2026** geändert, und einzeln analysiert meldet es den
Hinweis heute. Der Auslöser liegt also nicht im Code von heute.

**Und trotzdem passt es nicht zusammen.** Mehrfach an diesem Tag hat
`dart analyze` in dieser Sitzung wörtlich „No issues found!" ausgegeben, zwei
Zeilen Ausgabe insgesamt. Beide Beobachtungen können nicht gleichzeitig wahr
sein, und **welche falsch ist, habe ich nicht aufgelöst.** Die bequeme
Schlussfolgerung wäre „vorbestehend, also nicht mein Problem"; die ziehe ich
nicht, weil sie nicht belegt ist.

Zu entscheiden ist daran nichts Dringendes, aber zwei Dinge gehören gewusst: der
Vertrag von Gate 2 ist der Exit-Code, und der hält. Ob das Projekt `--fatal-infos`
will, ist eine eigene Frage, und die 24 Hinweise sind billig zu beheben, bis auf
sechs in der **erzeugten** Datei `app_strings.dart`, die dem Generator gehören
und nicht der Hand.

### Der Bezugsrahmen ist eine offene Verhaltensfrage, siehe E-59

Gewählt ist **magnetisch Nord**, der Standard des Pakets, und im Adapter
ausdrücklich gesetzt statt stillschweigend übernommen. Begründung: der
Android-Pfad der Quelle liest `deviceorientationabsolute`, und das ist
magnetometerbasiert.

**Offen ist, ob die Quelle auf iOS dasselbe tut.** `webkitCompassHeading` ist
nach Apples Dokumentation aus `CLHeading` abgeleitet, und dort gibt es
`trueHeading` **und** `magneticHeading`. Träfe die Quelle dort das wahre Nord,
wären ihre beiden Zweige nicht deckungsgleich, und die Abweichung wäre die
örtliche Missweisung, in Mitteleuropa je nach Ort ungefähr 2 bis 5 Grad, also
**mehr** als die Totzone von 1,5 Grad und damit sichtbar. Als E-59
festgehalten.

### Schritt 14 Teil 2: die Verdrahtung, und damit ist Schritt 14 zu

2180 → 2192 Tests. Vier Dateien geändert, keine neue. Die Karte folgt jetzt der
Blickrichtung des Geräts.

**Wie wenig dafür nötig war, ist der eigentliche Befund.** Alles Tragende stand
schon: `MapCameraFollowKind.compassBearing` samt Fundstellen im Absichtstyp, die
1,5-Grad-Totzone und die Unterdrückungsgründe im Gate, `isCompassDead` im
Top-Chrome mit der Deckkraft 0,55 der Quelle. Gefehlt hat das Bindeglied, und das
sind eine Absichtsfunktion und ein Abonnement.

| Stelle | Was dazukam |
|---|---|
| `map_camera_intents.dart` | `compassBearingFollowIntent`, die sechste Absicht |
| `map_page.dart` | Abonnement, Glättungszustand, Wachhund-Takt, `isCompassDead` |

**Der Bewegungstyp ist `MapCameraImmediate`, und das ist nachgelesen und nicht
gewählt:** `map_camera.dart` sagt wörtlich, dieser Typ entspreche `jumpTo`
**und** `setBearing` der Quelle, und `screen-map.jsx:2838` ist genau der Aufruf
dieser Absicht. Eine Animation wäre bei einem bis zu 60 Hz schnellen Strom
ohnehin falsch: jede neue Ausgabe unterbräche die vorherige, bevor sie zu sehen
wäre.

#### Ein Paritätsdetail, das nicht im Auftrag stand

Der Wachhund bekommt beim Start eine **Grundlinie**, bevor der erste Sensorwert
da ist. Die Quelle tut dasselbe und sagt auch warum: `compassLastEventRef.current
= Date.now()` beim Registrieren der Zuhörer (`screen-map.jsx:2858`, Kommentar
„give watchdog a baseline so it doesn't fire instantly"). Ohne sie gälte der
Kompass in der Sekunde zwischen Bildschirmstart und erstem Wert als tot, und die
Nadel wäre beim Öffnen der Karte kurz abgeblendet.

#### Die Entscheidung zum unsichtbaren Reiter, und ihr Preis

Abonnement und Wachhund laufen weiter, nur die Absicht geht nicht an den Host,
solange der Zweig unsichtbar ist. Dieselbe Abwägung wie beim Ortungsstrom, der
aus demselben Grund weiterläuft.

**Der Preis ist benannt:** der Sensor bleibt an, auch wenn niemand hinsieht. Der
Gewinn ist, dass die Karte beim Zurückkommen sofort einer eingelebten Richtung
folgt statt einer kaltgestarteten, und dass der Wachhund den wahren Stand zeigt
statt einer Pause, die nur am Tabwechsel lag.

#### Vier von fünf Mutationen gefangen, und die fünfte ist ehrlich offen

Rohwert statt Glättung (2 Tests rot), fehlende Kündigung im `dispose` (ein
`StateError` beim Entsorgen), Wachhund-Takt von 2 auf 60 Sekunden (der Kompass
bleibt fälschlich lebendig), `isCompassDead` fest auf `false` (derselbe Test).

**Die fünfte ist nicht fangbar, und es ist kein Test dafür erfunden worden.**
`setState` bei jedem Kopfwert statt nur bei einer echten Änderung ändert allein
die **Zahl der Neuaufbauten**, und die ist von außen nicht beobachtbar:
`_smoothedBearing` wird nirgends gezeichnet. Ein Rebuild-Zähler wäre genau der
Testhaken, den dieselbe Datei an anderer Stelle (`debugBuildBalloonImages`) schon
einmal begründet wieder ausgebaut hat. Die bedingte Fassung ist trotzdem gebaut,
sie ist richtig, nur unbewiesen.

#### Eine Abweichung von meiner Vorgabe, und sie war nötig

Ich hatte `DateTime.now()` als Rückfall für die Zeitquelle des Wachhunds
vorgegeben. Das wäre falsch gewesen: `DateTime.now()` wird von `fake_async` und
`tester.pump()` **nicht** mitverschoben, ein Test dagegen bräuchte also entweder
`package:clock` (ein neues, zustimmungspflichtiges Paket) oder echtes Warten, und
Warten verbietet `.claude/rules/tests.md`. Übernommen ist stattdessen das im
Karten-Layer schon geprüfte Muster: eine `Duration Function()` mit einer
laufenden `Stopwatch` als Vorgabe, wie in `map_camera_host.dart`.

#### Zwei Testaufbau-Fallen, beide schon dokumentiert und trotzdem getreten

Sie stehen hier, weil sie beim nächsten Mal wieder Zeit kosten:

1. **Zwei frische `ProviderContainer` in einem Test** lassen den ersten mit einem
   unversorgten Timer aus `factOverlayProvider` zurück, und das fällt erst in der
   Invariantenprüfung auf. Die bestehende Suite verwendet an anderer Stelle
   deshalb einen Container weiter.
2. **Eine über einen Strom ausgelöste Zustandsänderung braucht zwei `pump()`**,
   einen für die Zustellung und einen für den Neuaufbau. Dasselbe Muster wie bei
   `emitFix`.

#### Was jetzt gilt und was nicht

Schritt 14 ist **im Code und in den Tests fertig**. Ungeprüft bleibt er **am
Gerät**: dass sich die Karte beim Drehen des Telefons wirklich mitdreht, kann
kein Widget-Test zeigen, und der Emulator braucht weiterhin den Neustart des
Rechners. Die Aussage „die Karte folgt dem Kompass" ist damit strukturell belegt
und optisch unbestätigt, wie alles seit dem 29.08.2026.

## Die Architekturprüfung des Kerns, 31.08.2026

Nachgeholt am Tag des Einbaus, weil `HANDOFF.md` verlangt, den
`architecture-guardian` **vor** den großen Brocken zu fahren und nicht danach,
und weil beim D-17-Block schon einmal die fehlende Prüfung als Risiko benannt
stehen blieb. Sie hat drei echte Befunde gebracht, und der erste ist die Klasse,
die hier historisch am teuersten war.

### Befund 1: eine Rücknahmebedingung, die als erfüllt gelesen wird und nicht erfüllt ist

**Der schwerste, und er stand in meinem eigenen ADR.** ADR-008 führte als
Review-Auslöser: „`HuntPlan` and `HuntStop` move from `challenges/application` to
`challenges/domain`. Their own takeback condition is tied to this decision; the
move is behaviour-neutral and was deliberately left out of this change."

Das liest ein Nachfolger als „Bedingung erfüllt, Umzug fällig". Nachgerechnet ist
sie zu **einem Viertel** erfüllt: `hunt_plan.dart:14-21` nennt vier Fremdtypen,
die der Umzug bräuchte, und ADR-008 löst genau einen davon.

| Typ | Status nach ADR-008 |
|---|---|
| `PuzzleDifficulty` | gelöst, liegt im Kern |
| `FactCoordinates` | gesperrt durch Aufnahmeregel 3, siehe D-9 |
| `FactPuzzle` | **dauerhaft** gesperrt: eine Entität, und der Kern nimmt keine |
| `FactId` | gesperrt durch Aufnahmeregel 1 |

Der Fall `FactPuzzle` ist der entscheidende: das Verbot hängt **nicht** an D-9,
sondern an einer eigenen Regel des Kerns, und keine künftige D-9-Antwort hebt es
auf. Der Umzug „ohne Feldänderung", wie `hunt_plan.dart` es formuliert, ist damit
nicht möglich, sondern setzt einen Umbau von `HuntStop` voraus, also genau eine
Feldänderung. Behoben als Nachtrag in ADR-008.

### Befund 2: die Vorhersage im ADR war die falsche Regel

ADR-008 sagte, Aufnahmeregel 4 komme als erste unter Druck. Die Prüfung hat mit
dem besseren Argument widersprochen: **Regel 3 bricht zuerst, und zwar an genau
der Baustelle aus Befund 1.** `HuntStop.position` baut eine `MapPosition` aus
`fact.coordinates`; wer den Umzug versucht, braucht `FactCoordinates` im Kern,
und das ist der Typ, den Regel 3 mit der D-9-Messung ablehnt. Dann steht jemand
vor der Wahl: Umzug bleibt liegen, oder Regel 3 wird für „nur die Lage, ohne
Verhalten" aufgeweicht. Die Vorhersage steht jetzt im ADR, damit dieser Moment
als der vorhergesagte erkennbar ist und nicht als neue Idee.

### Befund 3: zwei der vier Aufnahmeregeln waren Ritual und keine Kontrolle

Nur Regel 2 (reines Dart) ist maschinell, als Regel 23. Regel 4 („jeder Eintrag
steht im ADR") war eine Absichtserklärung: nichts hinderte einen Commit daran,
einen Typ nach `lib/kernel/` zu legen, ohne ADR-008 anzufassen.

**Für Regel 4 gibt es eine billige maschinelle Näherung**, und sie ist gebaut:
`test/kernel/kernel_admission_test.dart` liest jede Deklaration auf oberster
Ebene unter `lib/kernel/` und vergleicht sie mit der Inhaltstabelle von ADR-008,
**in beide Richtungen**. Ein Typ ohne Eintrag ist rot, ein Eintrag ohne Typ
ebenso, denn eine veraltete Tabelle ist die einzige Buchführung dieses
Kopplungskanals. Dazu eine dritte Zusicherung auf genau die zwei heute
entschiedenen Typen: sie schlägt bei gewolltem Wachstum absichtlich an und macht
ADR-008s eigenen Auslöser „the kernel grows past a handful of types" sichtbar.

**Regel 1 und Regel 3 bleiben Review-Sache, und das ist kein Versäumnis.** Beide
sind Aussagen über Bedeutung. Eine Prüfung, die „zwei Importe existieren" mit
„zwei Domänen brauchen es" verwechselt, wäre schlechter als eine offene
Review-Pflicht, weil sie wie eine Kontrolle aussähe. Das steht so im Kopf des
Tests.

### Zwei Präzisierungen, die keine Fehler waren

**Die Ablehnung von `FactId` stand auf schwächerem Grund als der Rest**, und das
war im ADR nicht kenntlich. `FactCoordinates` ist strukturell ausgeschlossen
(rollengebundenes Verhalten, gemessen), `FactId` nur deshalb, weil
`challenges/application` heute ganze `Fact`-Objekte hält. Das ist eine
Momentaufnahme des Datenmodells und kippt, sobald `HuntStop` demselben Muster
folgt wie `ActiveHunt`, das schon heute Koordinaten statt einer Entität trägt.
Jetzt als Nachtrag benannt.

**Die Abwägung gegen Option (c) war unvollständig.** Das ADR verwarf sie mit dem
Wortlaut von ADR-007. Technisch war sie die billigste: Gate 6 sperrt nur die
`domain`-Schicht, `hunt_plan.dart` importiert `facts/domain` aus `application`
heute schon. Der tragende Grund gegen (c) ist ein anderer und stand nicht da: sie
hätte D-18 gelöst und die zwei Kopien in `puzzles/domain` stehen gelassen, also
ADR-006s benannten Preis nicht bezahlt und das Risiko der stillen Abweichung
offen gelassen. Ergänzt.

### Ein Widerspruch in zwei akzeptierten Dokumenten

`project-structure.md` führt in seinem `core`-Baum ein `geo/`, und
`api-and-domain-design.md` nennt `GeoPoint` unter den Beispielen für lohnende
Wertobjekte. Beides ist vor der Antwort auf D-9 geschrieben und widerspricht ihr:
es bleibt bei drei lokalen Koordinatentypen, und ADR-008 schließt einen geteilten
über Regel 3 aus. Der `core`-Baum trägt jetzt eine Notiz dazu, statt gelöscht zu
werden, denn ein stillschweigend entfernter Plan sieht aus wie ein Versehen.

### Die zweite Prüfung, an der Umsetzung statt an der Entscheidung

Parallel zur Architekturprüfung lief eine Code-Review über alle drei Blöcke des
Tages, mit eigenen Wegwerf-Proben und selbst gefahrenen Gates. Sie hat zwei
Befunde gebracht, und **beide betrafen meine Dokumente und nicht den Code**.

**Befund A, der wichtigere: „Regel 23 setzt beide Richtungen durch" war falsch,
und die Regel ist weiter als ich sie geschrieben hatte.** Gemessen mit Proben:
die Innenseite des Kerns ist dicht, auch gegen einen relativen Import hinaus,
gegen `export` statt `import` und in Unterordnern. Die andere Seite ist **keine
Beschränkung**, sondern eine Erlaubnis, und die hat nichts zu prüfen.

Dazu der Teil, der die Regel selbst ändert: `dependency-rules.md` führte den Kern
nur in der Domänen-Zeile, und ADR-008 nannte ihn „the one place a **feature
domain** may reach outside itself". Gemessen importieren ihn auch Application,
Presentation und Data, in fünf Dateien. **Das ist kein Wildwuchs, sondern
notwendig:** `Fact.easiestPuzzleDifficulty` gibt einen Kern-Typ zurück, eine
Schicht, die ihn nicht nennen darf, könnte die Domänen-API nicht benutzen. Der
Kern liegt unter allen Schichten, wie `dart:core`. Beides ist korrigiert, in der
Tabelle, in Regel 23 und als Nachtrag in ADR-008.

Der Preis davon ist benannt statt weggeredet: ein Kern-Typ kann in einer
Widget-Signatur auftauchen, ohne dass ein Gate widerspricht. Heute harmlos, weil
beide Einträge Wertobjekte ohne Verhalten sind. Harmlos bleibt es genau so lange,
wie Aufnahmeregel 3 hält.

**Befund B: ein Satz in diesem Dokument war gemessen falsch.** Er lautete „eine
fehlende oder ausdrücklich leere Stufe bleibt gültig". Für den leeren String ist
das falsch, er verwirft die Nutzlast wie jede andere unauflösbare Zeichenkette.
Der Kommentar im Code war richtig, die Prosa nicht, und der Fall hatte keinen
Test. Beides behoben, siehe den Abschnitt zur Nutzlast.

**Ein dritter Punkt ist kein Fehler, sondern eine unbenannte Annahme.** Die Länge
von `unlockedHintIndices` ist nicht begrenzt; eine Nutzlast mit 500.000 Einträgen
lief anstandslos durch, gemessen. Tragbar, weil die einzige Schreibquelle der
Gerätespeicher dieser App ist. Eine Obergrenze wäre eine erfundene
Geschäftsregel. Die Annahme steht jetzt im Feldkommentar, mit dem Satz, der sie
fällig macht: sobald eine zweite Quelle diese Nutzlast schreibt, ist sie weg.

**Was die Code-Review nachgerechnet und bestätigt hat**, weil eine Zahl, die
niemand nachrechnet, eine Behauptung ist: die 67 Zeilen netto, die 156 Zeilen
Kern, die drei Domänendateien zum Stand des Kern-Commits, die Testzahl 2144, die
vier Gates und die drei Drift-Werkzeuge. Dazu die Formangriffe auf die Nutzlast
(Map, String, `null`-Element, ganzzahliger `double`, Rand-Leerzeichen), die
Unveränderlichkeit der Indexliste und die reihenfolgeunabhängige Gleichheit. Und
dass nach dem Löschen der drei Dateien **kein** Verweis auf die alten Namen
zurückgeblieben ist, auch nicht in `docs/`.

### Was die Prüfung ausdrücklich nicht beanstandet hat

Der Kern ist nicht `core` mit anderem Namen: seine Zäunung ist strenger, in beide
Richtungen maschinell, und mit ADR-Pflicht je Eintrag, während `core` nur Regel 11
hat, eine Namensliste, die bei `core/anchors/` schon einmal nicht ausreichte. Und
keine Cross-Feature-Kante verschwindet oder wird versteckt: `puzzles → facts`
bleibt, weil der Übersetzer weiterhin eine **Entität** übersetzt und nicht nur
die jetzt geteilten Werte.

## Die Jagd-Nutzlast auf Fassung 2, 31.08.2026

Zwei Inhalte, **eine** Formänderung. 2131 → 2144 Tests, alle vier Gates auf
Exit-Code 0. Das Hinweis-Feld trägt jetzt die Indizes der freigeschalteten
Hinweise (`unlockedHintIndices`), und die Jagd trägt ihre Schwierigkeitsstufe
(`difficulty`, nullbar). `payloadVersion` steht auf 2, die Schlüssel heißen
`hintIndices` und `difficulty`.

**Warum zusammen und nicht nacheinander.** Jede Erhöhung von `payloadVersion`
verwirft einen gespeicherten Spielstand. Seit der Persistenz von heute Vormittag
liegen echte Nutzlasten auf echten Geräten, das ist also kein theoretischer Preis
mehr: nacheinander hätte zwei Spielstände gekostet, zusammen kostet es einen.

### Zwei Entscheidungen, die nach Regelbruch aussehen und keiner sind

**1. `tryFrom` normalisiert die Indexliste, statt eine unsortierte abzuweisen.**
Sortieren und Duplikate entfernen sieht wie das „Reparieren" aus, das ADR-007
verbietet. Es ist keins: die freigeschalteten Hinweise sind eine **Menge**,
Reihenfolge und Mehrfachnennung tragen keine Bedeutung, also wählt das
Normalisieren nur eine kanonische Darstellung desselben Werts. Ohne die Regel
wären `[0, 1]` und `[1, 0]` zwei verschiedene Jagden, und ein Aufrufer, der die
Liste aus der Iterationsreihenfolge eines `Set` baut, würde zufällig scheitern.

**2. Ein unbekannter Stufen-Code verwirft die ganze Nutzlast.** Nicht
„wiederherstellen ohne Stufe". Der Präzedenzfall steht in derselben Datei:
`_durationOfMinutes` verwirft bei einer unbekannten Dauer. Eine Jagd, deren Stufe
still von der abweicht, die der Spieler gesehen hat, ist schlimmer als ein
Neustart.

**Hier stand zuerst ein falscher Satz, und die Code-Review hat ihn gemessen.** Er
lautete „eine fehlende oder ausdrücklich leere Stufe bleibt gültig". Richtig ist
nur die erste Hälfte: ein fehlender Schlüssel und ein ausdrückliches `null` sind
gültig und ergeben keine Stufe. Ein **leerer String** ist dagegen eine
unauflösbare Zeichenkette und verwirft die Nutzlast, genau wie `'episch'`. Der
Kommentar im Code hat das nie anders behauptet, die falsche Aussage stand
ausschließlich hier. Der Fall hat jetzt einen eigenen Test, denn er hatte keinen:
geprüft war nur `'episch'`.

Keine Obergrenze für einen Index, aus dem Grund, der schon am alten Feld stand:
die Zwei aus `HINT_COSTS` hängt an Schritt 37, und eine Prüfung darauf würde nach
einer Preisänderung eine **gültige** Nutzlast verwerfen.

### Sieben Pflichtmutationen, sieben Fälle

Alle sieben sind gefallen, keine hat überlebt. Sortierung entfernen (3 Tests
rot), Duplikat-Entfernung entfernen (1), `List.unmodifiable` durch eine normale
Liste ersetzen (1), Abweisung negativer Indizes entfernen (2), Elementprüfung der
Liste entfernen (1), unbekannten Stufen-Code still durchlassen (1),
`payloadVersion` auf 1 zurücksetzen (8).

**Ein Ergebnis ist genauer als „gefallen" und gehört dazu.** Bei der fünften
Probe fällt der Test nicht über den `null`-Rückgabewert, sondern über einen
`CastError`: weil die geparste Liste auf `List<int>` typisiert ist, erzwingt das
Entfernen der Wache eine implizite Umwandlung, und die wirft. Der Test wird rot,
die Wache ist also nachgewiesen, aber die Fehlerform ist eine andere als bei den
übrigen sechs. Wer das nicht weiß, hält den Zweig für stärker geprüft, als er
ist.

### Ein Fund am Rand, und er lag in meinem eigenen Test

`key_value_active_hunt_store_test.dart` baute die kaputte Nutzlast über
`toPayload().map((k, v) => MapEntry(k, v!))`. Mit einer nullbaren Stufe stirbt
dieser `!` an `null`. Der erste Reflex war, die Testvorgabe an das Konstrukt
anzupassen, also der Jagd eine Stufe zu geben, damit der `!` nicht mehr trifft.
**Der Reflex war falsch, und die Richtung ist die Lehre:** der `!` war von Anfang
an überflüssig, ich hatte nur das innere Literal auf `<String, Object>` statt
`<String, Object?>` getippt, und `jsonEncode` nimmt `Object?`. Behoben ist jetzt
das Konstrukt. Die Stufe bleibt trotzdem gesetzt, aber aus dem richtigen Grund:
so trägt der Rundlauf durch `jsonEncode` eine echte Stufe, und der Weg über
`fromCode` wäre sonst in dieser Datei nirgends geprüft.

## Der geteilte Kern, 31.08.2026

ADR-008, Antwort auf D-18. Nicht einer der 50 Schritte, sondern die Änderung des
Grenzverlaufs, an dem drei Schritte hingen. 2112 → 2131 Tests, alle vier Gates
auf Exit-Code 0, die drei Drift-Werkzeuge mit `--check` auf 0.

**Der Kern nimmt weniger Platz ein, als er freimacht.** `lib/` schrumpft netto um
**67 Zeilen**: 156 Zeilen neuer Kern gegen 289 gelöschte, davon 178 aus drei
gelöschten Dateien.

| Was | Vorher | Nachher |
|---|---|---|
| Schwierigkeitsstufe | `FactPuzzleDifficulty` in `facts/domain` **plus** wortgleiche Kopie `PuzzleDifficulty` in `puzzles/domain` | `PuzzleDifficulty` in `lib/kernel/` |
| Operand | `FactPuzzleOperand` in `fact_puzzle.dart` **plus** Kopie `PuzzleOperand` in `puzzles/domain` | `PuzzleOperand` in `lib/kernel/` |
| Übersetzer | `_difficulty` als `switch`, `_operand` als Feldkopie | beide gelöscht, die Umrechnung ist eine Zuweisung |

### Was daran die Auflockerung ist, und wie klein sie gehalten wurde

**Genau ein zusätzlich erlaubter Importpfad** für Domänen:
`package:fact_app/kernel/`. Kein Loch in Regel 11, keine Ausnahme je Fall, keine
Erlaubnisliste, die jemand pflegen muss. Das ist Regel 23 in
`dependency-rules.md`.

Die Gegenrichtung ist die wichtigere und deshalb ebenfalls maschinell: der Kern
selbst darf **nur** `dart:`, sich selbst und die leere Liste
`_domainAllowedPackages`. Als **Erlaubnisliste** und nicht als Verbotsliste, aus
demselben Grund wie bei der Domäne: ein Vendor-Paket, an das niemand gedacht hat,
muss abgelehnt werden und nicht durchrutschen. Alles im Kern sieht jede Domäne.

**Beide Richtungen sind an der echten Ablage nachgewiesen, nicht nur im Test.**
Drei Domänendateien in zwei Features importieren den Kern heute
(`facts/domain/entities/fact.dart`, `fact_puzzle.dart`,
`puzzles/domain/entities/puzzle.dart`), und Gate 3 steht dabei auf 0. Eine
Wegwerf-Probe `lib/kernel/_probe.dart` mit einem Supabase-Import hat Gate 3 auf
**Exit-Code 1** gebracht, mit genau der Regel-23-Meldung; nach dem Löschen wieder
0. Dazu fünf feste Testfälle unter „Ä14" in `check_architecture_test.dart`, drei
Verstoßproben und zwei stille.

### Was der Kern ausdrücklich nicht bekommt

- **Die drei Geo-Typen aus D-9.** Aufnahmeregel 3 in ADR-008 lehnt sie ab, und
  das ist die Messung von D-9 als Regel geschrieben: `FactCoordinates` prüft
  Rohwerte, `MapPosition` rechnet Haversine, ein geteilter Typ müsste beide
  Rollen tragen. D-9 bleibt bei Variante (b).
- **`FactId`.** `challenges/application` hält heute ganze `Fact`-Objekte und
  braucht die Kennung nicht einzeln. Aufnahmeregel 1 nicht erfüllt.
- **Einen Ersatzwert für die Stufe.** Der Kern wäre der bequemste Ort und
  deshalb der schlechteste: welcher Ersatzwert gilt, ist eine Belohnungsfrage von
  `puzzles` und `progression`. Im Kern wäre sie vor allen drei Domänen versteckt.
- **Entitäten.** `FactPuzzle` bleibt in `facts/domain`, und `puzzles/domain` darf
  es weiterhin nicht sehen. Der Übersetzer in `puzzles/application` bleibt genau
  deshalb bestehen.

### D-18 ist freigemacht und noch nicht gebaut, und das ist Absicht

Die laufende Jagd **kann** ihre Stufe jetzt tragen. Sie bekommt sie trotzdem in
dieser Änderung nicht, denn beides zusammen wäre teurer als nacheinander, und
zwar in der falschen Richtung: die Umstellung des Hinweis-Felds von einer Anzahl
auf Indizes erhöht `ActiveHunt.payloadVersion`, die Schwierigkeitsstufe ebenso.
**Zwei Erhöhungen hintereinander verwerfen einen gespeicherten Spielstand
zweimal, eine verwirft ihn einmal.** Seit dem 31.08.2026 liegen echte Nutzlasten
auf echten Geräten, das ist also kein theoretischer Preis mehr. Beides gehört in
einen Zug.

### Zwei Nachwirkungen in akzeptierten Dokumenten

**ADR-006 hat seinen eigenen Auslöser vorhergesagt und damit recht gehabt.** Es
führte die Doppelung als „known, measured cost of the domain boundary" und nannte
als Review-Auslöser wörtlich den Fall, der jetzt eingetreten ist. Beides steht
dort nun als bezahlt. Der nützliche Teil daran ist die Vorhersage: eine als Preis
benannte Konsequenz mit passendem Auslöser hat die nächste Entscheidung finden
lassen, ohne dass jemand suchen musste.

**`HuntPlan` und `HuntStop` bleiben in `challenges/application`.** Ihre
Rücknahmebedingung hängt an genau dieser Entscheidung („zieht ohne Feldänderung
nach `domain/` um"), und sie ist damit fällig. Der Umzug ändert kein Verhalten
und ist deshalb nicht mitgemacht; er steht als Review-Auslöser in ADR-008 und
gehört als **Mitteilung** in den nächsten Dairen-Block, nicht als Frage.

## Die erste Persistenz, 31.08.2026

Nicht einer der 50 Schritte, aber Voraussetzung für die Schritte 36 und 37 und
für ADR-007. 2048 → 2112 Tests, alle vier Gates auf Exit-Code 0, die drei
Drift-Werkzeuge mit `--check` auf 0.

**Was entstanden ist.** Fünf neue Dateien in `lib/`, sieben neue Testdateien.

| Datei | Rolle |
|---|---|
| `core/preferences/key_value_store.dart` | Vertrag, plus flüchtige Umsetzung |
| `services/preferences/shared_preferences_key_value_store.dart` | Vendor-Adapter, `loadKeyValueStore` |
| `features/identity/data/key_value_first_launch_store.dart` | `fact_has_launched` |
| `app/onboarding/key_value_tour_store.dart` | `fact_tour_shown` |
| `features/settings/data/key_value_audio_mode_store.dart` | `fact_audio_mode` |
| `features/settings/data/key_value_language_preference_store.dart` | `fact_lang` |
| `features/challenges/data/key_value_active_hunt_store.dart` | `fact_active_challenge` |

### Warum ein Vertrag in `core` und nicht fünfmal das Paket

Selbst entschieden, Stufe 2, und hier begründet, damit widersprochen werden kann.

ADR-007 nennt für den Jagd-Speicher `challenges/data` als Ort, und die vier
anderen Verträge sagen wortgleich, wer sie füllt. Fünf Umsetzungen an fünf Orten,
die alle `shared_preferences` holen, wären fünf Stellen mit Speichertechnik
gewesen. Ein Vertrag in `core/preferences/` ist ein Ort weniger, und das Vorbild
stand schon im Projekt: `core/diagnostics/diagnostic_sink.dart` hält den Vertrag,
`services/diagnostics/` die Umsetzung.

Drei Dinge trägt die Variante, die fünf direkte Paketnutzungen nicht getragen
hätten:

1. **Ein Heimatverzeichnis**, also Regel 22, in derselben Bauart wie 19 bis 21.
   Mit fünf Aufrufern gäbe es fünf Heimaten und damit keine.
2. **Tests ohne Plattformkanal.** Die fünf Speicher-Tests brauchen weder
   `setMockInitialValues` noch eine initialisierte Bindung.
3. **Regel 11 bleibt gewahrt.** Der Vertrag kennt Schlüssel und Werte, keine
   Jagd, keine Sprache, kein Audio.

ADR-007 ist damit nicht verletzt: die persistente Jagd-Umsetzung liegt in
`challenges/data`, sie hängt nur am Core-Vertrag statt am Paket.

### Regel 22 war schon geschrieben, als sie noch nicht galt

Der Doku-Block von `_geoSdkBans` in `tool/check_architecture.dart` führte
`shared_preferences` unter „Was die Regel nicht kann", und zwar mit **zwei
ausdrücklich benannten Bedingungen**: das Paket stehe nicht in `pubspec.yaml`,
und es gebe „keine getroffene Entscheidung, die ein Heimatverzeichnis benennt.
Eine Regel wäre hier eine Entscheidung, keine Durchsetzung."

Diese Änderung hebt beide Bedingungen auf. Regel 22 ist deshalb keine neue
Entscheidung, sondern die Durchsetzung, auf die derselbe Kommentar gewartet hat.
Die Lehre ist allgemein: ein Kommentar, der seine eigene Ablaufbedingung nennt,
ist mehr wert als einer, der nur begründet. Er wird nämlich von selbst fällig.

### `getBool` wirft, und gelesen wird vor dem ersten Bild

Der teuerste Fund, gemessen und nicht vermutet. `SharedPreferences.getBool`
castet den Wert aus dem Zwischenspeicher hart (`_preferenceCache[key] as bool?`)
und **wirft** eine Ausnahme, wenn dort ein Wert anderen Typs liegt. Genau das
entsteht bei einem Formatwechsel, also bei einer Änderung wie der, die als
Nächstes ansteht.

Gelesen wird in `bootstrap()`, vor dem ersten Bild. Ohne das `try` im Adapter
wäre ein Formatwechsel also nicht eine verworfene Präferenz, sondern ein Absturz
beim Start, und zwar auf jedem Gerät, das den alten Wert noch liegen hat. Der
Test dazu ist grün
(`shared_preferences_key_value_store_test.dart`, „ein falsch typisierter Wert
liefert null statt einer Ausnahme").

### Was ungeprüft bleibt, und warum es benannt statt versteckt ist

Der Zweig in `_write`, der auf ein `false` als Rückgabewert von `setBool`
reagiert statt auf eine Ausnahme. Die Test-Plattform
(`InMemorySharedPreferencesStore`) antwortet immer mit `true`. Erreichbar wäre
der Zweig nur über ein eigenes `SharedPreferencesStorePlatform`, und das liegt in
`shared_preferences_platform_interface`, einem Paket, das heute nur transitiv im
Baum steht. Ein weiteres Paket in `dev_dependencies` ist zustimmungspflichtig und
für einen Zweig dieser Größe nicht beantragt.

**Der Zweig bleibt damit eine Behauptung.** Er steht im Kopf der Testdatei und in
ADR-007, statt unbemerkt mitzulaufen.

### Zwei Nebenwirkungen, die nicht bestellt waren

**`productionProviderScope` hat einen Pflichtparameter mehr.** Ein Standardwert
wäre bequem gewesen und hätte genau den stillen Ausfall gebaut, gegen den diese
Funktion samt `bootstrap_test.dart` überhaupt existiert: eine App, die startet,
heil aussieht und sich nichts merkt. Der Preis sind zehn angepasste Aufrufe im
Test, gelöst über einen Helfer `_scope()`.

**Sieben Vertrags-Dokumente waren nach dieser Änderung falsch.** Alle fünf
Speicher-Verträge sagten „Flüchtiger Standard, solange nichts persistiert" und
nannten die praktische Folge („das Tutorial erscheint bei jedem Start erneut"),
`language_preference_store.dart` behauptete zusätzlich, `shared_preferences` sei
„im Projekt bewusst nicht installiert", und `active_hunt_store.dart` führte alle
vier anderen als flüchtig. Das ist mit derselben Änderung nachgezogen, weil ein
stehen gelassener Satz dieser Art die nächste Sitzung in die falsche Richtung
schickt.

## Arbeit außerhalb der 50 Schritte

Nicht im REBUILD_PLAN, aber notwendig:

- [x] **Lint-Pflicht in den Dokumenten angepasst.** `quality-gates.md`,
  `architecture-overview.md` §16 und `engineering-principles.md` führen
  `riverpod_lint` nicht mehr als erfüllbare Pflicht, sondern als begründete
  Abweichung mit prüfbarer Wiederaufnahme-Bedingung. ADR-003 bleibt bewusst
  unberührt: dort steht die Aussage in den Konsequenzen, nicht in den Regeln.
- [x] **Architektur-Gegenüberstellung.** Parity-Spec gegen die fünf ADRs,
  Domain-Map und Dependency-Rules. Ergebnis: 21 offene Entscheidungen, unten
  die noch offenen davon.
- [x] **`tool/check_architecture.dart`.** Die neun Prüfungen aus
  `docs/engineering/quality-gates.md`. Ersetzt teilweise `riverpod_lint`, das
  nicht auflösbar ist.
- [x] **Aufarbeitung der ersten Review.** Neun verifizierte Erkennungslücken im
  Architektur-Check geschlossen, das Skript von 371 auf 989 Zeilen mit einem
  eigenen Scanner, der Kommentare und String-Literale maskiert. Token-Paare
  getrennt, erfundener Schattenwert entfernt.
- [x] **Testabdeckung für `tool/check_architecture.dart`.** 53 Black-Box-Tests
  in `test/tool/`, die das Skript als Prozess gegen temporäre Bäume prüfen,
  vier Prozessaufrufe, rund 6 Sekunden. Mit Mutationsproben belegt: eine
  absichtlich blind gemachte Prüfung macht die Suite rot.
- [x] **Sechs weitere Lücken im Architektur-Check geschlossen.** Schichtmuster
  greifen jetzt auch bei verschachtelten Feature-Strukturen (vorher fielen
  `features/x/unterstruktur/domain/` komplett aus allen Prüfungen). Die Domäne
  hat eine **Erlaubnisliste** statt einer Verbotsliste, und die Liste ist
  derzeit leer, weil kein Paket aus `pubspec.yaml` qualifiziert. Regel 7 gilt
  auch in `application`, `presentation` darf nicht auf das eigene `data`
  zeigen, `integration_test/` wird mitgelesen, und `presentation` wird auch
  außerhalb von `features/` geprüft.
- [x] **Echte Schriften in Widget-Tests.** `test/support/app_fonts.dart`.
  `flutter test` lädt die Schriften aus `pubspec.yaml` nicht und zeichnet jede
  Glyphe als Quadrat der Schriftgröße. Jede Maß- und Überlaufprüfung hat
  vorher ein Layout geprüft, das es auf keinem Gerät gibt: „FACT" in Nunito
  Black 64 belegt dort 256 statt 166 Pixel, und die Knopfzeile des Audio-Dialogs lief schon bei
  Skalierung 1.0 um. Aufruf **nur aus `setUpAll`**, im Rumpf von `testWidgets`
  hängt `FontLoader` in der `FakeAsync`-Zone. Bytes werden synchron gelesen und
  in ein `SynchronousFuture` gepackt, `rootBundle` funktioniert nicht, weil
  Schriften in `FontManifest.json` stehen und nicht im Asset-Manifest.
- [x] **`reportDetached` für abgekoppelte Arbeit.**
  `lib/core/async/detached_work.dart`. `docs/engineering/flutter.md:151`
  verlangt „an explicit helper **and error reporting**"; drei Aufrufstellen
  hatten nur den Helfer. Ohne Meldung heißt ein gescheiterter Schreibvorgang:
  Zustand sagt `true`, Speicher sagt `false`, nach dem Neustart ist die
  Einstellung weg, und nirgends liegt eine Spur.
- [ ] **Der Provider in `features/facts/data/` ist eine Sackgasse, und sein
  Kommentar behauptet das Gegenteil.**
  `lib/features/facts/data/repositories/supabase_fact_repository.dart`
  deklariert `factRepositoryProvider` neben der Implementierung und schreibt
  dazu, Widgets und Notifier lesten „diesen Provider". Genau das können sie
  nicht: `presentation → data` wird von `tool/check_architecture.dart` als
  Regel 17 gemeldet. Dasselbe gilt für `factRemoteDataSourceProvider`.
  Es ist **kein** Regelverstoß, weil es heute nur die App-Komposition liest,
  aber es ist ein Kopiervorbild mit falscher Begründung. Der Weg, der
  funktioniert, steht seit Schritt 9 in `lib/features/identity/`: Vertrag in
  `domain/repositories/`, Provider auf den Vertrag typisiert in
  `presentation/notifiers/`, Implementierung per Override aus `bootstrap.dart`.
  Behebung gehört zu dem Schritt, der `facts` an die Karte hängt, nicht
  hierher. Die Regel dahinter ist mit E-32 seit dem 28.08.2026 geklärt, siehe
  unten; offen ist nur noch diese Fundstelle.
- [x] **Quellprüfung im i18n-Generator für unbekannte Schlüssel** (31.08.2026).
  Ein `t('...')` im JSX ohne Wörterbucheintrag war für `tool/generate_i18n.dart`
  unsichtbar; die Prüfung las nur die beiden Wörterbuchdateien. Genau diese
  Lücke hat E-28 durchgelassen, gefunden wurde er von Hand. **Nicht mit E-39
  erledigt**, dessen Gegenprüfung läuft in die andere Richtung.
  Der Entwurf ist aus einer Handmessung abgeleitet und nicht geraten: 716
  Wörterbuch-Schlüssel gegen 457 benutzte, **sieben** Rohtreffer, und ihre
  Aufteilung war der ganze Entwurf. Zwei sind echt (E-28 und der dabei neu
  gefundene E-63), einer stand nur in einem `//`-Kommentar, vier waren Präfixe
  aus zusammengesetzten Aufrufen der Form `t('cat.' + x, lang)`. Daraus die
  drei Regeln: **Kommentare zuerst entfernen**, **nur Literale, auf die `,`
  oder `)` folgt** (nicht `+`), und **Sicherungsdateien ausschließen**
  (`.original.`, `.bak`). Nach den drei Verfeinerungen bleiben genau die zwei
  echten Treffer.
  **Eine benannte Liste bekannter Lücken statt eines harten Abbruchs auf
  alles.** Beide echten Funde liegen im anderen Repository und sind von hier
  nicht behebbar; ohne die Liste wäre das Werkzeug ab dem ersten Lauf dauerhaft
  rot. Jeder Eintrag trägt seine E-Nummer. **Und die Liste kann selbst
  verfallen:** ein Eintrag, der im Wörterbuch auftaucht oder im JSX nicht mehr
  vorkommt, wird gemeldet, sonst verrottet sie still und bewacht nichts mehr.
  Dieselbe Bauform wie `_checkSupplement`.
  Sieben Mutationen (vier vom Bauenden, drei von der prüfenden Seite), alle
  gefallen. Die schärfste war die dritte der prüfenden Seite: ein **erfundener
  dritter Eintrag** in der Liste wird als veraltet gemeldet, die Liste kann
  also nicht still wachsen.
- [x] **`tool/generate_i18n.dart` hatte als einziges der vier Werkzeuge keine
  Testdatei** (31.08.2026 nachgeholt, `test/tool/generate_i18n_test.dart`, 16
  Tests). Das Werkzeug erzeugt die gesamte Zeichenketten-Tabelle der App und
  war ungeprüft, während `bake_map_style`, `generate_curated_data` und
  `check_architecture` je eine eigene Datei haben. Aufbau nach demselben
  Vorbild: eine winzige Ersatz-PWA im temporären Verzeichnis, das Werkzeug als
  Prozess mit `--source` darauf. Der Grund steht schon bei
  `generate_curated_data_test.dart` und gilt hier genauso: `flutter test` muss
  **ohne** Zugang zum Lese-Repository durchlaufen.
  Der Kopfkommentar sagt ausdrücklich, was die Datei **nicht** abdeckt
  (`_checkParity`, die Veraltungsmeldung der Ergänzung, das Render-Format, die
  Fehlerpfade von `_readConfig`). Eine Testdatei, die so tut, als decke sie ein
  Werkzeug ab, ist schlimmer als keine.
- [x] **Gate für generierten Code**, am 03.09.2026 als erledigt nachgemessen
  und vorher zu Unrecht offen. Der Eintrag hier sagte, ein veralteter
  `*.g.dart`-Stand falle nur auf, wenn jemand zufällig `build_runner` startet.
  Das stimmt seit dem 02.09.2026 nicht mehr: der Schritt „Erzeugter Code,
  go_router_builder" in `.github/workflows/gates.yml` baut neu und lässt
  `git diff --exit-code` darüber laufen. **Das Skript
  `tool/check_generated_code.dart` gibt es weiterhin nicht, und es soll auch
  keins geben**; `quality-gates.md` begründet das an zwei Stellen: von den
  sechs erzeugten Dateien stammt genau eine von `build_runner`, die anderen
  fünf haben ihre eigene `--check`-Drift-Prüfung. Die Dokumentation war also
  aktuell und dieser Eintrag veraltet, nicht umgekehrt.
- [x] **Zwei der drei Asymmetrien im Architektur-Check geschlossen**
  (31.08.2026), beide gemessen und beide mit Gegenprobe. Erstens war die
  Cross-Feature-Prüfung flach: `_crossFeaturePattern` verlangte die Schicht
  **direkt** unter dem Feature, ein fremdes `features/x/unterstruktur/data/`
  entkam damit den Regeln 8 und 9, während dieselbe Verschachtelung für die
  eigenen Schichten über `_hasSegment` längst geschlossen war. Das Muster
  erlaubt jetzt dieselbe Tiefe, **nicht-gierig**, damit
  `features/x/presentation/widgets/foo.dart` weiterhin `presentation` als
  Schicht liefert und nicht `widgets`. Zweitens hing **Regel 17** an
  `_pointsIntoOwnFeatureLayer` und damit an `lib/features/`: ein
  `lib/map/presentation/` auf `lib/map/data/` wurde nicht gemeldet. Sie nutzt
  jetzt zusätzlich `_modulwurzel`, dieselbe Ableitung, die für die Domäne
  schon dastand.
  **Ergänzt und nicht ersetzt, und das war eine Entscheidung des Bauenden, die
  der Auftrag offen gelassen hatte:** ein reiner Ersatz hätte den Schutz für
  eine Presentation-Datei in einer Feature-Unterstruktur verengt, weil die
  Modulwurzel dort nur bis zum unmittelbaren Modul reicht und nicht bis zum
  ganzen Feature. Beide Bedingungen stehen deshalb als Oder in **einem** `if`
  mit **einem** `found.add`, damit aus zwei Prüfungen nie zwei Meldungen für
  denselben Import werden. Dass fremdes `data/` weiter allein bei Regel 9
  bleibt, ergibt sich von selbst und braucht keine Ausnahmeliste:
  `_modulwurzel` kommt aus dem Pfad der geprüften Datei, ein fremder Import
  beginnt nie mit diesem Präfix. Eine Zusicherung prüft ausdrücklich die
  **Anzahl** der Meldungen und nicht nur ihr Vorhandensein.
  85 → 90 Tests am Skript, sechs Mutationen (drei vom Bauenden, drei von der
  prüfenden Seite), alle gefallen. Die verschärfte Prüfung findet im Bestand
  **keinen** Verstoß, es gab also nichts nachzuziehen.
- [x] **Der Audio-Modus hat seit dem 03.09.2026 Verbraucher**, hier am selben
  Tag nachgemessen: `fact_beacon_providers.dart:115` und `fact_page.dart:336`
  lesen `audioModeProvider`, beide als Schranke vor dem Vorlesen. Damit ist die
  Lage unten aufgelöst, und zwar genau auf dem Weg, den sie vorhergesagt hat:
  die Verbraucher waren Schritt 25 und Schritt 26, und beide sind gebaut. Der
  Eintrag bleibt im Wortlaut stehen, weil er den Grund nennt, aus dem er
  überhaupt aufgeschrieben wurde.

  Was am 02.09.2026 gemessen wurde: `audioModeProvider` hatte ausserhalb von
  `features/settings/` und der App-Komposition **keinen einzigen
  Verbraucher**. Der Aktivierungsdialog steht
  seit Schritt 8, der Lautstärke-Hinweis darin seit dem 02.09.2026, und wer
  bestätigt, schaltet einen Zustand ein, den niemand liest.
  **Das ist kein Defekt, sondern die Reihenfolge der Schritte**: die Verbraucher
  sind Schritt 25 (Audio-Service, am 31.08.2026 mit „Gerät zuerst" entschieden,
  also `flutter_tts`) und Schritt 26 (Map-Audio-Kopplung), und beide sind offen.
  Es steht hier trotzdem, weil ein Schalter ohne Wirkung genau die Bauform ist,
  die ich am 02.09.2026 an der PWA kritisiert habe (`show_real_name` schreibt
  nach Migration 7a ein Feld, das niemand liest). Wer die Reihenfolge umdreht,
  weiss damit, dass er nicht der Erste ist, dem das auffällt.
  **Kein Grund, den Dialog zu verstecken.** Der Modus ist für blinde und
  sehbehinderte Nutzer gebaut, und die zwei Schritte, die ihn wirksam machen,
  hängen an keiner offenen Entscheidung mehr.
- [ ] **Zwei Testlücken an den Bildschirmen von Schritt 39**, am 02.09.2026 von
  der unabhängigen Prüfung benannt. Erstens fehlt der **zusammengesetzte Weg**:
  die drei neuen Tests seeden den Lauf, statt durch Assistent, Picker, Start und
  Abbruch zu gehen. Genau dort sitzt aber die Stelle, die ein Leser falsch
  erinnert, nämlich dass `_choice` die Jagd überlebt und nach „Fertig" wieder
  der Picker dasteht (das ist Parität, `screen-challenge.jsx:4331-4358` verlässt
  `handleHotspotPick` im Erfolgsfall ohne `setView`). Zweitens fehlen **Maß- und
  Schriftproben**: `challenges_page_test.dart` fährt 390/360/320 mal Schrift 1
  und 2, die beiden neuen Bildschirme kennen weder `textScale` noch 320. Die
  Rückfrage im Pausebildschirm ist eine nicht scrollbare `Column` in einem
  `Center`, also die Bauform, die dieses Dokument zweimal als „schneidet lautlos
  ab" protokolliert hat. Kein Überlauf ausgelöst, nur die Zusicherung fehlt.
- [ ] **Die dritte Asymmetrie bleibt offen, und sie ist keine Erkennungslücke.**
  `application` hat weiter nur eine Verbotsliste, keine Erlaubnisliste wie
  Domäne und Kern. Das setzt eine Aussage voraus, was „narrowly scoped Core"
  in `dependency-rules.md` konkret bedeutet, und die fehlt dort. Wer das
  schließen will, entscheidet zuerst die Architekturfrage; das Skript kann
  nichts prüfen, was niemand geschrieben hat.
- [x] **Zwei gemessene blinde Flecken im Architektur-Check geschlossen**
  (28.08.2026). `_domainPath`, `_applicationPath` und `_dataPath` verlangten
  das Literal `lib/features/`, nur `_presentationPath` war allgemein: eine
  Datei `lib/map/domain/x.dart` mit Flutter-, Riverpod- und Supabase-Import
  passierte das Gate, dieselben Importe unter `lib/features/` wurden gemeldet.
  Und die Regeln 8 und 9 brachen bei `if (ownFeature == null) continue;` ab,
  womit jedes Modul außerhalb von `features/` auf fremde Presentation und
  fremdes Data zugreifen durfte. Beides am 28.08.2026 an Wegwerf-Dateien
  gemessen, nicht vermutet. **Dazu gehört untrennbar `_modulwurzel`:** ohne
  sie meldet die Erlaubnisliste der Domäne, die nur „eigenes Feature" kannte,
  in einem Modul außerhalb von `features/` jeden modulinternen Import als
  Verstoß.
- [ ] **Der dritte gemessene blinde Fleck ist offen: die Karten-SDK ist
  außerhalb des Hosts frei.** `import 'package:maplibre_gl/maplibre_gl.dart'`
  in `lib/features/discovery/presentation/` passiert das Gate mit Exit-Code 0,
  am 28.08.2026 **nach** allen Regeländerungen desselben Tages erneut
  gemessen. Das Verbot bei den Domänen-Bans gilt nur der Domäne. Regel 18
  schließt die Lücke nicht: sie hält Features aus `map/presentation/` heraus,
  nicht aus dem Paket. Die Behebung hätte genau die Form von Regel 19,
  nämlich `maplibre_gl` nur unterhalb `lib/map/`, und wäre heute risikofrei,
  weil das Paket in `lib/` an keiner Stelle importiert wird. Nicht gebaut,
  weil der Auftrag vier benannte Regeln umfasste und diese nicht; das ist
  eine Entscheidung, keine Auslassung aus Versehen.
  **Widerspruch, ungeprüft:** die Protokolleinträge vom 29.08.2026 setzen
  `maplibre_gl` als **Regel 20** voraus („nur unterhalb `lib/map/`") und nennen
  sie erprobt. Entweder ist dieser Punkt seit dem 28.08.2026 erledigt und das
  Kästchen falsch, oder die Regel deckt etwas anderes ab. Wer als Nächstes am
  Prüfskript arbeitet, misst es und schließt den Punkt.
- [x] **Regel 21: `geolocator` bekommt ein Heimatverzeichnis** (29.08.2026). Das
  Paket gehört maschinell nach `lib/services/location/` und nirgendwo sonst.
  Vorher durfte **jedes** Verzeichnis unterhalb von `lib/` außer einem
  `domain/`-Segment es importieren, mit sieben Wegwerf-Proben vermessen;
  `shared_preferences` verhält sich bis heute identisch. Im Bestand ändert die
  Regel nichts, es gibt genau einen Import und der liegt richtig. Keine neue
  Entscheidung, sondern die Durchsetzung einer akzeptierten: `domain-map.md:153-156`
  führt den `geolocation provider` unter „not business domains". Der
  Präzedenzfall steht im Skript: **Regel 19 entstand, bevor `webview_flutter`
  überhaupt im Projekt war**, weil „hinter einer klaren Schnittstelle kapseln"
  ohne so eine Zeile nur eine Absichtserklärung ist. **Das Verbot trifft die
  ganze Paketfamilie** (`^package:geolocator`), weil `Position` und
  `LocationAccuracy` in `geolocator_platform_interface` liegen; ein Verbot nur
  auf den Hauptnamen ließe den naheliegendsten Umweg offen.
  Drei Funde am Rand, alle behoben: *Regel 20 stand nie im Dokument*, sie
  existierte seit dem 28.08.2026 ausschließlich im Skript, und
  `dependency-rules.md` beschreibt genau diesen Fehler bei Regel 17 selbst
  („The strictest rule of the project existed in a script and in no document,
  which is the wrong way round."); jetzt stehen 20 und 21 dort. *Regel 19
  meldete in einer Domäne doppelt*, weil `_ausserhalbAvatarHome` die
  Domänen-Ausnahme nicht trug und `webview_flutter` in keinem `_domainBans`
  stand, und in einer Domäne wäre die Regel-19-Meldung sogar **irreführend**,
  weil sie auf `lib/map/presentation/avatar/` verweist, wohin eine Domäne nie
  zeigen darf. *Regel 4 war im Dokument enger formuliert als im Skript*, das
  Dokument nannte „routing, storage or analytics", das Skript hatte längst
  Karten-, Geräte- und WebView-SDKs darunter.
- [ ] **Vier bewusst offene Lücken**, je mit Begründung im Skript und einem
  Test, der den heutigen Zustand festhält: benannte Konstruktoren umgehen
  Regel 7, Direktiven werden nur am Zeilenanfang erkannt, `.go(variable)`
  wird nicht gemeldet, und Regel 10 (Cross-Feature nur über öffentlichen
  Vertrag) bleibt Review-Sache, weil am Text nicht unterscheidbar ist, ob ein
  Import den Vertrag nutzt oder umgeht.
- [x] **CI-Workflow** (`.github/workflows/gates.yml`, seit dem 30.08.2026).
  **Der Eintrag hier war veraltet und behauptete das Gegenteil:** „`.github/
  workflows/` existiert nicht. Kein Gate läuft automatisch." Beides stimmte
  schon lange nicht mehr, `gh run list` zeigt Läufe seit dem 30.08.2026,
  darunter eine bewusste Gegenprobe auf einem eigenen Zweig, die rot wurde.
  Das ist das vierte veraltete Kästchen in diesem Dokument. Wer eins findet,
  prüft es nach und setzt genau eine der beiden Stellen richtig.
- [x] **Der Workflow lief auf dem falschen Zweig** (31.08.2026 behoben).
  Der Auslöser war `push` auf `main` und `pull_request`. Der Zweig, auf dem
  tatsächlich gebaut wird, ist keins von beidem: **fünf Pushes an diesem Abend
  haben keinen einzigen Lauf ausgelöst**, gemessen mit `gh run list`. Die vier
  Gates liefen nur, weil sie hier von Hand gestartet wurden. Der Auslöser nimmt
  jetzt zusätzlich `claude/**`. Ein Tor, das erst beim Zusammenführen
  zuschlägt, meldet den Fehler eine Tagesarbeit zu spät.
- [x] **Der erzeugte Code wird geprüft, und der Posten war viel kleiner als
  sein Eintrag** (02.09.2026). Er stand hier als „Gate für generierten Code
  fehlt, `quality-gates.md` nennt `tool/check_generated_code.dart`, das Skript
  existiert nicht". Nachgezählt: von den sechs `*.g.dart` im Baum stammt genau
  **eine** von `build_runner`, nämlich `lib/app/routing/app_routes.g.dart` aus
  `go_router_builder`. Die anderen fünf erzeugen die drei eigenen Werkzeuge,
  und die haben ihre Drift-Prüfung mit `--check` längst. `quality-gates.md`
  sagt inzwischen selbst, dass es das Skript nicht gibt und die drei Werkzeuge
  dieselbe Fläche Datei für Datei abdecken; nur diese eine Datei fiel durch.
  Sie wird jetzt im CI-Lauf geprüft: `build_runner` läuft, danach muss
  `git diff --exit-code` auf dieser Datei still bleiben. **Nicht lokal**, und
  das ist gemessen und keine Bequemlichkeit: der Lauf dauert 40 Sekunden für
  eine Datei, die vier lokalen Tore zusammen liegen darunter, und ein Tor, das
  niemand mehr abwartet, ist keins. Dazu schlägt `git diff` auf Windows an
  dieser Datei allein durch die Zeilenenden-Umschreibung an, obwohl der Inhalt
  gleich ist; auf dem Linux-Läufer gibt es das nicht.
  **Der Stand war beim Einbau aktuell**, nachgeprüft: ein frischer Lauf ergab
  denselben Inhalt. Ein `tool/check_generated_code.dart` bleibt damit
  gegenstandslos, und der Eintrag in `quality-gates.md`, der es als „not
  written yet" führt, sagt jetzt dasselbe.
- [x] **Standort-Permissions.** `ACCESS_FINE_LOCATION`,
  `ACCESS_COARSE_LOCATION` und `INTERNET` in `AndroidManifest.xml`,
  `NSLocationWhenInUseUsageDescription` in `Info.plist`, Texte aus dem alten
  Port übernommen. Beide Dateien nach der Änderung als valides XML bzw.
  Property-List geparst. **Bewusst nur Vordergrund-Standort.** Hintergrund,
  Kamera, Fotos, Mikrofon und Sensoren folgen je mit dem Paket, das sie
  braucht, damit die Berechtigungsliste nicht vor den Features herläuft.
- [x] **App-Name.** `android:label`, `CFBundleName` und `CFBundleDisplayName`
  stehen auf „FACT".
- [x] **Schrift-Lizenzen.** `OFL-Nunito.txt`, `OFL-DMSans.txt` und
  `OFL-JetBrainsMono.txt` liegen in `assets/fonts/`, aus den offiziellen
  Repositories geholt und am Inhalt als OFL-Text bestätigt.
- [x] **Generierte Dateien werden versioniert.** `*.g.dart` und
  `*.freezed.dart` stehen nicht mehr in `.gitignore`. Grund: ADR-004 verlangt
  generierte typisierte Routen, und ohne CI-Workflow, der vorher
  `build_runner` fährt, ließe sich ein frischer Klon nicht kompilieren. Die
  Entscheidung kann neu bewertet werden, sobald CI existiert.
- [x] **PR-Vorlage.** Die nicht abhakbare Checkbox „Custom lint" ist durch das
  Architektur-Skript ersetzt.

## Paket-Abweichungen von der Planliste

| Paket | Stand | Grund |
|---|---|---|
| `provider` | **nicht aufgenommen** | ADR-003 verlangt Riverpod 3 |
| `riverpod_annotation`, `riverpod_generator` | **nicht aufgenommen** | nicht gleichzeitig mit `go_router_builder` auflösbar; ADR-004 verlangt letzteres, Riverpod-Codegen ist optional. Provider werden manuell geschrieben. |
| `riverpod_lint`, `custom_lint` | **nicht installierbar** | `riverpod_lint 3.1.8` verlangt `analyzer ^13.0.0`. `flutter_test` aus dem SDK pinnt `test_api 0.7.11`, was `test` in `analyzer >=8.0.0 <13.0.0` zwingt; der Ausweg über ältere `test`-Versionen ist durch `supabase_flutter` → `supabase 2.16.1` → `realtime_client 2.13.0` → `web_socket_channel ^3.0.3` versperrt. Zusätzlich kollidieren `analyzer_plugin ^0.14.0` gegen `^0.13.0`. Vier Auflösungsversuche verifiziert. |
| `flutter_tts` | **freigegeben am 02.09.2026**, noch nicht aufgenommen | „ja 1. passt". Damit sind Schritt 25 und 26 frei. Der Vertrag bleibt anbieterneutral, siehe die drei Anforderungen aus E-15. |
| `webview_flutter` | **aufgenommen am 04.09.2026 in 4.14.1** (freigegeben am 02.09.2026) | „dann mach webview gern". Die 3D-Laufzeit des Avatars, Schritt 18. Am 31.08.2026 war das Paket noch ausdrücklich herausgefallen, weil der Avatar 2D werden sollte; diese Entscheidung ist am selben Abend aufgehoben worden. |
| `flutter_compass`, `sensors_plus`, `audioplayers`, `image_picker`, `share_plus`, `qr_flutter` | **noch nicht aufgenommen** | kommen phasenweise, jeweils mit Freigabe. `flutter_compass` und `sensors_plus` sind durch `flutter_rotation_sensor` ersetzt, siehe „Schritt 14, die Wahl des Sensorpakets". |

`docs/engineering/quality-gates.md`, `architecture-overview.md` §16 und
`engineering-principles.md` fordern `riverpod_lint` als Pflichtbasis. Diese
Dokumente beschreiben derzeit einen unerreichbaren Zustand und werden mit
Begründung und Wiederaufnahme-Bedingung angepasst.

### `maplibre_gl` ist eine Zeitbombe im Build, mit Ansage

Der erste Gerätebuild **mit verdrahteter Karte** lief am 29.08.2026 auf
Exit-Code 0, und er meldet dabei wörtlich:

> Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP):
> maplibre_gl. **Future versions of Flutter will fail to build** if your app
> uses plugins that apply KGP.

Das ist dieselbe Bruchstelle wie beim Paketkonflikt vom 27.08.2026, nur von der
anderen Seite gesehen. `0.27.0` braucht `android.builtInKotlin=true`,
`app_links` braucht `false`, und `0.26.2` wendet KGP an, was künftige
Flutter-Versionen ablehnen. **Ein Flutter-Update bricht den Build absehbar**,
nicht diffus irgendwann.

Zu tun ist heute nichts, aber wer Flutter aktualisiert, muss zuerst hier
nachsehen. Der Ausweg wird sein, dass `maplibre_gl` eine Fassung mit
Built-in-Kotlin bekommt; dann ist zu prüfen, ob der `app_links`-Konflikt
dabei mit verschwindet.

## Fragen an Dairen

Am 29.08.2026 als Block verschickt. **Der Wortlaut steht
hier, weil er sonst nirgends stand.** Im Repository gab es die D-Nummerierung
bis dahin in genau drei Vorkommen: `D-5` (entschieden), ein beiläufiges `D-9` in
`lib/services/location/device_position.dart:24` und ein `D-b` in der
maplibre-Tabelle, das nirgends aufgelöst wurde; dieses letzte ist am 31.08.2026
auf `D-12` berichtigt worden, denn genau diese Frage war gemeint. Die sechs Fragen selbst lebten
allein im Chatverlauf, und `CLAUDE.md` sagt, dass Chatverlauf keine Quelle ist.
Eine eintreffende Antwort wäre ihrer Frage nicht mehr sicher zuzuordnen gewesen.

Der Stand **im Fragetext** ist der vom Absenden: Schritte 12 und 13 fertig, 1203
Tests. Was sich seither geändert hat, steht als **Nachtrag** unter der jeweiligen
Frage. Der Fragetext selbst wird nicht nachgeführt, denn Dairen hat genau ihn
bekommen.

**Am 31.08.2026 hat Dairen die sechs verschickten beantwortet.** Die Antworten
stehen unter der jeweiligen Frage, jeweils als eigener Abschnitt „Antwort".
**D-15 und D-16 liegen weiter bei niemandem**: D-15 ist beim Bau von Schritt 27
entstanden, D-16 als technische Folge von Janeks Entscheidung zu E-43. Wer den
nächsten Block schickt, nimmt beide mit.

### Was in denselben Block gehört, aber keine Frage ist

Zwei Punkte aus dem Bau von Schritt 15 am 31.08.2026. Beide betreffen
Vorhersagen aus dem letzten Block, beide sind selbst entschieden, und beide
gehören mitgeteilt statt gefragt, weil `CLAUDE.md` verlangt, einen Widerspruch
zu melden statt ihn still aufzulösen.

**1. Der von D-12 vorhergesagte Preis fällt nicht an.** D-12 sagte, Variante (b)
koste „ein neues Feld im gerade fertiggestellten Kameravertrag und einen zweiten
Bewegungspfad im Host". Gebaut wird keines von beidem. Drei Gründe, alle am
Paket gelesen:

- `CameraUpdate.newLatLngBounds` übergibt der nativen Seite **keinen** Neigungs-
  und keinen Blickrichtungswert (Android `Convert.java:56-61`, iOS
  `Convert.swift:135-145`). Die Dart-Doku behauptet, beide fielen dabei auf 0
  (`maplibre_gl_platform_interface-0.26.2/lib/src/camera.dart:104`); ob das
  stimmt, entscheidet `maplibre-native` und ist im Pub-Cache **nicht**
  nachprüfbar. Eine Kamerafahrt, die die 58 Grad Neigung möglicherweise still
  flachlegt, ist kein Fundament.
- `MapCameraDriver` schickt bewusst **immer** eine vollständige Kamera, weil das
  SDK zwei Teiländerungen nicht in einem Aufruf verbinden kann. Ein
  Rechteck-Pfad wäre eine zweite Buchführung für Animationsende, Lenkfenster und
  Folge-Anker.
- `getVisibleRegion` taugt nicht als Gegenprobe: bei Neigung liefert es nur die
  achsparallele Box des trapezförmigen Sichtfelds (Android
  `MapLibreMapController.java:897-912`, iOS `:556-561`).

Stattdessen ist das Rechteck eine **Rechnung vor der Absicht**: `map/domain/`
bekommt Geometrie ohne Kamerabezug (`MapPositionRect`, `MapViewport`,
`rectFitZoom`), und das Feature gibt am Ende eine gewöhnliche `MapCameraOneShot`
mit Mittelpunkt und Zoom ab. Neigung und Blickrichtung bleiben stehen, weil
`MapCameraChange` sie mit `null` unverändert lässt. Erweitert wird allein die
Fassade `MapHost`, um die Größe der Kartenfläche und den Gruppen-Tipp, also um
zwei Dinge, die ein Feature ohne die Karte nicht wissen kann.

**2. Eine Prämisse der Paketlücken-Tabelle war falsch.** Es gibt dauerhaftes
Kamera-Padding. `updateContentInsets` steht im Dart-Controller und wird auf
beiden Plattformen umgesetzt; die Einzelheiten und die Lehre daraus stehen oben
unter „Was `maplibre_gl 0.26.2` nicht kann". Die 320 Pixel der Quelle sind damit
nachbaubar, und die Schritte 15 bis 18 entscheiden über die Lage von
Nutzermarker und Avatar frei statt um eine Lücke herum.

| Nr | Antwort in einem Satz |
|---|---|
| D-9 | Variante (b), lokale Typen bleiben, **falls** die Umrechnung nicht teuer ist; vorher prüfen, ob es doch einen sauberen architektonischen Weg gibt |
| D-10 | Bestätigt, `lib/map/application/` bleibt |
| D-11 | Bleibt vorerst offen, solange die Lücke nur `test/` betrifft |
| D-12 | Variante (b), die Kamera fährt auf ein Rechteck |
| D-13 | **Ein neues Paket ist freigegeben**, welches, ist zu recherchieren |
| D-14 | Sauber machen, **wenn D-9 auch sauber gemacht wird**, und dann das Prüfskript anpassen |
| D-15 | **An mich delegiert**, „bitte selbst entscheiden mit einer cleanen Architektur im Kopf" → ADR-006 |
| D-16 | **An mich delegiert**, mit einer Vorgabe von Janek: die Jagd überlebt den Neustart → ADR-007 |
| D-17 | **Variante (a)**, `projectToScreen` liefert es mit: „Aso, ja dann soll ProjektToScreen das mitliefern“ |

| Nr | Frage in einem Satz | Blockiert | Nachtrag seit dem Absenden |
|---|---|---|---|
| D-9 | Ein gemeinsamer Geo-Typ oder weiter je ein lokaler | nichts, wird teurer | Der angekündigte vierte Typ ist **nicht** entstanden |
| D-10 | Ist `lib/map/application/` als Kompositionsschicht bestätigt | nichts | Seit Schritt 15 gibt es ein **zweites** `application/` |
| D-11 | Braucht die Karten-Host-Regel ein Gegenstück für `test/` | nichts | Eine pauschale Regel träfe heute zwei Testdateien, die eine teuer gefundene Lücke schließen |
| D-12 | Wie klappt eine Gruppe ohne `getClusterExpansionZoom` auf | Antippen in Schritt 15 | Schritt 15 ist **ohne** Antippen gebaut, die Ergänzung ist jetzt die Vertragsänderung, vor der die Frage warnte |
| D-13 | Welches Sensorpaket für die Kompass-Drehung, und ist es frei | Schritt 14 | Der eingefrorene Port nennt `flutter_compass ^0.8.1` |
| D-14 | Darf `presentation` direkt aus `lib/services/` lesen | nichts | Aus einer Lesestelle sind vier geworden |
| D-15 | Ist `puzzles` als Feature bestätigt, damit `tours` und `challenges` später davon abhängen dürfen | nichts, blockiert aber Phase 5 | Am 30.08.2026 mit Schritt 27 entstanden |
| D-16 | Wie liest `discovery` den Zustand der laufenden Jagd, wenn sie auf der Karte läuft | **nichts mehr**, seit ADR-007 | Am 30.08.2026 aus E-43 entstanden, am 31.08.2026 in ADR-007 entschieden; Schritt 36 und 37 sind damit frei |
| D-17 | Soll `projectToScreen` melden, dass ein Punkt hinter der Kamera liegt | nichts mehr, **gebaut** | Am 31.08.2026 mit Schritt 15 zum dritten Mal aufgetreten, am selben Tag mit Variante (a) entschieden und umgesetzt |
| D-18 | Wie kommt die Schwierigkeitsstufe einer Jagd über die Domänengrenze, damit `challenges` sie speichern kann | die **vollständige** Wiederherstellung, also einen Teil von Schritt 36 und 37 | Am 31.08.2026 beim Bau des Jagd-Vertrags entstanden |

### D-9, gemeinsamer Geo-Typ

**Blockiert nichts, wird aber teurer.**

> Es gibt drei Typen für dieselben zwei Koordinaten: einen für Fakten, einen für
> die Karte, einen für die Nutzerposition. Grund ist Gate 6, das jeder Domäne den
> Import aus `core` verbietet, während die Strukturdokumente ein gemeinsames
> `core/geo/GeoPoint` vorsehen. Beides gleichzeitig geht nicht. Der vierte Typ
> kommt in Schritt 15.
>
> Zur Wahl: **(a)** eine eng begrenzte Ausnahme für `core/geo` in der
> Erlaubnisliste, dann ein Typ statt vier und eine Umrechnung weniger an jeder
> Modulgrenze, dafür bekommt Gate 6 sein erstes Loch. **(b)** Bei lokalen Typen
> bleiben, Gate 6 bleibt unberührt, dafür Konvertierung an jeder Grenze.
>
> Der dritte Typ ist bewusst so klein gehalten, dass ein „ja" bei (a) ihn
> ersatzlos löscht.

**Nachtrag, 29.08.2026 abends:** die Vorhersage hat sich nicht erfüllt. Nach den
Schritten 15, 16, 17 und 21 gibt es weiterhin genau **drei** Geo-Typen, nicht
vier: `features/facts/domain/value_objects/fact_coordinates.dart`,
`map/domain/map_position.dart` und `services/location/device_position.dart`. Die
Überlagerung kam ohne einen eigenen aus. Der Druck ist damit kleiner als beim
Absenden angenommen, die Abwägung selbst unverändert.

**Zweiter Nachtrag, 30.08.2026, und er erweitert die Frage.** Schritt 27 hat
dieselbe Sperre ein zweites Mal ausgelöst, diesmal nicht bei Koordinaten:
`puzzles/domain` darf `facts/domain` nicht importieren, deshalb entstehen dort
eine zweite Schwierigkeitsstufe (`PuzzleDifficulty`) und ein zweites
Operanden-Wertobjekt (`PuzzleOperand`), beide wortgleich zu ihren Originalen in
`facts`. **Das ist mit einer Wegwerf-Probe gemessen**, angelegt, ausgeführt,
gelöscht: der Import aus `puzzles/domain` bricht den Architektur-Check mit
Exit-Code 1 und genau einer Meldung ab („Domain-Erlaubnisliste"), derselbe
Import aus `puzzles/application` läuft auf Exit-Code 0 durch.

D-9 ist damit nicht mehr die Frage nach **einem Geo-Typ**, sondern die nach
Wertobjekten einer fremden Feature-Domäne allgemein. Eine Antwort, die nur
Koordinaten regelt, lässt die zwei neuen Kopien stehen; eine, die
verallgemeinert, löscht sie ersatzlos, so wie sie `device_position.dart`
löschen würde. Die Kopien tragen den Verweis auf D-9 in ihrem Kopfkommentar,
damit sie beim Aufräumen gefunden werden.

**Dritter Nachtrag, 30.08.2026, Schritt 34, und diesmal weicht der Bau aus
statt zu kopieren.** Der Routengenerator der Schnitzeljagd rechnet Entfernungen
zwischen Fakten und ist damit eine Geschäftsregel. In `challenges/domain` wäre
er nicht baubar: eine Wegwerf-Probe mit Importen auf `facts/domain` **und**
`map/domain` lässt den Architektur-Check mit **Exit-Code 1** und **zwei**
Verstössen abbrechen, beide „Domain-Erlaubnisliste". Aus `challenges/application`
laufen dieselben zwei Importe auf **Exit-Code 0** durch, Analyzer sauber. Beide
Proben angelegt, ausgeführt, gelöscht.

Statt vier wortgleicher Kopien (Fakt-Kennung, Koordinate, Rätsel, Stufe) liegen
`HuntPlan` und `HuntStop` deshalb **in `challenges/application/`** und halten
`Fact` und `FactPuzzle` direkt. Der Generator benutzt die vorhandene
Haversine-Rechnung aus `map/domain/map_position.dart`, es entsteht also **kein**
vierter Koordinatentyp.

**Das ist trotzdem eine Ausnahme, und sie gehört benannt.**
`architecture-overview.md` §7 gibt Entitäten der Domäne und nennt genau eine
dokumentierte Ausnahme, nämlich `map/application/` für die Komposition des
Karten-Hosts. Hier liegen zum ersten Mal **Datenklassen** in `application`. Es
ist nicht dieselbe Bauform wie bei den Rätseln, wo in `application` ein
Übersetzer liegt, also ein Anwendungsfall. `dependency-rules.md:189-197`
verlangt für jede Ausnahme einen Grund, eine enge Schnittstelle, einen
Eigentümer und eine Rücknahmebedingung; die ersten drei stehen im Kopfkommentar
von `hunt_plan.dart`, die vierte ist genau diese Frage: **wird D-9 zugunsten
eines geteilten Typs beantwortet, zieht die Datei ohne Feldänderung nach
`domain/` um.**

Nebenbei ist damit die vierte Cross-Feature-Kante des Repositories entstanden,
`challenges → facts`. Die drei bestehenden sind `discovery → facts`,
`facts → discovery` und `puzzles → facts`. Regel 10 sieht das Prüfskript
ausdrücklich nicht, das steht im Skript selbst; es bleibt Review-Sache.

**Antwort vom 31.08.2026: Variante (b), und die Messung stützt sie stärker als
erwartet.**

Dairen hat zurückgefragt, ob die Umrechnung teuer sei und oft vorkomme. Sie ist
es nicht: **fünf Aufrufstellen** im ganzen Repository, viermal `mapPositionOf`
und einmal die Feldübernahme beim Bau der Überlagerung. Jede Umrechnung ist ein
Wertobjekt aus zwei Doubles; selbst der Durchlauf über 600 Fakten verschwindet
neben dem JSON-Parsen und dem Plattformkanal, die ihn umgeben.

**Beim Nachmessen ist die Prämisse der Frage gekippt: die drei Typen sind keine
Kopien.**

| Typ | Felder | eigenes Verhalten |
|---|---|---|
| `FactCoordinates` | lat, lon | `tryFrom`, prüft ungeprüfte Rohwerte |
| `MapPosition` | lat, lon | `distanceInMetersTo`, Haversine |
| `DevicePosition` | lat, lon, **Genauigkeit** | — |

`DevicePosition` trägt ein **drittes Feld**, ohne das der 35-Meter-Filter der
Quelle nicht baubar wäre. Die beiden übrigen teilen die Felder, haben aber
**überschneidungsfreies** Verhalten, jedes an seine Rolle gebunden. Ein
gemeinsamer Typ müsste alle drei Rollen auf sich vereinen, und genau das ist die
bekannte Schwäche eines geteilten Kerns.

**Der saubere architektonische Weg existiert trotzdem, und er ist nicht der,
den D-9 vorschlug.** Gate 6 lässt in einer Domäne nicht nur `dart:` und die
eigene Domäne zu, sondern auch **geprüfte reine Dart-Pakete**
(`_domainAllowedPackages` in `tool/check_architecture.dart`, heute leer). Ein
geteilter Kern als lokales Paket käme also durch, **ohne** die Ausnahme für
`core/geo` und ohne Loch in Regel 11. Das ist der Mechanismus, den das Skript
für genau diesen Fall vorsieht.

Nicht empfohlen, aus drei Gründen: es gibt keine echte Doppelung aufzulösen; ein
geteilter Kern ist ein Kopplungspunkt, den jede Feature-Domäne danach trägt; und
`project-structure.md` sowie `api-and-domain-design.md` schreiben `core/geo`
vor, nicht ein Paket, es wäre also zusätzlich ein Edit an zwei akzeptierten
Dokumenten.

### D-10, `lib/map/application/`

**Bestätigung, blockiert nichts.**

> Der Karten-Host hat ein `lib/map/application/` bekommen. Das ist das erste
> `application/`-Verzeichnis im Repository, und es enthält Komposition statt
> Anwendungsfällen. Kein anderer Ort bleibt übrig: die Domäne darf kein Riverpod,
> und die Presentation des Hosts ist für Features per Regel gesperrt. Als
> Ausnahme dokumentiert.
>
> Die Grenze zwischen Feature und Host hängt jetzt am Typ: Features sehen eine
> Schnittstelle ohne `attach`, der Versuch bricht schon beim Analysieren ab.
> Dafür braucht es keine zusätzliche Prüfregel.

**Nachtrag, 29.08.2026 abends:** die Prämisse „das erste `application/`" stimmte
beim Absenden und stimmt nicht mehr. `lib/map/application/` entstand mit Schritt
12 (`6a8b038`), `lib/features/facts/application/fact_providers.dart` kam mit den
Schritten 15 und 16 dazu (`12b8119`), beides über `git log --diff-filter=A`
belegt. Die Frage lautet damit nicht mehr „darf es diese eine Ausnahme geben",
sondern „ist `application/` die reguläre Kompositionsschicht". Das ist eine
andere Frage mit einer anderen Folge: Antwort A wäre ein Eintrag in
`project-structure.md`, Antwort B ein Rückbau an zwei Stellen.

**Antwort vom 31.08.2026: bestätigt.** `lib/map/application/` bleibt als
Kompositionsschicht. Damit ist auch die Nachfrage aus dem Nachtrag beantwortet:
`application/` ist die reguläre Kompositionsschicht und nicht eine geduldete
Ausnahme, und `lib/features/facts/application/` steht auf derselben Grundlage.

### D-11, die Karten-Host-Regel gilt in `test/` nicht

**Offene Lücke, entschärft. Blockiert nichts.**

> Die Regel, die Features vom Karten-Host fernhält, gilt in `test/` nicht: sie
> hängt am Pfad `lib/features/`. Ein Test darf also alles importieren. Die
> konkrete undichte Stelle ist behoben, die Lücke bleibt. Eigene Regel dafür,
> oder bewusst offen lassen?

**Nachtrag, 29.08.2026 abends, und er formt die Antwort.** Eine pauschale
Pfadregel für `test/features/` wäre heute nicht folgenlos. Zwei Testdateien
importieren `map/presentation` genau dort:

- `test/features/discovery/presentation/fact_overlay_test.dart:17`
  (`map_overlay_host.dart`)
- `test/features/discovery/presentation/map_camera_intents_host_test.dart:9-10`
  (`map_camera_driver.dart`, `map_camera_host.dart`)

Das sind keine Nachlässigkeiten, sondern die Gegenprobe gegen den teuersten Fund
der Schritte 15 und 16: die sechs Zeilen Durchreichung im **echten** Host hatten
null Tests, und `setOverlay` leer zu machen löschte jeden Fakt von der Karte, bei
1290 grünen Tests. Eine Regel, die den Pfad verbietet, verbietet damit
ausgerechnet die Tests, die diese Lücke geschlossen haben. Wer D-11 mit „eigene
Regel" beantwortet, muss also sagen, woran die Ausnahme hängt: am Dateinamen, an
einer Anmerkung oder an einer Erlaubnisliste.

**Antwort vom 31.08.2026: bleibt vorerst offen.** Solange die Lücke nur `test/`
betrifft, kann sie so bleiben. Keine eigene Prüfregel. Der Befund aus dem
Nachtrag bleibt damit stehen: eine pauschale Pfadregel träfe zwei Testdateien,
die den teuersten Fund der Woche abdecken.

**Antwort vom 31.08.2026: Variante (b), so lassen.** Damit ist D-11 geschlossen und kostet keine Arbeit. Die zwei Testdateien, die `map/presentation` importieren, bleiben stehen; sie schließen die Lücke, die am 29.08.2026 teuer gefunden wurde, und eine pauschale Regel hätte ausgerechnet sie verboten. Die Regel bleibt Review-Sache, und genau so steht sie schon im Prüfskript.

### D-12, Aufklappen einer Gruppe

**Blockiert das Antippen in Schritt 15.**

> Wenn man in der PWA auf eine Cluster-Blase tippt, zoomt sie genau so weit auf,
> dass der Cluster zerfällt. Die Zoomstufe dafür liefert
> `getClusterExpansionZoom`. Diese Funktion gibt es im Flutter-Kartenpaket nicht,
> null Treffer im ganzen Paket.
>
> Zur Wahl: **(a)** eine feste Zoomstufe raten. Kostet nichts, weicht sichtbar
> ab, und bei dichten Clustern muss man mehrmals tippen. **(b)** Die Kamera auf
> ein Rechteck fahren lassen, berechnet aus den Punkten, die das Feature ohnehin
> hält. Trifft immer, kostet aber ein neues Feld im gerade fertiggestellten
> Kameravertrag und einen zweiten Bewegungspfad im Host.
>
> Empfehlung: **(b)**, und zwar bevor Schritt 15 anfängt. Danach ist es in
> Schritt 16 eine Vertragsänderung statt einer Ergänzung.

**Nachtrag, 29.08.2026 abends.** Der empfohlene Zeitpunkt ist verstrichen.
Schritt 15 ist seit `12b8119` gebaut, das Antippen der Gruppen bewusst nicht,
und der Kameravertrag ist fertig und in Betrieb. Die Ergänzung ist damit genau
die Vertragsänderung, vor der die Frage gewarnt hat. Zwei Messungen dazu, beide
neu:

- **Das Rechteck kann nur aus den eigenen Quelldaten kommen.** `getClusterLeaves`
  und `getClusterChildren` fehlen im Paket ebenso wie `getClusterExpansionZoom`,
  siehe „Was `maplibre_gl 0.26.2` nicht kann". Das SDK sagt also nicht, welche
  Punkte in einer angetippten Gruppe stecken. Die Überlagerung hält sie ohnehin,
  der Weg ist gangbar, aber er läuft über das Feature und nicht über die Karte.
- **Was die Quelle genau tut**, für den Fall, dass (a) gewählt wird und die
  Abweichung beziffert werden muss: `screen-map.jsx:2439-2459` fährt `easeTo` auf
  `min(expansionZoom + 0.4, 18)` über 700 ms, zentriert auf die Koordinaten des
  Cluster-Merkmals.

**Antwort vom 31.08.2026: Variante (b).** Die Kamera fährt auf ein Rechteck,
berechnet aus den Punkten, die das Feature ohnehin hält. Damit ist das Antippen
der Gruppen aus Schritt 15 baubar, und der Kameravertrag bekommt die
Rechteck-Absicht, vor deren Nachrüsten die Frage gewarnt hatte.

### D-13, Sensorpaket für die Kompass-Drehung

**Blockiert Schritt 14.**

> Dafür braucht es die Geräteorientierung. Das vorhandene `geolocator` liefert
> nur die Richtung, in die man sich bewegt, nicht wohin das Telefon zeigt. Wer
> stehenbleibt und sich dreht, ändert nur das Zweite. Die PWA nutzt dafür
> `deviceorientationabsolute`, in Flutter braucht es ein neues Paket. Keins ist
> im Projekt.
>
> Frage: welches, und ist es freigegeben?

**Nachtrag, 29.08.2026 abends:** der eingefrorene Port hat die Frage für sich
schon beantwortet. `08_Flutter/pubspec.yaml` führt unter „Sensors / Location"
`flutter_compass: ^0.8.1`, daneben `sensors_plus: ^6.1.0` für die
Schüttel-Geste der Audio-Bedienung. Das ist keine Freigabe und kein Präjudiz,
aber es ist der Präzedenzfall, den `CLAUDE.md` für genau solche Fragen im
Lese-Repo nachschlagen lässt. Das `pubspec.yaml` hier führt heute weder das eine
noch das andere. Ein neues Paket ist laut `CLAUDE.md` zustimmungspflichtig, die
Frage bleibt also so oder so eine Frage.

**Antwort vom 31.08.2026: ein neues Paket ist freigegeben.** Welches, ist zu
recherchieren und zu begründen. Damit ist Schritt 14 nicht mehr gesperrt.

### D-14, `presentation` liest aus `lib/services/`

**Bestätigung, blockiert nichts.**

> Der Ortungsdienst liegt unter `lib/services/location/`, und die Oberfläche
> liest ihn direkt. Das ist die erste Stelle im Repository, an der
> `presentation` aus `lib/services/` liest, und die Abhängigkeitstabelle sieht es
> nicht vor, dort steht „Application, Domain, narrowly scoped Core". Das
> Prüfskript merkt es nicht, weil `lib/services/` keine Schicht ist.
>
> Der vollständig geschichtete Weg wäre möglich, kostet drei zusätzliche Dateien
> und einen vierten Koordinatentyp, also genau das, was D-9 loswerden will.
> Bestätigen, oder soll es umgebaut werden?

**Nachtrag, 29.08.2026 abends:** aus der einen Lesestelle sind vier geworden. Es
lesen heute `features/discovery/presentation/fact_proximity.dart`,
`features/discovery/presentation/notifiers/user_location_providers.dart`,
`features/discovery/presentation/pages/map_page.dart` und
`features/facts/presentation/pages/fact_page.dart` aus `lib/services/location/`.
Ein Umbau kostet damit mehr als beim Absenden, und die Frage wird mit jedem
Schritt, der die Nutzerposition braucht, teurer statt billiger.

**Antwort vom 31.08.2026: sauber machen, wenn D-9 auch sauber gemacht wird, und
dann das Prüfskript anpassen.**

Die Kopplung ist richtig gesehen und nicht willkürlich. Der vollständig
geschichtete Weg für D-14 kostet nach der Bestandsaufnahme drei zusätzliche
Dateien **und einen vierten Koordinatentyp**, weil `discovery/domain` weder
`services` noch `map/domain` importieren darf. Wer D-9 mit lokalen Typen
beantwortet, kann D-14 also nicht ohne einen vierten Typ sauber machen. Genau
deshalb hängen beide zusammen.

**Umgekehrt gilt: ein geteilter Kern als erlaubtes Paket löst beide auf
einmal.** Er nimmt D-14 die Kosten, weil kein vierter Typ mehr entsteht. Das ist
das eine Argument, das für ihn spricht, und es stand in D-9 nicht drin.

### D-15, ist `puzzles` als Feature bestätigt

**Am 30.08.2026 mit Schritt 27 entstanden, noch nicht verschickt. Blockiert
Schritt 27 nicht, blockiert Phase 5.**

`lib/features/README.md` führt `puzzles` unter „Über die Domain-Map hinaus" und
sagt dort selbst: „Der Zuschnitt ist ein Vorschlag und **wartet auf
Bestätigung**." Drei akzeptierte Dokumente kennen das Wort nicht:
`domain-map.md` (§2 nennt zehn Domänen), `architecture-overview.md` §5 und
`project-structure.md`. Alle drei tragen `status: accepted`.

**Zu bestätigen ist nicht, ob `puzzles` existieren darf, sondern ob `tours` und
`challenges` später davon abhängen dürfen.** Diese Abhängigkeit entsteht in
Schritt 33 und folgenden, nicht heute: Schritt 27 baut das Sheet ohne jeden
Einstieg, und der einzige Verbraucher des Vertrags liegt im selben Feature.
Deshalb ist der Schritt gebaut worden, und deshalb ist keines der drei
Dokumente angefasst. Präzedenzfall für die Zurückhaltung ist E-26: das Tutorial
ging nach `lib/app/onboarding/`, ausdrücklich damit `domain-map.md` und
`lib/features/README.md` nicht geändert werden müssen.

Mit zu entscheiden: ob dieselben drei Dokumente auch `library` und `creator`
nachtragen sollen, die unter demselben Vorbehalt stehen.

**Antwort vom 31.08.2026: an mich delegiert, „bitte selbst entscheiden mit einer
cleanen Architektur im Kopf". Entschieden in ADR-006.**

`puzzles` ist die elfte Domäne. `tours` und `challenges` dürfen davon abhängen,
aber nur von `puzzles/domain` und `puzzles/application`; `puzzles` referenziert
die beiden nie, damit der Graph kreisfrei bleibt. Die drei akzeptierten
Dokumente nennen `puzzles` seit heute.

**`library` und `creator` bleiben Vorschläge**, und das ist die eigentliche
Entscheidung an dieser Stelle: beide haben keinen Inhalt und keinen Verbraucher,
und bei `library` ist zusätzlich ungeklärt, was ihm gehört. Der Bildschirm, den
es beansprucht, ist derselbe, für den `collection_page.dart:5-9` schon einen
Platzhalter trägt und dem `shell_tab.dart:34` den `wallet`-Tab zuweist. Ob das
PWA-„Wallet" ein Bildschirm ist oder zwei, war eine **Produktfrage**.

**Am 31.08.2026 von Janek entschieden: ein Bildschirm.** „Alles kommt in den
Wallet, also das Bücherregal mit den Fakten.“ Damit besitzt `collection` diesen
Bildschirm, und **`library` entfällt als Ordnervorschlag**. Die Coins gehen ins
**Profil** und nicht ins Regal: sie gehören fachlich `progression`, und Janeks
Begründung trägt auch ohne Architektur („die Coins sind ja einfach nur eine Zahl
und machen nichts“). Der Münzzähler oben auf der Karte bleibt, der ist ein
laufender Stand während des Spiels und keine zweite Heimat.

Die gemessene Doppelung in `puzzles/domain` (zweite Schwierigkeitsstufe, zweites
Operanden-Wertobjekt) bleibt, weil Gate 6 den Import weiter verbietet. Sie steht
in ADR-006 als benannter Preis der Grenze und nicht als Versehen.

### D-16, wie `discovery` an den Jagdzustand kommt

**Am 30.08.2026 aus E-43 entstanden, noch nicht verschickt. Blockiert die
Umsetzung von E-43, also die Schritte 36 und 37.**

Janek hat entschieden, dass die Solo-Jagd auf der **Karte** läuft, wie in der
Quelle. Damit braucht der Kartenbildschirm, der `discovery` gehört, Lesezugriff
auf den Zustand der laufenden Jagd, der `challenges` gehört: welche Station
gerade dran ist, wie weit sie entfernt ist, wie viele Hinweise schon gekauft
sind.

**Das wäre die fünfte Cross-Feature-Kante des Repositories.** Die vier
bestehenden sind `discovery → facts`, `facts → discovery`, `puzzles → facts`
und seit Schritt 34 `challenges → facts`. Regel 10 verlangt dafür einen
öffentlichen Domänen- oder Application-Vertrag, und das Prüfskript sieht diese
Regel ausdrücklich **nicht**, das steht im Skript selbst; es bleibt Review-Sache.

Was die Quelle tut, ist gemessen und hilft bei der Antwort nur halb: sie hält
`activeHunt` eine Ebene höher im App-Zustand (`app.jsx:90`) und schreibt sie
bei jeder Änderung in den lokalen Speicher (`:198`), damit ein Neuladen sie
nicht verliert. Drei Bildschirme lesen sie. Eine App-Komposition als
Eigentümerin wäre also quellentreu, widerspricht aber der Feature-Ordnung, die
`challenges` den Sitzungszustand gibt.

Zur Wahl stehen mindestens: ein Vertrag in `challenges/domain` plus ein
Provider in `challenges/application`, den `discovery/presentation` liest; oder
ein Adapter in der App-Komposition, der beide Seiten entkoppelt; oder der
Jagdzustand wandert als geteilte Anwendungsschicht aus beiden Features heraus.
Die erste Variante ist die kleinste und liegt auf der Linie von
`dependency-rules.md:180-187` („Placement follows the consumer, not taste"),
die dritte die sauberste und teuerste.

**Mit zu beantworten:** ob die Jagd einen Neustart der App überleben muss. Die
Quelle sagt ja und legt sie im lokalen Speicher ab; im Neubau gibt es dafür
Präzedenzfälle (`FirstLaunchStore`, `TourStore`, `AudioModeStore`), aber keinen
Vertrag.

**Antwort vom 31.08.2026: an mich delegiert, mit einer Vorgabe von Janek, „Jagd
sollte aber den Neustart der App überleben". Entschieden in ADR-007.**

`challenges` besitzt die Jagd samt Sitzungszustand. `discovery` liest sie über
einen öffentlichen, nur lesenden Vertrag: Lesemodell und Store-Vertrag in
`challenges/domain`, Provider in `challenges/application`, beobachtet von
`discovery/presentation`. Kein Adapter in der App-Komposition, denn der wäre eine
dritte Stelle, die die Form der Jagd kennt, für einen Zustand mit einem
Eigentümer.

**Die Vorgabe zur Dauerhaftigkeit hat die Frage vergrößert, und das ist der
wichtigste Teil dieser Antwort.** Es gibt in diesem Projekt **überhaupt keine**
dauerhafte Speicherung: alle vier vorhandenen Stores sind reine
`InMemory`-Fassungen, und `pubspec.yaml` führt kein Speicherpaket. Die Vorgabe
erzeugt also kein Jagd-Problem, sondern erzwingt die **erste**
Persistenz-Entscheidung, und auf dieselbe warten schon vier Stores und die
zwischengespeicherte letzte GPS-Position (`map_camera_intents.dart`).

Empfohlen ist `shared_preferences`, und der Grund ist billiger als erwartet: es
steht **schon als transitive Abhängigkeit in `pubspec.lock`**, gezogen von
`supabase_flutter`. Es zur direkten Abhängigkeit zu machen bringt damit **keine
einzige neue Zeile** in den Bau. Trotzdem ist ein Paket laut `CLAUDE.md`
zustimmungspflichtig, deshalb steht in ADR-007 die Empfehlung und nicht der
Einbau. **Das ist das eine, was hier noch bei Janek liegt.**

Zwei Folgen, die in ADR-007 als Regel stehen und leicht zu übersehen sind: eine
wiederhergestellte Jagd kann eine Station nennen, deren Fakt es nicht mehr gibt,
das Wiederherstellen muss also gegen aktuelle Daten prüfen statt der gespeicherten
Nutzlast zu glauben. Und die Gruppenjagd aus Phase 6 ist damit **nicht** gelöst:
geteilter Zustand über Geräte hinweg ist Serverzustand und kein lokaler Store.

### D-17, soll die Projektion einen Punkt hinter der Kamera melden

**Am 31.08.2026 beim Bau von Schritt 15 entstanden, blockiert nichts.**

`MapHost.projectToScreen` liefert für einen Punkt **hinter** der Kamera keine
Ausnahme und kein `null`, sondern eine still **gespiegelte** Zahl, die von der
Lage eines weit voraus liegenden Punktes nicht zu unterscheiden ist. Das ist am
30.08.2026 am Gerät gemessen, siehe „Die vier Gerätemessungen"; es war einer der
zwei teuersten Funde und stand auf keiner Liste. Bei 58 Grad Neigung liegt alles
jenseits des Horizonts hinter der Kamera, der Fall ist also normal und nicht
exotisch.

Der Vertrag kann die beiden Lagen heute nicht unterscheiden, und das steht auch
so in `map/domain/map_host.dart`. **Jeder Verbraucher erbt die Lücke und
beschreibt sie erneut**, mit jedes Mal anderer Folge:

- `features/discovery/presentation/fact_balloon_overlay.dart`: ein gespiegelter
  Punkt zeichnet einen Ballon an falscher Stelle, ein optischer Aussetzer.
- `features/discovery/presentation/discovery_balloon_anchor.dart:115-125`: dort
  ist die Folge **teurer**, ein gespiegelter Punkt kann den Wettbewerb um die
  Rahmenmitte gewinnen und zum Tutorial-Ziel werden, weil die Spiegelung
  gespiegelte Punkte in Richtung Bildmitte zieht.
- Seit Schritt 15 der dritte: die Auswahl der Punkte einer angetippten Gruppe
  kann einen gespiegelten Punkt in den Gruppierungsradius fallen lassen und
  damit das Rechteck verfälschen.

Damit ist es das Muster, an dem dieses Repository sonst zu suchen anfängt: drei
Stellen, dieselbe Lücke, dreimal einzeln umschrieben. Ein vierter Verbraucher
kommt in Schritt 18 mit dem Avatar.

**Zur Wahl stehen mindestens:** `MapScreenPoint` bekommt ein Feld „liegt vor der
Kamera", und der Host füllt es; oder `projectToScreen` gibt für einen solchen
Punkt `null` zurück, so wie es für „keine Bildschirmlage" schon vorgesehen ist;
oder es bleibt, wie es ist, und die Lücke wird an genau einer Stelle
dokumentiert, auf die die Verbraucher verweisen.

**Was die Antwort teuer oder billig macht:** das Paket hilft nicht. `maplibre_gl
0.26.2` gibt Sichtfeld und Kamerahöhe nicht heraus, `getVisibleRegion` liefert
bei Neigung nur die achsparallele Box des trapezförmigen Sichtfelds, und die
eigene Doku von `toScreenLocation` behauptet eine Sichtbarkeitsprüfung, die im
Code beider Plattformen **nicht existiert** (`controller.dart:1782` gegen
`MapLibreMapController.java:913-925` und `MapLibreMapController.swift:562-571`,
gemessen am 31.08.2026). Wer das Feld füllen will, rechnet es also selbst, aus
Kamerastellung und Neigung, und das ist eine Rechnung im Host und keine Abfrage.

**Antwort vom 31.08.2026, über Janek weitergegeben: Variante (a).** Im Wortlaut:
„Aso, ja dann soll ProjektToScreen das mitliefern“. Gelesen als das Feld auf dem
Ergebnis und nicht als `null`, denn „mitliefern“ heißt beiliegen und nicht
fehlen. `MapScreenPoint` bekommt also ein Feld, und der Host füllt es.

**Damit ist die teure Hälfte der Frage gewählt, und das ist bewusst so:** die
Alternative `null` wäre billiger gewesen, hätte aber „keine Bildschirmlage“ und
„Lage bekannt, liegt aber hinter der Kamera“ in denselben Wert gelegt. Der
`discovery_balloon_anchor` braucht die Unterscheidung: er sucht den Ballon
nächst der Rahmenmitte, und ein Punkt hinter der Kamera hat eine Lage, sie darf
nur nicht mitspielen.

**Was die Umsetzung mitbringt, und was sie nicht darf:** die Zahl kommt nicht
vom Paket, sie wird gerechnet. Sie gehört damit in den Host und in keinen
Verbraucher, und die drei bestehenden Umschreibungen der Lücke werden durch
einen Verweis auf das Feld ersetzt, sonst bleibt genau das Muster stehen, dessen
Beseitigung der Zweck war.

#### Gebaut am 31.08.2026, und welcher Weg gewonnen hat

`MapScreenPoint.isInFrontOfCamera` ist ein Pflichtfeld, der Host füllt es, die
drei Verbraucher prüfen es. Die Rechnung liegt in
`map/domain/map_camera_horizon.dart`.

**Zwei Wege standen zur Wahl, und der Wettbewerb war nicht knapp.**

**Verloren hat die Hin- und Rückrechnung** (projizieren, mit `toLatLng`
zurückrechnen, mit dem Ausgangspunkt vergleichen). Sie kostet **einen
Kanalaufruf je Punkt**, denn `toLatLng` hat kein Stapel-Gegenstück: die
Plattform-Schnittstelle kennt `toScreenLocation`, `toScreenLocationBatch` und
`toLatLng`, aber kein `toLatLngBatch`
(`maplibre_gl_platform_interface-0.26.2/lib/src/maplibre_gl_platform_interface.dart:253-257`).
Der `balloon`-Anker projiziert 25 Kandidaten je Kamerameldung; das wären 25
zusätzliche Umläufe je Meldung, also genau das, was der Kopfkommentar von
`map_projection_driver.dart` ausdrücklich verwirft. **Und sie hätte eine
zweite, größere Unbekannte:** wenn `toLatLng` die Spiegelung genauso rückwärts
rechnet, wie `toScreenLocation` sie vorwärts rechnet, kommt der Ausgangspunkt
**exakt** wieder heraus, und die Probe erkennt gar nichts. Ob das so ist, sagt
kein Dokument; es wäre eine Gerätemessung, und zwar eine, ohne die man nicht
anfangen kann. Dazu käme eine Toleranz, die nahe am Horizont in Kilometern je
Pixel zu bemessen wäre.

**Gewonnen hat die Geometrie**, und der Einwand aus der Auftragsbeschreibung
(„braucht das Sichtfeld, und das gibt das Paket nicht heraus") fällt, weil das
Sichtfeld **schon gemessen ist**, nur hat es niemand als solches gelesen. Es
steckt in der Leiter der Messung 3: die Werte laufen gegen einen Fluchtwert von
rund −1050,9 Geräte-Pixeln, und aus `Horizont = H/2 − f·cot θ` folgt bei
`H/2 = 1200` und `θ = 58°` sofort `f = 3602,2`, also `f/H = 1,5009`. Das ist
das Sichtfeld `2·arctan(1/3) = 36,87°`, die feste Konstante von MapLibre. Keine
geratene Zahl, eine abgelesene.

**Die entscheidende Vereinfachung:** der Abstand der Kamera zum Ziel fällt aus
der Rechnung heraus. Übrig bleibt `y > H/2 − f·cot θ`, und das braucht weder
Kamerahöhe noch Zoom noch eine Umrechnung von Metern in Pixel. Die Herleitung
steht vollständig im Kopfkommentar der neuen Datei.

**Was daran geprüft ist, und zwar gegen die Messung und nicht gegen die
Formel.** Die vierzehn Ablesungen der Leiter sind Zeile für Zeile Testdaten
(`test/map/domain/map_camera_horizon_test.dart`). Der schärfste Fall sind die
beiden Enden: 2000 km nach vorn (−1047,95) liegt rund zwei Pixel **vor** dem
gerechneten Horizont, 2000 km nach hinten (−1053,83) rund vier Pixel
**dahinter**. Die Formel trennt sie. Und die zwei verwirrenden Ablesungen
(1774,76 und 3825,91, nach hinten gemessen und trotzdem vor der Kamera) liegen
mit im Test, damit niemand „großes y heißt gespiegelt" einbaut.

**Die Annahme, die übrig bleibt, und die eine Messung, die sie fällt.**
`f/H = 1,5` ist bei **einer** Neigung (58°) und **einer** Fläche
(1080 × 2400 Geräte-Pixel) belegt. Angenommen ist, dass das Sichtfeld des SDK
eine feste Konstante ist. Zu messen: die Karte auf eine andere Neigung stellen,
etwa 30 Grad, die Kamera stehen lassen, einen einzigen Punkt rund 2000 km in
Blickrichtung projizieren und sein `y` ablesen. Vorhergesagt bei 2400
Geräte-Pixeln Höhe: −5035,4 bei 30 Grad, −2400,0 bei 45, −1049,5 bei 58,
−878,5 bei 60. Trifft es nicht, folgt das richtige Verhältnis aus derselben
Ablesung. Ein sichtbarer Punkt ist dafür nicht nötig, die Projektion antwortet
auch weit außerhalb des Bildes.

**Was der Bau nebenbei gekostet hat:** der Host braucht jetzt den
Skalierungsfaktor der Kartenfläche, weil `MapViewport` in Stilpixeln misst und
die Projektion in Geräte-Pixeln antwortet. `MapSurface` meldet ihn zusammen mit
der Größe, und ein Wechsel des Faktors ohne Größenänderung meldet ebenfalls.
Der Vertrag in `map/domain/` rechnet weiter nicht um, die Umrechnung liegt an
einer benannten Stelle im Host.

**Was ausdrücklich nicht geprüft ist:** dass `_devicePixelRatio` beim
`unbindSurface` mit gelöscht wird. Der Faktor kommt zusammen mit der Fläche
herein und wird zusammen mit ihr gelesen; ein vergessenes Löschen ist über die
Fassade nicht beobachtbar. Ein Test dafür wäre eine Zusicherung ohne Aussage.

#### Ungefragter Fund C: das Modell rechnet die ganze Leiter der Messung 3 nach

Nachgerechnet am 31.08.2026 aus der Tabelle oben, nicht neu am Gerät gemessen.
Mit dem Fluchtwert und **zwei** der vierzehn Ablesungen (100 km und 20 km nach
vorn) liegen die zwei Größen fest, die die Messnacht selbst als unsicher
gekennzeichnet hatte: die Lage des Kameraziels auf der Leiter und der Abstand
des Pols dahinter. Die **restlichen elf** Ablesungen trifft das Modell danach
auf 0,42 % im schlechtesten Fall, über einen Wertebereich von −3241 bis +3826
Pixeln.

**Drei Dinge folgen daraus, und das dritte ist eine Korrektur an diesem
Dokument.**

1. Der Abstand des Pols hinter dem Kameraziel lässt sich unabhängig
   vorhersagen: `D/sin θ`, mit `D = f` (MapLibre setzt den Abstand zum
   Kameraziel gleich der Brennweite) und dem Web-Mercator-Maßstab bei Zoom
   14,94, Breite 48,15° und Faktor 2,625. Das ergibt 2,688 km gegen 2,687 km
   aus der Anpassung, **0,06 % Abweichung**.
2. **Das ist ein Indiz für die 512 aus `map_camera_fit.dart`**, die dort bis
   heute nur hergeleitet und nicht gemessen ist. Mit einer Referenz-Kachelgröße
   von 256 wäre der Maßstab doppelt so grob und die Vorhersage um den Faktor
   zwei daneben. **Ein Beweis ist es nicht:** bestätigt wird das Produkt aus
   `D = f` und dem Maßstab, und eine Welt mit doppeltem `D` und halb so feinem
   Maßstab passte genauso. Nebenbei: `camera.dart:40-42` des Pakets behauptet
   selbst „A zoom of 0.0, the default, means the screen width of the world is
   256", und dieselbe Sorte Satz hat bei `toScreenLocation` schon einmal nicht
   gestimmt.
3. **Die Korrektur vom 30.08.2026 zur Spalte „Entfernung" ist selbst falsch.**
   Sie sagt, die Kamera sei vor der Messung 2,2 km nach Süden gesprungen und
   jeder Leiterwert deshalb um diese Strecke verschoben. Aus den Zahlen folgt
   das Gegenteil: das Kameraziel lag rund **0,44 km nördlich** des Startpunkts
   der Probe. Läge es 2,2 km südlich, müsste der Punkt 2,3 km nach vorn
   **oberhalb** der Bildmitte landen; abgelesen ist 1533,23, also deutlich
   darunter. Der Umschlag liegt damit rund 2,7 km hinter dem Kameraziel und
   nicht „zwischen 1,2 und 2,8 km", wobei die 1,2 km ohnehin **vor** der Kamera
   lagen. Das qualitative Ergebnis der Messung 3 bleibt unangetastet, es hängt
   nur an der Reihenfolge der Werte. Muster 9 in Reinform: eine Korrektur, die
   nach Messung aussieht und eine Rechnung war.

Im selben Block mitgeschickt, ausdrücklich als selbst entschieden gekennzeichnet
und beide mit einer Zeile umkehrbar:

- **`geolocator` hat ein Heimatverzeichnis** und ist außerhalb davon maschinell
  verboten (Regel 21). Das setzt eine bereits akzeptierte Entscheidung durch. Der
  Präzedenzfall steht im Skript: dieselbe Regel für die WebView entstand
  ebenfalls, bevor das Paket überhaupt im Projekt war.
- **Die Cluster-Parameter gehören dem Feature**, nicht dem Karten-Host, weil sie
  technisch ohnehin an der Datenquelle hängen und zwei Überlagerungen
  unterschiedlich clustern dürfen.

### D-18, die Schwierigkeitsstufe über die Domänengrenze

**Am 31.08.2026 beim Bau des Jagd-Vertrags entstanden, noch nicht verschickt.
Blockiert die vollständige Wiederherstellung einer Jagd, damit einen Teil von
Schritt 36 und 37.**

Der neue Jagd-Vertrag trägt die Schwierigkeitsstufe **nicht**, und das ist kein
Versehen, sondern eine Sperre. Sie hat zwei echte Verbraucher in der Quelle:
`screen-map.jsx:1049-1051` staffelt danach die Navigationshilfen, und
`screen-challenge.jsx:2828` zeigt sie im Pause-Bildschirm. Der Typ dafür,
`FactPuzzleDifficulty`, gehört aber `facts`, und Gate 6 in
`tool/check_architecture.dart` sperrt ihn aus `challenges/domain` aus. Solange
das offen ist, kann eine wiederhergestellte Jagd ihre Stufe nicht kennen.

**Zur Wahl stehen drei Wege, und keiner ist billig:**

1. **Die Aufzählung kopieren.** Es wäre die **dritte** Wiederholung dieser Art,
   und der Präzedenzfall steht schon im Haus: `PuzzleDifficulty` in
   `puzzles/domain` ist genau so entstanden, und ADR-006 führt die Doppelung
   ausdrücklich als benannten Preis der Grenze. Billig zu bauen, teuer im
   Bestand.
2. **Als Zeichenkette in der Nutzlast führen.** Umgeht den Typ statt ihn zu
   lösen: die Stufe wäre gespeichert, aber niemand im Vertrag könnte sie
   auswerten, ohne sie wieder in eine Aufzählung zu übersetzen, und diese
   Übersetzung läge dann in `presentation`.
3. **Das Lesemodell nach `application` legen.** Dort dürfte es `facts/domain`
   sehen. Widerspricht ADR-007 aber **wörtlich**, das den Vertrag in
   `challenges/domain` verlangt.

**Warum das dieselbe Frage wie D-9 ist, nur teurer:** D-9 ist mit „lokale Typen
bleiben, die Umrechnung ist gemessen billig" beantwortet worden, und das trug
dort, weil es um zwei Doubles ging. Hier geht es um eine Aufzählung mit
Bedeutung, und eine Kopie kann auseinanderlaufen, ohne dass ein Test es merkt.
Der eine Weg, der beide Fragen zusammen lösen würde, ist bei D-9 beschrieben
und dort nicht empfohlen: ein geteilter Kern als Paket in der heute leeren
Erlaubnisliste von Gate 6.

**Antwort vom 31.08.2026: keine der drei Optionen, sondern der vierte Weg. Shared Kernel.** Die Architektur wird an dieser Stelle ausdrücklich als zu streng bewertet und minimal aufgelockert, die Kopien in `puzzles/domain` werden über denselben Weg aufgelöst, und beides gehört als Architekturentscheidung festgehalten. Wortlaut, die drei Aufträge darin und die Abgrenzung gegen D-9 stehen im Abschnitt „Der zweite Fragenblock an Dairen, 31.08.2026“.

## E-57, die Team-Jagd, und eine zurückgenommene Folgerung

> **Am 03.09.2026 präzisiert, und dabei nehme ich meine eigene Folgerung zurück.** Ich hatte geschlossen, die Stationen in der Mitte müssten **aufgeteilt** werden, weil „sie sollen sich nicht begegnen" mit einer gemeinsamen Menge nicht erfüllbar sei. Das war zu scharf gefolgert. Janek: „ja man wird sich schon mal begegnen, das kann schon sein, aber die zweite Station darf halt auf keinen fall die gleiche sein und die vorletze auch nicht."
>
> **Die Regel ist damit klein und genau:** Station 1 gemeinsam, Station 9 gemeinsam, und die **zweite** und die **vorletzte** Position müssen sich zwischen den Teams unterscheiden. Dazwischen darf gekreuzt werden. Gelegentliches Begegnen ist ausdrücklich in Ordnung.
>
> **Und damit ändert sich die Bewertung des Ausgleichs.** Bei derselben Menge Stationen ist die Gesamtstrecke beider Teams von vorn herein gleich, „ähnliche Distanz" ist also trivial erfüllt. Der dreifache Resampling-Apparat ist damit nicht kaputt, sondern **überflüssig**; er löst ein Problem, das mit einer gemeinsamen Menge nicht entsteht. Was wirklich fehlt, ist die Nachbarschaftsbedingung an Position 2 und 8, und die ist eine Zeile, keine Umstellung des Datenmodells. Die wirkungslose Winkelnormalisierung bleibt ein eigener Fehler daneben.


## Der dritte Fragenblock, 02.09.2026, verschickt

**Der Wortlaut steht hier, bevor er rausgeht.** Das ist die Regel, die sich der
zweite Block selbst gegeben hat, nachdem zwei seiner Antworten ohne den
Fragetext nicht mehr auflösbar waren.

Zuschnitt diesmal anders als bei den ersten beiden Blöcken, und zwar auf
Janeks Hinweis: er liest meist nur die Fragen, und Dairen sieht ohnehin nur
die Fragen. **Jede Frage trägt ihren Zusammenhang deshalb selbst**, damit sie
ohne dieses Dokument beantwortbar ist.

### An Janek

**J-1: Dieses Repository ist öffentlich. Umstellen, und wann gehen die
Backend-Löcher zu?** Gehört zu E-64. Nachgesehen und nicht angenommen,
`gh repo view` meldet für `Daigon2/flutter-fact` die Sichtbarkeit `PUBLIC`.
Darin liegt `REBUILD_STATUS.md` mit dem geprüften Verzeichnis von sieben
Löchern im laufenden Supabase-Backend, mit Tabellen-, Policy- und
Funktionsnamen, und `docs/operations/backend-inventory.md` nennt die
Projekt-URL der laufenden Instanz. Der Schlüssel liegt nicht im Repository,
aber der öffentliche Schlüssel der PWA ist aus jedem Browser zu holen.
Zwei getrennte Entscheidungen, und die zweite ist die wichtigere: umstellen
behebt nichts rückwirkend, die Löcher zu machen behebt es.

**J-2: Zwei fehlende Texte, je Deutsch und Englisch.** Gehört zu E-28 und
E-63. Beide Schlüssel werden in der PWA aufgerufen und stehen in keinem
Wörterbuch, und weil `window.t` bei fehlendem Schlüssel den Schlüssel selbst
zurückgibt, steht der Name auf dem Bildschirm. Vorschläge liegen bei, die
Frage ist nur, ob sie so bleiben.

### An Dairen

**D-19: Die Rätsel-Antworten sind deutsche Datenwerte, und auf Englisch ist das
Kompass-Rätsel unlösbar. Was baut der Neubau, bevor die Daten sprachfrei
sind?**

> **Am 03.09.2026 von Janek beantwortet, und die Antwort hat die
> Frage gesprengt.** Janek: „Klar, dann müssen alle Antworten natürlich
> auch auf Englisch sein! ist Doch klar!!" Beim Nachmessen, wie groß das
> Übersetzen wäre, kam heraus, dass es nichts behebt: von 1911
> Rätseln sind 247 überhaupt richtig zu beantworten, und zwar auch
> auf Deutsch. Die Auswertung vergleicht Zeichenketten, und
> `expected` enthält Lösungsnotizen für Menschen. Alle Zahlen in
> **E-79**. Die Frage an Dairen ist damit hinfällig in dieser Form;
> vorher gehört eine Produktantwort her, was ein Rätsel in dieser
> App überhaupt ist.
> **Am 03.09.2026 zurückgestellt, und zwar ausdrücklich.** Janek: „zu D19
> hat Dairen gesagt man löst das ganz anders. also hier noch nichts
> machen bitte"
>
> **Damit sind die drei Wege am Ende von E-79 keine Auswahl mehr, sondern
> nur noch die Landkarte, die beim Messen entstanden ist.** Wer sie später
> liest, darf keinen davon als beschlossen lesen; der Weg kommt von
> Dairen und ist hier nicht bekannt.
>
> **Was das für den Code heißt:** an der Rätsel-Auswertung entsteht nichts,
> auch nichts Vorbereitendes. Die Schritte 28, 29, 30 und 38 bleiben
> gesperrt, und `puzzle_sheet.dart` behält seine leere Stelle. Ein
> Vertrag, der auf einen vermuteten Lösungsweg zugeschnitten ist, wäre
> teurer als keiner: er sieht wie eine Entscheidung aus und ist geraten.
>
> **Die Messung bleibt trotzdem stehen.** Sie ist der Grund, warum ein
> reines Übersetzen der Antworten nicht genügt, und genau das war die
> Annahme, unter der die Frage gestellt wurde. Was auch immer der andere
> Weg ist, er muss die 82 Zähl-Rätsel erklären, die heute gegen null
> vergleichen.
 Gehört zu E-08 und blockiert die Schritte 28, 29, 30 und 38, also die
ganze spielbare Jagd. Die Behebung an der Wurzel ist eine Datenstruktur im
Monorepo.

**D-20: Eine laufende Jagd soll einen Neustart vollständig überleben. Wie kommt
der Plan in die Nutzlast, ohne ADR-007 zu sprengen?** Gehört zu E-65. Janek hat
am 02.09.2026 entschieden: „als hätte man nie aufgehört“. ADR-007 speichert heute
bewusst nur ein kleines Lesemodell und ausdrücklich **nicht** den `HuntPlan`
mit Fakt und Rätsel je Station. Braucht einen Folge-ADR.

> **Am 03.09.2026 an mich delegiert.** Janek: „D-20 musst du dir überlegen."
> Damit ist es der **dritte** delegierte Fall nach D-15 (→ ADR-006) und D-16
> (→ ADR-007), und wie bei jenen entsteht ein ADR und nicht nur eine
> Codeänderung: die Frage macht ADR-007 auf, und eine Nutzlast, die einen
> `HuntPlan` trägt, ist genau die Entscheidung, die dort bewusst anders
> gefallen war.
>
> **Die Frage geht damit nicht mehr an Dairen** und steht ab hier auf meiner
> Seite. Sie bleibt in diesem Abschnitt stehen, weil der dritte Block sie im
> Wortlaut verschickt hat und eine gelöschte Frage später nicht mehr auflösbar
> wäre.

**D-21: Was heißt „narrowly scoped Core“ konkret?** Letzte der drei Asymmetrien
im Architektur-Prüfskript. `application` hat als einzige Schicht nur eine
Verbotsliste, weil in `dependency-rules.md` niemand geschrieben hat, welche
Teile von `lib/core/` gemeint sind. Das Skript kann nichts prüfen, was nicht
dasteht.


## Janeks Antworten auf den dritten Block, 02.09.2026

Vier Fragen, vier Antworten, und drei davon ziehen Arbeit nach sich, die vorher
nicht auf der Liste stand. Der Wortlaut der Fragen steht im Abschnitt darüber.

### J-A: die Überschrift, und eine Entscheidung über mich

> „Ja das passt, mach die Überschriften so. Sowas kannst du ehrlicherweise auch
> einfach selbst entscheiden, das klingt immer plausibel, was du bei sowas sagst
> und wenn es nicht passt mache ich es später rückgängig.“

Der Wortlaut ist damit **„Session-Code eingeben"** und **„Enter session code"**.

**Der zweite Satz wiegt mehr als der erste.** Kurze Oberflächentexte, wo die
Quelle keinen Wortlaut hat, entscheide ich ab jetzt selbst, schreibe die
Entscheidung hin und melde sie in einem Satz. Nicht mehr fragen. Zu Janek gehen
weiter: was ein Nutzer sehen **darf**, wie sich das Spiel **verhält**, und alles,
was mehrere Bildschirme oder die Datenstruktur berührt.

**Der Schlüssel kommt trotzdem noch nicht in die Ergänzung**, und das ist keine
Trägheit. `group.join.title` ist eine Lücke der **PWA**, und genau die verfolgt
`_knownMissingSourceKeys` in `tool/generate_i18n.dart`. Trüge unsere Ergänzung
den Schlüssel, würde die Quellprüfung über diese PWA-Lücke schweigen, ohne dass
unsere App den Text irgendwo zeigt: der Beitritts-Dialog ist Schritt 40. Der
Wortlaut steht deshalb hier, und der Schlüssel entsteht mit dem Bildschirm.
Dasselbe Muster wie bei E-28, nur zeitlich getrennt.

### J-B: Sichtbarkeit, und der echte Name fällt ganz weg

> „jemand der nicht angemeldet ist natürlich nichts, sonst nur Rang und
> Punktestand und Anzahl an Städten, vielleiht noch ein Toggle im Proifil mit
> Städtenamen teilen? oder ist das zu viel gedacht? aber stalking ist schon ein
> punkt... [...] ich würde fast sagen es gibt immer nur ein Username und sonst
> nichts. Keinen echten namen etc. in Games ist das ja auch immer so.“

**Entschieden war zuerst:** ohne Anmeldung **nichts**. Mit Anmeldung **Rang,
Punktestand und Anzahl der Städte**, keine Städtenamen. Und es gibt **nur einen
Username**, keinen echten Namen.

**Die erste Hälfte hat der Eigentümer am selben Tag zurückgenommen**, und der
Auslöser war ein gemessener Nebenbefund aus dem Migrationsauftrag: nach der
Migration hätten nicht angemeldete Besucher die Rangliste verloren, obwohl die
PWA gar keine Anmeldeschranke davor hat. Es hätte also wie ein Fehler
ausgesehen. Sein Wortlaut:

> „achso, ja mei, dann sieht man halt doch die Rangfolge und die Coins etc.
> passt schon auch wenn man nicht angemeldet ist. bevor das aussieht wie ein
> Fehler. Kannst du schon machen und schafft ja vielleicht auch den reiz sich
> anzumelden.“

**Es gilt also:** die Rangliste ist **auch ohne Anmeldung** sichtbar, mit Rang
und Punktestand. Alles andere der Antwort bleibt: keine Städtenamen, nur ein
Username, kein echter Name.

**Eine Lesart musste ich dabei festlegen.** Er schreibt „die Coins“, die
Rangliste führt aber `score` und nicht `coins`; die Coins sind das persönliche
Guthaben und stehen dort heute nicht. Gelesen als „das, was in der Rangliste
steht“, also Rang und Punktestand. Coins kommen nicht in die Rückgabe.

**Und die Rücknahme macht einen Teil der Behebung wichtiger, nicht
unwichtiger.** Die Rückgabe enthält heute `user_id`, also Konto-Kennungen. Mit
einem angemeldeten Aufrufer war das Nachklapp, weil Kennungen ohnehin über die
für alle lesbaren Kommentare zu holen sind. Ohne Anmeldung ist eine Liste von
Konto-UUIDs **ohne jede Hürde maschinell einsammelbar**: fünf Städte mal zwei
Zeiträume sind zehn Aufrufe für bis zu hundert Kennungen, mit dem öffentlichen
Schlüssel und ohne Konto. `user_id` durch ein `is_me` zu ersetzen ist damit die
eigentliche Behebung von E-16 und nicht mehr Hygiene.

**Ein Satz von mir dazu war falsch, und der Fehler hätte erst am Dart-Client
zugeschlagen.** Ich hatte geschrieben, `is_me` sei für einen nicht angemeldeten
Aufrufer „immer `false`, das braucht keinen Sonderfall“. Das stimmt nicht.
`p.id = v_uid` mit einem leeren `v_uid` ergibt in SQL nicht `false`, sondern
**`null`**: ein Vergleich gegen einen unbekannten Wert ist unbekannt. Über
PostgREST kommt daraus JSON `null`. In JavaScript geht das zufällig gut, weil
`row.is_me === true` und `some(r => r.is_me)` bei `null` beide falsch sind. **In
Dart nicht:** `null as bool` wirft einen `TypeError`, am 02.09.2026 an einer
Wegwerf-Datei nachgemessen, und ein `bool?` erzwingt an jeder Verwendungsstelle
eine Entscheidung, die niemand wollte. Die Migration schreibt deshalb
`(p.id = v_uid) is true`, was drei Werte auf zwei zusammenlegt. Der Schluss war
richtig, der Mechanismus nicht.

**Die Anschlussfrage ist am selben Tag entschieden.** Es gibt zwei Ranglisten,
die globale und die je Stadt, und die Städte-Rangliste ist genau die Stelle, an
der Städtenamen doch durchkommen. Gefragt, ob „die Rangliste" die globale meint
oder beide, hat der Eigentümer geantwortet: „ja alle Ranglisten können
eingesehen werden. passt schon."

**Damit gilt die Sichtbarkeitsregel in ihrer engeren Form**, und sie gehört so
zitiert: keine Städtenamen **außer** für die besten zehn je Stadt, und für die
auch ohne Konto. Bewusst in Kauf genommen. Der verbleibende Personenbezug ist
ein Nutzername in den Top 10 einer Stadt, also „hat dort gesammelt“: kein
Zeitpunkt, kein Ort innerhalb der Stadt, keine Häufigkeit, und keine Kennung
mehr, sobald 7b gelaufen ist. Genau deshalb ist 7b der Teil, der jetzt zählt.

**Zum Toggle, weil ausdrücklich gefragt: nicht bauen.** Rang, Punktestand und
Städte**zahl** sind eine Rangliste. Städte**namen** sind ein Bewegungsprofil,
und genau darin liegt das Stalking-Risiko, das die Frage selbst benennt. Ein
Schalter macht das Riskante zur Entscheidung des Nutzers, und zwar mit einem
Standardwert, der für die Mehrheit falsch sein wird, egal wie er gesetzt ist.
Wenn es später einen Grund gibt, Städte zu teilen, hat der einen Empfänger
(etwa Freunde) und ist dann ein eigener Schnitt mit eigener Sichtbarkeit. Ein
Schalter ohne Empfänger ist eine Veröffentlichung mit Zusatzschritt.

**Der Neubau macht die Username-Regel bereits, nachgeprüft am 02.09.2026.**
`signup_page.dart` sammelt Username, E-Mail, Passwort und Heimatstadt, kein
Namensfeld. `signup_notifier.dart:174` füllt das Feld `name` mit dem
**Username**, mit dem Kommentar, dass der Rückfalltext der Quelle dort toter
Code ist. Die Entscheidung bestätigt also den Bestand, statt Arbeit zu
erzeugen. Sie steht hier trotzdem, damit niemand später ein Namensfeld
*ergänzt*, weil `profiles.name` existiert.

**Was sie im Backend ändert, ist mehr:**

* `get_leaderboard` gibt heute Nutzerkennungen **ohne Konto** heraus. Nach
  dieser Antwort verlangt sie eine Sitzung und liefert Rang, Punktestand und
  Städtezahl, sonst nichts.
* Die beiden `USING (true)`-Leserechte auf `user_city_scores` und
  `user_trophies` fallen. **E-16 ist damit beantwortbar**, es fehlte genau diese
  Aussage.
* **Der Schalter „Echten Namen zeigen" verschwindet als Begriff.** Damit
  entfällt auch der Grund, `profiles.name` von `profiles.username` zu
  unterscheiden, und der Befund um das clientbeschreibbare
  `raw_user_meta_data` verliert seine Spitze: wer dort schreibt, faelscht seinen
  eigenen Anzeigenamen, und der ist ohnehin der Username.
* **Die Anmeldeseite gehört nochmal angesehen**, sagt Janek selbst. Das ist ein
  eigener Punkt und keine Folge dieser Antwort.

### J-C: Ein Fakt gibt zweimal Coins, aus zwei verschiedenen Gründen

> „Jeder Fakt gibt nur einmal Coins. Aber: wenn man den Fakt in einer
> Schnitzeljagd findet bekommt man trotzdem nochmal die Coins, weil damit ja die
> Suche belohnt wird. nur in diesem Fall darf man zwei mal belohnt werden. [...]
> Startet man etwas neues und findet den Fakt erneut bekommt man dafür nicht
> nochmal punkte. belohnt wird das finden, man hat es schon einmal gefunden in
> einer Jagd, dann wird man dafür natürlich nicht nochmal belohnt.“

**Die Regel, ausformuliert:** je Nutzer und Fakt gibt es **zwei** mögliche
Belohnungsanlässe, und **jeder genau einmal, für immer**:

1. **Entdecken.** Den Fakt normal einsammeln.
2. **Finden.** Denselben Fakt in einer Schnitzeljagd oder Gruppensitzung finden.

Zweimal belohnt werden ist also erlaubt, aber nur einmal je Anlass. Eine neue
Jagd mit demselben Fakt gibt **nichts** mehr. In Gruppen bekommt **jeder**
Teilnehmer den Finde-Anlass, unabhängig davon, ob er den Fakt vorher schon
entdeckt hatte, und auch dort nur einmal je Nutzer und Fakt.

**Das ist mit dem heutigen Backend nicht ausdrückbar, und zwar prinzipiell.**
Die Sperre wirkt über einen Index auf `group_collects`, also **pro Sitzung**,
und `group_collects` hat keine Spalte für den Nutzer. Ein Index kann
„einmal für immer je Nutzer, Fakt und Anlass" nicht ausdrücken, wenn zwei der
drei Dimensionen in der Tabelle fehlen.

**Damit ist entschieden, was Abschnitt 9 der Fix-Datei als „nächster Schritt"
vorgeschlagen hatte:** es braucht ein Buchungsjournal,
`coin_ledger(user_id, fact_id, reason, delta, created_at)` mit einem
`UNIQUE (user_id, fact_id, reason)`. Dann ist die Regel **die Tabelle selbst**
und keine Prüfung, die jemand vergessen kann. Nebenwirkung, die ohnehin
gefordert war: Coins bekommen eine Historie, und nach einem Missbrauch ist
zurückrechenbar, was passiert ist.

**Eine neue Tabelle ist eine Stufe-3-Entscheidung** und geht an Dairen, siehe
den vierten Fragenblock. Was hier entschieden ist, ist die **Regel**; der Ort,
an dem sie erzwungen wird, ist die Architekturfrage.

### J-D: Die Teams laufen dieselben Stationen gegeneinander, mit gleichem Ziel

> „Es trennen sie der Wettlauf gegen einander. Entsprechend der Wettlauf gegen
> die Zeit. man hat die selben Stationen aber man zeiht nicht gemeinsam los
> sondern in unterschiedliche Richtungen. Der letzte Fakt ist aber gleich bei
> beiden. Wer dort zuerst ankommt hat gewonnen. Aber NUR wenn man dabei auch
> mehr oder gleich viele Coins gesammelt hat. jemand der nur skippt bis zum
> finalen hinweis und durch rennt, soll nicht belohnt werden.“

**Zwei Befunde daraus, und der zweite ist neu.**

**Erstens: der Ausgleich ist nicht nur tot, er ist überflüssig.** E-57 hat
gemessen, dass `_team_generate_orders` die Wegstrecken über `any(v_a)` und
`any(v_b)` summiert, also über zwei Permutationen **derselben Menge**; das
Ergebnis ist immer gleich, `v_balance` ist immer 0, und die Schleife bricht in
der ersten Runde ab. Bisher stand das als Fehler da. Mit dieser Antwort ist es
**kein Fehler mehr, sondern gegenstandslos**: gleiche Stationen für beide Teams
sind ausdrücklich gewollt, gleich lange Wege folgen daraus, und entschieden wird
über Zeit und Coins. Der Ausgleich prüft eine Eigenschaft, die der Entwurf
garantiert. Er kann weg.

**Zweitens, und das ist der neue Befund: „der letzte Fakt ist bei beiden gleich"
gibt es im Code nicht.** Nachgesehen am 02.09.2026: `v_a` ist nach Entfernung
zum Treffpunkt sortiert, und `v_b` ist im ersten Zweig
`array_agg(id order by ord desc)`, also die **Umkehrung** von `v_a`. Damit ist
die letzte Station von B die **erste** von A. Der zweite Zweig sortiert noch
anders. Beide Fassungen verletzen die Regel.

Die Regel braucht also: eine Station wird als **Finale** festgelegt und ist für
beide Teams die letzte; nur die Stationen davor laufen in umgekehrter
Reihenfolge. Das ist eine kleine Änderung an der Funktion und eine echte
Anforderung, die vorher nirgends stand.

**Und eine Frage bleibt offen, klein aber entscheidend für die Auswertung.**
„Mehr oder gleich viele Coins" ist ein Vergleich, aber es steht nicht dabei,
**gegen wen und wann**. Die naheliegende Lesart: im Moment, in dem das erste
Team das Finale erreicht, wird sein Coin-Stand mit dem des anderen Teams
verglichen; liegt er darunter, zählt der Sieg nicht. Offen bleibt, was **dann**
gilt, denn das andere Team ist noch nicht angekommen. Gewinnt es, sobald es das
Finale erreicht? Gewinnt es sofort über die Coins? Oder gibt es keinen Sieger?
Das gehört in den vierten Fragenblock.


## Der zweite Fragenblock an Dairen, 31.08.2026, mit Antworten

**Der Wortlaut steht hier, und zwar aus demselben Grund wie beim ersten Block.**
Der erste lebte allein im Chatverlauf, bis am 29.08.2026 auffiel, dass eine
eintreffende Antwort ihrer Frage nicht mehr zuzuordnen wäre. Dieser hier hat
denselben Fehler wiederholt: die Antworten kamen am Abend des 31.08.2026 als
Liste „1., 2., 3., 4., 5.", und ohne den Fragetext waren zwei davon nicht
auflösbar. Genau das ist der Grund für diesen Abschnitt. **Wer den dritten Block
schickt, legt ihn vorher hier ab.**

Fünf Fragen, sortiert nach Blockadewirkung, je Frage die Neigung des Absenders.

### Frage 1: D-18, wie kommt die Schwierigkeitsstufe über die Domänengrenze?

*Blockiert die vollständige Wiederherstellung einer Jagd, also einen Teil der
Schritte 36 und 37.* Wortlaut siehe den Abschnitt „D-18" oben, die drei
vorgelegten Wege waren (a) Aufzählung kopieren, (b) als Zeichenkette in der
Nutzlast, (c) Lesemodell nach `application`. Der Fragetext nannte zusätzlich
einen vierten Weg, ohne ihn als Option zu führen: „Der Weg, der D-9 und D-18
zusammen löste, wäre ein geteilter Kern als Paket in der heute leeren
Erlaubnisliste von Gate 6."

> **Antwort:** „Entscheidung: Shared Kernel einführen, die vorgegebene
> Architektur scheint hier zu streng zu sein und nicht zu passen, wenn wir jetzt
> schon die zweite Ausnahme brauchen. Bitte das dementsprechend auflockern, aber
> nur so viel wie nötig. Dann aber auch die andere Ausnahme genauso darüber
> auflösen und in den Architekturentscheidungen festhalten und verbessern."

**Gewählt ist keine der drei Optionen, sondern der vierte Weg.** Das ist die
teuerste und die richtige Antwort: sie behebt die Ursache statt den Fall.

Drei Aufträge stecken darin, und der dritte ist der, den man überliest:

1. **Den geteilten Kern einführen**, so schmal wie möglich.
2. **Die andere Ausnahme über denselben Weg auflösen.** Gemeint sind die
   wortgleichen Kopien `PuzzleDifficulty` und `PuzzleOperand` in
   `puzzles/domain`. Sie sind der Präzedenzfall, den der Fragetext selbst nennt,
   sie tragen die Rücknahmebedingung „löscht diese Datei ersatzlos" in ihrem
   Kopfkommentar, und ADR-006 führt die Doppelung als benannten Preis der
   Grenze. **Nicht gemeint sind die drei Geo-Typen aus D-9:** die sind mit
   Variante (b) entschieden, und die Messung dort hat gezeigt, dass sie keine
   Kopien sind, sondern drei Rollen mit überschneidungsfreiem Verhalten.
3. **Die Architektur verbessern, nicht nur ein Loch bohren.** „in den
   Architekturentscheidungen festhalten und verbessern" heißt: die Regel wird
   ausdrücklich geändert und maschinell durchgesetzt, nicht durch eine Ausnahme
   umgangen. Eine Auflockerung ohne Grenze wäre die schlechtere Variante von
   dem, was heute zu streng ist.

**Offene Folge, benannt und nicht mitgemacht:** `HuntPlan` und `HuntStop` liegen
in `challenges/application` statt in `domain`, und ihre Rücknahmebedingung hängt
an derselben Entscheidung („zieht ohne Feldänderung nach `domain/` um"). Der
Umzug ändert kein Verhalten und ist deshalb nicht Teil dieses Auftrags; er
gehört in den nächsten Block als Mitteilung, nicht als Frage.

### Frage 2: E-19, Trusted Time, wer rechnet die Zeit?

*Blockiert das Sitzungsende in Phase 5.* Der 45-Minuten-Timer und die
Finale-Punkte mal 1,5 rechnen heute im Client, `security.md` §1 verbietet
vertrauenswürdige Zeitstempel aus dem Client, und hier hängen Punkte daran.
Vorgelegt: (a) Server rechnet, (b) Client behalten und die Regel für diesen Fall
ausnehmen, mit Begründung und Ablaufdatum.

> **Antwort:** „2a. Keine Ausnahme von security.md."

**Gewählt: (a).** Der Satz ist knapper als die Frage und beantwortet mehr als
sie: er lehnt nicht nur (b) ab, sondern die Bauform „Regel plus Ausnahme"
überhaupt. Damit steht die Regel für den Neubau ohne Rest:

**Der Client rechnet keine Zeit, an der eine Belohnung hängt.** Weder das
Sitzungsende noch einen Bonusfaktor. Das ist die Zwillingsregel zu der aus
Janeks Ökonomie-Antwort („der Client bestimmt nie einen gutgeschriebenen
Betrag"), und beide zeigen auf dieselbe Stelle: eine Gutschrift entsteht
serverseitig, aus serverseitigen Größen.

**Folge für die Reihenfolge, und sie ist unbequem.** Die Umsetzung ist eine
Backend-Änderung, und das Backend kommt nach dem Frontend. Bis dahin ist das
Sitzungsende in Phase 5 **nicht** parität-treu baubar: ein clientseitiger Timer
wäre genau das, was hier abgelehnt ist. Der baubare Teil ist alles, was den
Ablauf **anzeigt**; der Moment, in dem daraus Punkte werden, braucht den
Serveraufruf. Das gehört in den Backend-Auftrag und nicht in einen Client-Trick.

### Frage 3: E-49, zwei Wahrheiten für den Trophäenstand

*Zu klären vor Schritt 45.* Der Profil-Bildschirm liest `user_trophies`, das
Reiseregal rechnet clientseitig neu, und die Client-Rechnung ist nachweislich
kaputt: nur Kategorie-Trophäen tragen eine Schwelle, und `>= undefined` ist in
JavaScript immer falsch. Vorgelegt: (a) Server ist die Wahrheit, (b) Client
rechnet, Server speichert nur.

> **Antwort:** „3a + defekte Client-Ableitung entfernen + E-16 schließen."

**Gewählt: (a), plus zwei Aufträge, die nicht auf der Liste standen.**

1. **Der Server ist die einzige Wahrheit.** Für den Neubau ist das billig, und
   das ist am 31.08.2026 nachgeprüft und nicht behauptet:
   `trophiesInDisplayOrder({required Set<String> unlockedKeys})`
   (`progression/application/trophy_catalog.dart:39-45`) nimmt den
   Freischaltstand als Parameter und **sortiert nur**. Das einzige `>=` in der
   ganzen Domäne sitzt in `trophyTierOf`
   (`domain/value_objects/trophy_tier.dart:67`) und bestimmt die Stufe Bronze,
   Silber oder Gold aus der Katalogdefinition, also eine Anzeigeeigenschaft und
   nicht den verdienten Zustand. Der Neubau hat die defekte Ableitung der Quelle
   also nie gehabt, und sie bekommt er auch nicht.
2. **Die defekte Client-Ableitung wird entfernt, nicht nachgebaut.**
   `wltDeriveTrophies` steht in der PWA (`screen-wallet.jsx:114-128`), also im
   anderen Repository. Hier heißt „entfernen" deshalb: sie wird **nicht
   portiert**, und der Auftrag zum Entfernen in der PWA gehört in den
   Backend-und-PWA-Stapel. Das ist ausdrücklich **kein** Paritätsbruch: die
   Quelle zeigt an dieser Stelle einen Defekt, und die Regel vom 28.08.2026
   sagt, gefundene Fehler werden behoben und nicht mitportiert.
3. **E-16 wird geschlossen.** `user_trophies` und `user_city_scores` sind heute
   für jeden lesbar (`USING (true)`). Wenn der Server die einzige Wahrheit ist,
   ist die Sichtbarkeit seiner Daten keine Nebenfrage mehr. Zu entscheiden ist
   das Zusammenspiel mit dem Schalter „Echten Namen zeigen". **Und es hängt an
   E-55**, dem Fund vom 31.08.2026: dieselben zwei Tabellen sind nicht nur
   lesbar, sondern vom Client **schreibbar** (`FOR ALL USING` ohne
   `WITH CHECK`). Eine Antwort, die nur die Leseseite regelt, lässt die teurere
   Hälfte stehen. Beides gehört in denselben Backend-Auftrag.

### Frage 4: Gruppen-Jagd, geteilter Zustand über Geräte

*Blockiert Schritt 40.* ADR-007 hat die Solo-Jagd geklärt und trägt für die
Gruppen-Jagd ausdrücklich einen Auslöser zur Neubewertung. Vorgelegt:
(a) Supabase Realtime, (b) Abfragen im Takt. Die Frage war nicht die Kosten,
sondern ob (a) den Vertrag von ADR-007 aufbricht oder daneben passt.

> **Antwort:** „4a passt neben ADR-007. ADR-007 bekommt einen
> Zusatz/Follow-up-ADR für Group Hunt Synchronization. Wenn Realtime später zu
> teuer wird, können wir den Transport wechseln."

**Gewählt: (a), und die eigentliche Antwort ist der Nebensatz.** „Passt daneben"
heißt: ADR-007 bleibt gültig und unverändert, es gilt für die Solo-Jagd und
lokalen Zustand. Der geteilte Zustand ist eine **zweite** Sache mit eigener
Entscheidung, kein Widerspruch zur ersten. Der Auslöser in ADR-007 ist damit
ausgelöst und beantwortet statt offen.

**Und der Transport ist austauschbar zu halten.** Das ist eine Auflage an den
Bau, nicht nur eine Beruhigung: der Vertrag der Gruppen-Jagd darf nicht auf
`postgres_changes` zeigen. Wer die Realtime-Kanäle in den Vertrag schreibt, kann
später nicht auf Abfragen im Takt wechseln, ohne den Vertrag zu brechen, und
genau diese Möglichkeit ist ausdrücklich offen gehalten worden.

### Frage 5: D-11, braucht die Karten-Host-Regel ein Gegenstück für `test/`?

*Blockiert nichts.* Vorgelegt: (a) pauschale Regel für `test/`, (b) so lassen,
Review-Sache, (c) enge Regel mit Ausnahmeliste. Neigung des Absenders: (b).

> **Antwort:** „Ja b passt"

**Gewählt: (b).** Damit ist D-11 geschlossen und kostet keine Arbeit. Die zwei
Testdateien, die `map/presentation` importieren, bleiben stehen; sie schließen
die Lücke, die am 29.08.2026 teuer gefunden wurde, und eine pauschale Regel
hätte ausgerechnet sie verboten. Die Regel bleibt Review-Sache, und das steht
schon so im Prüfskript.

### Nachtrag: OD-002 bleibt offen, und die Begründung ist jetzt belegt

Der Fragetext hatte OD-002 als „noch nicht blockierend, aber die nächste in
dieser Reihe" mitgeschickt.

> **Antwort:** „würde vermeiden, jetzt eine Datenbank auszuwählen, nur weil wir
> für ADR-007 ein paar Werte persistieren müssen. Sobald das erste echte
> Offline-Collection/Sync-Ticket konkret wird, entscheiden wir OD-002 anhand der
> benötigten Queries/Datenmenge."

Deckt sich mit der Abgrenzung, die ADR-007 selbst zieht, und mit dem Kopf von
`core/preferences/key_value_store.dart`. **Wichtig für den nächsten Leser:** der
`KeyValueStore` vom 31.08.2026 ist ausdrücklich **keine** Vorentscheidung für
OD-002. Wer dort Abfragen, Migrationen oder Konfliktauflösung braucht, ist bei
OD-002 und darf den Präferenzspeicher nicht dafür ausbauen.

## Antworten von Janek, 31.08.2026

Der ganze Stapel Produkt-, UX- und Kostenfragen ist an einem Stück beantwortet.
Was hier steht, ist die Antwort **plus** die Folge für den Bau; wo ich
widersprochen habe, steht es dabei.

**Wallet, ein Bildschirm.** Siehe oben bei ADR-006. `library` entfällt, Coins
ins Profil. **Phase 7 ist damit frei.**

**Belohnungs-ökonomie: die Frage war falsch gestellt, und der Widerspruch war
berechtigt.** Janek: „mach es halt so dass es logisch aufgeht und nicht irgendwo
ein logik fehler ist oder dass man irgendwo zu wenig bekommt … das ist doch keine
wichtige entscheidung von mir?“ Richtig: die Zahlen sind Herleitung aus der
Quelle und keine Entscheidung. **Was bleibt, ist auch keine Entscheidung für
ihn**, sondern eine Aufgabe im anderen Repository: E-06 (`increment_coins` ist
`security definer` und prüft den Betrag nicht) und E-24 (Policy auf `profiles`
ohne `WITH CHECK`) sitzen im Backend des Monorepos, und `CLAUDE.md` verbietet,
es von hier zu ändern.

Folge für den Neubau, als Regel formuliert: **der Client bestimmt nie einen
gutgeschriebenen Betrag.** Jede Gutschrift geht über einen Serveraufruf, der den
Betrag selbst herleitet. Damit sind Schritt 31 und 32 baubar, und das Restrisiko
bleibt benannt statt vergessen: solange E-06 und E-24 offen sind, ist das
Backend manipulierbar, unabhängig davon, wie sauber der Client rechnet.

**Sprachausgabe: Gerät zuerst, Cloud als Einklick-Umschaltung.** Janek: „mach
erstmal einfach Gerät und später kann man dann über chatgpt das nice abspielen
lassen … bau auch alles schon so, dass ein nurnoch ein klick wäre das andere zu
aktivieren. soll aber nirgends rumliegen, ist ja schließlich ein api key.“

Drei Anforderungen, die daraus folgen und die keine Erfindung von mir sind:

1. Der Vertrag ist **anbieterneutral**. `flutter_tts` ist eine Umsetzung davon
   und nicht die Schnittstelle.
2. **Kein Schlüssel im Client, nie.** Die Cloud-Variante läuft über Proxy und
   Edge Function, wie E-13 es für den KI-Zugang ohnehin verlangt.
3. **Vorladen, dann abspielen.** Janek nennt die Latenz ausdrücklich als
   erträglich, *weil* geladen werden kann, bevor man sich nähert. Das ist eine
   Verhaltensanforderung an die Kopplung aus Schritt 26 und keine Optimierung.

Die Stimmqualität auf dem Gerät nennt er selbst „grausam“. Das ist der bewusst
in Kauf genommene Preis des Starts.

**Avatar: 2D in Flutter, kein WebView. Mit einem Widerspruch von mir, der
stehenbleibt.** Janek: „ist mir egal, ich hänge nicht so am design … wenn es
sinnvoller und langfristiger ist das in flutter nachzubauen, dann go for it“,
und als Ziel „wie bei pokemon go“.

Die Bedingung „wenn es langfristig sinnvoller ist“ trägt für den heutigen
Avatar, aber **nicht für das genannte Ziel**: Flutter hat keine eingebaute
3D-Szene, und die Wege dorthin sind experimentell. Für eine schöne 3D-Person
lautet die Frage später nicht „Flutter oder WebView“, sondern „welche
3D-Laufzeit“. Entschieden ist deshalb nur: **jetzt 2D, kein `webview_flutter`**,
und die Frage kommt neu, sobald ein Charakterentwurf existiert. Nebenwirkung:
270 KB Assets und die JS-Brücke fallen weg, und Regel 19 hat vorläufig keinen
Gegenstand mehr.

**Nachtrag am selben Tag, drei Korrekturen von Janek.**

**Der Avatar wird gleich 3D.** „ja dann bau doch gleich 3D der carakter wird
sicher etwas brauchen. das ist es wert.“ Damit ist die Entscheidung von wenigen
Minuten vorher („jetzt 2D, kein WebView“) **aufgehoben**, und mein Widerspruch
ist der Grund dafür: wenn das Ziel eine schöne 3D-Person ist, dann ist 2D ein
Umweg, der zweimal bezahlt wird.

Damit ist eine **neue technische Frage offen: welche 3D-Laufzeit.** Drei Wege:

1. **WebView mit Three.js**, wie die Quelle. Der einzige Weg, bei dem der
   schwierige Teil schon gelöst ist, nämlich die geografische Verankerung auf
   einer sich bewegenden Karte. 270 KB Assets und eine JS-Brücke.
2. **Flutter 3D** (`flutter_scene` auf `flutter_gpu`). Kein WebView, aber
   experimentell, und die Verankerung wäre neu zu bauen.
3. **Spiel-Engine einbetten.** Größte Freiheit, größter Preis, und sie bringt
   ihren eigenen Renderer neben Flutter mit.

Meine Neigung ist (1) für den ersten Bau, weil die Verankerung der teure Teil
ist, mit Regel 19 als Grenze: `webview_flutter` darf nur unter
`map/presentation/avatar/` auftauchen. Damit kehrt `webview_flutter` in die
Paketliste zurück; Janeks Freigabe von heute umfasste es, es war nur durch die
inzwischen aufgehobene 2D-Entscheidung entfallen.

**E-17, Creator-Foto: gespeichert wird auf Supabase, aber es ist der Ausnahmeweg.**
„nein, das foto wird nicht gespeichert, fotos nehmen wir immer professionelle
(außer es gibt keins im Internet … ja dann auf supabase)“. Der Normalfall ist
also **kuratiertes, professionelles Bildmaterial**, und der Nutzer-Upload ist die
Ausnahme für Fakten, zu denen es kein Bild gibt. Das ändert die Gewichtung von
Schritt 50: der Upload ist kein Hauptweg, sondern eine Lücken-Füllung. Bucket
privat und Freigabe vor Sichtbarkeit bleiben mein Vorschlag und sind nicht
bestätigt.

**Neu und größer als es klingt: das Backend des Monorepos gehört perspektivisch
mit zum Neubau.** „was liegt denn sonst im backend des monorepos? das brauchen
wir perspektivisch ja schon auch. Das ist ja auch etwas was du neu bauen musst!“

Das widerspricht der heutigen Arbeitsgrundlage: `CLAUDE.md` führt das Monorepo
als **schreibgeschützte** Verhaltensquelle, und Schema, RLS und RPCs gelten dort
als geteilt mit der laufenden PWA, jede Änderung als Stufe-3-Entscheidung im
anderen Repository. Wenn das Backend mitgebaut wird, ist das **eine Erweiterung
des Auftrags über die 50 Schritte hinaus** und keine Umsortierung.

Zu klären, bevor daran jemand anfängt, und ausdrücklich nicht von mir entschieden:

- **Neubau oder Reparatur? Am 31.08.2026 abends wieder offen, und die Neigung
  hat gedreht.** Vormittags „das neu zu machen mit den guardlines klingt aber
  eigentlich auf jeden fall vernünftig“, abends „vielleicht braucht es auch
  keinen echten neubau, sondern nur eine fehleranalyse“. Nach der Aufnahme ist
  Letzteres besser begründet: E-06, E-23, E-24, E-52, E-53 und E-55 sind
  Policy- und Funktionsänderungen von wenigen Zeilen, für die ersten drei liegt
  die Migrations-SQL fertig in `backend-security-fixes.md`. E-54 und E-56
  brauchen je eine Regelentscheidung, E-57 eine Produktantwort. **Neu zu bauen
  wäre genau ein Teil, und es existiert heute gar nicht:** ein Admin-Zugang mit
  Rollenprüfung statt des `service_role`-Schlüssels im Browser (E-58). Dazu ein
  Migrationssystem, das unter den Bestand gelegt wird. Das ist zusammen deutlich
  weniger als ein zweites Supabase-Projekt mit Datenmigration, und es hält die
  laufende PWA am Netz.
- **Reihenfolge entschieden:** erst das Frontend fertig, dann das Backend.
  „Aber das Frontend sollten wir erstmal abschließen, dann kommt später das
  backend.“ Zwei Einschränkungen, die dazugehören: die Löcher, die **heute**
  gegen echte Konten wirken, warten nicht auf die Reihenfolge, und „später“
  trägt nur bis etwa Schritt 48. Fünf der 28 restlichen Schritte fassen das
  Backend an (38, 40, 47, 48, 50), Schritt 50 braucht einen Storage-Bucket, den
  es überhaupt nicht gibt.
- **Was genau gehört dazu? Beantwortet am 31.08.2026.** Die vollständige
  lesende Aufnahme steht in `docs/operations/backend-inventory.md`: 11 Tabellen,
  30 Funktionen, 3 Trigger, 15 Policies, 1 Edge Function, kein Bucket, kein
  Cron, kein Webhook. Dazu der Admin und 11 Pipeline-Skripte, die beide am
  `service_role`-Schlüssel hängen. **Der wichtigste Fund ist kein Inhalt,
  sondern eine Abwesenheit:** es gibt kein Migrationssystem, die acht Dateien
  sind eine Absichtserklärung und kein Zustand. Erster Arbeitsschritt jeder
  Variante ist deshalb ein Schema-Dump der laufenden Datenbank. Sieben neue
  Befunde daraus als E-52 bis E-58.
- **Was daran ist die Priorität?** E-06 und E-24 sind offene Löcher, die
  **jetzt** wirken. Ob der Neubau bei ihnen anfängt oder woanders, ist eine
  Reihenfolgefrage mit Sicherheitsgewicht.

**Pakete freigegeben.** „ja pakete können frei gemacht werden“. Ich lese das als
Freigabe für die **benannte Liste** und nicht als Blankoscheck:
`shared_preferences`, `flutter_rotation_sensor`, `flutter_tts`, `audioplayers`,
`image_picker`, `share_plus`. **`webview_flutter` fällt weg** (Avatar).

> **Nachtrag 02.09.2026: `webview_flutter` ist wieder drin.** Der Satz darüber
> galt für den 2D-Avatar, und diese Entscheidung ist noch am 31.08.2026 abends
> aufgehoben worden („bau doch gleich 3D"). Auf die Frage nach der 3D-Laufzeit
> heißt die Antwort „dann mach webview gern", also WebView mit Three.js. Damit
> ist **Schritt 18 frei**, und `flutter_tts` ist im selben Zug ein zweites Mal
> bestätigt („ja 1. passt"), was **Schritt 25 und 26** freimacht.

Zwei Folgen, die dazugehören: `flutter_rotation_sensor` verlangt Dart ≥ 3.12.1,
die `pubspec.yaml` deklariert `^3.9.0` und muss mit angehoben werden. Und
`shared_preferences` macht `readActiveHunt` zur Startbedingung: `bootstrap()`
braucht ein `await` vor dem ersten Bild.

**Dienste.** Janek: „was brauchst du? wenn etwas nicht geht, gehts halt nicht.
KI Zugang kann ich dir ganz am ende geben.“ Daraus folgt kein Konto, also:

- **OpenRouteService (E-14, Schritt 42):** der Routen-Anbieter kommt hinter
  einen Vertrag, mit Luftlinie als Rückfall. Kein Konto nötig, um zu bauen.
- **KI-Zugang (E-13, Schritt 47):** bleibt blockiert, aber nur der Aufruf. Alles
  darum herum ist baubar. Schlüssel kommen am Ende.
- **Creator-Foto (E-17, Schritt 50):** erklärt und mit Vorschlag versehen, Bucket
  privat und `is_approved` bleibt falsch bis zur menschlichen Freigabe. Wartet
  auf ein Wort, betrifft aber erst Phase 8.

**An mich delegiert, vier Stück.** Kamera-Zweckwortlaut (E-20, „soll halt beides
abdecken“, also Damals/Heute **und** Foto-Rätsel in einem Satz), der
Tutorial-Pfeil ohne Ballon (E-48), der Lautstärke-Wortlaut (E-28), und die
Konsistenz der Ökonomie.

**E-50 und E-51: der Defekt wird behoben, nicht nachgebaut.** Janek: „ja na klar
sollen die gespeichert bleiben!! wenn etwas abstürzt hat man trotzdem seine
Rätsel.“

**Das ändert eine Entscheidung von heute Vormittag, und zwar zum Besseren.** Der
Nachtrag zu ADR-007 hatte für das Hinweis-Feld die **Münzsumme** gewählt, weil
die Quelle sie speichert. Wenn aber die *freigeschalteten* Hinweise überleben
sollen, dann sind die **Indizes** die richtige Nutzlast: aus ihnen folgt die
Summe (`HINT_COSTS[i]` addieren), umgekehrt nicht. Die Indizes tragen also
strikt mehr Information bei gleicher Größe. Das Feld heißt damit weder
`purchasedHintCount` noch eine Summe, sondern führt die Indizes.


## Offene Entscheidungen

> **Entscheidungen vom 15.12.2026 (E1 bis E8 und Runde 2)** stehen in
> `docs/decisions/open-decisions.md`, Abschnitt „Accepted decisions,
> 2026-12-15". Ihre Kennungen E1 bis E8 stammen aus `docs/rebuild/queue.md` und
> sind **nicht** Einträge dieses Registers (E-01 bis E-83). E6 ersetzt die Regel
> „Grün heißt hochladen": Janek merged jeden Pull Request selbst.

> **Hinweis zur Öffentlichkeit dieses Dokuments.** Das Repository ist öffentlich.
> Die Einträge E-06, E-07, E-16, E-21, E-23 und E-24 beschreiben offene
> Schwachstellen des
> produktiven Backends, das die laufende PWA mitbenutzt. Der Eigentümer hat am
> 26.08.2026 ausdrücklich entschieden, sie hier trotzdem im Klartext zu führen,
> einschließlich der beiden schwereren Funde E-23 und E-24,
> weil der Nutzen als Arbeitsdokument höher gewichtet wird als das Risiko.
> Das ist eine bewusste Entscheidung, kein Versehen.


Nummerierung aus der Architektur-Gegenüberstellung. Bereits entschieden und
deshalb nicht mehr gelistet: Feature-Zuschnitt, Gold-Trennung im hellen Theme,
Nunito-600, Umgang mit `riverpod_lint`, dazu **E-25** (siehe unten).

**E-26, E-27 und E-38 sind am 27.08.2026 entschieden.**

*E-26, Ordner für das Tutorial:* es entsteht unter **`lib/app/onboarding/`**, als
App-Komposition. Kein vierter Feature-Ordner, damit keine Änderung an
`domain-map.md` und `lib/features/README.md` nötig wird. `features/identity/`
war ausdrücklich nicht die Wahl: die PWA führt zwei unabhängige Flags,
`fact_has_launched` für den Splash und `fact_tour_shown` für das Tutorial, und in
Phase 2 wächst das Tutorial um fünf Kartenanker. Ein Wechsel nach
`features/onboarding/` bleibt später möglich und kostet ein Verschieben plus
Importe, keine Umschreibung.

*E-38, Laufweite:* Materials `letterSpacing` wird **global auf null gesetzt, wo
die Quelle keine angibt**. Grund: es verbreitert jede Beschriftung um etwa 1,75
Pixel, hat die Sprachzeile bei 411 Pixeln zum Umbruch gebracht, und betrifft
jede Textbreite der App. Jetzt einmal im Theme statt später an jedem Bildschirm.
**Folge, die dazugehört:** das verschiebt Texte auf allen bisherigen
Bildschirmen, die festgenagelten Maße in den Tests müssen neu gemessen werden,
und der erste Gerätelauf danach gehört wiederholt.

**Der Eingriff sitzt woanders, als jeder erwartet, der sich `FactTheme`
ansieht.** Materials `letterSpacing` steht **nicht** in dem `textTheme`, das
`_textTheme` zusammenbaut, sondern in `ThemeData.typography`, und das
`Theme`-Widget mischt es erst beim Lokalisieren ein, als **Basis** unter dem
eigenen Stil (`theme_data.dart:1762`, `localTextGeometry.merge(baseTheme.textTheme)`).
Ein `letterSpacing: null` in `_textTheme` hätte deshalb genau den Wert
durchgelassen, den es entfernen soll; an einer Wegwerf-Probe gemessen, dort
stand schon vorher `null`, und auch `fontSize` war `null`. Über `typography`
sind `textTheme` und `primaryTextTheme` in einem erledigt.

**Alle 15 hartcodierten Laufweiten der Identity-Bildschirme sind gegen
`screen-auth.jsx` belegt und keine einzige wurde geändert.** Verdächtig waren
0.1, 0.15 und 0.25, weil das genau die Material-2021-Werte sind; sie stehen
trotzdem so in der Quelle, der Gleichklang ist Zufall. Wer hier pauschal
aufgeräumt hätte, hätte die Parität zerstört.

**Ein einziges festgenageltes Maß ist gefallen, aus dem umgekehrten Grund als
vermutet:** bei 411 Pixeln gibt der Kopfhörer-Knopf nicht mehr nach, weil die
Zeile aufgeht. Die Regel gilt weiter, sie ist bei 411 nur nicht mehr
beobachtbar. Der Test liegt deshalb jetzt bei 390, dem Rahmenmaß der Quelle, mit
unveränderten exakten Zusicherungen statt einer aufgeweichten Toleranz.

*E-27, Anker-Registry:* der Mechanismus entsteht unter **`lib/core/anchors/`**,
die Ankerkennungen bleiben bei der Oberfläche, die sie besitzt. Heute sind das
die zwei Tab-Anker in `lib/app/shell/`, ab Phase 2 die fünf Kartenanker in
`lib/features/discovery/presentation/`. Ausschlaggebend war die Importrichtung,
nicht die Frage „ist das allgemein genug für `core`": ab Phase 2 registrieren
sich Widgets aus `features/*/presentation/`, und `dependency-rules.md:20` lässt
für die nur Application, Domain und eng abgegrenztes Core zu. Von den beiden
Kandidaten ist `core` damit der einzige legale. Der übliche Gegengrund, nämlich
die Änderung eines akzeptierten Dokuments, trägt hier nicht: der `app/`-Baum in
`project-structure.md` kennt wegen E-26 ohnehin kein `onboarding/` und muss so
oder so nachgezogen werden.

**Was diese Entscheidung ausdrücklich nicht absichert:** Regel 11 des
Prüfskripts zerlegt nur Pfade und sieht den Dateiinhalt nie. Eine Datei
`lib/core/anchors/anchor_ids.dart` mit Fachkennungen darin würde das Gate
passieren und trotzdem genau das verletzen, was E-27 verhindern soll. Umgekehrt
ist `tour_anchor.dart` verboten, obwohl es harmlos wäre, und das ist
ausgerechnet der Name, den die Quelle nahelegt (`data-tour-anchor`). Die Regel
schützt hier nicht, sie täuscht Schutz vor. Die Trennung hält die Review, nicht
die Maschine. Deshalb gehört ein Satz dazu
in die „Placement rules" von `project-structure.md`.

**Ebenfalls am 27.08.2026 freigegeben:** ein Edit an
`docs/architecture/project-structure.md`, obwohl das Dokument `status:
accepted` trägt. Er trägt `anchors/` und `onboarding/` ein, ergänzt die
Placement rules um den Satz oben und zieht dabei vier Abweichungen nach, die
heute schon im Code stehen und im Dokument fehlen: `lib/core/diagnostics/`,
`lib/core/async/`, `lib/services/supabase/`, sowie `bootstrap/` und
`fact_app.dart`, die real `lib/app/bootstrap.dart` und `lib/app/app.dart`
heißen.

**E-25 ist am 27.08.2026 entschieden.** Die vier Tab-Pfade bleiben `/map`,
`/collection`, `/challenges`, `/profile`, also die Domänennamen aus der
Domain-Map statt der PWA-Bezeichner `wallet` und `profil`. Begründung: sie sind
deckungsgleich mit den Feature-Ordnern, und die PWA kennt ohnehin keine URLs,
gegen die man sich angleichen könnte. Gleichzeitig entschieden: Splash, Login
und Signup werden **eigene Routen** `/splash`, `/login`, `/signup` mit
zentraler Redirect-Weiche, nicht zustandsgesteuerte Overlays. Der öffentliche
Vertrag umfasst damit sieben Pfade statt vier. Ab jetzt kostet ein Umbenennen
eine Migration, vorher eine Zeile.

**E-39 ist am 28.08.2026 entschieden.** Oberflächentexte, die die PWA sichtbar
anzeigt, **ohne sie als Schlüssel zu führen**, kommen aus einer handgepflegten
Ergänzungs-Map in `lib/app/localization/app_strings_supplement.dart`. Sie liegt
außerhalb von `generated/`, damit `tool/generate_i18n.dart` sie nie
überschreibt. Der Generator prüft sie in **beiden** Betriebsarten gegen: jeder
Ergänzungs-Schlüssel muss in der PWA fehlen, sonst Exit-Code 1 mit dem Namen
des Schlüssels und dem Hinweis, den lokalen Eintrag zu löschen. Die Prüfung
sitzt bewusst dort und nicht in einem Test: `flutter test` muss ohne Zugang zum
Lese-Repo durchlaufen.

`AppStrings` sucht in der Reihenfolge erzeugt/gewählte Sprache, Ergänzung/
gewählte Sprache, erzeugt/Fallback, Ergänzung/Fallback. Der erzeugte Wert
gewinnt gegen den gleichnamigen Ergänzungs-Wert, damit ein Schlüssel, den die
PWA nachträglich bekommt, sofort aus der Quelle kommt und nicht aus der lokalen
Kopie. Nachgewiesen wird das über `AppStrings.debugResolve`, weil in echten
Daten per Konstruktion nie eine Überlappung entsteht.

Erster und bisher einziger Eintrag ist `tour.stepCounter`, die Schrittanzeige
des Tutorials. `screen-tour.jsx:483` baut sie als hartcodierten Ternär
(`SCHRITT {step} VON {total}` / `STEP {step} OF {total}`, Großschreibung aus der
Quelle) und hat dafür keinen Schlüssel. **Zum Namen:** der Präfix `tour.` trägt
in den erzeugten Tabellen zwei Bildschirme, ab `tour.planTitle` gehört alles dem
Tour-Planer. Der Stamm `step` ist innerhalb von `tour.` aber eindeutig das
Tutorial, der Planer zählt in `stops`. Nicht `tour.stepOf` genannt, weil
`challenge.stepOf` schon existiert und dort nur das Bindewort „von" trägt.

**Der Karten-Host ist am 28.08.2026 entschieden.** Er gehört keiner
Geschäftsdomäne, sondern entsteht als eigene App- und UI-Infrastruktur unter
**`lib/map/`**, mit `presentation/` und `domain/`. Die Kamera gehört dem Host;
Features geben Absichten ab, statt die Karte zu steuern, und sehen vom Host nur
`map/domain/`. Der 3D-Avatar bleibt vorerst WebView, aber hinter einer
Schnittstelle, die der Rest des Codes nicht kennt, unterhalb
`lib/map/presentation/avatar/`.

Ausschlaggebend war dieselbe Frage wie bei E-27, die Importrichtung: vier
Features teilen sich eine Karte, und läge der Host in einem davon, müssten die
anderen drei dessen Presentation importieren. Genau das verbietet Regel 8. Die
frühere Angabe `services/map` in `lib/features/README.md` trägt nicht, weil der
Host eine Oberfläche mitbringt und `services/` für Vendor-Adapter ohne
Oberfläche gedacht ist. `domain-map.md` §7 bleibt wörtlich stehen: die Karte ist
weiterhin keine eigenständige Geschäftsdomäne. Eingetreten ist der `unless`-
Nebensatz in §3.

**Was daran neu maschinell geprüft wird**, seit demselben Tag und jeweils mit
einer Wegwerf-Probe belegt: Regel 18 (ein Feature sieht vom Host nur
`map/domain/`) und Regel 19 (`webview_flutter` nur unterhalb
`lib/map/presentation/avatar/`). Regel 19 ist heute nicht auslösbar, weil das
Paket noch nicht im Projekt ist; sie steht trotzdem schon da, damit sie wirkt,
wenn E-10 es freigibt. **E-10 bleibt offen**: entschieden ist die Kapselung,
nicht die endgültige Wahl zwischen WebView und einem Flutter-Nachbau.

**D-5 ist am 28.08.2026 entschieden und in der Nacht zum 29.08.2026
umgesetzt**, mit Ausnahmebudget null. Aus zehn öffentlichen Typen ist einer
geworden: `map_top_chrome.dart` ist jetzt eine Bibliothek mit neun
`part`-Dateien, acht Hilfstypen tragen `@visibleForTesting`, zwei sind privat.
Kein Test wurde umgeschrieben, die Testzahl blieb bei 987.

Dass das trägt, ist gemessen und nicht angenommen: eine Wegwerf-Datei unter
`lib/app/`, die einen annotierten Typ benutzt, lässt `dart analyze` mit
**Exit-Code 2** abbrechen (`invalid_use_of_visible_for_testing_member`). Die
Meldung nennt als erlaubten Ort die **Bibliothek** `map_top_chrome.dart`,
obwohl der Typ in einer `part`-Datei darunter deklariert ist. Deshalb bleiben
`_Blurred` und fünf private Konstanten privat, obwohl vier Dateien sie teilen.
Bei einer Aufteilung in eigene Bibliotheken hätten sie öffentlich werden
müssen, aus zehn Namen wären zwölf geworden.

**Der Beweis, dass die Verschiebung rein war, steckt nicht im grünen Testlauf:**
acht der neun Teildateien sind gegen ihren Original-Zeilenbereich aus
`git show HEAD:` **byte-identisch**, die neunte zeigt genau die vier Zeilen der
Umbenennung. Dazu zwei Mutationsproben, die belegen, dass die Tests die
verschobene Geometrie noch festhalten. Eine fünfte Zeile hat der Analyzer
erzwungen: nach der Umbenennung meldete `unused_element_parameter` ein
`super.key` an einer nun privaten Klasse, der nie ein Key übergeben wurde; ohne
Entfernen wäre Gate 2 rot geblieben.

Wortlaut der Entscheidung: „Chrome bitte als
geschlossene Einheit wenn möglich, falls Claude es gar nicht schafft dann
können Teile offen sein, aber nur in zwingend notwendigen Ausnahmen", mit der
Auflage, vorher nach Architekturverbesserungen zu suchen, weil ein
Testproblem dieser Art danach riecht.

Die Suche hat die Prämisse der Frage in zwei Punkten gekippt:

- **Die Präzedenz trägt nicht.** `lib/app/onboarding/widgets/tour_chrome.dart`
  ist nicht „öffentlich für Tests": seine drei Typen werden von
  `tour_overlay.dart:210-218` im Produktivcode instanziiert, und was dort nur
  intern gebraucht wird, ist privat (`_Dot`, `:200`). Die Datei ist das
  Gegenbeispiel, nicht das Vorbild.
- **Die Messbarkeit hängt heute schon nicht an den öffentlichen Typen.** Vier
  der sechs gemessenen Bauteile greift der Test bereits über die
  Anker-Registry ab, nicht über `find.byType`. Coin-Pille, Kompass und beide
  Modus-Knöpfe liefern exakte Rechtecke ohne öffentlichen Typ.

**Der Ort bleibt.** Ein Umzug nach `lib/map/` wäre nicht nur unnötig, sondern
illegal: Regel 18 verbietet jedem Feature den Import von `map/presentation`,
`map_page.dart` könnte das Chrome dann nicht mehr benutzen. Und der Host das
Chrome zeichnen zu lassen, gäbe ihm Münzstand, Level und Stadtname, also genau
die Fachlichkeit, die er nicht haben darf. Dass die Bauteile fachlich
`progression`, `city` und `tours` gehören, ist kein Einwand: dieselbe Frage
ist für denselben Bildschirm schon beantwortet, `discovery_anchors.dart:14-22`
sagt „ein Anker gehört der Oberfläche, nicht den Daten darin", mit den Coins
als Beispiel.

**Das Symptom ist die Datei, nicht die Fläche.** 1096 Zeilen, die mit Abstand
längste handgeschriebene Datei in `lib/` (nächste: 518), und die einzige, die
`naming-and-files.md:18` („ein Haupttyp je Datei") um den Faktor zehn reißt.

*Auslöser für eine Neubewertung des Orts, nicht heute:* sobald ein zweites
Feature eigenes Chrome über dieselbe Karte legt. Dann ist es geteilte
Oberfläche und gehört unter `lib/app/`, wie das Tutorial-Overlay.

**Neue offene Punkte aus dem Fundament von `lib/map/`.** Alle drei sind
benannt und keiner blockiert:

- **Der gemeinsame Geo-Typ, zweite Instanz.** `api-and-domain-design.md:38`
  und `project-structure.md:40` sehen `GeoPoint` beziehungsweise `core/geo/`
  vor, und Gate 6 verbietet jeder Domäne den `core`-Import. `FactCoordinates`
  war Umweg eins, `MapPosition` ist Umweg zwei, und Umweg drei steht in
  Schritt 13: die Nutzerposition fürs GPS-Folgen. Nimmt sie `MapPosition`,
  besitzt der Karten-Host den Aufenthaltsort des Nutzers, und `collection`
  importiert für die 150-Meter-Prüfung aus E-07 einen Kartentyp.
- **Wie ein Feature an den `MapHost` kommt.** Das Muster von E-32 trägt hier
  **nicht**: `authRepositoryProvider` ist für sein eigenes Feature lesbar,
  weil ein Feature seine eigene Presentation lesen darf, und `map/presentation`
  darf **kein** Feature lesen. Dazu ist der Host ein gemountetes Widget, das
  `bootstrap.dart` nicht überschreiben kann, weil es beim Start nicht
  existiert. Der Provider wird deshalb eine Registrierung mit untätigem
  Standard, Vorbild `unavailableAuthRepository`.
- **Eine Absicht vor gemounteter Karte.** Der Sky-Fall beim ersten GPS-Fix ist
  einmalig. Kommt der Fix, bevor die Karte steht, fällt er ins Leere und die
  App startet ohne Eröffnungsanimation im Standardzoom. Fallenlassen,
  aufheben und nachholen, oder alle aufheben.

**Zwei Abweichungen von der Quelle, bewusst und belegt.** Beide sind
Verhaltensänderungen und gehören Janek zur Kenntnis:

- **Die Winkel-Totzone misst gegen die echte Kartenausrichtung**, die Quelle
  gegen ihren eigenen `lastAppliedBearing` (`screen-map.jsx:2836`), der nur im
  Erfolgszweig fortgeschrieben wird (`:2839`). Folge in der Quelle: nach dem
  langen Kompassdruck, der `jumpTo({bearing: 0})` setzt (`:3168`) und das
  Folgen ausdrücklich wieder einschaltet (`:3166`), ist das Kompass-Folgen
  still tot, bis die Peilung um mehr als 1,5° vom veralteten Wert abweicht.
  Das ist ein Defekt der Quelle, kein Entwurf, und wird nicht mitportiert.
- **Der Nachbau rastet nicht ein, wenn der Nutzer dreht, während der Host
  animiert.** Die Quelle tut es, ihr `rotatestart`-Wächter (`:1692`) fragt
  `isEasing()` nicht. Ob eine Zwei-Finger-Drehung während einer laufenden
  Animation bei `maplibre_gl` überhaupt ankommt, ist ohne Gerät nicht messbar
  und deshalb in Schritt 12 zu prüfen.

**Offen bei Janek:** `manualMoveGrace`, Lesart A oder B. Lesart A ist der
Standard und die belegte: wer die Karte wegzieht und dann zwölf Meter läuft,
dem reißt die App die Karte zurück (`:2668` prüft nur `!isEasing()`). Lesart B
lässt ihn eine wählbare Zeitspanne in Ruhe. Ein Schalter, beide Lesarten sind
zugesichert.

**E-40 ist am 29.08.2026 entstanden und im selben Zug geschlossen**, als
Anwendung von E-38 und nicht als neue Entscheidung. Materials Zeilenhöhe kam
in der App an: **46 Absätze** erbten `height: 1.43` aus `bodyMedium`, dazu
**sieben Eingabefelder** ein `height: 1.5` aus `bodyLarge`. `styles.css`
enthält `line-height` **null Mal**, die Quelle setzt sie ausschließlich inline,
40 Mal über vier Bildschirme; wo sie keine setzt, rendert der Browser mit den
Schriftmetriken. Behoben am selben Hebel wie E-38, in `ThemeData.typography`,
weil der Wert dort sitzt und nicht im `textTheme`, das `FactTheme` zusammenbaut.
Für jeden der 46 Absätze wurde die Quelle nachgeschlagen: nirgends steht dort
eine Zeilenhöhe, und jeder Text, für den die Quelle eine angibt, trug sie vorher
wie nachher.

**Sichtbar wird es als ein bis drei Pixel je Bauteil:** Eingabefelder 83 → 80,
Stadt-Pille 52 → 51, Modus-Umschalter 43 → 42. **Am deutlichsten bei doppelter
Systemschrift**, dort schrumpfen die Fremdanmeldungs-Knöpfe von 104 auf 100, und
auf einem 360er Gerät sind vier Pixel im knappen Formular ein Unterschied.

Zwei Funde daran betreffen das Testnetz und nicht den Code:

- **`map_top_chrome_test.dart` pumpte ein nacktes `MaterialApp`**, ohne
  `FactTheme` und ohne `Material`. Dort erbten die Chrome-Texte Flutters
  `_errorTextStyle`, und der trägt `height: null`. Der Test hat die Maße also
  richtig gemessen, während die App sie falsch zeichnete. **Die Zahlen waren
  belegt, grün und trotzdem nicht das, was der Nutzer sah.** Ein Testrahmen,
  der die Vorfahrenkette der App nicht abbildet, kann über die falsche Sache
  recht haben.
- **`SelectableText` und `EditableText` tauchen in `find.byType(RichText)`
  nicht auf.** Wer Textstile über Finder einsammelt statt über einen Durchlauf
  des Renderbaums, übersieht jedes Eingabefeld. Deshalb ist die zweite Quelle
  `bodyLarge` bis dahin unbemerkt geblieben.

**E-33 und E-36 sind am 30.08.2026 entschieden**, beide sichtbare
Verhaltensänderungen in bereits gebauten Bildschirmen.

*E-33, „Angemeldet bleiben":* **entfernt.** Janek hat nicht zwischen den zwei
vorgelegten Möglichkeiten gewählt, sondern die Vorfrage gestellt, ob ein
solches Kästchen überhaupt sinnvoll ist. Die Prüfung sagt nein, aus drei
gemessenen und zwei inhaltlichen Gründen.

Gemessen: `_staySignedIn` wurde ausser zum Zeichnen **nirgends gelesen**, genau
wie `stayIn` in der Quelle (`screen-auth.jsx:431`, kein Leser). `persistSession`
ist eine Option von `FlutterAuthClientOptions` (`supabase_flutter 2.17.2`,
`lib/src/flutter_go_true_client_options.dart:28`, Vorgabe `true` in `:37`) und
wird an `Supabase.initialize` übergeben, das daraufhin
`SharedPreferencesLocalStorage` oder `EmptyLocalStorage` wählt
(`lib/src/supabase.dart:128-136`). Die Frage ist damit **beim App-Start
entschieden**, in `lib/app/bootstrap.dart:55`; ein Kästchen auf der
Anmeldeseite kann sie gar nicht mehr umlegen. Und ein Abmelden gibt es
heute nicht, das kommt laut `auth_repository.dart:34` mit Schritt 20.

Inhaltlich: das Kästchen ist ein **Web-Muster**, entstanden für geteilte
Rechner. Ein Telefon ist ein persönliches Gerät, und für einen Stadtführer, an
dessen Konto Münzen, Punkte und Trophäen hängen, wäre ein Abmelden bei jedem
Start feindselig. Der Fall „auf diesem Gerät nicht angemeldet sein" ist durch
den **Gastmodus** schon besser gelöst.

**Der Abstand darunter war keine gewählte Zahl.** Am Kästchen hing
`margin: '6px 0 22px'` (`screen-auth.jsx:523`); ohne es bleibt der
`marginBottom: 12` des Feldes selbst (`:82`), und den trägt `AuthField`
bereits. Es war also nichts einzusetzen, nur ein `Padding` zu löschen.
Der Schlüssel `login.stayIn` bleibt in den erzeugten Tabellen stehen, weil der
Generator jeden Schlüssel der PWA übernimmt; ein Satz im Kopfkommentar von
`LoginPage` sagt, dass er absichtlich unbenutzt ist.

*E-36, die Sprachzeile bei 360 Pixeln:* **unterhalb von 390 logischen Pixeln
wird die Flagge von 30 auf 20 verkleinert.**

**Korrektur an diesem Eintrag, und sie betrifft seine Begründung.** E-36 nannte
als eine der Möglichkeiten „kleinere Flagge unter einer Breitenschwelle
(Quelle: 30)" und legte damit nahe, die Quelle tue das auch. **Sie tut es
nicht.** Nachgeschlagen: `screen-auth.jsx:348` zeichnet unbedingt
`<Flag size={30}/>`, eine Breitenschwelle für die Flagge gibt es in der ganzen
PWA nicht; der einzige Umbruchpunkt ist `@media (max-width: 500px)` in
`styles.css:269` und schaltet den Telefonrahmen auf Vollbild. Die 30 war die
Größe, nicht eine Regel. **Die Verkleinerung ist damit eine bewusste
Abweichung von der Quelle und kein Nachbau**, und sie wurde Janek mit der
falschen Begründung vorgelegt.

Schwelle und Größe sind hergeleitet und gemessen, mit echten Schriften: der
Fehlbetrag von 14,657 Pixeln verteilt sich auf zwei Karten, jede muss 7,33
schmaler werden, die Flagge darf also höchstens 22,67 breit sein. **22 wäre das
Maximum und geht mit 0,039 Pixeln Rest auf**, also ein Zufallstreffer; gewählt
ist 20 mit 5,343 Pixeln Rest. Die Schwelle 390 ist das Rahmenmass der Quelle
(`chrome.jsx:135`) und damit die schmalste Breite, für die sie je entworfen
hat; ab 390 ist jede gemessene Zahl unverändert.

**E-36 ist damit für 360 gelöst und für 320 nicht.** Ein eigener Test hält das
ausdrücklich fest, damit niemand die Entscheidung für allgemeiner hält, als sie
ist.

**E-43, E-45 und E-46 sind am 30.08.2026 von Janek entschieden.**

*E-43, wo die Solo-Jagd läuft:* **auf der Karte, wie die Quelle.** Der
Challenge-Reiter zeigt bei laufender Jagd nur Pause und Ergebnis, gespielt wird
auf dem Kartenbildschirm. Damit ist der Plan an dieser Stelle überholt, und die
Schritte 36 und 37 werden neu zugeschnitten: was dort als „Phasen-Maschine" und
„Active-UI" steht, beschreibt `SnjdActiveView`, also den Demo- und Gruppenpfad
auf hartcodierten Beispieldaten. Gebaut wird stattdessen, was
`screen-map.jsx` für die laufende Jagd tut: Stationspille, Stationszähler,
Navigations-Gating nach Schwierigkeit, gestufte Hinweise und die Öffnung des
Rätsel-Sheets.

**Die technische Folge ist noch offen und geht an Dairen, siehe D-16:** liegt
die laufende Jagd auf der Karte, muss `discovery` den Jagdzustand lesen, und
das wäre die fünfte Cross-Feature-Kante des Repositories. Die Entscheidung
selbst ist damit nicht blockiert, ihre Umsetzung schon.

*E-45, gewählte gegen geschätzte Dauer:* **die gewählte gilt.** 30, 60 oder 90
Minuten sind die Ansage an den Nutzer, und ein Wert, der ihm unmittelbar nach
seiner eigenen Wahl etwas anderes sagt, ist ein Fehler und keine Parität.
`HuntPlan.estimatedDurationMinutes` trägt deshalb die gewählte Dauer statt
`stops.length * 14`. **Bewusste Abweichung von der Quelle**, dokumentiert an
der Stelle. Offen bleibt der Randfall, dass der Generator weniger Stationen
findet als die Dauer vorsieht; dann steht die Ansage über dem, was die Jagd
wirklich kostet. Sichtbar ist das an der Stationszahl, erfunden wird dafür
keine Formel.

**Beim Umsetzen kam heraus, dass die Abweichung nichts kostet, und das ist
gemessen:** `grep` über das ganze PWA-Verzeichnis findet für
`estimatedDuration` **genau einen** Treffer, und das ist die Zuweisung selbst
(`hunt-generator.jsx:354`). Kein Bildschirm liest sie. Die 70 Minuten wurden dem
Nutzer also nie gezeigt; der Widerspruch entsteht erst dadurch, dass der Neubau
die Zahl an einen Bildschirm gäbe. Die Entscheidung weicht damit von einer
Zeile ab, die in der Quelle tote Fläche ist.

**Die Umsetzung hat die Signatur geändert, und zwar so, dass der Widerspruch
nicht wieder entstehen kann:** `generateHuntRoute` nimmt jetzt die gewählte
Dauer und leitet die Stationszahl daraus ab, statt beides einzeln zu bekommen.
Eine Eingabe, keine Hintertür für Tests. Der Preis waren 37 Testaufrufe, von
denen 28 mit Stationszahlen außerhalb von 5, 7 und 9 arbeiteten; 25 davon
kosteten nur eine längere Erwartungsliste, weil die Schleife bei kleinem
Bestand ohnehin von selbst abbricht. Die drei Tests, die eine Regel an ihrer
**Position im Lauf** prüfen, sind neu gelegt und ihre Läufe vorher mit einem
Simulator aus der **Quelle** ausgerechnet statt aus dem Dart-Code.

*E-46, der unübersetzte Startpunkt-Picker:* **ich leite Wortlaute her und lege
sie als nicht freigegeben vor**, so wie bei E-28. Sie gehen in die
Ergänzungs-Map nach E-39 und tragen den Vermerk, dass sie auf Bestätigung
warten. Der Bildschirm ist damit in beiden Sprachen vollständig, und der
erfundene Anteil ist als solcher markiert statt sich als Quelle auszugeben.

**Am 02.09.2026 geschlossen, und zwar von mir selbst.** Janek hat für kurze
Oberflächentexte ausdrücklich delegiert: „Sowas kannst du ehrlicherweise auch
einfach selbst entscheiden, das klingt immer plausibel, was du bei sowas sagst
und wenn es nicht passt mache ich es später rückgängig.“ Vierzehn hergeleitete
Beschriftungen eines Bildschirms sind genau das. Der Vermerk „wartet auf
Bestätigung“ fällt damit weg; die Werte stehen als entschieden da. Wer sie
ändern will, ändert Werte und keine Schlüsselnamen, das war beim Herleiten schon
der Punkt.

**E-35 ist am 30.08.2026 entschieden**, beim Bau von Schritt 33, und die Wahl
war beim Nachmessen gar keine mehr. Der Startknopf der Schnitzeljagd ist
derselbe wie in der Anmeldung; damit brauchte ihn ein zweites Feature. Die
Alternative „bei `identity` lassen" ist damit technisch tot: eine Wegwerf-Probe,
die aus `challenges/presentation` nach `identity/presentation` importiert,
lässt `tool/check_architecture.dart` mit **Exit-Code 1** abbrechen, Meldung
„Regel 8: presentation von `identity` darf nur dieses Feature selbst
importieren". Angelegt, ausgeführt, gelöscht.

Der Knopf liegt jetzt als `PrimaryButton` in `lib/core/widgets/primary_button.dart`.
**Umbenannt werden musste er auch**, und zwar von der Maschine erzwungen: Regel
11 zerlegt Pfade in Wortbestandteile, `fact_button.dart` fiel über den Begriff
„fact", obwohl der Knopf nach der App heißt und nicht nach der Entität.
Ebenfalls mit einer Probe gemessen. Die Wache wurde dafür **nicht** aufgeweicht.

**Die Fälligkeitsangabe des alten Eintrags war falsch gesetzt** und das ist der
lehrreiche Teil: dort stand „wenn ein drittes Feature ihn braucht". Regel 8
schlägt schon beim **zweiten** zu. Wer eine Fälligkeit an eine Zahl hängt, statt
an die Regel, die sie auslöst, verschiebt sie um eine Runde.

**E-31 und E-32 sind am 28.08.2026 geschlossen**, beide durch einen Edit an
akzeptierten Architekturdokumenten.

*E-31:* `presentation → data` steht jetzt wörtlich in der Forbidden-Liste von
`dependency-rules.md`, einschließlich des eigenen `data/`, und zusätzlich als
harte Regel 17. Das Skript setzt sie seit Schritt 9 durch, das Dokument leitete
sie nur aus der Weißliste der Tabelle ab.

*E-32:* der zweideutige Satz in `project-structure.md` ist ersetzt. Ein
Provider, der eine `data`- oder `application`-Implementierung baut, steht neben
dieser Implementierung und wird **ausschließlich von der App-Komposition**
gelesen. Höhere Schichten lesen einen Provider, der auf dem Domänenvertrag
typisiert ist, neben dem Vertrag oder in `presentation`, mit sicherem Standard
und Override aus `bootstrap.dart`. Am Code nachgeprüft, und beide Vorbildstellen
sind danach richtig eingeordnet: `authRepositoryProvider` (Vertrag,
`presentation/notifiers/`, Override im Bootstrap) ist das Muster zum Kopieren,
`diagnosticSinkProvider` steht neben seinem Vertrag in `core` und ist deshalb
für `presentation` lesbar, `factRepositoryProvider` steht neben der
Implementierung und ist damit nur für die App-Komposition erreichbar. **Der
falsche Kommentar an `factRepositoryProvider` bleibt offen** und steht weiter
oben unter „Arbeit außerhalb der 50 Schritte"; E-32 klärt die Regel, nicht die
eine Fundstelle.

| Nr | Entscheidung | Level | Fällig vor |
|---|---|---|---|
| E-06 | **Reward-Ledger.** `increment_coins(uid, amount)` im geteilten Backend ist `security definer` und prüft den Betrag nicht. Der Client bestimmt, wie viele Coins er bekommt. Die gesamte Rätsel-Ökonomie hängt daran. Zusätzlich widersprechen sich die Zahlen der Quelle: Server bucht 10 beim Sammeln, die Map-Animation zeigt „+12", das Fact-Detail „+10 und ⭐+50", das Puzzle Basis 50.  **Am 02.09.2026 richtiggestellt, der Satz „Server bucht 10 beim Sammeln“ war irreführend.** Gemessen sind es drei Zahlen an drei Stellen: `app.jsx:712-714` bucht im **Solo-Sammelweg 50** client-seitig, und das ist der Weg, der heute läuft; `collect_fact_validated` (`supabase-schema.sql:125-127`) bucht **10** und hat in der **ganzen Referenz keinen einzigen Aufrufer**, ist also toter Code; die Animation zeigt **12**. **Folge für Migration 3a:** sie zwingt auf `collect_fact_validated`, und sobald die PWA dorthin umgestellt wird, fällt die Belohnung von 50 auf 10, ohne dass es jemand entschieden hat. Eine Balance-Änderung, versteckt in einer Sicherheitsmigration. Sie blockiert die Migration nicht, muss aber vor dem PWA-Release entschieden sein. Als Warnung im Kopf von `03-e23-collected-facts.sql`. | **4** | Phase 4 |
| E-07 | **Location-Spoofing.** `collect_fact_validated` prüft die 150-Meter-Distanz gegen die vom Client geschickte Position. | **4** | Phase 2 |
| E-08 | **Sprachneutrale Rätsel-Auswertung.** Belegt, nicht vermutet: `puzzle-sheet.jsx:425` baut die acht Kompass-Knöpfe aus `puzzle.compass.N` bis `.NW` und vergleicht in Zeile 450 mit `String(pick) === String(puzzle.expected)`. `expected` kommt deutsch aus den Faktdaten, EN liefert `North` bis `Northwest`. **Auf Englisch ist das Kompass-Rätsel in der PWA unlösbar.** Verwandt: `puzzle-sheet.jsx:320-323` (Freitext), `screen-challenge.jsx:2326` mit hartcodierten deutschen Antworten in `:808` und `:954`, `bearingName: 'Westen'` in `:427`, `:805`, `:948`. Behebung heißt sprachfreier Antwortwert in den Faktdaten, also Datenstruktur im anderen Repo. | 3, bei Formatänderung 4 | Phase 4 |
| E-09 | **Multiplayer echt oder Mock.** Backend ist fertig (`group_sessions`, `team_sessions`, Realtime-Kanäle). Realtime kommt in keinem Architekturdokument vor. **Am 31.08.2026 entschieden: Supabase Realtime, und es passt neben ADR-007 statt es aufzubrechen.** Der Transport ist austauschbar zu halten, der Vertrag der Gruppen-Jagd darf nicht auf `postgres_changes` zeigen. Ein Folge-ADR für Group Hunt Synchronization gehört dazu. Antwort im Abschnitt „Der zweite Fragenblock an Dairen, 31.08.2026“. | 3 | Phase 5 |
| E-10 | **3D-Avatar.** WebView mit Three.js behalten (270 KB Assets, JS-Bridge, geografisch verankert auf bewegter Karte) oder in Flutter nachbauen (sichtbare Abweichung). | 3 | Phase 2 |
| E-11 | **City-Identität.** Die Datenbank speichert `facts.city` als Anzeigename, das Frontend nutzt Slugs, die Brücke ist eine SQL-Funktion `_slugify`, welche die JS-Normalisierung nachbaut. Dieser Mismatch hat schon einmal `create_team_session` scheitern lassen. Domain-Map fordert `CityId` als Wertobjekt. **Im Neubau behoben am 16.12.2026 (P11):** `public.facts` liefert `city_id` und `city_slug`, `FactCity.isIn` vergleicht die Kennung, gerechnet wird der Slug nur noch ohne Serverwert. Ob `CityId` im geteilten Kern bleibt, ist D7. | 3 | erledigt, Bestätigung D7 |
| E-13 | **AI-Zugang.** Anthropic-Schlüssel niemals im Client, `ai_proxy` und Edge Function nutzen, Quota serverseitig. | **4** | Phase 7 |
| E-14 | **OpenRouteService** für Fußweg-Routen: Konto, Kosten, Rate Limits, Fallback. | **4** | Phase 6 |
| E-15 | **TTS-Weg.** Gerät (`flutter_tts`) oder Cloud. Cloud heißt laufende Kosten. **Am 02.09.2026 mit Schritt 25 eingelöst, soweit es das Gerät betrifft.** `flutter_tts` ist freigegeben und aufgenommen, der Vertrag `SpeechService` ist anbieterneutral, und der „eine Klick" aus Janeks Vorgabe ist `speechServiceProvider`: eine Cloud-Fassung wird dort eingesetzt und nicht in die Aufrufer eingebaut. **Der zweite Halbsatz der Vorgabe ist unverändert offen und wichtiger geworden:** „soll aber nirgends rumliegen, ist ja schließlich ein api key". Die Quelle hat genau das getan, siehe E-70. Offen bleiben damit die Cloud-Entscheidung selbst (laufende Kosten, Stufe 4) und die Stimmenwahl. | 4 bei Cloud, sonst 3 | Cloud offen, Gerät gebaut |
| E-16 | **Leaderboard-Sichtbarkeit.** `user_city_scores` und `user_trophies` haben `USING (true)` für SELECT. Alle Punktestände und Trophäen sind für jeden lesbar. Zusammenspiel mit dem Schalter „Echten Namen zeigen". **Am 31.08.2026 zur Schliessung beauftragt**, gemeinsam mit E-49. Haengt an E-55: dieselben zwei Tabellen sind nicht nur lesbar, sondern vom Client schreibbar, und eine Antwort nur zur Leseseite lässt die teurere Hälfte stehen. Antwort im Abschnitt „Der zweite Fragenblock an Dairen, 31.08.2026“.  **Am 02.09.2026 beantwortet, damit ist die Leseseite entschieden.** Janek: ohne Anmeldung sieht niemand etwas; mit Anmeldung Rang, Punktestand und **Anzahl** der Städte, keine Städtenamen. Ein Schalter zum Teilen von Städtenamen ist erwogen und **nicht** gebaut: Städtenamen sind ein Bewegungsprofil, und ein Schalter macht das Riskante zur Entscheidung des Nutzers mit einem Standardwert, der für die Mehrheit falsch ist. Dazu die weiter reichende Entscheidung: **es gibt nur einen Username, keinen echten Namen.** Damit verschwindet der Schalter „Echten Namen zeigen“ als Begriff und mit ihm der Grund, `profiles.name` von `profiles.username` zu unterscheiden. Der Neubau macht die Username-Regel schon, nachgeprüft: kein Namensfeld in der Registrierung, `signup_notifier.dart:174` füllt `name` mit dem Username. Umzusetzen bleibt im Backend: `get_leaderboard` verlangt eine Sitzung, die zwei `USING (true)`-Leserechte fallen. Wortlaut im Abschnitt „Janeks Antworten auf den dritten Block“.  **Am 02.09.2026 in einem Punkt zurückgenommen:** die Rangliste bleibt **auch ohne Anmeldung** sichtbar, mit Rang und Punktestand. Auslöser war ein gemessener Nebenbefund des Migrationsauftrags, dass die PWA keine Anmeldeschranke davor hat und der Verlust wie ein Fehler aussähe. Alles andere bleibt: keine Städtenamen, nur ein Username. **Dadurch wird 7b wichtiger, nicht unwichtiger:** eine Liste von Konto-UUIDs ohne jede Hürde ist schlechter als eine hinter einer Anmeldung, `user_id` durch `is_me` zu ersetzen ist damit die eigentliche Behebung.  **Am 02.09.2026 auch für die Städte-Ranglisten entschieden:** sie bleiben offen, ohne Konto. Die Regel lautet damit in ihrer engeren Form **keine Städtenamen außer für die besten zehn je Stadt**, und so gehört sie zitiert. Der verbleibende Personenbezug ist ein Nutzername in einer Stadt-Top-10, also „hat dort gesammelt“: kein Zeitpunkt, kein Ort innerhalb der Stadt, keine Häufigkeit, und nach 7b keine Kennung. | **4** | Phase 7 |
| E-17 | **Creator-Foto.** Storage-Bucket, Policy, Moderation vor `is_approved`.  **Am 03.09.2026 entschieden, und die Antwort trennt zwei Foto-Arten, die vorher zusammen gedacht waren.** Janek: „Fotos im Creator Modus sollen einfach auf Supabase gespeichert werden, die sind schon wertvoll. Fotos die aber während der Jagd im Rahmen von Fotografiere das gemacht werden und dann einfach nur approved werden müssen brauchen aber nicht gespeichert werden." **Creator-Foto:** geht nach Supabase, braucht also den Bucket, den es laut `docs/operations/backend-inventory.md` überhaupt nicht gibt, dazu Moderation und eine Löschregel. Stufe 4 bleibt für die Bucket-Anlage. **Foto-Rätsel der Jagd:** wird **nicht** gespeichert. Kein Bucket, keine Moderation, keine Löschregel, keine Auskunftspflicht. Das Bild entsteht, wird bestätigt und ist weg. **Damit hat die Kamera drei Verwendungen mit drei verschiedenen Folgen**, und nur die dritte verlässt das Gerät: Sucher ohne Aufnahme (Damals/Heute, E-20), Aufnahme, die auf dem Gerät bleibt (Foto-Rätsel), Aufnahme, die hochgeladen wird (Creator). Die Zweckbindung muss alle drei nennen und den Unterschied deutlich machen. **Der Halbsatz „nur approved werden" berührt E-79 und wird hier nicht ausgebaut:** wie ein Foto-Rätsel bewertet wird, gehört zu dem Weg, den Dairen für D-19 vorgesehen hat, und daran entsteht nichts. | 3, Bucket-Anlage 4 | **entschieden 03.09.2026**, Bucket offen |
| E-19 | **Trusted Time.** Der 45-Minuten-Timer für das Session-Ende und die Finale-Punkte ×1.5 rechnen clientseitig. `security.md` §1 verbietet vertrauenswürdige Zeitstempel aus dem Client. **Am 31.08.2026 entschieden: der Server rechnet, keine Ausnahme von `security.md`.** Regel für den Neubau: der Client rechnet keine Zeit, an der eine Belohnung hängt. Die Umsetzung ist eine Backend-Änderung, damit ist das Sitzungsende in Phase 5 bis dahin nicht parität-treu baubar. Antwort im Abschnitt „Der zweite Fragenblock an Dairen, 31.08.2026“. | 3 | Phase 5 |
| E-20 | **Kamera-Permission** für Damals/Heute und Foto-Rätsel, mit Zweckbindung. **Am 03.09.2026 entschieden, und dabei eine Annahme des Eigentümers berichtigt.** Janek nahm an, Damals/Heute brauche gar keine Kamera: „man öffnet die VR Ansicht und dort ist dann in Blickrichtung das Bild eingepflegt … eigentlich braucht es nur Standort und Blickrichtung oder?" **Gemessen ist es anders.** `damals-heute.jsx:19-24` öffnet mit `getUserMedia` die rückseitige Kamera als **Live-Bild**, das historische Foto liegt darüber (`:53-60`), und ein Regler blendet zwischen beiden über (`dhOpacity`). Eine **Blickrichtung kommt darin überhaupt nicht vor**: kein Kompass, kein Lagesensor, keine Verankerung des Fotos an einer Himmelsrichtung. Ohne Kamera ist „Heute" schwarz. **Der Kern der Annahme trifft trotzdem zu, und er ist der wichtige Teil:** es wird **kein Foto aufgenommen**. Die Kamera ist nur Sucher, es entsteht keine Datei, nichts wird gespeichert, nichts verlässt das Gerät. Genau so gehört die Zweckbindung formuliert. **Der Rückfall ist schon in der Quelle gebaut:** bei verweigerter Erlaubnis zeigt sie das historische Foto voll deckend auf Schwarz plus den Hinweis `dh.noCamera` (`:90-93`). Die Funktion bleibt also nutzbar, nur ohne Überblendung. **Was der Eigentümer beschrieben hat, ist ein anderes, größeres Feature:** ein Foto, das an einer Himmelsrichtung hängt. Der Kompass liegt seit Schritt 14 im Repository, das wäre also baubar, ist aber neues Verhalten und keine Parität. Als eigener Wunsch festgehalten, nicht als Teil von Schritt 24.  **Am 03.09.2026 weiter entschieden, und damit fällt die Kamera für diese Ansicht ganz weg.** Janek: „nur wenn es halt cool funktioniert, dass man von genau der position wo man ist in die Vergangenheit blicken kann. das wäre halt nice. man braucht das aktuelle bild ja nicht, weil die realität siet man ja eh." **Der Kopf der Quelldatei begründet, warum die Quelle es anders macht:** „AR-Light … Kein echtes Tracking (Browser), Nutzer richtet das Handy selbst aus." Die Kamera ist dort die Krücke für ein fehlendes Tracking: man sieht im Sucher, wohin man hält, und richtet von Hand aus. **Nativ haben wir das Tracking**, der Kompass liegt seit Schritt 14 im Repository (`flutter_rotation_sensor`, Regel 24). Damit ist die Krücke überflüssig. **Der Zuschnitt für den Neubau:** das historische Foto steht im Vollbild, sobald das Handy in Richtung des Fakts zeigt, und blendet aus, wenn man sich wegdreht. Keine Kamera, keine Erlaubnis, keine Aufnahme. **Die Blickrichtung ist ableitbar und braucht kein neues Datenfeld:** die Daten tragen keine Aufnahmerichtung, wohl aber die Koordinate des Fakts, und die Peilung von der Nutzerposition zu dieser Koordinate ist genau „von hier aus dorthin blicken". Das Foto selbst kommt aus `hint_media`, wie in der Quelle. **Folge für die Zweckbindung:** die Kamera hat nur noch **zwei** Verwendungen statt drei, und Damals/Heute ist keine davon. Übrig bleiben das Foto-Rätsel (bleibt auf dem Gerät) und der Creator (wird hochgeladen), siehe E-17. **Das ist kein Nachbau mehr, sondern ein besseres Feature**, und der Eigentümer hat es ausdrücklich so gewollt. Der Regler zum Überblenden verliert damit seinen Gegenpart; ob es stattdessen ein Ein- und Ausblenden über die Peilungsabweichung gibt, ist eine Gestaltungsfrage beim Bau von Schritt 24. | 3 | **entschieden 03.09.2026** |
| E-23 | **Die Distanzprüfung beim Sammeln ist nicht nur umgehbar, sie ist optional.** Die Policy `create policy "own collected" on public.collected_facts for all using (auth.uid() = user_id)` erlaubt dem Client, direkt in `collected_facts` einzufügen. Damit entfällt `collect_fact_validated` samt der 150-Meter-Prüfung vollständig, und der Trigger `handle_fact_collected` bucht danach Punkte, Stadtwertung und Trophäen. E-07 beschreibt nur, dass die Positionsangabe fälschbar ist; hier braucht man gar keine. | **4** | Phase 2 |
| E-24 | **Coins und Punktestand sind direkt setzbar.** Die Policy `create policy "own profile" on public.profiles for all using (auth.uid() = id)` hat kein `WITH CHECK`. Der Client kann seine eigene Profilzeile aktualisieren, einschließlich `coins` und `score_total`. **Wichtig für die Reihenfolge der Behebung:** wer E-06 behebt, also `increment_coins` absichert, hat damit nichts gewonnen, solange E-24 offen ist. Die Funktion ist dann nur der bequemere von zwei Wegen. | **4** | Phase 2 |
| E-21 | **`start_group_session` ist doppelt definiert**, in `2026-06-04_group_sessions.sql:193` und erneut in `2026-06-05_team_sessions.sql:473`. Welche Version produktiv läuft, hängt an der Ausführungsreihenfolge im SQL-Editor. Backend-Frage, aber der Client hängt daran. | 3, im anderen Repo | Phase 5 |
| E-28 | **Text für `audio.dialog.volumeHint`.** Der Schlüssel wird in `screen-auth.jsx:251` benutzt und existiert **in der PWA nicht**; sie zeigt dem Nutzer wörtlich `🔊 audio.dialog.volumeHint`. Beide Vorlagen beschreiben den Kasten, als hätte er Text. **Die technische Sperre ist seit E-39 weg:** ein handgeschriebener Schlüssel überlebt den Generator jetzt, die Ergänzungs-Map ist der vorgesehene Ort dafür. Offen ist nur noch der Wortlaut, je ein Satz DE und EN. Solange er fehlt, entfällt der Kasten im Neubau weiter, denn erfundener Nutzertext ist keine Lösung. Die bessere Behebung bleibt ein Schlüssel in der PWA; dann räumt die Gegenprüfung des Generators den lokalen Eintrag von selbst wieder ab.<br><br>**Vorschlag, am 28.08.2026 hergeleitet, nicht freigegeben:** DE „Dreh die Lautstärke vorher auf. Der Guide spricht laut los, sobald du in der Nähe einer Sehenswürdigkeit bist.", EN „Turn your volume up first. The guide speaks out loud when you approach a landmark." Bewusst ohne Stummschalter-Hinweis: das ist ein iOS-Begriff und steuert auf keiner der beiden Plattformen die Medienlautstärke, ein Hinweis darauf wäre für die halbe Zielgruppe falsch. Das 🔊-Symbol rendert die PWA außerhalb des Strings, gehört also nicht in den Wert. | 2 | vor Auslieferung |
| E-29 | **DM Sans Kursiv und 700 fehlen als Asset.** Das Goethe-Zitat auf dem Startbildschirm ist kursiv, das letzte Wort fett. `assets/fonts/` hat nur 400, 500 und 600, alle aufrecht. Die PWA hat dasselbe Loch (`styles.css:3` lädt weder Italic noch 700) und lässt den Browser synthetisieren; Flutter tut das für Asset-Schriften nicht. `fontStyle: italic` und `w700` stehen im Code, damit die Absicht stimmt, sobald die Dateien da sind. | 2 | vor Auslieferung |
| E-30 | **`reference-features/settings.md` widerspricht `dependency-rules.md`.** `settings.md:19-27` zeigt einen Notifier in `presentation/notifiers/` neben einem `data/settings_store.dart`, Zeile 33-38 sagt „persists through `SettingsStore`", Zeile 42-44 begründet ausdrücklich, dass es **keine** Domänenschicht gibt. Es gibt keine Verdrahtung, die das erfüllt: den direkten Import meldet `tool/check_architecture.dart` als Regel 17, und ohne Domänenschicht gibt es keinen Ort für den Vertrag. Der gebaute Code weicht deshalb ab und legt den Vertrag nach `lib/features/settings/domain/audio_mode_store.dart`. Zu entscheiden: `settings.md` korrigieren, oder die Ausnahme im Abschnitt „Exceptions" der `dependency-rules.md` schriftlich fassen. | 3 | vor dem Ausbau von `features/settings` |
| E-34 | **Passwort-Reset ist nicht angeboten.** `supabase_flutter 2.17.2` fährt standardmäßig `AuthFlowType.pkce`, und `resetPasswordForEmail` legt den Code-Verifier **auf dem Gerät** ab. Ohne `redirectTo` ginge der Link an die Site-URL, also in die PWA, die den Verifier nicht hat: der Tausch scheitert. Eine Mail zu schicken, deren Link niemand einlösen kann, ist schlechter als kein Angebot. Der Nutzer sieht deshalb kein „Vergessen?" über dem Passwortfeld, Zurücksetzen läuft über die PWA. Die Behebung braucht ein Deep-Link-Ziel und damit eine **neue öffentliche Vertragsfläche**. | 3 | vor Auslieferung |
| E-37 | **Das Launcher-Symbol ist noch das Flutter-Logo.** Android 12 und neuer zeichnet `@mipmap/ic_launcher` über die SplashScreen-API mitten in den nativen Startbildschirm. Der Hintergrund ist seit dem 27.08.2026 richtig (`#FF0F0D0A`), das Symbol nicht. Braucht das FACT-Symbol in allen Dichten, plus eine Entscheidung, ob der native Startbildschirm es überhaupt zeigen soll. | 2 | vor Auslieferung |
| E-41 | **Drei Rätseltypen rendern eine leere Auswahl mit totem Antwortknopf.** `puzzle-sheet.jsx:255-257` und `:268-269` schicken `klang-sinnes-check`, `verstecktes-detail` und `zeitreise` auf `PszMcq`. Diese Zweige sind aber **nur mit leerer Optionenliste erreichbar**, weil `:247` alles mit Optionen vorher abfängt. `PszMcq` erzeugt dann null Antwortknöpfe (`:353-358`), `pick` bleibt `null`, `canSubmit` (`:344`) ist dauerhaft falsch, und das Rätsel ist nur über „Überspringen (0 Punkte)" (`:230-236`) verlassbar. Wie viele Datensätze das trifft, ist **nicht gezählt**: die Markdown-Quellen in `05_Content/facts/` tragen eine andere Typkodierung (`T2`, `T3`, `T9`) als die Datenbank, es braucht die Live-Daten. Zu entscheiden ist, welche Form ein solches Rätsel im Neubau bekommt. Der Zustand ist an `ChoicePuzzle.choices` ablesbar. | 3, verwandt mit E-08 | Phase 4, Schritt 28 |
| E-42 | **Der 150-Meter-Radius der Foto-Rätsel wirkt in der PWA nie.** `screen-map.jsx:3915` übergibt die Nutzerposition als `userPos`, `puzzle-sheet.jsx:50` erwartet sie als `userPosition`. Folge in `PszPhoto`: `:373` liefert immer `null`, `:374` setzt `inRange = true`, und die Näherungsprüfung `:378` läuft nie. `foto-beweis` und `perspektiven` sind damit von überall mit einem beliebigen Foto lösbar, obwohl `gpsRadius` (`:372`) in den Daten durchgehend auf 150 steht. Dieselbe Klasse wie E-08: ein Defekt der Quelle, der wie Parität aussieht, und wie E-07 einer, der eine Ortsprüfung aushebelt. **Ändert sichtbares Verhalten, geht deshalb an Janek.** | 3, verwandt mit E-07 | Phase 4, Schritt 28 |
| E-44 | **Der Faktor 1,5 am letzten Stopp wird angezeigt, aber nicht gutgeschrieben, und er steht in einem Bildschirm, den der Neubau nicht nachbaut.** `screen-challenge.jsx:2479` übergibt dem Nächster-Fakt-Abzeichen `isLast ? Math.round(diff.points * 1.5) : diff.points`. Die tatsächlich vergebenen Punkte rechnet `handleChallengeComplete` (`:2295-2299`), und dort kommt der Faktor nicht vor. **Am 31.08.2026 nachgemessen, und die Zuordnung war falsch:** beide Zeilen liegen in `SnjdActiveView` (`:2158`), also im **alten** Jagd-Ablauf. Der neue Ablauf, den die Schritte 36 und 37 nachgebaut haben, kennt den Faktor überhaupt nicht: `1.5` kommt in `screen-map.jsx` kein einziges Mal als Rechenfaktor vor, in `puzzle-sheet.jsx` nur als Zeilenhöhe und Rahmenstärke, und im Jagd-Reduzierer in `app.jsx` gar nicht. **Der Neubau erbt diesen Widerspruch also nicht.** Er wird erst wieder wichtig, wenn jemand die Altansicht nachbaut, und dafür gibt es keinen Schritt. Sichtbares Verhalten in der laufenden PWA, kein offener Punkt des Neubaus. | 3 | PWA, im Neubau nicht geerbt |
| E-47 | **Drei Bedienelemente im Challenge-Reiter tun bis Schritt 35 nichts.** Seit Schritt 33 zeigt der Reiter den Assistenten. Wer ihn zu Ende bedient, drückt einen vollflächigen roten Knopf „Starten", sieht die Drück-Animation und danach passiert nichts, weil der Startpunkt-Picker fehlt. Dasselbe gilt für die Kachel „Gruppe" und für „Mit Code beitreten", deren Formulare Sitzungen über Supabase anlegen müssten, die es im Neubau nicht gibt. **Eine Sackgasse ist es nicht**, der Zurück-Knopf und die Tab-Leiste bleiben erreichbar, gemessen im Widget-Test. Aber es ist derselbe Zustand, den E-33 beim Kästchen „Angemeldet bleiben" beanstandet, und der Bau begründet an anderer Stelle ausdrücklich, warum die Zufallskarte **nicht** antippbar ist („ein Tipp, der nichts ändert, ist ein Bedienelement, das nichts tut"). Die Ungleichbehandlung ist bewusst, weil eine erfundene Navigation schlechter wäre als keine, aber sie gehört gewusst. Löst sich mit den Schritten 35 und 40 von selbst auf. | 2 | Schritt 35 |
| E-48 | **Wohin zeigt der Tutorial-Pfeil, wenn kein Ballon in der Nähe ist?** Die Quelle verwirft beim Suchen alles unter 30 mal 30 Pixel, und ein ruhender Ballon ist selbst nur 26 breit; sie zeigt also nur dann auf einen echten Ballon, wenn der Nutzer nah genug steht, sonst auf ein festes Rechteck in der unteren Bildmitte. Der Neubau misst statt des Kopfes die Zeichenfläche samt Schattenrand und wählt deshalb ab Zoom 14,6 auch ferne Ballons. **Parität** hieße, den Kopf zu messen; **Abweichung** hieße, es so zu lassen, und der Pfeil fände fast immer einen echten Ballon, was möglicherweise besser aussieht. Zu entscheiden ist auch, ob die Zoomsperre des Ankers auf `factAnimationRunsAt` verschärft wird: das schnitte den Löwenanteil der Plattformkanal-Aufrufe weg und schlösse nebenbei die Gruppierungslücke unter Zoom 15, um den Preis, dass unter Zoom 16 das Ersatzrechteck steht. **Die tragende Kette ist hergeleitet und nicht am Browser gemessen**, siehe „Der `balloon`-Anker". | 2 | vor Auslieferung |
| E-49 | **Zwei verschiedene Wahrheiten darüber, ob eine Trophäe verdient ist.** Der Profil-Bildschirm liest den Freischaltstand vom Server (`user_trophies`) und färbt danach. Das Reiseregal rechnet ihn **clientseitig neu**: `wltDeriveTrophies` (`screen-wallet.jsx:114-128`) zählt die gesammelten Fakten je Kategorie und setzt `earned` auf `counts[t.cat] >= t.threshold`. Beide können auseinanderlaufen, und beide zeigen dieselben 36 Definitionen. **Zusätzlich ist die Client-Rechnung unvollständig:** nur die Kategorie-Trophäen tragen ein `threshold`; die Stadt-, Rang- und Geheim-Trophäen haben keins, und `>= undefined` ist in JavaScript immer falsch. Im Reiseregal sind sie damit **dauerhaft** unverdient, egal was der Server sagt. Zu entscheiden ist, welche Quelle im Neubau gilt, bevor Schritt 45 gebaut wird; die Trophäenliste aus Schritt 49 nimmt heute den Stand als Parameter entgegen und legt sich nicht fest. Berührt E-16, weil `user_trophies` für jeden lesbar ist. **Am 31.08.2026 entschieden: der Server ist die einzige Wahrheit.** Dazu zwei Aufträge, die nicht auf der Liste standen: die defekte Client-Ableitung wird nicht portiert, und E-16 wird mitgeschlossen. Antwort im Abschnitt „Der zweite Fragenblock an Dairen, 31.08.2026“. | 3 | vor Schritt 45 |
| E-50 | **Gekaufte Hinweise gehen beim Neustart verloren, die Schuld dafür nicht.** `unlockedHints` ist Komponentenzustand (`screen-map.jsx:1014`) und wird nie gespeichert; `stop.hintCostSpent` überlebt dagegen (`app.jsx:927-935`), und `:908-909` zieht genau diesen Betrag vom Stopp-Lohn ab (`netPoints = max(0, pointsAwarded - hintCost)`). Nach einem Neustart sieht der Nutzer die Hinweise wieder verschlossen, **zahlt erneut**, und der erste Kauf wird weiterhin abgezogen. Derselbe Commit, der die Wiederherstellung eingeführt hat, hat diese Hälfte vergessen. Das ist ein Defekt der Quelle und **keine Paritätsvorlage**: im Neubau gehört entweder beides gespeichert oder keins. **Im Neubau am 31.08.2026 gelöst, und zwar in die Richtung, die der Eigentümer entschieden hat:** `ActiveHunt` speichert die **Indizes** der freigeschalteten Hinweise, `payloadVersion` steht auf 2. Damit überleben die Hinweise selbst den Neustart, nicht nur die Schuld dafür. Der Defekt der Quelle bleibt im anderen Repository und ist **keine** Paritätsvorlage. | 3 | vor Schritt 37 |
| E-51 | **Die gespeicherte Münzsumme kann nicht sagen, welche Hinweise gekauft waren.** `hintCostSpent` ist eine Summe, und `HINT_COSTS = [0, 20, 30]` (`screen-map.jsx:1031`) ist nicht eindeutig umkehrbar: die Summen 20 und 30 bedeuten beide „ein Hinweis“. Die *Anzahl* ist heute zufällig noch ableitbar, die *Identität* nicht, und ab einem vierten Kostenwert wäre auch die Anzahl mehrdeutig. Wer nach einem Neustart dieselben Hinweise offen zeigen will, braucht die Indizes und nicht die Summe. Hängt an E-50, ist aber der allgemeinere Fund. **Im Neubau am 31.08.2026 gegenstandslos:** gespeichert werden die Indizes und nicht die Summe. Anzahl und ausgegebene Münzen folgen daraus, umgekehrt nicht, und ein vierter Kostenwert ändert daran nichts mehr. | 2 | vor Schritt 37 |
| E-52 | **Nicht nur `increment_coins`: drei Funktionen nehmen die Nutzerkennung als Parameter, und alle sind ohne Anmeldung erreichbar.** `unlock_trophy(p_user_id, p_trophy_key)` und `collect_fact_validated(p_user_id, …)` prüfen `auth.uid()` genauso wenig wie `increment_coins`. Dazu stehen im gesamten Backend **fünf** `GRANT`/`REVOKE`-Zeilen, alle fünf für `ai_consume` und `ai_refund`; für jede andere Funktion gilt der PostgreSQL-Standard `EXECUTE` an `PUBLIC`, und `PUBLIC` schließt `anon` ein. `get_leaderboard` gibt die Kennungen mit aus und ist ebenfalls offen. Die Kette lautet: ohne Konto Kennungen abholen, ohne Konto darauf schreiben. Schärft E-06 und ändert nicht die Migration, sondern die Aufgabenstellung. Beleg: `docs/operations/backend-inventory.md`. | **4** | mit E-06 |
| E-53 | **Nutzer-Fakten können sich selbst freigeben.** Die INSERT-Policy auf `facts` prüft `created_by` und `is_user_created`, aber **nicht** `is_approved`. Dass `api.jsx:167` `false` setzt, ist Höflichkeit des Clients und keine Regel des Servers. Wer die Anfrage selbst formuliert, veröffentlicht unmoderierten Text für alle Nutzer, in einer App, deren Inhalt das Produkt ist; der Trigger `on_user_fact_created` legt die Autoren-Trophäen gleich mit an. | **4** | vor Schritt 44 |
| E-54 | **Coins sind über Gruppensitzungen unbegrenzt farmbar.** `collect_group_fact` bucht 50 Coins, die Sperre wirkt **pro Sitzung**. **Am 02.09.2026 richtiggestellt:** das `UNIQUE (session_id, fact_id)` ist am 05.06.2026 gedroppt und durch zwei partielle Indizes ersetzt worden (`2026-06-05_team_sessions.sql:54-67`); am Befund ändert das nichts, im Team-Modus ist es eine Sperre weniger. **Und die naheliegende Behebung ist keine Änderung eines Indexbereichs:** `group_collects` hat keine Spalte `user_id`, die Gutschrift geht an alle Teilnehmer, „einmal je Nutzer und Fakt“ verlangt also ein anderes Datenmodell. Sitzungen legt der Client an und bestimmt dabei `p_fact_ids`, im Team-Modus zusätzlich den Treffpunkt, an dem `tag_endpoint` weitere 100 gibt. An einem Fakt stehen und die Schleife wiederholen ergibt rund 150 Coins je Durchlauf, ohne einen Schritt zu gehen. `collected_facts` bleibt sauber (`on conflict do nothing`), betroffen ist nur die Währung. Folge für die Ökonomie: solange Betrag und Anlass im Client bestimmbar sind, darf für Coins nichts zu haben sein, was Geld wert ist.  **Am 02.09.2026 zur Regel entschieden, und die Regel verlangt eine neue Tabelle.** Janek: je Nutzer und Fakt gibt es **zwei** Belohnungsanlässe, Entdecken und Finden, und **jeder genau einmal für immer**. Eine neue Jagd mit demselben Fakt gibt nichts mehr; in Gruppen bekommt jeder Teilnehmer den Finde-Anlass, unabhängig von früherem Entdecken, und auch dort nur einmal. **Mit dem heutigen Backend ist das prinzipiell nicht ausdrückbar**, weil die Sperre ein Index auf `group_collects` ist und dieser Tabelle sowohl der Nutzer als auch der Anlass fehlt. Damit ist entschieden, was Abschnitt 9 der Fix-Datei als nächsten Schritt vorgeschlagen hatte: ein `coin_ledger(user_id, fact_id, reason, delta, created_at)` mit `UNIQUE (user_id, fact_id, reason)`. Dann ist die Regel die Tabelle und keine Prüfung, die jemand vergessen kann, und die Coins bekommen die Historie, die `security.md` ohnehin verlangt. Eine neue Tabelle ist Stufe 3 und geht an Dairen. | **4** | Phase 5 |
| E-55 | **Rangliste und Trophäen sind vom Client direkt schreibbar.** `user_city_scores` und `user_trophies` tragen `FOR ALL USING (auth.uid() = user_id)` ohne `WITH CHECK`; ohne `WITH CHECK` gilt der `USING`-Ausdruck auch für neue Zeilen. Dieselbe Lücke wie E-24 auf `profiles`, nur auf den beiden Tabellen, die ausdrücklich für den Wettbewerb da sind, und `get_leaderboard` liest im Modus „alltime, Stadt“ direkt aus `user_city_scores`. E-16 beschreibt an denselben Tabellen die Leseseite; das hier ist die teurere Hälfte. | **4** | mit E-24 |
| E-56 | **Drei Stadtschlüssel-Normalisierungen nebeneinander, und Rom fällt durch alle.** `lower(city)` im Trigger und in beiden Ranglisten-Funktionen, `_slugify(city)` in `_team_generate_orders`, eine feste Liste in `_city_default_meeting`. Für München geht es gut, weil jede Funktion von genau einer Stelle gerufen wird: Glück, keine Konstruktion. Für Rom bildet der Trigger-Rückfall `nr LIKE 'ROM%'` auf `Rom` ab, der Backfill vom 07.06. dasselbe Präfix auf `Rome`, und das Frontend schickt `rom`. **Zusatzverdacht, unbestätigt:** `migrate_nr_codes.py:24-31` vergibt Präfixe nach Breitengrad mit `lat > 48.5 → PAU`; Regensburg, Nürnberg und Weimar liegen darüber. Wenn das je über die ganze Tabelle lief, sind es falsche Stammdaten und kein Anzeigefehler. Konkretisiert E-11. | 3 | vor Schritt 45 |
| E-57 | **Der Team-Ausgleich kann nicht wirken.** `_team_generate_orders` vergleicht die Wegstrecken über `sum(...) where id = any(v_a)` gegen `any(v_b)`; `v_a` und `v_b` sind Permutationen **derselben Menge**, also ist die Differenz immer 0, die Schwelle `<= 0.20` immer erfüllt und der dreifache Resampling-Apparat unerreichbar. Beide Teams laufen denselben Stationssatz in anderer Reihenfolge, und das ist laut Index-Kommentar gewollt; dann ist offen, was die Teams überhaupt unterscheiden soll. Dazu eine wirkungslose Winkelnormalisierung, `abs(((x-y)+pi())-pi())` kürzt sich zu `abs(x-y)`. Dieselbe Bauart wie die dreistufige Auswahl aus Schritt 33: eine Vorkehrung, die ihr Ergebnis nicht ändern kann.  **Am 02.09.2026 beantwortet, und die Antwort dreht den Befund.** Janek: dieselben Stationen für beide Teams, in **unterschiedlicher Richtung**, mit **demselben letzten Fakt**; wer dort zuerst ankommt gewinnt, aber nur bei mehr oder gleich vielen Coins. **Der Ausgleich ist damit nicht kaputt, sondern gegenstandslos**: gleich lange Wege sind gewollt und folgen aus gleichen Stationen, entschieden wird über Zeit und Coins. Er kann weg. **Neuer Befund an derselben Stelle:** die Regel „gleicher letzter Fakt“ gibt es im Code nicht. Nachgesehen: `v_b` ist im ersten Zweig `array_agg(id order by ord desc)`, also die Umkehrung von `v_a`, damit ist die letzte Station von B die **erste** von A; der zweite Zweig sortiert noch anders. Nötig ist eine als Finale festgelegte Station, die für beide die letzte ist, und nur die Stationen davor umgekehrt. **Offen bleibt eine kleine Frage mit großer Wirkung:** gegen wen und wann werden die Coins verglichen, und was gilt, wenn das schnellere Team weniger hat. Im vierten Fragenblock.  **Am 03.09.2026 entschieden.** Janek: „man startet als große gruppe trennt sich dann aber und kommt am ende wieder zusammen. Man soll aber nicht die selben Sachen gleichzeitig ansteuern … also beide Starten bei Station 01 und Enden bei Station 09. dazwischen ist Zufall, aber natürlich so, dass beide eine ähnliche Distanz laufen müssen insgesamt … sie sollen sich nicht begegnen (oder möglichst nicht begegnen) aber am Ende haben sie das gleiche Ziel." **Die Vorgabe erklärt gleichzeitig, warum der Ausgleich der Quelle nicht wirken kann.** `_team_generate_orders` gibt beiden Teams **dieselbe** Menge Stationen in anderer Reihenfolge; dann ist die Streckendifferenz von vorn herein null, und die Teams begegnen sich zwangsläufig ständig. „Sie sollen sich nicht begegnen" ist mit einer gemeinsamen Menge nicht erfüllbar. **Daraus folgt der Zuschnitt, und der ist eine Änderung am Datenmodell und nicht an einer Schwelle:** erste Station gemeinsam, letzte Station gemeinsam, und die Stationen dazwischen werden **aufgeteilt**, jedes Team bekommt seine eigenen. Erst dadurch entstehen überhaupt zwei verschiedene Wegstrecken, und erst dadurch bekommt der Ausgleich etwas zu tun. Die Winkelnormalisierung, die sich zu `abs(x-y)` kürzt, bleibt ein eigener Fehler daneben.  **Nachtrag 03.09.2026, siehe unten: die Folgerung „Mitte aufteilen" ist zurückgenommen.** | 2 | **entschieden 03.09.2026** |
| E-58 | **Der Admin ist eine statische Seite mit dem `service_role`-Schlüssel im Browser.** `02_Frontend/admin/index.html` nimmt den Generalschlüssel entgegen, legt ihn in `localStorage` (`fact_admin_service_key`) und spricht damit direkt gegen Supabase; er umgeht **jede** RLS-Policy. Kein Admin-Server, keine Rollenprüfung, kein Protokoll darüber, wer wann was freigegeben hat. Dieselbe Bauart in der Pipeline: 11 Skripte lesen `service_role_key` aus `import_config.json`, gitignoriert, aber im Klartext in einem OneDrive-Ordner. Das ist kein Fehler in einer Zeile, sondern der Teil, der bei einem Backend-Neubau nicht mitgenommen werden kann: ohne Antwort hierauf ist der Neubau nach einem Tag wieder am Ausgangspunkt, weil jemand Fakten freigeben können muss. | **4** | vor dem Backend-Neubau |
| E-59 | **Welchen Bezugsrahmen hat die Kompass-Richtung, magnetisch Nord oder wahres Nord?** Der Neubau setzt seit Schritt 14 ausdrücklich **magnetisch** Nord, weil der Android-Pfad der Quelle `deviceorientationabsolute` liest und das magnetometerbasiert ist. **Offen ist der iOS-Pfad:** `webkitCompassHeading` leitet sich aus `CLHeading` ab, und dort gibt es `trueHeading` **und** `magneticHeading`. Nimmt die Quelle dort das wahre Nord, sind ihre beiden Zweige nicht deckungsgleich, und der Unterschied ist die örtliche Missweisung, in Mitteleuropa ungefähr 2 bis 5 Grad. Das ist **mehr** als die Totzone von 1,5 Grad, also sichtbar, und es hiesse, dass die Karte auf iOS und Android unterschiedlich zeigt. Zu klären an einem iOS-Gerät oder an Apples Dokumentation; der Neubau kann beide Rahmen, die Umstellung ist eine Zeile im Adapter. Belege unter „Schritt 14, die Wahl des Sensorpakets". | 2 | vor Auslieferung |
| E-60 | **Die gestuften Hinweise der Jagd beschreiben die Station nach der aktuellen, nicht die aktuelle.** Gemessen und nicht vermutet, siehe „Ein Fund beim Zuschnitt von Schritt 36". Der Generator legt an Stopp `i` das Hinweis-Trio des Fakts von Stopp `i+1` ab (`hunt-generator.jsx:319-338`), und die Pille liest an der aktuellen Station genau dieses Feld (`screen-map.jsx:1035-1043`). Weil `currentStopIdx` beim Lösen sofort weiterspringt, sieht der Spieler nie einen Hinweis auf den Ort, den er gerade sucht. Zwei Lesarten: **Absicht** (der erste Hinweis heißt im Kommentar „atmospheric teaser", also eine Vorschau auf den nächsten Ort) oder **Defekt** (dann zahlt man 20 und 30 Münzen für Hinweise auf einen Ort, den man noch nicht sucht). Zu entscheiden ist, welche gilt; der Neubau kann beide, der Unterschied ist ein Index. **Und die letzte Station hat gar keine Hinweise**, denn dort setzt der Generator `nextHints = null`. | 2 | erledigt mit P21: die PWA vom Oktober beschreibt die aktuelle Station, die App auch |
| E-61 | **Die Beschriftungen der Jagd-Pille gibt es nur auf Deutsch, und das ist Parität.** Geprüft: die Quelle hält „Station {n} / {total}", „Tipps", „Tipp freischalten (−20 🪙 vom Fakt-Lohn)", „Schließen" und den Rückfallsatz „Schau dich in der Umgebung aufmerksam um." als **hartcodiertes Deutsch** in `screen-map.jsx`, ohne einen einzigen i18n-Schlüssel. Englischsprachige Nutzer sehen dort also Deutsch. Der Neubau trägt sie über die Ergänzungs-Map aus E-39 ein, **nur auf Deutsch**, und der Rückfall auf die Fallback-Sprache erzeugt genau dasselbe Verhalten. **Erfundener englischer Nutzertext wäre die schlechtere Lösung**, dieselbe Linie wie bei E-28. Zu entscheiden ist, ob die Pille englische Texte bekommen soll; dann sind es fünf bis sechs Sätze, und die bessere Behebung wäre ein Schlüssel in der PWA, weil die Gegenprüfung des Generators den lokalen Eintrag dann von selbst wieder abräumt. Verwandt mit E-08, wo dieselbe Sorglosigkeit ein Rätsel auf Englisch unlösbar macht.  **Am 02.09.2026 aufgehoben, und zwar grundsätzlich.** Janek: „englischsprachige Nutzer sollen natürlich nur englisch sehen“ und „klar besser als die Quelle machen“. Hartcodiertes Deutsch ohne i18n-Schlüssel ist damit ein **Defekt der Quelle** und keine Paritätsvorlage. Folge, und sie ist Arbeit: alle Ergänzungs-Schlüssel, die heute in der englischen Karte einen deutschen Wert tragen, brauchen echtes Englisch. Betroffen sind die Blöcke `challenge.huntPill.*`, `challenge.huntPause.*` und `challenge.huntResult.*`, dazu jeder frühere Eintrag mit derselben Begründung. Der Grundsatz steht jetzt in `CLAUDE.md` unter „The PWA is a reference, not a gold standard“. | 2 | vor Auslieferung |
| E-62 | **Der Pause- und der Ergebnisbildschirm der Jagd zeigen keine Zeit, sondern den Platzhalter `—`.** Die Quelle rechnet dort `Date.now() - hunt.startedAt` (`screen-challenge.jsx:2807-2808` und `:2954`) und lässt dafür einen Sekundentakt laufen. `HuntRun` trägt bewusst keine Zeitstempel, und der gespeicherte Vertrag `ActiveHunt` auch nicht: E-19 ist mit „der Server rechnet“ entschieden, und Dairens Satz dazu lautet „der baubare Teil ist alles, was den Ablauf anzeigt“. Angezeigt wird hier nichts, was der Client kennt, also steht der Platzhalter da, den die Quelle selbst für fehlende Werte benutzt (`:2828`). **Die Kachel und die Zeile bleiben stehen**, damit das Layout stimmt und der Tag, an dem ein Startzeitstempel vom Server kommt, eine Zeile kostet und keinen Umbau. Kein Sicherheitsbefund, sondern eine sichtbare Lücke mit bekannter Ursache und bekannter Behebung. | 2 | Schritt 39, Behebung mit dem Backend-Auftrag |
| E-63 | **Der Beitritts-Dialog der Gruppe zeigt seinen eigenen Schlüsselnamen als Überschrift, und der dafür geschriebene Rückfall kann nie greifen.** Am 31.08.2026 gemessen, nicht vermutet. `screen-challenge.jsx:2025` schreibt `t('group.join.title', lang) \|\| 'Session-Code eingeben'`. Den Schlüssel `group.join.title` gibt es in `translations.jsx` nicht, weder deutsch noch englisch; seine Geschwister `group.join.cta`, `.invalidCode` und `.submit` gibt es alle drei. **Der Rückfall ist toter Code:** `window.t` (`translations.jsx:1600-1605`) gibt bei fehlendem Schlüssel den **Schlüssel selbst** zurück, und der ist wahrheitswertig, also feuert `\|\|` nie. Auf dem Bildschirm steht damit in beiden Sprachen die Zeichenkette `group.join.title`. Dieselbe Fehlerklasse wie E-28, gefunden mit derselben Messung, die auch die Prüfung im i18n-Generator begründet. Für den Neubau heißt das: Schritt 40 erfindet hier eine Überschrift oder übernimmt den hartcodierten deutschen Satz, den der Autor gemeint hat, und beides gehört entschieden statt stillschweigend gewählt.  **Am 02.09.2026 entschieden:** „Session-Code eingeben“ und „Enter session code“. Der Schlüssel kommt bewusst **noch nicht** in die Ergänzung: er ist eine Lücke der PWA, und genau die verfolgt `_knownMissingSourceKeys`. Trüge unsere Ergänzung ihn, schwiege die Quellprüfung über eine offene PWA-Lücke, ohne dass unsere App den Text zeigt; der Beitritts-Dialog ist Schritt 40. Der Schlüssel entsteht mit dem Bildschirm. **Nachtrag P37:** `group.join.title` fiel von `_knownMissingSourceKeys`, weil die Veraltungsmeldung der Prüfung ihn meldete (die PWA führt den Schlüssel inzwischen oder ruft ihn nicht mehr auf). Die Liste ist seitdem leer (aus einem Kommentar in `tool/generate_i18n.dart` übernommen, P25). | 2 | Schritt 40 |
| E-64 | **Dieses Repository ist öffentlich, und es enthält das geprüfte Verzeichnis der Backend-Lücken zusammen mit der Projekt-URL der laufenden Instanz.** Am 31.08.2026 festgestellt, nicht vermutet: `gh repo view` meldet für `Daigon2/flutter-fact` die Sichtbarkeit `PUBLIC`, und `docs/operations/backend-inventory.md` nennt die Projekt-URL. Das Register in dieser Datei führt E-06, E-07, E-23, E-24, E-54 und E-58 mit Tabellen-, Policy- und Funktionsnamen. Der Schlüssel selbst liegt **nicht** im Repository, `SupabaseConfig` liest ihn über `String.fromEnvironment`; der öffentliche Schlüssel der PWA ist aber ohnehin aus jedem Browser zu holen, er ist dafür gedacht. **Damit steht öffentlich, welche Tür offen ist und wo sie sitzt.** **Zwei Dinge sind zu trennen.** Erstens: die Sichtbarkeit umzustellen behebt nichts rückwirkend, was einmal öffentlich war, kann kopiert und indiziert sein. Zweitens: die eigentliche Behebung ist ohnehin, die Lücken zu schließen, und die sind laut Backend-Bestandsaufnahme überwiegend wenige Zeilen SQL. Die Sichtbarkeit zu ändern verringert nur, was ab jetzt dazukommt. **Beides ist eine Entscheidung des Eigentümers und wurde von hier aus nicht getroffen.** | **4** | sofort |
| E-65 | **Die Persistenz der laufenden Jagd wird nirgends gelesen, und die Produktvorgabe aus ADR-007 ist damit an keiner Stelle eingelöst.** Am 02.09.2026 von einer unabhängigen Prüfung gefunden und nachgezählt: `activeHuntProvider` hat in `lib/` **keinen einzigen Verbraucher**. `HuntPill` liest seit Schritt 37 direkt `huntRunProvider` (`hunt_pill.dart:136`), weil sie Stationen, Hinweise und Punkte braucht, die ein `ActiveHunt` nicht trägt. Der Schreibweg funktioniert, der Leseweg hat keinen Abnehmer. **Folge:** eine Jagd, die einen App-Neustart überlebt, ist weder auf der Karte noch im Challenge-Reiter sichtbar, und `bootstrap.dart:180-183` zitiert genau diesen Fall als das, was ADR-007 ausschließt. **Zweite Folge, kleiner aber unsauber:** der Eintrag `fact_active_challenge` lässt sich dann auch nicht mehr löschen, weil `HuntRunNotifier.end()` bei `state == null` sofort zurückkehrt; er wird erst von der nächsten Jagd überschrieben. **Zur Wahl stehen zwei Wege.** (a) Die Pille bekommt eine abgespeckte Lesart aus `ActiveHunt`: Stationszähler, Titel und Entfernung stehen dort alle, Hinweise und Punkte nicht. Das löst die Vorgabe ein, ohne den Plan zu speichern. (b) Der Start räumt einen nicht fortsetzbaren Eintrag auf und die Vorgabe wird als unerfüllbar zurückgegeben, dann gehört ADR-007 geändert. **Die Wahl ist nicht von hier aus getroffen worden.** Der Fund ist kein Codefehler dieser Nacht, sondern eine Lücke aus Schritt 37, die eine falsche Behauptung in vier Dokumentstellen als erledigt aussehen ließ; die Behauptung ist berichtigt.  **Am 02.09.2026 entschieden, und die Entscheidung geht weiter als beide vorgelegten Wege.** Janek: „man sollte sowohl sehen was da ist und auch weitermachen können. also sollte es so sein, als hätte man nie aufgehört.“ Damit fällt (b) weg, und (a) reicht nicht: eine sichtbare, aber nicht fortsetzbare Jagd ist ausdrücklich nicht die Antwort. Verlangt ist die **vollständige Wiederherstellung**, also auch der `HuntPlan` mit Fakt und Rätsel je Station. Genau den schließt ADR-007 heute bewusst von der Nutzlast aus. **Das ist jetzt eine Architekturfrage an Dairen**, samt Folge-ADR, siehe den Fragenblock. **Behoben mit P21b am 18.12.2026, ohne Folge-ADR:** Nutzlast Fassung 3 trägt je Station Fakt- und Rätsel-Kennung, Ausgang, Coins und aufgedeckte Weg-Hinweise, dazu Beginn und Ende. Den Plan baut `HuntRunNotifier` beim Start aus `allFactsProvider` neu; fehlt ein Fakt, seine Koordinate oder das Rätsel, wird die Jagd verworfen und der Speicher geleert. Der Speichervertrag ist unverändert, deshalb reicht ein Nachtrag zu ADR-007. Die zweite Folge ist mit behoben: `end()` leert auch ohne laufende Jagd einen Rest im Speicher. Nach dem Neustart erscheint „Schnitzeljagd fortgesetzt“ mit der Station. Einzelheiten in `docs/rebuild/p21b-fortsetzen.md`. | 3 | behoben (P21b) |
| E-66 | **Ein Fakt ohne zuordenbare Stadt zählt als eigene Stadt, und damit sind zwei Trophäen zu früh zu haben.** Am 02.09.2026 gemessen. `handle_fact_collected` (`supabase-schema.sql:240-250`) bildet einen Fakt, dessen Stadt sich weder aus `facts.city` noch aus dem `nr`-Präfix ergibt, auf den Schlüssel `'unknown'` ab. Zwei Zeilen später zählt `select count(distinct city_key) ... where score > 0` (`:287-288`) genau diesen Schlüssel mit. **Folge:** `weltenbummler` (drei Städte) ist mit zwei echten Städten plus einem nicht zuordenbaren Fakt erreichbar, `grand_tour` (vier) mit drei. Dazu kommt eine Trophäe `unknown_first`, die in `wallet-colors.jsx` keinen Namen hat. **Dritte Folge derselben Wurzel** wie E-11 und E-56: die Stadt wird aus einem Präfix geraten, statt gepflegt zu sein. Die Behebung berührt eine Spielregel und bereits vergebene Trophäen, ist also keine reine Migration. Aufgefallen beim Zählen der Städte für E-16; die Anzahl dort schließt `'unknown'` bewusst aus und wird der Trophäenschwelle deshalb absichtlich widersprechen. | 3 | vor Schritt 45 |
| E-67 | **Dieselbe 150 wird an drei Stellen unterschiedlich verglichen, zweimal ausschliessend und einmal einschliessend.** Am 02.09.2026 beim Ausmessen von Schritt 20 gefunden. `dist < COIN_RADIUS` bei der Münz-Animation (`screen-map.jsx:2249`, die Konstante heisst dort ausdrücklich „in-range threshold“), `distM < 150` am Nächster-Fakt-Knopf (`:3775`, `:3781`), aber `dist <= 150` beim Tipp auf einen Ballon (`:2131`). **Folge:** bei genau 150,0 Metern sammelt der Ballon-Tipp, der Knopf daneben nicht, und die Münzen fliegen nicht. Praktisch trifft das nur einen Gleitkommawert, der exakt auf der Grenze liegt, ist also kaum je sichtbar. **Entschieden für den Neubau: durchgehend `<`.** Zwei von drei Fundstellen und die benannte Konstante sagen das, und `factProximityRadiusInMeters` (`fact_proximity.dart:43-48`) hält seit Schritt 17 fest, dass 150 Meter aussen liegen. Ein eigener Radius für den Tipp wäre eine vierte Wahrheit. Kein Sicherheitsbefund, aber ein Widerspruch der Quelle, der nach dem Grundsatz vom 02.09.2026 nicht nachgebaut wird.  **Vierte Fundstelle, am 02.09.2026 nachgetragen, und es ist die einzige serverseitige:** `collect_fact_validated` prüft `if v_dist_m > 150 then reject` (`supabase-schema.sql:120`), genau 150,0 Meter werden dort also **angenommen**. Der Server ist damit einschliessend, der Neubau ausschliessend. Die Richtung ist die harmlose, der Client ist strenger als der Server. **Und ein Nebenfund zur Prüfbarkeit:** genau 150,0 Meter sind über Koordinaten gar nicht erreichbar, per Bisektion gemessen, es bleibt bei 149,99999999998155 und springt darüber hinweg. `fact_proximity_test.dart` hatte dieselbe Beobachtung und daraus geschlossen, den Rand **nicht** zu prüfen; damit war die Wahl zwischen `<` und `<=` unsichtbar. Schritt 20 zieht den Vergleich deshalb als `factTapCollectsAt(double)` heraus, erst damit ist er prüfbar. **Der blinde Fleck in `fact_proximity_test.dart` bleibt und wäre denselben Eingriff wert.** | 1 | Schritt 20, entschieden |
| E-68 | **Man sammelt in der Quelle auch ohne jeden Tipp, und dabei springt einem eine Anmeldeaufforderung entgegen.** Am 02.09.2026 beim Zuschnitt von Schritt 22 gefunden, und im Neubau gab es davon bis dahin keine Zeile. `scanAutoOpenRef` (`screen-map.jsx:1471-1489`) läuft bei jeder Ortung und löst innerhalb von 18 Metern von selbst `triggerCollect` aus. Das ist **eine Buchung, keine Anzeige**, auch wenn der Kommentar darüber „pop a fact's full sheet" sagt und „30m" nennt, wo der Code 18 prüft. Und `onCollectFact` beginnt mit `if (!requireAuth()) return;` (`app.jsx:681`): wer nicht angemeldet ist, bekommt die Aufforderung **beim Vorbeigehen**, ohne etwas angetippt zu haben. **Der Neubau baut die 18 Meter, weil das das gemessene Verhalten ist, und die Anmeldesperre nicht.** Sie hängt an einer Frage, die noch offen ist: der Neubau hat für das Sammeln überhaupt keine Anmeldeschranke, und E-19 legt fest, dass der Client keinen Betrag bestimmt. Zu entscheiden ist, ob das automatische Sammeln für Gäste stumm mitlaufen und erst bei der Anmeldung nachbuchen soll, oder ob es für Gäste gar nicht stattfindet. Der Vorbeigeh-Prompt der Quelle ist jedenfalls die schlechteste der drei Möglichkeiten. | 2 | vor Auslieferung |
| E-69 | **Denselben Fakt zweimal anzutippen bringt zweimal 50 Münzen, und zwar unbegrenzt oft.** Am 02.09.2026 beim Bau des Sammel-Speichers gefunden und dreifach nachgemessen. `onCollectFact` (`app.jsx:680-716`) hat **keine** Prüfung auf „schon gesammelt": `Storage.collectFact(id)` entdoppelt zwar die Liste (`storage.jsx:49-52`), aber `Storage.addCoins(50)` und `Api.addCoins(userId, 50)` laufen **bei jedem Aufruf** (`:712`, `:714`). Und der zweite Aufruf ist erreichbar: die Tipp-Regel (`screen-map.jsx:2129-2145`) fragt den Sammelzustand nicht, ein gesammelter Fakt verhält sich wie jeder andere. Wer innerhalb von 150 Metern eines Fakts steht und ihn wiederholt antippt, erzeugt 50 Münzen je Tipp, lokal **und** auf dem Server. Die Erfahrungspunkte sind nicht betroffen, `computeXP` rechnet aus `collected.length`. **Das ist die scharfe Fassung von E-06:** dort geht es darum, dass `increment_coins` den Betrag nicht prüft, hier um unbegrenzte Wiederholung desselben Betrags. Es widerspricht Janeks Regel vom 02.09.2026 („jeder Fakt gibt nur einmal Coins") direkt. **Der Neubau ist davon durch Bauweise frei**, und das ist keine Nachlässigkeit, sondern das Ergebnis von E-19: er bucht überhaupt keine Münzen im Client, und `CollectedFactsNotifier.collect` ist idempotent. Zu tun ist es im anderen Repository, zusammen mit E-06 und E-24. | 3 | vor dem PWA-Release |
| E-73 | **Der Reiseführer beschriftet dreißig seiner sechsunddreißig Trophäen mit dem rohen Schlüsselnamen.** Am 03.09.2026 gezählt, nicht vermutet. `screen-wallet.jsx:1050` holt die Beschriftung mit `t('trophy.' + tr.key, lang)`. In `translations.jsx` gibt es genau **elf** `trophy.*`-Schlüssel, und vier davon sind Oberflächentexte (`trophy.collection`, `.count`, `.unlock`, `.viewAll`). Übrig bleiben sechs Trophäennamen, die zu einem Eintrag in `WalletTrophies` passen; ein siebter, `trophy.firstEver`, passt zu keinem. Auf dem Bildschirm stehen damit dreißig Zeichenketten wie `meister_hist`, `münchen_first`, `weltenbummler`. **Dieselbe Fehlerklasse wie E-28 und E-63, und die Antwort liegt unmittelbar daneben:** die Namen stehen zweisprachig in den Daten (`label_de`, `label_en`), und `screen-profil.jsx:210` liest genau sie. Zwei Bildschirme, dieselben 36 Definitionen, einer funktioniert. **Behoben, ohne dass eine Textentscheidung nötig war** (`library_trophy_row.dart`), und der Test hängt an der Lücke selbst, nicht nur am Text. | 2 | **behoben 03.09.2026** |
| E-74 | **Die größte Zahl auf dem Reiseführer ist doppelt so groß wie die Wahrheit.** Am 03.09.2026 gemessen. `WalletScreen` (`screen-wallet.jsx:1811-1816`) baut die Sammelmenge mit `(collectedFacts \|\| []).forEach(id => { s.add(id); s.add(String(id)); })`. Der Grund ist echt und dokumentiert: die Kennungen sind gemischt, Supabase liefert Zahlen, selbst angelegte Fakten tragen `'local-…'`, und beide Formen in die Menge zu legen macht jede Suche robust. Zwei Zeilen später steht aber `const totalCollected = collectedSet.size` (`:1864`), und für eine Zahlkennung enthält die Menge **zwei** Einträge, `42` und `'42'`. Die Schlagzeile „N Geschichten aus deinen Städten" zeigt damit `2 × Datenbank-Fakten + lokale Fakten`. **Dieselbe App rechnet an anderer Stelle richtig:** `app.jsx:706` nimmt `collectedFacts.length` für die Erfahrungspunkte. Zwei Zahlen für dieselbe Sache, eine davon doppelt. **Kann uns nicht passieren:** `FactId` hat Wertgleichheit, und `CollectedFactsNotifier.collect` prüft auf `contains`. Nicht nachgebaut, siehe `collectedFactCountProvider`. | 2 | **nicht nachgebaut 03.09.2026** |
| E-75 | **Der Reiseführer gruppiert die Bücher nach Luftlinie zur nächsten von zwölf Städten, ohne jede Entfernungsgrenze.** Am 03.09.2026 gemessen. `wltCityKey` (`screen-wallet.jsx:11-29`) fragt zuerst `detectCity(lat, lng)`, und das ist eine reine Nächster-Nachbar-Suche über eine feste Liste von zwölf Stadtmitten (`screen-map.jsx:342-350`), ohne Radius und ohne Rückgabe „keine Stadt". **Drei Folgen.** (1) Jeder Fakt landet in einem Band: einer in Berlin bei Weimar oder Göttingen, einer in Paris bei Heidelberg. (2) `f.ort` ist toter Code, denn sobald `lat` und `lng` Zahlen sind, liefert `detectCity` immer etwas. (3) **Bände und Stadt-Trophäen widersprechen sich konstruktiv:** die vier `*_first`-Trophäen vergibt der Server aus `facts.city` mit dem `nr`-Präfix als Notnagel (`supabase-schema.sql:240-250`), das Regal gruppiert nach Entfernung. Ein Fakt kann im Münchner Band stehen, während die Trophäe einer anderen Stadt zugerechnet wurde. Dazu zwei kleinere Funde derselben Stelle: von den zwölf Städten haben nur fünf eine Palette, die anderen sieben (Nürnberg, Wien, Salzburg, Heidelberg, Bologna, Piran, Göttingen) bekommen einen braunen Vorgabe-Band, und ihre **Bandnummer hängt an der Gitterposition** (`city.bandNo \|\| (4 * ri + ci + 1)`, `:966`), ändert sich also, sobald eine Stadt davor dazukommt. **Gebaut ist die Gruppierung nach `FactCity.slug`**, also nach der Spalte in genau der Normalisierung von `public._slugify`: die Spalte ist gepflegt, der Server rechnet die Trophäen aus ihr, und es entsteht keine sechste Normalisierung. Die Bandnummer ist unverändert übernommen, weil eine erfundene Nummerierung neues Verhalten wäre. **Fünfter Stadtschlüssel neben den vier aus E-56**, und der erste, der rein clientseitig ist. Weimar steht übrigens im Regal, hat aber gar keine `*_first`-Trophäe; `grand_tour` spricht von „allen 4 Städten". | 3 | Gruppierung gebaut, E-56 offen |
| E-76 | **`screen-wallet.jsx` trägt 410 Zeilen toten Code und zwei Kleinigkeiten daneben.** Am 03.09.2026 über alle `*.jsx` der PWA gesucht. (1) `WltBookSpine` (`:381-459`, 79 Zeilen) sieht aus wie **der** Buchrücken, mit Papierkorn, eingeprägtem `FACT`-Stempel und der Bandnummer über `t('wallet.bandLabel')` — und wird **nirgends aufgerufen**. `WltLibraryView` zeichnet den Rücken direkt im Gitter, mit anderen Maßen (165 bis 215 statt 178 bis 250), anderem Goldband (6 statt 8 Pixel) und ohne Korn und Stempel. Wer die Datei liest, baut leicht die falsche Fassung nach. (2) `WltCityVolumeView_REMOVED` (`:1082-1412`, 330 Zeilen) ist als ausgebaut markiert und steht trotzdem da. (3) Der ausgebaute Zwilling verrät eine Absurdität: `t('wallet.bandLabel').replace('{n}', …).replace('Band', '№').replace('Vol.', '№')` holt einen Schlüssel und ersetzt danach sein einziges Wort durch ein Zeichen — übrig bleibt in jeder Sprache „№ 3", der Schlüssel ist wirkungslos. (4) Die Rangzeile schreibt `t('wallet.rankSoon').replace('↗', '')` und hängt danach ein goldenes `↗` an; der Schlüssel trägt das Zeichen aber **in der Mitte** (`Sammler-Rang ↗ bald verfügbar`), übrig bleiben zwei Leerzeichen. (5) Die Überschrift der Trophäenzeile lautet „Zuletzt erreicht", die Zeile zeigt aber Definitionsreihenfolge; der Profil-Bildschirm sortiert Verdiente nach vorn, diese Zeile nicht. Nachgebaut ist die lebende Fassung, das doppelte Leerzeichen ist weg, die Reihenfolge ist übernommen. | 1 | nachgebaut, Etikett offen |
| E-77 | **Im dunklen Theme sind alle sechsunddreißig Trophäen-Beschriftungen des Reiseführers unlesbar.** Am 03.09.2026 gemessen. `screen-wallet.jsx:1057` setzt den Grund einer gesperrten Karte hart auf `background: '#fff'`, ohne Token, und die verdiente bekommt einen cremefarbenen Verlauf (`:1055-1056`). Die Beschriftung nimmt `tok.ink` (`:1071`), und das ist im dunklen Theme `#F5F0E8`. Weiß auf Weiß. Die Karte selbst ist in beiden Themes hell, der Text folgt aber dem App-Theme; der Fehler tritt also **nur** im dunklen Theme auf und dort bei jeder Karte. **Behoben ohne Gestaltungsentscheidung:** die Schriftfarbe folgt der Karte und nicht dem Theme, genommen wird `FactColors.light.ink`, also genau die Farbe, die die Quelle im hellen Theme zeigt. | 2 | **behoben 03.09.2026** |
| E-78 | **Fünf Kartenkategorien landen im Reiseführer im Kapitel „Historisch", darunter Kulinarik.** Am 03.09.2026 gemessen und in `library_categories_test.dart` festgenagelt. `walletKatToKey` (`wallet-colors.jsx:88-100`) kennt sechs Ziele und fällt sonst auf `hist` zurück. Von den Kategorietexten, die `factCategoryAliases` als eigene Kartenkategorien führt, treffen deshalb **alle vierzehn** Schreibweisen von Kulinarik (`kul`), Persönlichkeiten (`pers`), Kultur (`kult`), Dunkel & Kriminell (`dark`) und Kirche & Glaube (`kirche`) auf `hist`. Ein Fakt über ein Restaurant steht im Reiseführer damit unter Geschichte. Der auffälligste Einzelfall ist `Historical Figures`: die Karte führt es ausdrücklich als `pers`, der Reiseführer macht daraus Geschichte, weil der Text mit „hist" anfängt. Zwei Tabellen, ein Text, zwei Antworten. **Eine Ausnahme ist gewollt:** `Natur` fällt auf `geo`, dafür hat die Quelle eine eigene Zeile. **Übernommen wie es ist, und das ist eine Abwägung:** sechs Kapitel sind eine gestalterische Entscheidung, zwölf daraus zu machen wäre neues Verhalten und keine Behebung. Dass ein kulinarischer Fakt unter Geschichte einsortiert wird, ist einem Leser gegenüber trotzdem falsch. **Die Antwort ist eine Inhaltsentscheidung des Eigentümers**, nicht eine Codeänderung: entweder eigene Kapitel für die fünf, oder ein Kapitel „Vermischtes", oder es bleibt. **Am 03.09.2026 nachgemessen, und es macht die Entscheidung billiger:** es gibt dreizehn `cat.*`-Schlüssel, und der Reiseführer erreicht sechs. Für drei der fünf zusammengefalteten Kategorien liegt der Name also schon zweisprachig vor (`cat.kul`, `cat.pers`, `cat.chr`), für zwei nicht (`cat.kult`, `cat.dark`). Eigene Kapitel für die fünf kosten damit höchstens zwei neue Wortlaute und keine fünf. Derselbe Befund hat in Schritt 21 die Akte geprägt, siehe `facts/presentation/fact_category_look.dart`: dort hält der Neubau bewusst die **kleinere** Tabelle der Quelle, weil sie ausschließlich Schlüssel erreicht, die es gibt.  **Am 03.09.2026 entschieden: eigene Kapitel.** Janek: „ne, das soll nicht alles unter historisch. die bekommen ihr eigenes akapitel, wäre am cleansten oder?" Damit hat der Reiseführer **elf** Kapitel statt sechs. **Kein Wortlaut nötig, und das war beim Fragen noch nicht klar:** `cat.kul`, `cat.pers` und `cat.chr` stehen zweisprachig in den erzeugten Tabellen, und für `kult` und `dark` liefert die Aliastabelle der Karte beide Sprachen mit (`Kultur`/`Art & Culture`, `Dunkel & Kriminell`/`Dark & Criminal`). Der Schlüssel `kirche` wird auf `cat.chr` abgebildet, weil das Wörterbuch ihn so führt. **`nat` bleibt bei `geo`**: dafür hat `walletKatToKey` eine eigene Zeile, das ist eine Absicht der Quelle und kein Rückfall, also elf und nicht zwölf. | 2 | **entschieden 03.09.2026** |
| E-79 | **Von 1911 Rätseln der Quelle sind 247 überhaupt richtig zu beantworten, und das liegt nicht an der Sprache.** Am 03.09.2026 über alle kuratierten Datendateien gezählt, ausgelöst durch Janeks Antwort auf D-19. **Die Auswertung vergleicht Zeichenketten auf Gleichheit:** `puzzle-sheet.jsx:320-324` normalisiert (trimmen, kleinschreiben, `.,;:!?` entfernen, Leerraum zusammenziehen) und prüft dann `normalize(value) === normalize(puzzle.expected)`. **Das Feld `expected` enthält aber keine Antworten, sondern Lösungsnotizen für Menschen.** Beispiele wortwörtlich aus den Daten: `Vintage-Einrichtung, alte Fotos, unpretentiöser Stil` (Typ `foto-beweis`), `Südwest, ca. 220-240 Grad` (`perspektive`), `Variiert, etwa 10-25 pro Abschnitt` (`zaehlen`), und bei `local-fragen` ein Aufsatz von über 200 Zeichen. Wer das buchstabengetreu eintippen müsste, kann es nicht. **Die Zahlen:** 1911 Rätsel mit `expected`, davon 1793 mit Buchstaben, 107 reine Zahlen, 11 Datumsangaben. Maschinell prüfbar sind heute die **246 `mcq`-Rätsel** (251 tragen `choices`, und dort wird der Text der gewählten Option verglichen, `:348-350`) und **genau ein** Formel-Rätsel (`expectedResult` steht in 1 von 1911). **Die 82 Zähl-Rätsel vergleichen gegen null:** `:461` liest `puzzle.expectedCount || 0`, und `expectedCount` kommt in **keiner** Datendatei vor. Die richtige Antwort auf jedes Zähl-Rätsel ist damit `0`, und `1` gibt wegen `tol = puzzle.tolerance || 1` noch halbe Punkte. **Die Jagd weicht dem nicht aus:** `hunt-generator.jsx:93-94` wählt je Station bewusst einen **anderen** Typ als bisher benutzt, mischt also gerade die nicht prüfbaren hinein. **Folge für D-19 und E-08:** die dortige Beobachtung („auf Englisch unlösbar") ist ein Sonderfall. Es ist auf Deutsch genauso unlösbar, für rund 87 Prozent der Rätsel. Antworten zu übersetzen behebt nichts, solange nichts Vergleichbares dasteht. **Was zu entscheiden ist, ist eine Produktfrage und keine Übersetzung:** was ist ein Rätsel in dieser App. Entweder alles wird Mehrfachauswahl (funktioniert heute, 246 Belege), oder der Spieler bewertet sich selbst und `expected` wird zur Musterlösung, die nach dem Antippen erscheint, oder die Datenpipeline erzeugt je Rätsel eine maschinenprüfbare Zweitform (`expectedCount`, `expectedResult`, `choices`). Die dritte Variante ist die teuerste und die einzige, die den Bestand behält. **Am 03.09.2026 zurückgestellt:** Dairen löst das laut Janek „ganz anders", und bis der Weg bekannt ist, entsteht an der Auswertung nichts, auch nichts Vorbereitendes. Die drei Wege hier sind die Landkarte der Messung und **keine** Auswahlliste. | **4** | bei Dairen, hier gesperrt |
| E-80 | **Ist „gelesen" dasselbe Ereignis wie „gesammelt"?** Am 03.09.2026 gefragt, weil drei Stellen des Reiseführers einen Zeitpunkt brauchen und `CollectedFactsStore` nur Kennungen in Sammelreihenfolge hält: die Pille „Weiterlesen" (`screen-wallet.jsx:899-912`), die Kachel „seit" auf dem Buchdeckel (`:551`) und die Sortierung der gesammelten Fakten (`wltCollectedFactsForCity`, `:91-100`). Die PWA führt dafür **zwei** Listen, `Storage.getCollected()` und `Storage.getReadHistory()`, sagt aber nirgends, dass das Absicht ist. **Am 03.09.2026 entschieden: dasselbe.** Janek: „Ja, gesammelt ist gelesen! man sammelt etwas und fertig." Folge für den Bau: der Sammel-Speicher bekommt einen Zeitstempel je Kennung, es entsteht **keine** zweite Liste, und der Begriff „ungelesen" existiert im Neubau nicht. Bestehende Einträge ohne Zeit bleiben gültig und zeigen auf dem Buchdeckel den Gedankenstrich, den die Quelle bei leerem Verlauf auch zeigt. | 2 | **entschieden 03.09.2026** **Behoben mit P123.** |
| E-81 | **Derselbe Fakt trägt seit dem 03.09.2026 an drei Stellen drei verschiedene Kategorienamen, und das ist eine Nebenwirkung von E-78.** Für einen Fakt der Kategorie `Kunst & Kultur` gilt heute: der Ballon auf der Karte trägt die Kultur-Farbe (`factCategoryStyles`, zwölf Einträge), die Fakt-Akte schreibt „Historisch" (`factCategoryLook`, acht Einträge, Rückfall auf `hist`), und der Reiseführer schreibt „Kunst & Kultur" (elf Kapitel). Dasselbe gilt für Dunkel & Kriminell. **Die Ursache ist behoben, die Folge nicht.** Die Akte benutzt bewusst die **kleinere** Tabelle der Quelle, weil `cat.kult`, `cat.dark` und `cat.kirche` keinen Text hatten und ein Nutzer sonst den nackten Schlüssel gesehen hätte (siehe den Kopf von `fact_category_look.dart`, Schritt 21). Genau diese Lücke ist mit E-78 für `kult` und `dark` geschlossen: beide stehen jetzt zweisprachig in `app_strings_supplement.dart`. Der Grund für die kleine Tabelle gilt damit nur noch für `kirche`, und dort fehlt kein Text, sondern eine Abbildung: das Wörterbuch führt „Kirche & Glaube" unter `cat.chr`. Der Reiseführer hat sie in `libraryChapterNameKey`. **Der Stolperdraht hat ausgelöst und ist stehen geblieben.** `fact_category_look_test.dart` trug den Satz „bekommt die PWA die Schlüssel nachträglich, fällt dieser Test und die Tabelle darf wachsen"; er ist am 03.09.2026 rot geworden. Ausgelöst hat ihn nicht die PWA, sondern die eigene Entscheidung. **Nicht mitgeändert, und das ist Absicht:** die Tabelle der Akte zu erweitern ändert, was ein fertiger Bildschirm für Fakten in vier Kategorien anzeigt. Das gehört als eigener Schritt entschieden und nicht als Nebenwirkung der Kapitel-Arbeit. Ein Test hält die Dreierlei-Benennung sichtbar, damit sie nicht in Vergessenheit gerät. **Zu entscheiden ist nur die Reihenfolge, nicht die Richtung:** dass drei Bildschirme denselben Fakt gleich benennen sollen, ist keine Geschmacksfrage. **Behoben am 16.12.2026 mit P48 und P50 (J34):** Karte, Akte und Reisebuch lesen dieselbe Tabelle (`FactCategory`), Schlüssel ist `category_id`. Die Schrift der Pille bekommt so viel Tinte beigemischt, bis 4,5 zu 1 erreicht sind; vorher kam hell keine Kategorie darüber, Gelb lag bei 1,5. | 2 | behoben, am Emulator mit „Persönlichkeiten“ bestätigt |
| E-84 | **Der Avatar ist immer dieselbe Figur, und die Quelle lässt wählen.** Am 04.09.2026 mit Schritt 18 aufgenommen. `tourist-character.js` nimmt `gender: 'male' | 'female'` und hat zwei getrennte Modelle; die PWA liest die Wahl aus dem Speicher. Im Neubau gibt es dafür keinen Ort: kein Einstellungs-Bildschirm, kein Profilfeld. Genommen ist `male`, die Vorgabe, auf die die Figur selbst zurückfällt. **Das ist eine Vorgabe und keine Aussage über das Produkt**, und der Weg dorthin ist gebaut: `AvatarGender` ist ein Wertebereich mit zwei Fällen, `avatarSetGenderScript` schickt ihn, und `avatarScriptsToSend` sorgt dafür, dass ein Wechsel die Szene genau einmal neu aufsetzt. Es fehlt allein die Stelle, an der ein Nutzer sie ändert. **Zu entscheiden ist mehr als der Schalter:** ob es bei zwei Fassungen bleibt, und ob die Wahl lokal liegt oder am Profil hängt. Das zweite berührt das Schema. Hängt am Einstellungs-Bildschirm, wie E-71 und E-15. | 2 | gebaut (P60): Wahl im Profil, am Gerät wie in der PWA (`fact_avatar`), zwei Fassungen |
| E-82 | **Der Lesemodus behält die Reiterleiste, die Quelle blendet sie aus.** Am 03.09.2026 mit Schritt 47 aufgenommen. `screen-wallet.jsx:1919` rendert die Leiste nur für `view !== 'reader'`, die Buchseite ist dort also Vollbild. Hier trägt die `StatefulShellRoute` die Leiste, und eine Seite darin kann sie nicht verstecken; dafür bräuchte es eine achte Route **außerhalb** der Shell, und E-25 hat die öffentliche Routenfläche auf sieben Pfade festgelegt. **Genommen ist der Zustand, den die Akte schon hat:** `/map/fact/:factId` ist ebenfalls ein Kind der Shell und zeigt die Leiste. Zwei Vollbild-Lesearten mit verschiedenem Rahmen wären der schlechtere Zustand als eine, die in beiden Fällen dieselbe Leiste behält. **Zu entscheiden ist, ob Lesen Vollbild sein soll.** Wenn ja, betrifft es zwei Bildschirme und nicht einen, und es ist eine Änderung an der Routenfläche, also an ADR-004 und E-25. Wenn nein, ist nichts zu tun und dieser Eintrag fällt weg. | 2 | vor dem Gerätelauf **Behoben mit P123.** |
| E-83 | **„Frag Claude zu diesem Fakt" ist nicht gebaut, und die Entscheidung dahinter ist keine technische.** Am 03.09.2026 mit Schritt 47 aufgenommen. Die Buchseite der Quelle hat unten eine Eingabezeile, die den Fakt und eine Frage an die Anthropic-Schnittstelle schickt (`screen-wallet.jsx:1685-1755`, `Api.askAboutFact`), mit einem Kontingent von zehn Fragen je Nutzer (`Storage.getClaudeQuota`) und einem Schlüssel, den der Nutzer selbst im Creator-Bildschirm einträgt. **Drei Dinge davon sind je einzeln eine Eigentümer-Entscheidung nach `docs/ai/escalation.md`:** laufende Kosten, ein Geheimnis im Client und Nutzerdaten, die das Gerät verlassen. Zusammen ist es keine Frage, die dieser Schritt beantworten darf. **Dazu ein gemessener Zustand:** der ausgelieferte OpenAI-Schlüssel der Quelle ist seit dem 03.09.2026 deaktiviert (E-70), und für Anthropic gilt derselbe Gedanke — ein Schlüssel im Client ist ein veröffentlichter Schlüssel. Wenn die Funktion kommt, dann über eine Edge Function mit serverseitigem Schlüssel und serverseitigem Kontingent, wie E-15 es für die Cloud-Stimme festlegt. **Der Rest der Buchseite hängt nicht daran:** die Seite ist ohne die Leiste vollständig, es fehlt kein Weg und kein Text. | 3 | Produktentscheidung |
| E-70 | **In der Quelle liegt ein vollständiger OpenAI-API-Schlüssel im Klartext, in einer Datei, die jeder Browser ausgeliefert bekommt.** Am 02.09.2026 beim Zuschnitt von Schritt 25 gefunden. Fundstelle: `02_Frontend/app/audio-player.jsx:12`, eine Konstante `OPENAI_KEY` mit einem echten `sk-proj-…`-Schlüssel, direkt darunter Stimme und Modell. **Die Datei wird ausgeliefert, nicht gebündelt:** `index.html:180` lädt sie als `<script type="text/babel" src="audio-player.jsx?v=5">`, also im Quelltext und ohne jede Verarbeitung. Wer die Seite offen hatte, konnte den Schlüssel lesen. **Vier Fundstellen, und meine erste Zählung war falsch:** sie stand kurz als „genau eine", weil die Suche auf `02_Frontend` begrenzt war und gebaute Artefakte übersprungen hat. Tatsächlich sind es `02_Frontend/app/audio-player.jsx:12` (die Quelle), `02_Frontend/dist/assets/index-4JDjuKco.js` (das gebaute Web-Bündel), `02_Frontend/android/app/src/main/assets/public/assets/index-4JDjuKco.js` (dasselbe Bündel in den Android-Assets, also im Paket, wenn es je verteilt wurde) und `06_Planung/plans/2026-05-14-openai-tts.md:275`. Nicht im Backend, nicht im eingefrorenen Flutter-Port. **Der Schlüssel selbst steht bewusst nirgends in diesem Repository**, auch nicht hier; dieses Repository ist öffentlich (E-64). **Es war eine bewusste Abwägung und kein Versehen:** das Planungsdokument sagt, der Schlüssel werde im Quelltext sichtbar sein, das sei „acceptable for a personal project at this scale", und man solle rotieren, falls unerwartete Kosten auftauchen. Das war der 14.05.2026; seither gibt es `DACH_Rollout_Plan.md` und den Weg in die App Stores. **Ob die Abwägung heute noch gilt, entscheidet der Eigentümer, nicht dieses Repository.** **Die Behebung ist nicht Code:** den Schlüssel bei OpenAI zurückziehen und neu ausstellen. Ihn nur aus den Dateien zu löschen genügt nicht, er steht in der Versionsgeschichte des anderen Repositories und war ausgeliefert. Für den Neubau ändert sich dadurch nichts, er bestätigt die Entscheidung: E-15 legt „Gerät zuerst" fest, und Janek hat am 31.08.2026 dazu gesagt „soll aber nirgends rumliegen, ist ja schließlich ein api key". Die Cloud-Variante läuft über Edge Function und Proxy, nie über einen Schlüssel im Client. **Am 03.09.2026 erledigt:** „api key ist deaktiviert bei open AI". Der Widerruf ist die vollständige Behebung; die vier Dateien tragen jetzt einen toten Schlüssel, und sie aufzuräumen ist Kosmetik im Lese-Repo. **Die laufende PWA bricht nicht, nachgesehen und nicht angenommen:** `audio-player.jsx:171` wirft bei jeder Antwort, die nicht `ok` ist, und der `catch` liest über `SpeechSynthesisUtterance` vor, mit gespeicherter Geschwindigkeit und gewählter Stimme. Ein 401 fällt also auf die Browserstimme zurück statt zu schweigen; verloren geht `tts-1-hd`/`nova`, nicht die Funktion. Zwei Nebenwirkungen: jedes Vorlesen macht erst einen vergeblichen HTTP-Weg, und weil der Blob-Zwischenspeicher sich nie füllt, fällt der bei **jedem** Abspielen an. Nebenbei bestätigt das Schritt 25: was die PWA seit dem 03.09.2026 tatsächlich tut, ist die Gerätestimme, und genau die baut `flutter_tts`. | 4 | **erledigt 03.09.2026** |
| E-71 | **Für die Sprechgeschwindigkeit und die Stimme gibt es im Neubau keine Einstellung, und die Zahl dahinter ist eine Falle.** Am 02.09.2026 mit Schritt 25 aufgenommen. Die Quelle hat im Profil einen Schieber (`Storage.getAudioRate`, Rückfall `1.0`, `storage.jsx:168`) und eine Stimmenwahl (`Storage.getAudioVoice`, `:171`). Beide fehlen, weil es den Einstellungs-Bildschirm noch nicht gibt; der Neubau benutzt `defaultSpeechRate` als Konstante und die Standardstimme des Geräts. **Wer den Schieber baut, muss die Umrechnung kennen:** der Vertrag trägt die menschliche Einheit (1,0 ist normal), `flutter_tts` nicht (dort ist 0,5 normal), und die Umrechnung sitzt in `FlutterTtsSpeechService._pluginRate`. Ein Schieber, der seinen Wert direkt an das Paket gibt, verdoppelt jede Einstellung. Die Stimmenwahl hängt zusätzlich an E-15. **Seit Schritt 26 hängt ein drittes daran:** der Kopfhörer-Modus (`Storage.getHeadphoneMode()`, `storage.jsx:174`), der die Stereo-Verteilung des Hinweistons einschaltet. Der Weg dorthin ist gebaut und geprüft, der Schalter fehlt, und ohne ihn klingt der Ton mittig. Wird zu einem siebten Speicher am `KeyValueStore`, wenn er kommt. | 2 | gebaut (P61): Tempo in drei Stufen, Stimme, Kopfhörer, Hilfe; umgerechnet nur in `_pluginRate`, ein Test schließt die Verdopplung aus |
| E-72 | **Die iOS-Audio-Kategorie des Vortrags ist ungeprüft, und sie entscheidet, ob der Stummschalter ihn abschaltet.** Am 02.09.2026 offen gelassen. `flutter_tts` bietet `setIosAudioCategory` und `setSharedInstance`; der Neubau ruft beides **nicht** und nimmt damit die Voreinstellung. Ob der Vortrag dann über den Medienkanal läuft, ob er sich mit anderer Wiedergabe mischt und was bei aktivem Stummschalter passiert, ist am Gerät zu messen und nicht zu raten. **Es hängt an derselben Frage wie E-28:** dort ist begründet, dass der Stummschalter auf keiner der beiden Plattformen die Medienlautstärke steuert, und genau das gilt nur, wenn die Kategorie stimmt. Die Quelle kann dazu nichts sagen, sie läuft im Browser. Zu tun: eine Messung auf einem iPhone, danach eine Zeile im Adapter oder eine begründete Zeile, warum keine nötig ist. | 2 | vor Auslieferung |
| E-85 | **Die Standort-Erklärkarte verspricht „Er bleibt auf deinem Gerät“, und das stimmt nicht.** Am 16.12.2026 mit P36 aufgenommen. `map.locPrime.body` (`translations.jsx:1199`, `:2626`) endet mit diesem Satz. Beim Sammeln gehen Breite und Länge an `collect_fact` (`supabase_collection_repository.dart`, `p_lat`, `p_lng`), der Server prüft damit die 50 m und speichert nur eine Prüfsumme der Nutzlast (`private.command_begin`). **Behoben mit P47:** eigener Schluss-Satz nach J13, `map.locPrime.bodyTrue`; ein Test verbietet den alten Schlüssel im Code. Die PWA bleibt betroffen. Mit P41 (Fußweg über den Server) muss der Satz noch einmal geprüft werden. | **2** | erledigt |
| E-86 | **Die Akte der PWA sammelt ohne Genauigkeits- und Tempoprüfung, die Karte prüft das Tempo.** Am 16.12.2026 mit P38 aufgenommen. `handleCollect` (`screen-fact.jsx:282-296`) bucht im Radius immer; `triggerCollect` der Karte sperrt über 2 m/s (`screen-map.jsx:4882-4886`), und der Server lehnt eine Ortung über 30 m Genauigkeit ab (E2). Zwei Regeln für dieselbe Handlung, und der Knopf der Akte verspricht „+50 Coins“, die dann nicht kommen. **Im Neubau behoben:** die Akte bekommt die Lage aus `decideFactTap` der Karte und sperrt mit denselben Sätzen (`map.teaser.gpsTooInaccurate`, `map.tooFast`). Spezifikation `docs/rebuild/p38-akte.md`. | 2 | erledigt |
| E-87 | **Das Bild der Geschichte erreicht die App nicht: `public.facts` hat keine Bildspalte.** Am 16.12.2026 mit P38 gemessen. Die PWA liest `hint_media` aus der alten Faktentabelle (`screen-fact.jsx:365-366`); in Dairens Schema liegen Bilder in `app.fact_media` und `app.media_assets`, mit Speicherpfad statt Adresse, und der Vertrag `public.facts` (`20261216090000_fact_text_hook.sql:26-43`) nennt keines davon. Der Mapper liest `hint_media` weiter, der Wert ist also immer leer, und die Akte zeigt nur den Verlauf. Die Anzeige samt Lade- und Fehlerzustand ist gebaut und getestet. Frage D4. | 3 | offen |
| E-88 | **Die PWA liest einen halb übersetzten Fakt mit englischer Stimme auf Deutsch vor.** Am 16.12.2026 mit P39 gemessen. `68566b7` stellt bei englischer App nur dann auf Deutsch um, wenn `_i18n.en.titel` fehlt (`audio-player.jsx:184`); die Textfelder holt `factField` je Feld mit deutschem Rückfall (`storage.jsx:326-329`). Ein Fakt mit englischem Titel und deutschem Text geht also mit `en-GB` an die Sprachausgabe, genau der Fehler, den der Commit beheben wollte. Die Regel fragt außerdem fest nach `'en'`. **Im Neubau behoben:** `spokenFactVersion` nimmt die Übersetzung nur mit Titel und erstem Absatz und spricht dann nur ihre eigenen Felder, sonst die ganze deutsche Fassung mit deutscher Stimme, für jede Sprache außer der Grundsprache. Der Zwischenfall ist J16. Spezifikation `docs/rebuild/p39-audio.md`. | 2 | erledigt |
| E-89 | **Die Schnitzeljagd der PWA bittet um den Standort, obwohl sie ihn hat.** Am 16.12.2026 mit P11 gemessen. Der Startpunkt-Schritt fragt nur, ob eine Stadt da ist (`screen-challenge.jsx:1210`), und `detectCity` liefert jenseits von 30 km keine (`screen-map.jsx:369-373`). Wer mit laufender Ortung auf dem Land steht, liest also dauerhaft „Standort wird gesucht … Erlaube den Standortzugriff“. **Im Neubau behoben:** die Bitte steht nur, solange wirklich keine Ortung da ist. Der endgültige Text ist J18. Spezifikation `docs/rebuild/p11-p12-stadt.md`. | 1 | erledigt, Text J18 |
| E-90 | **Wien fehlt im Städte-Blatt der PWA.** Am 16.12.2026 mit P42 gemessen. Das Blatt filtert `PILOT_CITIES` (`screen-map.jsx:341-353`, elf Städte), die Stadterkennung nutzt `CITIES` (`:326-339`, zwölf, mit Wien). Wien hat Intro und Reiseführer, steht aber nie in der Liste und zählt in „FACT gibt es in N Städten“ nicht mit. Dazu wird N beim Öffnen einmal berechnet (`useMemo(…, [])`): wer das Blatt vor den Fakten öffnet, sieht bis zum Schließen null Städte. **Im Neubau behoben:** beide fragen `public.cities`, und das Blatt rechnet nach, sobald die Fakten da sind. Spezifikation `docs/rebuild/p42-p43-staedte.md`. | 2 | erledigt |
| E-91 | **„Du bist hier“ steht im Städte-Blatt an der Stadt, die man ansieht.** Am 16.12.2026 mit P42 gemessen. Das Blatt bekommt die Stadt der Kartenmitte als `current`. Wer in München steht und die Karte nach Rom schiebt, liest an Rom „Du bist hier“. **Im Neubau behoben:** der Hinweis folgt der Ortung, ohne Ortung fehlt er. Der Intro-Knopf oben folgt weiter der Kartenmitte. Spezifikation `docs/rebuild/p42-p43-staedte.md`. | 2 | erledigt |
| E-92 | **Stadtbilder stehen ohne Bildnachweis da, obwohl die Lizenz ihn verlangt.** Am 16.12.2026 mit P43 gemessen. Die Einladung zeigt das Bild ganz ohne Nachweis (`screen-city-intro.jsx:102-105`), die Geschichten ohne eigenes Bild zeigen das eingefärbte Stadtbild ebenfalls ohne (`:365` fragt nur das Bild der Karte). Im hellen Aussehen steht der Nachweis cremefarben auf einem cremefarbenen Auslauf (`:46-47`, `:354`). Die Bilder sind großteils CC BY und CC BY-SA. **Im Neubau behoben:** Nachweis an jedem Bild, auf dunklem Grund; die Generierung bricht ab, wenn einer fehlt. Die PWA ist live und weiter betroffen. Spezifikation `docs/rebuild/p42-p43-staedte.md`. | 2 | erledigt, PWA offen |
| E-93 | **Die Einladung der PWA kann „0 Geschichten hier“ sagen.** Am 16.12.2026 mit P43 gemessen: die Zeile erscheint auch, solange die Fakten noch laden oder fehlen. **Im Neubau behoben:** bei null oder unbekannter Anzahl entfällt sie. Spezifikation `docs/rebuild/p42-p43-staedte.md`. | 1 | erledigt |
| E-94 | **`generate_curated_data --check` ist rot: die PWA hat ihre Städtefarben umgebaut.** Am 16.12.2026 mit P43 gemessen, schon vor den Änderungen dieses Pakets. PWA-Commit `d6ab624` (18.10.2026) macht Namen und Regionen in `wallet-colors.jsx` zweisprachig und bringt zwölf Städte; der Generator bricht mit „unvollständiger Städte-Eintrag“ ab, und `wallet_cities.g.dart` trägt weiter fünf Städte nur auf Deutsch. Folge: im Bücherregal haben sieben Städte keine eigenen Farben, und Englischsprachige lesen deutsche Regionen. Die CI merkt es nicht, weil sie die PWA nicht hat. P43 hat nur `--only <Datei>` ergänzt, damit andere Quellen prüfbar bleiben. **Behoben am 16.12.2026 mit F2:** Parser und Typ tragen DE und EN, ein fehlender oder leerer Text bricht die Generierung mit Stadt, Feld und Sprache ab, das Regal zeigt alle zwölf Städte in der Sprache der App. `--check` ohne `--only` endet mit 0. Die CI hat die PWA weiterhin nicht und merkt die nächste Änderung wieder nicht. | 2 | erledigt |
| E-95 | **Die App zeigt Trophäen, die niemand bekommen kann.** Am 16.12.2026 mit F2 gemessen. `trophyCatalog` zeigt alle 36 Einträge aus `WalletTrophies`, im Regal als Nenner „x / 36“. Die PWA zeigt seit Oktober nur die aus `WalletEarnableTrophyKeys`, dazu schon freigeschaltete. Nicht darunter sind `heimatforscher`, `stadtreporter`, die vier Stadt-Entdecker und die drei Ranglisten-Trophäen. Sichtbar wird es am neu erzeugten Text: die Quelle hat bei `heimatforscher` das „(kommt bald)“ gestrichen, weil sie ihn nicht mehr zeigt, hier steht er nun ohne den Zusatz. Dazu nennen `koop_first` und `koop_squad` gemeinsame Runden, die es in Version 1 nicht gibt. Gehört zu P23 (Medaillen). **Erledigt am 18.12.2026 mit P23:** die PWA zeigt seit `daf6dc0` gar keine Trophäenliste mehr, sondern sieben Medaillen (`screen-wallet.jsx:1169`, „ersetzen die Trophäen“); `walletTrophyList` ruft dort niemand mehr auf. Hier ist die Trophäenzeile weg, der Chip zählt Medaillen, und dieselbe Regel gilt für die Medaillen: `get_my_medals` liefert nur verdienbare und schon verdiente, der Nenner zählt genau die (Test `97_medaillen`). | 2 | erledigt (P23) |
| E-96 | **Die Registrierung schickte München als Heimatstadt, auch wenn niemand etwas gewählt hatte.** Am 16.12.2026 mit P12b gemessen, Stand der PWA vom Sommer. Am Feld stand „optional“, München war vorausgewählt und nicht abwählbar. Dazu vier feste Städte mit veralteten Faktenzahlen und „Aktiv · +50 XP Bonus“, den niemand vergibt. Die PWA hat es im Oktober selbst behoben. **Im Neubau behoben:** nichts ist vorausgewählt, die Städte kommen vom Server, und ohne Auswahl geht keine Stadt mit. Spezifikation `docs/rebuild/p12b-heimatort.md`. | 2 | erledigt |
| E-97 | **Die Rangliste der PWA zeigt einen Fehler als leere Liste.** Am 16.12.2026 mit P10 im Code gelesen. `screen-profil.jsx:96` fängt jeden Fehler ab und setzt die Zeilen auf leer, darunter steht „Noch keine Einträge“. Ohne Netz sieht es also aus, als spiele niemand. **Im Neubau behoben:** eigener Text und „Nochmal versuchen“. Spezifikation `docs/rebuild/p10-rangliste.md`. | 2 | erledigt |
| E-98 | **Wer die Rangliste der PWA hört, erfährt weder Platz noch Punkte.** Am 16.12.2026 mit P10 im Code gelesen. Jede Zeile ist ein Knopf mit `aria-label` „Spielerkarte von X öffnen“ (`screen-profil.jsx:170`), und das ersetzt den ganzen Inhalt samt „(Du)“. Dazu sind die Filter nur 36 px hoch. **Im Neubau behoben:** die Zeile sagt Platz, Name und Punkte, die Aktion steht als Hinweis dahinter; alle Tippflächen mindestens 44. Spezifikation `docs/rebuild/p10-rangliste.md`. | 2 | erledigt |
| E-99 | **Gleiche Punkte, verschiedene Plätze.** Am 16.12.2026 mit P10 im Code gelesen. Das alte `get_leaderboard` vergibt `ROW_NUMBER()` (`03_Backend/supabase-schema.sql:380`, `:420`) ohne zweites Sortierkriterium: bei Gleichstand entscheidet der Zufall, wer Gold bekommt. Dairens Schema nutzt `rank()`, gemessen 1, 1, 3. **Im Neubau behoben:** gleicher Platz, gleiche Medaille. Spezifikation `docs/rebuild/p10-rangliste.md`. | 1 | erledigt |
| E-100 | **Münzen und Level des vorigen Kontos bleiben stehen, wenn ein Konto direkt auf ein anderes folgt.** Im Neubau selbst, am 16.12.2026 mit P10 gemessen: wechselt `progressionAccountProvider` von A nach B, ohne dass dazwischen jemand abgemeldet ist, behält Riverpod beim Neuladen den alten Wert, und `shownProgressProvider` zeigt bis zur Antwort 150 Münzen von A. Ohne Netz bleibt es dabei. Über die Abmeldung (A, Gast, B) tritt es nicht auf, und die App bietet keinen direkten Wechsel an. Der Kommentar am Provider behauptet das Gegenteil. Die Rangliste ist nicht betroffen, sie hängt ihren Stand an das Konto. **Behoben am 16.12.2026:** `progressProvider` ist je Konto geführt. Dabei gefunden und mit behoben: eine Antwort auf ein Sammeln von A, die erst nach dem Wechsel eintraf, setzte den Stand von B. | 2 | erledigt |
| E-101 | **In manchen Rätselfragen steht die Lösung, und jeder kann sie lesen.** Am 16.12.2026 mit P13 an der lokalen Datenbank gemessen. Bei 6 von 35 Rätseln des Seeds endet der Fragetext auf „→ ANTWORT_KURZ: …“. Ohne Konto lesbar über `public.facts.puzzle_fit` und `get_fact_puzzles`, bei 4 Fakten. Die eigentliche Lösungstabelle ist dicht. `tool/import_legacy_facts.dart` übernimmt den Text aus dem Altbestand; die PWA schneidet ihn seit `2012e26` ab (`hunt-generator.jsx:93-104`). Die App zeigt solche Rätsel nicht an (`fact_puzzle_mapper.dart`). Die Live-Datenbank hat noch keine Fakten. Am Vertrag nichts geändert, Frage D9. **22.12.2026, P76 mit P91:** `validate_puzzle` lehnt bekannte Lösungsmarker ab (`private.puzzle_question_has_solution_marker`), der Import schneidet sie ab, `seed.sql` ist bereinigt; `85_loesungsmarker` prüft Seed und `public.facts`. | 2 | behoben (P76, P91) |
| E-102 | **Ohne hinterlegte Lösung ist in der PWA „?“ die richtige Antwort.** Am 16.12.2026 mit P13 im Code gelesen. `puzzle-sheet.jsx:431` ersetzt eine fehlende Lösung durch leeren Text, und `pszNormAnswer` macht aus einer Eingabe nur mit Satzzeichen ebenfalls leeren Text. Beides ist gleich, also richtig. **Im Neubau behoben:** so eine Eingabe ist keine Antwort (`22023`) und kostet keinen Versuch. Spezifikation `docs/rebuild/p13-raetsel-auswertung.md`. | 1 | erledigt |
| E-103 | **„Konto löschen“ der PWA kann nie gelingen, und die Datenschutzerklärung verspricht es.** Am 16.12.2026 mit P14 im Code gelesen. `app.jsx:1311` ruft die RPC `delete_my_account`, die es in keinem Backend gibt; der Kommentar darüber sagt das selbst. Jeder Versuch endet in „Löschen hat nicht geklappt“. `privacy.html:132-134` sagt das Löschen zu. **Im Neubau gebaut** unter demselben Namen, live erst mit der Migration. Die PWA bleibt betroffen, solange sie auf dem alten Backend läuft. Spezifikation `docs/rebuild/p14-konto-loeschen.md`. | 2 | offen (PWA) |
| E-104 | **Der Löschdialog der PWA nennt nicht, was verloren geht.** Am 16.12.2026 mit P14 gelesen: `profil.deleteConfirmBody` nennt Konto, Username und Ranglistenplatz, nicht aber Sammlung, Münzen, Medaillen und eingereichte Geschichten. Ein Tipp genügt. **Im Neubau behoben:** vollständige Aufzählung, Hinweis auf das, was bleibt, und ein Kästchen vor dem Knopf. Wortlaut J26. | 1 | erledigt |
| E-105 | **Die Schnitzeljagd zeigte Englischsprachigen deutsche Stationstitel.** Im Neubau selbst, am 16.12.2026 mit P16 gemessen: die Jagd-Pille auf der Karte und die Liste im Pause-Bildschirm nahmen `Fact.canonicalTitle`, und das ist immer Deutsch, auch wenn ein englischer Titel da ist. Die PWA nimmt ihn in der Sprache der App (`screen-challenge.jsx:82`). **Behoben:** beide nehmen `contentFor`, mit je einem Test auf Englisch. Der gespeicherte Jagdstand (`stationTitle`) trägt weiter den deutschen Titel, angezeigt wird er nirgends. Spezifikation `docs/rebuild/p16-englisch.md`. | 2 | erledigt |
| E-106 | **Vom alten Bestand ist fast nichts zweisprachig.** Am 16.12.2026 mit P16 am Altbackup gemessen: 17 von 710 freigegebenen Fakten haben ein vollständiges Englisch, von 828 Rätseln keins, von München kein einziger Fakt. Bis dahin ließ sich beides nur auf Deutsch veröffentlichen, obwohl Deutsch und Englisch Grundsprachen sind (E8 vom 15.12.2026). **Regel gebaut:** ohne beide Sprachen keine Veröffentlichung, im Seed ist der Rest Entwurf. Offen ist der Inhalt selbst, Frage J31. | 2 | offen (Inhalt) |
| E-107 | **Ein Göttinger Fakt nennt vermutlich falsche Jahre.** Am 16.12.2026 mit P45 beim Durchsehen der Teststadt aufgefallen. GOE_061 schreibt, Oppenheimer habe von 1922 bis 1925 in der Bunsenstraße gewohnt, und erzählt die Geschichte mit dem Apfel in Cambridge so, als gehöre sie in die Göttinger Zeit. Nach allem, was ich weiß, war er 1926 und 1927 in Göttingen und davor in Cambridge. Nicht nachgeschlagen. Der Text stammt aus dem Altbestand und steht auf Deutsch und Englisch gleich da. Nicht geändert, weil Inhalte der Redaktion gehören. Heißt auch: der Seed ist als Inhalt ungeprüft, nicht nur das Englisch der Rätsel (J31). | 2 | offen (Inhalt) |
| E-108 | **„18“ ist auf Deutsch falsch, wenn die Lösung „18 Jahre“ heißt.** Am 16.12.2026 mit P45 gemessen (`private.puzzle_is_correct`): beim Rätsel „Wie viele Jahre nach Kriegsende lehrte Schramm noch …“ (GOE_067) zählt auf Englisch „18“, weil „18“ dort als zweite Fassung hinterlegt ist, auf Deutsch nur „18 Jahre“. Ursache ist die Freitext-Auswertung mit einer Zahl samt Einheit als einziger Lösung. Die PWA vergleicht auch den ganzen Text (`puzzle-sheet.jsx:432`), dort ist das nur gelesen und nicht ausprobiert. Betrifft den Altbestand, nicht den Vertrag. Beheben heißt: solche Lösungen beim Import als Zahl anlegen oder die nackte Zahl mit aufnehmen. | 1 | offen (Inhalt) |
| E-109 | **„Weg zeigen“ beendete die App auf Android sofort.** Am 16.12.2026 mit P46 am Emulator gefunden, Absturz mit SIGABRT. Beim ersten `addSource` liest `maplibre_gl` 0.26.2 die Daten auf Android mit `FeatureCollection.fromJson` (`SourcePropertyConverter.java`). Wir gaben ein einzelnes `Feature`, daraus wurde null. Kein Widget-Test konnte das sehen, weil dort keine echte Karte läuft. Jetzt schickt `routeLineGeoJson` immer eine `FeatureCollection`. | 3 | behoben, am Emulator bestätigt |
| E-110 | **Weiße Uhr auf hellem Grund.** P46: nach dem Startbild blieben die Symbole der Statusleiste weiß, weil nur die Splash-Seite einen Stil setzte. `app.dart` setzt jetzt für alle Seiten dunkle Symbole, das Startbild überschreibt ihn weiter. | 2 | behoben, am Emulator bestätigt |
| E-111 | **Das Loch im Tutorial war rot ausgefüllt.** P46: der Schein um das Loch ist ein `BoxShadow`, und Flutter malt ihn auch nach innen, anders als CSS. Wer im ersten Schritt auf den Ballon sehen sollte, sah eine rote Fläche. Der Schein wird jetzt ausgeschnitten. | 2 | behoben, am Emulator bestätigt |
| E-112 | **Vier Kategorien heißen in der Datenbank anders als in der App.** P46, Meldung `unknown_category` im Protokoll. Die Tabellen in der App sind von den Anzeigetexten der PWA abgeschrieben, die Datenbank nennt manche Kategorien anders. Solche Ballons bekamen die Ersatzfarbe. Die Namen sind als Zweitnamen ergänzt. Seit P48 zählt nur noch die `category_id`, alle Zweitnamen sind weg. Eine unbekannte Kennung wird grau, trägt den Namen vom Server und steht als `unknown_category` im Protokoll. Fehlt der Name ganz, bleibt er seit P48 leer und die Kennung gilt; vorher fiel der Mapper auf „Fun-Fact“ zurück, die Vorgabe einer Spalte, die es in `public.facts` nicht mehr gibt (aus einem Testkommentar übernommen, P25). | 2 | behoben, am Emulator bestätigt |
| E-113 | **„Standort aus“ lag über dem Kompass.** P46: die Pille rechnete den Abstand ab Bildschirmkante, der Kompass ab Statusleiste. | 1 | behoben, am Emulator bestätigt |
| E-114 | **Auf dem Spielen-Tab stand die Uhr im Titel.** P46: Assistent und Startpunkt-Auswahl ignorierten die Statusleiste, weil `SafeArea` oben abgeschaltet war. | 2 | behoben, am Emulator bestätigt |
| E-115 | **Zwei Symbole je Schild auf dem Spielen-Tab.** P46: eins kam aus dem Code, eins steht seit P37 im Text. Die PWA hat das schon bereinigt (`screen-challenge.jsx:501`), der Neubau folgte dem alten Stand. | 1 | behoben, am Emulator bestätigt |
| E-116 | **„1 Städte“, „1 Bände“, „1 Chapters“, und auf Englisch „S.1“.** P46: die PWA hat für die Einzahl eigene Schlüssel (`window.tn`), der Neubau benutzte sie im Reisebuch nicht. Dafür gibt es jetzt `AppStrings.plural`. | 1 | behoben, am Emulator bestätigt |
| E-117 | **Die wiederholte Einführung ließ „Das bist du“ aus.** P46: wer sie aus dem Profil startet, wechselt auf die Karte, und die Figur steht dort erst einen Augenblick später. Gemessen wurde einmal und zu früh. Bei bekanntem Standort wartet die Einführung jetzt bis zu zwei Sekunden. | 1 | behoben, am Emulator bestätigt |
| E-118 | **Im Lesemodus lagen „Vorherige“, „Nächste“ und die Seitenzahl hinter der Tab-Leiste.** P46. Die PWA blendet die Leiste dort aus, hier bleibt sie stehen (E-82), und die Fußzeile rechnete ihre Höhe nicht ein. | 2 | behoben, am Emulator bestätigt |
| E-119 | **Wer die App mitten in einer Jagd schloss, konnte danach nie wieder sammeln.** P46, schwerster Fund nach E-109. Drei Stellen fragten die **gespeicherte** Jagd, die nach einem Neustart niemand fortsetzen oder beenden kann (E-65). Die Karte blieb stumm: keine Karte zum nächsten Fakt, kein Sammeln beim Ankommen, kein Hinweis warum. Sie fragen jetzt `huntRunningProvider`, also die Jagd, die wirklich läuft. E-65 bleibt offen: fortsetzen kann man sie weiterhin nicht. | 3 | behoben, am Emulator bestätigt |
| E-120 | **Geht die Uhr des Telefons falsch, gibt es nie Münzen, und niemand sagt es.** P46: `collect_fact` nimmt eine Messung nur an, wenn sie höchstens 30 Sekunden alt ist und höchstens 5 in der Zukunft liegt, gemessen an der Serveruhr. Im Protokoll steht dann `CollectMeasurementStale`. Der Fakt bleibt am Gerät und wird später ohne Münzen nachgetragen. Aufgefallen ist es, weil die Uhr des Emulators 50 Sekunden nachging. Das war ein Emulator-Fehler, die Folge träfe aber jedes Telefon mit von Hand gestellter Uhr. | 3 | App-Teil gebaut (P69), Serverregel wartet auf D13 |
| E-121 | **Im Lesemodus stand „PERSÖNLIC…“, obwohl Platz war.** P46: Abstandhalter und Kategorie teilten sich den Rest zu gleichen Teilen. | 1 | behoben, am Emulator bestätigt |
| E-122 | **Unter der Rückfrage „Jagd abbrechen?“ blieb ein heller Streifen.** P46: der Stapel war nur so hoch wie sein Inhalt, verdunkelt wurde also nicht der ganze Bildschirm. | 1 | behoben, am Emulator bestätigt |
| E-123 | **Ein englisches Telefon startete auf Deutsch.** P46. Die PWA nimmt beim ersten Start die Gerätesprache, Deutsch nur auf deutschen Geräten (`app.jsx:70-80`, „Touristen landen so direkt auf Englisch“). Der Neubau nahm immer die Vorgabe. Jetzt wie die PWA, eine eigene Wahl geht vor. | 2 | behoben, am Emulator bestätigt |
| E-124 | **Die App ließ sich quer drehen, und dann war sie nicht bedienbar.** P46: das Reisebuch verschwand hinter der Tab-Leiste. Die PWA legt Hochformat fest (`manifest.json:9`), im Neubau stand es nirgends. Android und iPhone sind jetzt auf Hochformat gestellt. Beim iPad bleibt Querformat erlaubt, weil Apple das für geteilte Bildschirme verlangt; dort ist nichts geprüft. | 2 | behoben, Android am Emulator bestätigt, iPhone nur im Test |
| E-125 | **Auf Englisch stand „ODER“ zwischen Passwort und Apple.** P46: in der alten PWA fest auf Deutsch ins Markup geschrieben und mitsamt Test nachgebaut. Text kommt jetzt aus der Ergänzungsdatei (`auth.divider.or`). | 1 | behoben, am Emulator bestätigt |
| E-126 | **„+50 XP beim ersten Login“ versprach die Registrierung, und niemand zahlte sie.** P46: nach der ersten Anmeldung war `app.progress_totals` leer, im Schema gibt es dafür keine Regel. Die heutige PWA schreibt an der Stelle „Kostenloses Konto“ (`signup.kicker`), der Neubau jetzt auch. Gleiche Art wie E-44. | 2 | behoben, nur im Test geprüft |
| E-127 | **„Gruppe“ und „Mit Einladungscode beitreten“ tun beim Antippen nichts.** P46. Die Gruppen-Jagd kommt nach E3 erst später, die Knöpfe stehen trotzdem da. Auch der Text auf dem Spielen-Tab und Tutorial-Schritt 3 versprechen Freunde. Mit P50 ausgeblendet, samt der Frage davor: der Assistent hat jetzt zwei statt drei Schritte. | 2 | behoben, am Emulator bestätigt |
| E-128 | **Auf dem Buchdeckel ist die Schrift kaum zu lesen.** P46: Bandnummer, „Meine Reise“ und die Wörter unter den Zahlen stehen in Lila auf dunklem Lila, sehr klein. Die Farben stammen aus der Vorlage. Gemessen über alle dreizehn Deckel: 1,4 bis 2,9 zu 1. Seit P50 fast weiß und alle 8,5 Punkt groß, mindestens 5,0 zu 1. | 1 | behoben, am Emulator bestätigt |
| E-129 | **Den Namen einer neuen Kategorie schickt der Server nur auf Deutsch.** P48, gemessen an `public.facts`: `kategorie` ist immer das deutsche Label, `_i18n` enthält es nicht. Legt die Redaktion eine Kategorie an, die die App noch nicht kennt, liest ein englischer Nutzer „Raumfahrt“. Die zehn heutigen Kategorien betrifft es nicht, ihre Namen hat die App selbst. Seit P52 steht der Name je Sprache in `_i18n`. | 1 | behoben mit P52, wartet auf die Migration |
| E-130 | **Fünf Kategorien heißen auf dem Server anders als in der App.** P48: Geschichte statt Historisch, Kultur statt Kunst & Kultur, Mythen & Legenden statt Mythos, Geografie & Natur statt Geografie, Kulinarisch statt Kulinarik. Zu sehen ist überall der Name der App. Auffallen würde es, sobald jemand im Redaktionswerkzeug nach „Historisch“ sucht. | 1 | offen, Frage J38 |
| E-131 | **Ein Thema in der Schnitzeljagd auszuwählen ändert nichts.** P50, im Code gesehen. Der Filter vergleicht `genre` mit deutschen Wörtern (`Geschichte`, `Persönlichkeit`), der Server liefert dort eine Kennung in Kleinbuchstaben, und im Seed ist das Feld überall leer. Findet der Filter zu wenig, lässt er ihn weg, ohne etwas zu sagen. Dieselbe Ursache wie E-112. | 2 | behoben mit P51, 16.12.2026 |
| E-132 | **Der Blocksatz reißt große Lücken zwischen die Wörter.** Auf dem Emulator-Bild der Akte aus P50 gesehen. Die PWA setzt Blocksatz zusammen mit `hyphens: auto` (`daily-story.jsx:893`), der Browser trennt lange Wörter. Flutter hat keine Silbentrennung, übernommen wurde nur der Blocksatz (`fact_page.dart`, `library_reader_view.dart`). | 1 | behoben mit P51, 16.12.2026; ein Test findet neuen Blocksatz |
| E-133 | **Ob es ein Rätsel auf Englisch gibt, steht nicht in `public.facts`.** P21: die Liste dort ist immer deutsch. Die Schnitzeljagd kann eine Station wählen, deren Rätsel ein englischer Nutzer nicht lesen kann. Er erfährt es vor Ort und kann überspringen. Seit P52 nennt jedes Rätsel dort seine Sprachen, und die Jagd lässt es weg. | 2 | behoben mit P52, wartet auf die Migration |
| E-134 | **Nach einem Neustart hält die App jedes Rätsel für ungelöst.** P21: `app.puzzle_attempts` ist für sie nicht lesbar, und eine Funktion dafür fehlt. Coins gibt es trotzdem nur einmal. Seit P52 fragt sie `get_my_puzzle_progress()`. | 2 | behoben mit P52, wartet auf die Migration |
| E-135 | **Hinweise auf den Weg zur nächsten Station kommen nicht in der App an.** P21: `app.fact_navigation_hints` ist für sie nicht lesbar und im Seed leer, Preis und Buchung fehlen. Die Pille zeigt immer denselben Satz. Beim Einstellen der Jagd stand trotzdem „Pro Station kannst du Hinweise kaufen“. Der Satz ist weg. Seit P52 kommt der erste, kostenlose Hinweis in beiden Sprachen an. Texte dafür gibt es noch keine (D17). | 2 | behoben mit P52, wartet auf die Migration und auf Texte |
| E-136 | **Die Schnitzeljagd schickt auch zu Rätseln, die man schon gelöst hat.** P21, am Emulator gesehen: Station 1 war sofort erledigt, ohne Coins. Der Generator kennt den Stand nicht, die PWA macht es genauso. | 1 | behoben mit P52, wartet auf die Migration |
| E-137 | **Nach „Zu deinen Themen gibt es hier noch keine Rätsel“ ist die ganze Auswahl weg.** P51, am Emulator gesehen. Die App springt an den Anfang des Assistenten, Schwierigkeit und Dauer sind leer, und die Meldung steht nur 2,8 Sekunden da. Auch „Zurück“ beim Startpunkt leert alles. Die Auswahl bleibt jetzt stehen, nur ein zweiter Tipp auf den Tab leert sie. | 1 | behoben mit P52 |
| E-138 | **Wer im Reisebuch einen gemerkten Fakt am anderen Ende der Stadt öffnet, sieht nach dem Schließen die Karte bei sich selbst.** P09c: die Akte öffnet sich über der Karte, die Karte fährt aber nicht zum Fakt. Man findet ihn dort nur durch Suchen. **Behoben am 16.12.2026 (P53):** die Karte fliegt beim Öffnen zum Fakt, unten steht seine Karte, und sie bleibt dort. Derselbe Flugwunsch wie nach dem Stadt-Intro, kein neuer Vertrag. | 1 | erledigt, Anzeige am Gerät offen |
| E-139 | **Ab dem 1001. Eintrag fehlen gesammelte und gemerkte Fakten.** P52: `max_rows = 1000` in `supabase/config.toml` schneidet jede Antwort ab, und die App las `collected_facts` und `saved_facts` in einem Stück. **Nachgemessen am 16.12.2026 (P53)** an einem lokalen PostgREST 16.1 mit derselben Grenze und einer Tabelle mit 8500 Zeilen: 1000 kommen an, Status 200, kein Hinweis, auch bei `limit=5000`. Es fehlten die **neuesten** Einträge, weil nach Zeit aufsteigend gelesen wurde. **Behoben:** beide Listen blättern über die Fakt-Kennung (`lib/services/supabase/key_pages.dart`) und ordnen danach nach der Zeit. Ein Löschen auf einem zweiten Gerät kostet so keinen anderen Eintrag. `public.facts` blätterte schon. | 1 | erledigt |
| E-140 | **Die Erklärung zu einem gelösten Rätsel sieht man genau einmal.** P52: sie kommt mit der richtigen Antwort. Nach einem Neustart steht nur noch „Gelöst“ da. | 1 | offen, Frage D18 |
| E-141 | **Ohne Netz dreht sich beim Öffnen einer Akte nur der Ladekreis, auch wenn die App den Fakt längst hat.** P52, am Emulator gesehen: die Karte war geladen, Netz aus, Tipp auf den Ballon. `factByIdProvider` fragte jedes Mal den Server, statt zuerst in `allFactsProvider` zu schauen. Die PWA liest aus dem Speicher. **Ursache des endlosen Kreises (P53):** Riverpod wiederholt einen Fehlschlag zehnmal und meldet dabei durchgehend „lädt“, und jeder Versuch enthält noch einmal drei Wiederholungen von `postgrest`. Das sind nach den Wartezeiten im Paketcode rund zwei Minuten, danach stand dort „Fakt nicht gefunden.“. Eine Verbindung, die nie antwortet, hatte gar keine Frist. **Behoben am 16.12.2026:** was die App hat, steht sofort da, und der Server wird daneben einmal gefragt. Sonst kommt nach höchstens 15 Sekunden ein Fehler mit Knopf. Das Reisebuch hing genauso und zeigt jetzt ebenfalls Satz und Knopf. | 2 | erledigt, Anzeige am Gerät offen |
| E-142 | **Nach einem Neustart ohne Netz hat die App keinen einzigen Fakt.** P53, im Code gesehen: `allFactsProvider` hält die Liste nur im Arbeitsspeicher. Karte und Reisebuch bleiben leer, auch Gesammeltes ist nicht lesbar. `offline-and-sync.md` sieht einen Zwischenspeicher für den Faktenkatalog vor, gebaut ist er nicht. Die PWA hat die Lücke auch, ihr Service Worker lässt Supabase aus. | 2 | offen, Frage D19 |
| E-143 | **Eine fremde Einreichung verrät, dass es sie gibt.** P04b, im Test gesehen: `transition_submission` prüft die Version vor dem Besitzer. Wer eine fremde Kennung schon kennt, bekommt „version conflict“ (40001) statt „verboten“ (42501). Inhalte kommen nicht heraus, und die Kennungen sind Zufalls-UUIDs. | 1 | offen, bei der nächsten Änderung an der Funktion mitnehmen |
| E-144 | **In der PWA steht jede Daily-Lösung im Bündel, und ob ein Tipp stimmt, sagt das Handy.** P22, im Code gesehen: `daily-stories.jsx` enthält zu jeder Geschichte `answer`, `daily-story.jsx:617-626` rechnet „richtig“ am Gerät aus, und `api.jsx:170-180` schreibt dieses `correct` so in `daily_answers`, wie es kommt. Wer die Seite öffnet, liest alle Antworten, auch die von morgen. **Im Neubau** wertet nur der Server aus (`submit_daily_action`, `reveal_daily_guess`), die Lösung kommt erst mit der Antwort. | 2 | erledigt im Neubau (P22), in der PWA offen |
| E-145 | **In der PWA kann man die Geschichte von morgen schon heute im Feed lesen.** P22, im Code gesehen: `dailyFeedOrder` (`daily-story.jsx:166-170`) lässt nur heute und Gelesenes weg, also auch geplante Geschichten späterer Tage. Ist sie gelesen, nimmt `dailyStoryLineup` (`:62-66`) am geplanten Tag eine andere. Wer viel liest, hat dann eine andere Geschichte des Tages als alle anderen. **Im Neubau** bleibt, was für später geplant ist, bis zu seinem Tag zu (`private.daily_available`, Test `96_daily_feed`). | 1 | erledigt im Neubau (P22), Regel in D20 |
| E-146 | **Der Rätselfuchs der PWA zählt Lösungen und nicht Rätsel.** P23, im Code gesehen: `huntSolveStop` (`app.jsx:1473-1479`) erhöht `clean_riddles` am Gerät bei jeder richtigen Station ohne bezahlten Hinweis. Eine Rätselkennung wird nicht gemerkt, und ein Rätsel aus der Akte zählt nie, obwohl die Einheit nur „Rätsel ohne große Hinweise“ sagt. **Im Neubau** zählt `private.medal_values` jedes Rätsel einmal, gleich wo gelöst, und nur, wenn Hinweis 2 oder 3 nicht vor der Lösung aufgedeckt war (Test `97_medaillen`). | 1 | erledigt im Neubau (P23) |
| E-147 | **Die Medaillen der PWA glauben dem Gerät.** P23, im Code gesehen: `factMedalStats` (`medals.jsx:47-80`) rechnet aus `Storage`, also aus dem, was im Browser liegt, auch für Gäste. Früh und spät nimmt es `new Date(at).getHours()`, die Uhr und Zeitzone des Geräts: wer die Uhr verstellt, wird Frühaufsteher. **Im Neubau** entscheidet nur der Server, aus bestätigten Sammlungen, zur Bestätigungszeit in der Zeitzone der Stadt (`private.medal_values`). Gäste sehen einen Satz statt der Medaillen (J42). | 2 | erledigt im Neubau (P23) |
| E-148 | **Zwei Medaillen der PWA kann in Version 1 niemand verdienen.** P23: Teamspieler zählt Gruppenrunden, die es in Version 1 nicht gibt (E3). Fußgänger zählt Kilometer, die nur der Browser misst (`Storage.getStat('km')`); der Server kennt keinen Weg und soll ohne Entscheidung auch keinen speichern. **Im Neubau** stehen beide als Entwurf im Katalog und erscheinen erst, wenn jemand sie hat, wie bei E-95. | 1 | nach Empfehlung, J42 |
| E-149 | **In der PWA kann eine Medaille wieder verschwinden.** P23, im Code gesehen: `factMedalList` rechnet bei jedem Aufruf neu. Fällt ein Zähler, etwa weil der Browserspeicher geleert wurde, fällt die Stufe mit. **Im Neubau** steht die Stufe in `user_medals` und steigt nur (Test `97_medaillen`). Ausnahme ist der Stadtkenner, der bleibt wie in der PWA ein Anteil am heutigen Katalog (J42). | 1 | erledigt im Neubau (P23) |
| E-150 | **Die Wochenrangliste der PWA wechselt nicht am Montag um Mitternacht, sondern ein bis zwei Stunden später.** P24, im Code gelesen: `get_leaderboard` und `get_my_rank` filtern mit `date_trunc('week', now())` (`03_Backend/supabase-schema.sql:386`, `:456`), also in der Zeitzone der Datenbanksitzung, bei Supabase UTC. Wer in München am Montag um 0:30 sammelt (Sonntag 23:30 UTC), zählt in die alte Woche. Grill R7-9 verlangt den Montag-Reset je Stadt. **Im Neubau** beginnt die Woche Montag 0 Uhr in `app.cities.timezone`, auch über die Zeitumstellung (Test `98_rangliste`, Abschnitt 1 und 2). | 2 | erledigt im Neubau (P24) |
| E-151 | **`get_my_rank` der PWA nimmt die Kontokennung vom Gerät.** P24, im Code gelesen: `get_my_rank(p_user_id, p_city, p_period)` (`supabase-schema.sql:443`) ist `SECURITY DEFINER`, prüft `auth.uid()` nicht und gehört damit in die Reihe von E-52: jeder erfährt Platz und, über die Nachbarn, die Punkte jedes Kontos. **Im Neubau** nimmt `get_my_ranking` keine Kennung, das Konto kommt aus dem Token; `anon` darf die Funktion nicht ausführen (Test `98_rangliste`, Abschnitt 5 und 6). | 2 | erledigt im Neubau (P24) |
| E-152 | **Unter einer Stadtliste zeigt die PWA den Wochenplatz global.** P24, im Code gelesen: `myRank` kommt immer aus `getMyRank('global','weekly')` (Planungsdokument `2026-05-13-ranking-backend-design.md:219`), die Zeile darunter heißt deshalb „Dein Rang (global, diese Woche)“ (`screen-profil.jsx:206-222`). Wer „Berlin, Gesamt“ wählt, sieht unter der Berliner Liste einen Platz aus einer anderen Liste. **Im Neubau** gehört der eigene Platz zur gewählten Liste, die Zeile heißt „Dein Rang“. Die Pille im Reisebuch bleibt wie in der PWA global, Woche. | 3 | erledigt im Neubau (P24) |
| E-153 | **Was der Tagesballon der PWA erklärt, hört ein Screenreader nie.** P54, im Code gelesen: die Sprechblase „Jeden Morgen schwebt hier eine neue Geschichte. Tipp drauf!“ steht in einem `span` mit `aria-hidden="true"` (`daily-story.jsx:289`), ebenso das Schild „Heute“/„Mehr“. Wer nicht sieht, hört nur „Geschichte des Tages öffnen“ und erfährt nie, dass jeden Morgen eine neue kommt. **Im Neubau** sagt der Ballon je Zustand, was er tut (`daily.balloon.aria`, `ariaMore`, `ariaDone`). Seit P56 ist jede Blase ein eigener Knoten mit `liveRegion`, der beim Erscheinen vorgelesen wird, schon im ersten Bild der Einblendung (`Opacity` mit `alwaysIncludeSemantics`, sonst fehlt der Knoten bei Deckkraft 0). Mit Screenreader bleibt die Blase stehen, solange der Ballon steht, statt nach 3,5 oder 6,5 s zu verschwinden (WCAG 2.2.1). Test: `map_daily_balloon_test.dart`, Gruppe „Sprechblasen (P56)“. | 3 | behoben (P56) |
| E-154 | **Der Neubau hielt eine negative GPS-Genauigkeit für sehr genau, und der hüpfende Ballon war bei Gleichstand nicht festgelegt.** P17, beim Zusammenlegen der Nähe-Regeln gefunden, ein Fehler des Neubaus und nicht der PWA (der Browser liefert keine negative `accuracy`). Erstens: Tipp (`fact_collect_decision.dart`, `accuracy > CollectAttempt.maxAccuracyMeters`) und Ankunft (`fact_collect_overlay.dart`, `accuracyInMeters <= 30`) ließen `-1` durch, `CollectAttempt.precheck` (`collect_attempt.dart:80-82`) lehnt es ab; iOS meldet eine ungültige Ortung laut Apple-Dokumentation mit negativer `horizontalAccuracy` (am Gerät nicht gemessen). Folge wäre ein Münzflug mit anschließender Ablehnung gewesen. Zweitens: `factProximityOf` sortierte mit `List.sort`, das keine Stabilität zusagt; in der Mutationsprobe mit 40 gleich weiten Fakten gemessen instabil, während `pickNextFact` immer den früheren nahm. **Jetzt** prüft `FactCollectLimits.isAccurateEnough` an beiden Stellen wie der Precheck, und `factsInProximity` sortiert bei Gleichstand nach Eingabe-Reihenfolge (`discovery/domain/fact_proximity_rules.dart`). Tests: `fact_proximity_rules_test.dart`, `fact_collect_decision_test.dart` („E-154“). | 3 | behoben (P17) |
| E-155 | **Auf der Anmeldung nahm nur die Textzeile einen Tipp an, nicht das Feld drumherum.** P20, mit `meetsGuideline(iOSTapTargetGuideline)` gemessen: die Eingabefelder für E-Mail und Passwort waren als Tippfläche 20 Pixel hoch, obwohl die Box 46 misst; „ZEIGEN“ war 37 × 13 Pixel, der Link „Konto erstellen“ 18 Pixel hoch. Apple verlangt 44. Die Bauweise kommt aus der PWA: dort trägt die Box um das `input` den Innenabstand `13px 14px` (so in `AuthField` vermerkt), und ein Tipp auf einen solchen Rand fokussiert im Browser nichts; in der PWA selbst nicht nachgeprüft. **Jetzt** trägt das Feld seinen senkrechten Innenabstand selbst (`AuthField`, gilt auch für Registrierung und neues Passwort), „ZEIGEN“ bekommt über `AuthField.trailingTapArea` mindestens 44 × 44 ohne sichtbare Verschiebung, der Link 13 Pixel unsichtbaren Rand oben und unten. Test: `login_page_test.dart`, „Barrierefreiheit (P20)“. Nicht gemessen: Benutzername und Stadtwahl der Registrierung (P57). | 3 | behoben (P20) |
| E-156 | **Auf der Registrierung nahm wieder nur die Textzeile einen Tipp an.** P57, gemessen wie E-155: das Feld für den Benutzernamen war als Tippfläche 20 Pixel hoch, die Stadtsuche 18, das „×“ zum Leeren 9 × 21 Pixel, der Link „Anmelden“ 18 hoch. Gleiche Bauweise wie `AuthField` vor E-155 (Innenabstand an der Box, nicht am Feld). **Jetzt** trägt jedes Feld seinen Innenabstand selbst und misst 48, „×“ und Link haben eine unsichtbare 48er Fläche. Dabei gemessene Farbfehler der Quelle, gleich behoben: Münzzahl der Coin-Pille `#F5C518` auf hellem Grund (1,6 : 1), Zusatz „· OPTIONAL“ mit `opacity: 0.5` (2,0 : 1), Leerplatz im Regal (2,2 : 1). Test: `signup_page_test.dart`, „Barrierefreiheit (P57)“. | 3 | behoben (P57) |
| E-157 | **Der Medaillentest hing an der Uhrzeit.** `97_medaillen.test.sql` bestätigte einen Fund mit `clock_timestamp()`; lief die CI nach 22 Uhr Berliner Zeit, zählte er als Nachteule und zwei Prüfungen fielen (PR #50, 18.12.2026, 22:15 Uhr). Tagsüber unsichtbar. **Jetzt** haben erster Eintrag und Bestätigung feste Zeiten wie der Rest der Datei; lokal um 22:30 Uhr grün. Regel für neue Tests: keine Uhr in Daten, die eine Tageszeit-Regel auswertet. | 2 | behoben (P57) |
| E-158 | **Die gespeicherte Jagd hing nicht am Konto.** Im Neubau gefunden beim Bau von P21b: `fact_active_challenge` war ein Schlüssel für das ganze Gerät, wie in der PWA (`storage.jsx:190-192`). Solange niemand fortsetzen konnte, fiel das nicht auf. Mit dem Fortsetzen hätte ein zweites Konto (oder der Gast) nach einem Neustart die Jagd des ersten übernommen, sobald dessen Sitzung ohne Abmelden in der App endete, etwa durch einen abgelaufenen Token. Zweiter Teil: eine unlesbare Nutzlast wurde verworfen, aber nie gelöscht, und bei jedem Start erneut gemeldet. **Behoben mit P21b:** Schlüssel je Konto (`fact_active_challenge.<Konto>`, der Gast unter dem alten), dasselbe Muster wie die Sammlung (P09b, E-100); das Abmelden löscht nur noch die Jagd des verlassenen Kontos, nicht die des Gastes; der Speicher löscht, was er verwirft. | 2 | behoben (P21b) |
| E-159 | **Nach einem Kontowechsel liefen Aufrufe des alten Kontos unter der neuen Sitzung weiter.** Im Neubau gefunden mit P59, je Fall mit „A, Abmelden, Gast“ und „A direkt auf B“ gemessen (`test/app/account/account_switch_test.dart`, sechs rote Tests). (1) `collectionSyncProvider`: die Schleife über offline Gesammeltes prüfte nach dem Lesen nie mehr, wessen Sitzung gilt; `record_offline_collection` trägt keine Kennung, der Rest der Funde von A wäre B gutgeschrieben worden. (2) `SavedFactsNotifier`: änderte A eine Merkung, während die erste Abgabe unterwegs war, schickte die Schleife die zweite nach dem Wechsel unter der neuen Sitzung (`set_saved` ohne Kennung). (3) `huntResumedProvider`: die Meldung „Jagd fortgesetzt, Station x von y“ hing an keinem Konto und blieb stehen. **Behoben mit P59:** (1) und (2) vergleichen vor jedem weiteren Aufruf ihr Konto mit dem Kontoschlüssel (nicht nur `ref.mounted`, ein `autoDispose`-Notifier wird später entsorgt, als der Wechsel gilt); (3) beobachtet `huntAccountProvider`. Alle anderen 19 kontobezogenen Zustände hingen schon am Konto, Inventur in `docs/rebuild/p59-kontowechsel.md`. | 2 | behoben (P59) |
| E-160 | **Die Lese-Serie der PWA steht morgens auf 0 und bricht beim Wiederlesen.** In der Quelle gefunden mit P60. (1) `if (!days.has(today)) return 0` (`screen-profil.jsx:1474`, `screen-map.jsx:916`): vor der ersten Geschichte des Tages zeigt sie 0, obwohl `profil.streakSub` erst einen ausgelassenen Tag als Ende nennt. (2) `markRead` entfernt den alten Eintrag derselben Geschichte (`storage.jsx:258-262`); wer heute die Geschichte von gestern noch einmal liest, verliert gestern. Im Neubau merkt `fact_read_days` Tage statt Geschichten, und die Serie zählt bis gestern, solange heute nicht vorbei ist (`reading_streak.dart`, Tests in `reading_streak_test.dart`). | 2 | behoben (P60) |
| E-161 | **Das Vorlese-Tempo der PWA zeigt „Langsam“, wenn normal vorgelesen wird.** In der Quelle gefunden mit P61, aus dem Quelltext abgeleitet. Die Auswahlliste (`screen-profil.jsx:2081-2093`) hat die Werte `0.85`, `1.0` und `1.25`, der Zustand ist die Zahl aus `getAudioRate` mit Rückfall `1.0`, also `1`. React vergleicht als Text, findet „1“ unter den Optionen nicht und zeigt die erste. Wer „Normal“ wählt, speichert wieder `1` (`parseFloat`), und die Liste springt zurück. Dazu nimmt `getAudioRate` jede gespeicherte Zahl ungeprüft. Im Neubau ist das Tempo ein Wertebereich mit drei Stufen (`SpeechTempo`), ein gespeicherter Wert wird auf die nächste gerundet, und ein Test prüft, dass ohne Eintrag „Normal“ gewählt ist. | 3 | gebaut (P61) |
| E-162 | **Die Medaillen-Extras der PWA erreichen niemanden oder sagen das Falsche.** In der Quelle gefunden mit P62. (1) Die Vitrine liegt nur im Gerät (`Storage.setShowcase`), obwohl der Server `app.user_medal_showcase` und `set_showcase_medal` hat; andere sehen sie nie. (2) Die Ranglistenzeile liest `x.id` (`rnkRowShowcase`, `screen-profil.jsx:9`), der Server schickt `key`: fremde Vitrinen bleiben leer. (3) Kommen mehrere Aufstiege auf einmal, zeigt der Hinweis nur den letzten (`fresh[fresh.length - 1]`, `app.jsx:285`), die anderen gelten trotzdem als gesehen. (4) Der Hinweis prüft nur bei geänderter Sammlung (`[collectedFacts, lang]`, `app.jsx:294`); ein Rätsel-Aufstieg kommt erst beim nächsten Sammeln. (5) Der Stempel sagt „Stadt komplett“ ab 80 Prozent. Im Neubau: Vitrine auf dem Server, `key`, alle Aufstiege nacheinander nach jedem Serverstand, Stempel „Stadtsiegel“ (J54). Tests in `medal_flair_test.dart` und `showcase_card_test.dart`. | 2 | behoben (P62) |
| E-163 | **Der Stufenname auf der Medaillenkarte war in hellem Design unlesbar.** Im Neubau gefunden mit P62, aus P23 übernommen: Text in der Stufenfarbe wie `color: c` in `ProfMedalBoard`, gemessen Silber `#8E9AA6` auf `#F5EDD8` 2,46 : 1, Bronze 3,28 : 1 bei 12 px. Die bisherigen Tests prüften den Kontrast nur ohne verdiente Stufe. Jetzt `ink2`; die Farbe tragen Kreis und Rand. Prüfung in `showcase_card_test.dart`, hell und dunkel. | 3 | behoben (P62) |
| E-164 | **„Schon gelesen“ der PWA verschwindet in jeder Stadt ohne Willkommens-Intro.** In der Quelle gefunden mit P63. Der Buchdeckel zeigt `DailyReadList` nur bei `{introKey && …}` (`screen-wallet.jsx:583`), weil er den Schlüssel aus `CITY_INTROS` als Stadtnamen weiterreicht. Eine Geschichte des Tages aus einer Stadt ohne Intro bleibt so für immer unsichtbar, obwohl sie gelesen ist. Im Neubau hängt die Liste an der Kennung der Stadt (`app.cities`), nicht am Intro. Tests in `daily_read_providers_test.dart` und `collection_page_test.dart`. | 3 | behoben (P63) |
| E-165 | **„Auf der Karte suchen“ der PWA sucht nicht.** In der Quelle gefunden mit P63. Der Knopf der Lücken-Zeile ruft nur `onNav('map')` (`screen-wallet.jsx:247`); die Karte bleibt, wo sie war. Wer in München den Band Göttingen offen hat, sieht keine der fehlenden Geschichten. Im Neubau fliegt die Karte zum Mittelpunkt der Stadt, dann wechselt der Reiter (J55). Test in `library_links_test.dart`. | 3 | behoben (P63), J55 |
| E-166 | **Kontrast und Tippfläche im Reisebuch, gefunden beim Bau von P63.** (1) Die goldenen Zahlen in den Chips der Kapitel-Kopfkarte (`#FFE066` wie `:679-681` der Quelle) messen auf dem Münchner Verlauf 3,7 bis 4,2 : 1 bei 11 px; jetzt Weiß wie die Zahlen im Regal (J47). (2) Der Knopf „Alle Kapitel“ am Deckel war 47 Pixel hoch, unter den 48 aus J46; die bisherigen Tests prüften ihn ohne angeschlossenen Weg, also ohne Tippaktion. (3) Der Knopf der Lücken-Zeile in der Quelle, Weiß auf `#FF6B3D`, misst 2,8 : 1; hier `redFill`. Prüfung in `library_chapters_view_test.dart` und `library_cover_view_test.dart`. | 3 | behoben (P63) |
| E-167 | **Die Reiseliste der PWA verschluckt Städte ohne Intro.** In der Quelle gefunden mit P64. Gemerkt wird jede Stadt einer Tagesgeschichte (`daily-story.jsx:668-672`), die Liste „Deine Reiseliste“ zeigt aber nur Städte mit Intro (`.filter(c => CITY_INTROS[c])`, `:979`). Wer eine Stadt ohne Intro merkt, sieht sie nie wieder und kann sie auch nicht mehr herausnehmen. Hier steht jede Stadt da; ohne Intro fliegt die Karte hin. Prüfung in `daily_page_p64_test.dart`. | 2 | behoben (P64) |
| E-168 | **Die Reiseliste der PWA überlebt das Abmelden.** In der Quelle gefunden mit P64. `fact_trip_wishlist` fehlt in `clearUserScope` (`storage.jsx:99-103`); der Nächste am selben Gerät sieht die Reiseziele des Vorgängers. Hier je Gast oder Konto (`fact_trip_wishlist.<Konto>`), das Abmelden löscht die des Kontos (`accountScopedKeys`). Prüfung in `account_data_wipe_test.dart`, Übergabe beim Anmelden J56. | 2 | behoben (P64) |
| E-169 | **„Hast du schon vor Ort gesammelt“ ist zu blass.** In der Quelle gemessen mit P64: Grün `#16A34A` auf Creme `#FDF5E8` misst 3,0 : 1 bei 14 px (`daily-story.jsx:901`). Hell jetzt `#166534` (6,6 : 1), dunkel bleibt das Grün (5,7 : 1 auf `#13100E`). Prüfung in `daily_page_p64_test.dart`, hell und dunkel. | 3 | behoben (P64) |
| E-170 | **Der Rückfall bei Kachelfehlern ist nicht baubar, und in der Quelle hat er einen Fehler.** Gefunden mit P65. `maplibre_gl` meldet kein Fehlerereignis: weder 0.26.2 noch 0.27.0 kennen im Plattformkanal einen Rückruf für Kachel- oder Stilfehler (`method_channel_maplibre_gl.dart`, nur Kamera, Stil geladen, Klicks, Leerlauf). Ohne Ereignis gibt es nichts zu zählen, „dreimal in 10 s“ (`screen-map.jsx:2966-2985`) bleibt ungebaut. Der Fehler der Quelle: ihr Rückfall setzt immer den **hellen** Stil (`makeMapStyle(false)`), wer dunkel fährt, bekommt nach drei Fehlern eine helle Karte unter dunklem Rahmen. Wer ihn später baut, lädt den Stil zum Theme neu (`factMapStyleAssetFor`). | 3 | offen, wartet auf ein Fehlerereignis im Paket |
| E-171 | **Die PWA rahmt einen Ballon, auf den unten nichts zeigt.** In der Quelle gefunden mit P65. `mapCardFact = mapTeaserFact \|\| nearbyFact` (`screen-map.jsx:4955-4958`) kennt die Geschichte des Tages nicht; steht sie unten statt der Fakten-Karte, trägt der nächste Fakt trotzdem den Ring. Gebaut: der Ring hängt an dem, was `FactCollectOverlay` unten wirklich zeigt (Karte oder Pille), sonst an keinem Ballon. Test in `fact_collect_overlay_test.dart`. | 3 | behoben (P65) |
| E-172 | **Die Stadtkugeln der PWA kennen nur fest verdrahtete Städte und zählen nach Nähe.** In der Quelle gefunden mit P65. Gezeichnet wird je Eintrag von `PILOT_CITIES` (`screen-map.jsx:341-353`, `:3659`), gezählt aber über `mapNearestCity` aus `CITIES` ohne Entfernungsgrenze (`:356`, `:3653-3657`): eine Geschichte weit weg von jeder Stadt zählt bei der nächsten mit, eine Stadt außerhalb der Liste bekommt keine Kugel. Gebaut: jede Stadt vom Server mit Mittelpunkt und mindestens einer Geschichte, gezählt wie im Städte-Blatt (`cityStoryCountsProvider`). | 3 | behoben (P65) |
| E-173 | **Der Tipp auf eine Stadtkugel fliegt hin und wird zurückgeholt.** In der Quelle gefunden mit P65. `flyTo` ohne `setCamMode('free')` (`screen-map.jsx:3663-3667`): folgt die Kamera dem Nutzer, zieht die nächste Ortung sie aus der Stadt zurück. Das Städte-Blatt derselben Quelle setzt den Modus (`:4707-4714`). Gebaut: die Kugel nimmt den Flug des Städte-Blatts (`MapFlightToPlace`, Zoom 14,5 statt 15, ohne Neigung 60). Dazu läuft `clusterBob` in der Quelle auch bei „Bewegung reduzieren“; hier steht die Kugel dann still. | 3 | behoben (P65) |
| E-174 | **Der Creator-Entwurf der PWA überlebt das Abmelden.** In der Quelle gefunden mit P66. `fact_creator_draft` (`screen-creator.jsx:18`) liegt ohne Konto im Gerät und fehlt in `clearUserScope` (`storage.jsx:99-103`): wer sich nach jemand anderem anmeldet, sieht dessen Titel, Text und Quelle. Gebaut: Entwurf unter `fact_creator_draft.<Konto>`, in `accountScopedKeys`; Tests in `account_data_wipe_test.dart` und `account_switch_test.dart`. | 2 | behoben (P66) |
| E-175 | **Die PWA meldet Erfolg, bevor der Server etwas weiß, und reicht doppelt ein.** In der Quelle gefunden mit P66. `onFactCreated` ruft `Api.addUserFact` ohne `await` und ohne Fehlerprüfung (`app.jsx:1289`), der Entwurf ist da schon gelöscht (`screen-creator.jsx:202`) und der Dank angezeigt. Ging die Anfrage verloren, ist die Geschichte weg. Gegen Doppeltipps hilft nur eine Sperre von 1,5 s (`:208`), ohne Kennung. „Meine Geschichten“ liest nur das Gerät und zeigt „In Prüfung“ für immer. Gebaut: `save_submission` und `transition_submission` mit Kennungen, die am Entwurf hängen; Entwurf erst nach der Antwort weg; Liste vom Server. Tests in `creator_providers_test.dart`. | 2 | behoben (P66) |
| E-176 | **Die Koordinaten im Creator der PWA stimmen nur nördlich und östlich.** In der Quelle gefunden mit P66. `{fmtCoord(lat)}° N · {fmtCoord(lng)}° E` (`screen-creator.jsx:304`) schreibt südlich des Äquators „-33.9249° N“. Gebaut: Betrag mit S und W (`creatorCoordinates`). | 3 | behoben (P66) |
| E-177 | **Der Creator der PWA verspricht Münzen, die es nicht gibt.** In der Quelle gefunden mit P66. „Fakt freigegeben: +12“, „Mit Quelle: +5“ (`creator.baseCoins`, `creator.sourceCoins`, `crEconomy`), der Hinweis in „Meine Geschichten“ verspricht dazu XP. Auf dem Server gibt es keine Belohnung für Einreichungen (`20261023124500_discovery_rewards.sql:3`). Gebaut: keine Münzzeile, eigene Texte (J59). | 2 | behoben (P66), Wortlaut J59 |
| E-178 | **Die Kontrastprüfung der Tests maß Text, der gar nicht zu sehen ist.** Gefunden mit P66 in `test/support/text_contrast.dart`. Der Creator-Hinweis schiebt im Profil den Wahlchip „Hell“ auf 836 bis 854 Pixel, der Scrollbereich schneidet bei 767 ab, darunter liegt die Tab-Leiste. Die Prüfung nahm deren Pixel als Grund und meldete „1.59 statt 4.5, Schrift #FFFFFF auf #D6CCBE“ (`profile_passport_test.dart`, P62). Behoben: Text, den ein Vorfahr beim Malen ganz wegschneidet, wird nicht gemessen; teilweise sichtbarer Text weiter. Belegt mit `text_contrast_clip_test.dart` (rot vor der Änderung). | 3 | behoben (P66) |
| E-179 | **Die PWA zahlt Level-Münzen je Browser, nicht je Konto, und der Client nennt den Betrag.** In der Quelle gefunden mit P44a. Was gezahlt ist, steht nur in `localStorage` (`level_paid`, `app.jsx:303-307`); neues Gerät, geleerter Speicher oder ein zweiter Browser zahlen alle erreichten Level noch einmal. Gebucht wird über `Api.addCoins(userId, n)` (`app.jsx:1336-1339`, `api.jsx:188-189`), also mit Konto und Betrag aus dem Client. Gebaut: je Level ein Anlass auf dem Server, ausgelöst vom XP-Zuwachs, einmal je Konto und Level (`reward_source_level_once`, `level_up:<n>` im Journal), Nachzahlung einmal in der Migration. Belegt in `99_kiosk.test.sql`; Mutationsprobe ohne die Prüfung „schon gezahlt“ bricht am Schlüssel ab. | 2 | behoben (P44a) |
| E-180 | **Der Kiosk der PWA kauft nur im Gerät.** In der Quelle gefunden mit P44a. Preis, Mindestlevel und Stadt-Bedingung prüft nur der Client (`kiosk.jsx:107-124`, `screen-profil.jsx:520-527`); der Besitz liegt in `localStorage` (`kiosk_owned`, `storage.jsx:153`) und geht beim Gerätewechsel verloren. Der Abzug am Server ist `Api.addCoins(userId, -cost)` in `try {} catch {}` ohne `await` (`app.jsx:1327-1333`): scheitert er, behält das Konto die Münzen und das Gerät das Teil. Gebaut: `buy_cosmetic_item` mit Serverpreis, abweichender angezeigter Preis wird abgelehnt, Journal, Guthaben und Besitz in einer Transaktion, wiederholbar je Operation. Belegt in `99_kiosk.test.sql`; Mutationsprobe ohne Preisvergleich macht vier Tests rot. | 2 | behoben (P44a) |
| E-181 | **Der Level-Hinweis der PWA zeigt nur das letzte Level und überschreibt Medaillen.** In der Quelle gefunden mit P44b (`app.jsx:299-316`). Steigt man über zwei Level, nennt der Hinweis nur das höchste und zählt die Münzen aller Level zusammen. Er schreibt in denselben Platz wie der Medaillen-Hinweis (`setMedalToast`) und verdrängt einen, der gerade steht. „ · +N Coins“ ist fest verdrahtet. Gebaut: ein Hinweis je Level mit den Münzen, die der Server für genau dieses Level gezahlt hat, in einer eigenen Schlange, die wartet, solange ein Medaillen-Hinweis steht; Münzen über `kiosk.price`. Belegt in `level_up_toast_test.dart` und `kiosk_providers_test.dart`. | 3 | behoben (P44b) |
| E-182 | **Gekaufte Teile wirken im Neubau noch nirgends.** Gefunden mit P44b. Kauf und Auswahl liegen am Server, aber keine Figur, keine Karte, kein Reisebuch und kein Profil liest `get_my_customization`. Die Unterzeilen der PWA-Kategorien („auf der Karte“, „im Reisebuch“) wären deshalb Versprechen, die die App nicht hält (wie E-44). Gebaut: ein ehrlicher Satz statt der Unterzeilen (`kiosk.effectsLater`). Die Wirkung folgt mit P44c; Frage J60. **P44c (19.12.2026):** Figur, Profilrahmen und Titel lesen die Auswahl (`equippedItemKeysProvider`), unter Avatar und Profil steht wieder die Unterzeile der PWA; Spur, Funkeln, Einband und Sticker folgen mit P44d, dort steht `kiosk.notVisibleYet`. | 2 | teilweise behoben (P44c), Rest P44d |
| E-183 | **Die 3D-Figur des Neubaus kann keine Kleidung tragen.** Gefunden mit P44b. `assets/avatar/tourist-character.js` hat 564 Zeilen, die Fassung der PWA 1652; `setOutfit` und die Kleidermodelle fehlen. Anprobieren ist deshalb in 2D gebaut (Farbe, Zeichen, Verlauf an der Figur). Nachbau in P44c. **P44c (19.12.2026):** `setShirt` und `setOutfit` nach der PWA nachgebaut, nur was am Großkopf-Entdecker wirkt (sieben Kopfmodelle, Brille, Entdecker-Mantel, Umfärben von Hemd, Rucksack und Schal); `index.html` prüft Platz, Modell und Farben, `avatarSetOutfitScript` schickt nur Modell-`enum` und Zahlen. Karte und Kiosk-Anprobe tragen die Kleidung. Belegt in `avatar_bridge_test.dart` (Vertrag zu beiden Assets, jedes Modell), `avatar_outfit_composition_test.dart`, `kiosk_page_test.dart`; JS geprüft mit einem Rauchtest in Node gegen das echte `three.min.js` ohne WebGL (58 Prüfungen), am Gerät noch nicht gesehen. | 2 | behoben (P44c), Gerät offen |
| E-184 | **Gäste erreichen `get_kiosk` nicht.** Gefunden mit P44b. Die Funktion ist für Gastkonten geschrieben, aber ein Gast der App hat keine Sitzung. Gebaut: Katalog im Bundle, per Test gleich mit der Migration (Schlüssel, Fach, Preis, Mindestlevel, Reihenfolge). Frage D30. | 3 | umgangen, D30 |
| E-185 | **Der Kiosk der PWA kennt keinen geänderten Preis, kein fehlendes Netz und keine Ablehnung.** In der Quelle gefunden mit P44b (`screen-profil.jsx:520-540`). Der Kauf rechnet im Gerät und meldet nur Erfolg. Gebaut: `40001` lädt neu und nennt den neuen Preis, ohne Antwort bleibt die Operation stehen und „Noch einmal versuchen“ schickt dieselbe, jede Ablehnung sagt, dass nichts abgebucht wurde. Belegt in `kiosk_page_test.dart` und `kiosk_providers_test.dart`. | 3 | behoben (P44b) |
| E-186 | **Die gewählten Filterknöpfe der Rangliste fallen knapp unter 4,5 : 1.** Gemessen mit P44c (`specifiedTextContrastGuideline` in `leaderboard_section_test.dart`): „Woche“ `#846500` auf `#F4E7C7` 4,45 : 1, „Global“ `#C02E0A` auf `#FAD9C7` 4,35 : 1, beide 13 px fett. `goldText` und `redText` aus P57 sind gegen `surface2` gemessen, nicht gegen den getönten Grund des gewählten Knopfs. Nicht in P44c behoben (Farbe des gewählten Zustands, J45/J47); der neue Test prüft nur den Titel. **P67:** auf dem echten Grund im Profil (`surface2`) noch knapper, „Woche“ 4,19 und „Global“ 4,05; dunkel „Global“ `#F2522A` 4,05. Gebaut: die Schrift des gewählten Knopfs über `readableInkOn` gegen den Schleier über `bg`, `surface` und `surface2`: Gold hell `#7D6000`, Rot hell `#AD2909`, Rot dunkel `#F3633F`, Gold dunkel unverändert; Schleier und Rand bleiben. Geprüft jede Wahl auf `bg` und `surface2`, hell und dunkel. | 3 | behoben (P67) |
| E-187 | **`setOutfit` der PWA räumt das gemeinsame Umrissmaterial weg und lässt Hemd-Materialien liegen.** In der Quelle gefunden mit P44c (`tourist-character.js:1449`, `:1492-1498`, e24d67d). Wer ein Teil ablegt, entsorgt mit ihm das Umrissmaterial, das alle anderen Teile teilen; three.js baut es beim nächsten Bild neu. `setShirt` klont bei jedem Wechsel ein Material und entsorgt das alte nie, erkennt Hemdflächen über `getHex()` statt über einen Farbvergleich. Gebaut: Hülle bleibt bis `dispose()`, kein Klonen (der Entdecker hat je Fläche ein eigenes Material), `Color.equals`. Keine sichtbare Wirkung, nur Speicher und Arbeit je Bild. | 4 | behoben (P44c) |
| E-188 | **Der Zurück-Link auf dem Deckel ist im Einband Leinen zu blass.** Gemessen mit P44d (`expectMeetsGuidelines` in `library_cover_view_test.dart`): Weiß zu 60 Prozent (`screen-wallet.jsx:512-518`) auf dem hellen oberen Rand der Illustration, 3,6 : 1 bei 12 px. In Stadtfarben reichte es, weil deren `colorLt` dunkler ist. Gebaut: `smallTextColor` (Weiß zu 85 Prozent) wie die kleinen Zeilen seit J36, auf jedem Deckel. | 3 | behoben (P44d), J62 |
| E-189 | **Die PWA dunkelt helle Einbände zu wenig ab.** In der Quelle gefunden mit P44d (`wltCity`, `screen-wallet.jsx:197-209`): fest 35 Prozent, beim Leinen `#8C8472`, Weiß darauf 3,7 : 1, in den Chips der Kapitel-Kopfkarte 3,1 : 1; gerade die weiße Schrift, für die sie abdunkelt, bleibt zu blass. Gebaut: ab 35 Prozent in Schritten von 5 weiter, bis Weiß 6 : 1 erreicht (4,5 und 5,5 reichten in den Chips nicht), Leinen wird `#615B4F`, Goldschnitt bleibt bei 35 Prozent. Belegt mit den vier Prüfungen je Einband auf Deckel, Kapitel und Rücken. | 3 | behoben (P44d), J62 |
| E-190 | **Der Leser verfehlt die Kontrastprüfung schon in Stadtfarbe.** Gefunden mit P44d: der Leser hatte keinen Kontrasttest. Gemessen: „ZURÜCK“ Weiß auf `#F95E31` 3,15 : 1, Seitenzahl `#8A6A3F` auf Papier 3,9 : 1; im dunklen Theme Kategorie, Titel und Initiale in Stadtfarbe auf dunklem Papier (im Einband Leinen 2,2 bis 2,6 : 1, in Münchens Blau ebenso durch). P44d prüft nur, dass ein Einband nichts schlechter macht als die Stadtfarbe. Braucht eine Farbentscheidung für Schrift in Stadtfarbe auf dunklem Papier (J45/J47). **P67:** volle Prüfung über alle 12 Städte, die Vorgabe und 4 Einbände, hell und dunkel, mittlere Seite mit allen vier Absätzen. Gemessen außerdem „VORHERIGE“ 3,16 und „NÄCHSTE“ 3,74 (Weiß auf dem Verlauf der Quelle), Seitenzahl dunkel 3,8, Initiale dunkel bis 1,25. Gebaut: Verlauf der drei Knöpfe `#DC360D` (`redFill`, J45) nach `#B82707`; Seitenzahl `#7C5F39` hell, `#967952` dunkel (je 4,6), Balken bleibt; Kategorie, Titel und Initiale über `readableInkOn` (J64), im hellen Theme unverändert. | 2 | behoben (P67), J64 |
| E-191 | **Weiß auf dem Orange des Intro-Knopfs, und die Prüfung übersieht Verläufe.** Gemessen mit P67 (`city_overview_sheet.dart`, Knopf „Stadt-Intro ansehen“): Verlauf `#E8380D` nach `#F07A2A`, Weiß am orangen Ende 2,8 : 1, unter 3 : 1 für große Schrift (15 px `w900`). `specifiedTextContrastGuideline` nimmt die häufigste Farbe um den Text als Grund und ließ den Knopf durch. Gebaut: Ende `#D86E26` (10 Prozent dunkler, 3,4 : 1), J64; der Test prüft jede Stützstelle des Verlaufs. Die Prüfung selbst blieb in P67, wie sie war. P68 baut sie um: Text auf einem Verlauf wird gegen jede Farbe des Verlaufs unter seinen Glyphen gemessen (`p68-verlaeufe.md`, Test `text_contrast_gradient_test.dart`); der Intro-Knopf misst darin 3,69. Gefunden damit E-197 bis E-199. | 3 | behoben (P67, P68), J64 |
| E-192 | **Weiß auf Markenrot an Stellen, die `redFill` (J45) nicht erreicht hatte.** Gemessen mit P67: „Zurück“ am Startpunkt der Jagd, gewählte Themen-Kachel der Jagd und „Du“ im Level-Pfad, jeweils Weiß auf `#E8380D`, 4,20 : 1. Gebaut: `red` nach `redFill` (`hunt_start_point_view.dart`, `challenge_genre_filter.dart`, `level_path_sheet.dart`). | 3 | behoben (P67) |
| E-193 | **Halbtransparentes Weiß auf Rot.** Gemessen mit P67: Zähler „1/2“ der Kopfblase der Jagd Weiß 70 % auf `#DB340C`, 2,94 : 1; Kopf des Rätsels Weiß 85 % auf `#DA340C`, 3,75 : 1. Gebaut: deckendes Weiß (`challenge_bubble.dart`, `puzzle_sheet.dart`), in der Kopfblase 4,66 : 1. | 3 | behoben (P67) |
| E-194 | **Rote Schrift auf Gründen, gegen die `redText` nicht gemessen ist.** Gemessen mit P67: „Du bist hier“ in der Stadtübersicht `#E8380D` auf `#FFFDF8` 4,13 und dunkel auf `#1C1814` 4,20; „AUFGABE“ im Rätsel dunkel `redText` auf der Karte `#27231E` 4,47. Gebaut: `readableInkOn` gegen den echten Grund (`city_overview_sheet.dart`, `puzzle_sheet.dart`). Ebenso E-186 in der Rangliste. | 3 | behoben (P67) |
| E-195 | **Die Rückfrage der Pause ließ die Seite darunter für Screenreader offen.** Gefunden mit P67: die Kontrastprüfung maß Text der Jagd unter dem Schleier der Rückfrage (1,97 : 1), weil sein Semantikknoten nicht abgehängt war. Ein Screenreader kam also an Knöpfe hinter dem Dialog. Gebaut: `BlockSemantics` um die Rückfrage (`hunt_pause_view.dart`). | 3 | behoben (P67) |
| E-196 | **Der Bildnachweis im Stadt-Intro steht zu knapp auf seinem Schild.** Gemessen mit P67: 3,98 : 1, weil das Schild oben und unten nur 2 Pixel Rand hat und der Grund um die Schrift damit schon das Bild ist (`#4A7FA5`). Gebaut: Rand 4 statt 2 (`city_intro_picture.dart`); auf dem Schild selbst mindestens 5,3 : 1. | 4 | behoben (P67) |
| E-197 | **Die weiße Zahl der Stadtkugel steht zum Teil auf ihrem Lichtpunkt.** Gemessen mit P68 (`map_city_orbs.dart`): „1“ (18 px fett) Weiß auf `#F2920E` 2,36 : 1, „120“ (20 px) auf `#F2950E` 2,31, verlangt 3 : 1. Der radiale Verlauf der Quelle (`#F39C0E` bei 35 % / 30 %) legt sein hellstes Stück in die obere Hälfte der Zahl; die alte Prüfung nahm den Rand der Kugel als Grund. Gebaut: Lichtpunkt `#CF850C` (15 Prozent zu Schwarz, `FactMapColors.cityOrbGradient`), gemessen 3,16 und 3,11. Die Haufen der Kartenebene (`map_overlay_host.dart`, `#F39C0E` im Stil) misst die Prüfung nicht, sie malt MapLibre. | 3 | behoben (P68), J65 |
| E-198 | **Halbtransparentes Weiß an der Unterzeile der Jagd-Blase.** Gemessen mit P68 (`challenge_bubble.dart`): „Wie lange hast du Zeit?“ und „How long do you have?“ Weiß 88 % auf `#DC350C` 3,86 : 1. Dieselbe Bauform wie E-193 am Zähler. Gebaut: deckendes Weiß, 4,61. | 3 | behoben (P68) |
| E-199 | **Die Stationszeile im Kopf des Rätsels reicht hinter das Markenrot.** Gemessen mit P68 (`puzzle_sheet.dart`): „RÄTSEL ZU DIESEM ORT“ (11 px, Weiß) auf `#EA3D11` 4,06 : 1, weil die Zeile bis etwa 65 Prozent des Verlaufs reicht und der Stop `red` bei 60 liegt. Nur `redFill` statt `red` ergab hinter dem Stop noch 4,37. Gebaut: `redFill` bei 70 Prozent, 4,74; das helle Ende bleibt. In allen 18 Fällen von `puzzle_sheet_test` und `puzzle_view_test` hell und dunkel. | 3 | behoben (P68), J65 |
| E-200 | **„Kein Netz“ und „Server hat geantwortet“ waren derselbe Fehlschlag.** Gefunden mit P69: `CollectUnavailable` stand für einen Netzfehler genauso wie für `0A000`, einen unbekannten Text und eine Antwort, die die App nicht lesen kann. Im letzten Fall hat der Server womöglich gebucht; ein Satz „keine Verbindung, keine Münzen“ wäre dann falsch. Gebaut: `CollectUnavailable.reachedServer`, gesetzt im Adapter (`supabase_collection_repository.dart`); die App sagt bei `true` nur, dass der Fund gespeichert und nicht bestätigt ist. | 3 | behoben (P69) |
| E-201 | **Schon gesammelt: die Figur jubelt, und es gibt nichts.** Gefunden mit P69: `collect_fact` lehnt einen schon belohnten Fakt nicht ab, sondern antwortet mit Erfolg, `already_claimed` und 0 Münzen. Erreichbar, wenn die lokale Sammlung den Fakt nicht kennt, der Server schon (neues Gerät, Abgleich nicht durch); in der Jagd zählt die Station dann 0 Münzen. Die App sagte nichts. Gebaut: ein eigener Satz (`collect.notice.alreadyCollected`), vorläufig nach J66. | 2 | behoben (P69), J66 |
| E-202 | **Münzpille veraltet nach einem wiederholten Kauf.** Gefunden mit P70 (Prüfung): `KioskPurchaseNotifier.buy` nahm `coin_balance` aus der Antwort; auf eine wiederholte Operation antwortet `command_begin` mit der Quittung des ersten Versuchs samt altem Guthaben. Wer dazwischen sammelte, sah zu wenig Münzen. Gebaut: nach dem Kauf liest `progressProvider` neu. | 2 | behoben (P70) |
| E-203 | **Level-Münzen fehlten in der Pille.** Gefunden mit P70: `collect_fact` meldet das Guthaben vor der Level-Zahlung, neu gelesen wurde nur nach einem erfolgreichen `get_my_level_rewards` mit Hinweis; ohne Merkzettel am Gerät oder bei einem Fehler blieb die Pille zu niedrig. Gebaut: Neulesen bei jedem Level-Anstieg. | 1 | behoben (P70) |
| E-204 | **Sammeln konnte an einer gleichzeitigen Level-Konfiguration scheitern.** Gefunden mit P70: `pay_level_rewards` las die Regel ohne Sperre, der Claim-Trigger prüft sie mit `for share`; dazwischen geändert, scheiterte `collect_fact` mit 23514. Gebaut: Migration `20261219100000_level_rewards_rule_lock.sql`, die Schleife liest mit `for share of c`. Die Gleichzeitigkeit selbst ist mit pgTAP nicht prüfbar, nur die Sperre. | 1 | behoben (P70) |
| E-205 | **Gekauftes verschwand, wenn ein Teil auf Entwurf zurückging.** Gefunden mit P70: `ownedItemKeysProvider` las den Besitz aus `get_kiosk`, das nur aktive Teile zeigt. Gebaut: Besitz aus `owned_items` von `get_my_customization` (ohne Statusfilter), `get_kiosk` unverändert. | 1 | behoben (P70) |
| E-206 | **Ein Kommentar beschrieb einen alten Stand der Quelle, und der Link fehlte.** Gefunden mit P72: `auth_checkbox.dart` behauptete, „Datenschutzerklärung“ sei in der PWA kein Link. Die PWA vom 25.10.2026 hat aber `AuthPrivacyLink` (`screen-auth.jsx:191-199`): echter Link, unterstrichen, `stopPropagation`, also kein Kippen des Kästchens. Im Neubau war das Wort nur rot und fett, im Profil die Adresse nur markierbarer Text. Gebaut: Link in Registrierung und Profil über `LinkOpener`, Kommentar richtiggestellt. | 1 | behoben (P72) |
| E-207 | **Ein Link im Einwilligungs-Kästchen wäre für Screenreader unerreichbar gewesen.** Gefunden mit P72: `AuthCheckbox` schließt die Semantik seiner Kinder aus, damit es als ein Kontrollkästchen angesagt wird; ein Erkenner im Span hat damit keinen Knoten. Gebaut: das Kästchen bietet den Link als eigene Aktion „Datenschutzerklärung“ an (`customSemanticsActions`), getestet über die Aktion selbst. | 2 | behoben (P72) |
| E-208 | **„Konto löschen“ hätte gegen das echte Backend nie gelöscht und trotzdem den ganzen Ablauf gezeigt.** Gefunden mit P73 aus D10: Die App rief `delete_my_account`, deren Migration Dairen nicht live gehen lässt. Wer es versuchte, hakte „niemand kann mein Konto zurückholen“ an, tippte „Endgültig löschen“ und bekam „Dein Konto besteht noch“, ohne zu erfahren, wie er sein Konto sonst loswird. Gebaut: Der Eintrag bleibt und erklärt das Löschen per E-Mail mit vorbereiteter Mail; der Server-Weg hängt an einem Schalter (`inAppAccountDeletionLive`), auch `AccountDeletionNotifier.delete()` prüft ihn. | 2 | behoben (P73) |
| E-209 | **Die Löschzusage per E-Mail hat noch keinen Ablauf dahinter.** Gefunden mit P73: App und `docs/store/konto-loeschen.md` versprechen das Löschen innerhalb eines Monats (J67), aber das Team kann ein fremdes Konto heute nicht löschen (`delete_my_account()` nimmt nur das Konto aus dem Token, das Dashboard scheitert an `on delete restrict`), und Dairen verlangt einen geprüften Admin-Schritt (D10). Dazu ist die Adresse ein Platzhalter (`kontakt@fact.invalid`). Muss vor dem Store-Start stehen. | 2 | offen (J72, D10) |
| E-210 | **Der abgelehnte Löschweg hing an mehr als seiner eigenen Migration.** Gefunden mit P91 am 22.12.2026: `20261216130000_puzzle_hints.sql` legte Zeilenregeln für `fact_eraser` an und ersetzte `delete_my_account`, und `supabase/teststadt/laden.sql` schrieb Fassungen mit `published_by = null`, was nur die Lösch-Migration erlaubte. Ohne sie scheiterte das Laden mit `23502`. Gebaut: Lösch-Migration leer, Hinweise ohne Löschteil, die Teststadt trägt das älteste Konto mit Redaktionsrolle als Herausgeber ein und bricht ohne eins ab. `60_konto_loeschen` prüft, dass nichts übrig ist. | 2 | behoben (P91) |
| E-211 | **Der Linter meldet für fünfzehn Funktionen in `private` „permission denied for function request_actor“.** Gemessen mit P91: `supabase db lint` prüft als `postgres`, und `postgres` hat kein Ausführungsrecht auf `request_actor`. Bisher verdeckt durch eine Zeile der Lösch-Migration, die es `postgres` gab (mit ihr 6 gemeldete Funktionen in `private`, ohne 20). Das Gate endet weiter mit 0, zur Laufzeit ändert sich nichts. Ob `postgres` das Recht bekommen soll, entscheidet Dairen (Hinweis in `p91-einspielbarer-stand.md`, Abschnitt 7). | 1 | offen (Dairen) |
| E-212 | **Die Sprachpflicht stand an zwei Stellen mit verschiedenen Regeln.** Gefunden mit P91 aus Dairens Punkt in PR #72: `validate_fact` verlangte nur Deutsch, zwei eigene Trigger danach Deutsch und Englisch, mit eigenen Meldungen; `validate_puzzle` wusste nichts von Englisch. Wer eine Prüfung las, kannte die Regel nicht. Gebaut: eine Liste `private.app_languages()`, beide Prüfungen fragen sie, die Trigger sind weg (J75). | 2 | behoben (P91) |
| E-213 | **„Tipp anzeigen (kostenlos)“ stimmt seit J30 nur noch halb.** Mit P91 senkt jeder aufgedeckte Hinweis den Lohn eines Rätsels um 3 Münzen, nie unter 1; Münzen kostet er nicht. Der Knopf sagt weiter „kostenlos“ / „free“ (`puzzle.showTip`, `puzzle.hint.next`). Den gutgeschriebenen Betrag zeigt die App richtig, sie liest `credited_coins`. Wortlaut offen. | 1 | offen (J78) |
| E-214 | **Eine Daily-Geschichte blieb im Feed, wenn ihr Fakt archiviert war.** Gefunden mit P92: `daily_available`, `daily_feed` und `daily_today` fragten nie nach dem Zustand des verknüpften Fakts. Karte, Rätsel, Hinweise und Sammeln filtern alle auf `published`, das Daily als einziger Leseweg nicht. Gebaut (`20261222100000_archive_fact.sql`): eine Geschichte mit archiviertem Fakt ist nicht mehr verfügbar, also nicht im Feed, nicht als heute, nicht zum Raten; wer sie beantwortet hat, liest sie weiter. Test `91_archivieren`. | 2 | behoben (P92) |
| E-215 | **Der Stadtfortschritt hätte gesammelte Fakten nach dem Archivieren abgezogen.** Gefunden mit P92: `get_my_medals` rechnet `have` und `total` live über veröffentlichte Fakten. Wer einen später archivierten Fakt gesammelt hatte, verlor ihn in Zähler und Nenner, und ein Stadtsiegel ab 80 Prozent konnte wieder verschwinden, gegen J74. Gemessen: vorher 1 von 10, danach 0 von 9. Gebaut: ein archivierter Fakt zählt für die Konten weiter, die ihn bestätigt gesammelt haben; für alle anderen fällt er aus dem Nenner. Gespeicherte Medaillenstufen hingen nie daran. | 2 | behoben (P92) |
| E-216 | **Das Reisebuch der App liest Fakten nur aus `public.facts`.** Gefunden mit P92: `libraryShelfProvider` schneidet die Sammlung mit `allFactsProvider`, und `public.facts` zeigt nur Veröffentlichtes. Ein archivierter Fakt verschwände also aus dem Reisebuch seines Sammlers, obwohl er in `collected_facts` bleibt. Gebaut ist die Serverseite: `get_my_archived_facts()` liefert ihn in derselben Form wie eine Zeile aus `public.facts`. Die App liest das noch nicht (P96). Gebaut mit P96: `FactRepository.fetchMyArchivedFacts`, `travelBookFactsProvider` für Regal, Kapitel, Lesemodus und „Gemerkt“, die Akte findet den Fakt über `myArchivedFactsProvider`. Karte, Jagd und Daily lesen weiter nur `allFactsProvider`. Ohne die Funktion auf dem Server (`PGRST202`) bleibt alles wie vorher. | 2 | behoben (P96) |
| E-217 | **Eine Offline-Notiz, die erst nach dem Archivieren ankommt, wird abgelehnt.** Gemessen mit P92: `record_offline_collection` antwortet `22023 published fact required`. Wann das Gerät die Notiz angelegt hat, kann der Server nicht prüfen, und eine Notiz zahlt nichts. So belassen, Begründung in J79. | 1 | so belassen (J79) |
| E-218 | **Eine beantwortete Daily-Geschichte verweist weiter auf ihren archivierten Fakt.** Gefunden mit P92: `daily_reveal` und `daily_question` liefern `fact_id` ohne Blick auf den Zustand. Wer den Fakt nicht gesammelt hat, findet ihn über `public.facts` nicht mehr. Was die App dann zeigt, ist nicht gemessen. Gelesen mit P96: die App öffnet aus dem Daily keinen Fakt. `DailyStory.factId` dient nur der Zeile „schon vor Ort gesammelt“ (`daily_city_extras.dart:63`), und die stimmt auch nach dem Archivieren, weil die Sammlung bleibt (J74). Kein Verweis führt ins Leere. | 1 | kein Fehler der App (P96) |
| E-219 | **Die Entwurfsbefehle kannten die Sprachen der App nicht.** Gefunden mit P93: `save_editor_fact_draft` und `save_editor_puzzle_draft` prüften `language_code in ('de','en')` und höchstens zwei Texte fest im Code, während `validate_fact` und `validate_puzzle` seit P91 `private.app_languages()` fragen. Eine dritte Sprache der App wäre beim Veröffentlichen Pflicht gewesen und beim Speichern verboten. Gebaut (`20261222110000_editor_contracts.sql`): alle drei Redaktionsverträge fragen dieselbe Liste; ein Test sucht nach festen Sprachen im Code. | 2 | behoben (P93) |
| E-220 | **Die Pipeline hatte keinen Weg für Hook und Hinweise.** Gemessen mit P93 gegen den alten Stand: ein Entwurf mit `hook` scheitert mit `22023 unknown or missing draft fields`; `save_editor_puzzle_draft` brach mit `0A000` ab, sobald ein Hinweis da war. Hook und Hinweise kamen damit nur per SQL mit vollen Rechten hinein, das Gegenteil von Dairens Antwort vom 21.12.2026. Gebaut: `hook` und `external_ref` im Faktentwurf, `hints` im Rätselentwurf (D3, D11). | 2 | behoben (P93) |
| E-221 | **Eine Einreichung in einer Sprache ließ sich nicht mehr freigeben.** Seit J75 verlangt `validate_fact` jede Sprache der App, der Creator schickt aber nur die Sprache, in der die App läuft, also auch nur Englisch. Die Redaktion hatte keinen Ort für die fehlende Sprache (D11, Frage 3); gemessen: `23514 approved complete text required in every app language`. Gebaut: `approve_new_fact_submission` mit `p_translations`, nur für Sprachen, die die Person nicht geschrieben hat. | 2 | behoben (P93) |
| E-222 | **Die Entwurfsbefehle der Redaktion hatten keinen einzigen Test.** Gefunden mit P93: keine Datei unter `supabase/tests/database/` rief `save_editor_fact_draft`, `get_editor_fact_draft`, `save_editor_puzzle_draft` oder `get_editor_puzzle_draft` auf. Jetzt `89_redaktionsvertraege` mit 59 Prüfungen als `authenticated`, drei Mutationsproben fallen auf. | 1 | behoben (P93) |
| E-223 | **Die Freigabe prüft die Sprache des Textes der Person nicht.** Gelesen, nicht gemessen: `approve_new_fact_submission` nimmt jeden `language_code`, den die Domäne `app.language_code` zulässt, und gibt ihn als freigegeben aus. Eine Einreichung mit einem Text auf Französisch stünde danach öffentlich in `_i18n`. Die App schickt nur Sprachen der App; der Weg über die API ist offen. Nicht geändert, weil es das Verhalten für Einreichungen ändert. | 1 | behoben (P103), gemessen, live erst nach dem Deploy |
| E-224 | **Eine geteilte Tagesgeschichte führte nur auf die Startseite.** Gelesen mit P94: `daily-story.jsx:25` setzt `DAILY_SHARE_HOST` auf den bloßen Host, `:653` hängt nur ihn an den Satz. Wer den Link bekam, sah den Anreißer im Chat und landete dann ohne die Geschichte in der App. Gebaut: `www.fact-guide.com/daily/<daily_stories.id>`; die Seite dahinter fehlt noch (J80). | 1 | behoben in der App (P94), Website offen (J80) |
| E-225 | **Die geteilten Links der PWA hängen an ihrer Netlify-Adresse.** Gelesen mit P94: `screen-fact.jsx:313` baut den Link aus `location.origin`, also `fact-cityguide.netlify.app`, und die Tagesgeschichte nennt denselben Host fest. Jeder einmal geteilte Link stirbt mit dieser Adresse. Gebaut: alle Links auf die eigene Domain aus J71, ohne Nutzerkennung, Sprache oder Parameter. | 1 | behoben in der App (P94), Website offen (J80) |
| E-226 | **`get_my_archived_facts()` meldet einen archivierten Fakt als veröffentlicht.** Gelesen mit P96 in `20261222100000_archive_fact.sql`: die Zeile setzt `true as is_approved`, damit sie Schlüssel für Schlüssel wie `public.facts` aussieht, und trägt keinen Zustand. Ein Mapper, der der Zeile glaubt, führt den Fakt als veröffentlicht. Gebaut: `FactMapper.mapRecords(raw, archived: true)` setzt `isArchived` und `isApproved: false`, unabhängig von der Zeile; eine Mutationsprobe fällt auf. Am Server nicht geändert (kein SQL in P96); ob die Zeile `false` sagen soll, entscheidet Dairen. | 1 | behoben in der App (P96), Server offen |
| E-227 | **Ein gemerkter, nicht gesammelter Fakt verschwindet nach dem Archivieren still aus „Gemerkt“.** Gelesen mit P96: `public.saved_facts` behält die Zeile, `get_my_archived_facts()` liefert nur Gesammeltes, und `librarySavedFactsProvider` lässt jede Kennung ohne Fakt weg. Das Lesezeichen bleibt am Server, und kein Weg in der App entfernt es. Gesammelte und gemerkte archivierte Fakten zeigt P96 weiter an. Nicht gebaut, weil es den Serververtrag ändert. | 1 | offen (Dairen) |
| E-228 | **Die App hatte drei Kennungen.** Gelesen mit P81: Android `de.factapp.fact_app`, iOS `de.factapp.factApp`, für den Passwort-Rücksprung war `de.factapp.fact` vorgeschlagen (D5). Keine passte zu einer Domain, die uns gehört, und nach dem ersten Upload lässt sich keine mehr ändern. Vereinheitlicht auf `com.factguide.app` (J71) in Gradle, Kotlin-Paket, Xcode (Runner und RunnerTests) und Schema; `test/app/app_id_config_test.dart` hält alle Stellen fest. | 1 | behoben (P81) |
| E-229 | **`supabase_flutter` verschluckt einen gescheiterten Link aus der Mail.** Gelesen in `supabase_auth.dart:302-318` (`supabase_flutter 2.17.2`): scheitert das Eintauschen, landet die Ausnahme als Fehlerereignis auf `onAuthStateChange`, ununterscheidbar von einer Token-Erneuerung ohne Netz. Der Nutzer tippt in der Mail, die App geht auf, und nichts geschieht. Die PWA hat dasselbe Loch im Browser. Gebaut: `detectSessionInUriPredicate` legt den Link in `PasswordResetLinkInbox`, die Datenquelle löst ihn selbst ein und meldet abgelaufen, anderes Gerät und kein Netz getrennt; die Anmeldung zeigt es. | 2 | behoben (P74) |
| E-230 | **`getSessionFromUrl` nimmt auch im PKCE-Modus ein fertiges Token an.** Gelesen in `gotrue_client.dart:1014-1060` (`gotrue 2.27.2`): fehlt `code`, aber steht `access_token` im Link, setzt es die Sitzung ohne jede Prüfung, wer sie angefordert hat. Ein eigenes Schema kann jede App und jede Webseite aufrufen; mit dem Standardweg des SDK hätte ein untergeschobener Link den Nutzer im Konto eines Fremden angemeldet. Gebaut: ein Link mit `access_token` oder `refresh_token` wird nie eingelöst und als ungültig gemeldet; Test und Mutationsprobe. | 2 | behoben (P74) |
| E-231 | **Flutters eigene Link-Behandlung hätte den Rücksprung zusätzlich an den Router gegeben.** Gelesen, nicht am Gerät gemessen: seit Flutter 3.27 ist sie ohne Eintrag an, und `com.factguide.app://passwort-neu?code=…` wäre als Route geöffnet worden, für die es keine gibt, samt Code in der Routen-Adresse. Abgeschaltet über `flutter_deeplinking_enabled` (Android) und `FlutterDeepLinkingEnabled` (iOS), wie in D5 empfohlen; den Link liest nur `supabase_flutter`. Wer später App Links für geteilte Fakten einschaltet (J80), muss beide Wege zusammen denken. | 1 | behoben (P74), Gerätetest offen |
| E-232 | **`pruefen.sh` hatte keine Sperre gegen ein fremdes Ziel.** Gelesen mit P75: das Skript ruft `docker exec` im Container `${FACT_DB_CONTAINER:-supabase_db_fact}` auf, und psql nimmt dort, was die Umgebung des Containers vorgibt. Ein gesetztes `DOCKER_HOST`, ein anderer Docker-Kontext, ein anderer Containername oder `PGHOST`/`PGHOSTADDR` im Container hätten es an eine fremde Datenbank gerichtet, ohne jede Meldung. Gebaut: `ziel.sh` weist alles außer `supabase_db_*` und localhost, 127.0.0.1, ::1 mit Exit 3 ab, bevor Docker etwas anspricht (auch `127.0.0.1@fremd` und Named Pipes auf fremden Rechnern); psql läuft ohne die PG-Variablen; `pruefen.sql` bricht ab, wenn die Serveradresse weder Socket noch Loopback ist. Gemessen: `ziel_test.sh` 23 von 23, sechs Mutationen der Sperre machen ihn rot; über die Netzadresse des eigenen Containers (172.18.0.2) bricht `pruefen.sql` mit Exit 3 ab, über 127.0.0.1 läuft es durch. | 2 | behoben (P75) |
| E-233 | **Die Köpfe von `laden.sql` und `entfernen.sql` verlangten nach D12 noch den Lauf im SQL-Editor des echten Projekts.** Gelesen mit P75: „NUR VON HAND, im SQL-Editor von Supabase“, dazu die Anleitung in `p45-teststadt.md` Abschnitt 1 und `dev-setup.md` („Testdaten kommen als löschbare Teststadt hinein“). Dairen hat am 21.12.2026 entschieden, dass beide Skripte nie im Live-Projekt laufen, Janek hat das übernommen. Ein Test (`build_test_city_test.dart`) verlangte sogar genau diesen Kopf und verbot jedes Wort „teststadt“ in den Workflows, hätte P75 also rot gemacht. Geändert: beide Köpfe sagen „NIE GEGEN DAS LIVE-PROJEKT (D12)“, der Test prüft das und erlaubt in den Workflows genau die zwei Aufrufe von P75; Abschnitt 1 ist als überholt markiert, nicht gelöscht. Offen: E4 („Testdaten dürfen in die Produktion“) steht in `queue.md` weiter ohne Vermerk, P45 dort ebenso. | 1 | behoben (P75), E4/P45-Vermerk offen |
| E-234 | **Der Ortungsstrom liefert auch alte Ortungen, der Kommentar sagte das Gegenteil.** Gelesen mit P77: `geolocator_apple 2.3.14` verwirft Ortungen über 5 s nur bei der Einzelabfrage (`GeolocationHandler.m:164`), der Strom reicht eine zwischengespeicherte `CLLocation` weiter (`:173`). `geolocator_android 5.0.3` setzt kein `setMaxUpdateAgeMillis` (`FusedLocationClient.java:102-108`). In `geolocator_location_service.dart` stand, der Strom liefere „ausschließlich frische Ortungen“, und darauf beruhte die Begründung, warum `maximumAge: 0` der Quelle kein Gegenstück braucht. Kommentar richtiggestellt; das Sammeln prüft das Alter jedes Fix und misst neu. | 1 | behoben (P77) |
| E-235 | **Ein alter Fix nach der Rückkehr in die App führte beim Sammeln sofort zu „Uhr prüfen“.** `UserLocationNotifier.build` behält die letzte Ortung über den Wechsel in den Hintergrund (Parität zu `posRef`). Wer zurückkam und sofort sammelte, schickte diese Minuten alte Ortung in die Vorprüfung; die lehnte als `CollectMeasurementStale` ab, und der Satz schickte in die Einstellungen für die Uhr, obwohl die stimmte. Gebaut: außerhalb des Fensters wird einmal auf die nächste angenommene Ortung gewartet (`nextFix`, höchstens 10 s), die dieselbe Vorprüfung bestehen muss. Tests und Mutationsprobe. | 2 | behoben (P77) |
| E-236 | **Das Fenster für Wiederholungen hing an der Geräteuhr.** `CollectFactService` prüfte nach jeder Pause erneut `jetzt minus Messzeit` mit der Uhr des Geräts. Stellte jemand die Uhr oder korrigierte ein Zeitabgleich sie in der Pause, versuchte die App weiter, obwohl der Server längst ablehnte, oder gab zu früh auf. Gebaut: geprüftes Alter plus monotone Zeit einer `Stopwatch`. Zwei Tests (Uhrsprung vor und zurück), beide rot, wenn das Fenster wieder der Geräteuhr folgt. | 1 | behoben (P77) |
| E-237 | **Ein Messalter lässt sich unter Android nicht belegen, und ein iPhone mit falscher Uhr sammelt weiter nie.** `geolocator_android` gibt nur `Location.getTime()` weiter (`LocationMapper.java:19`), nicht `getElapsedRealtimeNanos()`; bei GPS ist `getTime()` die Satellitenzeit, sonst meist die Geräteuhr. Damit ist Dairens Bedingung für `age_ms` (D13) unter Android nicht erfüllt, und der Vertrag `p_measured_at` bleibt. Unter iOS trägt der Fix die Geräteuhr: das Alter stimmt, die absolute Zeit nicht, und der Server lehnt ab. Lösbar nur mit `age_ms` und eigenem Plattformcode für die monotone Fixzeit. | 2 | offen, Stand an D13 (`fragen.md`) |
| E-238 | **Die Standort-Erklärkarte verspricht mehr, als die App hält.** Gelesen mit P89: `map.locPrime.bodyTrue` sagt „Er geht nur beim Sammeln an FACT und wird dort nicht gespeichert.“ (J13). Der Creator schickt aber mit jeder Geschichte den genauen Standort (`StoryDraft.payload`, `latitude`/`longitude`), der in `app.fact_submissions.draft_payload` gespeichert und bei der Freigabe zum öffentlichen Ort des Fakts wird. Und auch beim Sammeln ist „nicht gespeichert“ nur für die Koordinaten wahr: `collected_facts.confirmed_at` zu einem Fakt mit festem Ort zeigt, wann man auf 50 m wo war. Die Entwürfe in `docs/legal/` sagen beides offen. Der Satz auf der Karte und ein Hinweis im Creator („Reich nicht von zu Hause ein“) brauchen Janeks Wortlaut. **P83:** Der Satz nennt jetzt beide Fälle (Sammeln zur Prüfung vor Ort, Einreichen mit Speicherung als Ort der Geschichte) und verspricht kein „nicht gespeichert“ mehr; ein Test hält beides in DE und EN fest. Datenschutz-Entwürfe Abschnitt 4 verweisen darauf. Der Creator-Hinweis bleibt eine Frage in J84. | 2 | behoben (P83), Wortlaut vorläufig (J84) |
| E-239 | **Die Bilder der Stadt-Einführungen kommen direkt von Wikimedia.** `city_intros.g.dart` enthält Adressen auf `upload.wikimedia.org`, geladen über `NetworkImage` (`city_intro_picture.dart:16`). Jeder Aufruf gibt die IP-Adresse an die Wikimedia Foundation (USA). Kein Dokument in diesem Repository nennt das als Datenfluss (die PWA-Seite `privacy.html` ist nicht geprüft); dazu kommt die Drosselung aus J20. Die Entwürfe nennen Wikimedia als Empfänger. Möglichkeiten: Bilder selbst hosten (öffentlicher Bucket, wie D4 für Fakt-Bilder empfiehlt) oder so lassen und offenlegen. **Behoben mit P95 (22.12.2026):** alle 16 Bilder liegen in `assets/city/`, der Generator übernimmt keine Bildadresse mehr, und `city_pictures_test.dart` sperrt Netzbilder unter `lib/features/city`. Beide Datenschutzentwürfe, `docs/legal/README.md` und `eintrag-google-play.md` sind angepasst. | 1 | behoben (P95, J20) |
| E-240 | **Die Wochenrangliste je Stadt verrät, wo jemand gespielt hat.** `20261218110000_ranking_city_week.sql` ordnet jede Buchung der Stadt des Fakts zu, `get_ranking` ist auch für `anon` freigegeben. Wer in der Liste einer Stadt steht, war in dieser Woche dort oder hat ein Rätsel zu einem ihrer Fakten gelöst. Der Hinweis bei der Registrierung (J22) nennt nur Name, Punkte und Platz, P24 kam danach. Die Entwürfe sagen es; ob die Grundeinstellung „sichtbar“ so bleibt, ist Teil der rechtlichen Prüfung. | 1 | offen, an Janek (J22, P89) |
| E-241 | **Die Registrierung fragt die Nutzungsbedingungen nicht ab.** `signup.consent` lautet „Ich habe die {privacy} gelesen und bin einverstanden.“, und nur dieses Kästchen sperrt das Anlegen (`signup.errAcceptTerms`). Bedingungen, denen niemand zugestimmt hat, binden schwer; und die Formulierung als Einwilligung passt nicht zur Erklärung, die sich auf Vertrag und berechtigtes Interesse stützt. Gehört zu P90 (Mindestalter): ein Kästchen für Bedingungen und Alter, die Datenschutzerklärung als Hinweis mit Link. | 1 | offen; P90 hat das Alter als eigenes Kästchen gebaut und die Bedingungen ausgelassen, weil es für sie noch keine Adresse gibt (J81, J82) |
| E-242 | **Die PWA fragt das Mindestalter nicht ab, obwohl sie Kinder ausschließt.** `privacy.html:153` sagt, die App richte sich nicht an Kinder unter 16; die Registrierung (`screen-auth.jsx`, `handleSignup`) hat dafür weder Kästchen noch Prüfung, und `grep` nach Alter, `age` und `16` findet im Code der Anmeldung nichts. Gebaut mit P90: ein eigenes Kästchen „Ich bin mindestens 16 Jahre alt.“ unter der Datenschutz-Zustimmung, ohne Haken eine eigene Meldung und kein Aufruf an den Server; derselbe Weg gilt für Gäste, die ein Konto anlegen. Es geht kein Feld an den Server, `supabase/migrations/` hat weder Alters- noch Zustimmungsspalte. Ob der Server einen Nachweis führt, ist D34. | 1 | behoben in der App; Nachweis offen (D34) |
| E-243 | **Die PWA hat für Geschichten und Spieler weder Melden noch Blockieren.** `grep` nach `report`, `melden` und `blockieren` in `02_Frontend/app/` findet nur das Melden einer Rally-Vorlage (`rally-store.js:1641`, `rally_report_template`, Schlüssel `rally.lib.report`); die Quelle zeigt Geschichten anderer und eine Rangliste mit frei gewählten Namen ohne jeden Weg, sich dagegen zu wehren. Apple (Richtlinie 1.2) und Google verlangen beides für Inhalte von Nutzern. Gebaut mit P84: Melden an Geschichte und Spielerkarte mit festem Grund und optionalem Satz, Blockieren mit Bestätigung, Moderation über `list_open_reports` und `resolve_report`. Texte vorläufig (J83). | 3 | behoben im Repository; Einspielen offen (D35) |
| E-244 | **Ein Benutzername wurde nur auf Form und Belegung geprüft.** `private.guard_initial_username` prüfte das Muster, `check_username` nur, ob der Name frei ist. `fact_admin`, `support` oder eine Beleidigung gingen durch, obwohl die Nutzungsbedingungen (Abschnitt 9, `[PRÜFEN]`) solche Namen verbieten. Gebaut mit P84: eine Liste verbotener Teile in `private.username_blocked_terms`, beide Wege lehnen mit `23514` ab, die App zeigt am Feld „Nicht erlaubt“ und sperrt das Absenden. Die Liste ist ein Anfang und kennt keine Umschreibungen außer Ziffern statt Buchstaben (`h1tler`) und Unterstrichen. | 2 | behoben im Repository; Liste vorläufig |
| E-245 | **Blocks lassen sich in der App nicht aufheben.** Der Server hat `get_my_blocks` und `unblock_user`, die App noch keine Liste dafür. Wer jemanden blockiert, sieht ihn nicht wieder, bis eine solche Liste im Profil kommt. Die Stores verlangen das Aufheben nicht, Menschen erwarten es. **Gebaut mit P98 (22.12.2026):** „Blockierte Personen“ im Profil, `/profile/blocked`, auf den vorhandenen Funktionen; Aufheben lädt Fakten oder Rangliste neu. Belegt durch Tests bis zur Verdrahtung in `bootstrap()`, nicht gegen einen echten Server. | 1 | behoben (P98) |
| E-246 | **Ein einziger Block für alles verriete, wer eine Geschichte geschrieben hat.** Geschichten erscheinen ohne Namen (Nutzungsbedingungen 8.4). Blendet ein Block an einer Geschichte auch den Ranglisteneintrag aus, zeigt der Vergleich vorher und nachher die Person; umgekehrt genauso. P84 trennt deshalb `player` und `stories`, jeder Block blendet nur aus, woher er kam. Bestehende Namen prüft der Filter nicht nach, er greift erst beim nächsten Setzen. | 2 | so gebaut; Freigabe in D35 |
| E-247 | **Die Hauptkarte der PWA zeigt keinen Kartennachweis.** `screen-map.jsx:2934` setzt `attributionControl: false` und fügt keinen eigenen hinzu; nur die Rally-Karte holt ihn kompakt zurück (`rally-ui.jsx:688`). Die Kartendaten stehen unter der ODbL, die einen sichtbaren Hinweis verlangt, und OpenFreeMap nennt in seiner TileJSON „OpenFreeMap © OpenMapTiles Data from OpenStreetMap“ (gelesen am 22.12.2026 auf `tiles.openfreemap.org/planet`). Gebaut mit P83: `MapAttribution` zeigt „© OpenStreetMap-Mitwirkende · OpenFreeMap · © OpenMapTiles“ (EN „contributors“) immer unten links über der Tab-Leiste, bricht bei großer Schrift um statt zu kürzen, ein Tipp öffnet `www.openstreetmap.org/copyright` über `LinkOpener`. | 2 | behoben (P83) |
| E-248 | **Der eigene Nachweis-Knopf von MapLibre liegt unter der Tab-Leiste.** `maplibre_gl 0.26.2` zeigt unten rechts ein „i“, das einen Dialog mit der TileJSON-Zeile öffnet. Abschalten lässt es sich aus Dart nicht (`MapLibreMapBuilder.java:19`: `attributionEnabled(true)`), und weil die Karte unter der schwebenden Leiste weiterläuft (`Scaffold.extendBody`), deckt die Leiste die Ecke ab; Tipps dort fängt Flutter. Gelesen, nicht am Gerät gemessen. Folgenlos, seit P83 den Text selbst zeigt; verschieben ließe er sich über `attributionButtonMargins`. | 1 | behoben (P118), am Gerät ansehen |
| E-249 | **Die PWA hat kein Impressum, keinen Support-Weg, keine Lizenzseite und zeigt ihre Version nicht.** Der Eintrag „Impressum“ hängt an `window.FACT_IMPRESSUM_READY === true` (`screen-profil.jsx:2163`), und `index.html:18` setzt es auf `false`. Weder Mail-Link noch Lizenzseite gibt es im Profil. Ein Impressum muss leicht erreichbar sein (§ 5 DDG), die Stores verlangen einen Support-Kontakt, und die Hilfe-Seite fragt nach der Version. Gebaut mit P83: Impressum in der App (`/profile/imprint`), „Hilfe und Kontakt“ als vorbereitete Mail mit Version, Flutters Lizenzseite mit Name, Version und Kartennachweis, die Version unter Rechtliches. Die Version steht als Konstante in `lib/app/app_version.dart`, ein Test hält sie an `pubspec.yaml`. | 2 | behoben (P83) |
| E-250 | **Behoben am 22.12.2026: echte Anschrift eingetragen, ein Test sperrt den Platzhalter.** Vorher: **Die Anschrift im Impressum ist ein Platzhalter.** `imprintPostalAddress` in `lib/features/profile/domain/imprint_details.dart` steht auf `[ADRESSE]` und wird sichtbar so angezeigt, damit es auffällt. `imprintAddressIsPlaceholder` meldet das; eine Sperre vor dem Release-Build gibt es noch nicht. Ohne ladungsfähige Anschrift darf die App nicht in den Store. | 2 | behoben (P82) |
| E-251 | **Die Flutter-Vorlage signierte Release-Builds still mit dem Debug-Schlüssel.** `android/app/build.gradle.kts` hatte `signingConfig = signingConfigs.getByName("debug")` mit einem TODO; ein AAB wäre gebaut worden und erst beim Hochladen gescheitert. P82: die Signatur kommt aus der nicht eingecheckten `android/key.properties` (Vorlage `key.properties.example`, nur Platzhalter). Fehlt sie, bricht `bundleRelease` nach 5 s mit „Release bundle refused“ ab (gemessen am 22.12.2026, Exit 1); ein Release-APK baut mit Debug-Schlüssel und lauter Warnung. Probe mit Wegwerfschlüssel außerhalb des Repos: Gradle `bundleRelease` lief durch (295 s), Schlüssel und `key.properties` danach gelöscht. Die Sperre aus E-250 ist **nicht** gebaut: ob ein Platzhalter im Impressum jeden Store-Build stoppen soll, auch den für den geschlossenen Test, ist Janeks Entscheidung. | 2 | behoben (P82) |
| E-252 | **`flutter build appbundle --release` endet mit Exit 1, obwohl das AAB fertig ist.** Nach Gradle ruft Flutter `apkanalyzer` auf, um die entfernten Debug-Symbole zu prüfen (`flutter_tools/lib/src/android/gradle.dart`, `_isAabStrippedOfDebugSymbols`). Auf Janeks Rechner fehlen die „Android SDK Command-line Tools“ (`sdk/cmdline-tools` existiert nicht), also meldet Flutter „Release app bundle failed to strip debug symbols“. Die Meldung führt in die Irre: gestrippt wurde wahrscheinlich, nur geprüft nicht. **Nachtrag 22.12.2026: die Ursache war nur halb erkannt.** Nach der Installation blieb Exit 1: `apkanalyzer.bat` bricht am Leerzeichen im SDK-Pfad ab („Hauptklasse … konnte nicht gefunden werden“). Mit `ANDROID_HOME` auf dem Kurzpfad (`C:\Users\JANEKP~1\…`) endet derselbe Befehl mit Exit 0. | 2 | behoben, Kurzpfad in `docs/store/release-builds.md` |
| E-253 | **16 KB: alle 64-Bit-Bibliotheken bestehen, zwei Prüfungen fehlen.** Gemessen am 22.12.2026 mit `llvm-readelf -lW` (NDK 28.2) an den Eingängen des AAB: `libflutter.so` 0x10000, `libmaplibre.so` (MapLibre Android 13.3.0) 0x4000 auf arm64-v8a und x86_64, `libdatastore_shared_counter.so` und `libdartjni.so` 0x4000. Die 32-Bit-Fassungen von `libmaplibre.so` stehen auf 0x1000, das ist zulässig. Damit ist der Verdacht aus `go-live.md` („[ungeprüft] für MapLibre“) ausgeräumt. Nicht gemessen: `libapp.so` und die ZIP-Ausrichtung im fertigen AAB, weil `build/` für den Agenten gesperrt war. Befehl zum Nachholen in `release-builds.md`. | 1 | offen, Nachmessung am fertigen AAB |
| E-254 | **Zwei Plugin-Manifeste verschweigen eine API, drei Plugins haben keins.** `package_info_plus` 10.2.1 liest `NSFileCreationDate` und `fileModificationDate` (`FPPPackageInfoPlusPlugin.m:58-69`), `share_plus` 13.3.1 ruft `attributesOfItemAtPath` (`FPPSharePlusPlugin.m:228`); beide Manifeste haben `NSPrivacyAccessedAPITypes` leer. `maplibre_gl` 0.26.2 nutzt `UserDefaults.standard` (`MapLibreMapController.swift:396`) ohne Manifest, `audioplayers_darwin` und `flutter_tts` haben keins, nutzen aber auch keine der Listen-APIs. Das App-Manifest erklärt deshalb CA92.1 und C617.1. Bestätigen kann das erst der Privacy Report beim ersten Archiv-Build auf macOS. | 2 | abgedeckt (P82), Bestätigung beim iOS-Build |
| E-255 | **iOS war nur Deutsch, knapp und auch fürs iPad angemeldet.** `NSLocationWhenInUseUsageDescription` lautete nur „FACT zeigt dir Fakten in deiner Umgebung an.“, also ohne den Zweck „Prüfung vor Ort“ und ohne den gespeicherten Ort einer Geschichte (E-238); englische Nutzer hätten Deutsch gesehen. `knownRegions` kannte nur `en`, `CFBundleLocalizations` fehlte, `TARGETED_DEVICE_FAMILY` war „1,2“, und `ITSAppUsesNonExemptEncryption` fehlte (jeder Upload fragt dann nach). P82: Systemtext Deutsch und Englisch über `InfoPlist.strings`, wortgleich mit `map.locPrime.bodyTrue` und per Test daran gebunden; `de` in `knownRegions` und `CFBundleLocalizations`; nur iPhone; Verschlüsselung `false`. | 2 | behoben (P82), statisch, iOS nie gebaut |
| E-256 | **Datenschutzerklärung und Löschseite kennen Melden und Blockieren nicht.** Gefunden mit P86: P84 speichert in `app.content_reports` wer was meldet, den Grund, einen optionalen Satz bis 500 Zeichen und die Notiz der Moderation, in `app.user_blocks` wer wen blockiert. `docs/legal/datenschutz.de.md` und `privacy.en.md` nennen beides in der Tabelle zu Abschnitt 3 nicht, `konto-loeschen.de.md` und `delete-account.en.md` nicht in „Was gelöscht wird“ (der neue Löschweg muss beides entfernen, `p84-melden-blockieren.md` Abschnitt 1). Die Store-Formulare in `docs/store/eintrag-*.md` geben beides an. Zwei Zeilen in jeder Fassung nachtragen, mit Rechtsgrundlage Art. 6 Abs. 1 lit. f DSGVO und dem Hinweis, dass die gemeldete Person nicht erfährt, wer gemeldet hat. P85: ein Absatz „Melden und Blockieren“ in Abschnitt 5 beider Erklärungen (was gespeichert wird, wer es sieht, Löschen, lit. f) und eine Zeile in „Was gelöscht wird“ auf beiden Löschseiten, abgeleitet aus `20261222120000_report_block.sql`. Offen in `[PRÜFEN]`: live erst mit D35, Meldungen anderer über die Person regelt P79. | 2 | behoben (P85), Rechtsprüfung offen |
| E-257 | **Das iOS-Manifest verschweigt Produktinteraktion, Heimatort und Zeitzone.** `PrivacyInfo.xcprivacy` (P82) erklärt E-Mail, genauen Standort, Benutzer-ID, andere Nutzerinhalte und Gameplay. Gespeichert werden aber auch, ob jemand die Geschichte des Tages gelesen oder übersprungen hat (`app.daily_answers`), ein Handlungsprotokoll (`private.audit_log`), der Heimatort und die Zeitzone des Geräts (`app.daily_account_settings`). Bei Google stehen die ersten beiden als „App-Interaktionen“ im Formular (`eintrag-google-play.md`). Empfehlung: `NSPrivacyCollectedDataTypeProductInteraction` und `NSPrivacyCollectedDataTypeOtherDataTypes` ergänzen, verknüpft, nicht Tracking, Zweck App-Funktionalität, und dieselben Typen im App-Privacy-Formular angeben. Zu viel angegeben schadet bei der Prüfung nicht, zu wenig schon. Mit P88 kommen Absturzdaten dazu. Nicht in P86 geändert, weil P86 nur Dokumente ändert; `release_config_test.dart` muss dann mit. P85 hat jeden Typ im Code nachgeprüft: `DailyAction.read` und `skip` gehen über `submit_daily_action` (`daily_session.dart:228,335`), die Zeitzone über `set_daily_timezone` nur für Konten (`daily_extras_providers.dart:180-196`), der Heimatort als `hometown_city_id` nach der Registrierung (`home_city_claim_provider.dart`). Ergänzt: `ProductInteraction` und `OtherDataTypes`, verknüpft, kein Tracking, App-Funktion; Test und `eintrag-app-store.md` mit. Heimatort und Zeitzone stehen als „andere Datentypen“ und nicht als „ungefährer Standort“, gleich wie bei Google; keins von beiden ist eine Ortung. | 2 | behoben (P85), statisch, iOS nie gebaut |
| E-258 | **Löschen per Mail reicht für die Store-Prüfung voraussichtlich nicht.** Apple verlangt, dass eine App mit Kontoanlage das Löschen in der App anbietet (Richtlinie 5.1.1(v)); nur stark regulierte Branchen dürfen auf Kundendienst verweisen. Google verlangt einen Weg in der App und einen im Netz. Heute öffnet „Konto löschen“ eine vorbereitete Mail (P73), und selbst diese Anfrage kann das Team nicht ausführen (E-209). Im Formular zur Datensicherheit wäre „Löschen auf Anfrage: Ja“ damit eine Zusage ohne Ablauf. `go-live.md` sagt, der neue Löschweg müsse vor dem Einreichen stehen; P79 steht aber auf `[?]` und hängt an D10. P79 ist damit eine Sperre für beide Stores, nicht nur für Apple. Wortlaut der Apple-Seite „Offering account deletion in your app“ am 22.12.2026 nicht nachgelesen. | 3 | offen, P79 und D10 |
| E-259 | **Die Akte eines gesammelten Fakts ist nach dem Sammeln kaum wieder erreichbar, und mit ihr Rätsel und Melden.** Gefunden mit P85 beim Nachprüfen, was ein Prüfer fern von München tun kann. Die Akte öffnet sich direkt nach dem Sammeln (`fact_collect_overlay.dart`, `_reveal`, `onOpenFact`) und über „Gemerkt“ nur für **nicht** gesammelte Fakten (`collection_page.dart`, `_openSaved`); ein gesammelter geht in den Leser des Reisebuchs. Der Leser hat weder Rätsel noch „Geschichte melden“ oder „Verfasser blockieren“ (`grep` nach `puzzle` und `moderation` in `lib/features/collection` und `lib/features/library`: kein Treffer); die Rätsel baut nur die Akte (`fact_page.dart:1526`), die Melde-Knöpfe nur die Akte (`app_routes.dart:450`). Wer die Akte nach dem Sammeln schließt, löst die Rätsel dieses Fakts also nicht mehr und meldet eine Nutzer-Geschichte, die er gelesen hat, nur noch, wenn er sie vorher gemerkt hat. Nicht gemessen: ob ein erneuter Tipp auf den Ballon vor Ort die Akte wieder öffnet; nicht mit der PWA verglichen. Für die Store-Prüfung umgangen: das Prüferkonto merkt sich Fakten, ohne sie zu sammeln (`docs/store/prueferpaket.md`). Ob Rätsel nur direkt vor Ort lösbar sein sollen, ist eine Produktfrage; Melden im Leser fehlt in jedem Fall (Apple 1.2 verlangt einen Weg zum Melden am Inhalt). **Melden behoben mit P97 (22.12.2026):** der Leser zeigt unter jeder Seite dieselben Knöpfe wie die Akte (`library_reader_view.dart`, `moderation`; Komposition `readerStoryModerationActions` in `moderation_composition.dart`), mit derselben Regel: nicht an archivierten Fakten, „Verfasser blockieren“ nur bei Nutzer-Geschichten. Nach einem Block lädt `allFactsProvider` neu, die Geschichten der Person fallen aus dem Reisebuch, und der Leser steht wieder im Inhaltsverzeichnis, wenn die offene Seite darunter verschwindet. Tests `test/app/moderation/reader_moderation_test.dart` (Mutationsprobe: ohne das Neuladen fällt der Block-Test) und drei in `library_reader_view_test.dart`. | 2 | Melden behoben (P97); Rätsel offen als J86 an Janek |
| E-260 | **An der eigenen Geschichte steht „Verfasser blockieren“, und ein Tipp sagt „Das gibt es nicht mehr.“** Gefunden mit P97 beim Prüfen, ob Akte und Leser die eigenen Geschichten aussparen. Sie können es nicht: `public.facts` (`20261222120000_report_block.sql`, ab Zeile 381) liefert `is_user_created`, aber kein `created_by` und nichts wie „meine“; `FactMapper` liest `created_by` (`fact_mapper.dart:230`), bekommt aus dieser Sicht also immer `null`. Die Akte zeigt die Knöpfe deshalb an jeder nicht archivierten Geschichte, der Leser seit P97 genauso. Blockiert jemand sich selbst, antwortet `block_user` mit `22023 own account cannot be blocked` (Zeile 196); die App bildet jedes `22023` auf `targetGone` ab (`supabase_moderation_repository.dart:98`) und sagt damit etwas Falsches. Die eigene Geschichte zu melden nimmt der Server an, er prüft beim Ziel `fact` nicht, wer sie schrieb (Zeilen 150-152). Nicht behoben, weil es eine Angabe in `public.facts` braucht (etwa ein `is_mine` aus `created_by = auth.uid()`), und das ist Dairens Schema (Level 3). Bis dahin zeigen Akte und Leser dasselbe; eine eigene Meldung für „das bist du selbst“ wäre ohne die Angabe nur ein Raten an der Fehlermeldung. Nicht mit einem echten Konto gemessen, nur am Code und an der Migration. | 1 | behoben (Server P108, App P104), live seit 23.12.2026 |
| E-261 | **`enableNativeCrashHandling = false` lässt den NDK-Teil von Sentry an.** Gelesen mit P88 in `sentry_flutter 10.9.0` und im Bytecode von `sentry-android-core 8.69.0`: die Einstellung schaltet unter Android nur den Java-Handler und die ANR-Erkennung ab, `enableNdk` bleibt auf `true`. Native Abstürze gingen dann am Dart-Filter vorbei hinaus, mit der Kennung der Installation als `user.id`. Aus Dart ist das nicht erreichbar; `io.sentry.ndk.enable = false` steht deshalb in `AndroidManifest.xml`, ein Test hält es fest. | 2 | behoben mit P88 |
| E-262 | **Sentry läuft auf Android auch ohne DSN mit.** Gelesen mit P88: das Manifest von `sentry-android-core` meldet den `SentryPerformanceProvider` an, der bei jedem App-Start die Startzeit misst, ohne Netz, aber auch ohne DSN. „Ohne DSN völlig aus“ stimmte damit nicht. Im Manifest der App mit `tools:node="remove"` entfernt. Das zusammengeführte Manifest im APK ist nicht angesehen, weil `build/` für den Agenten gesperrt ist. | 2 | behoben mit P88 |
| E-263 | **`sentry_flutter 10.9.0` verlangt iOS 15 und den Swift Package Manager, das Projekt stand auf iOS 13.** Gemessen mit P88 an `darwin/sentry_flutter/Package.swift`; ein Podspec liefert das Paket nicht mehr. Der erste iOS-Build wäre daran gescheitert, unter Windows merkt es niemand. `IPHONEOS_DEPLOYMENT_TARGET` steht jetzt dreimal auf 15.0, ein Test prüft es. Alle übrigen Plugins kommen mit 13.0 aus. Verloren geht nach heutigem Wissen kein Gerät, weil jedes iPhone mit iOS 13 auch iOS 15 bekommt. iOS selbst ist weiter ungebaut. | 2 | behoben mit P88, erster iOS-Build bei Dairen |
| E-264 | **Die erste Fassung des Mail-Musters hielt die App 38 Sekunden an.** Gemessen mit P88: 4000 Zeichen `%40` am Stück, weil das Muster an jeder Stelle eines langen Wortes neu ansetzte. Der Filter läuft im UI-Isolate, ein Absturzbericht hätte die App also eingefroren. Ein Rückblick auf den Wortanfang bringt den schlimmsten gemessenen Fall unter 0,2 s, ein Test mit ungünstigen Texten sichert es. | 2 | behoben mit P88 |
| E-265 | **Die Bildnachweise der PWA sind unvollständig.** Gelesen mit P95 in `city-intros.jsx`: zu jedem Bild eine Zeile „Urheber · Lizenz · Wikimedia Commons“, ohne Titel, ohne Link zu Fundstelle und Lizenz und ohne Hinweis, dass das Bild beschnitten und auf manchen Karten eingefärbt ist. „Kajebi II“ steht ohne den Punkt, der zum Namen gehört, und bei Göttingen fehlt der Bearbeiter Antilived. Gebaut mit P95: vollständige Nachweise in `city_pictures.dart`, auf Tipp und unter Rechtliches, ein Test verlangt jedes Feld. Die PWA ist unverändert. | 2 | im Neubau behoben (P95), Quelle offen |
| E-266 | **Auf dem Bild vom Odeonsplatz waren Autokennzeichen zu erahnen.** Gesehen mit P95 in dreifacher Vergrößerung von `muenchen_3.jpg` bei 1080 Pixeln Breite. 13 Stellen sind unkenntlich gemacht, der Nachweis nennt die Änderung (`numberPlatesObscured`). Wer das Bild neu aus dem Original erzeugt, muss das wiederholen. | 1 | behoben (P95) |
| E-267 | **Die Lizenzseite nannte weder die Schriften noch three.js.** Gefunden mit P95: Flutter sammelt nur Lizenzen von Paketen. Die drei OFL-Texte lagen in `assets/fonts/`, waren aber nicht als Asset angemeldet und kamen deshalb nie in die App; der MIT-Text zu three.js ebenso. `lib/app/licenses/bundled_licenses.dart` meldet alle vier an, ein Test verlangt zu jeder Schriftfamilie aus `pubspec.yaml` einen Eintrag. | 2 | behoben (P95) |
| E-268 | **Bilder zu Fakten kämen aus dem Netz und ohne vollständigen Nachweis.** Gelesen mit P95: `fact_page.dart` lädt `hint_media` über `Image.network`, und die Pipeline nennt als Quelle Wikimedia. Der Nachweis dort ist auf 20 Zeichen gekürzt, 8 Pixel groß, zu 28 Prozent deckend und ohne Lizenz und Link. Heute ohne Wirkung: keine Migration liefert `hint_media` (`grep` in `supabase/migrations`, kein Treffer), es erscheint also nie ein solches Bild (D4). Bevor sich das ändert, braucht die Akte einen Nachweis wie bei den Stadtbildern, und Abschnitt 9 der Datenschutzerklärung die Herkunft. | 2 | offen, vor den ersten Fakt-Bildern |
| E-269 | **In der Rangliste stand „Gesamt“ unter „Woche“, beide Knöpfe über die ganze Breite.** Gesehen mit P87 auf dem ersten Bild der Rangliste. `Container.alignment` füllt in einem `Wrap` die verfügbare Breite; in der Zeile mit den Städten fiel es nicht auf, weil sie waagerecht scrollt. Die Tests suchten nur nach den Beschriftungen. Jetzt `Center(widthFactor: 1)`, ein Test verlangt beide in einer Zeile. | 2 | behoben (P87) |
| E-270 | **Auf dem Marienplatz steht auf unserer Karte ein Gebäude, das es nicht gibt.** Gesehen mit P87 am Emulator: ein graues Gebäude mit Höfen über dem ganzen Platz, die Spielfigur steht darauf. In den OpenStreetMap-Daten passt dazu die Relation 4462585 (`building:part=yes`, `indoor=area`, `level=-1`, `layer=-1`), Lage und Umriss nach das Sperrengeschoss unter dem Platz (abgefragt am 22.12.2026). Unser Stil zeichnet alles aus der Ebene `building` 3 m hoch, und die Kacheln verraten uns das Stockwerk nach meinem Kenntnisstand nicht [ungeprüft]. Möglich sind eine Korrektur in OpenStreetMap (`location=underground`, danach Kacheln abwarten) oder eine Aussparung im Stil. Betrifft den Ort, an dem in München die meisten anfangen. | 2 | offen, vor dem Start (Weg entscheidet Janek oder Dairen) |
| E-271 | **Nahe Ballons drehen und hüpfen auch, wenn jemand Bewegungen am Gerät reduziert hat.** Gelesen mit P87: `fact_balloon_overlay.dart` fragt `disableAnimations` nirgends ab, die übrigen Animationen der Karte tun es (`map_city_orbs.dart`, `fact_teaser_card.dart`, `map_daily_balloon.dart`). Nicht am Gerät nachgestellt. **Behoben mit P98:** kein Taktgeber, Ballon nach vorn, antippbar, Umschalten zur Laufzeit wirkt (`fact_balloon_overlay_test.dart`, Gruppe „Bewegung reduziert“). Auf dem iPhone brauchte es dazu E-273. | 2 | behoben (P98), Gerätetest offen |
| E-272 | **Zwei Sätze der Stadt-Einführung zu München sind wackelig.** Geprüft mit P87. Karte 1 sagt „Gegründet 1158“; belegt ist für das Jahr nur die erste Erwähnung (stadt.muenchen.de, Wikipedia), die Stadt feiert danach aber selbst Geburtstag. Karte 5 sagt „Heute stehen am Eisbach Surfer im Neoprenanzug Schlange“. Laut Wikipedia (gelesen am 22.12.2026) baute sich die Welle ab Herbst 2025 nicht mehr auf, wurde Ende 2025 kurz wiederhergestellt und von den Behörden entfernt, seit Ostern 2026 wird wieder gesurft, ohne verantwortlichen Betreiber. Die Texte kommen aus der PWA. | 1 | offen, J92 |
| E-273 | **„Bewegung reduzieren“ auf dem iPhone kam in der App nie an.** Gefunden mit P98 im Quelltext von Flutter 3.44.1: `MediaQueryData.disableAnimations` liest nur `AccessibilityFeatures.disableAnimations` (`media_query.dart:318-320`), iOS meldet die Einstellung aber als `reduceMotion` (`window.dart:961-965`, „Only supported on iOS“). Alle Animationen der App fragen `MediaQuery`, auf dem iPhone hätte also keine die Einstellung beachtet. Kein Test sah es, weil alle `disableAnimations` setzen. Jetzt führt `AppReducedMotion` in `app.dart` beide Werte zusammen, mit Umschalten zur Laufzeit. | 2 | behoben (P98), Gerätetest offen |
| E-274 | **Wer die Seite verließ, während ein Block lief, sah die Inhalte weiter.** Gefunden mit P98: `ModerationActions._block` brach nach der Antwort ab, wenn die Seite weg war, und rief `onBlocked` nie. Der Block galt auf dem Server, Karte und Rangliste zeigten die Person bis zum nächsten Laden. Jetzt lädt neu, was der Block ausblendet, auch ohne die Seite. | 2 | behoben (P98) |
| E-275 | **Archivierte Geschichten einer blockierten Person bleiben im Reisebuch.** Gelesen mit P98: `private.get_my_archived_facts()` (`20261222100000_archive_fact.sql`, ab Zeile 42) fragt `private.story_blocked` nicht ab, anders als `public.facts` seit `20261222120000`. Betrifft nur, wer die Geschichte gesammelt hatte, bevor sie archiviert wurde. Beide Migrationen entstanden am selben Tag. Beheben heißt eine Bedingung in der Funktion, also Schema. | 1 | behoben (P103), dieselbe Lücke auch in `public.get_fact_text`; live erst nach dem Deploy |
| E-276 | **Kamerafahrten der Karte laufen auch bei reduzierter Bewegung.** Gelesen mit P98: `map_camera_driver.dart:73` ruft `animateCamera` immer mit Dauer. Es ist die größte Bewegung, die übrig ist, nachdem P98 die kleinen Stellen behoben hat (Liste in `p98-blocks-aufheben.md`). Ein Sprung statt der Fahrt nimmt aber auch die Orientierung, wo man gelandet ist; das gehört am Gerät ausprobiert. | 1 | behoben (P116), am Gerät ansehen |
| E-277 | **Nach dem Anmelden gelten die eigenen Blocks auf der Karte erst nach dem nächsten Laden.** Gelesen mit P98: `public.facts` lässt Geschichten blockierter Personen je Konto weg, `allFactsProvider` hängt aber nicht am Konto und lädt beim An- oder Abmelden nicht neu. Wer als Gast startet und sich dann anmeldet, sieht die Geschichten bis zum nächsten Start, und nach dem Abmelden fehlen sie dem Gast. Für die Rangliste gilt das nicht, sie lädt je Konto. Einfach bei jedem Kontowechsel neu zu laden kann einen zweiten Abruf aller Fakten beim Start kosten, das gehört gemessen. | 2 | behoben (P101): Fakten laden je Konto, kein zweiter Abruf beim Start, Test |
| E-278 | **Nach einem Neustart kann eine Geschichte vom eigenen Standort doppelt beim Server liegen.** Gelesen mit P99: Geht die Antwort auf das erste Speichern verloren und startet die App danach neu, ortet sie neu. Zehn Zentimeter Unterschied ergeben andere Koordinaten, also einen anderen Inhalt und einen zweiten Entwurf beim Server. Die Lücke in `p66-creator.md` nennt nur geänderten Text. Eingereicht wird nur der zweite, der erste bleibt als Entwurf liegen und stört niemanden. Ein auf der Karte gewählter Ort ist gespeichert und davon nicht betroffen, dafür gibt es einen Test. | 1 | behoben seit P107, Test mit P116 |
| E-279 | **Ohne geladene Städteliste geht eine Geschichte ohne Stadt ein, auch mitten in München.** Gelesen mit P99: `creatorCityAtOf` rechnet mit einer leeren Liste, wenn `citiesProvider` noch lädt oder gescheitert ist, und die Freigabe verlangt `city_id`. Die App behauptet seit P99 dann wenigstens nicht mehr, hier gebe es keine FACT-Stadt. Beheben sollte es der Server, der die Stadt aus den Koordinaten selbst bestimmen kann (D36). | 2 | in der App behoben (P116), Server D36 |
| E-280 | **Die Karte meldet beim Start München, auch wenn niemand dort ist.** Gelesen mit P99: `MapPage.placeholderCamera` geht als erste Kamera durch den Strom, `currentCityProvider` hält das für eine Auskunft. Wer den Standort ablehnt und den Creator öffnet, hätte seinen Ort deshalb in München suchen müssen. `creatorMapStartOf` erkennt den Platzhalter und zeigt dann alle FACT-Städte, ein Test hält es fest. Die übrigen Leser von `currentCityProvider` (Stadtname der Karte, Tagesgeschichte) sind unverändert; solange es nur München gibt, fällt es nicht auf. | 1 | für P99 behoben, sonst offen |
| E-281 | **Der Creator lief bei doppelter Schrift auf 320 Punkten über.** Gesehen mit P99 in gerenderten Bildern: „Dunkel & Kriminell“ ragte 13 Punkte aus dem Bild, „Was weißt du darüber?“ stand mit einem Wortteil je Zeile neben dem Zähler, „Einreichen“ brach mitten im Wort um. Die Tests von P66 prüften nur 390 Punkte mit einfacher Schrift. | 2 | behoben (P99) |
| E-282 | **Die Redaktion konnte eine Geschichte ohne Kategorie, Quelle oder Stadt nicht freigeben und keinen Tippfehler beheben.** Gelesen mit P108: `approve_new_fact_submission` verlangt alle drei aus der Einreichung, der Creator fragt die Quelle aber freiwillig ab und schickt außerhalb einer FACT-Stadt keine Stadt mit. Jetzt ergänzt und korrigiert die Redaktion bei der Freigabe über `p_corrections`, die Einreichung bleibt unverändert, das Protokoll nennt die Änderungen. | 1 | behoben (P108), gemessen, live erst nach dem Deploy |
| E-283 | **Die Nutzungsbedingungen (8.4) sagen, Geschichten erscheinen ohne Benutzernamen.** Gefunden mit P108. Das stimmt nur, solange der Namensschalter nicht in der App ist. Vor dem Einbau des Schalters 8.4 auf Deutsch und Englisch ändern, ebenso die Datenschutzerklärung. | 2 | behoben (P111) |
| E-284 | **`author_name` kostet etwa 0,5 ms je sichtbarem Namen.** Gemessen mit P108, lokal. Bei wenigen Geschichten mit Namen unauffällig, bei Hunderten spürbar. Ursache nicht untersucht. | 3 | offen |
| E-285 | **Ein Wisch vom Bildrand schließt unter Android die Kartenseite, statt die Karte zu schieben.** Gemessen mit P107 am Emulator (1080 Pixel breit): Beginnt der Wisch bei 8, 40 oder 1072, nimmt Android ihn als Zurück-Geste, bei 80, 120 und 540 bewegt sich die Karte. Ohne Berührung blieb die Seite sechsmal von sechsmal offen. Das ist wahrscheinlich der Vorfall aus P99, bei dem sich die Seite von selbst schloss; nachträglich beweisen lässt es sich nicht. Die Geste bleibt, sie gehört dem System. Der Ort liegt jetzt im Entwurf und ist beim nächsten Öffnen wieder da. | 2 | Folge behoben (P107), Test |
| E-286 | **Die Ortung des Creators lief nach dem Verlassen weiter und startete nach einem Fehler von selbst neu.** Gelesen mit P107, vorhanden seit P66: `creator_position_provider.dart` meldete weder den Strom noch die Uhr ab, wenn niemand mehr zuhörte, und Riverpod 3 wiederholt einen Provider, der eine Exception wirft. Beides kostet Akku und fragt den Standort öfter ab als gedacht. | 2 | behoben (P107) |
| E-287 | **Die Nutzungsbedingungen verlangen eine Quelle, die App nicht.** Gelesen mit P107: 8.1 lässt zusichern, dass man eine Quelle angibt, „wo es eine gibt“. Nach Janeks Entscheidung ist „Woher weißt du das?“ freiwillig. Vorschlag: den Satzteil streichen und nur zusichern lassen, dass die Geschichte nach bestem Wissen stimmt. | 3 | offen, Text |
| E-288 | **Auf der Fakt-Seite standen Uhr und Akku im hellen Modus dunkel auf dunklem Kopf.** Gesehen mit P107 am Emulator in der Vorschau, die denselben Kopf benutzt. Die Farbe kam aus `app.dart` und richtete sich nur nach hell oder dunkel, der Kopf ist aber immer dunkel. Jetzt setzt `FactHeroBackdrop` sie selbst, solange er oben liegt. | 3 | behoben (P107), Test an der Vorschau |
| E-289 | **Dieselbe Geschichte konnte zweimal bei der Redaktion landen.** Gefunden von der unabhängigen Prüfung zu P107, vorhanden seit P66: Ging die Antwort auf das Einreichen verloren und änderte sich danach die Nutzlast (Text, Ort, Sprache oder nur eine spät geladene Städteliste), nahm der nächste Versuch neue Kennungen, lief in einen Konflikt, und der Tipp danach legte eine zweite Einreichung an. Jetzt klärt die App zuerst den alten Befehl mit seiner alten Kennung, die Stadt des ersten Versuchs bleibt stehen, und kam die frühere Fassung an, sagt es die letzte Seite. Der Ersatz-Server der Tests nahm alles an und hatte es verdeckt. | 1 | behoben (P107), Tests |
| E-290 | **„Mein Standort“ blieb beim ersten Messwert, auch wenn er Hunderte Meter danebenlag.** Gefunden mit P107, vorhanden seit P66: `creator_position_provider.dart` nahm die erste Ortung ohne Blick auf ihre Genauigkeit, und ein zweiter Tipp zeigte dieselbe noch einmal. Jetzt misst jeder Tipp neu und wartet bis zu zehn Sekunden auf 35 Meter Genauigkeit. | 2 | behoben (P107), Tests |
| E-291 | **„Ort ändern“ und dann Zurück ließ den verschobenen Ort stehen.** Neu mit P107, vor dem Ausliefern gefunden. Dazu konnte der alte Straßenname auf den neuen Koordinaten stehen. Zurück stellt jetzt Ort und Karte wieder her, und ein gespeicherter Name gilt nur, wenn der Ballon dort steht. | 2 | behoben (P107), Tests |
| E-292 | **Das Einreichen hatte kein Zeitlimit und verriegelte solange die Seite.** Gefunden mit P107, vorhanden seit P66: Antwortete der Server nie, führten weder Schließen noch die Zurück-Geste hinaus. Jetzt 15 Sekunden wie bei den anderen Adaptern, und hinaus kommt man immer; Entwurf und Kennungen bleiben. | 2 | behoben (P107), Tests |
| E-293 | **Eine deutsche Geschichte ging als englische hinaus**, wenn jemand die App vor dem Abschicken umstellte. Vorhanden seit P66: die Sprache kam aus der App und nicht aus dem Entwurf. Jetzt steht sie mit dem ersten Zeichen fest. | 2 | behoben (P107), Tests |
| E-294 | **„Überarbeiten“ bleibt an einer zurückgegebenen Geschichte stehen, auch wenn die neue Fassung längst unterwegs ist.** Gefunden mit P107, Teil 2: `list_my_submissions` nennt keinen Nachfolger, die App kann es also nicht wissen. Eine zweite Überarbeitung nimmt der Server an, sie wäre doppelt. Vorschlag: ein Feld in der Liste, das die neue Einreichung nennt. | 3 | behoben (P110), live seit 23.12.2026 |
| E-295 | **Ein verworfener Entwurf kann auf dem Server liegen bleiben.** Ging das Speichern durch und das Einreichen nicht, und fängt jemand danach etwas Neues an, steht der alte als „Nicht abgeschickt“ in „Meine Geschichten“. Weiterschreiben oder löschen lässt er sich dort nicht. | 3 | behoben (P110) |
| E-296 | **„Meine Geschichten“ zeigte nach einem Kontowechsel kurz die Liste des vorigen Kontos**, bis die neue geladen war. Vorhanden seit P66: der Provider behält beim Nachladen seinen alten Wert. Jetzt hat jedes Konto seinen eigenen Eintrag. | 2 | behoben (P107), Test |
| E-297 | **Eine Belohnung ging verloren, wenn sich ihre Regel genau in dem Moment änderte.** `join … for share of c` liest nach dem Warten auf die Sperre nur die gesperrte Zeile neu und findet die eben angelegte Fassung nicht. Das Rätsel galt als gelöst, gezahlt wurde nie. Mit zwei Sitzungen nachgestellt: vorher 0 Münzen, nachher 20. `pay_story_reward` hatte denselben Fehler. `pay_level_rewards` auch, holt es aber beim nächsten XP-Gewinn nach. | 1 | behoben (`20261223090000`), Level offen |
| E-298 | **Mit `psql` und der Anmelderolle der CLI brachen die wartenden Migrationen mittendrin ab.** `reset role` führt zur Anmelderolle zurück und nicht zu `postgres`. Die CLI 2.116.0 fängt das selbst ab und war nicht betroffen. Alle Dateien ab 20261216 enden ihre Blöcke jetzt mit `set local role postgres`. | 1 | behoben (P110), `test/tool/migrations_test.dart` |
| E-299 | **`public.cities` verließ sich auf die Vorgaben für neue Tabellen.** Fehlten sie, hätten Gäste dort alle Rechte. In der Produktion stehen sie richtig, am 23.12.2026 gelesen. Die Datei nimmt die Rechte jetzt trotzdem ausdrücklich zurück. | 3 | behoben (P110) |
| E-300 | **Ein zweiter Tipp auf einen gesammelten Ballon tat so, als wäre er neu.** Gemessen mit P101: Münzflug, Jubel, ein weiterer Aufruf von `collect_fact` und danach die Meldung, dass der Fakt schon gesammelt ist. Münzen gab es keine zweiten. Jetzt öffnet der Tipp vor Ort gleich die Akte, auch bei ungenauem GPS. | 2 | behoben (P101), Test |
| E-301 | **Die Karte zu einem gesammelten Ballon versprach Münzen und „Einsammeln“.** Jetzt steht dort, dass die Geschichte schon gesammelt ist; Wortlaut J99. | 2 | behoben (P101), Test |
| E-302 | **Die PWA zeigt in der Einführung zu München weiter den alten Satz** („Gegründet 1158“, zwei Firmen). Die App korrigiert ihn beim Erzeugen (`_introCorrections` in `tool/generate_curated_data.dart`) und meldet sich, wenn die PWA den Satz selbst ändert. | 3 | offen, PWA |
| E-303 | **Die Datenbank begrenzt die Zahl der Tipps je Rätsel nicht.** Ab dem vierten Tipp ist der Mindestlohn erreicht, der Satz „Jeder Tipp senkt deine Belohnung um 3 Münzen“ wäre dann falsch. Die App lässt ihn dort weg. | 3 | offen, Server, eilt nicht |
| E-304 | **`app_id_config_test.dart` scheitert, wenn Git `MainActivity.kt` mit Windows-Zeilenenden auscheckt**, etwa in einem frischen Worktree. Auf GitHub ist der Test grün. Der Test liest jetzt zeilenweise. | 3 | behoben (P101) |
| E-305 | **Die PWA fragt den Fußweg bei einer abgeschalteten Adresse an.** `api.openrouteservice.org` ist laut Forum des Anbieters seit November 2026 aus, der Nachfolger ist `api.heigit.org`. Der Fußweg der PWA ist damit vermutlich tot und fällt still auf die Luftlinie zurück. Gelesen, nicht gemessen. | 3 | Neubau richtig gebaut (P41), PWA offen |
| E-306 | **Standort-Satz und Datenschutzerklärung nannten nur zwei Fälle, in denen ein Standort zu uns geht.** Mit dem Fußweg sind es drei. Angepasst in App, iOS-Abfrage, Datenschutz und Store-Texten, deutsch und englisch. | 2 | behoben (P41), Wortlaut J100 |
| E-307 | **Wer den öffentlichen Schlüssel der App herausliest, kann das Tageskontingent für Fußwege und Adressen leeren.** Die Bremse zählt je laufender Instanz. Folge: alle sehen die Luftlinie, Kosten entstehen nicht. Ein Tageszähler bräuchte eine Migration. | 3 | offen, J102 |
| E-310 | **Nach einem Block auf der Spielerkarte wäre der Name an geladenen Geschichten stehen geblieben.** Neu geladen wurden nur Rangliste und Karten. | 2 | behoben (P111), auch beim Aufheben |
| E-311 | **Der Dialog „Verfasser blockieren?“ sagte „Wer das ist, erfährst du dabei nicht“.** An einer Geschichte mit Namen stimmt das nicht. | 3 | behoben (P111) |
| E-312 | **Nach einer Freigabe erschienen die Münzen erst beim nächsten Sammeln, Kauf oder Neustart.** Die App liest den Stand jetzt neu, sobald sie die Entscheidung bemerkt. | 3 | behoben (P111) |
| E-313 | **Steht ein Benutzername inzwischen auf der Verbotsliste, zeigt die eigene Seite ihn weiter an der Geschichte, andere sehen nichts.** Der Server bestätigt `show_author_name: true` mit `author_name: null`. | 3 | behoben (P116), Satz dazu J118 |
| E-314 | **Während der Prüfung lässt sich die Wahl des Namens in der App nicht ändern.** Der Server könnte die Einreichung zurückziehen (`withdraw`), die App bietet es nicht an. Öffentlich ist in der Zeit nichts, der Datenschutztext verweist auf eine Mail. | 3 | offen, J107 |
| E-315 | **Nach verlorener Verbindung beim Abschicken kann geänderter Text verloren gehen.** Ist die alte Fassung inzwischen erschienen, leert die App den Entwurf. Sie sagt, dass die Änderungen fehlen, holen kann man sie nicht mehr. | 2 | behoben (P112) |
| E-316 | **Kam die Geschichte inzwischen von der Redaktion zurück, reicht die App sie neu ein, ohne den Grund zu zeigen.** Dazu bleibt eine zurückgezogene Fassung bis zum nächsten Laden als „in Prüfung“ stehen, wenn danach eine Antwort verloren geht. | 3 | behoben (P112) |
| E-317 | **Vier Dialoge waren rosa statt creme**: Hinweis der Redaktion, Geschichte kam zurück, Geschichte löschen, Rätsel überspringen. `AlertDialog` nahm Materials Farbe aus dem Seed-Rot, die übrigen Dialoge setzen ihre selbst. | 3 | behoben (P112), `dialogTheme` in `app_theme.dart` |
| E-320 | **Ein abgelaufenes Token kommt als `PGRST303`, und das kannte die Datenquelle der Fakten nicht.** | 3 | behoben (P113) |
| E-321 | **Wer sich mit einer schon bestätigten Adresse noch einmal registriert, sollte auf eine Mail warten, die nie kommt.** Bei Bestätigungspflicht meldet GoTrue keinen Fehler, sondern einen erfundenen Nutzer ohne `identities`. Lokal gemessen. | 1 | behoben (P113), Verhalten J108 |
| E-322 | **Fakten laden mit `OFFSET`, das wird mit jeder Seite langsamer.** Gäste haben je Anfrage drei Sekunden. Bei 10.000 Fakten braucht die Seite ab 8000 lokal 3,5 Sekunden, bei 2000 sind es 0,4 bis 0,6. | 2 | behoben (P114) |
| E-323 | **Der Server verknüpft für jede Seite alle übrigen Fakten, bevor er sortiert.** Vier kleine Tabellen haben keine Statistik, ein Index hilft nicht. Bei 10.000 Fakten rund 0,5 Sekunden je Seite. | 3 | offen, D37 |
| E-324 | **Die App lädt immer die Fakten aller Städte**, rund 5 KB je Fakt. Bei 10.000 Fakten sind das 50 MB vor der Komprimierung. | 2 | offen, J110 |
| E-325 | **Nach „Jetzt registrieren“ stand die Antwort über dem sichtbaren Bereich.** Weder der Hinweis auf die Mail noch ein Fehler war zu sehen, der Knopf wirkte tot. Auf kleinen Bildschirmen auch bei Anmeldung und neuem Passwort. | 1 | behoben (P115) |
| E-326 | **Kiosk und Vitrine sperrten sich gegenseitig, gemeldet als „Hast du gerade Netz?“.** Der Server zählt beide mit einer Fassung. Die App liest jetzt neu und versucht es einmal wieder. | 2 | behoben (P115) |
| E-327 | **Die Zurück-Taste schloss aus dem Reisebuch die App.** Die Stufen im Buch sind Zustand und keine Routen. | 2 | behoben (P115) |
| E-328 | **„Melden“ war ohne Grund voll rot und tat nichts.** | 3 | behoben (P115) |
| E-329 | **Nach dem Schließen einer Seite verließ die Zurück-Taste in einem anderen Tab die App.** Flutter meldet Android den Stand des zuletzt geänderten Navigators. Preis der Korrektur: keine Vorschau beim Zurückwischen auf der untersten Ebene. | 2 | behoben (P115) |
| E-330 | **App-Start ohne Netz: 0 Coins, 0 Medaillen, 0 Städte, leerer Name**, obwohl das Konto 100 Coins hatte. | 2 | behoben (P117) |
| E-331 | **Die Bestätigungsmail lässt sich nicht noch einmal anfordern.** | 2 | behoben (P117) |
| E-332 | **Ort suchen im Creator: solange das Suchfeld aktiv ist, fehlt „Diesen Ort nehmen“.** Nur der Pfeil zurück hilft. | 2 | behoben (P118) |
| E-333 | **„Meine Geschichten“ zeigt „Wird geprüft“, bis die Liste neu lädt.** Die Detailseite ist schon richtig. | 3 | behoben (P118) |
| E-334 | **Nach dem Überarbeiten steht die zurückgegebene Fassung neben der angenommenen.** | 3 | behoben (P118) |
| E-335 | **Die Kachel „Seit“ auf dem Buchdeckel zeigt immer einen Strich.** | 3 | behoben (P118), Kachel entfernt |
| E-336 | **Ohne Netz gesammelt: die Karte verspricht 50 Coins, gutgeschrieben wird nichts.** So ist die Regel des Servers, nur sagt es niemand. | 3 | behoben (P117), die Karte sagt es jetzt |
| E-337 | **Neun Kleinigkeiten vom Durchlauf**, aufgezählt in `docs/rebuild/p115-durchlauf-emulator.md`. | 3 | behoben (P118) |
| E-338 | **Grüne Meldungen auf Anmeldung und Registrierung waren zu blass**, Kontrast 2,85 zu 1 statt 4,5. | 3 | behoben (P117) |
| E-339 | **Nach dem Sammeln spricht die App von „Münzen“, sonst von „Coins“.** | 3 | behoben (P120) |
| E-340 | **Reisebuch ohne Netz: im Kopf „3 Geschichten“, am Regal „0 Bände“.** | 3 | offen, mit E-142 |
| E-341 | **Bei der größten Schrift bricht „Reisebuch“ in der Leiste unten mitten im Wort um.** | 3 | behoben (P120) |
| E-345 | **Ein verworfener Entwurf kann beim Server liegen bleiben.** Geht die Antwort auf das erste Speichern verloren und beginnt die Person danach eine neue Geschichte, kennt die App die Nummer der alten nicht. Löschen lässt er sich unter „Meine Geschichten“. | 1 | behoben (P118), Nebenwirkung J123 |
| E-346 | **Bei der größten Schrift liegt „‹ Mein Reisebuch“ beim Blättern über anderem Text des Buchdeckels.** | 3 | behoben (P120) |
| E-347 | **Bei der größten Schrift bricht „STATIONEN“ in der Pause der Jagd mitten im Wort um.** | 3 | behoben (P120) |
| E-348 | **Auf 320 Pixeln brechen bei der größten Schrift „Schnitzeljagd“ (Pause) und der Stadtname auf dem Buchdeckel mitten im Wort.** | 3 | behoben (P123) |
| E-349 | **Weitere Reste bei der größten Schrift** auf Buchdeckel und Ballonkarte, dazu ist „‹ Mein Reisebuch“ bei normaler Schrift nur 28 Pixel hoch zu treffen (Prototyp 44). Liste in `docs/rebuild/p120-coins-und-umbrueche.md`. | 3 | behoben (P123) |
| E-350 | **Kiosk bei genau einem Coin: „Du hast 1 Coins.“**, englisch „You have 1 coins.“. | 3 | behoben (P123) |
| E-351 | **Die Live-Datenbank hat keine Stadt und keine Kategorien.** Beides gibt es nur in `supabase/seed.sql`, das nie in Produktion läuft. Ohne sie lässt sich kein Fakt anlegen. | 1 | behoben (P122), im Dokument E-352 |
| E-353 | **Der Creator bot „Natur“ und „Stadt heute“ an, die Datenbank kannte beide nicht.** Eine solche Geschichte wäre bei der Freigabe gescheitert. | 2 | behoben (P122), Test vergleicht beide Listen |
| E-354 | **Bei 52 von 61 Auswahlrätseln der Pipeline steht die richtige Antwort zuerst**, und die App mischt nicht. | 2 | behoben (P122), das Werkzeug mischt |
| E-355 | **Für Weg-Hinweise gibt es keinen Redaktionsvertrag.** Die Pipeline liefert sie, sie gehen beim Import verloren. | 2 | offen, D38 |
| E-356 | **Die Datenbank kennt keinen Stand „Standort ungeprüft“.** Rätsel bleiben deshalb bis zur Begehung Entwurf. | 3 | offen, J126, D38 |
| E-357 | **Das Runbook der Pipeline führt an Haltepunkt 4 noch zu `publish.py`.** | 2 | offen, im Repository der Pipeline |
| E-358 | **Der Server prüft Wort-Antworten strenger als die Pipeline** (Umlaute, Tippfehler), betrifft 2 Rätsel. | 3 | offen |
| E-360 | **Fuß der Leseseite lief bei großer Schrift 73 px über den Rand**, die Kategorie schrumpfte auf „§ …“. | 2 | behoben (P123) |
| E-361 | **Wörter brachen im Reisebuch mitten im Wort**, im Kopf schon bei doppelter Schrift. | 3 | behoben (P123) |
| E-362 | **Ein Test für das dunkle Design maß die hellen Farben**, weil das Theme 200 ms überblendet und der Test ein Bild weiter schaute. Andere Tests sind darauf nicht durchsucht. | 3 | behoben (P123), Suche offen |
| E-363 | **Die nächste Buchseite öffnete an der Rollstelle der vorigen.** | 3 | behoben (P123) |
| E-364 | **Geblättert wurde nur im Kapitel**, im Prototyp durch die ganze Stadt. | 3 | behoben (P123, J130) |
| E-365 | **Die Gastkarte des Prototyps verspricht gemeinsames Spielen und Kommentare.** Die App hat einen eigenen Text. | 3 | behoben (P123), neu prüfen, wenn P126 und P129 an gehen |
| E-366 | **Kopf der Registrierung lief bei 320 px und doppelter Schrift 20 px über.** | 3 | behoben (P123) |
| E-367 | **Abzeichen am Benutzernamen mit Kontrast 1,9 und 3,6**, auch im Prototyp. | 2 | behoben (P123) |
| E-368 | **Wörter brachen auf Start, Kiosk und Anmeldung mitten im Wort.** | 3 | behoben (P123) |
| E-369 | **Zeichen in den Ballons der Startseite wuchsen mit der Systemschrift und waren abgeschnitten.** | 3 | behoben (P123) |
| E-370 | **Die Quellenziffer „[1]“ wuchs bei großer Schrift doppelt.** | 3 | behoben (P123) |
| E-371 | **Titel von Fakt, Rätsel und Jagdergebnis brachen mitten im Wort.** | 3 | behoben (P123) |
| E-372 | **Der Prototyp schneidet den Auszug nach dem Sammeln mitten im Wort ab und zeigt „[1]“.** | 3 | hier richtig gebaut (P123) |
| E-373 | **Bei größter Schrift waren „Mün…“ und „HISTORIS…“ auf der Karte gekürzt.** | 3 | behoben (P123) |
| E-375 bis E-449 | **Funde aus den Plänen für alles nach v1.** Sie stehen mit Beleg und Lösung in den Plänen: Rundgang E-375 bis E-384 und E-431 bis E-434, Rallye E-385 bis E-404 und E-439 bis E-444, Fotos E-405 bis E-414, Kommentare und Ortsfragen E-415 bis E-420, E-424 und E-445 bis E-449. | je Eintrag | mit P125 bis P130 |
| E-421 | **Die Audio-Hilfe und der Hinweis in der Nähe erklären Gesten, die es in der App nicht gibt.** | 1 | behoben (P131a) |
| E-422 | **Quellen auf der Faktseite lassen sich nicht antippen**, weil `public.facts` keine Adresse liefert. | 3 | offen, D48 |
| E-423 | **Der Abgleich P55 war unvollständig:** Mini-Player, Wiedergabeliste, Gesten, Absturzseite und Kiosk-Hinweis fehlten. | 2 | behoben (P131), dazu `tool/compare_prototype_keys.dart` |
| E-425 | **Der Kompass war in der laufenden App nie angeschlossen**, seit Schritt 14: Der Override für `orientationServiceProvider` fehlte. Die Karte drehte sich auf keinem Gerät mit. | 1 | behoben; `test/app/production_connections_test.dart` findet so etwas künftig. Am echten Gerät prüfen |
| E-426 | **Die Blickrichtung sprang um 180 Grad**, sobald das Telefon über die Senkrechte kippte. | 2 | behoben, am Gerät prüfen |
| E-427 | **`changes_note` hat im Datenbankvorschlag keine Sprache** und gehört in `media_texts`. | 3 | offen, D47 |
| E-430 | **Die Spur auf der Karte wuchs im Stehen.** Simuliert in der Altstadt rund 600 m in zehn Minuten, jetzt 13 m. Gezeichnet wird ab der dreifachen, gezählt ab der vierfachen Ungenauigkeit. | 2 | behoben (P125), am Gerät prüfen |
| E-447 | **Das Meldeblatt zählte Emojis anders als der Server** und zeigte dann einen falschen Fehler. | 2 | behoben (P129) |
| E-450 | **Ohne Stimme am Telefon stand das Vorlesen für immer auf „spricht“.** | 2 | behoben (P131b) |
| E-451 | **Die Ansage in der Nähe brach eine laufende Geschichte ab.** | 2 | behoben (P131b) |
| E-452 | **Nach einem Sprachwechsel im Profil las die App eine Akte aus einem anderen Reiter vor.** | 2 | behoben (P131b) |
| E-453, E-454 | **Prototyp:** Kiosk-Hinweis je Browser statt je Konto; das Teilbild kürzt lange Fragen und schreibt „0 daneben“. | 3 | hier richtig gebaut (P131) |
| E-455, E-456 | **Prüfliste ohne abgelehnte Kommentare**, und ein schon gelöschter Kommentar ließ sich nur zulasten des Kontos schließen. | 2 | in App und Plan gelöst, D48 folgt |
| E-457 | **`set_username` kennt keine Vorgangskennung.** Nach einer verlorenen Antwort scheitert die Wiederholung mit 55000; die App liest dann ihren Namen neu. | 3 | umgangen |
| E-458 | **Der Hinweis bei der Anmeldung nennt nur die Rangliste.** Mit Kommentaren steht der Name auch dort. | 2 | beim Einschalten von P129 ändern |
| E-460 | **Eine Ausnahme bei falschem Rundencode nähme den gezählten Versuch zurück**, die Grenze von zehn griffe nie. | 1 | offen, für R8: als Ergebnis zurückgeben |
| E-461 | **Die Warteschlange der Rallye hatte zwei Sackgassen.** | 1 | behoben (P126 R2) |
| E-462 | **Die Antwort „unverändert“ muss das letzte Lebenszeichen der Leitung tragen.** | 2 | offen, für R8 und R10 |
| E-463 | **Wer allein eine Runde spielt, kann Antworten durchprobieren** und danach die 10 Coins des Einzelrätsels holen. | 2 | entschieden: keine Einzel-Coins für Rätsel, die das eigene Team gelöst hat. Für R9 |
| E-465 | **Dem Vertrag für Bildrätsel fehlte die Antwortart.** | 2 | in Plan und App gelöst, D47 folgt |
| E-466 bis E-468 | **Rätselseite:** Schließen-Knopf 44 statt 48 px, Kopfzeile bei 320 px mit Kontrast 4,19, falscher Knopfname nach einem Netzfehler, „Antworten“ brach im Wort. | 3 | behoben (P127) |
| E-470 | **Wer drei Minuten nichts tippte, galt als verschwundener Gastgeber.** | 1 | behoben (P126). Für R10: Jeder Abruf ist ein Lebenszeichen |
| E-471 | **Die Runde hätte den genauen Standort des Gastgebers an alle verraten.** Das Handy schickt nur noch ein Raster von rund 100 m. | 1 | behoben (P126) |
| E-472 | **Wer beim Wechsel der Runde das Netz verlor, stand in keiner mehr.** Verlassen und Beitreten ist jetzt ein Schritt. | 2 | behoben (P126), Vertrag für R8 |
| E-473 | **Beim Wechsel der Runde gingen Antworten verloren**, die noch auf einen neuen Versuch warteten. | 2 | behoben (P126) |
| E-474 | **Die Einladung nannte einen Knopf, den es so nicht gab.** Beide heißen jetzt „Mit Code beitreten“, abweichend vom Prototyp. | 3 | behoben (P126) |
| E-475 | **Der Prototyp verspricht Gästen in einer Runde Coins, die sie nie bekommen.** | 2 | eigener Text (P126) |
| E-476 | **Das Ergebnis sagt nicht, warum es keinen Abschlussbonus gab.** | 3 | behoben: Der Endstand nennt der eigenen Gruppe den Grund; der Entwurf PR 121 liest `speed_refused` |
| E-478 | **Der rote Knopf brach bei sehr großer Schrift mitten im Wort.** | 2 | behoben (P126) |
| E-479 | **Bei größter Schrift auf 320 px brach „Mein Profil“ im Wort**, und die Leiste einer Runde lag über einem Teil der Kartenrechte. Beides seit P121 und E-752 bis E-754 behoben, am 24.12.2026 nachgeprüft. | 3 | behoben |
| E-480 | **`PrimaryButton` blendet sich gesperrt nicht selbst ab**, das war Sache des Aufrufers. Seit P133 ist er gesperrt von selbst grau und flach, 15 eigene Abblendungen sind weg. | 3 | behoben |
| E-481, E-482 | **Zwei Regeln im Plan des Rundgangs waren falsch:** Ein vom Server abgelehnter Stopp kann nicht wieder aufgehen, und eine geplante Rückfrage konnte nie erscheinen. | 2 | Plan berichtigt |
| E-483 | **Stopps, die es nicht mehr gibt, fielen still aus dem Vorschlag.** | 2 | behoben (P125) |
| E-484 | **Die Fristen eines Rundgangs (24 Stunden, 7 Tage) galten nur beim Start der App**, nicht bei der Rückkehr aus dem Hintergrund. | 2 | behoben (P125) |
| E-485 | **Zwei Meldungen im selben Moment kommen über die Grenze von zehn am Tag**, gemessen mit zwei Verbindungen am heutigen Schema: 11. | 2 | Korrektur liegt im Vorschlag P129f |
| E-486, E-487 | **Kommentare deuteten zwei Serverfehler falsch:** Ein falscher Wert hieß „Geschichte gibt es nicht mehr“, ein fehlendes Konto „nicht erlaubt“. | 2 | behoben |
| E-488 | **`get_my_blocks` zeigt auch einen Namen, der wegen eines Verstoßes gesperrt wurde.** | 2 | offen (P84) |
| E-490 | **Ein halbes Emoji in einer Frage hätte die KI-Fragen für alle 15 Minuten angehalten.** | 1 | behoben (P130) |
| E-491, E-492 | **Zwei Regeln der Belegprüfung waren zu weich:** 1,5 wurde zu 15, und halb belegte Sätze kamen durch. | 1 | behoben (P130), P130c misst nach |
| E-493 | **Textstellen der KI zählen Zeichen womöglich anders als JavaScript.** Gesucht wird darum nach dem Wortlaut. | 2 | behoben (P130) |
| E-494 | **Eine englische Antwort auf ein deutsches Ortsblatt ist nur an Zahlen, Daten und Namen prüfbar.** | 2 | offen, J167 |
| E-495 | **Ein Handy ohne Anmeldung hätte den Rallye-Server alle 15 Sekunden gefragt.** | 2 | behoben im Entwurf PR 121 |
| E-496 | **Eine Runde mit 8 Handys sendet 40 Signale statt der geplanten 25** und lädt bis zu 4 MB. | 3 | offen, eine Antwort „nichts Neues“ würde rund die Hälfte sparen |
| E-497 | **Schaltet der Server die Rallye ab, fragen die Handys weiter alle 15 Sekunden.** | 3 | behoben: Meldet der Server „ausgeschaltet“, hört die Abfrage auf, zurück über Knopf oder App wieder vorn |
| E-500, E-501 | **Die Karte verlor die Figur:** Eine eigene Kamerabewegung, die später als 200 ms zurückkam, galt als Hand. Jetzt zählt nur ein echter Finger. | 1 | behoben (P121), am echten Handy prüfen |
| E-502 | **Blase und Level versprachen Gästen Coins**, die es nur mit Konto gibt. | 1 | behoben (P121) |
| E-503 | **Konfetti unter einer Geschichte über die Pogromnacht.** Unter allen Geschichten steht jetzt ein ruhiger Satz. | 1 | behoben (P121), Kennzeichen siehe D58 |
| E-504 | **„Weg zeigen“ versteckte nahe Ziele hinter der Karte unten.** | 3 | behoben (P121) |
| E-505 | **Gäste am Rätsel landeten bei „Wieder da?“** statt bei „Konto erstellen“. | 2 | behoben (P121) |
| E-506 | **Die Geschichte des Tages zählte nicht für die Serie.** | 2 | behoben (P121) |
| E-507 | **Ein falscher Benutzername nannte keinen Grund**, und die alte Meldung blieb stehen. | 2 | behoben (P121) |
| E-508 | **Die Stadtmedaille wurde gefeiert und nirgends gezählt.** | 2 | behoben (P121), Zählweise J174 |
| E-509 | **Die Zurück-Taste verließ bei offener Blase die App.** | 2 | behoben (P121) |
| E-510, E-511 | **„Rätselstadt“ stand vor Lesekarten**, und die Entfernung zur nächsten Geschichte öffnete die Geschichte des Tages. | 2 | behoben (P121) |
| E-512 | **Ein Tipp auf „Tipp zeigen“ nahm gleich den nächsten mit**, der die Belohnung senkt. | 2 | behoben (P121) |
| E-513 bis E-519 | **Kleinkram:** aufblitzende Tageskarte, Text unter der Uhr, Einzahl in der Statistik, Kapitelnummern, Initiale, Gastkasten ohne Knopf, Figur fängt den Tipp auf den Ballon ab. | 3 | behoben (P121) |
| E-520 | **In der Schnitzeljagd bekam niemand die Geschichten zu lesen.** Jetzt nach jedem gelösten Rätsel, in der Pause und im Ergebnis. | 1 | behoben (P121) |
| E-521 | **„30 Minuten“ dauerten rechnerisch 49 bis 51.** Die Zahlen des Prototyps gehen nicht auf: Zehn Minuten Weg reichen nicht für fünf Strecken von mindestens 220 m. Jetzt 29, höchstens vier Stationen. | 1 | behoben (P121), J177; Gehtempo ist eine Annahme |
| E-522 | **Nach „Fertig“ stand man mitten im Einrichten einer neuen Jagd**, und der Start führte auf eine leere Liste statt auf die Karte. | 2 | behoben (P121) |
| E-523 | **„Du bist da“ stand schon 144 m vor der Station.** Jetzt ab 50 m, das Rätsel öffnet weiter ab 150 m. | 2 | behoben (P121) |
| E-524 bis E-527 | **Assistent der Jagd:** Thema ohne Geschichten, springende Startliste, kein Hinweis auf einen weiten Weg zur ersten Station, Überlauf bei größter Schrift. | 3 | behoben (P121) |
| E-535 | **Funktionen nur für den Server scheiterten mit „permission denied for schema private“, obwohl alle Datenbanktests grün waren.** Die Tests liefen als `postgres`, jetzt laufen sie als `service_role`. | 1 | behoben im Vorschlag P128 |
| E-536 | **Nach einem abgelehnten Upload von etwa 250 KB antwortet der Speicher auf derselben Verbindung nicht mehr.** Die nächste Anfrage wartet lokal 60 Sekunden, auch die einer anderen Person. Ohne unseren Code nachgemessen (storage 1.70.3), im gehosteten Projekt ungeprüft. | 2 | offen, der Vertrag für F6 bis F8 verlangt vor jedem Upload eine gültige Reservierung |
| E-537 | **`deleteUser` scheiterte bei jedem probierten Konto**, mit und ohne Fotos: `app.profiles` und weitere Tabellen halten es fest. | 2 | behoben mit P79 (`delete-account`), mit einem echten Konto noch zu prüfen |
| E-538 | **Im kostenlosen Tarif hält eine überschrittene Menge die ganze App an, nicht nur die Bilder.** Supabase antwortet dann auf alle Anfragen aller Projekte mit 402. | 1 | offen, D62 |
| E-539 | **Die Redaktion bekam Bild und Fläche ihres Rätselentwurfs nicht zurück** und hätte ihn nicht prüfen können. | 2 | behoben im Vorschlag P128 |
| E-540 | **Für die Kennung der Pipeline an einem Fakt gibt es keinen Leseweg.** Das Werkzeug findet sie über einen Schreibversuch, der scheitern muss. | 3 | offen |
| E-541 | **Das Titelbild bremste die Faktenliste um 4 ms je Bild**, bei 300 Bildern um 1,2 Sekunden. Jetzt sind es etwa 0,3 ms. | 2 | behoben im Vorschlag P128 |
| E-542 | **Englische Nutzer hätten unter dem Titelbild deutschen Text gelesen, und der Alternativtext fehlte ganz.** Jetzt kommen alle Texte je Sprache an, der Lesemodus nutzt sie. | 1 | behoben im Vorschlag P128, im Kopf der Akte fehlt eine Zeile |
| E-545 | **„Neue Fragen ab Montag“ hieß auf einem Handy mit Londoner Zeit „ab Sonntag“.** Hier waren die Tests grün, erst das CI (UTC) zeigte es. | 2 | behoben (P130) |
| E-546 | **Ohne Standort gab es auf der Karte keinen Weg zur Geschichte des Tages**, dabei liest man sie zu Hause. | 1 | behoben (P121), seit P134 ein fester Kreis |
| E-547 | **Bei großer Schrift lag das Ziel von „Weg zeigen“ hinter der Karte unten.** Sie wird jetzt gemessen statt geschätzt. | 2 | behoben (P121) |
| E-548 | **Die Fußgängerzone hatte keine Straßenränder, ausgerechnet in der Altstadt.** Unsere Regel für den Kartenstil blendet alle Wege aus, und die Kartendaten führen Fußgängerstraßen als Weg. Die PWA hat denselben Fehler. | 2 | behoben (P132). Rest: kurze goldene Stücke, wo zwei Platzflächen aneinanderstoßen |
| E-549 | **Das Blatt des Rundgangs steht ohne Bewegung da,** während Fakt, Rätsel und Geschichte des Tages von unten kommen. | 3 | offen (P133) |
| E-553 | **Wer die App im Funkloch öffnete, stand auch danach mit vollem Netz vor einer leeren Karte**, bis zum nächsten Start. Riverpod gab nach etwa zwei Minuten für immer auf. Jetzt lädt alles Gescheiterte gemeinsam nach, sobald der Server wieder antwortet (`load_recovery.dart`), und die Karte sagt es solange. | 1 | behoben (P121) |
| E-554 | **Ohne Netz war das gekaufte T-Shirt weg.** Das Outfit stand nur im Speicher, jetzt je Konto auf dem Gerät. | 2 | behoben (P121) |
| E-555 | **Wer nach der Registrierung zuerst das Passwort zurücksetzte, hatte seinen Benutzernamen verloren.** Er hing am Anmeldeknopf, jetzt an jeder neuen Sitzung. Der Name aus einem Google- oder Apple-Konto wird nie von selbst öffentlich. | 2 | behoben (P121) |
| E-556 | **Ohne Netz Gesammeltes ging erst beim nächsten Start der App hoch.** Coins gibt es dafür weiter nicht, das ist die Regel des Servers. | 2 | behoben (P121) |
| E-557 | **Die Schnitzeljagd führte zu schon gesammelten Geschichten**, obwohl neue in der Nähe lagen. | 2 | behoben (P121) |
| E-558 | **Stimmen zum Vorlesen hießen „en-gb-x-gba-local“.** Jetzt „Stimme 2 · britisch“. | 3 | behoben (P121) |
| E-559 | **Bei „Was ist erfunden?“ war die richtige Antwort rot.** | 2 | behoben (P121) |
| E-560 | **Zahlen folgten nicht der Sprache**, und unter zehn Metern stand „0 m entfernt“. | 3 | behoben (P121) |
| E-561 | **Im englischen Impressum stand „Deutschland“.** | 3 | behoben (P121) |
| E-562 | **Die Suche nach der Heimatstadt sagte nur „Keine Stadt gefunden“**, als kenne die App London nicht. Jetzt nennt sie die Städte, die es gibt. | 3 | behoben (P121) |
| E-563 | **Der Rückknopf im Kiosk hatte die falsche Beschriftung.** | 3 | behoben (P121) |
| E-564 | **Nach dem neuen Passwort sagte nichts, dass es gilt.** | 3 | behoben (P121) |
| E-565 | **Zwischen Registrierung und Anmeldung musste man die E-Mail zweimal tippen.** | 3 | behoben (P121) |
| E-566 | **Mit VoiceOver oder TalkBack konnte man nach dem Elementbaum kein Konto anlegen:** Die Haken für Einwilligung und Alter ließen sich nicht auslösen. Insgesamt waren rund 56 Knöpfe mit Nachbartext verschmolzen oder ohne Aktion. Ein Wächtertest hält das fest, am Gerät ist es nicht geprüft. | 1 | behoben (P121) |
| E-567 | **Die englischen Texte klangen übersetzt und nannten dieselbe Sache verschieden** (fact und story, riddle und puzzle). 236 Texte überarbeitet, Korrekturen am Prototyp stehen in `app_strings_corrections.dart`. Die Datenbank führt noch eigene englische Kategorienamen. | 2 | behoben (P121) |
| E-568 | **Die Coin-Blase versprach Coins für Dinge, für die es keine gibt.** | 2 | behoben (P121) |
| E-573 | **Ohne Bild war die halbe Geschichte ein leerer dunkler Verlauf**, die Knöpfe hingen darin 54 px zu tief. Jetzt das Bild der Stadt, 32 % hoch, je Geschichte ein anderer Ausschnitt. | 2 | behoben (P121) |
| E-574 | **Weiße Knöpfe vor hellem Himmel hatten 1,9:1 Kontrast.** | 2 | behoben (P121) |
| E-575 | **„Akte #29“, der Ort doppelt und eine Bildunterschrift ohne Bild** standen über jeder Geschichte. | 3 | behoben (P121) |
| E-576, E-577 | **Die Standortkarte passte bei Schrift 3,0 nicht auf das Handy**, und Coins und Kompass lagen darüber. | 2 | behoben (P121) |
| E-578 | **`ask-place` startete in der Edge Runtime überhaupt nicht, obwohl alle 113 Tests grün waren.** Eine Schreibweise, die Node liest und die Edge Runtime nicht. Aufgefallen beim ersten Aufruf auf dem lokalen Stack. Ein Test bewacht jetzt die Stelle, ersetzt aber den Start nicht: Jede neue Function muss einmal wirklich laufen. | 1 | behoben im Vorschlag P130d |
| E-579 | **`post_comment` (P129f) legt den Text eines Kommentars in die Prüfsumme der Quittung.** Einen kurzen Text könnte man daraus erraten, auch nachdem er gelöscht ist. Die Ortsfragen lassen den Text aus der Quittung heraus. | 3 | offen, vor der Annahme von P129f ansehen |
| E-600 | **Der Plan der Ortsfragen kannte keinen Weg, ein Faktenblatt einzutragen**, nur die Tabelle. Es wäre ungeprüft mit vollen Rechten hineingekommen. | 2 | behoben im Vorschlag P130d |
| E-601 | **Das geplante Aufräumen löschte nur eigene Zeilen beim eigenen Aufruf.** Wer nie wiederkommt, dessen Zeilen wären für immer geblieben. Jetzt für alle. Fragt lange niemand, läuft nichts, dafür D64. | 2 | behoben im Vorschlag P130d, Zeitplan offen |
| E-602 | **Ein archivierter Startpunkt hätte seine Themenrouten still mitgenommen.** Die Datenbank lehnt es ab, solange eine veröffentlichte Route dort beginnt, auch bei zwei gleichzeitigen Aufrufen. | 2 | behoben im Vorschlag P125 |
| E-603 | **Der Rückweg hätte den Standort genauer verraten als der Hinweg.** Der Start geht auf etwa zehn Meter gerundet an den Wegedienst, Ziele auf einen. Endet ein Rundgang am Start, wäre der genaue Punkt doch hinausgegangen. | 2 | behoben im Vorschlag P125 |
| E-604 | **Ein Startpunkt, den nur der Server kennt, heißt nach einem Neustart „Punkt auf der Karte“.** `tourStartName` kennt nur die mitgelieferten. Tritt erst auf, wenn es Startpunkte auf dem Server gibt. | 3 | offen, P133 |
| E-605 | **Archiviert die Redaktion alle Startpunkte einer Stadt, kommt die mitgelieferte Liste zurück.** Die App kann „leer“ nicht von „noch nicht gepflegt“ unterscheiden. | 3 | so gewollt, steht im Text für Dairen |
| E-610 | **Zwei Layoutfehler bei großer Schrift**, gefunden beim Aufbau der Prüfbilder (mit E-611). | 3 | behoben (P121) |
| E-612 | **Der Kartennachweis wuchs mit der Schrift und lag bei 200 Prozent über „Einsammeln“ und „Zum Kiosk“.** Er hat jetzt eine Höchsthöhe, und die Karten beginnen darüber. Die Lizenzangabe bleibt lesbar. | 1 | behoben (P121), J199 |
| E-613 | **Die Karten von Jagd, Rundgang und Rallye konnten den ganzen Bildschirm verdecken.** Ein Stück Stadtkarte bleibt jetzt frei, der Inhalt rollt. | 2 | behoben (P121) |
| E-614 | **Kiosk-Hinweis und Tageskarte schnitten bei großer Schrift Text ab** (mit E-615: Blase und Standort-Pille lagen übereinander). | 2 | behoben (P121) |
| E-616 | **Nahe Ballons hatten für Vorlesehilfen weder Namen noch Aktion.** Sie nennen Kategorie, Entfernung und ob gesammelt. In der Jagd fehlt der Hook, er verriete das Ziel. | 1 | behoben (P121), J195 |
| E-617 | **Weiße Schrift auf hellem Orange**, auf der Karte zum Ballon und auf „Pause“. | 2 | behoben (P121) |
| E-618 | **Im Kiosk klebten Name, Preis und Knopf bei großer Schrift ineinander, und jeder Knopf hieß nur „Kaufen“.** Jetzt „Kaufen, Mütze“. | 2 | behoben (P121) |
| E-619 | **Die Geschichte des Tages las sich vor wie ein einziger Schalter.** | 2 | behoben (P121) |
| E-620 | **Lange Wörter brachen mitten im Wort um, auf fast jedem Bildschirm.** `WholeWordText` hält sie ganz und verkleinert nur, was sonst nicht passt. `main_screens_large_text_test.dart` prüft 37 Bildschirme bei 200 und 300 Prozent. | 2 | behoben (P121) |
| E-621 | **Auswahl in der Jagd, Felder der Anmeldung und die Fläche hinter einem Blatt waren für Vorlesehilfen namenlos**, kleine Knöpfe zu klein zum Treffen. | 2 | behoben (P121) |
| E-622 | **„Anmelden“ stand nach dem Registrieren weit unter dem Hinweis**, und beim Tippen auf „Groß“ sprang die Zeile weg. | 3 | behoben (P121) |
| E-623 | **Nichts zeigte, dass eine Karte rollt.** Jetzt steht rechts ein Balken, und der wichtigste Knopf bleibt stehen. | 2 | behoben (P121) |
| E-630 | **Ließ sich eine gespeicherte Jagd nicht fortsetzen, brach das Aufräumen in Testversionen ab**, und Beobachter hielten sie weiter für laufend. `ref.invalidate` lehnt einen Provider ab, der vom eigenen abhängt; jetzt über den Container. Im fertigen Build läuft diese Prüfung nicht. | 3 | behoben (P121) |
| E-631 | **Tippte man in der Jagd weiter, bevor der Server das Sammeln bestätigt hatte, zeigte die App 50 Coins und 10 XP zu wenig**, bis zur nächsten Belohnung. Das Ergebnis hing an der Seite, die es abgeschickt hatte. Jetzt gehört es zum Konto, und ein älteres Lesen überschreibt keine neuere Buchung. Dasselbe Muster steckte in Rätsel, Rallye und Geschichte des Tages. | 2 | behoben (P121) |
| E-632 | **Eine Jagd von gestern versteckte die Geschichte des Tages.** Nach drei Stunden Pause oder am neuen Tag nicht mehr. | 2 | behoben (P121) |
| E-633 | **„Zufällige Route“ gab am selben Ort immer dieselbe Jagd.** Jetzt wird gezogen, aber nur, was gleich viele Stationen und neue Geschichten hat und in die Zeit passt. | 2 | behoben (P121) |
| E-634 | **Abmelden löschte Lese-Serie, offene Jagd, Reiseliste und den Entwurf im Creator, ohne es zu sagen.** Der Dialog nennt jetzt, was davon da ist. | 2 | behoben (P121), J200 |
| E-635 | **„1 Geschichten vor 8 Uhr“**, und nirgends stand, welche Uhr für die Medaillen zählt. | 3 | behoben (P121) |
| E-636 | **Punkte der Rangliste und der volle Lohn eines Rätsels waren nirgends erklärt.** | 3 | behoben (P121) |
| E-637 | **Nach einem Neustart sagte das Rätsel nicht, dass nur noch ein Versuch bleibt.** Der Server schickte die Zahl, die App ließ sie fallen. | 3 | behoben (P121) |
| E-638 | **Ein gesperrtes Rätsel sah in der Geschichte aus wie ein offenes.** | 3 | behoben (P121) |
| E-639 | **Die Kaufvorschau zeigte für Fußspur und Funkeln nur ein Emoji.** Jetzt die Zeichnung der Karte. | 3 | behoben (P121) |
| E-650 | **Die Lizenzseite war fliederfarben**, die Grundfarbe von Material. Sie ist die einzige Seite, die FACT nicht selbst baut. | 3 | behoben (P121) |
| E-651 | **Der erste Eintrag der Lizenzseite hat keinen Namen.** Die Lizenzdatei von `maplibre_gl` enthält Flutters Trennlinie und zerfällt deshalb in zwei Einträge. Der Text ist vollständig. | 4 | bleibt, liegt am Paket |
| E-652 | **Eingereichte Geschichten konnte die Redaktion nirgends lesen.** Neu ist `list_open_submissions` (Vertrag in `p121-geschichten-danach.md`), die Seite dazu ist P141. | 1 | Server behoben (P121), Seite offen |
| E-653 | **Nahm die Redaktion eine Geschichte herunter, las die Person weiter „Sie steht auf der Karte“.** Jetzt „Nicht mehr auf der Karte“ mit Grund. | 1 | behoben (P121), J209, D73 |
| E-654 | **Die Quelle der Person ging bei der Freigabe verloren**, obwohl die App sie verspricht. | 2 | behoben (P121) |
| E-655 | **Eine Geschichte aus Rosenheim ließ sich als München freigeben.** Der Server lehnt eine Stadt ab, deren Mitte über 30 km entfernt ist. | 2 | behoben (P121), D73 |
| E-656 | **Der Server kannte beim Einreichen weder Obergrenze noch Mindestlänge**, 30 gleiche Texte gingen durch. Jetzt 10 in 24 Stunden und 80 bis 10000 Zeichen, als versionierte Regel. | 1 | behoben (P121), J207, J208 |
| E-657 | **Der Meldegrund „Das stimmt nicht“ fehlte.** | 2 | behoben (P121) |
| E-658 | **Der Name der gewählten Stelle ging verloren**, nur die Koordinaten kamen an. Die Redaktion liest ihn jetzt, unter der Geschichte steht er noch nicht. | 2 | teilweise behoben (P121), J210 |
| E-659 | **Die Person sah nie, was die Redaktion aus ihrem Text gemacht hat.** Die Seite zeigt die erschienene Fassung und sagt, ob etwas geändert wurde. | 2 | behoben (P121) |
| E-660 | **Nach dem Abschicken fehlte, wie es weitergeht.** Eine Dauer nennt die App nicht, die hat niemand entschieden. | 2 | behoben (P121) |
| E-661 | **Kein Hinweis auf Telefonnummern und Adressen von Privatleuten beim Schreiben.** | 2 | behoben (P121) |
| E-662 | **Ein angefangener Entwurf machte sich nicht bemerkbar.** Die Karte im Profil nennt ihn. | 3 | behoben (P121) |
| E-663 | **Die Sprache der Geschichte war immer die der App.** Jetzt eine kleine Wahl unter der Quelle. | 2 | behoben (P121) |
| E-664 | **„Erstellt“ zählte auch Abgelehntes**, mit einer Kamera als Zeichen. | 3 | behoben (P121), J211 |
| E-665 | **Nach einem Kontowechsel zeigte die Karte sekundenlang die Haken des vorigen Kontos.** Sie wartete auf neu geladene Fakten. | 2 | behoben (P121) |
| E-666 | **Der leere Titel im Creator lief bei großer Schrift und offener Tastatur über.** | 3 | behoben (P121) |
| E-676 | **Wer nur den ungefähren Standort erlaubt, konnte nie sammeln und erfuhr nicht, warum.** Der Genauigkeitsfilter verwarf jede Messung. | 1 | behoben (P121) |
| E-677 | **Den Standort am Handy aus- oder einzuschalten bemerkte die App nicht.** | 2 | behoben (P121) |
| E-678 | **Nach der ersten Absage schickte die App in die Einstellungen,** obwohl das System noch einmal fragen darf. | 2 | behoben (P121) |
| E-679 | **Die Geschichte des Tages wechselte erst nach einem Neustart.** Der Tag endet um 4 Uhr in der Zeitzone des Servers. | 2 | behoben (P121) |
| E-680 | **Was am zweiten Gerät dazukam, fehlte bis zum Neustart.** Nach fünf Minuten im Hintergrund lädt die App einmal neu. | 2 | behoben (P121) |
| E-681 | **Bei jedem Fehler fragte die App nach dem Netz, auch wenn der Server schuld war,** und ein nicht geladenes Regal zeigte „0 Bände“. | 2 | behoben (P121) |
| E-682 | **Auf Tablets und im geteilten Bildschirm verrutschten Figur und Standortknopf.** Winzige Schrift und gedehnte Seiten auf Tablets bleiben offen (J218). | 3 | behoben (P121, P143), am echten Tablet zu prüfen |
| E-690 | **Beendete der Server die Sitzung, löschte die App den Entwurf und die angefangene Jagd und sagte nichts.** Jetzt bleibt liegen, was es nur auf dem Handy gibt, und die Anmeldung öffnet sich mit einem Hinweis. | 1 | behoben (P121) |
| E-691 | **Ein Passwort über 72 Byte lehnte der Server ohne verständliche Meldung ab.** | 2 | behoben (P121) |
| E-692 | **Die Anmeldung wanderte in die Sicherung von Android.** Sicherung und Übertragung sind aus; auf dem iPhone bleibt es offen, bis ein sicherer Speicher da ist. | 2 | teils behoben (P121) |
| E-693 | **Ein alter Link für ein neues Passwort warf Angemeldete zur Anmeldung.** | 2 | behoben (P121), der ganze Weg aus der Mail wartet auf D5 |
| E-694 | **Die Tastatur verdeckte das Ende von vier Eingabeblättern.** | 2 | behoben (P121) |
| E-695 | **Namen wie „redaktion“ und „fact_app“ waren frei.** Migration `20261223116000`. | 2 | behoben (P121) |
| E-696 | **Beim Erzählen zerfielen Wörter bei großer Schrift, und „Meine Geschichten“ lief über.** | 2 | behoben (P121) |
| E-697 | **Räumte Android die App aus dem Speicher, stand man danach auf der Karte.** Einfache Seiten kommen wieder, die Liste steht in `restored_pages.dart`. | 2 | behoben (P121) |
| E-720 | **Eine Antwort 429 oder 403 bei der Erneuerung der Sitzung meldet die Person ab.** Das SDK hält beide für endgültig. | 2 | offen, Vorschlag: eigener HTTP-Client |
| E-721 | **Die Karte zum Einsammeln versprach Gästen weiter 50 Coins** (Rest von E-502, Fund des Nachtests). | 2 | behoben (P121) |
| E-740 | **Im Plan der Rallye hätte ein wiederholtes Speichern den Stand eines zweiten Geräts überschrieben.** Kommt die Antwort nicht an, meldet die Wiederholung jetzt einen Konflikt. | 1 | behoben (P126), gilt auch für die Datenbank (R19) |
| E-741 | **Der Prototyp rechnet das Zeitlimit einer Rallye falsch:** in der Reihenfolge des Plans samt Rückweg. Es zählt das langsamste Team bis zur letzten Station. | 2 | im Neubau behoben (P126) |
| E-722 | **Der Hinweis auf der leeren Karte verschwieg, dass das Netz fehlt.** Das Reisebuch nannte den Grund, die Karte nicht. | 3 | behoben (P121) |
| E-723 | **Die Geschichte über der Schnitzeljagd war komplett gelb unterstrichen.** Über der Jagd liegt kein `Scaffold` unter der Seite, und ohne `Material` warnt Flutter mit gelben Strichen. `sheetTransitionPage` bringt es jetzt mit. | 2 | behoben (P121) |
| E-724 | **Bei sehr langsamem Netz brachte ein Fund nie Coins.** Kam der Aufruf nach mehr als 30 s an, galt die Ortung als zu alt. Jetzt gibt es einmal eine frische Ortung und einen zweiten Versuch, aber nur nach echter Verzögerung, nicht bei falsch gestellter Uhr. | 2 | behoben (P121) |
| E-725 | **Acht bekannte Geschichten, siebenmal dieselbe Jagd über 30 Minuten.** Kein Fehler: An 12 von 60 Startpunkten der Altstadt passen vier neue Stationen nur auf ein bis sechs Arten in die Zeit. Wer die Jagd spielt, bekommt danach eine andere (E-557). Breiter würfeln half kaum (23 auf 20 von 100 bei 60 Minuten) und ist nicht drin. | 3 | so gewollt (J247) |
| E-726 | **Räumt Android die App mitten im Rätsel ab, ist die halbe Antwort weg.** Das Rätsel selbst ist wieder offen, Tipps und Versuche stimmen. Die Antwort steht jetzt wieder da, außer bei einer Stelle im Bild. | 3 | behoben (P121) |
| E-727 | **Nach dem Drehen auf Tabletgröße war die Figur einmal ein schwarzes Rechteck**, bis zum Neustart. Am Emulator nachgestellt, kein echtes Tablet. | 3 | offen, Ursache im Code nicht zu sehen, Anleitung in `p143-tablets.md` |
| E-728 | **Auf dem Tablet im Querformat verdeckt die rote Karte die Figur.** Rest von E-682. | 3 | behoben (P143) |
| E-730 | **„Anmelden“ stand nach dem Registrieren auch bei normaler Schrift unter dem ganzen Formular.** E-622 half nur bei großer Schrift. | 3 | behoben (P121) |
| E-731 | **Im Kopf einer freigegebenen Nutzergeschichte fehlt der Ortsname**, obwohl er mitgeschickt wurde. Der Server übernimmt ihn nur, wenn die Redaktion ihn als `place` mitgibt. | 3 | offen, P141 belegt das Feld vor |
| E-732 | **Der Store-Text versprach vier Dinge, die nicht stimmen.** Knopf und Anfang sind korrigiert. Lenin, Alte Pinakothek und „Unser Team liest jede Einreichung“ stehen als Prüfstellen im Dokument. | 2 | teils behoben (P121), Rest P141 und J127 |
| E-733 | **Bei großer Schrift rutscht das Info-Zeichen der Karte halb hinter die Leiste**, im Dunkeln ist es kaum zu sehen. | 3 | behoben mit E-753 |
| E-734 | **„Spielen“ noch einmal angetippt setzt die Auswahl der Jagd zurück.** | 3 | offen, P133 S4 ersetzt die Seite |
| E-735 | **Langsames Schieben der Karte öffnete zweimal von sechs „Hier weiß ich was“.** Vielleicht liegt es nur am Emulator. | 3 | offen, am Handy ansehen |
| E-736 | **Einmal stürzte die App im Hintergrund ab**, in Androids Browser-Baustein, der die Figur zeichnet (`SIGILL` in `libwebviewchromium.so`). Sieben Wiederholungen liefen sauber, der Rechner hatte kaum Speicher frei. Verloren ging nichts. | 1 | offen, am echten Handy prüfen |
| E-737 | **Der Hinweis „Server hat ihn nicht bestätigt“ verschwieg, dass Coins fehlen können.** | 3 | behoben (P121) |
| E-738 | **Die englischen Texte mischen gerade und geschwungene Apostrophe**, manchmal im selben Satz. | 3 | behoben: `AppStrings` setzt überall ’, zwei Tests halten es fest |
| E-739 | **Wer Googles Frage nach genauerem Standort ablehnte, wurde nie gefunden.** Das Paket meldet dann „Ortung aus“, obwohl GPS lief, und die App suchte endlos. Jetzt hört sie ohne Google weiter. | 1 | behoben, am Emulator gesehen |
| E-750 | **Die Karte kippte sich beim Planen nach jedem Zoom von selbst**, und Stopps lagen unter dem Blatt. Im Rundgang bleibt sie jetzt flach. | 2 | behoben (P133 S3) |
| E-751 | **Startorte ohne Entfernung standen zu hoch in ihrer Zeile.** | 3 | behoben (P133 S3) |
| E-752 | **Die Karte zum Zeigen eines Orts sah aus wie eine fremde Karte.** Janek, 24.12.: Es gelten überall die Farben der Hauptkarte, nur die Straßen bleiben schmaler und die Namen sichtbar. | 2 | behoben |
| E-753 | **Der Kartennachweis stand groß und dauerhaft auf jeder Karte.** Er zeigt jetzt fünf Sekunden „© OpenStreetMap · © OpenMapTiles“ und wird dann ein kleines „i“. Nur im Datenschutz genügt nicht, sagen die Regeln der OSM Foundation. Das „i“ der Bibliothek liegt außerhalb des Bildes; auf iOS ungeprüft. | 3 | behoben, iPhone ansehen |
| E-754 | **Karten und Pillen standen 70 Punkte über der Tab-Leiste** (Janek, 24.12.). Die 70 sollten im Prototyp die Leiste überspringen, in der App ist ihre Höhe aber schon im Padding. Acht Stellen rechneten so, jetzt eine: 12 Punkte. Der Kartennachweis rückt über die Karte. | 2 | behoben |
| E-755 | **Die Stoppliste nennt je Stück die Luftlinie, die Summe darüber gilt für den echten Weg.** Der Server gibt keine Längen je Teilstück zurück (P142). | 3 | offen, J269 |
| E-760 | **Auf 320 × 568 mit Schrift 3,0 lief die Karte zum Fakt 6 px über**, schon vor P134. Ihre Handlung wächst jetzt bis 2,3. | 3 | behoben (P134) |
| E-761 | **Ein weißer Ring allein verschwindet auf hellen Straßen und Häusern.** Um den Tageskreis liegt deshalb eine feine dunkle Linie, geprüft gegen jede Farbe beider Kartenstile. | 3 | behoben (P134) |
| E-767 | **Beim Einreichen ist die Quelle freiwillig, die Freigabe verlangt eine.** Die Redaktion trägt sie nach. | 3 | behoben (P141) |
| E-768 | **`42501` heißt am Server „keine Rolle“ und auch „Einreichung nicht zugänglich“.** Die App unterscheidet beides nur am Fehlertext. | 3 | offen, Hinweis an Dairen |
| E-769 | **Der Server nennt die eigenen Rollen nicht.** Jedes normale Konto fragt deshalb einmal je Start vergeblich nach der Liste der Redaktion. | 3 | offen, D92 |
| E-770 | **Flutter kürzt Beschriftungen in Chips und Feldern bei großer Schrift, und unser Prüfer sieht es bei Chips nicht.** | 3 | behoben: Chips brechen um, Feldnamen stehen darüber oder passen sich an, der Prüfer sieht abgeschnittene Beschriftungen |
| E-771 | **Zurückgezogen und neu eingereicht behält eine Geschichte ihre Kennung, nur `version` steigt.** Wer nur nach der Kennung filtert, versteckt sie. | 2 | behoben (P141) |
| E-772 | **Bei Schrift 3,0 auf 320 × 568 schob ein Sendefehler „Abschicken“ aus dem Bild**, auch ohne Foto. Der Satz rollt jetzt. | 2 | behoben (P127) |
| E-773 | **`image_picker` nimmt den Foto-Wähler von Android ab Werk erst ab Android 16.** Darunter kommt die Dateiauswahl, ebenfalls ohne Rechte. | 3 | offen, J278 |
| E-774 | **`image_picker` fragt auf iOS ab Werk nach der ganzen Mediathek.** Mit `requestFullMetadata: false` nicht. | 2 | behoben (P127) |
| E-775 | **`image_picker` lässt Originale samt Aufnahmeort in seinem Zwischenspeicher liegen.** Die App räumt sie weg. | 2 | behoben (P127) |
| E-776 | **Der private Ordner der App landet auf iOS in der iCloud-Sicherung.** Ein kleiner Swift-Kanal nimmt den Fotoordner aus. | 2 | gebaut, auf iOS ungetestet |
| E-777 | **Der Bilddecoder zeigt halb geladene JPEGs mit grauem Rest, statt zu scheitern.** Die Aufbereitung lehnt sie ab. | 3 | behoben (P127) |
| E-785 | **Reichte die Zeit nicht, nannte der Rundgang eine zu lange.** Er probierte nur 60, 90, 120, 180 und 240 Minuten; im Beispiel P7 genügen 40. | 3 | behoben (P133 S1) |
| E-786 | **Kleine Städte haben kaum Highlights.** Ab acht Wikipedia-Sprachen bleiben in Passau 1, in Piran 2 und in Göttingen 3 empfohlene Orte. | 3 | erledigt: keine feste Zahl mehr (E13), Orte ohne viele Sprachen von Hand ergänzt |
| E-790 | **Wurde der rote Knopf unter dem Finger gesperrt, blieb er eingedrückt** und warf eine Ausnahme. | 3 | behoben (P133 S2) |
| E-795 | **240 Minuten fanden nichts, wo 90 genügten.** Der Mindestabstand wuchs mit der Zeit. Er sinkt jetzt stufenweise bis 35 m, notfalls gilt der Rundgang der nächstkürzeren Zeit (J265). | 2 | behoben (P133 S3) |
| E-796 | **Die Fahne am Start hatte eine Lücke.** | 3 | behoben (P133 S3) |
| E-797 | **Auf 375 × 640 lag der südlichste Stopp unter dem Blatt.** | 3 | behoben (P133 S3) |
| E-798 | **Bei Schrift 3,0 auf 320 füllte die Frage das ganze Blatt.** | 3 | behoben (P133 S3) |
| E-799 | **Die letzte Auswahl im Rundgang ging verloren.** Die Vorauswahl lief schon beim Aufbau der Karte, auch bei geschlossenem Blatt und ohne Stadt. | 2 | behoben (P133 S3) |
| E-800 | **Die Karte mit der Fahne lag unsichtbar über „Entdecken / Rundgang“** und fing die Tipps. | 2 | behoben (P133 S3) |
| E-801 | **Mit Vorlesehilfe ließ sich die Fahne nicht setzen.** Jetzt gibt es vier Richtungen zum Verschieben. | 2 | behoben (P133 S3) |
| E-802 | **Jede Ortung schickte bis zu 5.000 Punkte neu an die Karte.** Der eigene Standort hat jetzt eine eigene Ebene. | 2 | behoben (P133 S3) |
| E-803 | **Den Zeitregler nur zu berühren holte gestrichene Stopps zurück.** | 2 | behoben (P133 S3) |
| E-804 | **Blatthöhe, „Schon gesammelt“ und eine offene Rückfrage gingen verloren.** | 3 | behoben (P133 S3) |
| E-805 | **Tippte ein iPhone ’ und in der Lösung stand ', galt eine richtige Antwort als falsch.** Apostrophe und Anführungszeichen zählen jetzt so wenig wie Punkt und Komma (`20261223117000`). | 2 | behoben |
| E-810 | **Keine Seite zeigt Nutzerfotos, also lassen sie sich auch nicht melden.** | 2 | behoben (P127, F14): Foto im Kopf der Geschichte, Fähnchen zum Melden, Gäste bekommen die Adresse |
| E-811 | **`list_submission_photos` nennt weder Titel noch Fakt.** Bei gemeldeten Fotos kann die Redaktion nicht sehen, ob der Ort stimmt. | 3 | offen, D99 |
| E-812 | **Ein schon freigegebenes Foto an einer neuen Fassung steht nicht in der Liste.** Die Redaktion gibt die Fassung frei, ohne es zu sehen. | 3 | offen, D100 |
| E-816 | **Das eigene Foto ließ sich nach dem Erscheinen nirgends entfernen.** Jetzt in „Meine Geschichten“, auf der Seite der eigenen Geschichte und auf dem Foto selbst, vor, während und nach der Prüfung. | 2 | behoben (P127), hinter `creator-photo`, noch nicht gegen einen echten Server geprüft |
| E-817 | **`report_submission_photo` meldet vier Fälle mit demselben Code 22023.** Die App unterscheidet sie am englischen Satz. | 3 | umgangen, D102 |
| E-818 | **Wer als Gast eine Geschichte meldet, bekam nur „Anmelden“.** Jetzt wie beim Foto mit Support-Adresse und Mail, die Nummer steht im Betreff. | 4 | behoben |
| E-821 | **Dieselbe Kategorie hatte je nach Seite ein anderes Zeichen.** Karte, Kopfbild, Startseite, Einführung und Reisebuch führten eigene Tabellen. Jetzt kommt alles aus `FactCategory`. | 3 | behoben (P140, Teil 1) |
| E-822 | **Die Store-Bilder zeigten noch Emojis und das alte Kirchenblau.** Neu erzeugt, die Zeichen kommen jetzt bei jedem Lauf aus der App (`tool/store_bilder/zeichen.dart`). Dazu Reihen für Tablets mit 7 und 10 Zoll. | 3 | behoben (P140) |
| E-823 | **Die Emojis der Geschichte gehörten zu keinem der vier Teile** (Vorlesen, Standort, Hingehen, Freischalten, Damals und heute). | 3 | behoben (P140, Teil 2) |
| E-824 | **Der Haken am gesammelten Ballon war ein Schriftzeichen, das in den Schriften der App fehlt.** Jetzt ist er gezeichnet. | 3 | behoben (P140, Teil 1) |
| E-826 | **Der Tempo-Bonus der Rallye kannte nur zwei Plätze.** Mit dem dritten Team im Ziel wäre das Ergebnis abgestürzt. Jetzt 50, 30, 20, ab dem vierten 10. | 2 | behoben (P126, R16) |
| E-827 | **Ein Handy je Team schloss Gästeliste und Los aus** (Fälle 2.4). Seit J241 ist es die Vorgabe, also verteilt die Leitung die Namen, und die Handys bleiben namenlos. | 1 | behoben (P126, R16) |
| E-833 | **Das Feld „Highlights“ erschien erst ab drei Orten in einer Stadt,** obwohl der Planer ohnehin auffüllt. | 3 | behoben (P133) |
| E-834 | **Die App weiß nicht, dass ein Haus geschlossen ist.** Neue Pinakothek voraussichtlich bis 2029, Goethes Wohnhaus seit November 2026. Von außen lohnen sich beide. | 4 | offen |
| E-837 | **Die Themen der Jagd trugen andere Bilder als dieselben Kategorien auf der Karte,** etwa eine Zielscheibe für Kurioses. Zeichen und Farbe kommen jetzt aus der ersten Kategorie des Themas. | 3 | behoben (P140, Teil 2) |
| E-838 | **Bei großer Schrift bestand der Knopf „Tipps“ in der Jagdpille nur aus dem Emoji,** ohne das Wort für die Sprachausgabe. Ein eigener Test dafür fehlt. | 3 | behoben (P140, Teil 2) |
| E-839 | **Gold, Bernstein und die gefaltete Karte lagen auf hellen Kacheln unter 3 zu 1.** Alle drei sind dunkler, der Kontrasttest misst sie auf allen drei Gründen. | 4 | behoben (P140, Teil 4) |
| E-840 | **An der Rallye-Station fehlte neben „Sammeln geht nur vor Ort“ das Zeichen.** Jetzt steht dort die Nadel, mit Test. | 4 | behoben (P140, Teil 4) |
| E-841 | **`✓ ✗ → ♥ ♡ ▾ ▲` fehlen in allen Schriften der App, `№` in neun von zehn.** Jetzt gezeichnet (`text_symbols.dart`), `№` aus Nunito SemiBold. `font_characters_test.dart` prüft die Texte gegen die Schriften. | 4 | behoben |
| E-842 | **Den Trophäenkatalog zeigte kein Bildschirm.** Gelöscht samt Daten, Generatorblock und Tests. | 4 | behoben |
| E-845 | **Android-Tablets waren auf Hochkant gesperrt,** über eine Ausnahme, die mit targetSdk 37 endet. | 3 | behoben (P143) |
| E-846 | **Dialoge und zwei Blätter hatten keine Höchstbreite** und zogen sich über das ganze Tablet. | 3 | behoben (P143) |
| E-847 | **Beim Drehen rechnete der Kartennachweis mit neuer Breite und alter Lage der Pille.** Der Abstand wurde negativ, im Debug-Build brach der Aufbau ab. | 3 | behoben (P143) |
| E-848 | **Das Namensschild in der Geschichten-Vorschau warf bei reduzierter Bewegung einen Fehler, sobald sich die Breite änderte.** | 3 | behoben (P143) |
| E-849 | **Kurze Meldungen unten gingen auf Tablets über die volle Breite.** Jetzt 520 breit und mittig (`AppWindowTheme`), Handys unverändert. | 4 | behoben |
| E-853 | **Handgepflegte Texte, die niemand mehr zeigt.** Sechs Schlüssel entfernt, `unused_texts_test.dart` hält neue draußen. In den erzeugten Dateien bleiben die aus der PWA. | 4 | behoben |
| E-854 | **Beim Beitritt als Gast war die Lücke zwischen zwei Hinweisen doppelt so groß.** Ein leerer Platzhalter für J141 zählte als Zeile. | 4 | behoben |
| E-857 | **Der Plan gab der Leitung unterwegs Antworten und Punkte, gegen J245.** Ihr Stand enthält beides nicht mehr. | 2 | behoben (P126, R17) |
| E-858 | **War das letzte Team fertig, endete die Rallye sofort,** eine Korrektur der Leitung kam zu spät. Jetzt steht das Finale dazwischen, bis zum ersten aufgedeckten Platz lässt sich korrigieren. | 2 | behoben (P126, R18) |
| E-859 | **Nach einer verlorenen Antwort hätte die App eine Korrektur doppelt gebucht.** `RoundAction.addsUp` behält jetzt die Kennung. | 1 | behoben (P126, R17) |
| E-860 | **Gehen, Absetzen und Mitspielerliste kannten nur eine Leitung** und hätten Vertretungen ihr Team genommen. Jetzt `isHost` und `isLead`. | 2 | behoben (P126, R17) |
| E-861 | **Ohne eigenes Netz hätte die Leitung nach 20 Minuten alle Teams für still gehalten.** Gemessen wird mit der Serverzeit des letzten Stands. | 2 | behoben (P126, R17) |
| E-862 | **Eine geschlossene Station zählte in Karte, Fortschritt und Ergebnis noch mit.** | 2 | behoben (P126, R17) |
| E-863 | **Wer nur leitete, sah im Ergebnis „0 Punkte“ und eine leere Stationskarte.** | 3 | behoben (P126, R17) |
| E-864 | **Rückfragen der Rallye brachen bei Schrift 3,0 mitten im Wort um.** | 3 | behoben (P126, R17) |
| E-865 | **Die acht Bilder ohne Text und die Feature-Grafik in `docs/store/screenshots/google-play/` zeigen noch Emojis und das alte Kirchenblau.** Sie fallen weg, sobald die neue Reihe eingereicht wird (J310). | 3 | offen |
| E-866 | **Die Karte in den Store-Bildern war eine bereinigte ältere Aufnahme.** Am 24.12.2026 mit der heutigen Karte neu gebaut, die Türme geben auf „Jeden Morgen“ die Knöpfe frei. Dabei fiel auf, dass Bild 1 Karte ohne Nachweis zeigte, der steht jetzt da. Für Apple fehlen noch Aufnahmen vom iPhone. | 4 | behoben |
| E-869 | **Eine Rallye ließ sich für heute auf eine vergangene Uhrzeit legen.** Jetzt zählt die Uhr am Treffpunkt, auch bei „Andere Uhrzeit“, beim Ändern, im Planer und im gespielten Server. | 3 | behoben (P145), der echte Server muss es auch prüfen (D121) |
| E-870 | **Die Karte meldete „Schnitzeljagd geschafft!“ auch bei 0 von 3 gelösten Rätseln.** Jetzt „Schnitzeljagd beendet“ wie im Ergebnis (J312). | 4 | behoben (P145) |
| E-871 | **Im Kiosk blieb der Reiter „Profil“ am Handy nach dem Antippen abgeschnitten.** Die Reihe rollt jetzt mit, in der Rangliste auch. | 4 | behoben (P145) |
| E-872 | **Nach dem Drehen ins Querformat stand die Figur manchmal unter der Tab-Leiste.** Bei 3 von 18 Drehungen, eine einzige Nachfrage nach 300 ms reichte nicht. Rest von E-682. Jetzt wird bis 4 Sekunden lang viermal gefragt, 22 Drehungen am Emulator ohne Fehler. | 3 | behoben (P145), am echten Tablet zu prüfen |
| E-873 | **Quer rückten Seiten auf Tablets mit Kamera am Rand nach rechts,** und der Streifen daneben rollte nicht. Der Schutzrand galt in der Spalte weiter. | 3 | behoben (P145) |
| E-874 | **Mit der Tab-Taste war die App kaum bedienbar.** Knöpfe waren nackte `GestureDetector`. Jetzt `TapArea`, `FocusRing` und `FocusTrap`, geprüft von `keyboard_test.dart`. Ferne Ballons und Haufen erreicht die Tastatur nicht. | 3 | behoben (P145), am Gerät zu prüfen |
| E-875 | **Wo auf der Karte die Figur steht, war das Mausrad auch in anderen Tabs tot.** Die WebView der Figur bleibt im Android-Fenster liegen und schluckte das Rad. `MainActivity` gibt es jetzt direkt an Flutter. | 4 | behoben (P146), am Emulator gemessen |
| E-876 | **Rallye, Kleinigkeiten.** „‹“ setzt der gemeinsame Kopf, Einzelfragen werden nicht gezählt, Handys heißen wie ihr Team, Teamfarben sind auch bei Farbschwäche verschieden (`team_look_test.dart`), ohne Netz erklärt sich die leere Karte. | 4 | behoben (P145) |
| E-877 | **Karte und Reisebuch, Kleinigkeiten.** Pille im Dunkeln dunkel, Zahl auf Haufen mit kräftigerem Rand, „+1.000“ mit Punkt, „Tinte“ im Kiosk mit Kante. Tageskreis und Pille über Ballons sind gewollt (E12). | 4 | behoben (P145), Zahl auf Haufen am Gerät zu prüfen |
| E-878 | **Der Dialog „Wirklich abmelden?“ stand quer nicht mittig und sagte am Tablet „Handy“.** Alle Dialoge stehen auf Tablets jetzt in der Bildschirmmitte. | 4 | behoben (P145) |
| E-881 | **Der Buchstabe `č` (Sečovlje bei Piran) fehlt in neun von zehn Schriftdateien.** Das Gerät hilft mit seiner Schrift aus. Betrifft jede Stadt mit slawischen Namen, Abhilfe wären Schriftdateien mit mehr Zeichen. | 4 | offen |
| E-882 | **`rally.meet.failed` zeigt kein Bildschirm.** Ausnahme in `unused_texts_test.dart`. Anzeigen oder löschen. | 4 | offen |
| E-883 | **Gäste konnten einen Kommentar nicht melden.** Jetzt per Mail wie bei E-818. Personen sehen Gäste nicht. | 4 | behoben (P145) |
| E-889 | **Der gespielte Server rechnete den Bonus fürs Ankommen immer mit „niedrig“,** egal was im Plan stand. | 2 | behoben (P126, R18) |
| E-890 | **Die Regel T135 sah für die ganze Siegerehrung einen Schritt vor.** Ein Tippen hätte alles verraten, jetzt kommt jeder Platz einzeln. | 2 | behoben (P126, R18) |
| E-891 | **Korrekturen waren in der ganzen Auflösung erlaubt.** Ein Team hätte einen schon gezeigten Platz verlieren können. | 2 | behoben (P126, R18) |
| E-892 | **Ein Doppeltipp auf „Nächster Platz“ hätte zwei Plätze auf einmal gezeigt.** | 2 | behoben (P126, R18) |
| E-893 | **Der rote Hauptknopf im Spiel war 44 statt 48 Punkte hoch.** | 3 | behoben (P126, R18) |
| E-894 | **Bei 320 × 568 und Schrift 3,0 brachen Teamname und Textknöpfe der Rallye mitten im Wort um.** | 3 | behoben (P126, R18) |
| E-895 | **Im Probebetrieb spielten die Teams nicht, wenn jedes Team ein Handy hat.** Die gespielte Person hielt ihr eigenes Handy für einen Menschen. | 3 | behoben (P126, R18) |
| E-897 | **Eine Rallye aus dem Planer hätte zwei Entwürfe bekommen,** weil sie eine Kennung vom Handy und eine vom Server hat. Beide meinen jetzt denselben. | 2 | behoben (P126, R14) |
| E-898 | **Ohne Netz hätte der Planer „keine Geschichten“ gemeldet,** weil die gewählte Stadt dann unbekannt ist. Jetzt gilt die Stadt der Geschichten im Umkreis von 20 km. | 2 | behoben (P126, R14) |
| E-899 | **Auf Englisch stand im Planer „3 teams in all of 4“,** der Text war für eine andere Stelle geschrieben. | 3 | behoben (P126, R14) |
| E-907 | **Mit einer Tastatur zog Android einen grünen Rahmen um die ganze App.** `defaultFocusHighlightEnabled` ist jetzt aus. | 4 | behoben (P145), am Emulator bestätigt (P146) |
| E-908 | **Weitere Texte sagen am Tablet „Handy“,** etwa 11 Stellen in `app_strings_supplement.dart` (Anmeldung, Standort, Kamera, Foto, Uhrzeit). | 4 | offen (J325) |
| E-915 | **Store-Bild 5 zeigte ein fremdes Foto ohne den Namen des Fotografen.** Jetzt steht unten am Rand der Nachweis (J328), Text aus `city_pictures.dart`. Urheber und Lizenz des Hintergrundfotos der dunklen Reihe fehlen weiter, sie bleibt gesperrt. | 2 | behoben |
| E-916 | **Der Pfeil „›“ klebte am langen Titel der Geschichte des Tages,** ebenso bei „Schon gelesen“ und den Kapiteln. `RowArrow` bringt den Abstand mit und steht auf der Mitte der Zeile. | 4 | behoben (P145) |
| E-919 | **„Fragen überall offen“ hätte den Tempo-Bonus gekostet,** weil die Tempoprüfung auch ohne Weg dazwischen griff. | 2 | behoben (R15) |
| E-920 | **1,4 galt nicht neben 1,5, obwohl 0,1 Abstand erlaubt war** (Fließkomma). Verglichen wird jetzt in Tausendsteln. | 2 | behoben (R15) |
| E-921 | **Eine Station ohne Frage bekam beim Tauschen des Orts wieder eine Frage von FACT.** | 2 | behoben (R15) |
| E-922 | **Stationen ohne Frage zählten im Ergebnis und in der Höchstpunktzahl mit** und standen als „offen“ da. Jetzt „dort gewesen“. | 2 | behoben (R15) |
| E-923 | **Ein neuer Vorschlag im Planer hätte alle eigenen Fragen gelöscht,** ausgelöst durch Dauer, Treffpunkt oder Anlass. Eigenes bleibt jetzt stehen. | 1 | behoben (R15) |
| E-924 | **Zu langer eingefügter Text verschwand ohne Hinweis.** Er wird jetzt gekürzt. | 3 | behoben (R15) |
| E-925 | **Zwei vertauschte Buchstaben galten als zwei Fehler,** auch in der Gästeliste. | 3 | behoben (R15) |
| E-926 | **Wechselte die Art der Frage bei offener Lösung, stürzte das Tippen ab.** Der gewöhnliche Weg war nicht betroffen. | 3 | behoben (R15) |
| E-927 | **Die Vorschau zeigte bei Fragen von FACT immer ein Textfeld,** auch bei einer Auswahl. | 3 | behoben (R15) |
| E-931 | **Ein Foto, das schon hochgeladen, aber noch nicht eingereicht ist, löscht der Server erst mit dem nächsten Abschicken,** wenn man es vom Entwurf nimmt, sonst nach 30 Tagen. Sehen kann es bis dahin niemand sonst. | 3 | offen |
| E-932 | **Der Entwurf #125 lässt beim Entfernen den Ablehnungsgrund stehen.** Ein zurückgezogenes Foto sähe aus wie von der Redaktion entfernt, die App bietet dort deshalb keinen Knopf an. | 4 | offen (D120) |
| E-933 | **Die Datei eines entfernten Fotos löscht der Entwurf #125 erst bei der nächsten Fotoprüfung,** ohne den stündlichen Lauf (D61) vielleicht nie. Lesen kann sie niemand mehr. | 3 | offen (D120), vor dem Einschalten |
| E-970 | **Die Function `ask-place` startete nicht.** `x as number <= 0` liest Node, die Laufzeit der Edge Functions aber nicht, deshalb waren alle Tests grün. `runtime-syntax-test.ts` passt jetzt auf. | 2 | behoben (P130), Bündeln mit der echten Laufzeit geprüft |
| E-935 | **Die Karte im Planer klebte am Standort und zeigte keine Geschichten**, wenn sie länger brauchte als das Blatt. | 2 | behoben (P146) |
| E-936 | **„Auf der Karte wählen“ war 1,3 Sekunden einfarbig grün.** Die zweite Karte erscheint jetzt erst fertig gezeichnet. | 3 | behoben (P146) |
| E-937 | **Die Tab-Taste hielt auf der Karte an drei Stellen, die man nicht sieht.** | 4 | behoben (P146) |
| E-938 | **Deutsche App auf einem Handy mit 12-Stunden-Uhr: keine Uhrzeit nach 12 möglich.** | 2 | behoben (P146) |
| E-939 | **Der Satz zur vergangenen Uhrzeit lag hinter „Weiter“.** | 4 | behoben (P146) |
| E-940 | **Die Stationenliste rutschte nach dem ersten Pfeil unter dem Finger weg.** | 3 | behoben (P146) |
| E-941 | **Der Knopf hieß „Weiter ohne Liste“, obwohl Namen im Feld standen.** | 4 | behoben (P146) |
| E-942 | **Probebetrieb: Lücke über der Bildschirmtastatur.** | 4 | behoben (P146) |
| E-943 | **Gesperrtes „Rückgängig“ sah aktiv aus.** | 4 | behoben (P146) |
| E-944 | **Zwei gleiche Antworten: Der Grund stand hinter der Tastatur.** | 3 | behoben (P146) |
| E-945 | **Fehlermeldung mitten im Tippen von „12,5“.** | 4 | behoben (P146) |
| E-946 | **Die Vorlesehilfe hörte beim Kartenwählen zwei Karten und falsche Sätze.** | 3 | behoben (P146), am Gerät nur beim Treffpunkt geprüft |
| E-947 | **Die Auswahl von Datum und Uhrzeit war rosa**, dieselbe Ursache wie E-317. | 4 | behoben (P146) |
| E-948 | **Schrift auf Rot war im Dunkeln dunkel:** `onPrimary` fehlte im Theme. | 4 | behoben (P146) |
| E-949 | **„Alle 1 sind da“.** Jetzt „Eine Person ist da“. | 4 | behoben (P146) |
| E-950 | **Im Finale war der Rahmen der Tastatur nach jedem Enter weg.** | 3 | behoben (P146) |
| E-951 | **Spielt die Leitung mit, blieb ihre Nachricht für immer bei „Gelesen: 2 von 3“.** | 3 | im Probebetrieb behoben (P146), Server offen (D122) |
| E-952 | **Die Tab-Taste hing fest**, wenn der Fokus in einem verlassenen Tab stand. | 3 | behoben (P146) |
| E-953 | **Punkte der Geschichten lagen auf der Fahne des Treffpunkts.** | 4 | behoben (P146) |
| E-954 | **Wischen, das auf der Figur beginnt, bewegte die Karte nicht.** Die Tippfläche der Figur ließ nichts durch. | 3 | auf Android behoben, am Gerät zu bestätigen; iPhone offen: die WebView nativ unberührbar machen |
| E-955 | **„Eure Punkte“ zeigt die Korrektur der Leitung nicht:** oben 150, die Liste ergibt 100. | 4 | offen, Vertragsänderung |
| E-956 | **Eine Frage am Bier- und Oktoberfestmuseum verspricht „Wer am nächsten liegt, gewinnt“, gewertet wird nur richtig oder falsch.** | 3 | offen, Inhalt |
| E-957 | **Kleinigkeiten beim Leiten:** Der zweite Tipp traf die Teamzeile darunter, die Neuigkeitenkarte verschob den Inhalt, das Textfeld lag hinter „Abschicken“. | 4 | behoben: 400 ms Tipp-Pause, Textfeld steht fest |
| E-958 | **Kleinigkeiten bei Texten:** „Die Frage öffnet sich“ an Stationen ohne Frage, „Termin: Termin steht noch nicht fest“, „1 von 2 Teams haben“. | 4 | behoben |
| E-959 | **Einmal „FACT isn't responding“ direkt nach dem Aufspielen**, bei stark ausgelastetem Emulator. Ursache nicht belegt. | 3 | offen, am echten Handy beobachten |
| E-960 | **Der Benutzername eines gelöschten Kontos ist sofort wieder frei.** | 4 | so gewollt (J29) |
| E-961 | **Ein weiches Löschen über die Admin-API ließe den Login als Zeile stehen.** P79 löscht hart. | 3 | behoben (P79) |
| E-962 | **Freitext im Protokoll der Redaktion kann einen Namen enthalten,** das Löschen findet ihn nicht. | 3 | offen, Regel für die Redaktion |
| E-963 | **Mit gültigem Token lässt sich ohne das alte Passwort ein neues setzen** (`secure_password_change = false`). | 2 | offen (J348) |
| E-964 | **`user_banned` verrät bis zum Ende der Löschung, dass ein Konto geschlossen ist.** | 4 | offen, hingenommen |
| E-965 | **Andere Geräte räumen erst auf, wenn ihre Sitzung endet,** ohne eigene Meldung. | 4 | offen |
| E-966 | **Eine Mail „dein Konto ist gelöscht“ gibt es noch nicht.** Braucht den Maildienst. | 4 | offen (J76) |
| E-967 | **Wer eine gelöschte Person blockiert hatte, sieht deren stehen gebliebene Geschichten wieder.** | 4 | offen |
| E-968 | **Ein Entwurf, der eine Löschfunktion mitbringt, muss sie selbst an `postgres` freigeben,** sonst scheitert jede Kontolöschung. Betrifft #119, #125 und #126. | 1 | behoben in den Entwürfen (`5f8cdccc`, `8534ab50`, `a7ec170a`), nicht live |
| E-971 | **Ein Redaktionsbild an einer Geschichte hätte „Geschichten entfernen“ beim Löschen blockiert.** | 2 | behoben (P128) |
| E-972 | **Ein Faktentwurf mit zurückgezogenem Bild ließ sich nie mehr veröffentlichen.** | 3 | behoben (P128) |
| E-973 | **Der Server nahm Bilder ohne Urheber, Fundstelle oder Lizenzlink an,** auch NC und ND. Nur das Werkzeug prüfte. | 2 | behoben (P128) |
| E-974 | **Zurückgezogene Bilder blieben bis zu 24 Stunden im Zwischenspeicher.** Jetzt höchstens eine Stunde. | 3 | behoben (P128) |
| E-975 | **Die kleine Fassung war im Kopf der Geschichte unscharf und durfte 3 MB groß sein.** Jetzt 800 Pixel und 300 KB. | 3 | behoben (P128, J350) |
| E-976 | **Der Lesemodus zeigte weder Lizenzlink noch Fundstelle,** die große Ansicht gar keinen Nachweis. | 2 | behoben (P128) |
| E-977 | **`hint_media` nannte weder Titel noch Lizenzlink.** | 3 | behoben (P128) |
| E-978 | **Das Werkzeug schickte „PD“, die App hätte es unübersetzt gezeigt.** | 4 | behoben (P128) |
| E-979 | **Zurückziehen verlangte eine Kennung, die kaum jemand kennt.** Jetzt geht auch Adresse oder `stadt/slug`. | 4 | behoben (P128) |
| E-980 | **Dem Entwurf #125 fehlt das Recht auf `erase_photo_person`,** siehe E-968. | 1 | behoben im Entwurf (`8534ab50`), `account_files` nennt jetzt auch die Fotos, nicht live |
| E-981 | **Wie viel Speicher FACT belegt, ist nie gemessen.** Google setzt ab 15.02.2027 Grenzen. | 3 | offen (P148) |
| E-982 | **Der iOS-Lauf auf GitHub war grün, zeigte aber nur „FACT konnte nicht starten“.** Beim Bau fehlten die Serverdaten. Gefunden am Bildschirmfoto, kein Test hatte es bemerkt. | 3 | behoben: erfundene Serverdaten im Ablauf, Test hält sie fest. Der neue Lauf zeigt den Startbildschirm |
| E-983 | **Der iOS-Bau für das Gerät hing auf GitHub 47 Minuten** und brach an der Zeitgrenze ab, sonst dauert er fünf. Vermutlich bremste der weiterlaufende Simulator, belegt ist es nicht. | 4 | Simulator wird vorher beendet, eigene Zeitgrenze von 25 Minuten |
| E-1000 | **`supabase db reset` auf eine entfernte Datenbank scheitert mittendrin,** weil die Rolle `fact_runtime` noch da ist. Danach fehlt das Schema `app`. | 2 | Abhilfe in `docs/operations/sicherung.md`, nur lokal nachgestellt |
| E-1001 | **Bilder stecken in keiner Sicherung der Datenbank.** Fehlt die Datei, kommt Fehler 500, neu hochladen hilft vermutlich nicht, weil das Bild einen neuen Namen bekommt. | 3 | Kopierbefehl in `docs/operations/sicherung.md`, zu lösen, bevor Nutzer Fotos hochladen |
| E-1002 | **OpenSSL verschlüsselt jede Größe, entschlüsselte 2,5 GB aber nicht mehr** (1,5 GB ging). | 4 | `sichern.sh` bricht bei 1,4 GB ab |
| E-1010 | **Esc tat unter Android nichts, bis man Tab drückte oder in ein Textfeld tippte.** Im Fenster hatte nichts den Fokus. | 3 | behoben (P153), am Emulator geprüft, kein automatischer Test |
| E-1011 | **Beim Schreiben einer Geschichte gingen Buchstaben verloren,** sobald die vierte Zeile begann: Flutter baute das Textfeld neu auf. | 2 | behoben mit Test (P153) |
| E-1012 | **Beim Abmelden meldete die App einen folgenlosen Absturz,** weil die Karte mitten im Vorgang verschwand. | 3 | behoben mit Test (P153) |
| E-1013 | **Das Zeichen „Inschrift“ war im Rätselkopf ein leeres weißes Kästchen,** die Ziffern lagen hell auf hell. | 4 | behoben (P153), Test für alle Zeichen (J377) |
| E-1014 | **Das Mausrad zoomt die Karte unter Android nicht.** | 4 | offen, betrifft nur Geräte mit Maus |
| E-1015 | **„Verfasser blockieren“ steht auch an Geschichten gelöschter Konten.** Die App kann das nicht erkennen, der Server sagt nur, ob ein Name dabeisteht. | 4 | offen (J378, D129) |
| E-1016 | **Das Städte-Blatt nannte weniger Geschichten als das Reisebuch,** weil es die von Nutzern wegließ. | 4 | behoben (P153, J379), Startbildschirm zählt ebenso |
| E-1017 | **Die Karte „Nächster Fakt“ sprang bei zwei fast gleich weiten Geschichten mit jeder GPS-Schwankung hin und her,** auch im Stand. Die Quelle macht es genauso (`screen-map.jsx:2477-2485`). | 3 | behoben: Die gezeigte bleibt, bis eine andere 25 m näher ist oder sich schon einsammeln lässt (`next_fact.dart`, zuerst 15 m, seit der Rechnung zu P147 derselbe Wert wie in „Losspazieren“). Auf der Straße hat das noch niemand geprüft |
| E-1018 | **Regelkern von „Losspazieren“, Funde der Gegenprüfung vor dem Anschließen:** Sitzen galt bei mehr als 12 m GPS-Streuung als Gehen, mit 0,6 m/s kam nie eine Meldung, „Ruhe für heute“ von kurz vor Mitternacht machte den neuen Tag still, eine einmal falsch gestellte Uhr hielt den Tag wochenlang fest, ein Start nach langer Pause endete sofort, kaputte Zahlen ließen das Speichern scheitern | 3 | behoben, je Punkt ein Test (`lib/features/walk/domain/`). Auf der Straße nicht geprüft |
| E-1019 | **Überall lesen (P156), zwei Dinge, die der Schalter allein nicht löst:** Die Vorschau am Ballon der Karte hat keine Lesesperre, sie öffnet die Akte aus der Ferne aber gar nicht. Mit Schalter kommt man fern nur über Gemerktes, eigene Kommentare, die Rallye oder einen Link zum ganzen Text. Und `map.teaser.fallback` verspricht weiter, man erfahre es „erst vor Ort“. Beides braucht einen Ablauf und Wortlaut von Janek (J382). Außerdem: Der Regelkern von Losspazieren hat „gelesen“ nie selbst aus der Liste genommen, er nahm nur das Ziel weg. Die Liste der offenen Orte liefert der spätere Aufrufer, der Vertrag „offen heißt nicht eingesammelt“ steht jetzt am Ereignis. Kommentare folgen dem offenen Text und erscheinen mit beiden Schaltern auch aus der Ferne. | P156 | offen, wartet auf J382 |
| E-1020 | **„Spielen“ aus (P157), was der Schalter nicht mitnimmt:** Drei Texte versprechen weiter Rätsel oder Jagd (`map.coinsWithAccount`, `ranking.pointsNote`, `editorial.quality.title`). Die Medaille „Rätselfuchs“ (`riddler`) ist ohne Rätsel unerreichbar und steht trotzdem im Profil, `teamplayer` (Entwurf) ebenso. Die Store-Unterlagen (`docs/store/eintrag-google-play.md`, `eintrag-app-store.md`, `prueferpaket.md`, Bilder 04 und 05, `tool/store_bilder/szene.js`) bewerben Rätsel und Jagd und dürfen so nicht eingereicht werden. Die Geschichte des Tages behält ihre Quizfrage. Der Zweig des Reiters bleibt im Baum, damit die Nummern der übrigen Zweige stehen; die Leiste rechnet deshalb mit der Liste der sichtbaren Reiter statt mit `ShellTab.index`. | P157 | offen, wartet auf J383 |
| E-1021 | **Kleine Orte, zwei Messungen an München.** (1) Ein Vorfilter per Skript hätte 1.033 der 2.849 Artikel ungelesen verworfen. 196 der 996 gezeigten Orte stammen aus diesen 1.033, also jeder fünfte. (2) Stichprobe von 60 geschriebenen Texten gegen ihre Artikel: 54 fehlerfrei, 4 verschoben (Jahreszahl am falschen Verb, hinzugefügtes „noch immer“), 2 falsch. Das Gegenlesen aller 1.002 Texte ließ 847 unverändert, berichtigte 149 und strich 6 Orte, an denen nichts mehr zu sehen ist. | P158 | Folgerung im Verfahren (E17): kein Vorfilter per Skript, das Gegenlesen ist Pflichtstufe |
| E-1022 | **Kleine Orte, bekannte Orte fehlten und die Kosten waren unterschätzt.** (1) Die Auswahlregel hat bekannte Orte nach ihrer Art aussortiert (Geschäft, Brauerei, Sporthalle, Club). Dazu gingen 14 Orte verloren, deren Artikeltext leer geladen wurde. Gefunden erst durch die Nachfrage des Inhabers und eine Blindprüfung an 200 Orten. (2) Claudes erste Hochrechnung der Kosten für Deutschland lag um den Faktor drei zu niedrig, bis eine echte Tranche gemessen war. | P163 | (1) Regel geändert (E19: Bekanntheit vor Art, leere Artikel melden), München nachgezogen. (2) berichtigt, weitere Tranchen warten auf J392 |
| E-1023 | **Kleine Orte München: vier Ereignisse stehen als Orte im Bestand** (zwei Anschläge von 2016 und 2024, ein Flugzeugabsturz von 1960, eine Ausstellung von 1925). Der Filter für Ereignisse entstand erst mit der Umland-Tranche und lief nie über München. Gefunden beim Ansehen eines Standbilds der Skizze, nicht durch eine Prüfung. Dazu: Ein Helfer meldete, am Beispielort gebe es keinen dritten Satz. Die Daten sagen das Gegenteil. | P164 | offen: München durch den Filter schicken, bevor etwas davon in die Datenbank geht. In der Skizze ausgeblendet |
| E-1024 | **Die meisten Unterseiten haben keinen Übergang und auf iOS kein Zurückwischen.** go_router 18.0.0 sucht das `MaterialApp` aus `package:material_ui` (`lib/src/pages/material.dart:7-12`), die App nutzt das aus `flutter/material.dart`. Jede Route, die nur `build` überschreibt, bekommt deshalb eine `NoTransitionPage` (`builder.dart:369`). Betrifft unter anderem Impressum, Bildnachweise, Blockierte, Kiosk, Anmeldung und Creator. Gefunden beim Bau der Seiten hinter „Entdecken“, dort sofort richtig gebaut. | P168 | behoben (P169), ein Test geht über alle Routen |
| E-1025 | **„Noch … m · Hinlaufen“ führte aus „Entdecken“ nirgendwohin.** Der Knopf schloss nur die Seite, weil er die Karte darunter voraussetzt (`fact_page.dart`, `_walkThereButton`). Jetzt öffnet sich die Karte und fliegt zum Ort. Nach einem Kaltstart fiel der erste Flug noch aus: Der Kartenhost verwirft jede Absicht vor der ersten Fläche (`intent_dropped cause=no_surface`), und der Sky-Fall hätte ihn danach überschrieben. Der Wunsch wartet jetzt im Feature, bis die Karte steht (`fact_collect_overlay.dart`, `_deliverPendingFlight`), und ersetzt dann den Sky-Fall. Am Emulator dreimal nach Kaltstart geprüft. | 2 | behoben (P172) |
| E-1026 | **Ohne Netz sah Beispielinhalt auf „Entdecken“ wie echter aus.** Statt eines Hinweises standen dort erfundene Städte und Titel, die auf Tippen nichts taten. Nur hinter `discover`. Der Hinweis mit „Nochmal versuchen“ steht jetzt direkt unter dem Stadtnamen. | 2 | behoben (P172) |
| E-1027 | **Wachte die App direkt auf „Entdecken“ auf, fehlte die Geschichte des Tages.** Gelesen wurde der Feed nur, wenn die Karte ihn schon geladen hatte. Jetzt lädt, wer zuerst da ist, insgesamt ein Abruf. | 3 | behoben (P172) |
| E-1028 | **„Entdecken“ bot Städte ohne Geschichten an**, das Stadtblatt nicht. Beide nutzen jetzt `cityOverviewOf`. | 3 | behoben (P172) |
| E-1029 | **Die leere Geschichte des Tages führte immer zur Karte**, auch wenn man aus „Entdecken“ kam. | 4 | behoben (P172) |
| E-1030 | **Der Tourenfilter „Über 2 Std.“ brach bei normaler Schrift allein um.** | 4 | behoben (P172) |
| E-835 | **Drei Teile im Kiosk waren kaum oder gar nicht zu bekommen**, weil zwei Städte nur bis Level 6 reichen: Goldschnitt (7), „Lebende Legende“ (9), goldene Spur (6). Jetzt 5, 6 und 5. | 3 | behoben (P144) |
| E-836 | **Eine Stufe hieß in der Jagd „Urgestein“ und im Rätsel „schwer“, eine Kategorie mal „Fun-Fact“, mal „Kurioses“.** | 4 | behoben (P144) |
| E-712 | **Nach dem Löschen eines Kontos steht die E-Mail-Adresse noch in `auth.audit_log_entries`.** Unsere Seite zum Löschen verspricht das Gegenteil. | 2 | offen (D77, J229) |
| E-713 | **Mit einem alten Anmeldeschlüssel ließe sich nach dem Löschen noch eine Datei hochladen,** wenn die Regel des Speichers nicht `is_registered()` prüft. | 2 | Regel vorgeschlagen (D79) |
| E-714 | **Im Entwurf der Rallye galt ein geschlossenes Konto als Gast.** | 2 | behoben im Entwurf (PR #121) |

E-705 bis E-711 und E-715 bis E-719 betreffen nur den Entwurf zum Löschen des Kontos und stehen
in `docs/rebuild/p79-vorschlag-konto-loeschen.md` (PR #130).

## Wie Tests hier blind werden

Jedes Muster unten ist in diesem Repository einmal aufgetreten und hat eine
grüne Suite über eine falsche Aussage laufen lassen. Wer hier einen Test
schreibt, liest das **vorher**, sonst kostet es beim nächsten Mal wieder einen
halben Tag.

1. **Ein Zeilenumbruch ist kein Überlauf.** Flutter meldet nichts, es bricht
   einfach um, und `takeException()` bleibt leer. Beleg: die Sprachzeile des
   Startbildschirms stand sichtbar als „Deutsc / h", obwohl Tests für genau
   diese Zeile existierten. Ursache war `Row` mit `Expanded`, das die Breite
   verteilt, bevor es die Kinder nach ihrem Bedarf fragt: eine Karte braucht
   127,1 Pixel min-content, verfügbar waren 118. Zweiter Beleg: die
   Fremdanmeldungs-Knöpfe waren bei Systemschrift 2.0 unterschiedlich hoch (64
   gegen 104 Pixel), gesehen hat es keiner der vier Skalierungstests. Ein Test,
   der Rechtecke misst, findet beides sofort.
2. **Ein `Stack` clippt lautlos.** Beleg: `TourBubble` schnitt bei
   Systemschrift 2.0 auf kleinen Geräten Text ab, ohne einen Überlauf zu melden.
   Die richtige Lösung lag zweimal im selben Ordner, `TourHeroView` und das
   Testmuster aus `signup_page_test.dart`, nur bei der Blase fehlte sie.
3. **Ein Testrahmen ohne die Vorfahrenkette der App misst die falsche Sache.**
   Beleg: E-40, `map_top_chrome_test.dart` pumpte ein nacktes `MaterialApp`. Der
   Rahmen steht jetzt auf `FactTheme.light()` plus `Material`, und **keine
   einzige Maßzahl hat sich dadurch geändert** — der Test hatte die ganze Zeit
   recht und trotzdem über die falsche Sache.
4. **Ein Bildtest, der die Fläche misst, sieht den Inhalt nicht.** Dreimal in
   einer Woche passiert, zwei davon benannt: die Ballon- und Gruppenbilder in
   den Schritten 15 und 16, die Nah-Animation in Schritt 17. Man konnte Emoji,
   Rahmen, Farbring, Drehrichtung und Schattenlage ändern, ohne dass etwas
   anschlug. Zahlen in den jeweiligen Abschnitten.
5. **Ein Tipp, der außerhalb des Sichtfelds landet, trifft nichts, und Flutter
   warnt nur.** Beleg: vier Skalierungstests in Schritt 21 tippten „Mehr
   anzeigen" an, der Knopf lag bei doppelter Systemschrift außerhalb des
   Sichtfelds, zwei der vier Kombinationen waren dadurch blind. Im Lauf standen
   zwei Warnungen, und ein grünes Gate hat sie durchgewinkt. Gegenmittel, seitdem
   in dieser Testdatei gesetzt: `WidgetController.hitTestWarningShouldBeFatal =
   true`, damit ein Fehlgriff ein Fehler ist statt einer Zeile, die niemand
   liest.
6. **Umbruch, Ellipse und Überlauf sind drei verschiedene Dinge, und
   `takeException()` sieht nur das dritte.** Beleg: in Schritt 21 überlebte eine
   Mutation, weil der Ortsname bei gleichen Flex-Anteilen ein
   **Auslassungszeichen** bekommt, ohne dass eine Ausnahme fällt. Jetzt misst
   der Test `RenderParagraph.didExceedMaxLines`.
7. **Dart kanonisiert `const`.** `expect(const FactId(7), const FactId(7))`
   prüft nichts, beide Seiten sind dasselbe Objekt, und eine Mutation von `==`
   auf `identical` überlebt. Beleg: zweimal in den Wertobjekt-Tests aus Schritt 5
   und einmal bei `AuthSession.==`, wo mit dem Gleichheitstest zugleich der Test
   gegen das Erneuerungs-Gewitter im Router wertlos war; nach der Korrektur
   fällt die Mutation an fünf Stellen. Das richtige Muster steht in
   `auth_session_test.dart`. Echte Sitzungen entstehen zur Laufzeit und sind
   nicht konstant.
8. **`SelectableText` und `EditableText` tauchen in `find.byType(RichText)` gar
   nicht auf.** Wer Textstile über Finder einsammelt statt über einen Durchlauf
   des Renderbaums, übersieht jedes Eingabefeld. Beleg: E-40, die zweite Quelle
   `bodyLarge` blieb dadurch unbemerkt.
9. **Eine Begründung, die sich als gemessen ausgibt, wird nie nachgeprüft.** Das
   ist das teuerste Muster in diesem Projekt, sechs Fälle in einer Woche: die
   Verkürzung von Vorrangregel 2 auf einen Zeitpunkt; das Steuerfenster von
   200 ms, dessen Preis falsch beschrieben war; der leere Kompass-Befehl, dessen
   Begründung die Auto-Neigung vergaß; die Gestenarena als angeblicher Grund für
   bedingte Erkenner; die Zeilennummer `:451`, die auf eine Leerzeile zeigte und
   eine technische Aussage trug; und vier Ballon-Zahlen, die aus `coinMakeEl`
   korrekt abgeschrieben und trotzdem falsch waren. Dazu die 41 von 138 falschen
   Fundstellen im Karten-Chrome. Fundstellen und Begründungen sind hier
   Vertragsfläche, keine Zierde.
10. **Zwei Stellen, gleiches Muster, nur eine geprüft.** Das ist die Stelle, an
    der man in diesem Projekt suchen muss. Belege: die Anmeldung hätte E-Mail und
    Passwort vertauschen können und alle 614 Tests wären grün geblieben, weil nur
    der Notifier-Test `lastEmail` las, der Seiten-Test nie, während die
    Registrierung an derselben Stelle dicht war; `MapCameraChange` hatte den
    Gleichheitstest nicht, sein Zwilling `MapCameraView` schon; und die
    Durchreichung im echten Karten-Host hatte null Tests, während alles um sie
    herum vorbildlich getestet war.
11. **Eine eigene `MediaQuery` um `FactApp` verdeckt die echte.** `pumpWidget`
    steckt das Widget in ein `View`, und erst dieses legt `MediaQuery.fromView`
    an; die eigene sitzt darunter, `size` und `padding` fallen auf Null, und jede
    Layout-Zusicherung ist lautlos wertlos. Gemessen: 141 statt 0 als
    `view.padding.top`. Der richtige Weg ist
    `tester.platformDispatcher.accessibilityFeaturesTestValue`.
12. **`flutter test` sieht kein XML.** Eine Mutationsprobe hat belegt, dass der
    native Startbildschirm für die Suite vollständig unsichtbar ist: seine Farbe
    auf Weiß zu setzen überlebte alle vier Gates. Dafür gibt es jetzt
    Dateiprüfungen.
13. **`rootBundle` cacht das `Future` über Testgrenzen hinweg.** Ein Test, der
    einen Ladevorgang anstößt, ohne ihn abzuwarten, lässt ein totes `Future` in
    seiner `FakeAsync`-Zone zurück, und **jeder folgende Test** bekommt genau
    dieses. Beleg: vier Tests fielen mit „Bad state: No element", **ohne jede
    Ausnahme**, und sahen eine Karte, die ewig lädt. `rootBundle.clear()` im
    `setUp` behebt es.
14. **Zwei Helfer hängen im Rumpf von `testWidgets` bis zur
    Zeitüberschreitung:** `pumpEventQueue()` und `loadAppFonts()`. Der Aufruf
    gehört in `setUpAll`, weil im Rumpf eine `FakeAsync`-Zone läuft, in der echte
    Datei-Ein-/Ausgabe nie fortschreitet. Warum die Schriften überhaupt geladen
    werden müssen, steht oben unter „Echte Schriften in Widget-Tests".
15. **Ohne Mutationsproben sieht eine Testdatei vollständig aus und ist es
    nicht.** Beleg: in Schritt 7 überlebte „der Knopf Anmelden öffnet die
    Registrierung" die ganze Suite. Was einen guten Prüfauftrag ausmacht, steht
    in `HANDOFF.md` unter „Arbeitsweise mit Claude".
16. **Ein Test, der `lib/` nach einer Zeichenkette durchsucht, findet zuerst
    sich selbst, und wer das behebt, reißt ein Loch auf.** Beide Hälften sind
    in Schritt 27 passiert. Die Einstiegs-Wache des Rätsel-Sheets schlug im
    ersten Lauf an, weil in **ihrem eigenen Kopfkommentar** das Wort steht, nach
    dem sie sucht. Die naheliegende Behebung, vor dem Vergleich alles ab dem
    ersten `//` einer Zeile abzuschneiden, hat die Wache dann umgehbar gemacht:
    ein Konstruktoraufruf muss nicht **in** einer Zeichenkette stehen, sondern
    nur **dahinter auf derselben Zeile**, und ein Kartenschlüssel wie `'//r':`
    reicht. Die Review hat genau das als Probe gebaut, ein echter benutzbarer
    Einstieg, und er kam durch `dart format`, `dart analyze`, den
    Architektur-Check **und** die Wache. Wer eine Textsuche als Zusicherung
    benutzt, schreibt ihre bekannte Grenze in ihren Kommentar, sonst entschärft
    sie der Nächste beim ersten Fehlalarm.
17. **`MaterialApp` legt ein `AnimatedTheme` über seinen Inhalt.** Ein
    Themenwechsel im laufenden Baum blendet über `kThemeAnimationDuration`
    hinüber, und nach einem einzelnen `pump()` steht
    `Theme.of(context).brightness` noch auf dem alten Wert. Der Test sieht dann
    aus wie ein Fehler im Widget und ist einer im Rahmen. Beleg: der
    Themen-Test des Rätsel-Sheets, seitdem in zwei getrennten `testWidgets`
    statt einem.
18. **Eine Zusicherung gegen die Konstante, die sie festnageln soll, prüft
    nichts.** `expect(station.color, PuzzleSheet.stationLineColor)` ist immer
    wahr, egal welchen Wert die Konstante trägt; wer sie ändert, ändert beide
    Seiten der Gleichung. Beleg: beim ersten Mutationsdurchlauf von Schritt 27
    überlebten „Textschattenfarbe" und „Stationszeilen-Farbe", obwohl gerade
    Zusicherungen dafür geschrieben worden waren, und dieselbe Form steckte in
    zwei älteren Zeilen. Der Wert muss aus der **Quelle** kommen, nicht aus dem
    Code, den er bewachen soll. Verwandt mit Muster 9: die Zusicherung sieht
    gemessen aus und ist es nicht. **Zweiter Beleg am 03.09.2026, Schritt 46:**
    `closeTo(844 * LibraryCoverView.illustrationHeightFactor, 0.01)` hat die
    Mutation von 0,58 auf 0,50 überlebt. Das Muster stand da, war gelesen und
    ist trotzdem wieder entstanden, weil eine Rechnung mit einer Konstante
    weniger nach „gegen sich selbst geprüft" aussieht als ein direkter
    Vergleich. **Die Regel ist damit schärfer als „nicht vergleichen":** eine
    Konstante des Produktivcodes darf in einer Zusicherung überhaupt nicht
    vorkommen, auch nicht als Faktor.
19. **`toImage()` hängt im Rumpf von `testWidgets` bis zur Zeitüberschreitung.**
    Zehn Minuten ohne eine einzige Meldung. Das ist Muster 14 mit einem dritten
    Helfer neben `pumpEventQueue()` und `loadAppFonts()`, und der Ausweg ist
    hier ein anderer: nicht `setUpAll`, sondern `tester.runAsync`. Der
    Unterschied zu Muster 13 ist die **Zone**, nicht die Zeit.
20. **Zwei Ereignisse reichen nicht, um „die letzte gewinnt" von „die erste
    gewinnt" zu unterscheiden.** Wo ein Aufbau genau **einen** Vorgang merkt,
    während ein anderer läuft, sind beide Regeln bei zwei Ereignissen identisch:
    das erste läuft, das zweite wird gemerkt, es gibt nichts zu verdrängen. Erst
    das **dritte** trennt sie. Beleg: die Sequenzsicherung des Gruppen-Tipps in
    Schritt 15. Die Mutation `_pendingGroupTap ??= tap`, also „der ältere
    bleibt", überlebte den Zwei-Tipp-Test und fällt erst gegen drei Tipps.
    Verwandt mit Muster 18, aber die Ursache liegt nicht in der Zusicherung,
    sondern in der **Anzahl der Eingaben**.
21. **Zwei Verhalten, die bei den gewählten Eingaben zufällig dasselbe
    Ergebnis liefern, sind nicht unterscheidbar.** Beleg: die Auswahl der Punkte
    einer angetippten Gruppe lässt einen Punkt ohne Bildschirmlage herausfallen.
    Behandelt man ihn stattdessen als (0, 0), bleibt die Suite grün, weil die
    Testkoordinaten so lagen, dass (0, 0) **ebenfalls** außerhalb des Radius
    fiel. Beide Wege endeten bei „ausgeschlossen". Der Produktivcode war
    richtig, nur die Probe war blind. Gegenmittel: die Eingaben so wählen, dass
    der Ersatzwert ein **anderes** Ergebnis erzwingt, und den Grund für die
    Wahl in den Test schreiben, sonst macht der Nächste sie beim Aufräumen
    wieder harmlos.

22. **Gleiche Zahlen verstecken den Unterschied zwischen zwei Formeln.** Ein
    Test prüfte 50 Punkte gegen 50 Münzen Hinweiskosten und erwartete 0. Genau
    diese Zahlen machen `max(0, 50 - 50)` und `50 - 50` ununterscheidbar, und
    die Mutation, die die Untergrenze entfernt, **überlebt**. Belegt am
    31.08.2026 an der Phasen-Maschine der Jagd. Der Testfall ist erst scharf,
    wenn die Kosten die Punkte **übersteigen**: 10 Punkte gegen 50 Kosten
    ergeben 0 statt −40. Allgemein: wer eine Untergrenze prüft, wählt Eingaben,
    die sie **auslösen**, nicht solche, die sie gerade eben nicht brauchen.
23. **Ein Suchlauf, dessen Startpunkt nie zählt, weil davor schon alles
    erledigt ist.** Die Jagd sucht die nächste offene Station mit **größerem**
    Index. In jedem naheliegenden Test waren die Stationen davor längst gelöst
    oder übersprungen, und dann findet eine Suche ab Index 0 dieselbe Station
    wie eine Suche ab `index + 1`. Die Mutation, die die Bedingung entfernt,
    **überlebte** deshalb. Belegt am 31.08.2026, gefunden von der Mutationsprobe
    und nicht vom Testentwurf. Scharf wird es erst, wenn eine Station **vor**
    der aktuellen noch offen ist. Allgemein: eine Bedingung, die eine Richtung
    einschränkt, braucht einen Testfall, in dem die andere Richtung überhaupt
    einen Kandidaten hätte.
24. **Zwei Wege, die zufällig dasselbe liefern, prüfen keine Rangfolge.**
    Der Leseprovider der Jagd soll bei laufender Jagd den Zustandshalter
    bevorzugen und nur sonst den Speicher lesen. Der Test ließ den Halter in
    genau den Speicher schreiben, den er danach abfragte, und damit stand dort
    **derselbe Wert**. Die Mutation „lies immer aus dem Speicher" überlebte,
    weil beide Quellen ununterscheidbar waren. Belegt am 31.08.2026. Scharf
    wird es erst, wenn die zweite Quelle **abweicht**: der Test schreibt jetzt
    nach dem Start am Halter vorbei einen anderen Wert in den Speicher.
    Allgemein: wer eine Rangfolge prüft, sorgt dafür, dass die verlierende
    Quelle etwas anderes sagt, sonst prüft er nur, dass irgendeine von beiden
    gelesen wird.
25. **Ein Test, der nur Abwesenheit prüft, unterscheidet „nichts" nicht von
    „etwas anderes".** Der Test „an der letzten Station gibt es keine
    Hinweistexte" prüfte, dass die Texte `Hinweis n.m` und
    `Tipp freischalten` **nicht** vorkommen. Beides fehlt sowohl bei einer
    leeren Fläche als auch bei dem Rückfallsatz, den die Quelle dort in
    Wahrheit zeigt. Der Test blieb deshalb grün, während das Verhalten falsch
    war, und wurde erst rot, als er zusätzlich die **Anwesenheit** des
    richtigen Satzes forderte. Belegt am 31.08.2026. Allgemein: wer prüft, dass
    etwas weg ist, prüft im selben Test, was stattdessen da ist.

26. **Neues Verhalten kann einen alten Test grün lassen und ihm dabei die
    Aussage nehmen.** Am 02.09.2026 belegt, dreifach in derselben Datei. Der
    Test „die Entfernung kommt aus der Koordinate des Punktes und nicht aus
    der Fingerstelle" legte einen Fakt in 10 Metern und tippte 900 Meter
    daneben; er war grün, weil ein Empfänger, der mit der Fingerstelle
    rechnet, dort nicht sammeln würde. Mit dem automatischen Sammeln bei 18
    Metern sammelte die **Ortung** diesen Fakt ohnehin ein, und die Zusicherung
    unten war ab da auch für einen falschen Empfänger erfüllt. Zwei
    Geschwistertests wurden im selben Zug wenigstens rot und haben es
    verraten; dieser nicht.

    Allgemein, und das ist die teure Hälfte: **wer eine neue Mechanik in einen
    gemeinsamen Aufbau einbaut, muss die alten Tests danach durchsehen, nicht
    nur laufen lassen.** Eine grüne Suite sagt nach so einer Änderung nur, dass
    nichts *bricht*, nicht dass noch alles *geprüft* wird. Der Griff, der es
    hier gefunden hat: nachsehen, welche Testdaten in den Wirkungsbereich der
    neuen Regel fallen (`grep` auf die Entfernungen), und die betroffenen
    bewusst daraus herausschieben.

27. **Ein Provider, der mit einem festen Wert überschrieben ist, meldet
    genau einmal, und damit ist jede Zusicherung über die zweite Meldung
    blind.** Am 02.09.2026 belegt. Der Test „und zwar genau einmal" sollte
    zeigen, dass die Fakt-Akte nicht zweimal vorliest. Er blieb grün, als der
    Vermerk dagegen entfernt wurde, und der Grund war der Aufbau:
    `factByIdProvider` war mit `(ref) => fact` überschrieben, also synchron.
    Ein synchroner Override liefert **eine** Ausgabe; ohne eine zweite kann
    „nicht zweimal" nicht falsch werden. Auch `pumpAndSettle` und zusätzliche
    `pump()` ändern das nicht, sie erzeugen keine Meldung.

    Der Griff, der es herstellt: den Override auf ein echtes `Future` legen,
    damit der Provider `AsyncLoading` und danach Daten meldet, und dann
    `invalidate` aufrufen. Allgemein: **wer eine Zusicherung über die
    Wiederholung schreibt, muss die Wiederholung im Aufbau erzeugen**, und
    eine Mutation ist der einzige verlässliche Weg, das zu merken.

29. **Eine Zusicherung über die Größe einer Textdatei prüft den Checkout und
    nicht den Inhalt.** Am 04.09.2026 belegt, und zwar von der CI und nicht
    von einem Lauf hier. `avatar_bridge_test.dart` verlangte 30.893 Bytes für
    `tourist-character.js`; der Linux-Läufer sah 29.962. Die Differenz ist
    genau **931**, und die Datei hat genau 931 Zeilen mit CRLF. Git
    normalisiert sie beim Einchecken auf LF, die Windows-Arbeitskopie holt sie
    beim Auschecken zurück, und derselbe Test ist damit auf einem Rechner grün
    und auf dem anderen rot.

    **Der zweite Anlauf war auch falsch, und lehrreicher.** Ersetzt durch die
    Länge des *normalisierten* Inhalts, gemessen mit
    `readAsStringSync().replaceAll(…).length`: erwartet 29.962, gemessen
    29.916. Der Unterschied sind 46 Bytes Mehrfachbyte-Zeichen im
    Kopfkommentar. `readAsStringSync` liest UTF-8, und `length` zählt
    **Zeichen**. Wer eine Bytezahl aus dem Dateisystem gegen eine
    Zeichenzahl aus Dart stellt, vergleicht zwei verschiedene Dinge.

    Gegenmittel: bei einem Textasset **nie** die Rohgröße prüfen. Entweder
    die Zeichenzahl nach Normalisierung, oder besser noch ein Kennzeichen aus
    dem Inhalt. Der Test hält jetzt beides.

    Nebenbei ein Fund über die Werkzeuge: `pathlib.read_text` normalisiert
    Zeilenenden ebenfalls, ein Suchmuster mit echtem CR findet danach nichts;
    und `python -c` verliert Backslashes an die Codepage. Beide Fallen haben
    beim Reparieren dieser einen Zeile hintereinander zugeschlagen. Steht so
    in `CLAUDE.md`, und ich habe es zweimal übersehen.

28. **Eine Konstante, die aus der Quelle abgeschrieben ist und die der eigene
    Code nie liest, sieht wie Parität aus und ist Deko.** Am 03.09.2026 beim
    **Vorbereiten** der Mutationen gefunden, nicht von einem Test.
    `libraryReaderSwipeThreshold = 50` stand mit Fundstelle in
    `library_reader_look.dart`, wörtlich der Wert der Quelle
    (`Math.abs(dx) < 50`). Die erste Fassung des Wischens entschied aber über
    `details.primaryVelocity`, also über **Geschwindigkeit**, und las die
    Konstante nicht.

    Zwei Schäden auf einmal, und der zweite ist der schlimmere. Erstens ein
    Verhaltensunterschied: ein langsamer Zug über die halbe Seite hat kaum
    Geschwindigkeit und blättert in der Quelle trotzdem. Zweitens **eine
    Mutation an dieser Konstante kann nichts töten**, weil niemand sie liest;
    sie sieht im Bericht wie eine geprüfte Zahl aus und ist keine.

    Der Analysator schweigt dazu: eine öffentliche Konstante ohne Verbraucher
    ist kein Fund. Gegenmittel, und es ist billig: **jede Konstante aus dem
    Grundsatzteil kommt in die Mutationsliste.** Überlebt eine, ist entweder
    die Zusicherung zu schwach oder die Konstante tot, und beides muss man
    wissen. Verwandt mit Muster 18, aber spiegelbildlich: dort liest die
    Zusicherung die Konstante, hier liest sie **niemand**.

## Datenvertrag: die bekannten Fallen

Ein einzelner falscher Cast in `Fact.fromJson` löscht die gesamte Faktenliste,
weil es keinen statischen Fallback gibt. Mapping deshalb feldweise mit
Einzelfehler-Isolation: ein defektes Feld degradiert einen Fakt, ein defekter
Fakt degradiert nicht die Liste.

| Spalte | Typ in der Datenbank | Falle |
|---|---|---|
| `puzzle_fit` | `jsonb`, inhaltlich ein Array von 2 bis 4 Rätsel-Objekten | Früher war es ein Schwierigkeits-String `leicht\|mittel\|schwer`. Der alte Port trägt beide Bedeutungen im selben Feldnamen. Beim Neubau trennen: eine Liste `puzzles`, und wenn nötig eine abgeleitete `difficulty`. Das Mapping muss **alle** Felder übernehmen (`choices`, `targetCount`, `bearing`, `formula`, Bild), sonst degradiert jedes Rätsel auf Text. Genau daran ist der alte Port gescheitert. |
| `hero` | `text[]` mit Vorgabe `['#2C3E50','#4A6741']` | Postgres-Array, kommt als JSON-Liste. Wird als Gradient benutzt. |
| `hint_media` | `jsonb`-Objekt | Muss Map, http-String und `null` tolerieren. |
| `_i18n` | `jsonb not null default '{}'` | **Existiert**, entgegen der Behauptung im REBUILD_PLAN. Migration `2026-06-06_i18n_facts.sql` legt Spalte und GIN-Index an und definiert `pickFact(fact, lang)` als einzigen erlaubten Zugriffsweg. |
| `city` | `text`, nachträglich ergänzt | Existiert erst seit `2026-06-07`, gefüllt aus dem `nr`-Präfix, kann für neue Datensätze `NULL` sein. |
| `zone`, `next_station_hint` | `integer`, `text` | Der REBUILD_PLAN nennt sie `next_hints`. Der Feldname im Plan stimmt nicht mit dem Schema überein. |

## Korrekturen an den Quelldokumenten

Nachgewiesene Sachfehler in den Vorlagen. Wer sie liest, muss das wissen.

1. **REBUILD_PLAN Grundprinzip 3 behauptet, `facts` habe kein `_i18n`.** Falsch,
   siehe oben. Wer dem Plan folgt, baut den zweisprachigen Renderpfad nicht.
2. **REBUILD_PLAN Schritt 3 ordnet `:root` dem hellen und `.theme-dark` dem
   dunklen Theme zu.** In `styles.css` ist `:root` das **dunkle** Theme, und die
   überschreibende Klasse heißt `.theme-light`. Ein `.theme-dark` existiert dort
   nicht.
3. **Parity-Spec Abschnitt 0 nennt Nunito 600 nicht als benötigtes Gewicht.**
   Es wird benutzt, in `chrome.jsx:115` und `:197` für die Tab-Bar und in
   `screen-entdecken.jsx:170` für die Modus-Chips.
4. **Parity-Spec und REBUILD_PLAN nennen 761 bis 763 i18n-Schlüssel.** Die
   Quelle hat **716** je Sprache (683 aus `translations.jsx` plus 33 aus
   `audio-strings.jsx`). Die 763 ist der Bestand des **alten Flutter-Ports**.
   Die Rechnung geht auf: 763 minus 84 Schlüssel, die es in der PWA nicht gibt,
   ergibt 679 gemeinsame, und 716 minus 679 sind die 37 fehlenden. Der Spec
   nennt 35, weil er `creator.steps` und `profil.levelTitles` nicht zählt.
5. **Zwei Schlüssel nutzen eine zweite Interpolationsform.**
   `group.active.counter` und `group.results.summary` arbeiten mit `%d` statt
   `{name}`, positionsweise ersetzt in `screen-challenge.jsx:3506` und `:3602`.
   `AppStrings.text()` löst `%d` nicht auf. Wer den Gruppenmodus portiert,
   formatiert diese beiden am Aufrufort. Per Test festgenagelt.

6. **Der zeitgesteuerte Boot-Splash existiert nicht mehr.** Er wurde am
   06.06.2026 in Commit `83be52f` aus `index.html` entfernt („Startbildschirm-Marke
   '!' entfernt"). Das Steuerskript steht noch da, beginnt aber mit
   `if (!splash) return`. Die Zahlen `MIN_MS = 1200` und `TIMEOUT_MS = 15000`
   gehören zu diesem toten Pfad, ebenso `@keyframes splashFadeOut`. Wer sie
   nachbaut, baut einen Ladebildschirm, den die Quelle bewusst abgeschafft hat.
7. **REBUILD_PLAN Schritt 7 ist unvollständig.** Er nennt Wortmarke, Untertitel,
   Sprachpicker, CTAs, Ballon-Pins, Bottom-Wash und Goethe-Zitat, aber nicht das
   Gitter-Overlay, den radialen Lichtkegel, den Kennzahlen-Streifen „950+ / 4",
   den 🎧-Knopf und den Gast-Ausgang „Ohne Konto erkunden". Der Gast-Ausgang
   fehlt auch in der Parity-Spec, obwohl er die Startmaschine substanziell
   verändert: ohne ihn wäre die Anmeldung faktisch Pflicht.
8. **`@keyframes slideUp` ist zweimal definiert**, in `styles.css:251` mit
   `translateY(100%)` und in `index.html:25` mit `translateY(24px)` plus
   Deckkraft. Der Inline-Block steht nach dem Stylesheet, bei gleichnamigen
   Keyframes gewinnt die letzte Definition. **Maßgeblich ist `index.html:25`.**
   Dasselbe gilt für `.screen-transition`. Wer nur `styles.css` liest, portiert
   die falsche Animation.
9. **Parity-Spec: der Wortmarken-Untertitel ist kein großgeschriebenes Literal.**
   Die Quelle enthält `Stadtführer · Urban Explorer` in gemischter Schreibung und
   macht die Großschreibung per `textTransform: uppercase`
   (`screen-auth.jsx:51`). Ein Nachbau muss die Transformation übernehmen.
10. **Parity-Spec: die `audio.dialog.*`-Schlüssel fehlen nicht.** `title`, `body`,
   `activate` und `cancel` existieren in `audio-strings.jsx`. Es fehlt genau
   einer, `audio.dialog.volumeHint`, und der fehlt **in der PWA selbst**: sie
   zeigt dem Nutzer wörtlich `🔊 audio.dialog.volumeHint`. Siehe E-28.
11. **REBUILD_PLAN: das Signup hat kein Feld „Name".** Es hat ein Feld
   **Username** mit dem Regex `^[a-zA-Z0-9_]{2,20}$`, `maxLength 20` und einem
   um 500 ms verzögerten Server-Check über `check_username`. Der alte
   Flutter-Port ist an dieser Stelle richtig, der Plan nicht.
12. **Die Kommentare der PWA über die Tutorial-Schritte sind falsch.**
   `screen-tour.jsx:2` und `:137` sagen „8 Schritte", `storage.jsx:99` sagt
   „5-Schritt". Es sind **neun**, belegt dreifach: neun Objekte im `STEPS`-Array,
   `tour.step1` bis `tour.step9` in beiden Sprachen, und die Anzeige rechnet mit
   `STEPS.length`. Hier hilft es nicht, der Quelle zu glauben, man muss zählen.
13. **Die Anker-Bilanz des Tutorials, und damit der Umfang von Schritt 11.**
   `HANDOFF.md` hat behauptet, sechs der neun Schritte seien heute voll baubar
   und drei degradierten. Aus `screen-tour.jsx:140-169` folgt etwas anderes:
   neun Schritte, davon zwei Hero-Schritte ohne Anker und sieben mit Anker, und
   von diesen sieben liegen **fünf** auf dem Kartenbildschirm (`balloon`,
   `user-marker`, `coins`, `mode-tour`, `compass`). `map_page.dart` ist heute
   ein Platzhalter mit einem einzigen `Text`. Voll baubar sind also die Schritte
   1, 5, 7 und 9, es heißt **4 baubar und 5 degradierend**. Zwei der fünf,
   `balloon` und `user-marker`, sind auch in der PWA keine festen Anker: sie
   fallen dort auf Bildschirmanteile zurück (`:219` und `:239`). Die
   „Bildschirmanteile", welche die Parity-Spec als Lücke des alten Ports
   markiert, sind für genau diese zwei also der dokumentierte Weg der Quelle.

## Bewusste Auslassungen

Damit sie nicht später als Versehen „repariert" werden.

- **Keine globale Schriftgrößen-Skala.** Die PWA setzt Größen direkt am Element.
  Eine erfundene Skala würde beim Portieren von den echten Werten ablenken.
- **Keine Schatten-Tokens.** `--shadow-sm`, `--shadow-md`, `--shadow-lg` und
  `--shadow` haben in der PWA null `var()`-Verwendungen, alle 169 Schatten liegen
  inline am Element.
- **`.go(variable)` wird vom Architektur-Check nicht gemeldet.** Genau so sehen
  typisierte Routen aus. Ein Verbot würde ADR-004-konformen Code melden.

## Der Android-Build-Blocker, forensisch

Gelöst am 27.08.2026. Die Umgehung und der Schnelltest stehen in `HANDOFF.md`
unter „Rechner einrichten"; hier stehen die Belege, damit niemand die zwei Tage
noch einmal bezahlt.

**Ursache:** `Selector.open()` scheitert, weil Java dafür einen
Unix-Domain-Socket im Temp-Verzeichnis anlegt, und AF_UNIX ist auf diesem
Rechner unter `AppData` nicht verbindbar. Die Fehlermeldung „Unable to establish
loopback connection" ist irreführend: der scheiternde Vorgang ist **kein
Netzwerkaufruf**, sondern ein Verbindungsaufbau auf eine **Datei**.

Der Weg dorthin, aus den JDK-Quellen (`lib/src.zip` von Temurin):

```
WEPollSelectorImpl.java:79   new PipeImpl(sp, /* AF_UNIX */ true, /*buffering*/ false)
PipeImpl.java:127            createListener(preferUnixDomain)
PipeImpl.java:132            SocketChannel.open(sa)      // sa ist eine UnixDomainSocketAddress
```

`Pipe.open()` ruft denselben Konstruktor mit `false` und geht über TCP, deshalb
**gelingt `Pipe.open()` und scheitert `Selector.open()`**. Wer die beiden
verwechselt, schließt aus einem erfolgreichen `Pipe.open()`, Java sei in
Ordnung, und sucht danach an der falschen Stelle. Genau das ist hier zwei Tage
passiert.

Der Pfad der Socket-Datei kommt aus `jdk.net.unixdomain.tmpdir` und zeigt
standardmäßig auf `java.io.tmpdir`, unter Windows also nach
`%LOCALAPPDATA%\Temp`. Gemessen:

| Verzeichnis für die Socket-Datei | AF_UNIX `connect` |
|---|---|
| `C:\Users\<user>\AppData\Local\Temp` (Standard) | **Fehler** |
| `C:\Users\<user>\AppData\Local\<beliebig>` | **Fehler** |
| `C:\Users\<user>\AppData\<beliebig>` | **Fehler** |
| `C:\Users\<user>\<beliebig>` | OK |
| `C:\Users\Public\<beliebig>` | OK |
| `C:\Windows\Temp` | OK |
| `C:\gtmp` | OK |

**Alles unter `AppData` scheitert, alles andere funktioniert.** `bind` gelingt
jeweils, die Socket-Datei entsteht, nur `connect` darauf nicht. Nicht die
Ursache: Pfadlänge (61 Bytes am Wurzelpfad gehen, 54 unter `AppData` nicht), der
8.3-Kurzname `JANEKP~1`, das Leerzeichen im Profilnamen, Reparse-Punkte, der
Ordnerschutz von Defender. **Warum es früher funktionierte:** vermutlich hat
sich die Bedingung unter `AppData` geändert, nicht Java und nicht Gradle. Der
eigentliche Systemdefekt ist damit nicht behoben, nur umgangen.

Belegt am leeren Testprojekt unter `C:\gtmp\gt`:

```
ohne die Variable : EXIT=1  java.io.IOException: Unable to establish loopback connection
mit der Variable  : EXIT=0  BUILD SUCCESSFUL in 5s
```

Die Prüfschleife dauert eine Sekunde statt eines Builds. Als
`SelectorProbe.java` ablegen und mit `java SelectorProbe.java` starten
(Quelldatei-Modus, kein `javac` nötig); die Datei liegt unter
`C:\gtmp\SelectorProbe.java`.

```java
import java.nio.channels.Pipe;
import java.nio.channels.Selector;

public class SelectorProbe {
  public static void main(String[] a) {
    try { Pipe p = Pipe.open(); p.source().close(); p.sink().close();
      System.out.println("Pipe.open() OK");
    } catch (Throwable t) { System.out.println("Pipe.open() FEHLER: " + t); }
    try { Selector s = Selector.open(); s.close();
      System.out.println("Selector.open() OK");
    } catch (Throwable t) { System.out.println("Selector.open() FEHLER: " + t.getCause()); }
  }
}
```

Gesund: beide Zeilen `OK`. Defekt: `Pipe.open() OK`, dann
`Selector.open() FEHLER: java.net.SocketException: Invalid argument: connect`.

**Was vorher ausgeschlossen wurde.** Geschichte, kein Arbeitsvorrat. Sie steht
hier, weil sie zeigt, wie teuer eine irreführende Fehlermeldung wird:
**vierzehn Vermutungen, jede einzeln gemessen, alle im Netzwerk-Stack, alle
richtig ausgeschlossen und alle am falschen Objekt.**

Temp-Pfad mit Leerzeichen · Sandbox der Werkzeugumgebung · Loopback generell
(Python verbindet 127.0.0.1 fehlerfrei) · `Pipe.open()` (gelingt, siehe oben) ·
reservierte und ausgeschlossene Portbereiche · Speichermangel ·
IPv6-Auflösung von `localhost` · hängender Gradle-Daemon · beschädigte
Daemon-Registry · Neustart · TotalAV vollständig deinstalliert ·
Selektor-Implementierung (auch der alte `WindowsSelectorProvider`) · das JDK
(JBR 17, 21, 25 **und** Temurin 21) · `--no-daemon` · alle fünf
JVM-Umgebungsvariablen · Winsock-Katalog (kein einziger Layered Service
Provider) · Netzwerk-Filtertreiber (nur Microsoft) · Defender Network
Protection · `hosts`-Datei · Reihenfolge im Prozess · **Winsock- und IP-Reset
samt Neustart**.

Eine Fehlspur ist erwähnenswert, weil sie überzeugend aussah: im WFP-Dump steht
ein Filter von **Rivet Networks** (Killer Networking) auf
`FWPM_LAYER_ALE_CONNECT_REDIRECT_V4`, ohne Bedingungen, mit Aktion
`FWP_ACTION_CALLOUT_TERMINATING`, und die Software ist längst deinstalliert. Das
passte perfekt zur Fehlermeldung und war trotzdem falsch. Widerlegt hat es ein
einfacher Gegencheck: ein Filter ohne Bedingungen würde **jede** Verbindung
treffen, und das Netz funktioniert. Drei Löschversuche über die
WFP-Schnittstelle scheiterten ohnehin an `ERROR_NOT_SUPPORTED`, es wurde also
nichts verändert.

Die Lehre: **den Aufrufweg lesen, bevor man der Fehlermeldung glaubt.** Die
vollständige Stapelspur (`--stacktrace`) und dreißig Zeilen JDK-Quelle haben
gelöst, was vierzehn Systemmessungen nicht gelöst haben.

### Nebenbefunde des ersten Gerätelaufs, 27.08.2026

- Der wirksame native Startbildschirm ist `drawable-v21/`, nicht `drawable/`,
  und `NormalTheme` wiegt schwerer als `LaunchTheme`, weil `FlutterActivity` in
  `onCreate` darauf umstellt.
- Der Emulator hatte 2 GB und schoss die App per `lowmemorykiller` ab, jetzt
  4 GB.
- Zweimal sind hier falsche Ergebnisse entstanden, weil Auswertung und Ausgabe
  in einer `&&`-Kette gemischt waren: einmal kam ein Exit-Code 0 von `tail`,
  während der Build mit 1 abbrach, einmal lief ein Build gar nicht, weil ein
  vorgeschaltetes `grep` die Kette abbrach.
- Ein frischer Worktree ohne `.dart_tool/` lässt `dart analyze` „Target of URI
  doesn't exist" für **jede** Datei melden. Erst `flutter pub get` macht die
  Gates aussagefähig; wer den ersten Lauf für ein Ergebnis hält, sucht den
  Fehler an der falschen Stelle.

## Noch am Gerät zu verifizieren

Nicht durch Tests abdeckbar, muss auf echter Hardware oder im Emulator geprüft
werden.

- Variable Schrift `Nunito[wght].ttf`: ob die Gewichtsachse über
  `fontVariations` tatsächlich rendert. Schriften werden in Widget-Tests nicht
  geladen.
- ~~`maplibre_gl 0.27.0`: ob `minSdk` angehoben werden muss.~~ **Am 27.08.2026
  geprüft und widerlegt.** Es setzt bei `minSdkVersion 21` an. Der echte Konflikt
  lag bei AGP 9 und Kotlin, Begründung im Kommentar in `pubspec.yaml`.
- ~~Der erste Android-Build überhaupt.~~ **Am 27.08.2026 gelaufen.** Debug-APK
  gebaut, auf dem Emulator installiert, Startbildschirm, Anmeldung und
  Registrierung gesehen (Pixel 8, 411 logische Pixel, Systemschriftgröße 1.0).
  **iOS ist weiter nie compiliert worden.**
- Offen bleibt: iOS, echte Hardware, 360 und 320 logische Pixel,
  Systemschriftgröße 2.0, und ein Vergleich mit einem Screenshot der laufenden
  PWA, um Schriftmetriken, Schatten und Abstände zu belegen statt sie aus
  Zahlenwerten zu schließen.
