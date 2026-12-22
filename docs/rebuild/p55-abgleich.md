# P55 Abgleich mit der Web-App

Stand 19.12.2026. Jede Funktion aus der Paritäts-Spec vom 23.07.2026
(`06_Planung/specs/2026-07-23-flutter-rebuild-parity-spec.md` im Monorepo,
zitiert als „Spec Abschnitt.Punkt“) und aus dem Oktober-Delta
(`docs/rebuild/pwa-delta-2026-10.md`, zitiert als „Delta A/B/C/D“) ist hier
gegen `lib/`, die Tests und die Paketberichte gehalten. Dazu kommen die Reste,
die Paketberichte selbst als „nicht gebaut“ führen. Zielstand ist nach E9 die
PWA vom 25.10.2026; was es dort nicht mehr gibt, zählt als weggelassen.

Gezählt wird je Zeile. Wo eine Zeile mehrere kleine Punkte der Spec bündelt,
steht das in der Spalte Quelle.

| Status | Zeilen |
|---|---|
| gebaut | 74 |
| bewusst weggelassen | 20 |
| anders gelöst | 10 |
| fehlt | 35 |
| **zusammen** | **139** |

Von den 35 Lücken sind 21 als neue Pakete P60 bis P66 eingereiht, drei
stehen schon in der Warteschlange (P41, P44, P49), die übrigen elf warten auf
eine Antwort (J49 bis J51, D4, D17, D19, D23).

