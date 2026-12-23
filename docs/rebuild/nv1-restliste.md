# Restliste: was der Prototyp noch hat und die App nicht (P131)

Stand 23.12.2026, nach P123a und P123b. Pfade mit `pwa:` meinen `02_Frontend/app/` im Lese-Repo.

## 1. Dürfen wir „alles gebaut“ sagen?

**Heute nicht.** Neben den großen Teilen, die schon in Arbeit oder geplant sind (P123c, P125 bis P130), fehlen neun Dinge, um
die sich bisher kein Paket kümmert. Vier davon standen in keiner unserer Listen. Sind P123c, P125 bis P130 und die Pakete aus
Abschnitt 7 fertig, stimmt der Satz, mit den Ausnahmen aus den Abschnitten 4 und 6.

Eine Sache sollte nicht warten, weil sie die App selbst betrifft und blinde Menschen trifft:

**E-421: Die App erklärt Gesten, die es nicht gibt.** Der Knopf „Audio-Hilfe anhören“ im Profil liest vor: „Doppelt tippen startet
oder pausiert das Vorlesen. Nach links wischen: nächster Fakt. … Schütteln hält die Wiedergabe an.“
(`audio_mode_providers.dart:108`, Text `audio.help.greeting`). Auch der Hinweis in der Nähe eines Fakts endet mit „Doppel-Tippen
zum Anhören“ (`fact_beacon_providers.dart:200`). In `lib/` gibt es weder ein doppeltes Tippen noch ein Schütteln für das
Vorlesen. Wer sich darauf verlässt, tippt ins Leere. Behebung in P131a.

## 2. Wie geprüft wurde

- Alle Sprungziele und Überlagerungen in `pwa:app.jsx` und alle Aufrufer dazu, mit einem Skript für Funktionen ohne Aufrufer.
- Ein Abgleich aller Textschlüssel: Der Prototyp benutzt außerhalb der Rallye 816, davon kommen 363 in `lib/` nicht vor. 210
  gehören zu Rundgang, Gruppe, Team, Herausforderung, Schnitzeljagd und Rätseln, 34 zum alten Creator, 22 zum toten Bildschirm
  „Entdecken“. Die übrigen 97 sind einzeln angesehen.
- Die früheren Listen `p55-abgleich.md`, `p119-vergleich-prototyp.md` und `steps.md`, jeder offene Punkt gegen `lib/`.
- Ausprobiert an einer lokalen Kopie: Absturzseite, Kiosk-Hinweis, Mini-Player, Trophäenfenster. Gesten, Sperrbildschirm und
  Schütteln sind nur gelesen. An der App wurde nichts gestartet, geprüft ist ihr Quelltext.

**E-423: Der Abgleich P55 war nicht vollständig.** Er nennt 139 Funktionen. Mini-Player, Wiedergabeliste, Gesten, Absturzseite
und Kiosk-Hinweis fehlen darin. Nur der Mini-Player war an anderer Stelle bekannt (J15). Der Grund ist vermutlich, dass er der
alten Spezifikation folgte und nicht dem Code. Der Schlüsselabgleich oben findet solche Lücken und sollte nach P131 noch einmal
laufen.

## 3. Was wirklich fehlt und niemand sonst baut

| Nr. | Was | Prototyp | App heute | Vorschlag |
|---|---|---|---|---|
| R1 | **Mini-Player:** Titel, Pause und ✕ über der Reiterleiste, das Vorlesen läuft beim Wechsel der Seite weiter | `pwa:mini-player.jsx`, `app.jsx:1957` | Der Platz ist leer (`mini_player_slot.dart`), Verlassen der Seite beendet die Stimme (P39) | bauen, P131b |
| R2 | **Wiedergabeliste im Reisebuch:** „nächster“ und „noch einmal“ über alle Geschichten der Stadt, bedient über Geste oder Sperrbildschirm | `pwa:screen-wallet.jsx:1367`, `audio-player.jsx:347-373` | fehlt | mit R1, als Knöpfe im Mini-Player |
| R3 | **Steuerung auf dem Sperrbildschirm und am Kopfhörer** | `pwa:audio-player.jsx:193-206` | fehlt, beim Sperren endet das Vorlesen (J15) | nach R1, braucht ein Paket und die Berechtigung für Ton im Hintergrund, J15 neu entscheiden |
| R4 | **Gesten im Audio-Modus:** doppelt tippen, wischen, schütteln, drei Finger | `pwa:app.jsx:1080-1160` | fehlt, wird aber angesagt (E-421) | nicht bauen, J158 |
| R5 | **Quellen antippen** (E-422) | `pwa:screen-fact.jsx:655-700` | nur Namen. Den Browser öffnen kann die App seit P72, aber der Server liefert die Adresse nicht: `public.facts` enthält nur `source_display` | bauen, P131c |
| R6 | **Seite bei einem Absturz** mit „Neu laden“ | `pwa:app.jsx:25-53` | Für den Start gibt es eine (`startup_failure_app.dart`). Bricht später ein Bildschirm, bleibt eine graue Fläche, Sentry bekommt nur die Meldung | bauen, P131d |
| R7 | **Einmaliger Kiosk-Hinweis** ab 100 Coins | `pwa:app.jsx:318-324`, `:1937-1953` | fehlt | bauen, P131e |
| R8 | **Geschichte des Tages als Bild teilen** | `pwa:daily-story.jsx:226-258`, `:645-665` | Teilen als Link, „als Bild danach“ hat Janek am 22.12. entschieden (J49), ein Paket dafür gibt es nicht | bauen, P131f |
| R9 | **Fünf Kleinigkeiten** | siehe unten | fehlen | bauen, P131e |

