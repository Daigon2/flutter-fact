# P34 Startbildschirm und App-Icon

Spezifikation und Bauprotokoll für P34 aus `docs/rebuild/queue.md`. Quelle ist
die PWA am Stand HEAD (16.12.2026), Pfade relativ zu `02_Frontend/app/`. Die
vier Commits aus `docs/rebuild/pwa-delta-2026-10.md`, Zeile
„Startbildschirm und App-Icon“:

| Commit | Datum | Was davon hier zählt |
|---|---|---|
| `f1265cf` | 17.10.2026 | Splash-Zahlen aus den Daten (`screen-auth.jsx`), statischer Ladescreen zurück in `index.html` |
| `16170b2` | 23.10.2026 | Ladescreen als Erstes im `<body>`, nie mehr schwarz, nie blind nach 15 s ausgeblendet |
| `3744b99` | 23.10.2026 | erster Frame dunkel, iPhone-Startbilder, App-Symbole und Münze mit „!“ statt F-Pin, alles aus `02_Frontend/build/make_brand_images.py` |
| `316af1c` | 23.10.2026 | Splash blinkt beim ersten Start nicht mehr |

Web-spezifisch und hier ohne Gegenstück: Babel-Lauf, CDN-Reihenfolge, Google
Fonts, Service-Worker-Cache, Netlify-MIME-Typen, Favicons.

## Was die PWA zeigt

### Das Zeichen: orange Kachel mit „!“

`icon.svg` (aus `3744b99`, md5 `fd8f95ae…`): Kachel 512 mit `rx="152"`, also
Eckradius 19 von 64, Verlauf `#FF6B3D` nach `#E8380D`, darauf ein weißes „!“
als Pfad. Der Pfad ist das Zeichen aus Nunito Black (Schnitt 900), erzeugt
von `make_brand_images.py:85-110` mit `fontTools`. Schriftgröße gleich halbe
Kachel, Tinte mittig und ein Vierundsechzigstel über der Mitte
(`ty = 256 - 8 + cy * k`, `:107`).

Die PNG-Symbole (`app_icon()`, `:70-82`): Verlauf CSS 145 Grad (`gradient()`,
`:56-67`), vierfach überabgetastet. `icon-512.png` mit runden Ecken;
`icon-maskable-512.png` randlos mit kleinerem Zeichen (`bang=0.42`) für
Android; `apple-touch-icon.png` randlos, iOS rundet selbst.

Die Münze trägt seitdem dasselbe Zeichen: `screen-map.jsx:948` (Kartenleiste)
und `icons.jsx:98` (`Icon.coin`), vorher „F“.

### Der Lade-Splash und warum er blinkte

`index.html:7-8`: `color-scheme: dark` und `html { background: #15171A }` ganz
oben im `<head>`, damit schon der allererste Frame dunkel ist. `:229-234`: der
Splash steht als erstes Element im `<body>`, fest über allem, Grund `#15171A`
(`:174`), mittig die Marke (`splash/mark.png`, Kachel 64 plus Schriftzug
„FACT“, 160 x 118) und ein Lade-Kringel. Die iPhone-Startbilder (`:35-45`, elf
Gerätegrößen) zeigen pixelgleich dasselbe.

**Was blinkte** (`316af1c`): der Splash hatte `animation: fadeIn 0.3s`. Nach
dem Startbild des Systems, das das Logo schon zeigte, startete er also bei
Deckkraft 0. Das Logo verschwand für einen Augenblick und kam wieder. Behoben,
indem der Splash ohne Einblenden ab dem ersten Frame steht (`:179-180`).

**Wie er geht** (`:183-192`): Grund in 0,45 s `ease` durchsichtig, Logo in
0,45 s mit `cubic-bezier(0.2, 0, 0, 1)` auf 1,12 und in 0,3 s `ease`
unsichtbar, danach entfernt (`:263-269`). Mit `prefers-reduced-motion` entfällt
nur das Wachsen. Er geht, wenn React steht (`window.__factReady`,
`app.jsx:387`), frühestens nach 1200 ms (`MIN_MS`, `:244`) und wenn die
Webschriften geladen sind (höchstens 2,5 s, `:273-294`). Nach 8 s ein
Hinweistext, nach 60 s oder bei Fehler ein Neu-laden-Knopf (`:295-299`).