## Karte

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Rundgang: Setup, Route, Live-Werte, Panel, Hinweise, Rätsel | Spec 1.1, `screen-map.jsx:747-1009`, `:1574-1638`, `:2897-3764`; Delta C | bewusst weggelassen | E3, Schritte 41 bis 44 nach v1; Umschalter ausgeblendet (J6, P32) |
| Karte dreht mit dem Kompass, Norden oben, zurück zu mir | Spec 1.2, `:2804-2895`; Delta A Kamera | gebaut | Schritt 14, P26 (`map_compass_button.dart`, `map_orientation.dart`); am Gerät ungeprüft |
| Kamera folgt der Position, Sky-Fall, Zoom 17,4 | Spec 1.3, `:2653-2677`, `:1727-1748`; Delta A | gebaut | Schritt 13, P26 (`map_camera_intents.dart`) |
| Rückfall bei Kachelfehlern (dreimal in 10 s, Stil neu laden) | Spec 1.3, `:1704-1723`, heute `:2966` | fehlt | P65: nicht baubar, `maplibre_gl` meldet keinen Kachelfehler; E-170 |
| Münz-Animation am nächsten Ballon | Spec 1.4, `:2205-2325` | gebaut | Schritt 17 (`fact_balloon_motion.dart`) |
| Figur an der Position, Puls, Drop-in, Lichtkegel, Jubel, Großkopf-Figur, Aufnäher | Spec 1.5, `:655-683`; Delta A Avatar und Figur | gebaut | Schritt 18, P30, P31, P31b (`user_marker_overlay.dart`, `lib/map/presentation/avatar/`); Entfernungsschild fällt wie im Oktober weg |
| Münzflug beim Sammeln, automatisch sammeln unter 18 m | Spec 1.6, `:1157-1201`, `:1471-1488` | gebaut | Schritte 20 und 22, P29 (`fact_collect_burst.dart`, `fact_auto_collect.dart`) |
| Meldung „Fakt entdeckt“ bei 20 m | Spec 1.6, `:3807-3825` | bewusst weggelassen | tote Anzeige der Quelle, `setAutoToast` wird nie aufgerufen (`REBUILD_STATUS.md`, Schritt 22) |
| Gruppen mit drei Ebenen, Aufklappen per Tipp | Spec 1.7, `:1918-2029` | gebaut | Schritt 15 (`fact_overlay.dart`, `fact_group_expand.dart`) |
| Stadtkugel je Stadt unter Zoom 11 | Spec 1.7, `:1805-1833`, heute `:3641-3650` | gebaut | P65 (`map_city_orbs.dart`), E-172, E-173 |
| Überlappende Marker auffächern | Spec 1.7, `:2077-2101` | bewusst weggelassen | E9: im Stand vom 25.10. nicht mehr vorhanden |
| Vorschau beim Tipp auf ferne Ballons, Hook, „Einsammeln“ und „Weg zeigen“ | Spec 1.8, `:3843-3903`; Delta A Sammelradius | gebaut | P27 (`fact_teaser_card.dart`), Hook P28 |
| Stadtname folgt der Kartenmitte | Spec 1.9, `:2993-3008` | gebaut | P11 (`current_city_providers.dart`) |
| Himmelsverlauf und Vignette über der Karte | Spec 1.10, `:3086-3101`, heute `:5001-5017` | gebaut | P65 (`map_atmosphere.dart`) |
| Münzpille antippen | Spec 1.11, `:3125-3137`; Delta A Münz-Blase | anders gelöst | Der Zielstand ersetzt den Toast „X Fakten in 1 km“ durch die Münz- und Level-Blase (E9, P35, J12) |
| Landmarken im Kartenstil unterdrückt | Spec 1.12 | gebaut | Schritt 12, gebackener Stil |
| Tutorial an echten Bildschirmflächen | Spec 1.13 | gebaut | P33, `lib/core/anchors/` |
| Fakten-Karte unten, einklappbar | Delta A | gebaut | P27 |
| „Weg zeigen“ als Luftlinie | Delta B | gebaut | P27, E-109 |
| „Weg zeigen“ als echter Fußweg | Delta B, `b22338b` | fehlt | P41 (offen, J7) |
| Ring um den Marker des Ziel-Fakts | `screen-map.jsx:4955-4966` (`p27-ballon-tipp.md`) | gebaut | P65 (`fact_card_target_providers.dart`, `factOverlayWithTarget`), E-171 |
| Weg verschwindet, wenn man die Karte verschiebt | `screen-map.jsx:2948-2952` (`p27-ballon-tipp.md`) | fehlt | J51 |
| Städte-Blatt am Stadtnamen | Delta B | gebaut | P42 |
| Stadt-Intro bei Ankunft | Delta B | gebaut | P43; Bilder mit der App, P95 |
| Münz- und Level-Blase, „Dein Weg“ | Delta A | gebaut | P35 (`level_path_sheet.dart`) |
| Standort-Erklärkarte, GPS-Pille, Tempo-Sperre, Pause im Hintergrund | Delta A | gebaut | P36 |
| Nachtkarte im dunklen Design | Delta A | gebaut | P36; zu sehen seit dem Design-Schalter (P60) |
| Tab-Leiste, Überblenden, erneuter Tipp zur Übersicht | Delta A | gebaut | P32; Modus-Umschalter in v1 ausgeblendet (J6) |
| Akte springt nur beim Ankommen auf | Delta A | gebaut | P29, J9 |
| Sammeln bei falsch gehender Uhr | E-120 | fehlt | P49 (offen, D13) |

## Akte

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Kopf, Kategorie, Blocksatz, mehr und weniger Text, Quellen | Spec 6 Gerüst; Delta A Akte | gebaut | Schritt 21, P38 |
| Sammel-Enthüllung in der Akte | Spec 6.1, `screen-fact.jsx:566-664` | anders gelöst | P38: Sammeln läuft über den Münzflug der Karte, in der Akte steht ein Banner (`fact_page.dart`) |
| Damals/Heute | Spec 6.2, `:501-515`, `:711-720` | fehlt | Schritt 24; J50, D4 |
| Zitatnummern antippbar | Spec 6.3, `:3-37` | gebaut | P09c (`cited_text.dart`); eine Adresse öffnen wartet auf D6 |
| Kommentare mit +2 Münzen, Likes | Spec 6.4, `:717-759`; Delta C | bewusst weggelassen | E3 |
| Teilen | Spec 6.5, `:302-326`; Delta A | fehlt | J49 |
| Vorlesen beim Öffnen im Audio-Modus | Spec 6.6, `:119-123` | gebaut | P39 (`fact_page.dart`) |
| Bildnachweis „©“ | Spec 6.7, `:292-299` | gebaut | P38; als Text, der Link wartet auf D6 |
| Merken mit Rückmeldung | Spec 6.8, `:329-343` | gebaut | P09c |
| Silbentrennung im Blocksatz | Spec 6.9, `:407-412` | anders gelöst | E-132 (P51): Flutter trennt nicht, also kein Blocksatz mit Lücken |
| Entfernung ohne GPS aus `fact.dist` | Spec 6.10, `:152-153` | anders gelöst | Entfernung nur aus echter Ortung, Lesen nur vor Ort (`fact_page.dart`) |
| Bild der Geschichte, Lightbox | Delta A, `70314b3`; `screen-fact.jsx:906-927` | fehlt | E-87, D4: `public.facts` hat keine Bildspalte |
| Ferne Fakten zeigen nur den ersten Absatz | Delta A | gebaut | P38 |
| Hinweis „Nur auf Deutsch“ mit `lang=de` | Delta A, `12f154f` | bewusst weggelassen | E8, P16: veröffentlicht wird nur zweisprachig |
| Akte erst nach dem Stadt-Intro | Delta A | gebaut | P43 (Reihenfolge in `p42-p43-staedte.md`) |