Die Kleinigkeiten aus R9:

- Beim Sammeln eines Fakts, den man aus der Geschichte des Tages kennt: „Die kennst du schon aus der Geschichte des Tages. Jetzt
  siehst du den Ort dazu.“ (`pwa:app.jsx:1229-1236`). P55 führt den Hinweis als gebaut. In P64 entstand aber nur der umgekehrte,
  „Hast du schon vor Ort gesammelt“.
- Zeile „32 Geschichten warten in Göttingen“ am Ende des Stadt-Intros (`pwa:screen-city-intro.jsx:439`). P64 ließ sie liegen,
  weil die Zahl fehlte. Die Städteliste kennt sie inzwischen.
- Kurzes Vibrieren nach der Antwort auf die Tagesfrage (`pwa:daily-story.jsx:631`).
- Auf der eigenen Spielerkarte der Satz, wo man Vitrine und Titel einstellt (`ranking.cardMeHint`).
- Bei falscher Kennung im Leser „Diese Seite fehlt“ mit Zurück-Knopf (`pwa:screen-wallet.jsx:1268-1290`). Was die App in dem
  Fall zeigt, ist im Paket zuerst mit einem Test festzustellen.

## 4. Im Prototyp tot, muss nicht gebaut werden

| Was | Warum tot |
|---|---|
| Bildschirm „Entdecken“ mit Kompassnadel und Ende der Sitzung (`screen-entdecken.jsx`) | Kein Knopf führt mehr hin, ebenso die alte Leiste `ModeBar` |
| Bildschirm „Netzwerk“ mit Neuigkeiten, Terminen und Treffen (`screen-netzwerk.jsx`) | Kein Knopf führt hin. Der Inhalt ist ausgedacht, mit erfundenen Personen und nur auf Deutsch |
| Meldung „Fakt entdeckt“ bei 20 m, Zeile „nächster Fakt“ | Werden berechnet, aber nie gezeigt |
| Ansage der eigenen Position, Kommentare vom Server laden, Herz auf dem Server | Funktionen ohne Aufrufer |
| Eigener KI-Schlüssel im Profil | Das Eingabefeld ist weg, nur ein alter gespeicherter Schlüssel würde noch benutzt. Bei uns verboten (E-13) |
| Lesezeit, verwandte Fakten und abgeleitete Quellen im Leser | Hilfsfunktionen ohne Aufrufer |
| Umfrage, Varianten- und Vorschauseiten | Eigene HTML-Dateien, nicht Teil der App |

**Benachrichtigungen:** Der Prototyp hat keine, weder als Push noch am Telefon selbst. Auch eine Aufforderung zum Installieren
gibt es nicht. Da fehlt also nichts.

## 5. Fehlt, hat aber schon einen Besitzer

