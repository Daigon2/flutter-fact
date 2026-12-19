# P61 Audio-Einstellungen im Profil

Stand 19.12.2026. Aus dem Abgleich P55 (`p55-abgleich.md`), schließt E-71.
Quelle: `02_Frontend/app/screen-profil.jsx:1430-1454` und `:2047-2153`,
`storage.jsx:288-306`, `audio-player.jsx:85-112`, `:210-237`, `:312-344`, im
Stand vom 25.10.2026. Die Zeilenangaben der Warteschlange (`:772-792`,
`:1443-1455`) stammen aus einem älteren Stand der Datei.

## Was gebaut ist

Im Profil steht unter den Einstellungen der aufklappbare Bereich
„Audio-Guide“ (`ProfileAudioSettings`,
`lib/features/profile/presentation/widgets/profile_audio_settings.dart`):

| Zeile | Quelle | Wirkung im Neubau |
|---|---|---|
| Audio-Modus, Schalter | `:2050-2075` | `AudioModeNotifier.set`; schaltet jetzt auch aus. Fakt-Akte und Karte lesen ihn wie bisher |
| Vorlese-Tempo: Langsam, Normal, Schnell | `:2077-2094` | `SpeechTempo` (0,85 / 1 / 1,25), geht mit jedem Vortrag an den Dienst |
| Stimme, erst ab zwei Stimmen | `:2096-2115` | Auswahlliste mit „Standard“ und den installierten Stimmen der App-Sprache |
| Kopfhörer-Modus (Stereo) | `:2117-2138` | der Hinweiston der Karte klingt nur dann links oder rechts |
| Audio-Hilfe anhören | `:2140-2151` | liest `audio.help.greeting` in der Sprache der App |

Dazu, wie in der Quelle: beim ersten Einschalten des Audio-Modus auf dem
Gerät liest die App die Hilfe einmal vor, egal ob im Profil oder im Dialog
des Startbildschirms (`fact_audio_help_shown`).

Alle Texte kommen aus vorhandenen Schlüsseln (`audio.settings.*`,
`audio.help.greeting`, `kiosk.standard` für „Standard“ wie in der Quelle).
Es gibt keinen neuen Text.

## Wie die Werte wirken

Tempo und Stimme gehen über `speechPreferencesProvider`
(`features/settings/application/`) an alle drei Stellen, die sprechen: den
Vorleser der Akte und des Reisebuchs (`FactSpeechNotifier.speak`), die
Ansage der Karte (`FactBeaconNotifier`) und die Hilfe. Das Tempo bleibt dabei
in der menschlichen Einheit (1,0 ist normal). Halbiert für `flutter_tts` wird
es nur in `FlutterTtsSpeechService._pluginRate`. Ein Test schickt alle drei
Stufen durch den Adapter und erwartet 0,425, 0,5 und 0,625; ein zweiter
prüft die Kette vom gespeicherten „Schnell“ bis zum Dienst mit 1,25.

Die Stimme geht als Kennung mit (`SpeechVoice.id`: auf iOS die Kennung, auf
Android der Name). `chosenSpeechVoice` nimmt sie nur, wenn es sie gibt, sie
installiert ist und ihre Sprache zur Sprache des Textes passt; sonst wählt
`bestSpeechVoice` wie seit P39. Ein deutscher Fakt in der englischen App
wird also nicht mit einer englischen Stimme gelesen.

`SpeechService` hat dafür `voices()` bekommen und `speak` einen Parameter
`voiceId`. Der stumme Standard meldet keine Stimmen.

## Wo die Daten liegen

Am Gerät, wie in der PWA, mit ihren Schlüsseln: `fact_audio_rate`,
`fact_audio_voice`, `fact_headphone_mode`, `fact_audio_help_shown`
(`KeyValueAudioSettingsStore`). Am Server gibt es für keinen ein Feld, das
Schema bleibt unberührt. Beim Abmelden bleiben alle stehen; der Test in
`account_data_wipe_test.dart` hält das fest.

