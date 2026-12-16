# P39 Audio

Stand 16.12.2026. Quelle ist die PWA vom 25.10.2026 (E9). Die Datei
`02_Frontend/app/audio-player.jsx` hat ihre letzte Änderung in `68566b7`
(identisch mit HEAD `e24d67d`), kurz `ap`. Die Oktober-Commits dazu:
`58c6f05` (Schlüssel entfernt, Vorlesen in der App-Sprache, `en-GB`),
`286b4ab` (beste Gerätestimme, Vorlesen endet beim Wechsel), `68566b7`
(Fakt ohne EN-Fassung mit deutscher Stimme), `c94ef69` (nur Texte in
`audio-strings.jsx`). Schritte 25 und 26.

## 1. Was die PWA tut

**Sprache des Vortrags** (`ap:178-190`). `play(fact, lang)` setzt
`currentLang = uiLang = lang`. Danach die Regel aus `68566b7` (`ap:184`):
ist die App englisch, der Vortrag kein fester Ansagetext (`opts.text`) und
hat der Fakt **keinen englischen Titel** (`_i18n.en.titel`, alternativ
`titel_en`), wird `currentLang` auf `'de'` gesetzt. Dann ist alles deutsch:
der Text (`buildFullText(fact, currentLang, …)`, `ap:190`), die Stimme
(`selectVoice(currentLang)`, `ap:231`) und der Satz „Den Rest hörst du vor
Ort.“ (`t('audio.teaserRest', lang)` mit `lang = currentLang`, `ap:63`).
Weiter, zurück und Wiederholen der Playlist nehmen wieder `uiLang`
(`ap:364`, `:371`, `:377`), damit ein deutscher Fakt die Liste nicht auf
Deutsch umstellt.

**Textfelder** kommen über `factField(fact, field, lang)`
(`storage.jsx:326-329`): `_i18n[lang][field]`, sonst die flache deutsche
Spalte. **Je Feld**, nicht je Fakt.

**Sprachkennzeichen** (`ap:17-18`): `lang === 'en' ? 'en-GB' : 'de-DE'`,
Kommentar „EN = britisches Englisch (Europa-Touristen)“. Vor `58c6f05` war es
`en-US`.

**Stimmenwahl** (`selectVoice`, `ap:85-112`, seit `286b4ab`):

1. Gespeicherte Stimme aus dem Profil (`Storage.getAudioVoice()`,
   `storage.jsx:299`), wenn sie zur Sprache passt (`ap:88-93`). Die Auswahl
   dafür baut `screen-profil.jsx:1443-1455`.
2. Sonst alle Stimmen, deren `lang` mit `de` bzw. `en` beginnt (`ap:97`).
   Keine: `null`, dann wählt der Browser über `u.lang` (`ap:98`, `:229`).
3. Punkte je Stimme (`ap:100-110`), höchste gewinnt, bei Gleichstand die
   erste der Liste (`sort` ist stabil):

   | Merkmal | Punkte |
   |---|---|
   | Name enthält `natural`, `neural`, `premium`, `enhanced`, `erweitert` oder `siri` | +50 |
   | Name enthält `google` | +30 |
   | Name enthält `online` | +20 |
   | keine lokale Stimme (`!localService`) | +5 |
   | genau `de-DE` bzw. `en-GB` | +10 |
   | Name enthält `compact`, `espeak`, `novelty`, `whisper`, `bad news`, `bells`, `boing`, `bubbles`, `cellos`, `zarvox`, `trinoids`, `albert`, `jester`, `organ` oder `superstar` | −80 |

**Anhalten, fortsetzen, beenden** (`ap:239-276`). Der Knopf der Akte hat drei
Zweige (`screen-fact.jsx:545-548`). Ein anderer Fakt beendet den alten
Vortrag (`stopIfOther`, `ap:290-293`, aufgerufen in
`screen-fact.jsx:186-191`). **Das Schließen der Akte beendet nichts:** der
Mini-Player läuft weiter und hat ein ✕ (`mini-player.jsx:67`). Auf
`visibilitychange` reagiert der Spieler nicht.

**Kein Schlüssel** (`ap:12-15`): „Hier darf NIE ein API-Key stehen: alles in
dieser Datei ist öffentlich.“ Vorgefertigte MP3 (`fact.audio_url`, `ap:212`)
sind der geplante Weg für Serverstimmen.

## 2. Der Schlüsselfund `58c6f05`

Bis `58c6f05` stand ein OpenAI-Schlüssel als Konstante in `ap` und in zwei
gebauten Bündeln. Im Register als E-70, deaktiviert am 03.09.2026. Für den
Neubau gemessen am 16.12.2026: `lib/`, `assets/`, `android/app/src`,
`ios/Runner` und `pubspec.yaml` enthalten weder `sk-`-Schlüssel noch
`openai`, `Bearer`, `elevenlabs`, `polly` oder eine Cloud-TTS-Adresse. Die
einzigen Werte aus `--dart-define-from-file` sind Supabase-Adresse und der
veröffentlichbare Schlüssel. Der Vertrag `SpeechService` kennt keinen
Schlüssel; eine Cloud-Stimme käme über eine Edge Function (E-15).

## 3. Was der Neubau tut

**Die Stimme folgt dem Text, der gesprochen wird** (`spokenFactVersion`,
`lib/features/facts/domain/spoken_fact_text.dart`):