## Reisebuch

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Regal mit Bänden je Stadt | Spec 4 | gebaut | Schritt 45 |
| Buchdeckel | Spec 4.1, `screen-wallet.jsx:448-579` | gebaut | Schritt 46 (`library_cover_view.dart`) |
| Inhaltsverzeichnis mit römischen Ziffern | Spec 4.2, `:585-749` | gebaut | Schritt 47 (`library_chapters_view.dart`) |
| Stadt-Illustrationen | Spec 4.3, `:232-363` | gebaut | Schritt 46 (`library_illustrations.dart`) |
| „Frag Claude“, später KI-Guide | Spec 4.4, `:1652-1720`; Delta C | bewusst weggelassen | E3, E-83 |
| Lesemodus: Initiale, Tippflächen, ohne Datum | Spec 4.5, `:1510-1517`, `:1616` | gebaut | Schritt 47 (`library_reader_view.dart`), E-118 |
| Stadtfarbe aus `f.city` | Spec 4.6 | gebaut | Schritt 47 (`library_city_key.dart`) |
| Platz in der Rangliste im Kopf | Spec 4.7, `:816-826` | gebaut | P10, P24 |
| Bereich „Gemerkt“ | Delta A | gebaut | P09c |
| Doppelzählung der Geschichten | Delta A, `6bec29b` | gebaut | P09b, E-74 |
| Lücken-Zeile je Stadt mit „Auf der Karte suchen“, „N in der Stadt“ am Deckel | Delta A; `screen-wallet.jsx:233-252`, `:679` | gebaut | P63 (`library_gap_row.dart`), E-165 |
| Bereich „Meine Geschichten“ | Delta A | gebaut | P66 (`p66-creator.md`), vom Server statt aus dem Gerät |
| „Schon gelesen“ je Stadt | `daily-story.jsx:419`, `screen-wallet.jsx:583`; `p22-daily.md` | gebaut | P63 (`daily_read_list.dart`), E-164 |
| Willkommens-Intro erneut ansehen | `screen-wallet.jsx:568-582` | gebaut | P63 (`library_cover_view.dart`) |
| Stempel „Stadt komplett“ | `screen-wallet.jsx:479-487`; `p23-medaillen.md` | gebaut | P62, als „Stadtsiegel“ (J54) |
| Bild groß ansehen im Lesemodus | `screen-wallet.jsx:1402`, `:1497` | fehlt | D4 |

