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

## Teil 2, erledigt

Rätsel (Liste, Kopf, Tipps), Schnitzeljagd (Start, Themen, Pille auf der Karte, Ergebnis) und die
Geschichte (Vorlesen, Ort, Entfernung, Freischalten, „Damals & Heute“). In den Texten
`challenge.pills.*`, `puzzle.hint.buy` und `fact.gpsRequired` steht kein Emoji mehr, das Zeichen ist
daneben gezeichnet. Die Flagge am Hinweis „nur auf Deutsch“ ist weg.

| Datei in `lib/core/symbols/` | Inhalt |
|---|---|
| `play_symbols.dart` | 18 weitere Zeichen, dieselbe Bauart. Wer eine Datei dazulegt, trägt sie in `allSymbols` in `app_symbols_test.dart` ein |
| `play_symbol_colors.dart` | die Farben dieser Seiten, je Zeichen überall dieselben |
| `symbol_text.dart` | `SymbolText`: Zeichen und Text in einem Absatz. Es wächst mit der Schrift und kostet bei großer Schrift nur in der ersten Zeile Platz |

- Ein Rätsel nimmt nie das Zeichen einer Kategorie. Zählen ist eine Strichliste, die Inschrift eine
  Steintafel mit römischer Zahl.
- Die Stufen der Jagd sind eine Reihe: Hügel, zwei Berge, Gipfel mit Fahne (J296).
- Ein Thema der Jagd trägt Zeichen und Farbe seiner ersten Kategorie, wie auf der Karte (J297).
- Gold und Bernstein sind hier etwas dunkler als in der Tabelle unten (`AD7B00`, `CB6C00`). Mit den
  Werten der Skizze lag der Hauptton auf den Kacheln unter 3 zu 1. Teil 3 braucht dasselbe.
- `find.text` sieht einen `SymbolText` nicht, `findsNothing` ist dort also immer grün. Im Test
  `findSymbolText` aus `test/support/symbols.dart` nehmen.

## Was noch ein Emoji zeigt

**Teil 3, Reisebuch und Profil**

- Reisebuch: `library_header_card.dart`, `library_more_cities.dart`, `library_saved_section.dart`,
  `library_cover_view.dart`, `library_chapters_view.dart`, `library_gap_row.dart`, das Vorlesen in
  `library_reader_view.dart`, Text `wallet.savedEmpty`
- Medaillen und Stufen: `medal_look.dart`, `medal_section.dart`, `progression/domain/level.dart`. Die
  Stufe steht auch in der Blase am Stufenring der Karte (`map_info_bubble.dart`)
- Profil: `profile_passport.dart`, `profile_streak_card.dart`, `profile_kiosk_tile.dart`,
  `profile_guest_box.dart`, `profile_page.dart`, `profile_audio_settings.dart`,
  `audio_activation_dialog.dart` mit Text `audio.dialog.title`
- Kiosk und Levelweg: `kiosk_look.dart`, `kiosk_page.dart`, `kiosk_nudge_card.dart`,
  `level_path_sheet.dart`
- Anmelden und Startseite: login, signup, new_password, `splash_language_row.dart`,
  `city_picker.dart`, `city_overview_sheet.dart`; Fehlerseite `broken_screen.dart`
- Sprechblase in `comment_reactions.dart`

**Teil 4, Rundgang und Rallye**

- Startorte: `tour_starts.g.dart`, gezeigt in `tour_start_options.dart`, Texte `tour.start.here` und
  `tour.start.other`
- Rallye: `rally/presentation/pages/`, `app/rally/rally_play_tab.dart`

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