| Was | Wo |
|---|---|
| Rundgang mit Setup, Route, Anzeige, Hinweisen | P125, `nv1-rundgang.md` |
| Rallye, Gruppe, Team, „Mit dir gespielt“, Mitspieler auf der Spielerkarte | P126 |
| Foto im Creator, Foto- und Suchbild-Rätsel, Bild im Rätsel, Bilder groß ansehen, Damals/Heute | P127 und P128, `nv1-fotos.md` |
| Kommentare, Herzen, Ortsfragen, „+5 Fragen“ im Kiosk | P129 und P130, `nv1-kommentare-und-guide.md` |
| Spielen, Karte und Geschichte des Tages im Oktober-Aussehen, neue Texte der Schnitzeljagd | P123c |
| Weitere Weg-Hinweise zur nächsten Station | D17 |
| Fakten für unterwegs ohne Netz | D19 |
| Links aus geteilten Nachrichten öffnen die App | P102, J80 |
| Sammeln bei falsch gestellter Uhr | P49, D13 |
| Bilder zu Geschichten | D4, E-268, `nv1-fotos.md` |
| Konto löschen auf dem neuen Weg | P79, P105, D10 |

## 6. Bewusst anders, zählt als erledigt

| Prototyp | App | Grund |
|---|---|---|
| Trophäen mit Fenster „Erste Trophäe freigeschaltet!“ | Medaillen in Stufen mit Meldung | P23, P62. Das Fenster nennt im Prototyp nicht einmal, welche Trophäe es ist (ausprobiert) |
| Belohnungsseite nach dem Sammeln in der Akte | Münzflug auf der Karte und ein Banner | P38 |
| Anmeldeblatt über der Seite, danach geht die angefangene Aktion weiter | Eigene Anmeldeseite, danach zurück zum Ausgangsort | `return_to_origin.dart`. Getipptes geht nur verloren, wo es keinen Entwurf gibt, für Kommentare siehe P129b |
| Pille „Kompass aus · antippen zum Neustart“ | Derselbe Zustand am Kompass-Knopf | `map_top_chrome.dart`. Der Rest von P26 in `queue.md` kann damit zu |
| Eigene Geschichte sofort als „In Prüfung“ auf der Karte | Blasse Ballons der eigenen Geschichten | P107 |
| Vorschläge für Quellen aus Wikipedia im Creator | Quelle selbst eintippen | P66, kein Suchwort an einen fremden Dienst |
| Weg verschwindet beim Verschieben der Karte | bleibt stehen | J51 |
| Vorgelesene MP3-Dateien | Stimme des Telefons | E-15, E-70 |
| Benutzername änderbar | einmalig | P06 |
| Heimatstadt als freies Feld, Passnummer, drehender Tagesballon | Liste, keine, ruhig | J21, J52, J44 |
| Umschalten auf Ersatzkarte bei Kachelfehlern | nicht baubar | E-170, das Karten-SDK meldet keinen Kachelfehler |
| Trostplatz „eigener Rang, ganze Welt“ unter der Rangliste | eigene Zeile mit Rang | P24 |
| Meldung „Benutzername nicht gespeichert“ nach der Registrierung | Fehler bleibt sichtbar, man geht nicht weiter | `signup_notifier.dart:144-152` |

**Aufräumen in der App:** `trophy_list.dart` samt Test hatte seit P23 keinen Aufrufer mehr und ist gelöscht.

## 7. Arbeitspakete

**Gebaut am 23.12.2026: P131a, b, d, e, f und h, siehe Abschnitt 11.** Offen sind P131c und P131g.

Alle außer P131b und P131g gehen ohne neue Entscheidung. Jedes beginnt mit einem roten Test an der genannten Naht.