### Die Zahlen

`screen-auth.jsx:318-352`, `authComputeStats` und `useAuthStats`: aus
`window.FACTS`, ohne eigene (`is_user_created`), ohne ungeprüfte (`_pending`),
nur mit gültiger Koordinate. Fakten-Zahl auf Zehner abgerundet mit Plus
(`957` wird `950+`), unter zehn genau. Städte als Cluster über 30 km Luftlinie.
Neu gerechnet bei `facts-updated`. Der Streifen (`:416-432`) fehlt ganz, wenn
keine Fakten geladen sind; die Städte-Zelle fehlt bei null Städten; die
Beschriftung kommt aus `tn('splash.citiesWord', n)`, also „Stadt“ oder
„Städte“. Vorher standen `950+` und `4` hart im Code.

## Was gebaut ist

### App-Symbole, aus dem Vektor

`tool/brand/fact_icon.svg` ist die unveränderte Kopie von `icon.svg`.
`tool/generate_launcher_icon.py` (nur Pillow und Standardbibliothek, kein
neues Paket) liest Pfad, Farben und Eckradius daraus und schreibt alles neu:

| Ziel | Größen | Form |
|---|---|---|
| Android `mipmap-*/ic_launcher.png` | 48, 72, 96, 144, 192 | Kachel mit runden Ecken, Zeichen 0,5 |
| Android `drawable-*/ic_launcher_background.png` | 108, 162, 216, 324, 432 | Verlauf, auf die sichtbaren 72 dp bemessen |
| Android `drawable-*/ic_launcher_foreground.png` | 108 bis 432 | Zeichen 0,42 der sichtbaren 72 dp, wie `icon-maskable-512.png` |
| Android `drawable-*/launch_mark.png` | 64 x 72 bis 256 x 288 | Startbild-Marke |
| iOS `AppIcon.appiconset` | 20, 29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180, 1024 | randlos, RGB ohne Alpha |
| iOS `LaunchImage.imageset` | 64 x 72, 128 x 144, 192 x 216 | Startbild-Marke |

Das iOS-Symbol war bis P34 das Flutter-Logo der Vorlage, der
iOS-Startbildschirm weiß mit Vorlagen-Bild. Beides war noch nie ersetzt.

### Startbildschirm ohne Blinken

Drei Startwege, alle mit demselben Bild: Grund `#15171A`, mittig die Kachel
64 x 64 mit Schatten `0 4px 0 #A82508`, auf einer 72 hohen Fläche, damit die
Kachelmitte in der Bildmitte liegt.

- Android bis 11: `drawable-v21/launch_background.xml` mit
  `<bitmap android:gravity="center">`.
- Android ab 12: `values-v31/styles.xml` und `values-night-v31/styles.xml`
  mit `windowSplashScreenBackground` und `windowSplashScreenAnimatedIcon`
  (`drawable/launch_splash_icon.xml`, 288 dp mit der Marke in der Mitte). Die
  Nacht-Fassung muss es geben, weil `night` vor der API-Stufe aufgelöst wird.
- iOS: `LaunchScreen.storyboard` mit Grund `#15171A` und `LaunchImage`
  zentriert.

Danach der erste Flutter-Frame: `LaunchVeil` (`lib/app/launch/`), gesetzt im
`builder` von `MaterialApp.router`, also über jedem ersten Bildschirm. Er steht
ab dem ersten Frame voll da, mit derselben Kachel aus demselben Pfad
(`fact_glyph.dart`) an derselben Stelle, und geht wie die PWA: Grund 0,45 s,
Logo wächst auf 1,12 und verschwindet in 0,3 s, mit „Bewegung reduzieren“ ohne
Wachsen. Haltezeit: 1200 ms ab dem Beginn von `bootstrap()`, mindestens 250 ms
nach dem ersten Frame, damit `SplashPage` darunter ihr Einschieben (220 ms)
beendet hat. Solange er steht, schluckt er Tipps; im Abgang lässt er durch.
Nur `bootstrap()` setzt ihn, `FactApp()` ohne Haltezeit hat keinen.

