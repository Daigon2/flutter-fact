# P60 Profil: Pass-Kopf, Design, Figur

Stand 19.12.2026. Aus dem Abgleich P55 (`p55-abgleich.md`, drei Zeilen). Quelle:
`02_Frontend/app/screen-profil.jsx` im Stand vom 25.10.2026, dazu
`storage.jsx`, `app.jsx` und `screen-wallet.jsx`.

## Was gebaut ist

| Teil | Quelle | Wo im Neubau |
|---|---|---|
| Pass oben im Profil: „Reisepass“, „Mein Profil“, Figur, Name, Fakten, Münzen, Lese-Serie mit Erklärung | `screen-profil.jsx:1612-1758` | `ProfilePassport` (`lib/features/profile/presentation/widgets/profile_passport.dart`) |
| Knopf für das Design im Pass | `:1631-1635`, `app.jsx:882-886` | ebenda, sagt einem Screenreader „Design, Hell“ oder „Design, Dunkel“ |
| Design hell und dunkel in den Einstellungen | `:1933-1951`, `storage.jsx:237-238` | `ThemeChoice` in `features/settings`, `fact_theme`; `app.dart` setzt `themeMode` daraus |
| Figur wählen mit Hinweis, bis gewählt wurde | `:1967-2004`, `storage.jsx:248-249` | `FigureChoice` in `features/settings`, `fact_avatar`; der Karten-Host bekommt sie über `avatarGenderProvider` |
| Eigener Benutzername | `user.username`, `:1465` | `AuthRepository.ownUsername`, liest die eigene Zeile aus `public.profiles` |
| Lese-Serie | `:1467-1479`, `markRead` in `app.jsx:1219`, `:1261`, `screen-wallet.jsx:1198` | `features/facts`: `ReadDay`, `readingStreak`, `fact_read_days` |

Alle Texte kommen aus vorhandenen Schlüsseln (`profil.passport`,
`profil.myProfile`, `profil.guest`, `profil.notSignedIn`, `profil.explorer`,
`profil.facts`, `profil.coins`, `profil.streakN`, `profil.streakSub`,
`profil.theme`, `profil.themeLight`, `profil.themeDark`, `profil.avatarLabel`,
`profil.avatarMale`, `profil.avatarFemale`, `profil.avatarHint`). Es gibt
keinen neuen Text.

## Wo die Daten liegen

Design und Figur liegen am Gerät wie in der PWA und bleiben beim Abmelden
stehen (`storage.jsx:97`). Am Server gibt es für keine von beiden ein Feld;
damit ist E-84 so entschieden, wie die Quelle es hält. Soll die Figur einmal
auf jedes Gerät eines Kontos mitgehen, braucht das ein Feld in Dairens Schema.
Das ist heute keine Frage, weil niemand es verlangt.

Die gelesenen Tage gehören zum Konto wie `read_history` in `clearUserScope`
(`storage.jsx:100`): ein Schlüssel für das Gerät, den `accountScopedKeys` beim
Verlassen eines Kontos löscht, samt Zustand. Ein Gast, der sich anmeldet,
behält seine Serie, wie in der PWA.

Der Name kommt vom Server, je Konto als Schlüssel (`ownUsernameProvider`,
E-100). Ohne Netz bleibt die Zeile leer, statt „Entdecker“ zu behaupten;
„Entdecker“ steht nur, wenn das Konto wirklich keinen Namen hat.

Die Architektur ist eingehalten: `profile` importiert weder `identity` noch
`progression` noch `facts`; die Route setzt `ProfilePassportFacts` zusammen.
Der Karten-Host sieht kein Feature (Regel 18), deshalb übersetzt
`productionOverrides` die Wahl in `AvatarGender`.

## Fehler der Quelle, nicht nachgebaut (Regel 9)

Die ersten beiden stehen als E-160 im Befundregister.

1. **Die Serie steht morgens auf 0.** `if (!days.has(today)) return 0`
   (`screen-profil.jsx:1474`, ebenso `screen-map.jsx:916`): wer vier Tage in
   Folge gelesen hat, sieht am fünften Morgen 0, obwohl der Satz darunter
   erst einen ausgelassenen Tag als Ende nennt. Hier zählt die Serie bis
   gestern weiter, bis der Tag vorbei ist.