| Paket | Liefert | Naht und Test | Hängt an |
|---|---|---|---|
| P131a | Hilfe und Näheansage nennen nur, was geht. Vorschlag Hilfe: „Audio-Guide aktiviert. Kommst du einer Sehenswürdigkeit nahe, hörst du einen Hinweiston. Öffnest du die Geschichte, lese ich sie dir vor. Viel Spaß beim Entdecken.“ Die Näheansage endet nach der Richtung. Beides auch auf Englisch | `SpeechService` mit Fake: der gesprochene Text enthält keine Geste | nichts, **zuerst** |
| P131b | Mini-Player in `MiniPlayerSlot`: weiterlesen beim Seitenwechsel, Pause, ✕, im Reisebuch „nächste“ und „noch einmal“. Ein Zustand für alle Vorleser, damit nie zwei Stimmen reden | Notifier über `SpeechService` mit Fake, dazu Router-Test: Seite wechseln, Stimme läuft; Jagd und Rätsel beenden sie | J15 für das Verlassen der Seite, sonst nichts |
| P131c | Quellen mit Adresse antippen, mit Namen des Ziels für den Vorleser | Mapper-Test mit und ohne Feld `sources`, Widget-Test mit `LinkOpener`-Fake. Ohne Adresse bleibt der Name Text, wir raten keine Suche bei Google | Feld in `public.facts`, siehe unten |
| P131d | Ersatzfläche statt grau: „Hier ist etwas schiefgegangen“ mit „Zur Karte“, in beiden Sprachen, ohne technische Meldung | Widget-Test mit einem Kind, das beim Bauen wirft. Sentry-Meldung bleibt | nichts |
| P131e | Kiosk-Hinweis einmal je Konto, nur wenn auf der Karte sonst nichts liegt (im Prototyp verdeckt er den Mini-Player, ausprobiert), dazu R9 | Notifier und Widget-Tests an den vorhandenen Ports | nichts |
| P131f | Tagesgeschichte als Bild teilen: Karte im Hochformat aus einem Widget, ohne Lösung | Bildtest, `LinkSharer` um eine Datei erweitert, mit Fake. `share_plus` ist schon da | nichts |
| P131g | Sperrbildschirm und Kopfhörertasten, Ton im Hintergrund | auf echtem iPhone und Android | P131b, J15, Dairen (iOS) |
| P131h | Schlüsselabgleich als Werkzeug in `tool/`, damit die Lücke aus E-423 nicht wiederkommt. Läuft nur auf Rechnern mit dem Lese-Repo, also nicht in der CI | Werkzeugtest mit kleinem Beispiel | nichts |

**Dairen, Zusatz zu D48:** `public.facts` um `sources` ergänzen, eine Liste aus `position`, `citation` und `url` aus
`app.fact_sources`. Die Daten sind da, seit P122 kommen die Adressen aus der Pipeline mit. Nur veröffentlichte Fakten, nur
Lesen. Die alte Spalte `quelle` bleibt, bis keine App sie mehr braucht. Die Belege der Ortsfragen brauchen dieselben Nummern.

## 8. Selbst gegrillt

- **„Du sagst neun, sind es wirklich nur neun?“** Der Abgleich findet, was einen Text hat. Eine Bewegung, ein Ton oder eine
  Geste ohne Text rutscht durch. Deshalb kommt der große Abschlusstest P121 danach, nicht davor. Bewegungen im laufenden Bild
  hat bisher niemand verglichen (`p119-vergleich-prototyp.md`, „Nicht verglichen“).
- **„Warum die Gesten weglassen, wenn alles gebaut werden soll?“** Weil sie denen nicht helfen, für die sie gedacht sind.
  VoiceOver und TalkBack belegen doppeltes Tippen, Wischen und Mehrfingergesten selbst, die App bekommt sie dann gar nicht. Ohne
  Vorleser stoßen sie mit dem Zoomen und Schieben der Karte zusammen. Und Schütteln löst beim Laufen aus. Knöpfe im Mini-Player
  und die Kopfhörertaste leisten dasselbe, zuverlässig.
- **„Ist der Mini-Player nicht nur Komfort?“** Nein. Die App ist zum Gehen gemacht, und heute hört sie auf zu erzählen, sobald
  man zurück auf die Karte tippt.
- **„Nervt der Kiosk-Hinweis?“** Er kommt ein einziges Mal, lässt sich schließen und erklärt, wozu Coins gut sind.

## 9. Offene Frage

**Entschieden am 23.12.2026:** J158 Möglichkeit 1, J15 wie unten empfohlen.

**J158 Gesten im Audio-Modus nachbauen?**

1. Nein. Ansage berichtigen (P131a), dafür Knöpfe im Mini-Player und später die Kopfhörertaste.
2. Ja, alle wie im Prototyp, nur wenn kein Vorleser läuft und nicht auf der Karte.

**Empfehlung:** 1.

**J15 gehört neu auf den Tisch.** Damals war die Empfehlung, das Vorlesen vorerst zu beenden, bis es den Mini-Player gibt. Der
kommt jetzt. Neue Empfehlung: Beim Wechsel der Seite weiterlesen (P131b, sofort), beim Sperren des Bildschirms erst mit P131g,
weil Apple die Berechtigung bei der Prüfung begründet haben will.

## 10. Mini-Player: was in welchem Fall passiert (P131b, gebaut)

Vor dem Bau durchgegangen, Fall für Fall. Regel dahinter: **Die Stimme läuft nie ohne Knopf, und sie redet nie in etwas hinein,
das sie stört.** Entschieden nach der Regel aus `refine-feature` (umkehrbar, kein Geld, keine Daten), J15 ist beantwortet.

