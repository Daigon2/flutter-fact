# P140: Eigene Symbole statt Emojis

**Entschieden (Janek, 24.12.2026):** Fassung D der Skizze, dazu der Fingerabdruck für „Dunkel &
Kriminell“. Emojis sehen auf jedem Gerät anders aus und füllten auf der Karte nur 38,5 % des Ballons.

## Stil

- Hell und leicht: das Zeichen liegt direkt auf der Farbe, ohne dunkle Scheibe dahinter.
- Zwei Töne. Der Hauptton ist weiß, auf Gelb, Türkis, Grün, Orange und Bernstein dunkel. Der helle
  Ton trägt Nebensachen. Selten gibt es einen dritten.
- Wenige, kräftige Formen mit runden Enden. Maß ist der ruhende Ballon mit 26 Punkten.
- Der Hauptton hat zum Ballon mindestens 3 zu 1. Deshalb ist das Kirchenblau jetzt `#7B86F7`
  statt `#818CF8`.

## Wo was liegt

| Datei | Inhalt |
|---|---|
| `lib/core/symbols/app_symbols.dart` | alle 39 Zeichen als Pfade, von Hand gepflegt |
| `lib/core/symbols/app_symbol.dart` | Raster 24 × 24, Töne, Teile. Ohne Flutter |
| `lib/core/symbols/symbol_painter.dart` | `SymbolIcon` als Widget, `paintSymbol` für eine `Canvas` |
| `lib/core/symbols/app_coin.dart` | die eine Münze der App |
| `lib/features/facts/application/fact_category.dart` | Zeichen und Farben je Kategorie, die einzige Quelle |

Im Ballon und in runden Scheiben nimmt das Zeichen 62 % des Durchmessers (`symbolInBalloon`). Neben
Schrift ist es einfarbig in deren Farbe (`SymbolColors.ink`) und etwa 1,3 bis 1,5 mal so groß wie sie.

Auf dem goldenen Ballon hat jedes Zeichen dieselben braunen Töne (`factGoldSymbolColors`).

## Ein Zeichen ergänzen

1. Auf 24 × 24 zeichnen, rundum etwa zwei Einheiten Luft. Strichbreite um 2.
2. Als Pfad mit großen Befehlen eintragen (M, L, H, V, C, S, A, Z). Kleine Befehle und `Q` lehnt der
   Leser ab. Flächen füllen nach der Regel „evenodd“, ein Loch ist also eine zweite Form im Pfad.
3. In `AppSymbols.all` aufnehmen und die Zahl im Test anpassen. Der Test prüft Raster, Größe und Mitte.
4. Bei 26, 44 und 48 Punkten ansehen. Was bei 26 zuläuft, ist zu fein.

Ein Zeichen ist immer stumm. Was es bedeutet, sagt das Wort daneben oder ein `Semantics` des
Aufrufers. `SymbolIcon` wächst nicht von selbst mit der Schrift. Steht es in einer Textzeile, gibt der
Aufrufer die Größe über `MediaQuery.textScalerOf` vor, in einer festen Scheibe nicht.

## Teil 1, erledigt

Ballons (offen, Ziel, gesammelt), Ziel am Weg, rote Karte unten, Pille, Münzflug, Münze oben,
Schild und Münze in der Geschichte, Freischalten, Creator, Redaktion, Startseite, Einführung,
Kategorie-Pille im Reisebuch, Kategorie in der Stoppliste des Rundgangs.

Das Reisebuch hatte eigene Kategoriezeichen (`§`, `△`, `☾`). Sie sind weg.

`test/core/symbols/no_emoji_test.dart` hält die umgestellten Ordner frei. Jeder weitere Teil trägt
seine Ordner dort ein.

## Was noch ein Emoji zeigt

**Teil 2, Rätsel und Jagd (samt Geschichte)**

- Rätsel: `fact_puzzle_section.dart`, `puzzle_type_look.dart` (20 Arten), `puzzle_hint_panel.dart`,
  Text `puzzle.hint.buy`
- Jagd: `hunt_pill.dart`, `hunt_resumed_toast.dart`, `hunt_start_point_view.dart`,
  `hunt_result_view.dart`, `challenge_setup_view.dart`, Texte `challenge.pills.*`
- Themen der Jagd: `facts/application/fact_topic.dart`
- Geschichte: Vorlesen, Pause, Standort und Hingehen in `fact_page.dart`, Ort, Münze und Stern in
  `fact_reveal.dart`, `then_and_now_button.dart`, die Flagge am Hinweis „nur auf Deutsch“, Text
  `fact.gpsRequired`. Diese Zeichen waren keinem Teil zugeordnet (E-823).

**Teil 3, Reisebuch und Profil: erledigt**