## Fehler der Quelle, nicht nachgebaut (Regel 9)

1. **„Normal“ ist nie gewählt zu sehen (E-161).** Die Auswahlliste hat die
   Werte `0.85`, `1.0` und `1.25`, der Zustand ist die Zahl `1`. React
   vergleicht als Text, findet „1“ nicht und zeigt die erste Option,
   „Langsam“. Auch nach der Wahl von „Normal“ speichert `setAudioRate` die
   Zahl 1, und die Liste springt wieder auf „Langsam“, während in Wahrheit
   normal vorgelesen wird. Aus dem Quelltext abgeleitet, nicht im Browser
   gemessen. Hier sind es drei Wahlchips über einem Wertebereich, und ein
   Test prüft, dass ohne gespeicherten Wert „Normal“ gewählt ist.
2. **Jede Zahl wird ein Tempo.** `getAudioRate` nimmt, was im Speicher
   steht. Hier wird beim Lesen auf die nächste der drei Stufen gerundet, damit
   die Oberfläche immer zeigt, was gilt.
3. **Eine verschwundene Stimme.** Wird die gewählte Stimme deinstalliert,
   zeigt die Liste der Quelle einen Wert, den es nicht gibt. In Flutter wäre
   das ein Absturz der Auswahlliste; hier steht dann „Standard“, und so wird
   auch vorgelesen. Doppelte Kennungen fallen aus der Liste.
4. **Nicht installierte Stimmen.** Android meldet Stimmen, deren Daten fehlen;
   gewählt hieße das Stille. Sie stehen nicht zur Wahl.

## Nebenbei

Der Hinweiston der Karte klang im Neubau immer nach der Richtung verteilt,
obwohl E-71 „ohne den Schalter klingt der Ton mittig“ sagte. Der Code tat das
Gegenteil. Jetzt gilt die Regel der Quelle: seitlich nur im Kopfhörer-Modus.

## Tests

- `test/features/profile/presentation/pages/profile_audio_test.dart`, durch
  die ganze App: Modus aus und an, Hilfe nur beim ersten Einschalten, Tempo
  gewählt, gemerkt und in der Hilfe, Wert der PWA gelesen, Stimmenzeile ohne
  Stimmen, mit einer, mit zwei, Wahl gemerkt und beim Vortrag, verschwundene
  Stimme, Englisch, Kopfhörer gemerkt, Hilfe auf Englisch bei
  ausgeschaltetem Modus; alle vier Prüfungen aus
  `test/support/accessibility.dart` hell und dunkel bei offenem Bereich;
  320 Pixel bei doppelter Schrift in beiden Sprachen mit langen Stimmnamen.
- `test/features/settings/application/audio_settings_providers_test.dart`:
  Stufen, Rundung, Schlüssel, Speichern, Kette bis zum Dienst, Stimmenliste
  (Sprache, doppelt, nicht installiert, leer), Hilfe einmal, Sprache der
  Hilfe gleich der der Fakten.
- `flutter_tts_speech_service_test.dart`: drei Stufen halbiert, gewählte
  Stimme vor der besten, andere Sprache und verschwundene Stimme fallen
  zurück, `voices()`.
- `fact_beacon_providers_test.dart`: seitlich nur im Kopfhörer-Modus, Ansage
  mit Tempo und Stimme. `bootstrap_test.dart`: die Ablage ist gebunden.

Mutationsprobe von Hand, neun Eingriffe, alle gefangen: Tempo nicht halbiert,
Fakt ohne Tempo, Ton immer seitlich, Stimme ohne Sprachprüfung, Hilfe bei
jedem Einschalten, Auswahlliste ohne Bestandsprüfung, Stimmenzeile schon ab
einer Stimme, `bootstrap()` ohne Ablage, Tempo ohne Rundung.

## Am Gerät zu prüfen

Ob das Tempo auf Android und iOS gleich klingt, wie Android seine Stimmen
benennt (J53) und ob der Kopfhörer-Modus über Bluetooth seitlich ankommt.