2. **Wiederlesen löscht einen Tag.** `markRead` entfernt den alten Eintrag
   derselben Geschichte (`storage.jsx:258-262`). Liest man heute die
   Geschichte von gestern noch einmal, fällt gestern aus der Liste, und die
   Serie bricht. Hier werden Tage gemerkt, nicht Geschichten.
3. **Weiß auf Gelb.** Der Kopf der PWA ist ein Verlauf `#E8380D` nach
   `#F5C518` mit weißer Schrift, am gelben Ende 1,6 : 1. Genommen ist der
   Verlauf der Kopfkarte im Reisebuch nach J47 (`#B8300A` nach `#8E1E05`,
   Weiß 6,1 bis 9,0).
4. **Die Passnummer ist keine.** `profPassNo` (`:1309-1314`) rechnet aus der
   Konto-ID eine Zahl modulo 10.000; sie wiederholt sich und sieht doch wie
   eine Kennung aus. Weggelassen, Frage J52.
5. **Ein unbekannter Wert in `fact_theme` wird Klassenname.** Die PWA nimmt
   ihn ungeprüft; hier ist alles außer `dark` hell.

Nebenbei gefunden: im dunklen Design maß die aktive Beschriftung der
Tab-Leiste `redText` auf der Linse 4,1 : 1. P57 hatte die Leiste nur hell
gemessen, weil das dunkle Design nicht erreichbar war. Sie nimmt dunkel jetzt
`redLight` `#FF6B3D` (5,0 : 1), ein vorhandenes Token.

Weggelassen, weil es woanders steht oder später kommt: Level und Pfad (im
Reisebuch), Medaillen-Zahl (eigener Bereich), Vitrine und Rahmen (P62), Titel,
Shirt-Farbe und Kiosk (P44), eigene Geschichten (P66), das schwebende Feuer
(Daueranimation am Rand des Blicks).

## Tests

- `test/features/profile/presentation/pages/profile_passport_test.dart`: Pass
  mit Konto, als Gast, ohne Namen, auf Englisch, Ansage der Zahlen; Design
  sofort, gemerkt, über den Knopf im Pass, nach dem Neustart; Figur mit
  Hinweis, gemerkt, nach dem Neustart; alle vier Prüfungen aus
  `test/support/accessibility.dart` hell und dunkel, als Gast und
  angemeldet; 320 Pixel bei doppelter Schrift in beiden Sprachen.
- `test/features/settings/appearance_test.dart`,
  `test/features/facts/reading_streak_test.dart`: Werte, Schlüssel,
  Neustart, Monatswechsel, Obergrenze von 400 Tagen, Sammeln zählt, ein
  Abgleich mit dem Server zählt nicht.
- Dazu je ein Test in `bootstrap_test.dart` (Figur auf der Karte folgt der
  Wahl), `account_data_wipe_test.dart` (Serie geht mit dem Konto, Design und
  Figur bleiben), `collection_page_test.dart` (aufgeschlagene Seite zählt),
  `user_marker_overlay_test.dart` (Fassung kommt bei der Figur an) und
  `supabase_auth_delete_account_test.dart` (nur die eigene Zeile, nur der
  Name).

Die Kontrastprüfung sieht nicht, ob ein Text unter der Tab-Leiste verdeckt
liegt. Seit dem Pass reicht das Profil bei 844 Pixeln darunter, und die
Prüfung maß Wahlchips gegen die Leiste. Die Barrierefreiheitstests des
Profils laufen deshalb auf 390 × 2400; Tests, die weiter unten tippen,
scrollen vorher.

Mutationsprobe von Hand, acht Eingriffe, alle von einem Test gefangen: Serie
ohne Rückfall auf gestern, Sammeln ohne `markRead`, `themeMode` fest hell,
Figur in `productionOverrides` vertauscht, Lese-Tage nicht in
`accountScopedKeys`, Leser ohne `_noteRead`, Marker ohne `gender`, Ablage ohne
Obergrenze.

## Am Gerät zu prüfen

Die Figur wechselt die Fassung in der WebView (`avatarScriptsToSend`); im
Test ist nur geprüft, dass `AvatarView` die neue Fassung bekommt. Die
Nachtkarte aus P36 ist mit dem Schalter jetzt sichtbar.