* App-Sprache gleich Grundsprache (Deutsch): die deutsche Fassung, `de-DE`.
* Sonst die Übersetzung, **wenn sie Titel und ersten Absatz hat**. Gesprochen
  werden dann nur die Teile, die in dieser Sprache vorliegen; ein Absatz, der
  nur deutsch da ist, fällt aus dem Vortrag (J16).
* Sonst die ganze deutsche Fassung mit deutscher Stimme, auch der Satz „Den
  Rest hörst du vor Ort.“.

Abweichung von der Quelle, gemessen: `ap:184` prüft nur den Titel, und
`factField` mischt je Feld. Ein Fakt mit englischem Titel und deutschem
Text wird dort mit englischer Stimme deutsch vorgelesen, genau der Fehler,
den `68566b7` beheben wollte (E-88). Außerdem gilt die Regel dort nur für
`'en'`; hier für jede Sprache außer der Grundsprache.

**Sprachkennzeichen** `en-GB` und `de-DE` wie die Quelle seit `58c6f05`
(`speechLanguageTagFor`). Gilt auch für die Ansage des Hinweistons.

**Beste Gerätestimme** (`bestSpeechVoice`, `lib/services/speech/speech_voice.dart`).
Das Gerät meldet keine Browsernamen, sondern Felder (`flutter_tts 4.2.5`):
Android `name`, `locale`, `quality` (`very high` bis `very low`), `latency`,
`network_required`, `features` (`FlutterTtsPlugin.kt:618-627`); iOS `name`,
`locale`, `quality` (`default`, `enhanced`, `premium`), `gender`,
`identifier` (`SwiftFlutterTtsPlugin.swift:337-350`). Die Rangfolge, erste
Stufe entscheidet:

1. Sprache muss passen (erstes Teilkennzeichen, `de_DE` zählt wie `de-DE`).
2. Ausgeschlossen: Stimmen, deren Daten nicht installiert sind (`features`
   enthält `notInstalled`), und die Spaßstimmen der Liste aus `ap:108`.
3. Nicht roboterhaft vor roboterhaft (`compact`, `espeak`, `eloquence`).
4. Qualität: `premium`/`very high`, dann `enhanced`/`high`, dann
   `default`/`normal`/unbekannt, dann `low`, dann `very low`.
5. Namenshinweis der Quelle (`natural`, `neural`, `premium`, `enhanced`,
   `erweitert`, `siri`, `google`, `online`).
6. Genaue Region (`de-DE`, `en-GB`).
7. Auf dem Gerät vor Netzstimme.
8. Gleichstand: die erste der gemeldeten Liste.

Abweichungen mit Grund: die Qualität kommt vom Gerät und nicht aus dem
Namen; Android-Stimmen heißen etwa `de-de-x-deb-local` und tragen keines der
Wörter der Quelle. Netzstimmen stehen hinten, nicht vorn, weil die App auf
der Straße läuft; eine Stimme, die Netz braucht, schweigt im Funkloch.
Spaßstimmen und nicht installierte Stimmen sind ausgeschlossen statt nur
abgewertet: ohne Treffer wählt das Gerät über `setLanguage` seine
Standardstimme, und die ist besser als „Bubbles“. Eine gespeicherte
Stimme gibt es noch nicht (kein Einstellungs-Bildschirm, E-71).

Der Adapter ruft erst `setLanguage`, dann `setVoice`: `setLanguage` setzt auf
iOS die Stimme zurück (`SwiftFlutterTtsPlugin.swift:248-255`). Die Liste der
Stimmen wird einmal je Sitzung gelesen; eine leere oder gescheiterte Antwort
wird nicht gemerkt.

**Abspielen, anhalten, fortsetzen** in der Akte wie seit Schritt 25.
**Beenden beim Verlassen der Akte**, aber nur, wenn der laufende Vortrag zu
dieser Akte gehört (`FactSpeechNotifier.stopFor`): öffnet die App gleich den
nächsten Fakt, darf das Entsorgen der alten Seite den neuen Vortrag nicht
abwürgen. Abweichung von der Quelle mit Grund: ihr Mini-Player hat ein ✕,
der Platz dafür (`MiniPlayerSlot`) ist hier leer. Ohne Beenden liefe ein
Vortrag ohne jeden Knopf weiter.

**Beenden im Hintergrund**, solange die Akte offen ist
(`appForegroundProvider`). Ob ein Vortrag bei gesperrtem Bildschirm
weiterlaufen soll, ist J15.

## 4. Offen

* J15, J16 in `docs/rebuild/fragen.md`.
* Am Gerät: welche Stimme ein iPhone ohne geladene Premium-Stimme und ein
  Pixel mit Google-TTS tatsächlich wählt; ob eine `de-DE`-Stimme in einer
  englischen App deutsch spricht; ob Anhalten auf Android ab SDK 26 an der
  Stelle fortsetzt; ob der Vortrag beim Sperren endet.
* Der Lesemodus des Reiseführers (`library_reader_view.dart`) nimmt die neue
  Sprachregel, beendet beim Verlassen aber noch nicht. Die Quelle beendet
  dort beim Blättern (`286b4ab`).
* Die Ansage des Hinweistons spricht den Titel in der App-Sprache, auch wenn
  er nur deutsch vorliegt.