| Was passiert | Was die Stimme tut |
|---|---|
| Seite oder Reiter wechseln | liest weiter, der Mini-Player steht über der Leiste |
| Andere Geschichte öffnen, im Buch umblättern | die alte endet, wie `stopIfOther` im Prototyp |
| Zurück zur laufenden Geschichte, Audio-Modus an | liest weiter, beginnt nicht von vorn |
| Ende der Geschichte | aus der Akte: der Player verschwindet. Aus dem Reisebuch: er bleibt mit „noch einmal“ und „nächste“ |
| Ende der Stadt | „nächste“ ist aus, „noch einmal“ und ✕ gehen |
| „Nächste“, während die vorgelesene Buchseite offen ist | die Seite blättert mit. Im Prototyp bleibt sie stehen |
| Seite über den Reitern (Kiosk, Creator, Anmeldung, Tagesgeschichte) | wartet, dort gibt es keinen Player. Zurück innerhalb von zwei Minuten spricht sie weiter, danach steht der Player angehalten da |
| Rätsel geht auf, Schnitzeljagd beginnt | endet: die Geschichte enthält oft die Antwort |
| Abmelden, anderes Konto | endet. Vom Gast zum Konto läuft sie weiter |
| Jemanden blockieren | endet, egal wessen Geschichte läuft |
| Audio-Modus ausschalten | endet |
| Sprache wechseln | die laufende bleibt in ihrer Sprache, die nächste kommt in der neuen. Eine offene Akte im Audio-Modus liest neu, wenn sie gerade dran ist |
| Geschichte wird archiviert | läuft zu Ende, der Text ist schon da. Auch die Reihe im Buch bleibt heil |
| Ansage in der Nähe | wartet, bis die Geschichte zu Ende ist oder angehalten wird, samt Ton. Der Prototyp bricht die Geschichte ab |
| Hilfe wird verlangt | die laufende Geschichte endet. Eine angehaltene bleibt stehen und beginnt danach von vorn, weil das Gerät sich nur eine Stelle merkt |
| Bildschirm gesperrt, App im Hintergrund | endet, bis P131g |
| Anruf | Android zeigt den Anruf über der App, also wie Hintergrund. iOS hält die Stimme an, der Player zeigt ▶. **Nur am Gerät prüfbar** |
| Bluetooth-Kopfhörer weg | spricht über den Lautsprecher weiter. Das erfährt die App ohne neues Paket nicht, gehört zu P131g |
| Vorleser (TalkBack, VoiceOver) an | keine Meldung von selbst außer „klappt gerade nicht“. Knöpfe mit Namen, 48 Punkte |
| Keine Stimme, keine Sprachausgabe | nach spätestens zehn Sekunden sagt der Player, dass es nicht klappt, mit ✕ |
| Leser im Reisebuch ohne Reiterleiste | der Player steht über dem unteren Rand |
| 320 breit, große Schrift | der Titel steht über den Knöpfen statt daneben |

**Wie es gebaut ist.** Die Stimme gehört `voiceProvider` (`services/speech/voice.dart`), Ansage, Hilfe und Geschichte gehen alle da
durch. Welche Geschichte läuft, weiß `factSpeechProvider`. Was die App von sich aus beendet, steht an einer Stelle:
`app/shell/story_voice_guard.dart`.

## 11. Stand der Pakete (23.12.2026)

| Paket | Stand | Abweichung vom Plan |
|---|---|---|
| P131a | gebaut | Auch der Dialog beim Einschalten versprach zu viel und hat einen neuen Text |
| P131b | gebaut, Fälle in Abschnitt 10 | Anruf, Bluetooth und der echte Klang sind nur am Gerät zu prüfen |
| P131d | gebaut, `lib/app/broken_screen.dart` | keine |
| P131e | gebaut | „Diese Seite fehlt“ nicht gebaut, Grund unten |
| P131f | gebaut | Auf eine Leinwand gezeichnet statt aus einem Widget. So ändern Schriftgröße und Nachtmodus das Bild nicht |
| P131h | gebaut, `tool/compare_prototype_keys.dart` | keine |
| `trophy_list.dart` | gelöscht, dazu `trophy_tier_look.dart` | Katalog und erzeugte Daten der Trophäen bleiben, `generate_curated_data.dart` erzeugt sie noch. Auch sie zeigt niemand mehr |

**J15 und J158 sind entschieden:** keine Gesten, und das Vorlesen läuft beim Wechsel der Seite weiter. Beim Sperren endet es, bis
P131g kommt.

