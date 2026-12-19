# P63 Reisebuch-Reste: Lücke, „in der Stadt“, Schon gelesen, Intro

Stand 19.12.2026. Quelle in der PWA (Stand `e24d67d`, 25.10.2026):
`WltGapCta` in `screen-wallet.jsx:232-252`, Buchdeckel `:441-612`,
Kopfkarte des Inhaltsverzeichnisses `:617-695`, `DailyReadList` in
`daily-story.jsx:419-458`. Zeilen im Abgleich: `p55-abgleich.md`, Reisebuch.

## Was gebaut ist

Keine Migration, kein SQL, kein neuer Zustand am Gerät.

- **Lücken-Zeile** (`LibraryGapRow`): „3 Geschichten in Göttingen warten noch
  auf dich“, mit Einzahl, und der Knopf „Auf der Karte suchen“. Im
  Inhaltsverzeichnis, solange in der Stadt etwas fehlt; auf dem Deckel nur
  bei einem noch leeren Band, dort an Stelle von „Alle Kapitel“, wie die
  Quelle (`:543-545`). Gezählt wird `total - collected` des Bands.
- **„N in der Stadt“** als dritter Chip im Kopf des Inhaltsverzeichnisses
  (`wallet.totalInCity`, `:679`). Die Warteschlange nannte den Deckel; in der
  Quelle steht der Chip im Inhaltsverzeichnis, und dort ist er. Er ersetzt
  `wallet.chaptersTotal` („~19 gesamt“) aus einem älteren Stand; der
  Schlüssel ist aus der Ergänzung entfernt.
- **„Willkommens-Intro ansehen“** am Deckel, nur für Städte mit Intro im
  Bündel (P43). Öffnet dasselbe Intro wie auf der Karte; wählt man darin
  einen Ort, fliegt die Karte hin und der Reiter wechselt, sonst bleibt das
  Buch offen. `openCityIntro` sagt dafür jetzt, ob ein Flug bestellt ist.
- **„Schon gelesen“** am Deckel (`DailyReadList`, gehört `daily`): Titel der
  gelesenen Geschichten des Tages aus dieser Stadt, das Neueste zuerst,
  drei sichtbar, dann „Alle N zeigen“. Antippen öffnet die Geschichte über
  dem Buch, ohne Rätsel und ohne neue Abgabe. Konto: `get_daily_history`
  (bisher ungenutzt, höchstens 100 Einträge), ein Abruf für alle Städte, nach
  jeder Abgabe neu. Gast: `reveal_daily_guess` mit dem gespeicherten Tipp,
  nur für die offene Stadt (D25).
- **Komposition** in `lib/app/collection/library_links.dart`: Bandschlüssel
  zu Stadt, Intro-Städte, Lesestück, Flug zur Stadt. `collection` kennt
  weder `city` noch `daily` noch `discovery` (Regel 8).

Konto und Abmelden: die Liste hängt am Kontoschlüssel (`DailyKey`), am Gerät
entsteht nichts Neues. Die Gast-Einträge sind dieselben wie seit P22 und
gehen wie bisher beim Anmelden ins Konto.

## Abweichungen von der PWA

| PWA | Hier | Grund |
|---|---|---|
| „Schon gelesen“ nur in Städten mit Intro (`:583`) | in jeder Stadt | E-164 |
| „Auf der Karte suchen“ wechselt nur den Reiter | Karte fliegt zur Stadt, dann der Wechsel | E-165, J55 |
| Gelesene Geschichte öffnet sich über der Karte (`fact-open-daily` nach 250 ms) | Blatt über dem Buch | kein Umweg, wie P22 |
| Knopf `#FF6B3D` bis `#E8380D`, Weiß darauf 2,8 : 1 | `redFill` | E-166 |
| Gold in den Chips der Kapitel-Kopfkarte | Weiß, nach J47 | E-166 |
| „Alle Kapitel“ 47 Pixel hoch | 48 | E-166, J46 |
| „Schon gelesen“ Weiß 70 und 60 Prozent auf leichter Fläche | 85 und 92 Prozent ohne Fläche | Kontrast wie `smallTextColor` (J36) |
| Intro-Knopf mit gestricheltem Rand | durchgezogen | Flutter kennt keinen gestrichelten Rand |

## Neue Texte

Keine. Alle Schlüssel kommen aus der PWA (`wallet.gapWaiting.one/other`,
`wallet.findOnMap`, `wallet.totalInCity`, `wallet.replayIntro`,
`daily.readList.*`, `daily.source`).

## Offen

- J55 (Flug zur Stadt), D25 (Gäste über `reveal_daily_guess`).
- Mehr als 100 gelesene Geschichten eines Kontos: die ältesten fehlen. Die
  Funktion hat einen Zeiger zum Weiterblättern; gebraucht erst, wenn jemand
  so viel liest.
- Am Gerät nicht gesehen: Flug von einem fernen Band, Intro aus dem Buch.

## Prüfungen

Adapter `supabase_daily_repository_test.dart` (Verlauf, Gast abgewiesen),
Anwendung `daily_read_providers_test.dart` (Konto, Gast, Reihenfolge,
zurückgezogen, ohne Netz) und `daily_session_test.dart` (neu laden nach
Abgabe), Oberfläche `daily_read_list_test.dart`, `library_cover_view_test.dart`,
`library_chapters_view_test.dart` (je mit Kontrast und Tippflächen, die
Lücken-Zeile im Inhaltsverzeichnis hell und dunkel; Deckel und Liste liegen
immer auf der Stadtfarbe), `collection_page_test.dart`, Komposition `library_links_test.dart`.
Mutationsproben von Hand: zwölf, alle machen einen Test rot; eine überlebte
zunächst (genau drei Einträge zeigten „Alle zeigen“) und hat jetzt einen
eigenen Grenzfall.