## Rätsel und Schnitzeljagd

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Rätsel lösen in der Jagd und an der Akte | Spec 2.1, 3; `puzzle-sheet.jsx` | gebaut | Schritte 27, 28, 36, P21 (vier Formen nach Schema) |
| Schüttel-Rätsel | Spec 2.1, `screen-challenge.jsx:1452` | bewusst weggelassen | Schema kennt vier Formen (`p21-raetsel.md`); im Zielstand mit `SnjdActiveView` entfernt (E9) |
| Foto-Rätsel mit 150-m-Prüfung | Spec 2.1, 3.6 | bewusst weggelassen | Runde 2 (15.12.2026), E-42 |
| Gruppe und Team, Lobby, QR, Formulare | Spec 2.2, 2.9; Delta C | bewusst weggelassen | E3, Schritt 40 |
| Startpunkt, Pause mit Stationen, Ergebnis | Spec 2.3 | gebaut | Schritte 35 und 39, P21b |
| Chat-Lösen, Entfernungsring, roter Kopf, Ankunfts-Abzeichen, Hinweisblase | Spec 2.4 bis 2.7 | bewusst weggelassen | E9: im Zielstand mit dem toten Prototyp entfernt (Delta C) |
| Hinweis-Kontingent `SNJD_DIFF`, Finale ×1,5 | Spec 2.8 | bewusst weggelassen | E9 entfernt; E-44, E-19 |
| Themenfilter | Spec 2.10 | gebaut | P51, E-131 |
| Ergebnisraster mit „Gleiche Einstellungen“ | Spec 2.11, `:2750-2790` | bewusst weggelassen | gehört zur Mehrspieler-Ansicht (E3); Solo-Ergebnis in Schritt 39 |
| Auflösung nach dem Rätsel | Spec 3.1, `puzzle-sheet.jsx:543-879` | gebaut | Schritt 30, P21 |
| Gestaffelte Weg-Hinweise zur nächsten Station | Spec 3.2, `:29-33` | fehlt | der erste kostenlos seit P52; weitere warten auf D17 |
| Tipp im Rätsel zeigt Text | Spec 3.3, `:210-228` | gebaut | P15, J30 |
| Bild des nächsten Fakts in der Auflösung | Spec 3.4, `:664-710` | fehlt | D4 |
| Kopf des Rätselblatts | Spec 3.5, `:122-157` | gebaut | P21 (`puzzle_sheet.dart`) |
| Kompass-Rätsel auswerten | Spec 3.7, `:425-456` | gebaut | P13, auf dem Server und sprachfrei (E-08) |
| Kombi-Rätsel mit Formel | Spec 3.8, `:502-541` | bewusst weggelassen | Schema: `editorial_draft_commands` lässt `combination` nicht zu |
| Punkte und Münzen getrennt | Spec 3.9, `:18-26` | anders gelöst | J24, E-19 (Schritt 32 gesperrt) |
| Station überspringen | Spec 3.10, `:230-236` | gebaut | P21 (`hunt.pill.skip`) |
| Historisches Foto im Rätsel | Spec 3.10, `:167-178` | fehlt | D4 |
| Aufgabenkarte, Zähler mit Rückgängig, Auswahl nach Text | Spec 3.10, `:180-196`, `:458-500`, `:350` | gebaut | P13, P21 (`puzzle_answer_input.dart`) |
| Zahlwörter und Ja/Nein in beiden Sprachen | Delta A Rätsel | gebaut | P13 |
| Jagd-Feinschliff: kein Spoiler, verpasste Stationen, Startknopf sagt, was fehlt | Delta A | gebaut | Schritte 36 bis 39, P51 |
| Rallye und Rallye-Bibliothek | Delta C | bewusst weggelassen | E3 |

## Geschichte des Tages (Daily)

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Goldener Ballon mit Sprechblasen | Delta A; `daily-story.jsx:257-413` | gebaut | P54, P56 |
| Ratefrage in vier Formen, danach die Geschichte | Delta A | gebaut | P22 |
| Feed quer durch alle Städte | Delta D | gebaut | P22, J5, D20 |
| Gäste raten, Abgabe beim Anmelden | Delta D | gebaut | P22, D20 |
| Zeile „Heute“ im Reisebuch, Karte unten, Schalter im Profil | Delta A | gebaut | P22, P54 |
| Reiseliste „Stadt für meine Reise merken“ | `daily-story.jsx:95-110`, `:593`, `:994`; `screen-city-intro.jsx:435-456` | gebaut | P64, E-167, E-168 |
| „Mehr aus einer Stadt“ und „Mehr über …“ | `p22-daily.md` | gebaut | P64 |
| Hinweis „kennst du schon“ beim Sammeln | `p22-daily.md` | gebaut | P64, E-169 |
| Fortsetzen nach zehn Minuten | `daily-story.jsx:494-499` | gebaut | P64 |
| Zeitzone des Kontos setzen | `set_daily_timezone`; `p22-daily.md` | gebaut | P64, D26 |
| Teilen als Bild | `p22-daily.md` | fehlt | J49 |
| Ballon dreht sich und glänzt | `p22-daily.md`, P54 | bewusst weggelassen | J44 |
| Lösung im Bündel, Auswertung am Gerät | E-144, E-145 | anders gelöst | Server wertet aus (P22) |