Reisebuch, Medaillen, Stufen (auch in der Blase am Stufenring der Karte), Profil, Kiosk, Levelweg,
Anmelden, Startseite, Stadtwahl, Fehlerseite, Sprechblase unter der Geschichte, Dialog zum
Audio-Guide.

- Neue Zeichen: `book_symbols.dart`, 46 Stück. Farben für Zeichen ohne farbigen Grund:
  `symbol_tones.dart` (`TonedSymbol`), auch für die Zeichen aus `app_symbols.dart`.
- Zeichen in einer Textzeile: `symbol_text.dart` (`SymbolText`, `SymbolText.coin`). Es bricht mit um,
  wächst mit der Schrift und wird nicht vorgelesen. Im Test findet `findSymbolText` so eine Zeile.
- Stufen: aus einem Zelt wird in zehn Schritten eine Burg (J298), `level_symbol.dart`. Die Zuordnung
  liegt in `application`, weil `domain` nichts aus `core` importieren darf.
- Medaillen: dunkel graviert im Ton der Stufe, ohne Stufe grau.
- Kiosk: Kleidung in ihrer Farbe, der Einband als Buch, der Rahmen um den Kopf der Figur (J299),
  `kiosk_swatch.dart`. Unter hellen Waren ist der Grund dunkel, sonst sähe man sie nicht.
- Zwischen Münze und Zahl kann eine Zeile brechen, auch mit geschütztem Leerzeichen. Deshalb beginnt
  der Preis bei gesperrten Waren und im Kaufblatt eine eigene Zeile.

**Teil 4, Rundgang und Rallye: erledigt**

Start des Rundgangs, Highlights, Spielen-Tab, Schnellstart, Beitritt, Warteraum, Verabredung (für
Leitung und Gäste), Rallye zusammenstellen, die Karte am Weg zur Station.

- Neue Zeichen: `outing_symbols.dart`, 13 Stück. Stern, Lupe, Kalender und Stift kommen aus
  `book_symbols.dart`.
- Bunt (`TonedSymbol`) auf Karten und in Hinweisen, ruhig in einer Farbe (`InkSymbol`, folgt dem
  `IconTheme` der Zeile) in Listen und Auswahlen. In Hinweisen fällt das Zeichen ab Schrift 2,0 weg.
- Startorte tragen alle dieselbe Nadel (J303). Das Feld `emoji` der Quelle übernimmt
  `tool/generate_curated_data.dart` nicht mehr.
- „Gegeneinander“ zeigt zwei Fahnen statt der gekreuzten Schwerter (J304).
- Material-Icons bleiben, wo sie bedienen: Zurück, Schließen, Teilen, Pfeile, Haken, Datum und
  Uhrzeit in der Eingabe.

**Bleibt vorerst Emoji (J189):** Sticker im Kiosk, Herz, Plätze 1 bis 3, Mannschaften der Rallye. Die
Flaggen an den Stadtkugeln der Karte (`map_city_orbs.dart`) sind Frage J290.

**Danach:** `tool/store_bilder/szene.js` malt die Store-Bilder noch mit Emojis und altem Kirchenblau
(E-822). Neu erzeugen, wenn alle Teile fertig sind.

## Farben für Teil 2 bis 4

Aus der Skizze, für hellen Grund: Hauptton, heller Ton, dritter Ton.

| Zeichen | Farben |
|---|---|
| `headphones` | `5C4A30` `F2532A` |
| `puzzlePiece` | `9B5CF0` `C9A6FA` |
| `lightBulb` | `B98400` `FFD84D` |
| `target`, `bookmark`, `questionMark` | `E8380D` `F7A48E` |
| `route`, `skip` | `6B573A` `B9A788` |
| `pin` | `E8380D` `F7B3A2` |
| `trophy` | `B98400` `F5C93C` |
| `medal` | `B98400` `FFD84D` `F2532A` |
| `flame` | `F2532A` `FFD257` |
| `shop` | `E8380D` `F9B5A4` |
| `city`, `speechBubble`, `book` | `3B82F6` `A9C9FC` |
| `compass` | `6B573A` `F2532A` |
| `eye` | `5C4A30` `3B82F6` |
| `backpack`, `suitcase` | `C76A0B` `F7BC6B` |
| `camera` | `E23F8E` `F7ADD0` |
| `shoe` | `16914A` `8FDDAE` |
| `team` | `6D78F0` `BCC2FB` |
| `sunrise` | `D67200` `FAC66C` |
| `owl` | `8A5A2B` `D9AE82` |

Dunkel ändert sich nur der Hauptton: `headphones`, `route`, `compass`, `skip` und `eye` nehmen
`D8CDB8`, die Eule `A8733E`. Die Münze ist immer `AppCoin`.