`colors.xml` ist von `#0F0D0A` auf `#15171A` umgestellt. Der alte Wert war
richtig, solange `SplashPage` der erste Flutter-Frame war; jetzt ist es der
Schleier.

### Zahlen aus den Daten

`FactCatalogStats` und `factCatalogStatsProvider` in
`lib/features/facts/application/fact_catalog_stats.dart`, gerechnet aus
`allFactsProvider` (kein zweiter Abruf). `SplashStatsStrip` zeigt sie nach den
Regeln oben; während des Ladens und nach einem Fehlschlag fehlt der Streifen
samt Abstand, ein Neuladen behält die alten Zahlen.

### Münze

`map_coin_pill.dart`: „!“ statt „F“.

## Abweichungen, jede mit Grund

1. **Städte nach der Spalte statt nach Luftlinie.** Der Cluster der PWA ist
   reihenfolgeabhängig und fasst Städte unter 30 km zusammen. Sein Grund
   („nr-Präfixe sind uneinheitlich“) entfällt: `public.facts` liefert jede
   Stadt per Inner Join aus `app.cities`. Gezählt wird nach `FactCity.slug`,
   wie der Reiseführer (E-75).
2. **Startbild-Marke ohne Schriftzug „FACT“ und ohne Lade-Kringel.** Der
   Kringel gehört zum Babel-Lauf. Der Schriftzug fehlt, weil Android 12 nur ein
   Symbol im Kreis zeigt und alle drei Startwege gleich aussehen müssen, sonst
   springt die Marke beim Übergang. Frage J11.
3. **Kein Lade-Hinweis nach 8 s, kein Neu-laden-Knopf, kein Warten auf
   Schriften.** Die Schriften liegen im Paket, und bis `runApp` steht ohnehin
   das System-Startbild.
4. **Glyphgröße der PWA, nicht die freigegebene größere vom 28.08.2026.** Das
   alte Android-Symbol hatte das „!“ auf 0,72 der Kachel (freigegeben am
   28.08.2026). Nach E9 ist die PWA vom 25.10.2026 der Zielstand, und die zeigt
   0,5. Teil von J11.
5. **Verlauf CSS 145 Grad, nicht die Endpunkte der SVG.** Die
   `linearGradient`-Werte in `icon.svg` (`0.21 0.09` nach `0.79 0.91`) sind
   eine Näherung mit kürzerer Verlaufslänge; die PNG-Symbole der PWA und
   `FactWordmark` rechnen 145 Grad. Kleiner Widerspruch in der Quelle, nur im
   Favicon sichtbar.

## P34b: Aufbau wie im Oktober (gebaut 16.12.2026)

Quelle `screen-auth.jsx:357-528` und `styles.css:192-219` am Stand HEAD.
Umgestellt hatten es `7ec853f` (Startbildschirm scrollt nicht mehr, Ballons an
der Wortmarke) und `12f154f` (Texte, Reihenfolge der Knöpfe).

| Was | Vorher (Juni) | Jetzt |
|---|---|---|
| Satz unter der Wortmarke | fehlte | `splash.pitch`, Nunito 800, 18 pt (`:404-407`) |
| Zitat | hartcodiert deutsch, „weiß.“ hervorgehoben, `— Goethe` | `splash.quote` und `splash.quoteAuthor`, 15 pt, 75 Prozent (`:409-414`) |
| Untertitel der Wortmarke | hartcodiert „Stadtführer · Urban Explorer“, 10 pt, 40 Prozent | `splash.subtitle`, 12 pt, 60 Prozent (`:28,49-50`) |
| Ballons | fest im Hintergrund, `top` 70 bis 185 | am Block der Wortmarke, `top` -88 bis 44, scrollen mit (`:384-399`) |
| Knöpfe | Konto, „Anmelden“ als Knopf, „Ohne Konto erkunden“ blass | Konto, „Ohne Konto erkunden“ als zweiter Knopf mit Hinweis `splash.guestHint`, „Schon ein Konto? Anmelden“ als Textzeile (`:483-512`) |
| Zahlen-Streifen | Beschriftung 8 pt, 45 Prozent | 11 pt, 65 Prozent (`:424`) |
| Sprachzeile | Rahmen 12, Untertitel 45, Audio 45 Prozent | Rahmen 18, Untertitel 65, Audio 70 Prozent |
| Abstände | fest | `SplashLayout`: drei Fassungen nach Fensterhöhe, unter 760 enger, ab 690 ohne Zitat |