## Profil und Konto

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Rangliste Woche und Gesamt, Stadtfilter, eigener Platz | Spec 5.1, `screen-profil.jsx:3-132` | gebaut | P10, P24 |
| Spielerkarte | Delta A | gebaut | P10; Geschichten und Titel warten auf D8 |
| Trophäen | Spec 5.2, `:184-203` | anders gelöst | P23: Medaillen statt Trophäen, E-95, J42 |
| Vitrine, kleine Vitrine in der Ranglistenzeile, Profilrahmen in Medaillenfarbe, Hinweis beim Aufstieg | Delta A Medaillen; `p23-medaillen.md`, `p10-rangliste.md` | gebaut | P62 (`p62-medaillen.md`); Stufe fremder Medaillen wartet auf D24 |
| Pass-Kopf mit Name, Münzen, Geschichten, Serie | Spec 5 („gut portiert“); `profil.passport`, `profil.streakSub` | gebaut | P60 (`p60-profil.md`) |
| Anthropic-Schlüssel im Profil | Spec 5.4 | bewusst weggelassen | E-13, E3 |
| Gast-Hinweis, Anmelden und Abmelden | Spec 5 | gebaut | P40, P59 |
| Konto löschen | Delta A | gebaut | P14 (live mit D2 und D10) |
| Benutzername inline ändern | Delta A | anders gelöst | Runde 2: einmalig (P06) |
| Mitspieler | `profil.coPlayers` | bewusst weggelassen | E3 |
| Kiosk mit Kleidung, Level-Münzen | Delta D | gebaut | P44a, P44b; sichtbare Wirkung der Teile mit P44c (J60) |
| Creator-Hinweis im Profil | Spec 5; `profil.creatorTeaser` | gebaut | P66 |
| Gast-Sammlung geht beim Anmelden mit | Delta D | gebaut | P09b, J2 |
| Abmelden löscht kontobezogene Daten | Delta A Anmeldung | gebaut | P59, E-159 |

## Onboarding

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Startbildschirm und App-Icon | Delta A | gebaut | P34, P34b |
| Audio-Dialog auf dem Startbildschirm | Spec 8.1, `screen-auth.jsx:217-260` | gebaut | Schritt 8; Text zum Lautstärke-Hinweis offen (E-28) |
| Anmeldung mit unterschiedenen Fehlern | Spec 8.4, `:475-477` | gebaut | Schritt 9, P40 |
| Registrierung mit Bestätigungs-Mail | Spec 8.2, `:623-626` | gebaut | Schritt 10 (`signup_page.dart`) |
| Benutzername am Server prüfen | Spec 8.3, `:592-604` | gebaut | Schritt 10, P06 (`check_username`) |
| Texte aus der PWA, fehlende Schlüssel | Spec 0, 8.5 | gebaut | P37 |
| Neues Passwort aus der Mail | Delta A | gebaut | P40; der Link wartet auf D5 |
| Startsprache aus der Gerätesprache | Delta A | gebaut | E-123 (P46) |
| Tutorial in vier Schritten | Delta A | gebaut | P33, J10, J37 |
| Heimatstadt bei der Registrierung | Delta A | gebaut | P12b, J21 |
| Entdecken-Bildschirm: Session-Ende, Stadtname, Pfeil | Spec 8 Entdecken 1 bis 3, `screen-entdecken.jsx` | bewusst weggelassen | E9: im Stand vom 25.10. nicht erreichbar, `nav('entdecken')` hat keinen Aufrufer; der 45-Minuten-Zähler wäre zudem E-19 |