### Kiosk-Hinweis: wann er kommt

| Fall | Was passiert |
|---|---|
| Ab 100 Coins, Karte offen | steht unten, wo sonst der nächste Fakt oder die Geschichte des Tages steht |
| Fakt angetippt oder nah genug zum Sammeln | dessen Karte geht vor, danach ist der Hinweis wieder da |
| Schnitzeljagd, Rundgang, Tutorial, Standortkarte | wartet |
| Mini-Player offen | steht darüber. Im Prototyp verdeckt er ihn |
| Anderer Reiter oder Akte davor | gilt nicht als gesehen |
| App beendet, während er da war | kommt nicht wieder |
| Coins sinken, während er da ist | bleibt, bis ihn jemand schließt |
| Kiosk selbst gefunden | kommt nicht mehr |
| Gast | nie, er hat keine Coins |
| Zweites Konto am selben Gerät | bekommt seinen eigenen. Der Prototyp merkt es sich je Browser |
| Abmelden und wieder anmelden, oder ein neues Telefon | kommt noch einmal, wenn 100 Coins da sind. Die Merkung liegt am Gerät und geht beim Abmelden mit (P59). Genau einmal je Konto ginge nur mit einem Feld auf dem Server, das ist der Hinweis nicht wert |

### „Diese Seite fehlt“ im Leser

Der Leser hat keine Adresse, er geht nur aus dem Verzeichnis auf, und dort steht nur, was geladen ist. Verschwindet die offene
Seite (Redaktion archiviert, Person blockiert), zeigt das Buch wieder sein Verzeichnis. Ein Test hält das fest. Eine Fehlerseite
sähe niemand je. Kommen Links aus Nachrichten (P102), braucht die Akte so etwas, nicht der Leser.

### Bild der Geschichte des Tages

- Drauf stehen Stadt, Frage, das eigene Ergebnis und die Adresse. Nie die Lösung, der Titel oder der Text der Geschichte.
- Die Stadt kommt nur aus der Frage, nicht aus der Auflösung. Bei „Welche Stadt?“ steht „Rätselstadt“, und auch der Farbverlauf
  ist dann neutral.
- Eine lange Frage wird kleiner gesetzt. Der Prototyp schneidet sie nach sieben Zeilen ab.
- Dauert das Bild länger als vier Sekunden oder klappt es nicht, gehen Satz und Link wie bisher hinaus.
- **iOS:** „Bild sichern“ im Teilen-Menü verlangt den Satz `NSPhotoLibraryAddUsageDescription`, ohne ihn beendet das System die
  App. Er ist drin, auf Deutsch und Englisch, nur zum Hinzufügen. Lesen kann FACT die Fotos nicht.

### Abgleich der Texte

`dart run tool/compare_prototype_keys.dart` nennt jeden Text, den der Prototyp zeigt und die App nicht. Was fehlen darf, steht mit
Grund in `tool/prototype_keys_accepted.txt`. Ist etwas gebaut, meldet das Werkzeug den Eintrag als veraltet. Wer also P125 bis P130
abschließt, lässt es einmal laufen.

Stand heute: 1994 benutzte Texte, davon 1036 für die Rallye. Ohne Grund fehlt keiner. Der erste Lauf fand zwei kleine Lücken im
Kiosk. Der Band zu einem Sticker steht jetzt da (Sticker sind auf dem Server noch Entwurf). Offen ist: Ein Titel, den man durch
sein Level hat, heißt nur „Gehört dir“.

Was er nicht sieht, ist alles ohne Text: Bewegung, Ton, Gesten.

### Funde

- **E-450 (App, behoben):** Ohne Stimme oder Sprachausgabe am Telefon stand das Vorlesen für immer auf „spricht“, und Pause half
  nicht. Jetzt sagt die App nach spätestens zehn Sekunden, dass es nicht klappt.
- **E-451 (App, behoben):** Die Ansage in der Nähe brach eine laufende Geschichte ab, und danach zeigte der Knopf den falschen Stand.
- **E-452 (App, behoben):** Wer im Profil die Sprache wechselte, hörte plötzlich die Akte vorlesen, die in einem anderen Reiter
  offen lag.
- **E-453 (Prototyp):** Der Kiosk-Hinweis gilt je Browser statt je Konto und liegt über dem Mini-Player.
- **E-454 (Prototyp):** Auf dem Teilbild fehlt einer langen Frage das Ende, und wer genau richtig schätzt, liest „0 daneben“.