Englische Nutzer sahen bis hier das deutsche Zitat und den deutschen
Untertitel. Mit den Schlüsseln ist das behoben.

**Nicht umgestellt, mit Grund:** die Maße der Sprachzeile (Innenabstand
`10px 12px` statt `11px 14px`, `minHeight: 52`, Untertitel 12 statt 11 pt,
Kopfhörer 24 statt 28 pt, `minWidth: 56`). An diesen Maßen hängen die
gemessenen Breiten aus E-36 und E-38 samt Tests; sie gehören in einen eigenen
Schritt mit neuer Messung, nicht nebenbei in diesen.

Tests: `splash_page_test.dart`, Gruppe „Aufbau wie im Oktober (P34b)“:
Reihenfolge von oben nach unten, Ballons scrollen mit der Wortmarke, Ballons
weder antippbar noch ansagbar, Anmelde-Zeile als ein Knopf mit dem ganzen
Satz, die drei Fassungen von `SplashLayout` an ihren Grenzen (760, 690),
360 x 700 mit und 360 x 640 ohne Zitat, 320 x 568 bei Schrift 2.0 auf
Deutsch und Englisch ohne Überlauf mit erreichbaren Ausgängen. Gruppe
„Texte“ prüft alle neuen Wortlaute in beiden Sprachen.

## Tests

- `test/features/facts/application/fact_catalog_stats_test.dart`: Zählregel,
  Städte nach Slug, Laden, Fehlschlag ohne falsche Null.
- `test/features/identity/presentation/widgets/splash_stats_strip_test.dart`:
  Rundung, leer, ohne Stadt, Einzahl, Deutsch und Englisch.
- `test/features/identity/presentation/pages/splash_page_test.dart`, Gruppe
  „Zahlen aus den Daten“: echte Zahlen statt `950+`, Laden, leer, Englisch.
- `test/app/launch/launch_veil_test.dart`: erster Frame voll deckend und
  mittig, Haltezeit, Abgang, „Bewegung reduzieren“, Tipps, Zustand des
  Inhalts, nur mit Haltezeit in `FactApp`.
- `test/app/launch/fact_glyph_test.dart`: Pfad wortgleich mit der SVG.
- `test/app/launch/native_launch_test.dart`: Farbe in `colors.xml` und
  Storyboard gleich `LaunchVeil.background`, alle sechs Theme- und
  Fensterbild-Dateien, Bildgrößen je Dichte, iOS-Symbole ohne Alpha. Ersetzt
  die Gruppe „Der native Startbildschirm“ aus `splash_page_test.dart`.

## Am Gerät zu prüfen

Nichts davon kann `flutter test` sehen.

1. Android 8 bis 11: Kaltstart zeigt `#15171A` mit Kachel, der Übergang zum
   Schleier ohne Sprung, danach der weiche Abgang.
2. **Android 12 und neuer:** ob das System `launch_splash_icon.xml` in 288 dp
   zeichnet und die Kachel damit 64 dp groß ist. Weicht die Größe ab, springt
   sie beim Übergang. Hersteller-Oberflächen (Samsung, Xiaomi) eigens prüfen.
3. Android im Dunkelmodus, wegen `values-night-v31`.
4. iOS: Startbildschirm dunkel mit Kachel statt weiß. iOS hält Startbilder im
   Cache; vor der Prüfung die App löschen und neu installieren.
5. App-Symbol auf beiden Plattformen, Android mit runder, quadratischer und
   Squircle-Maske; iOS im hellen, dunklen und getönten Modus.
6. Gefühlte Haltezeit: 1,2 s ab `bootstrap()` auf einem langsamen Gerät.
7. Die Münze in der Kartenleiste mit „!“.