## Einstellungen

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Sprache | `profil.language` | gebaut | P40 |
| Schriftgröße Normal und Groß | Delta B | gebaut | P40 |
| Tutorial erneut | Delta A | gebaut | P40, E-117 |
| Tages-Ballon abschaltbar | Delta A | gebaut | P54 |
| Design hell und dunkel | `profil.theme` | gebaut | P60 (`p60-profil.md`) |
| Figur wählen | `profil.avatarMale`, `profil.avatarFemale`; E-84 | gebaut | P60 (`p60-profil.md`) |
| Audio: Modus, Tempo, Stimme, Kopfhörer, Hilfe | Spec 5.3, `screen-profil.jsx:772-792`; E-71 | gebaut | P61 (`p61-audio.md`) |
| In der Rangliste zeigen | P10b | gebaut | P10b, J22 |
| Rechtliches, Datenschutz | Delta B | gebaut | P40; öffnen wartet auf D6, ein Impressum fehlt auch in der PWA |
| Aufklappzustand der Bereiche | `screen-profil.jsx:1282` | anders gelöst | gilt für die Sitzung statt dauerhaft (`p40-anmeldung-profil.md`) |

## Sonstiges

| PWA-Funktion | Quelle | Status | Beleg |
|---|---|---|---|
| Creator: Text, GPS, Kategorie, 80 Zeichen, Entwurf, Konto-Blatt, Koordinaten | Spec 7.3 bis 7.6; Delta A Creator | gebaut | P66, Schritt 50; drei Schritte ohne Foto (J58), Freigabe D27 |
| Foto im Creator | Spec 7.1, `screen-creator.jsx:249-289` | fehlt | D23, E-17 |
| KI-Text im Creator | Spec 7.2 | bewusst weggelassen | von der PWA selbst entfernt; E-13 |
| Start ohne Netz | E-142 | fehlt | D19 |
| Vorlesen in der App-Sprache, beste Gerätestimme, Audio-Hinweiston | Delta A Audio | gebaut | Schritte 25 und 26, P39 |
| Stimme aus der Cloud | Delta A Audio | anders gelöst | E-15: Gerätestimme, E-70 |
| Umfrage-Seite | Delta, Vorbemerkung | bewusst weggelassen | nicht Teil der App (`pwa-delta-2026-10.md`) |

## Lücken

Neue Pakete, eingereiht in `docs/rebuild/queue.md` vor P55:

- **P60** Profil: Pass-Kopf, Design-Schalter, Figur wählen.
- **P61** Audio-Einstellungen im Profil (E-71). Gebaut (`p61-audio.md`).
- **P62** Medaillen-Reste: Vitrine, Rahmen, Aufstiegs-Hinweis, Stempel „Stadt komplett“.
- **P63** Reisebuch-Reste: Lücken-Zeile, „Schon gelesen“, Intro erneut.
- **P64** Daily-Reste: Reiseliste, „Mehr aus …“, „kennst du schon“, Fortsetzen, Zeitzone. Gebaut (`p64-daily.md`).
- **P65** Kartenbild: Himmelsverlauf, Vignette, Stadtkugeln, Ring am Ziel, Kachelfehler.
- **P66** Creator ohne Foto, „Meine Geschichten“, Creator-Hinweis im Profil.

Schon eingereiht: P41 (Fußweg), P44 (Kiosk und Level-Münzen), P49 (falsche Uhr).

Neue Fragen in `docs/rebuild/fragen.md`:

- **J49** Teilen von Akte und Tagesgeschichte (neues Paket, Link-Ziel).
- **J50** Damals/Heute in v1 (Kamera-Paket, historische Bilder).
- **J51** Soll der Weg beim Verschieben der Karte verschwinden?
- **D23** Speicher für Fotos aus dem Creator.

Wartet auf vorhandene Fragen: Bilder in Akte, Lesemodus und Rätseln (D4),
Adressen öffnen (D6), weitere Weg-Hinweise (D17), Start ohne Netz (D19), Link
aus der Passwort-Mail (D5).
